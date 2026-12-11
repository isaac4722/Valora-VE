# Changelog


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

## v38 — Escritura es-VE y código muerto (ronda a medias, restituida)

> Nota v41 (ZOO-1): esta sección se restituye — la ronda v38 declaró
> ~40 correcciones pero solo la tanda A aterrizó; v40 recuperó el resto y
> documentó el caso (HALLAZGOS_v40). Aquí queda lo que SÍ aplicó la ronda
> y las tandas B/C tal como v40 las aterrizó de verdad.

- **Escritura es-VE (tanda A · 28 hallazgos)**: plurales reales (1 ítem ·
  1 persona), «vuelve a intentarlo», «Modo Cashea», «lista» no «carrito»,
  «Pago Móvil», «Leídos», «p. ej.», «Regístrale el precio primero»,
  «Buscando tasas…», Tickets con controles reales, «MONTO PAGADO
  (OPCIONAL)», onboarding con nombres completos, nomenclatura unificada
  (Agregar · Productos · EUR Oficial).
- **Código**: guardia `mounted` tras IO; código muerto fuera (setNumMode,
  quickAmounts, quickAdjustments, edgeName, kSeedBoardNote — el modelo
  queda para round-trip de respaldos); chip «Completo» (6) en Ajustes;
  fuera recientes/notas del Conversor.
- **SSE y enlaces**: `normalizeSsePayload` (el tablero acepta el payload
  real de cada proveedor); umbral de metas → `/productos`; deep link
  `/sala-viva`; fallback del héroe del Inicio.

Versión 1.18.0-beta+61 · visible 38 · analyze 0 · 383/383 (bump y cierre
reales en el historial git de la ronda; el registro de bitácora faltante
se restituye en v41)

## v37 — Conversor: una línea, todas las tasas y compartir imagen

Ajustes ordenados por el dueño sobre el conversor. Registro en
`HALLAZGOS_v37.md`.

- **Selector**: una sola línea — `BCV` a la izquierda y `hace instantes` a
  la derecha; nada de conversión afuera. El resultado vive en los campos.
- **«≈» fuera**: se eliminó la línea de cifra exacta y sus variables.
- **Swap**: fila de 56 px; el botón 44×44 respira y no colisiona con los
  inputs.
- **Todas las tasas del par**: la hoja muestra BCV, Paralelo, Promedio y
  Manual en USD→VES (antes solo la del plan); en puentes muestra las
  fuentes de cada tramo.
- **Precisión**: «Redondeo / Preciso» en la cabecera, junto al título.
- **Compartir**: solo genera la imagen PNG; el texto queda en Copiar.
- **Identidad visual**: selector, campos y swap comparten la piel
  superficie + hairline + radio de la app.
- Verificación: analyze 0 · 381/381 · quality gate VERDE · gate visual 6/6.
- Versión 1.18.0-beta+61 · visible 38.

## v36 — F1..F12 del dueño: conversor claro, tasas ISO, sala segura

Ciclo de doce frentes ordenado por el dueño sobre la rama dp4. El sandbox
se recicló y se perdió el clon de v35; se reconstruyó el entorno y se
**reaplicaron los hallazgos Goldfish v35** (frescura de la Lista por
`fetchedAt`, clipboard sin etiqueta duplicada, AA del nombre de tasa, pills
sin salto, Sala sin rol duplicado, plurales) junto con F1..F12. Registro
completo en `HALLAZGOS_v36.md`.

- **F1 Botones y espaciado**: `VeStickyBar` sin papel muerto; Bienvenida 60
  px; pies del producto simétricos; puntos acotados al hueco real.
- **F2 Selector de tasas a una línea**: nombre + `1 BASE = N QUOTE` +
  dirección si es puente + frescura; la Lista elimina «· Oficial».
- **F3 Historial en Más**: ruta `/historial`, estado y back intactos.
- **F4 Conversor**: teclas 50 px, selector a una línea, filas
  `[De/A][divisa][símbolo][monto derecha]`, swap centrado; sin scroll.
- **F5 Precisión**: «Redondeo» (2) / «Preciso» (todos), persistente.
- **F6 Fuentes y nomenclatura**: solo las fuentes del par; ISO 4217;
  `docs/NOMENCLATURA_TASAS.md`.
- **F7 Lista**: filas de una línea; tarjeta del total con la piel v34.
- **F8 Producto**: pies simétricos; hojas con inset de teclado; interior del alta agrupado en tres bloques; hero del libro con productos, metas, sin stock y tiendas.
- **F9 Análisis**: `_AnchorIntro` + «Ir a Lista» en Gastos.
- **F10 Ajustes**: «Repetir eventos» (bienvenida, tutorial, avisos, sala); grupos Básico/Personalización/Datos y eventos/Acerca; tarjeta con tile degradado y hairline.
- **F11 Notificaciones**: toque→módulo, `cancelAll`, OEM/reboot, **iOS**
  (`DarwinInitializationSettings` + permisos) y **alarma exacta** del
  recordatorio con `flutter_timezone` + `SCHEDULE_EXACT_ALARM` (fallback a
  WorkManager); `docs/NOTIFICACIONES.md`.
