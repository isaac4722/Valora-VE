# Changelog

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

