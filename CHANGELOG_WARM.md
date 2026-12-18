# Changelog


## v54 — Ronda diaria EGM: la atribución honesta, el tope que por fin existe y el pulido AA

Ronda Goldfish de contexto fresco (tres auditorías en paralelo: código y
lógica · GUI y accesibilidad · drift documental, dependencias y permisos)
sobre el cierre v53 — 24 hallazgos, 22 aplicados. **(1) LISTA HONESTA:**
en sala, marcar un ítem atribuye el NOMBRE de quien lo marcó (era
«marcó Yo» para cualquier par); el checkout ya no pinta «0,00 USD»
decorativo — la línea sin tasa dice «sin tasa» y el pie avisa «Sin tasa
viva para COP: N ítems no suman al total en USD» antes de guardar; el
Cálculo Cashea RESPIRA en USD cuando la tasa de la divisa de cálculo
está muerta (antes la hoja moría con «Agrega productos» y el carrito
lleno). **(2) SALA QUE CUMPLE:** «Cerrar sala» del anfitrión sin
co-propietario CIERRA de verdad (`closeRoom` difunde `room_closed` —
antes los invitados leían «Se perdió al anfitrión» tras una caída de
socket); el tope de 120 ítems que el protocolo heredó del servidor
EXISTE ahora (`kRoomListCap`: el anfitrión rechaza `item_add` y
`list_replace` fuera de techo con `room_error list_full` — el mensaje
ya estaba en el transport y era inalcanzable); en modo Servidor sin URL
el fallo es temprano y honesto («Pega la URL de tu servidor», nada de
cortinas eternas sobre un `ServerLink('')`); los dispositivos
emparejados por Bluetooth se llaman por su nombre («Dispositivo
emparejado · Audífonos», no «sala pública»); la invitación del deep
link EXPIRA a los 2 minutos (el QR de ayer ya no llena el formulario de
hoy). **(3) ACCESIBILIDAD AA:** la cuenta brasileña encabeza como
BRASIL con su bandera (el duplicado de la UI se quedó atrás de la
v53); la cortina de conexión es MODAL para TalkBack (scope propio +
anuncios en vivo del paso y del error); celdas del código «completa» y
«llena» a tinta plena (estaban ~2.2:1); el lado activo del Conversor
con anillo primario pleno (estaba al 28 %, ~1.6:1); la tecla del pad
crece con el textScaler y su doc vuelve a decir la verdad (h 50); la
pista del PIN cuenta («llevas 2 · son 3 o 4»); el cursor del teléfono
VE queda donde editas (patrón MoneyField); los banners de sala con la
piel completa (border 100 % + radio 16); tipografía dentro del canon
(11/13.5/17/30). **(4) DOCS SIN DRIFT:** MVP-CRUD §9 en «VE · CO · MX ·
US · BR», README con los 68 bancos reales (BR por monograma), GUIA al
día (v54, BR, suite, typos) y la cabecera de HALLAZGOS_v53 matizada.
Gate visual VLM: LIMPIO (goldens regenerados y auditados). analyze 0 ·
523/523.

## v53 — Refinamiento de la ronda del dueño: la sala honesta, la lista pulida y las cuentas de verdad

