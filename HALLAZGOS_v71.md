# HALLAZGOS v71 · Ronda Goldfish diaria

Encargo: ronda EGM diaria 2026-12-26 (trace …202612261200) — Goldfish
read-only ×3 (código/lógica · GUI/accesibilidad · config/docs/deps/
permisos/estructura) sobre el hot v70, HEAD `5d797f0` (1.19.0-beta+93 ·
647 tests). Las rondas 12-22/12-23/12-24 quedaron cerradas por otras
sesiones (v63-v67), la de 12-25 cerró como v68 y las rondas del dueño
v69/v70 llegaron encima — el cruce contra HALLAZGOS_v70 (y el historial
v61-v69) deja **21 ítems de esta auditoría → 20 aplicados + 1 escalado
al dueño por escrito (GF-C13)**. Severidad de los 21: **0 ALTA · 12
MEDIA · 9 BAJA**. Esta ronda SÍ tuvo SDK local (Flutter 3.47.5): el
gate corrió completo en la máquina y la deuda widget de sala_viva que
la v70 dejó «para la próxima ronda con SDK» quedó CERRADA.
Gate: `flutter analyze` 0 · **655 tests** (647 + 8 nuevos de v71) ·
smoke del relay VERDE (bun) · `quality_gate.sh` VERDE · gate visual
VLM: 12/17 goldens regenerados — 11 LIMPIOS y `vg_movil_sala_unirse`
solo repite lo PREEXISTENTE del hot v70 (tofu del «PIN DE EMOJIS» =
limitación del harness documentada; título con elipsis = comportamiento
diseñado) — los otros 5 byte-idénticos al hot v70.

## A. Hallazgos de código/lógica (Goldfish A)

- **GF-A1 · [MEDIA] Un `room_error` de VALIDACIÓN tumbaba la sala del
  invitado: el sello mentía «Enlace caído» con el enlace vivo y sus
  mutaciones quedaban mudas.** `room_controller.dart` (`_onEvent`, caso
  `room_error`): cualquier `room_error` fuera del handshake fijaba
  `_status = error` sin distinguir causa — el anfitrión responde
  `bad_item`/`bad_update`/`list_full` (p. ej. el ítem 121 con
  `kRoomListCap = 120`) y el invitado quedaba «en error» aunque su
  transporte seguía CONNECTED y la lista seguía viviendo; el único
  camino ofrecido era el re-join completo. **APLICADO:** solo los
  motivos de sala/enlace MUERTA (`not_found` · `room_full` ·
  `link_lost` · `host_lost` · `permissions`… — lista de VALIDACIÓN
  `{bad_item, bad_update, list_full}` por negación) pasan el estado a
  error; el rechazo de validación deja el aviso en `_lastError`, que el
  banner de la Sala Viva pinta en cualquier estado. Guardianes:
  `list_full` en sesión mantiene `connected` y `host_lost` en sesión sí
  tumba (test/v71_test.dart).
- **GF-A2 · [MEDIA] La descarga del actualizador era incancelable:**
  `dio.download` iba sin `CancelToken` — al abandonar Actualizaciones la
  bajada (25 MB) corría completa en el fondo, el APK moría en el cache
  sin instalarse y al volver se re-bajaba desde cero.
  **APLICADO:** `descargar({…, CancelToken? cancelToken})` en impl y
  stub (misma firma, contrato del facade); el screen guarda los tokens
  en vuelo, `dispose()` los cancela y la cancelación llega como
  `DioExceptionType.cancel` → estado «pendiente» en silencio, sin toast
  ni error mentiroso. Guardián: CancelToken cancelado → corta con
  `DioExceptionType.cancel` (test/v71_test.dart).
- **GF-A3 · [MEDIA] Unión manual por Cerca: los candidatos descubiertos
  mientras `_dialing` se descartaban para siempre** — el segundo
  anfitrión cercano jamás se intentaba: con ≥2 anfitriones en la misma
  ventana, el fallo del 1º dejaba el dial sin candidatos hasta el
  guardián (25 s) aunque hubiera una sala válida al lado (el «el
  siguiente cercano se intenta» de la v70 D3 no cumplía con varios
  hallados juntos). **APLICADO:** los candidatos descubiertos durante
  un dial en el aire se ENCOLAN (`_candidates`, sin repetir los de
  `_triedIds`) y `_requestEndpoint` (extraído del discovery) encadena
  el siguiente al soltar `_dialing` si la sala sigue `connecting`.
  Gemelo: el guard de `onEndpointLost` (`_joined && _status !=
  connected`) era condición MUERTA (`_joined` solo se fija junto con
  `connected`) — el intento real es el objetivo perdido EN FASE
  connecting, y la sala cuajada sigue intocable (v70 D4).
