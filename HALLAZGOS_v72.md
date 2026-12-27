# HALLAZGOS v72 · Ronda Goldfish diaria

Encargo: ronda EGM diaria 2026-12-27 (trace …202612271200) — Goldfish
read-only ×3 (código/lógica · GUI/accesibilidad · config/docs/deps/
permisos/estructura) sobre el hot v71, HEAD `47d642a` (1.19.0-beta+94 ·
655 tests). Las rondas 12-22/12-23/12-24/12-25 quedaron cerradas por
otras sesiones (v63-v68) y la de 12-26 cerró como v71 — el cruce contra
HALLAZGOS_v71 (y el historial v61-v70) deja **13 ítems de esta
auditoría → 13 aplicados, 0 escalados nuevos** (la vía nativa del
GF-C22 queda como propuesta escrita al dueño; la deuda F5 de v71 se
TOMÓ en esta ronda). Severidad de los 13: **0 ALTA · 4 MEDIA · 9
BAJA**. La ronda tuvo SDK local (Flutter 3.47.5): gate completo en la
máquina.
Gate: `flutter analyze` 0 · **661 tests** (655 + 6 nuevos de v72) ·
`quality_gate.sh` VERDE · gate visual VLM: **19 goldens** (17 + 2
nuevos: /respaldo y /actualizaciones entran al gate por primera vez,
GF-B23) — 15 byte-idénticos al hot v71, `vg_movil_mas`/`_dark`
regenerados con el pie 72 y los 2 nuevos auditados con VLM: los 4
LIMPIOS (el dark confirma «ValoraVE 72»).

## A. Hallazgos de código/lógica (Goldfish A)

- **GF-A8 · [MEDIA] La cura v71 del dial de Cerca soltaba el candado
  antes del RESULTADO — dos `requestConnection` podían volar en
  paralelo y el `hello` con credencial en claro salía a DOS anfitriones.**
  `nearby_hub.dart` (`_requestEndpoint`): el `finally` soltaba
  `_dialing` cuando el Task de `requestConnection` se resolvía, pero el
  plugin resuelve el Task al ENVIAR la solicitud (verificado en el Java
  del plugin) mientras el resultado real llega por `onConnectionResult`
  — el 2º candidato salía al aire mientras el 1º aceptaba; si ambos
  cuajaban, el invitado registraba DOS endpoints y el `hello` salía a
  ambos: en unión manual (`_roomId` vacío) el código y el PIN viajan en
  claro y un anfitrión ajeno que respondiera `not_found` TUMBABA la sala
  recién cuajada (el mismo síntoma que GF-A3 v71 curaba, por otra vía).
  **APLICADO:** `_dialing` se suelta con el RESULTADO — CONNECTED en
  `onConnectionResult` (o `_failedDial`: rechazo, `started == false` o
  excepción); el encadenado del siguiente candidato (GF-A3) vive ahora
  en `_encadenarSiguiente` y corre SOLO con un resultado real; el
  guardián del connecting (25 s) y `disconnect()` cubren el resultado
  que nunca llega.
- **GF-A9 · [BAJA] El set de validación de `room_error` dejaba fuera
  dos motivos que el propio anfitrión EMITE como validación**
  (`bad_remove` · `bad_items` — item_remove sin id · list_replace
  insalible): el defecto GF-A1 v71 seguía posible por esas dos puertas
  — el invitado veía su sala tumbada con el enlace CONNECTED.
  **APLICADO:** añadidos al set `validacion` (guardianes: ambos motivos
  en sesión mantienen `connected` y dejan el aviso en `lastError`,
  test/v72_test.dart).
- **GF-A10 · [BAJA] Cambiar de modo con la escucha activa no cortaba el
  radar:** la guardia v42 M-9 de `startScan` solo corría si se llamaba
  `startScan` DE NUEVO — el escáner del modo VIEJO seguía oyendo
  anuncios bajo la etiqueta del nuevo («Salas públicas por WiFi» con
  anuncios de Cerca) hasta que el usuario paraba a mano.
  **APLICADO:** `setMode` corta con `stopScan()` cuando `_scanning &&
  _scanMode != m` (la pizarra se vacía; volver a escuchar es explícito).
  Sin guardián automatizado: los hubs no tienen seam de scanner
  ( NearbyHubImpl es real) — guardia de 3 líneas verificada en la
  revisión del diff.