Ronda de refinamiento sobre lo entregado en v50–v52 (cada frente re-auditado
hasta el detalle). **(1) LA UNIÓN SE TOCA DE VERDAD:** el botón «Unirme»
reacciona al teclear nombre y código (el `onChanged` era un no-op y el
estado solo se evaluaba en rebuilds ajenos), la VÍA elegida en la pantalla
MANDA en el dial (antes el rótulo decía «por WiFi» y conectaba por el modo
del QR/hub), quitar el contexto de la invitación suelta el requisito de
PIN que traía, y la coma decimal del pad respeta una selección activa.
**(2) EL FALLO VIVE EN LA CORTINA:** la caja de error con «Reintentar» del
prototipo era código muerto (nadie le pasaba `error`) — ahora la fase de
fallo la usa, «Cancelar» corta de verdad (un `join()` tardío ya no toca la
UI) y la pantalla se auto-corta si el guardián baja el controlador con el
transporte mudo colgado. **(3) PASOS HONESTOS:** el creador por fin ve
«Generando el código · Abriendo el canal · Esperando invitados» (el
adivino por longitud pintaba SIEMPRE los del invitado) y el overlay ya no
crashea al mostrarse (Positioned dentro de AnimatedSwitcher — bug latente
que ningún test/golden había destapado). **(4) EL HUB NO MIENTE:** el error
de ESCUCHA tiene su canal propio (un «Te sacaron de la sala» ya no se
pinta como error de radio), `stopScan` se lleva las salas avistadas (nada
de «Unirse» a anfitriones muertos) y en modo Servidor no existe el botón
«Escuchar» (el relay no anuncia — la sección lo explica). El sello
«Sincronizado» dice la verdad: ámbar «Sincronizando…» con cola pendiente o
enlace caído. **(5) LISTA:** el editor de ítems y el autocompletado de
tienda ganan etiquetas flotantes (el término «Producto» unificado con la
captura), el tope dice «Marcados» (chocaba con el «N ítems» del héroe),
sus chips hablan la divisa («500 Bs», montos con sentido por país), el
tope lleva la misma piel de tarjeta que el héroe (radio 16), «Vaciar»
confirma antes de desnudar la lista y el total del Cálculo Cashea también
viaja con su moneda. **(6) CUENTAS DE VERDAD:** teléfono VE formateado EN
VIVO «0414-123 4567» + aviso suave de prefijo no-móvil, pasaporte
alfanumérico (P-VA123456, teclado de texto), RIF para J/G en vez de «C.I»,
la cuenta de EE. UU. sin el «Corriente» heredado de Venezuela, CO agrupa
sus cuentas largas y **BRASIL entra al alta** (CPF · CNPJ legibles,
agência, catálogo con Nubank/Itaú/…, respaldo sin remapeo a VE). **(7)
CONVERSOR:** el par manual del usuario dice su nombre («Manual VES/USD»,
sello «tu tasa manual», tinta manual — antes la CLAVE cruda y la frescura
del tablero vivo), hint neutro en ambos campos, el sello de frescura cede
antes que desbordar y el punto USDT manual del Promedio es visible y
elegible. Gate visual VLM: LIMPIO (5 goldens regenerados y auditados).
analyze 0 · 515/515.

## v52 — La sala vuelve a funcionar y viste el prototipo del dueño

Ronda del dueño sobre su encargo en cinco frentes. **(1) EL BUG DE LA
SALA (raíz v19, encontrada con su guía «revisa cómo funcionaba antes»):**
la unión MANUAL por código JAMÁS tocaba al anfitrión — el dial de Cerca
y WiFi solo casaba por roomId desde la separación identidad/credencial
de v19; ahora cualquier sala pública del modo es candidata y el
ANFITRIÓN valida el código en el `hello` (punta a punta probado con
ServerSocket real). **(2)** El «conectando» JAMÁS es eterno: guardián que
corta solo con `leave()` + error honesto — «la sala queda cargando
indefinidamente sin recuperarse» ya no existe. **(3)** El QR y el deep
link SOLO LLENAN la pantalla de unirse (jamás entran solos, sin hojas
extra — orden del dueño). **(4) Lista:** el CÁLCULO SUBE ENCIMA del total
en la MISMA tarjeta (prototipo V1 «unidos» — de tres evaluados por skin
de diseño + accesibilidad), la denominación VIAJA con la cifra
(«219,06 Bs» + «≈ 6,00 USD» textual) y la tarjeta ES tan ancha como el
contenedor de captura (el padding del ReadWindow la metía 28 px desde
v29); los inputs ganan ETIQUETAS FLOTANTES que sobreviven al tecleo.
**(5) El prototipo visual del dueño sobre las pantallas de la sala:**
hub (modo segmentado · dos puertas · salas cercanas con radar y escucha
explícita), Unirse (8 celdas en dos grupos · vía · overlay de pasos con
reintentar), Crear (interruptores + PIN en vista previa) y Sala Viva
(código grande XXXX-XXXX · chips de meta · QR desplegable con PNG ·
personas con gobierno · lista compartida con alta rápida) — más el
banner de sala activa encabezando la Lista. Gate visual VLM: 15/15
LIMPIO (3 capturas nuevas de sala). analyze 0 · 498/498.