- **GF-A4 · [BAJA] Las hojas/diálogos abiertos sobrevivían al regreso
  automático a la Lista.** El listener del desconecto navegaba
  `context.go('/lista')` sin cerrar overlays del root navigator: la
  hoja de gobierno/Opciones quedaba flotando sobre la Lista con botones
  que actuaban sobre un controlador muerto. **APLICADO:** antes de
  navegar se cierran TODAS las rutas apiladas (`while (nav.canPop())
  nav.pop()`) — en un desconecto real no hay nada que salvar.
  Guardián widget: hoja abierta + `leave()` → sin hoja y de vuelta en
  la Lista (test/v71_test.dart).
- **GF-A5 · [BAJA] Editar la lista compartida con el enlace en error se
  perdía en silencio al reconectar** (el `_onWelcome` del reintento
  aplica el `list_replace` del anfitrión). **APLICADO:** puerta única
  de mutación `_puertaMutacion` en las tres puertas (alta rápida ·
  marcar · quitar): visualizador no muta (igual que siempre) y con el
  enlace caído SE AVISA («El enlace está caído: tus cambios son locales
  y al reconectar la sala vuelve a la lista del anfitrión») sin
  bloquear la edición local — honesto y accionable, decisión de no
  bloquear documentada (bloquear exigiría orden del dueño).
- **GF-A6 · [BAJA] `_pickTicket` del checkout no tenía catch:** la
  cámara negada o una actividad cancelada por el SO escapaban sin
  aviso (la frontera global se retiró en v55, decisión del dueño) y el
  usuario no oía ni veía nada. **APLICADO:** catch de
  `PlatformException` + catch general con toast warn, patrón de las
  piezas vecinas (`_instalarApk`, product_sheet).
- **GF-A7 · [BAJA] Relay: `create_room` no hacía `leaveRoom`** (un
  socket que creaba dos salas quedaba miembro de ambas; al desconectar
  el cleanup solo veía la ÚLTIMA — sala huérfana + índice de hash zombi
  hasta reinicio del proceso) y no había límite de frecuencia por
  socket. **APLICADO:** `leaveRoom(socket)` en `create_room` (espejo de
  `join_room`) y guardia de inundación por socket (contador simple:
  >30 eventos/s en `room_event`/`room_event_to` se descarta; 3 s de
  abuso seguidos → desconexión). El cliente legítimo jamás la dispara.
  Smoke del relay VERDE tras el cambio (bun run smoke.mjs).

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **GF-B16 · [MEDIA] El stepper de cantidad tenía los ± anónimos para
  TalkBack** (`VeStepper`, kit — usado en los bloques v69 de la Lista y
  el editor de ítems): las acciones de tap se fusionaban en el nodo
  (doble toque ejecutaba el último y el − quedaba inalcanzable) sin rol
  ni nombre (WCAG 4.1.2). **APLICADO:** `Semantics(button, enabled,
  label)` en los dos lados del kit — «Quitar una de X» / «Agregar una a
  X»; un punto cubre Lista, editor y usos futuros. Cero píxeles.
  Guardián: botones nombrados con flag isButton (test/v71_test.dart).
- **GF-B17 · [MEDIA] Tope de gasto: el estado frente al límite era mudo
  para TalkBack** — «Te quedan X de Y» ↔ «Excedido X» conmuta al
  capturar o al llegar ítems remotos en sala, y el aviso ámbar «Vas al
  N %…» entra/sale al cruzar el umbral; sus gemelos de la MISMA
  pantalla ya lo llevaban (GF-B3 v67). **APLICADO:** liveRegion solo el
  texto en ambos puntos.