- **GF-A11 · [BAJA] `_puertaMutacion` decía «El enlace está caído»
  también en CONNECTING** — el aviso mentía justo en el estado que la
  v70 hizo honesto de primera clase (carrusel «Conectando…» arriba y
  «el enlace está caído» al capturar, en la misma pantalla). El test de
  la ronda destapó además un defecto REAL heredado de v71: el toast de
  éxito del alta rápida REEMPLAZABA al aviso (showToast hace
  hideCurrentSnackBar) — la advertencia era INVISIBLE en esa puerta.
  **APLICADO:** cláusula POR ESTADO y POR ROL — connecting+invitado →
  «Conectando…: tus cambios por ahora son locales — al conectar la sala
  vuelve a la lista del anfitrión»; connecting+anfitrión → sin cláusula
  (su lista es la autoridad y se difunde al conectar); error → las dos
  cláusulas de v71. La puerta devuelve (bloquea, cláusula) y la alta
  rápida FUSIONA la cláusula con su confirmación en UN solo toast
  (warn): `«…cláusula…» · «Café» en la lista`. Guardián widget: mensaje
  por estado + confirmación presente + captura local procede
  (test/v72_test.dart).
- **GF-A12 · [BAJA] El LWW de un solo salto: el `ts` llegaba al invitado
  y nadie lo consumía** (el comentario v61 prometía «los invitados
  deciden igual») — la rama invitada aplicaba TODO lo que retransmitía
  el anfitrión sin `filterPatchLww`: un parche ajeno MÁS VIEJO que la
  escritura propia en vuelo se aplicaba igual y la celda veía su valor
  irse y volver (§6 «LWW por timestamp» solo a un salto).
  **APLICADO:** espejo exacto del filtro del anfitrión en la rama
  invitada (`item_update` con ts > 0 → `filterPatchLww` → descartar si
  queda vacío; resto de tipos y parches sin ts, comportamiento intacto).
  Guardianes: parche viejo descartado · parche nuevo aplicado
  (test/v72_test.dart).
- **GF-A13 · [BAJA] Banxico era la única consulta del tablero sin
  CancelToken** (el patrón v23.3 P2-1 no la cubría) — un SIE colgado
  seguía vivo en el fondo tras el timeout.
  **APLICADO:** `_fetchJsonResponse` gana cabeceras opcionales y
  Banxico entra por él (Bmx-Token vía `Options`, mismo timeout);
  la verificación de estado muerta (el helper ya lanza en no-200) se
  retiró con la refactorización.

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **GF-B23 · [MEDIA] El gate visual no cubría las dos pantallas nuevas:**
  `/respaldo` (v69) y `/actualizaciones` (v70) no tenían golden — tres
  rondas de UI (rediseño v69, descarga cancelable v70, liveRegions v71)
  sin detector de regresión ni auditoría VLM.
  **APLICADO:** dos capturas nuevas en el harness (`vg_movil_respaldo`,
  `vg_movil_actualizaciones` — esta con cliente del canal dev HORNEADO
  y versión por seam: golden determinista, «al día»); captura() gana el
  parámetro `pumps` para la cadena async del canal dev. Gate: los 2
  nuevos auditados con VLM → LIMPIOS. (Dato sin hallazgo: `/cuentas`,
  `/legal` y `/tickets` siguen sin golden de siempre — fuera del
  alcance de esta ronda.)
- **GF-B24 · [BAJA] El diálogo «Meta Dólar BCV (Bs por USD)» tenía un
  TextField anónimo para TalkBack** (sin decoration: el foco caía en
  «campo de texto» sin nombre — WCAG 4.1.2/3.3.2; su gemelo SSE lleva
  labelText + hintText desde siempre). **APLICADO:** `labelText: 'Bs
  por USD'` + `hintText: '0,00'` — cero píxeles (molde del gemelo).
- **GF-B25 · [BAJA] Dos buscadores perdían el nombre al teclear**
  (placeholder que desaparece sin etiqueta ni semantic — la clase «mudo
  al teclear» que v52 corrigió y dejó estos dos puntos fuera): el de
  Historial (VeInput) y el del hub de salas (TextField crudo).
  **APLICADO:** `semantic: 'Buscar en el historial'` (argumento
  existente del kit) y envoltorio `Semantics(label, textField: true)`
  en el hub — cero píxeles.