## v51 — Ronda diaria Goldfish EGM: el histórico del Conversor vuelve a decir la verdad

Ronda Goldfish (3 contextos frescos y read-only) sobre la v50 del
dueño — su código nuevo concentró los hallazgos. **(1) El modo
histórico del Conversor** («Ayer»/«Fecha») hereda los PUNTOS del
promedio y los pares manuales del contexto vivo (antes re-derivaba con
los DEFAULT: la cifra contradecía tu configuración) y el punto USDT
cae al LIBRO LOCAL cuando la serie remota no existe — antes lanzaba y
el Promedio de «Ayer» era solo-BCV con red y (BCV+USDT)/2 sin red, dos
verdades para el mismo día. El sello de frescura del histórico dice el
DÍA de la tasa («tasa del 12-dic-2026»), no un «hace X min» del
tablero vivo. **(2) El RFC de México vuelve a ser TECLEABLE** — el teclado
numérico de la mejora VE/CO no tenía letras y el campo quedó
inservible (solo pegable). **(3) El Promedio respeta la CANCELACIÓN**
(selecciona solo si GUARDASTE puntos; `showAvgPointsEditor` devuelve
bool) y su lápiz anuncia «Editar puntos del promedio»; «⌫» anuncia el
borrado ANTES DEL CURSOR (contrato v50). **(4) Divisas honesto**: el
error «sin snapshots» ya no se pinta sobre una gráfica USDT local que
SÍ tiene datos. **(5) Golpe 44** en el «Agregar» de la galería de
widgets (era un FilledButton crudo a 34 px). **(6) El nativo del
widget ya no promete el «Paralelo»**: la description del picker y el
texto inicial del preview dicen «referencia USDT» / «USDT —», y los
recursos huérfanos de la familia retirada salieron (2 strings, 4
colores, 2 PNG). **(7) `spikeWatch` purgado de ids retirados cae al
default** («Picos de tasa» no muere en silencio con la alerta ON;
`parseSpikeWatch`, mismo patrón que `parseAvgPoints`). **(8) Higiene y
drift documental de la v50 cerrado**: `deriveUsdtVesFromGlobal` muerta
fuera (con su no-op y su grupo de test), 8 comentarios de la era
paralelo alineados, y MVP-CRUD (§3/§5/§9/§12/§13), README, GUIA,
docs/NOTIFICACIONES, docs/NOMENCLATURA y las descripciones web ya
saben que el mercado vive en USDT y que «De/A» se retiraron (el
9.º comentario: el detalle de la fuente EUR ya dice «Dólar BCV»). Suite
480/480 (16 tests nuevos en `v51_test.dart` − 3 del grupo de la
derivación retirada) · analyze 0 · gate visual con VLM LIMPIO (4
goldens cambian: 3 saludos por hora del día + 1 código de sala
aleatorio — ninguno por diseño).

## v50 — Orden del dueño: fuera «Paralelo», Promedio propio y «Dólar BCV»