- **GF-B18 · [MEDIA] Dos filas tocables de ~38-41 px de golpe** (bajo
  el piso 44, §9): la fila «Mostrar el QR para unirse» de la Sala Viva
  (`sala_viva.dart`) y la línea «Vía [modo] · toca para cambiar» de
  Unirme (`join_screen.dart`; su gemelo `_ModeRowPublic` sí medía 60).
  **APLICADO:** `BoxConstraints(minHeight: 44)` + centro — molde
  G9/v62 (GF-B4/B5 v67): el visual no cambia, el golpe sube.
  Goldens regenerados: `vg_movil_sala_viva_dark` y `vg_movil_sala_unirse`.
- **GF-B19 · [MEDIA] Dos avisos de honestidad de datos mudos** (gemelos
  del patrón GF-B3/B12): el aviso «Ese día no publicó tasa: usa la del
  X (última disponible)» del Conversor (sus hermanos de la misma fila
  ya lo llevaban, v62 G5) y el warn «Sin respuesta de API en el último
  ciclo · mostrando el último snapshot» de Ajustes · Diagnóstico (el
  GF-B10 v67 cubrió el tablero de Tasas, no este punto). **APLICADO:**
  liveRegion solo el texto en ambos.
- **GF-B20 · [BAJA] El subtítulo de la Sala con el error completo se
  encogía ilegible:** el v70 puso `room.lastError` en el subtítulo del
  `PushScreen`, que vive en un `FittedBox(scaleDown)` de 56 px con
  `maxLines: 1` — errores largos se escalaban a ~5-6 px. El mensaje
  completo ya vive (liveRegion) en el `_AvisoPlano` del cuerpo.
  **APLICADO:** subtítulo corto por estado — `error => 'Error de
  conexión'` — sin tocar el kit y sin perder info. Guardián widget:
  subtítulo corto + mensaje completo en el aviso + Reintentar que
  re-dial el MISMO código (test/v71_test.dart).
- **GF-B21 · [BAJA] El chip de modo del PIN nacía sin estado para
  TalkBack** (vista previa del creador: `selected: false` FIJO — oía
  «Manual, botón» sin saber que el modo manual ESTÁ activo; los chips
  de longitud 3/4 sí lo anunciaban). **APLICADO:** `selected: true` —
  el chip refleja el modo vigente (molde VeChip selected, v45).
- **GF-B22 · [BAJA] La linterna del escáner no anunciaba su estado**
  (`flash_on/off` con tooltip fijo «Linterna» — TalkBack oía lo mismo
  apagada que encendida; mismo defecto que GF-B13 corrigió en el
  banner de salud). **APLICADO:** `Semantics(label: 'Apagar/Encender
  linterna', button)` en `scanner_screen.dart` y su gemelo
  `roi_scanner.dart`.

## C. Hallazgos de config/docs/deps/permisos/estructura (Goldfish C)

- **GF-C13 · [MEDIA] El tag/Release `v1.20.0-beta+86` de la rama kotlin
  envenena el canal de RESPALDO del actualizador** — es el único tag
  que NO corresponde a la versión real del pubspec (colisión escalada
  al dueño en v63, pero el IMPACTO updater es nuevo de v70): si la
  pre-release `dev-latest` no existiera (ventana delete→create del
  job), el updater caería al canal tags y `VersionTriple` compararía
  `1.20.0-beta+86 > 1.19.0-beta+93` por `menor` → «hay novedad» FALSO
  ofreciendo un APK experimental más viejo. **ESCALADO AL DUEÑO POR
  ESCRITO:** la corrección (borrar Release+tag `v1.20.0-beta+86` con
  `gh release delete … --cleanup-tag`, o renumerarlo a
  `v1.19.0-beta+86`) toca la rama experimental del dueño — cerraría de
  paso la escalada v63, pero es orden SUYA; sin ella el registro queda
  como está y el canal dev rodante (la vía normal) no está afectado.
- **GF-C14 · [MEDIA] MVP-CRUD §9/§6 quedó atrás de v69/v70** (es la
  «ÚNICA fuente de verdad funcional»: la fila Ajustes aún describía el
  rediseño viejo con Respaldo dentro y sin los 4 grupos v69; no había
  fila para el módulo Actualizaciones (v70) ni para Respaldo como
  módulo propio; §6 no registraba los estados honestos ni el
  «Reintentar conexión»). **APLICADO:** filas Ajustes/Más reescritas +
  filas Más · Respaldo y Más · Actualizaciones NUEVAS + bullet
  «v70/v71 — estados honestos del intento» en §6 (con el matiz v71 de
  GF-A1/A5).