- **GF-B26 · [BAJA] El estado leído/no leído del centro de avisos era
  mudo:** la fila solo distinguía por peso de letra y un punto de 6 px
  (ambos mudos — WCAG 4.1.2/4.1.3). **APLICADO:** el NOMBRE accesible
  lleva el estado — `Sin leer · título` ↔ título. Guardián widget:
  fila pendiente con prefijo, leída sin él (test/v72_test.dart).

## C. Hallazgos de config/docs/deps/permisos/estructura (Goldfish C)

- **GF-C20 · [MEDIA] Dos textos VISIBLES del flujo Bluetooth mandaban a
  una sección de Ajustes que NO existe** («Ajustes → Bluetooth» en la
  tarjeta de Unirme y su gemela de Crear — el emparejamiento SPP es del
  sistema Android y en el tab de la app no hay nada).
  **APLICADO:** «Ajustes del sistema → Bluetooth» en ambas (los
  goldens de sala_unirse/crear no cambian: las tarjetas son del modo
  BT y los goldens capturan el modo por defecto).
- **GF-C21 · [MEDIA] Familia de rutas muertas «Ajustes → …» (gemelos
  del GF-C15 v71 sin re-pintar):** README (permiso
  REQUEST_INSTALL_PACKAGES → hoy es «Más → Actualizaciones»), cabecera
  de `lib/core/version.dart` («Ajustes → Acerca de» — retirado en v69),
  AndroidManifest.xml y data_extraction_rules.xml («Ajustes → Respaldo»
  — módulo propio /respaldo desde v69), doc de pago_movil_sheet
  («Ajustes → Cuentas» — en «Más» desde v42) y README del relay
  («configura en Ajustes» — el campo vive en el hub desde v52).
  **APLICADO:** las 6 rutas corregidas a la realidad vigente (Más →
  Actualizaciones · pie de «Más» · Más → Respaldo · Más → Cuentas ·
  hub de Sala, tarjeta MODO DE CONEXIÓN).
- **GF-C22 · [BAJA] El descubrimiento del WiFi local descansa en
  recibir UDP broadcast sin MulticastLock (ni
  CHANGE_WIFI_MULTICAST_STATE)** — en chipsets que filtran broadcast en
  power-save el anuncio puede no llegar (dependiente de dispositivo, no
  reproducido; el fallback «entrar por IP:puerto» existe).
  **APLICADO (opción documental):** límite honesto DOCUMENTADO en el
  comentario del manifest (junto al v63 D-C4): la vía canónica
  (MulticastLock + permiso + canal nativo en MainActivity.kt) queda
  como PROPUESTA ESCRITA al dueño — no se pide una permiso nueva sin
  orden (AGENT.md «Preguntar primero»; cambio nativo sin validación en
  dispositivo).

## D. Gate visual (3.5 · VLM sobre los goldens)

- **D-VLM (LIMPIO):** 19 goldens = 17 del hot + 2 NUEVOS
  (`vg_movil_respaldo`, `vg_movil_actualizaciones`). 15 quedaron
  byte-idénticos al hot v71 (las tarjetas BT de Unirme/Crear no salen
  en los goldens por defecto; el resto de la ronda fue semántica o
  documental). `vg_movil_mas`/`vg_movil_mas_dark` regenerados SOLO por
  el pie «ValoraVE 72» (pendiente desde el bump — igual que v71).
  Auditoría VLM de los 4: **LIMPIOS** — respaldo (botones de borde
  fino, sin sombras/gradientes, rótulos caps correctos),
  actualizaciones (LIMPIO), más claro (observaciones menores
  preexistentes de espaciado, sin regresión v72) y más oscuro (pie
  «ValoraVE 72» confirmado, sin tofu ni recortes).

## E. Cobertura de tests nueva (test/v72_test.dart · 6)

1. GF-A9: `bad_remove` en sesión mantiene `connected` y deja el aviso
   en `lastError`.
2. GF-A9: `bad_items` en sesión mantiene `connected` y deja el aviso.
3. GF-A12: parche retransmitido MÁS VIEJO que la escritura propia →
   descartado (la celda conserva el valor propio).
4. GF-A12: parche retransmitido MÁS NUEVO → aplicado (el filtro solo
   corta el viejo).
5. GF-A11: en CONNECTING la captura dice «Conectando…: tus cambios por
   ahora son locales…» fusionada con la confirmación en UN toast, jamás
   «El enlace está caído», y la captura local procede.
6. GF-B26: fila pendiente anuncia «Sin leer · título»; la leída, solo
   el título (nodo Semantics fusionado — match con RegExps ancladas).