- **F12 Sala**: `roomId` separado del código; QR/anuncio sin código; campo
  de código vacío; **hello como HMAC-SHA256(code|pin, roomId)** y relay con
  `roomId` como clave (el relay no ve el código ni el PIN en uniones por
  QR/anuncio); `docs/PROTOCOLO_SALA.md`.
- Verificación: analyze 0 · 381/381 · quality gate VERDE · gate visual 6/6.
- Versión 1.18.0-beta+60 · visible 37.

## v34 — Ronda de errores del dueño: GUI honesta y código de colores

Ciclo de corrección ordenado por el dueño («verifica que las hayas
aplicado bien, y corrige los errores que presenta la app»), con el
registro de errores observados pantalla por pantalla. Registro detallado
en `HALLAZGOS_v34.md`.

- **Bienvenida reescrita (4 slides)**: la barra inferior es un Stack —
  los puntos van CENTRADOS sobre el eje real de la pantalla y los
  botones «Atrás/Siguiente» viven en cajas gemelas de 110 px (antes los
  puntos flotaban en el hueco entre botones de distinto ancho y se veían
  corridos en los CUATRO slides). Las opciones de tasas del tercer slide
  (leyenda de colores) viven en filas propias separadas por hairlines.
  «Global / USD» lleva la BANDERA DE ESTADOS UNIDOS — era el único chip
  con un ícono suelto. Pilares del «Lo que hace» en tarjetas delineadas
  con icono en tile tintado.
- **Fix «hace 9 horas» (en todas partes)**: el indicador de
  actualización ahora dice cuándo llegó el ÚLTIMO TABLERO
  (`board.fetchedAt`), no cuándo publicó la API (`updatedAt` — BCV
  publica 1 vez al día y el sello quedaba clavado aunque actualizaras a
  mano). Aplicado en Inicio, Tasas, hoja de fuentes y Conversor; las
  manuales conservan su propio reloj.
- **Icono del interruptor de tema centrado (ambos modos)**: el `Row`
  interno de `_VeRawButton` empaquetaba el glifo a la IZQUIERDA cuando
  el ancho está forzado (`VeIconBtn` 40×40) — centrado explícito del
  eje principal; arregla el descentrado en TODOS los botones de icono.
- **Código de colores por tipo de tasa en TODA la UI** (verde oficial ·
  rojo mercado/paralelo · naranja promedio · morado manual): el nombre
  de la tasa se pinta con la tinta de su categoría en Inicio, hoja de
  fuentes, Tasas (propias incluidas) y selector del Conversor; las
  filas seleccionadas llevan un DIFUMINADO del color que se desvanece a
  la derecha + barra de acento. **Etiquetas secundarias fuera**: el
  sello queda solo en icono (la palabra vive en el lector de pantalla) y
  el nombre va solo — «BCV», no «BCV · Oficial». `CategoryLegend`
  reescrita como leyenda del código de colores.
- **Conversor**: notas de conversión RETIRADAS (la pantalla es solo
  cálculo); el selector muestra SOLO el nombre coloreado y la fecha de
  actualización — fuera la línea «1 USD = X» que saturaba; el botón de
  intercambio es un BOTÓN de verdad: caja circular delineada 44×44 con
  superficie opaca (el hairline ya no lo «corta») y la rotación intacta.
- **Inicio**: «Tu mes» y «Actividad reciente» en TARJETAS SEPARADAS con
  la misma piel del héroe (superficie + hairline + radio 16), vacíos
  centrados y jerarquía interna (título → cifra → detalle).
- **Ajustes reescritos**: cada sección vive en su PROPIA tarjeta con
  encabezado de icono en tile tintado + título + pista — la misma piel
  de las tarjetas del Inicio. Lógica H-43 intacta.
- **Sala en Vivo reescrita**: el lobby en tarjetas — «Cómo se conectan»,
  «Tu intención» y «Salas cercanas» cada una en su caja delineada, con
  el botón «Escuchar» en el encabezado de su sección.
- **Lista rejerarquizada**: el total arriba, la CAPTURA justo debajo
  (lo que se hace todos los días), la lista viva después, y la
  configuración (cálculos · presupuesto · Cachea) y las puertas (Sala ·
  Historial, agrupadas con hairline) al final.
- Verificación: analyze 0 errores/avisos · suite al verde (gate local
  con Flutter 3.50; los 72 infos de deprecación del SDK nuevo no
  existen en el 3.47.4 del CI).