- **GF-C15 · [MEDIA] GUIA_DE_LA_APP congelada en la ronda v68:**
  cabecera «ronda v68», `/ajustes` del mapa viejo, faltaban `/respaldo`
  y `/actualizaciones`, la ruta del updater estaba MUERTA («Ajustes →
  Acerca de» — hoy es «Más → Actualizaciones») y §8 fijaba «637 tests».
  **APLICADO:** cabecera a ronda v71, mapa con las 2 rutas nuevas,
  updater por «Más» con el canal rodante y la descarga cancelable, §8
  con la cadena completa verificada por conteo directo:
  587 → 596 (9 v62) → 611 (15 v63) → 612 (1 v64) → 623 (11 v65) →
  630 (7 v66) → 633 (3 v67) → 637 (4 v68) → 642 (5 v69) → 647 (5 v70) →
  **655 (8 v71)**.
- **GF-C16 · [MEDIA] README: tabla de módulos desalineada con el
  rediseño v69** (fila «Ajustes» aún listaba «…Respaldo y Acerca de» y
  la fila «Más» omitía Respaldo). **APLICADO:** Ajustes = 4 grupos
  v69; Más += «Respaldo (/respaldo)».
- **GF-C17 · [MEDIA] La bitácora no registraba las rondas v69 ni v70**
  (el hot estaba vacío, WARM terminaba en el cierre v68 y COLD tampoco
  las tenía — quien leyera la bitácora creía que la última ronda era
  v68). **APLICADO:** las 4 líneas (v69 ronda+cierre · v70 ronda+cierre,
  con sus runs 51773287449/51773287425 y 51803459906/51803459978) se
  AÑADIERON a `PROGRESS_WARM.md` (append-only); el excedente de 10 lo
  rota `tools/rotar_bitacora.sh` al cierre, según contrato.
- **GF-C18 · [BAJA] `dev-version.json`: «buildNumber» era el run number
  de Actions (308), no el build del pubspec (93)** — dos números de
  «build» distintos en el mismo JSON (la app solo lee `version`, no
  rompía, pero confundía). **APLICADO:** claves separadas
  `pubspecBuild` (el z de `1.x.y-beta+z` extraído del pubspec real en
  build time) + `runNumber`.
- **GF-C19 · [BAJA] El job dev-latest publicaba en pushes a CUALQUIER
  rama del trigger, incluida main** — un merge a main re-publicaría el
  canal dev con el build de main. **APLICADO:** condición
  `github.ref_name == 'v1.1.0-dp4-paridad'` — el canal dev es de la
  rama activa (la intención documentada de la v70).

## D. Gate visual (3.5 · VLM sobre los goldens regenerados)

- **D-VLM (LIMPIO):** 12/17 goldens cambian y se regeneraron con la
  versión 71 horneada (pendiente desde la v69). Auditoría VLM de los
  12: `vg_movil_sala_viva_dark` (fila del QR a 44 + pie) ·
  `vg_movil_sala_crear` (chip del modo con su selected) ·
  `vg_movil_mas`/`vg_movil_mas_dark` (pie «ValoraVE 71» + fila
  Respaldo de v69) · `vg_movil_lista`/`_dark` (ítems en bloques v69) ·
  `vg_movil_ajustes` (rediseño v69) · `vg_movil_conversor`/`_dark` ·
  `vg_movil_historial` · `vg_desktop_productos` — **todos LIMPIOS**.
  `vg_movil_sala_unirse` (línea «Vía» a 44): el VLM reporta el tofu del
  «PIN DE EMOJIS», un título con elipsis y un aparente encimado —
  verificado contra el golden del hot v70: los TRES son preexistentes
  (tofu = limitación del harness documentada desde v54; elipsis =
  comportamiento diseñado con nombre largo de sala) — **ninguna
  regresión de v71**. Los otros 5 goldens quedaron byte-idénticos al
  hot v70 (rondas previas ya pasaron el gate).

## E. Cobertura de tests nueva (test/v71_test.dart · 8)