## F. Revisión Goldfish final del diff (pre-push)

Veredicto: **APTO PARA PUSH** — spot-check uno a uno de los 13 aplicados
sobre el hot v71 con evidencia file:línea (GF-A8 verificado TAMBIÉN en
el Java real del plugin: el Task resuelve por OnSuccessListener al
ENVIAR la solicitud y el resultado real llega por el
ConnectionLifecycleCallback — el comentario del código es fiel, lección
GF-F1 v71), cifras armonizadas (13 aplicados + propuesta GF-C22 · 4
MEDIA · 9 BAJA · 655→661 tests · versión 1.19.0-beta+95 · visible 72 =
95 − 23 · goldens 19), cero secretos en el diff, ningún test
debilitado — `git diff HEAD --stat -- test/` VACÍO: la suite crece solo
con v72_test.dart — y YAML del build.yml válido (parseado, sin bugs de
shell: set -euo pipefail, variables entre comillas, rutas de fallo que
dejan la release vieja intacta). Los 4 transportes de RoomLink
intactos; los guards v67-v71 (checkout _saving, welcome isCompleted,
retryLastJoin, VeDisposeOwner) intactos; la arquitectura de teclado/
barra del MainShell sin cambios; `dart format` aplicado a los archivos
tocados. Primera pasada con **1 observación BAJA aplicada AL TIRO**
(precedente v63/v68/v71): **GF-F72-1** — la §F de este archivo era un
placeholder que autorreferenciaba una sección vacía; el veredicto de
esta revisión quedó APUNTADO antes del push. Nota informativa sin
acción: el «Ir a Ajustes» de Pago Móvil navega a `/ajustes/cuentas`,
ruta VIVA (redirect conservado — revisado, NO es ruta muerta).

## G. Deuda y decisiones documentadas

- **F1:** deuda F5 de v71 TOMADA en esta ronda: el job dev-latest
  publicó por delete→create (ventana no atómica — si `create` fallaba
  el canal quedaba VACÍO y el updater caía al canal de tags, donde vive
  el escalado GF-C13). Ahora la release NUNCA desaparece: si existe,
  los assets de nombre fijo se reemplazan en sitio (`--clobber`) y
  dev-version.json va DE ÚLTIMO (el canal solo anuncia la versión nueva
  con los 4 APK ya en sitio); si no existe, create con 3 reintentos; y
  verificación final de los 5 assets publicados. El tag `dev-latest` se
  queda en el SHA anterior (nadie lo lee: el commit real viaja en el
  JSON).
- **F2:** escalado ABIERTO NUEVO (propuesta escrita al dueño) —
  **GF-C22 vía nativa**: `WifiManager.MulticastLock` +
  `CHANGE_WIFI_MULTICAST_STATE` + canal en MainActivity.kt para el
  descubrimiento WiFi local en chipsets que filtran broadcast. Con el
  límite documentado en el manifest la app es honesta hoy; pedir la
  permiso y tocar nativo es decisión SUYA.
- **F3:** escalados que SIGUEN abiertos, sin reabrir: GF-C13 (Release/
  tag `v1.20.0-beta+86` de la rama kotlin — canal de respaldo del
  updater), A9 de v61 (sal por sala contra el relay), compresión de los
  hitos de `PROGRESS_COLD.md` (GF-C12 v68), restaurar la frontera
  global de errores (GF-A5 v68), tofu del PIN de emojis en goldens
  (harness), bloquear edición con el enlace caído (GF-A5 v71 —
  decisión de producto).
- **F4:** `_clausulaEnlace` + `(bloquea, cláusula)` es el molde canónico
  para cualquier aviso de estado en puertas de mutación futuras (la
  cláusula se FUSIONA con la confirmación cuando el caller ya tiene
  toast propio); `_encadenarSiguiente` documenta dónde vive el
  encadenado de candidatos de Cerca si el dueño pide el gemelo en
  WiFi/BT.
- **F5:** sin guardián automatizado para GF-A10 (los hubs no tienen
  seam de scanner — NearbyHubImpl real en el controlador) ni para
  GF-A13 (refactor mecánica al helper P2-1 cubierta por la suite
  existente del motor): decisión documentada, no deuda silenciosa.
  Dato registrado: `/cuentas`, `/legal` y `/tickets` siguen sin golden
  (así han estado siempre; candidato para una próxima ronda si el
  dueño los quiere en el gate).