Ronda con las decisiones del dueño sobre la paridad de la app. **(1)**
Las tasas **«Paralelo» se retiran** (VES y EUR — las conocidas por ese
nombre, no la categoría «Mercado»: la referencia del mercado vive en la
**P2P USDT**, que se queda): motor (`RateSource`), ingesta (`board.dart`
ya no ingiere la fuente paralelo de DolarAPI ni la arista EUR paralela,
y la derivación Bs/USDT se retiró con su insumo), metas de tasa (la
«Paralelo» se fue con su fuente), brecha (ahora Dólar BCV ↔ USDT),
widgets de pantalla (Dólar BCV con secundario USDT; «Paralelo» y
«Brecha» retirados del manifest y sus layouts borrados), Análisis
(ancla Divisas con la serie USDT local de snapshots) y atajos. **(2)**
El **Promedio es NUEVO y del usuario**: ya NO calcula (BCV+paralelo)/2 —
el usuario **elige los puntos a promediar** (Dólar BCV · USDT · Manual)
desde el lápiz de la fila Promedio (`showAvgPointsEditor`, `avgPoints`
en settings con default honesto, `avgVes()` promedia solo los vivos). **(3)**
**Rebranding**: «BCV» a secas ya no existe en la UI — **«Dólar BCV»**
(fuentes, alertas, tour, bienvenida, leyenda, Análisis, atajos, canal). **(4)**
**Conversor**: el selector de tasa dice «Tasa:» al lateral y su sello de
actualización vive SIEMPRE presente («sin tasa» solo cuando la fuente no
tiene dato — antes mentía con los inputs vacíos); sin «De»/«A»; el teclado
usa **todo el ancho** en una franja separada del contenido con hairline
superior; y la lógica respeta el **cursor** (inserta y borra EN el cursor,
no «el último» a ciegas). **(5) Cuentas calibradas con la operación real**
(verificado contra las guías públicas de Pago Móvil y la tabla IBP del
BCV): tipo de documento elegible (VE V·E·J·G·P · CO CC·CE·NIT·TI·PA),
banco con su **código de la red bancaria** («Banesco · 0134»), concepto
OPCIONAL del cobro y lectura facilitada de los datos («C.I:
V-12.345.678» · «0414-1234567» · cuentas agrupadas de 4 en 4). **(6)**
El generador de imágenes comparte en los **estándares de compartir**
(chat 1:1 e historia 9:16 — feed/post siguen respondiendo en el motor
pero ya no se ofrecen: no es un publicador a redes) y la tarjeta de
cuenta comparte la **misma Visual de Cuenta** que la de monto (mismo
marco, marca, encabezado, filas y pie). Suite 467/467 (14 tests nuevos
en `v50_test.dart`) · analyze 0 · gate local verde.

## v49 — Ronda diaria Goldfish EGM: el invitado Bluetooth vuelve a oír

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `b9afbf1`
(v48, CI/Build verdes). Registro completo en `HALLAZGOS_v49.md`.

**Código (7):** el invitado BT vuelve a oír — el stream de eventos del
plugin se instancia UNA VEZ: los listeners temporales de
`connectToHost` (bond/connect) dejaban el `sink` único del plugin
nativo a null al cancelarse y el welcome jamás llegaba — el invitado
caía a «El anfitrión no respondió» con la sala viva al otro lado y el
watchdog cerraba con `host_lost` (GF-A1, P1, con test de regreso por
el canal real); `emit` de BT/Cerca itera COPIA de pares — un
peerClosed en plena difusión ya no lanza ConcurrentModificationError
ni aborta el broadcast a medias (GF-A2, P3); el hub LAN DRENA todos
los datagramas pendientes — una ráfaga de anuncios ya no queda
diferida hasta el próximo (GF-A3, P3); el respaldo semanal OMITE un
store vacío — si hydrate cae al blindaje, la retención ya no borra los
respaldos buenos con uno vacío y el dueño ve el aviso (GF-A4, P3);
`flushOutbox` captura el enlace localmente — leave() en pleno drenaje
ya no lanza null-check en un futuro unawaited (GF-A5, P3); el
comentario del test v48 ya no invierte la regresión COD-1 (GF-A6,
P3); y hallazgo encontrado por la propia red de seguridad de la
ronda: el log exportado vuelve a ser LEGIBLE — talker 5.x no
sobreescribe `toString()` y el visor de Diagnóstico mostraba
«Instance of TalkerLog» en cada línea; ahora usa
`generateTextMessage()` (GF-A7, P2).