1. GF-A1: `list_full` en sesión mantiene `connected` y deja el aviso en
   `lastError` («La sala llegó a 120 ítems»).
2. GF-A1: `host_lost` en sesión SÍ tumba (`error` + `canRetryLastJoin`).
3. GF-A2: CancelToken cancelado → `DioExceptionType.cancel` (la descarga
   cancelada jamás llega a la red).
4. GF-B16: los ± del VeStepper son botones nombrados («Quitar una de
   X» / «Agregar una a X») con flag `isButton`.
5. Deuda v70: Sala Viva CONECTADA — subtítulo «En vivo» + pill con la
   credencial del invitado.
6. Deuda v70: Sala Viva CONECTANDO — «Conectando por Cerca…» + carrusel
   cancelable, sin «Reintentar».
7. Deuda v70 + GF-B20: Sala Viva en ERROR — subtítulo corto «Error de
   conexión», mensaje real en el aviso y «Reintentar conexión» que
   re-dial el MISMO código.
8. GF-A4: hoja abierta + desconecto real → hoja cerrada y de vuelta en
   la Lista.

## F. Revisión Goldfish final del diff (pre-push)

Veredicto: **APTO PARA PUSH** — primera pasada con 2 observaciones BAJA
de documentación/mensaje aplicadas AL TIRO (precedente v63/v68):
**GF-F1** — el comentario de la guardia de inundación del relay describía
«3 s de abuso» cuando `segundosAbuso` cuenta EVENTOS excedentes por
ventana (desconexión en el 4º excedente, ~34 eventos) — comentario fiel
al código (la mitigación primaria, el descarte >30/s, sí funcionaba y el
smoke quedó VERDE); **GF-F2** — el aviso de enlace caído (GF-A5) mostraba
al ANFITRIÓN la cláusula de pérdida del invitado — ahora por ROL: host
«tus cambios son locales» · invitado con la cláusula de la lista del
anfitrión. Con eso: spot-check uno a uno de los 20 aplicados sobre el
hot v70 con evidencia file:line, cifras armonizadas (20 aplicados +
1 escalado = 21 · 2 del FINAL aplicados al tiro), cero secretos en el
diff, ningún test debilitado — la suite crece 647→655 sin tocar los
existentes — y versión sin drift 1.19.0-beta+94 · visible 71 = 94 − 23.
Los 4 transportes de RoomLink intactos; los guards v67/v68/v70 (checkout
_saving, welcome isCompleted, retryLastJoin, VeDisposeOwner ×10)
intactos; la arquitectura de teclado/barra del MainShell sin cambios;
`dart format` aplicado a los archivos tocados; smoke del relay VERDE
con el GF-A7; el stub del instalador compila con la nueva firma.

## G. Deuda y decisiones documentadas

- **F1:** escalado ABIERTO NUEVO — **GF-C13**: autorización del dueño
  para borrar (o renumerar) la Release/tag `v1.20.0-beta+86` de la
  rama kotlin — con v70 ese tag es el único del canal de respaldo con
  versión legible y daría «hay novedad» FALSO si `dev-latest` llegara
  a faltar. Cierra de paso la escalada v63.
- **F2:** escalados que SIGUEN abiertos, sin reabrir: A9 de v61 (sal
  por sala contra el relay), compresión de los hitos de
  `PROGRESS_COLD.md` (GF-C12 v68), restaurar la frontera global de
  errores (GF-A5 v68), tofu del PIN de emojis en goldens (harness).
- **F3:** bloquear (en vez de avisar) la edición local con el enlace
  caído (GF-A5) queda como decisión de producto del dueño — se eligió
  avisar sin bloquear (menos intrusivo, honesto).
- **F4:** `_puertaMutacion` es el molde canónico para cualquier puerta
  de mutación futura de la lista compartida; `_requestEndpoint` +
  `_candidates` es el patrón para encadenar candidatos en otros hubs
  si el dueño pide el gemelo en WiFi/BT.
- **F5:** la ventana `delete→create` del job dev-latest no es atómica —
  si `create` fallara el canal queda vacío y el updater cae al canal
  tags (donde vive GF-C13). Endurecerlo (retry del paso o publicar
  primero/borrar después) es candidato para una próxima ronda de CI.
