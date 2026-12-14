# Changelog


## v47 — Ronda diaria Goldfish EGM: la compra cierra COMPLETA y el borde sin conexión es honesto

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `09706b1`
(v46, CI/Build verdes). Registro completo en `HALLAZGOS_v47.md`.

**Código (9):** el checkout en hoja VACÍA el carrito tras guardar
(COD-1, P1 — regresión TASK-34 que duplicaba asientos e inflaba «Tu
mes»/Análisis); `flushAll` drena LAS 4 cajas — el outbox de sala
sobrevive al kill (COD-2/C-16); el Modo offline corta y reabre el SSE
con punto de estado honesto (COD-3); el lobby honra el fallo silencioso
del escaneo y los anuncios de error BT — nunca más «Buscando…» eterno
(COD-4); 4 guards `_disposed` en RoomController (COD-5); parser de
GitHub Releases tolerante campo a campo (COD-6); tope de 256 KB a los
buffers de recepción P2P (COD-7); el candado de Cuentas SE REARMA con
el toggle (COD-8, `_abierta = !v`); `mounted` tras guardar el ticket
(COD-9).

**GUI/AA (12):** selector de moneda con rol y golpe 44 en trigger y
tiles (B-1); `VeRow` anuncia `selected` en modos de conexión, rangos de
sala, tickets y fuentes por módulo (B-2); tarjetas de tema con rol y
selección (B-3); paleta ⌘K con filas a 44 + estado marcado y chip «esc»
a golpe 44 (B-4); sugerencia de tienda a 44 con nombre (B-5); calendario
histórico con rol/selected y días sin dato al contraste AA (B-6, 2.20→
5.15 en claro); error del diagnóstico a tinta plena (B-7); teclas del
PIN de emojis son botones y se deshabilitan con el PIN lleno (B-8); el
héroe de Tasas con país US muestra guía honesta en vez del par USD/USD
degenerado (B-9); el ✕ de todas las hojas golpea 44×44 real (B-10); el
QR de la sala se anuncia a TalkBack (B-11); píldora «Buscar…» del
sidebar con pista 44 (B-12).

**Docs/config (5):** MVP-CRUD §4.16 a la realidad del pin 3.47.5 (la
mitad documental del CONF-1 v41 nunca aterrizó — C-15); §3 a la ventana
real de 180 días, PICKER_MIN no existe (C-17); comentario residual del
PIN 3-o-4 (C-18); `cache: true` en ci.yml — el gate ya no re-descarga
~1 GB por push (C-19); cabecera de store.dart y `kBoxBoard` muerta
fuera (C-16).

Goldfish final del diff: APROBADO CON MENORES (bloqueante mecánico de
`hasFlag` deprecado y M-1 de honestidad SSE, aplicados; M-2 verificado
sin cambio). Gate visual: 12 goldens regenerados, 7 auditados con VLM +
diff de píxeles — LIMPIO, sin slop nuevo. Suite: 435/435 (7 tests
nuevos). Reparación del Build: el job arm64-v8a cayó por 429 de Maven
Central resolviendo las versiones DINÁMICAS del módulo integration_test
del SDK — pin de androidx.test (runner 1.5.2 · rules 1.5.0 · espresso
3.5.1) en `android/build.gradle.kts`: sin consulta de metadatos, el
riesgo de rate-limit desaparece de raíz.

## v46 — Ronda diaria Goldfish EGM: el borde de red es tolerante de verdad y TalkBack oye TODO

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `cc9b62b`
(v45). Registro completo en `HALLAZGOS_v46.md`.

- **Sala tolerante (P2)**: los saneadores del protocolo P2P lanzaban
  `TypeError` si un par remoto mandaba números como String
  («"quantity": "3"») y el evento moría en silencio en el zone guard.
  Ahora parsean con contrato «null si inválido» y el listener lleva
  `onError` con rastro y `room_error` honesto (tests incluidos).
- **Ingesta tolerante (P3)**: casts crudos en el borde de RED de las
  tasas (`promedio as num?` en board/history/worker) — un campo como
  String perdía ves-bcv Y ves-parallel JUNTAS; campo a campo con los
  helpers tolerantes del v45 y el worker deja rastro con `VeLog.w`.