**GUI/AA (2):** el trigger de `VeSelect` (el campo «Banco» del alta de
cuenta — único trigger del kit sin rol) anuncia `button` a TalkBack
(B-1, P2); el peso de la galería de Tickets usa coma decimal es-VE —
«0,5 MB», era la única cifra de UI con punto (B-2, P3).

**Higiene (2):** los jobs de CI/Build ganan `timeout-minutes`
(25/10/10/15) — un paso colgado ya no retiene el runner 360 min
(C-1, P3); el comentario de `banks_ve.dart` ya no dice que CO/MX/US
pintan monograma cuando desde v44 llevan logos reales con fallback
(C-2, P3).

Goldfish final del diff: **APROBADO**. Gate visual: 12 goldens
regenerados — 11 idénticos byte a byte y `sala_viva_dark` por su
regeneración aleatoria documentada (**VLM: LIMPIO**). Suite: 450/450
(10 tests nuevos en `v49_test.dart`, incl. el que destapó GF-A7).

## v48 — Ronda diaria Goldfish EGM: la sala P2P vuelve a ser honesta byte a byte

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `ecbfc45`
(v47, CI/Build verdes). Registro completo en `HALLAZGOS_v48.md`.

**Código (4):** el hub BT re-añade SIEMPRE la cola tras `takeBytes` —
un `welcome`/traspaso con lista poblada (> 8192 B, el `read()` nativo)
se perdía EN SILENCIO porque el chunk sin ningún `\n` destruía el
fragmento y el invitado caía a «El anfitrión no respondió» con la sala
viva al otro lado (COD-1, P2, con test de regreso real); Cerca
decodifica los bytes del par como UTF-8 — `String.fromCharCodes`
convertía CUALQUIER acento en mojibake («Café» → «CafÃ©») en ambos
sentidos, violando §6 «misma base de caracteres» (COD-2, P2); el
`item_add` remoto entra CON SU ID — caer a `addToCart` absorbía el
renglón por nombre+precio, perdía el id del autor y los
`item_update`/`item_remove` granulares quedaban mudos para el otro lado
(COD-3, P3); el respaldo semanal automático deja rastro `VeLog.w` al
fallar — disco lleno o permiso revocado ya no es silencio total
(COD-4, P3).

**GUI/AA (3):** el selector de tasa del Conversor — la ÚNICA vía a
«Fuentes de USD → VES» desde allí — anuncia su rol `button` (gemelo
`_SelectorTasa` de la Lista; sin label: el texto visible ES el estado)
(B-1, P2); el rango de Análisis y el «Tipo de cuenta» de Cuentas pasan
de una fila táctil real de 28 px al golpe 44 de sus gemelos H-22/H-39
(B-2, P2); los ListTile crudos de exportación (formatos y salidas),
Actualizaciones (release y la CTA de descarga del APK) y las opciones
de tienda del editor anuncian rol y acción (B-3, P3).

**Higiene (1):** el `.gitignore` cubre `.env`, `.env.*`, `*.env` y
`.secrets/` (con `!.env.example` del GF final) — la convención más
común para colar un token ya no queda commiteable (DEP-1, P3).

Goldfish final del diff: **APROBADO** (verificación hunco por hunco;
0 regresiones, prohibiciones AGENT.md limpias; único menor aplicado:
`!.env.example`). Gate visual: 12 goldens regenerados — SOLO
`vg_movil_analisis` cambia por el fix real (diff de píxeles
y 142-432 = rango a 44 + desplazamiento ~12 px; **VLM: LIMPIO**) y
`sala_viva_dark` por su regeneración aleatoria documentada. Suite:
440/440 (5 tests nuevos en `v48_test.dart` + adaptación que conserva y
refuerza la aserción del segmented a 44).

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