- **TalkBack completo (P2 ×2 + P3 ×6)**: filas-selección anuncian
  «selected» (fuentes, TUS TASAS, países del onboarding), el sidebar
  de tablets es botón con estado y golpe 44, sparkline de la ficha
  habla, 8 filas tappable son botones, miniatura del ticket anuncia
  su acción, celda del calendario a golpe 44 y el contador de la
  paleta ⌘K a contraste pleno (3.24:1 → 5.43:1).
- **IME que avanza (P3)**: `VeInput` expone `textInputAction` y el alta
  de cuenta pasa de campo en campo con «Siguiente» (el último cierra).
- **Red de seguridad (P3)**: `test/v46_test.dart` — 6 tests sobre lo
  nuevo: String tolerante en la sala, NIVELES Cashea completos (tope
  de cuotas 3/3/3/6/9/12), PNG del Conversor en feed 4:5 y post 16:9,
  y el selector BCV/Paralelo conmutando (tenía cero tests).
- **Robustez (P3 ×2)**: `VeSparkline` con `Semantics` propio (la ficha
  de producto quedó muda fuera del fix v45 B-2); helper muerto `bOf`
  con semántica rota, fuera.
- **Drift (P3 ×6)**: goldens del gate regenerados y auditados con VLM
  (3 cambiaron — sidebar 44 y Sala aleatoria — 12 sin slop nuevo);
  MVP-CRUD con 19 fuentes y 16 claves; floor Dart `^3.13.0` al lock
  real; comentario del manifest al minSdk verdadero; protocolo de
  sala v41 en su cabecera; comentarios «PIN de 4»/«6 letras»/doc
  duplicado/typo pubspec a la realidad.
- **Versionado**: 1.18.0-beta+70 · visible 47 (= build − 23).

---

## v45 — Ronda diaria Goldfish EGM: el Routing ABA se puede escribir y el formato de imagen se honra de verdad

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `b73bae9`
(v44.1). Registro completo en `HALLAZGOS_v45.md`.

- **Alta US usable (P1)**: el Routing ABA era obligatorio para una
  transferencia de EE. UU. pero la hoja de alta no mostraba el campo —
  el guard bloqueaba el alta para siempre. Campo nuevo en la hoja
  (tests: guarda y el guard sigue bloqueando sin routing).
- **Motor de imágenes real (P2)**: los 4 formatos ahora producen su
  papel — chat 1:1 · historia 9:16 · feed 4:5 · publicación 16:9 — en
  el Conversor, el cobro de Pago Móvil y la tarjeta CUENTA+DATOS; antes
  el parámetro se descartaba y todo salía 1:1 en silencio. El pie de la
  tarjeta de cuenta ya no promete un QR que no lleva.
- **Regresión cerrada (P2)**: v44.1 pisó el fix v44 al re-maquetar Ver
  Tasas a línea — «Ayer» volvió a mentir con huecos de fin de semana;
  restaurado el día real por `dayKey` y la línea lleva `Semantics` para
  TalkBack.
- **AA (P2 ×4)**: placeholders al contraste real (3.23:1 → 5.43:1),
  heatmap con tinta plena en celdas con dato, banner de salud con sus
  tokens §8 (4.46:1 → 4.51:1) y chips-selección anunciando «selected»
  (BCV/Paralelo, niveles Cashea).
- **Paleta al nativo (P2)**: splash, NormalTheme y widget_colors
  migrados a la paleta blanco+azul-gris de v44.1 (la franja del
  teclado vuelve a ser el papel) + preview del launcher espejo.
- **Robustez (P3 ×3)**: `updatePurchase` conserva `paidTotalUSD`; la
  carga de Análisis lleva token de generación; `AppData.fromJson` es
  tolerante de verdad (18 casts crudos fuera) y `importBackup` falla
  con mensaje en vez de morir.
- **Drift (P3 ×8)**: goldens del gate regenerados en la paleta nueva y
  auditados con VLM (12/12 sin slop nuevo); MVP-CRUD §3/§8/§9/§13,
  GUIA y README al día; cabecera de `banks_ve` honesta con sus logos;
  4 hashes del skills-lock recomputados; CHANGELOG con su H1 arriba;
  cierre administrativo del turno v44.1.
- **Versionado**: 1.18.0-beta+69 · visible 46 (= build − 23).

---

## v44.1 — Motor de imágenes por destino, bancos con logos y paleta blanco + azul gris (orden del dueño)

### Motor de imágenes por destino
- **Chat 1:1** (1080×1080): WhatsApp, Telegram, cualquier chat.
- **Historia 9:16** (1080×1920): WhatsApp Status, Instagram Stories.
- **Feed 4:5** (1080×1350): Instagram, Facebook, LinkedIn.
- **Publicación 16:9** (1600×900): X, Threads, previews de enlaces.
- Tarjeta de **CUENTA + DATOS** con QR: comparte los datos de cobro como
  imagen escaneable (logo del banco, bandera del país, líneas exactas).

### Bancos de Colombia, México y EE. UU. con logos reales
- Catálogos actualizados (12 CO · 9 MX · 10 US) con logos de Wikimedia
  Commons normalizados a 256×256. `BankBadge` con teja blanca + hairline.
- **Routing ABA (9 dígitos)** en transferencias de EE. UU.; validación y
  avisos suaves por país (CLABE 18 en MX, cédula 6-10 en CO, cuenta 20 en VE).
- Cuentas **agrupadas por país** con bandera + nombre.

### Cálculo Cashea con niveles reales
- Niveles 1-6 de la FAQ oficial: 60/50/40 % inicial · 3-12 cuotas máximas.
- Selector de nivel + chips de inicial/cuotas para cálculo manual.
- Calendario de pagos (inicial + cuotas quincenales).

### Ver Tasas sin barras
- VeSparkline (línea) sustituye a VeBars — pedido del dueño.
- Etiqueta «Ayer» con el DÍA real (v44 del remoto: ya no dice «ayer» a
  una cifra de hace 2-4 días).

### Análisis: selector BCV / Paralelo
- Cuando las series NO comparten fechas, se ve UNA por vez con chips
  BCV/Paralelo; «Ambas» solo cuando ambas tienen datos.

### Paleta blanco + azul gris
- Claro: fondo #F7F9FC, tarjetas #FFFFFF, tinta #111827,
  primario #1F4E79 (azul-gris profundo), borde #D5DEE9.
- Oscuro: grafito azulado (#0B0F17 / #111827 / #2A3850).
- `primaryForeground` claro = blanco (el botón primario es azul, no tinta).

## v44 — Ronda diaria Goldfish EGM: el pago en Bs ya suma como Bs, no como dólares

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `9f179a9` (v43).
Registro completo en `HALLAZGOS_v44.md`; la serie HALLAZGOS quedó
completa con el backfill `HALLAZGOS_v39.md`.

- **Monto pagado (P1 ×2)**: `paidUSD` devolvía el «MONTO PAGADO» crudo —
  un ajuste de «50.000 Bs» inflaba a 50.000 $ en Tu mes, Análisis y
  Tickets. Nuevo `Purchase.paidTotalUSD` normalizado al guardar; legados
  VES se convierten con la tasa guardada de la compra (tests). Además el
  REPLACE de Ajustes conservaba el bug v43 a medias: su copia de la
  construcción borraba los pares manuales — fuera del duplicado ciego.
- **Presupuesto (P2)**: la barra del tope del Home compara USD contra
  USD (convierte el tope con la tasa viva, patrón de la Lista).
- **Robustez (P3 ×4)**: carrera del histórico del Conversor cerrada con
  token de generación; `hydrate` blindado contra un ring de notificaciones
  corrupto (ya no queda la app en blanco); el reintento rápido de 60 s
  sobrevive al callback del poller; el `HttpClient` del worker se cierra
  siempre.
- **Honestidad (P3)**: el WeekSpark etiqueta el DÍA real del punto
  (Hoy/Ayer/Lun.) en vez de llamar «Ayer» a cualquier penúltimo dato.
- **Accesibilidad (P2 ×3 + P3 ×2)**: el ✕ de las hojas anuncia «Cerrar»
  (Semantics+Tooltip); montos VES con millones ya no parten la fila ni el
  tile Cashea (FittedBox); golpe 44 en los chips de país de la
  Bienvenida; Semantics de botón en la card de Productos y los recientes
  del Inicio; padding de teclado duplicado fuera (editor de par y alta de
  cuenta).
- **Escala tipográfica (P3)**: 10.5/11.5 → 11 y 19/20 → 17; los 15 de
  Cashea se conservan (agrandamiento v42 del dueño, excepción sancionada).
- **Widget (P3)**: la línea de hora pasa AA en ambos temas (dark 5.75:1,
  claro 4.83:1) y el preview replica el valor.
- **Repo**: comentario del gate a Flutter 3.47.5, `computedHash` de
  `mobile-design` en el lock, backfill `HALLAZGOS_v39.md`. Escalados
  nuevos: ESC-4 (Release/tagging huérfanos desde v22.4 — decisión del
  dueño) y ESC-5 (política de migración para legados COP/MXN).
- **Gate visual**: 12 goldens regenerados y auditados con VLM — sin
  defectos nuevos (los artefactos señalados son preexistentes y quedaron
  verificados: scroll bajo barra fija y fuente emoji del entorno de
  goldens). La revisión Goldfish final del diff rechazó la primera vuelta
  y cazó dos bloqueantes introducidos por la propia ronda (el ciclo de
  auto-refresco moría tras el primer fetch; los chips de país se
  expandían a toda la línea) — corregidos antes del push.

## v43 — Ronda diaria Goldfish EGM: respaldo de pares manuales y cuentas por país al detalle

Revisión diaria con 2 Goldfish EGM de contexto fresco (código/config y
GUI/drift) sobre el estado `24c3f79` (v42). Registro completo en
`HALLAZGOS_v43.md`; la ronda v42 quedó documentada en `HALLAZGOS_v42.md`
(backfill) además del CHANGELOG.

- **Respaldo (P1 ×2)**: `mergeBackupData` borraba en silencio los pares
  manuales locales y el REPLACE perdía los del respaldo — ambos caminos
  conservan/restauran `manualPairRates` (tests).
- **Cuentas por país (P1+P2)**: la transferencia US ya no exige cédula que
  el alta no muestra; `accountSoftWarnings` respeta el país (CLABE MX = 18,
  US sin check de cédula); `PayAccount.tryParse` clampea países raros a VE.
- **Cobro compartido (P2)**: el encabezado/mensaje dice el TIPO del cobro —
  «Transferencia» cuando la cuenta lo es, no siempre «Pago Móvil».
- **GUI (P1 ×2 + P3)**: el swap del héroe «Cualquier par» ya no degenera el
  par a X→X; el texto del heatmap evalúa la luminancia sobre el color
  compuesto (AA real en claro); `VeCard` tiene UNA sola piel (la
  interactiva también pinta superficie+hairline); aire entre el código de
  sala y su rótulo (gate visual VLM).
- **Motor de divisas (P3 ×2)**: `eur-manual` entra al fallback de
  `resolveEur` (offline la matriz EUR vuelve a rondar) y la ruta EUR→X ya
  no repite la bandera USD.
- **Sala (P3 ×2)**: el socket UDP del invitado se cierra al dejar de
  escanear; re-chequeo de estado antes de marcar `connecting` (doble tap).
- **Documentación**: cabecera del pubspec y `version.dart` al día; README,
  GUIA_DE_LA_APP (ronda v43 + `/cuentas`), MVP-CRUD §9 (fila «Más ·
  Cuentas») y NOMENCLATURA_TASAS (tasa manual de par); `taste-llms.txt` a
  su carpeta de skill.
- **Gate visual**: 12 goldens regenerados y auditados con VLM — sin
  defectos bloqueantes; hallazgos menores aplicados (aire del código).

## v42 — Corrección integral de la app: 16 pedidos del dueño

Ronda de corrección sobre `v1.1.0-dp4-paridad` con revisión Goldfish EGM
de entrada (código, sala P2P, divisas, cuentas, imágenes, GUI) y gate
visual de contraste/accesibilidad. Todos los pedidos del dueño quedaron
atendidos; los hallazgos y su reparación se resumen abajo.

- **Imágenes para compartir (1)**: el conversor elige el formato según el
  destino — chat 1:1 (1080×1080), estado/historia 9:16 (1080×1920) e
  Instagram feed 1:1. Nueva `StoryConversionShareCard` con la misma marca;
  `renderOffstagePng` acepta alto lógico.
- **Espacios y contraste (2 · 3)**: `VeBtn` encoge su etiqueta en vez de
  partir en dos líneas; la barra de Lista ya no deja bandas muertas;
  tokens zinc con más separación papel/tarjeta y bordes de control
  visibles; `VeCard` siempre pinta superficie + hairline (Presupuesto y
  héroes ya no flotan como texto).
- **Cuentas por país (4)**: Cuentas se muda a «Más» (ruta `/cuentas`,
  deep link viejo redirige). El alta elige país (VE · CO · MX · US): banco
  del catálogo local, campos y validaciones propios, insignia por color de
  marca. `PayAccount.country` viaja en el respaldo.
- **Errores y registros (5)**: `VeLog.install()` engancha
  `FlutterError.onError`, `PlatformDispatcher.onError` y `runZonedGuarded`
  en el arranque; los stacks ya no se pierden y el buffer se exporta como
  texto para un reporte.
- **Sala en vivo (6)**: `setMode` ya no muta una sala viva; el modo viaja
  como argumento al `join`; `welcome` entrega `roomId` (el invitado vuelve
  a tener QR), el QR lleva `IP:puerto` del anfitrión WiFi, `leave()` cierra
  el saludo pendiente, `startScan` captura errores de plugin y el host
  ignora `room_error` de peers. El lobby pone el modo ANTES de crear/unirse
  y las hojas reservan el teclado.
- **Historial (7)**: botones de exportación con etiqueta en una línea.
- **Calendario y gráfica (8)**: cada día del heatmap lleva su número con
  tinta según luminancia; la gráfica se pinta si CUALQUIERA de las dos
  series tiene datos y la brecha tolera ±1 día (BCV no publica fines de
  semana).
- **Presupuesto (9)**: misma maquetación de tarjeta que agregar producto.
- **Lista (10)**: el selector de moneda de cálculo sube junto al total.
- **Cashea (11)**: chips compactos sin renglones vacíos y tiles de 100 px
  con cifra de 15.
- **Todas las conversiones (12)**: la matriz completa resuelve por arista
  directa, cruce por USD o tasa manual de PAR («1 COP = X VES»); EUR tiene
  arista manual propia y la manual USDT ya no rompe `unitsPerUSD`.
- **Ver Tasas (13)**: héroe «Cualquier par» con dos divisas, tasa efectiva,
  origen (directa/cruzada/manual) y editor simple de par; lista de tasas
  propias de par.
- **Productos (15)**: lista de cards; las gráficas viven solo en la ficha.
- **Personalización (16 · 10)**: Ajustes → Apariencia elige la tarjeta
  principal del Inicio (Tasa · Tu mes · Actividad); `Settings.homeCard`.

## v41 — Ronda Goldfish EGM: la sala blindada y el gate visual con oscuro

Revisión de 5 Goldfish EGM con contextos frescos (49 hallazgos: código ·
configuración · dependencias/permisos · visual/accesibilidad · zoom-out).
Registro completo en `HALLAZGOS_v41.md`. Scanners del propio repo de
entrada: flutter-unslop 37/100 · craftlint FAIL 80/WARN 54/REFLEX 1013.

- **Sala · estrella sobre el relay (P1)**: el servidor lista-sync ya no
  difunde `room_event` de cualquiera: solo el TITULAR difunde a todos; un
  invitado le habla SOLO al anfitrión (que valida y reenvía 1:1) — y con
  el anfitrión VIVO ni un `host_transfer` fraguado se entrega: queda como
  reclamo en espera que solo se ejecuta cuando el titular cae (revisión
  de diff pre-push: ataque reproducido y cerrado). El anfitrión ignora
  eventos de gobierno forjados y no obedece mutaciones de no-miembros —
  con el roomId (público) ya nadie vacía ni secuestra la sala.
- **Sala · relevo honesto (P1)**: el relevo por silencio (> 30 s) pasa a
  ser EXCLUSIVO del modo Servidor (donde el relay re-enruta y el
  `host_transfer` entrega la titularidad); en Cerca/WiFi/Bluetooth la
  topología estrella no puede repartirlo: la sala cierra con `host_lost`
  honesto en vez de partirse en silencio.
- **Sala · salas cercanas de Cerca viven (P1)**: el aviso de Nearby
  recupera la identidad `r` (roomId) — desde v36/F12 la lista de salas
  cercanas quedaba SIEMPRE vacía en Cerca.
- **Sala · outbox sellado (P2)**: la cola viaja marcada con su roomId —
  al reconectar solo sale lo de ESA sala; lo de otra se descarta con
  rastro (antes: la cola de una sesión muerta se disparaba contra la
  próxima sala). Typing por id (homónimos ya no encienden juntos);
  `room_full` con el cupo real; `online` muerto fuera.
- **Servidor**: `allowEIO3: true` — la app habla socket.io 2.x (engine.io
  v3) y el handshake contra server 4.x moría «Unsupported protocol
  version» (smoke 9/9 con el cliente real de la app); lockfile del
  servidor + `start:node` para Node ≥ 23.6.
- **Accesibilidad AA**: golpe 44 en el toggle de precisión del Conversor
  (~22) y en los CTAs de recuperación (Reintentar del banner y acción del
  toast, ~19); ChipTag retirado — sus 6 selectores migrados a VeChip del
  kit (44 + Semantics); fila de periodos del Historial sin clamp de 30;
  puntos de la Bienvenida visibles (1.17:1) con golpe 44 y Semantics;
  placeholder de la paleta y texto del sidebar de búsqueda a AA.
- **Gate visual (VIS-27)**: los goldens ya corren TAMBIÉN en oscuro (los
  P1 dark de v40 eran invisibles para el gate) + Sala Viva, Ajustes e
  Historial reales (antes stubs) — 12 capturas auditadas con VLM.
- **Config/estándares**: CI y Build en Flutter 3.47.5 (portada la
  decisión de main; §4.16 corregida: la stable 3.50 deprecó
  material.dart), rama muerta «safe/» fuera de los workflows, PR hacia
  la rama activa también corre gates; `enableJetifier` y wrapper `-all`
  fuera; `.gitattributes` (LF determinista de los .sh), `.editorconfig`,
  dependabot de actions; splash real de Android (drawable-v21) y web
  con el papel EXACTO del tema (#FAFAFA/#08080A); iOS con sus llaves NS*
  y «ValoraVE»; skills-lock 67/67 con hashes verificables (57
  regenerados).
- **Limpieza**: cupertino_icons (0 usos) y 7 assets muertos (~112 KB por
  build) fuera; SpaceGrotesk w600→w700 en 3 sitios (renderizaba Bold en
  silencio); tres componentes muertos del kit fuera (SectionTitle,
  SegmentedChips, SheetHeader); tooltips en los steppers de la Canasta.
- **Docs/bitácora**: la ronda v38 restituida (sección en CHANGELOG +
  líneas v38/v34 en la bitácora — el ZOO-4 de v40 quedó a medias);
  divulgación de endpoints COMPLETA (Frankfurter, CoinGecko, CalculaYa);
  PROTOCOLO_SALA con los DOS formatos reales de anuncio + modelo de
  amenaza con la estrella; MVP-CRUD §3/§6/§9 al día (relevo servidor,
  outbox sellado, «Cuentas y cobro»).

Versión 1.18.0-beta+64 · visible 41 · analyze 0 · 405/405 · gate VERDE
(smoke del relay 10/10 · revisión de diff pre-push corregida)

## v40 — Ronda Goldfish EGM: la v38 aterrizada, acceso y accesibilidad

Revisión de 4 Goldfish EGM con contextos frescos (85 hallazgos: código ·
escritura es-VE · visual/accesibilidad · zoom-out). Registro completo en
`HALLAZGOS_v40.md`. Hallazgo estructural: la ronda v38 quedó FANTASMA
(declaró ~40 correcciones que nunca llegaron al código) — esta ronda las
recupera todas y blinda los frenos que solo existían en mensajes de
commit.

- **Sala · acceso (P0)**: el roomId de la invitación (QR/deep link) LLEGA
  al `join` — antes se descartaba y NINGÚN transporte encontraba la sala
  («No se encontró esa sala» siempre).
- **Sala · servidor**: `lista-sync` reescrito como RELAY puro (un solo
  protocolo: el del teléfono del anfitrión); unión manual por código con
  `codeHash` (SHA-256 — el código jamás viaja al relay); `create_room`
  sobre sala viva → `exists`; `ServerLink` lanza cuando el handshake
  falla (sin salas fantasma «En vivo») y sin sockets zombis.
- **Sala · continuidad**: el relevo ya no parte la sala con ≥2
  co-propietarios (el `host_transfer` reinicia el reloj del vigilante) y
  el PIN sobrevive al relevo; RNG seguro para códigos y PINs; el
  anfitrión valida parches/listas ANTES de aplicar y retransmitir.
- **Sala · UX**: circuito «escribiendo…» completo de punta a punta; el
  visualizador no muta la Lista (la UI lo avisa); el outbox cumple §6
  (el anfitrión encola sin enlace, sin fugas entre salas).
- **Escritura es-VE**: la tanda v38 B (28 correcciones) aterrizada de
  verdad + 29 hallazgos nuevos — plurales condicionales, «Agregar»,
  «Pago Móvil», «Modo sin conexión», «p. ej.», controles reales citados.
- **Accesibilidad AA**: el toast era invisible (icono y acción a 1.00:1);
  el QR de la Sala Viva era inescaneable en oscuro (1.17:1); checkbox,
  toggle y teclas del PIN con golpe de 44; foco de CodeCells visible;
  danger, placeholders e ítems marcados a AA.
- **GUI**: rescates del kit aterrizados (píldora de versión en Más,
  divisores entre KPIs, tiles de cuotas en Cashea, Legal en lenguaje Ve
  con los 4 transportes) + chip «Completo» en Ajustes (A-6) + el único
  gradiente decorativo fuera.
- **Docs y contrato**: PROTOCOLO_SALA a v40 (8 caracteres, PIN 3-4,
  codeHash, continuidad), README (conversor sin notas/recientes, permisos
  completos, sin AAB), MVP-CRUD §2/§9 a la realidad v39/v40, GUIA al día,
  skills-lock 67/67 con convención de hash, CI sin pasos duplicados y el
  **paso 4/4 del gate**: drift de versión (cabecera ↔ version: ↔
  visible = build − 23).

Versión 1.18.0-beta+63 · visible 40 · analyze 0 · 401/401 · gate VERDE

## v39 — Lista clara y Sala en vivo reconstruida

Requerimientos de rediseño del dueño sobre la Lista (captura, cierre,
presupuesto, Cashea) y reconstrucción de la Sala en vivo (código de 8,
2FA de emojis, rangos con co-propietario, relevo y fidelidad de datos).

- **Lista · captura**: un SOLO punto de entrada — el input de alta
  rápida (tipo búsqueda) se retiró; la captura manual vive en su propia
  tarjeta (nombre · cantidad · precio + moneda · tienda · escáner).
- **Lista · barra inferior**: «Cálculo Cashea» toma el puesto de
  «Dividir cuenta» (el reparto vive SOLO dentro del checkout);
  «Cerrar compra» limpio y estático, sin monto, del mismo tamaño que su
  gemela.
- **Lista · tope de gasto**: rebranding completo del «presupuesto» →
  «Tope de gasto del mes»: input + moneda + «Fijar tope» a la vista
  (sin hoja intermedia), chips de montos, barra y estado sin cortes.
- **Lista · Cashea**: «Modo Cachea» pasa a ser «Cálculo Cashea» en toda
  la interfaz y los textos (es un cálculo de inicial + cuotas, no un
  «modo»).
- **Sala · código**: EXACTAMENTE 8 caracteres alfanuméricos (A-Z · 0-9),
  escritura directa de teclado en 8 celdas con avance automático
  (`CodeCells`); sin candados ni ruedas; misma verdad en app y servidor
  lista-sync.
- **Sala · 2FA opcional**: PIN de 3 o 4 emojis; el anfitrión elige
  longitud y generación (aleatoria o manual con `PinPickPad`).
- **Sala · lobby reconstruido**: ÚNETE (centrado, celdas) y CREA
  (formulario) en paneles fijos y diferenciados; la hoja de unirse por
  invitación (QR · deep link · sala avistada) nunca autocoloca el código.
- **Sala · rangos**: anfitrión · co-propietario · editor · visualizador;
  el propietario expulsa y cambia rangos desde la hoja de gobierno.
- **Sala · continuidad**: si el dueño sale, la sala se ENTREGA al
  co-propietario (traspaso con la sala completa, esperando cada envío);
  si enmudece (> 30 s), el primer co-propietario la reclama — no cae.
- **Sala · datos**: misma base de caracteres — el nombre del ítem viaja
  EXACTO, sin transformaciones (validación sí, reescritura no).
- **Sala Viva reconstruida**: tarjeta hero con nombre editable (solo el
  propietario) + QR + código + PIN; gobierno por persona en hoja;
  salida de una pieza (entregar / cerrar / salir).
- Base: referencia huérfana a `quickAmounts` del turno anterior fuera.
- Verificación: analyze 0 · suite verde · quality gate VERDE.
- Versión 1.18.0-beta+62 · visible 39.
