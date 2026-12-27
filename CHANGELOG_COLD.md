# Changelog


## v59 — Los diez ajustes del dueño: sin huella, la tasa del par y el tope que guía

Ronda de producto con DIEZ órdenes del dueño. **(1) HUELLA FUERA:** el
bloqueo biométrico se retiró por completo — `BiometricService`,
`local_auth`, la puerta al abrir la app, el candado de Cuentas y los
campos `biometricLock`/`accountsBiometric` (respaldos viejos con esas
claves cargan igual: se ignoran en silencio). **(2) LA TASA DEL PAR:** el
selector del Conversor ahora muestra la tasa del cruce «1 FROM = X TO»
con su frescura; los pares SIN conversión directa por API eligen su
tasa por TIPO — «Oficial Referencial» (bancos centrales de ambas patas
por puente USD, la Regla 2 de v58), «Mercado Referencial» (P2P USDT ·
DolarAPI mercado · tether global) y «Promedio Referencial» (VES y COP) —
o la «Manual del par» (v42); la hoja ya NO lista las patas del dólar una
por una. **(3) FECHA HONESTA:** «Mañana» se retiró del selector; los
días sin tasa propia (sábados, domingos, feriados) usan la ÚLTIMA tasa
publicada — el calendario los marca contorneados, la fila de fecha dice
«usa la del DD (última disponible)» y el sello de la fuente muestra el
día REAL del dato. **(4) PRECISIÓN:** la píldora Redondeo/Preciso del
Conversor es LOCAL (`ConverterState.precision`, default 2) y Ajustes
gana «Aplicar la precisión en toda la app» (apagada por defecto — toda
la app pinta redondeo salvo que el usuario elija otra cosa). **(5)
LIBRO VACÍO:** las 21 semillas `CATALOG_VE` se retiraron — Productos
nace limpio. **(6) TOPE QUE GUÍA:** el módulo de presupuesto SUBE sobre
la lista (limita y guía ANTES de capturar) con barra + PORCENTAJE
visible, aviso configurable de acercamiento al límite (chips 80/85/90/95
%, default 90) y pop-up al intentar agregar un producto que lo
sobrepasa («Agregar igual» · «Editar» · «Cancelar») en los cuatro puntos
de alta: captura, editor, escáner y picker. **(7) SIN ESPACIO MUERTO:**
la barra pegadiza se oculta mientras el teclado está abierto — la
franja de papel que «se desplazaba» al teclear ya no existe. **(8)
FUNCIÓN POR PAÍS:** «Cálculo Cashea» solo se muestra con país Venezuela
(el BNPL con red propia del país); para CO/MX/BR/US nada se inventa —
la app queda genérica y las Cuentas siguen visibles en todos. **(9)
HEADERS LIMPIOS:** todos los subtítulos bajo encabezados fuera —
Inicio, Lista, Productos, Historial, Tasas, Más, Ajustes, Galería,
salas y las pistas de las secciones de Ajustes. **(10) SIN LÍNEA
LATERAL:** la fila de tasa activa pierde la barra de acento izquierda —
el degradado basta. Gate visual VLM: teclado y filas limpios, sin
superposiciones; el microcopy redundante del tope («Fija tu tope
aquí…») también salió. Bump 1.18.0-beta+83 / visible 60 (build − 23).

## v58 — Sistema de tasas v2.0: la cascada por capas, la verificación y la palabra honesta

Implementación del spec «Especificación Técnica del Sistema de Tasas
Reformado (v2.0)» adaptado al estado actual del catálogo (v50: sin
«Paralelo» — la referencia de mercado del bolívar es la P2P USDT, y así
se nombra; pydolarve.org sigue caducado y queda deshabilitado como
registro histórico de las reglas). **(1) LA CASCADA POR CAPAS (§2):** cada
fuente oficial recorre Capa 1 (BCV con HTML `#dolar`/`#euro` —
verificado en vivo 18/12/2026; Superfinanciera por datos.gov.co; PTAX
Olinda de Brasil con ventana de 7 días; Banxico SIE con `Bmx-Token`
opcional por `--dart-define` que salta sin error; BCE vía Frankfurter
combinado en UNA consulta que alimenta `eur-usd` y respalda BRL/MXN) →
Capa 2 (Binance P2P con MEDIANA robusta de anuncios · CriptoYa ·
AwesomeAPI · open.er-api.com · DolarVZLA · Worker de CalculaYa ·
CoinGecko) → Capa 3 (DolarAPI, último recurso que JAMÁS pisa lo
obtenido en Capa 1) → último valor guardado. Lo obtenido en una capa
superior no se sobrescribe (§2.1), los oficiales de publicación diaria
van memoizados (10 min) para respetar cuotas, y los 4xx (rate limit
incluido) no se reintentan (§5.3). **(2) VERIFICACIÓN ANTES DE ENTRAR
(§5.2):** rango plausible por fuente (VES 10–5.000 · COP 1.500–10.000 ·
BRL 2–15 · MXN 10–40 · EUR 0,4–5.000 · tether 0,5–2), salto máximo
contra la base reciente (<24 h: un snapshot viejo no juzga el salto
acumulado de un fin de semana) y frescura ≤96 h que degrada sin
rechazar — un dato absurdo jamás contamina el tablero ni los snapshots.
**(3) ESTATUS Y TRAZABILIDAD (§5.1/§6):** cada tasa viaja con su capa
(`tierUsed`), proveedor EFECTIVO, origen, verificación y estado
(`ok` en su capa nativa · `degraded` desde respaldo · `stale_snapshot`
sirviendo el último valor guardado · `unavailable` sin datos); el
tablero resume `currencyStatus` por divisa, `overallStatus` (peor
entre divisas CON datos — la identidad USD no enmascara un tablero
vacío), `allFromSnapshot` y `tierSummary`; el conversor aclara los
cambios con la línea «Oficial referencial · puente USD» (Regla 2: solo
fuentes bancarias, nunca «Oficial» a secas, hereda el PEOR estado de
sus operandos), las filas de cotización muestran «Respaldo: proveedor»
o «Snapshot del …» cuando toca, y el banner de salud dice «Sin
respuesta de API · usando el último snapshot del [fecha]» cuando todo
vino del libro. **(4) REGLAS DE NEGOCIO (§3/§4):** `usdDerivedRate`
para toda tasa (USD→X directa, USDT/VES directa P2P, familia EUR
emparejada con su gemela oficial — nunca se mezcla un euro oficial con
un mercado no-USD), `cop-avg = (TRM + Mercado)/2` derivado LOCALMENTE
(jamás de red, §12.1 reforzada; con un solo operando devuelve ese
valor), `eur-usd` del BCE como arista oficial directa que también
resuelve `resolveEur` sin pareja, y el histórico de BRL/MXN/EUR ahora
consulta el BCE primero y AwesomeAPI respalda (§7). **(5) ALERTAS
HONESTAS (§9):** picos, metas, brecha y cambio del día solo evalúan
tasas VIVAS y verificadas — un snapshot reutilizado o un dato que
falló la verificación jamás dispara falsas alarmas. **(6) DIAGNÓSTICO
(§9):** Ajustes muestra por región el proveedor efectivo y la capa
usada («Capa 1 · oficial» …), y una sección nueva de estatus por
divisa directo del tablero vigente. **(7) HALLAZGO DEL DESARROLLO:**
el patrón `whenComplete(() => mapa.remove(key))` con cuerpo de flecha
DEVUELVE el future removido y `whenComplete` ESPERA el future que
devuelve el callback — el future removido era el propio wrapper:
auto-interbloqueo total de la cascada (con cuerpo de bloque, jamás).
Tests nuevos del sistema completo (parsers con las formas reales,
verificación, sello de capa, fusión con snapshot, Reglas 1/2/4,
resumen §6 y `resolveEur` con BCE) — suite completa en verde.

## v57 — Ronda diaria EGM: el respaldo blindado, el golpe de 44 universal y el reposo que ya no se apaga

Ronda Goldfish de contexto fresco (tres auditorías en paralelo: código y
lógica · GUI y accesibilidad · drift documental, dependencias y permisos)
sobre el cierre v56 — 21 hallazgos, 21 aplicados, 0 escalados nuevos.
**(1) RESPALDO BLINDADO:** el borde de las fotos-ticket confiaba ciegamente
en rutas de datos externos — un respaldo hostil con
`tickets/../valorave.data.hive` podía SOBRESCRIBIR la caja de datos al
rehidratar o incrustar un archivo ajeno (base64) en el respaldo que el
usuario comparte; hoy solo vale el patrón que la app produce de verdad
(punto de choke en `ticketFile`). Y el import de Ajustes corre UNA sola
verdad: el merge ya no corre dos veces y el replace se construye donde
vive (familia COD-1 apagada estructuralmente). **(2) EL GOLPE DE 44
UNIVERSAL:** el botón pequeño del kit (36 visual, 48 sitios: «Vaciar»,
pads de PIN, filtros, centro de avisos) y la píldora de fuente de
Ajustes (~30 px) eran los ÚNICOS controles sin caja de golpe del piso
del producto (§9) — hoy todos tocan en 44 sin cambiar el visual.
**(3) EL REPOSO QUE YA NO SE APAGA (AA 1.4.11):** la línea de reposo del
selector (VeSelect — la única frontera del control, selector de banco
del alta de cuentas) y el reposo de las celdas VACÍAS del código de
sala (1.21:1 sobre su propio fill) pasan al line-strong (≥3:1 sobre
papel y sobre `muted`, claro y oscuro) — el mismo apuntado que v56 dio
a los inputs y al buscador. **(4) HONESTIDAD Y ROBUSTEZ:** el
recordatorio con la app CERRADA llega ahora al centro de notificaciones
(anillo §7 completo, gemelo de metas); el par IGUAL de un respaldo
viejo se repara al revés (jamás X→X también en el parse); un id de
fuente muerta en settings de respaldo ya no clava Dólar BCV — el módulo
cae a la fuente GLOBAL (la convención del setter, ahora también en la
lectura); el cliente SSE normaliza CRLF (un servidor spec-conforme ya
no queda mudo); `addRecord` con tienda nueva persiste y notifica UNA
vez (sin estado intermedio); la cola de avisos in-app se autolimpia;
`RoomMode.from` reconoce `servidor`. **(5) GATE Y ESTANDARIZACIÓN:**
`/tasas` (Cotización) entra al gate visual → 17 goldens auditados con
VLM (LIMPIO); bits de ejecución al día (4 scripts +x, 158 archivos
-x); `ci.yml` con `permissions: contents: read` (mínimo privilegio,
era el único workflow sin bloque); comentarios «13→16 claves» al día;
test con nombre de la era v20 renombrado; nota de serie sobre el hueco
v55 (ronda del dueño, patrón v50). Suite 510/510 · analyze 0 · bump
1.18.0-beta+81 (visible 58).
## v56 — Ronda diaria EGM: la Lista honesta hasta el héroe, el alta de tasas que habla y el «Más» que vuelve a iluminarse

Ronda Goldfish de contexto fresco (tres auditorías en paralelo: código y
lógica · GUI y accesibilidad · drift documental, dependencias y permisos)
sobre el cierre v55 — 18 hallazgos, 18 aplicados. **(1) LISTA HONESTA
HASTA EL HÉROE:** con la divisa de cálculo muerta el héroe decía «0,00»
con el carrito lleno (el patrón GF-A3 de v54 llegó al checkout pero se
quedó a las puertas del héroe) — ahora dice «sin tasa»; y los ítems cuya
divisa no tiene tasa viva dejaron de sumar en silencio: la Lista avisa
«Sin tasa viva para COP: N ítems no suman al total» (con el conteo), el
mismo lenguaje del checkout. **(2) EL ALTA DE TASAS PROPIAS HABLA:**
Guardar con nombre repetido, valor inválido o tope de 8 cerraba la hoja
y la tasa simplemente no aparecía — ahora la validación se traduce a un
aviso (toast warn) y el guardado solo procede si procede; el merge de
respaldos, en el borde del tope (8 tasas / 4 cuentas), ya no cuenta como
«entradas» las que el tope descarta. **(3) LA BARRA MÓVIL VUELVE A
ILUMINARSE:** el clamp de la era de 5 pestañas dejaba Productos,
Historial y Ajustes SIN pestaña activa tras quedarnos en 4 (v55) — «Más»
vuelve a marcarse como puerta. **(4) AA 1.4.11 — EL REPOSO DE LOS
INPUTS:** la línea de reposo (la ÚNICA frontera del campo en el lenguaje
subrayado «HOJA») estaba ~1.4:1 — el token `line-strong` evoluciona a
#758AA1/#5E7188 (≥3:1 sobre blanco, papel y el fill `muted` del buscador
de salas, claro y oscuro) y VeInput, la decoración global de inputs y el
buscador la usan de verdad; los goldens se regeneraron y el gate visual
con VLM salió LIMPIO (16 capturas: entra «Más» por ambos temas). **(5)
PULIDO:** el nombre de la fuente del cálculo vuelve al canon (17) y su
línea de tasa/frescura a 11 (un 15 y un 12 que la fila plana introdujo);
la fila «Tasa de cálculo» ya no se anuncia como botón muerto en USD;
tres SnackBars crudos (cuentas ×2, pin del widget) migran al toast
unificado; la tarjeta Historia 9:16 vuelve a la tipografía del papel
(11/17/30); el preview web deja de apuntar a un checkout inexistente.
**(6) DOCS SIN DRIFT:** MVP-CRUD al día (3 cajas de Hive — la v55 dejó
el «4» en §2/§10 —, 7 rutas, fila Inicio a la realidad v34/v42 y fila
Ajustes con BR) y GUIA al estándar v56 (fuera /analisis y «registros
técnicos», Lista fila plana, suite 500, gate por goldens); comentarios
de lib/ y pubspec dejan de citar Análisis, outbox y tips como vivos; el
fixture del gate usa el id real del Promedio y la auditoría de rutas del
test ya no pinta la página de error de /analisis. Gate visual VLM:
LIMPIO. analyze 0 · 500/500.

## v55 — La limpieza del dueño: fuera lo que no hace nada

Ronda de órdenes directas del dueño sobre lo que sobraba. **(1) FUERA EL
OUTBOX DE SALA (la dependencia sobre los box de Hive):** la cola offline
no hacía nada en la práctica — se retiró entera (caja `valorave.outbox`,
`persistOutbox`, `flushOutbox` y la lógica de encolado de `_emit`); sin
enlace el evento simplemente no sale y el sello de la Sala Viva solo
mira el enlace. **(2) FUERA EL REGISTRO DE ERRORES:** el buffer talker +
el visor «Registros de la app» en Ajustes → Acerca de se retiraron
(dependencia `talker_flutter` fuera del pubspec; los errores de red
siguen siendo honestos en la UI, solo que sin buffer invisible). **(3)
FUERA TIPS Y TUTORIALES:** la bienvenida de 4 slides, el tour guiado con
coach marks, el motor de tips contextuales y sus replays en Ajustes se
retiraron — la app abre DIRECTA en Inicio con 4 pestañas y la guía vive
en la descripción de cada sección. **(4) FUERA EL MÓDULO ANÁLISIS:**
pestaña, ruta `/analisis`, paleta ⌘K y el botón «Ver análisis» del
Inicio — el shell queda en 4 pestañas (Inicio · Conversor · Lista ·
Más). **(5) LISTA, LA INTERFAZ CORREGIDA (el tope amontonado):** la
tarjeta de total se APLANA — el cálculo vive en UNA fila plana (rótulo
«CÁLCULO DE LA LISTA» + fuente con su tinta + cifra viva a la izquierda,
píldora de moneda a la derecha; sin el selector delineado con gradiente
que ponía cajas sobre cajas dentro del héroe) y el banner de la sala BAJA
a su sitio bajo la zona de captura — deja de vivir pegado al total.
Suite 487/487 · analyze 0 · gate visual VLM LIMPIO (goldens
regenerados: 4 pestañas y Lista plana).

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

## v33 — Revisión Goldfish de textos y documentación

Ciclo de corrección ordenado por el dueño («busca cualquier error o mala
escritura y arréglalo; verifica que todo esté completo; deja solo main y
la dp4»). Cinco revisores sin contexto (EGM Goldfish) auditaron README,
GUIA, contrato, verdad funcional, bitácoras, CHANGELOG completo y strings
de la UI; el elefante verificó cada hallazgo contra el código y ejecutó.
Registro detallado en `HALLAZGOS_v33.md`.

- **UI (13 strings con errores)**: «Nombre y precio válidos» (×4),
  «Zona de peligro», «desde hace más de 15 min» (banner de salud),
  «Antiácido en pastillas» (semilla; «Antiacídico» no existe),
  «Aparecen en Tasas con sus brechas», «Ya están en el libro» (×2); CSV
  con encabezados con tilde — «Código», «Categoría», «Día» — e
  importador que acepta AMBAS grafías (los CSV viejos sin tilde siguen
  entrando; test de brecha actualizado en par con el código).
- **README al día con la realidad v31/v32**: sin AAB (4 APK + ZIP con
  LEEME y checksums), descarga enlazada a /latest (decía «Release
  v1.0.2-beta»), CUATRO transportes de Sala (faltaba el Bluetooth
  clásico), módulo Más sin buscador y con 5 destinos, Ajustes como una
  pantalla por secciones, Conversor sin fichas 1-100.
- **MVP-CRUD (verdad funcional) actualizado**: §4 con la política solo-APK
  de v31 (antes ordenaba conservar el AAB), §4.10 con los 4 transportes,
  §2 con las 15 claves AppData, §8 sin `shad_theme.dart` (el archivo no
  existe) y sin RateTicker (retirado en v26), §9 al día (8 rutas del
  shell, Análisis en 4 secciones, Ajustes v32, Conversor v29).
- **AGENT.md y catálogo de skills**: 67 skills reales (decía 59), sin la
  referencia fantasma a `shad_theme.dart`, skill en femenino consistente
  («regístrala»/«instalarla»), flujo citando AGENT.md (el README de skills
  citaba un WORKFLOW.md inexistente y una carpeta docs/ retirada) y
  procedencia apuntando a `skills-lock.json`.
- **GUIA_DE_LA_APP**: «sin nube» (decía «sin servidores», que chocaba con
  el modo Servidor autoalojado), «antes de romper la línea», precisión
  real del Conversor 2/3/4/«Completo».
- **Bitácora al día**: entradas AÑADIDAS de v25 y v29–v32 (el trabajo
  existía en git pero no en PROGRESS.md), TASK-35 cerrada (su alcance
  quedó absorbido por v23–v32), rotación ejecutada (hot ≤10 líneas,
  CHANGELOG hot 3 versiones) y ortografía de entradas previas
  (APROBADOS, redirigidas, reverificada, CalculaYa).
- **LICENSE**: «PROHIBICIONES EXPRESAS» (decía «EXPRESSAS», portugués) y
  concordancia «incluidos».
- Versión 1.18.0-beta+56 · visible 33.

## v32 — GUI del dueño: soltar las esquinas

Ciclo de GUI sobre el gate visual web 390×844 (orden del dueño: franja
vacía, títulos solos, Cachea bien ubicada, sin lupa en Inicio, iconos
grandes y centrados, Sala de nuevo, Ajustes refactor). Registro detallado
en `HALLAZGOS_v32.md`.

- **Barra pegadiza SIN franja vacía** (G-1): `VeStickyBar` abraza a la
  barra de tabs — ~20 px de papel muerto eliminados en Lista/Productos/
  Historial.
- **Texto jamás microscópico** (G-2): `VeRow.sub` se envuelve en varias
  líneas a 13.5 px reales (adiós FittedBox que encogía los modos de Sala).
- **Títulos SOLOS** (G-3): Lista y Ajustes sin botones al lado del título;
  Historial vive en su fila de entrada gemela de Sala en vivo.
- **Modo Cachea BIEN UBICADO** (G-4): fila delineada a todo lo ancho bajo
  el total — icono, título, explicación, chevron; ya no una píldora suelta.
- **Header de Inicio SIN lupa** (G-5): avisos · tema · ajustes a 40/18,
  centrados contra el saludo.
- **Iconos que se ven** (G-6): `VeIconBtn` 36/17 por defecto; Escáner
  (40/18), Atrás de PushScreen (40/20), Tasas (40/18), orden de divisas,
  acciones de cuenta.
- **Sala separada y centrada** (G-7): código de invitación centrado (mismo
  eje que el QR) y puertas «Unirme/Escanear» gemelas.
- **Ajustes refactor completo** (G-8): un encabezado solo por sección con
  hint, filas planas del kit, switches Material → VeToggle, sliders con
  rótulo completo, zona de peligro sin caja, «Acerca de» en VeGroup.
  Lógica H-43 intacta.
- Verificación: analyze 0 · **380/380 tests** · gate visual verde.

## v31 — Revisión integral + exportación PDF/imágenes profesional + solo APKs

Ciclo de revisión ordenado por el dueño («verifica todo desde la Fase 0,
corrige, mejora PDF/imágenes, builds solo APK, documenta»). Registro
detallado en `HALLAZGOS_v31.md`. Incluye la **recuperación de v29/v30**,
cuyo código se perdió con el sandbox y nunca llegó al remoto.

- **v29/v30 RECUPERADOS**: la punta de la rama estaba en v28; las Partes
  3, 4 y 5 se reimplementaron desde su especificación con la suite como
  gate (332 → 380 tests verdes). Detalle por hallazgo en
  `HALLAZGOS_v31.md` (los `HALLAZGOS_v29/v30` originales se perdieron con
  el sandbox; su especificación quedó reconstruida ahí).
- **Exportación PDF/imágenes reconstruida** (`constancia_pdf.dart` +
  `VePdfFonts` + `pdfFormat`): fuentes de marca Inter/SpaceGrotesk
  embebidas (degradación honesta a Helvetica), encabezado de marca y pie
  con «Página n» en TODAS las hojas, márgenes uniformes 44 pt, tabla con
  cabecera repetida al saltar de página, y manejo de errores en tres
  capas (generación / share / imprimir) con mensajes en cristiano.
- **FIX CRÍTICO**: el PDF de la constancia estaba ROTO en producción —
  `Row(crossAxisAlignment: stretch)` dentro de `MultiPage` mide altura
  infinita y mataba `doc.save()`. Regresión cubierta por test.
- **Convención única de rasterizado**: todo PNG compartible se compone a
  360 px lógicos (tipografía real de la app) y se rasteriza ×3 → 1080 px.
  Tarjetas de marca recompuestas (antes: 1080 lógicos con texto diminuto);
  constancia a 4:5 EXACTO 1080×1350 con lienzo fijo; dimensiones medidas
  del IHDR del PNG real en tests.
- **UNA tubería de render** (`renderSharePng` → `renderOffstagePng`):
  boundary a prueba de keys compuestas, espera de frames acotada y
  overlay siempre retirado. `sharePdf` con MIME de documento.
- **Builds SOLO APK**: job AAB retirado del CI — 1 universal +
  arm64-v8a/armeabi-v7a/x86_64; paquete, LEEME, checksums y Release sin
  ningún binario no instalable.
- Tareas programadas revisadas (sin cambios necesarios para ValoraVE);
  versión 1.18.0-beta+54 · visible 31.

## v29 — Parte 3 (Conversor) y Parte 4 (Lista) del dueño *(recuperado)*

Reconstruido en v31 tras perderse el ciclo original. Conversor: título
solo, fecha con protagonismo **Ayer · Hoy · Mañana · Fecha**, campos
gemelos, selector de tasa obvio, atajos fuera, precisión UNA escala
(X,XX · X,XXX · X,XXXX · Completo), swap con la regla del 0, Pago Móvil
con Compartir-imagen/Copiar-texto y patrón sin scroll. Lista: barra
pegadiza en `bottomNavigationBar` (antes tapaba los campos), tarjeta de
valor con FittedBox, presupuesto de una línea, plantillas y toggle «más»
eliminados, Sala en vivo reubicada y reconstruida.

## v30 — Parte 5 (Análisis · Más · Ajustes) del dueño *(recuperado)*

Reconstruido en v31. Análisis en 4 secciones (Divisas · Inflación ·
Canasta · Gastos) sin duplicados; Más con solo Productos · Tickets ·
Ajustes · Actualizaciones · Privacidad; Ajustes en UNA pantalla con
cuentas por TIPO de cobro (pago móvil = banco+cédula+teléfono;
transferencia = banco+tipo+número+cédula; zelle = titular+contacto US),
`dataLines` única fuente y migración de respaldos sin pérdida.

## v28 — Reglas globales del dueño: tipografía, envío y sin sobrecapas · Inicio como equivalencia · Tasas en secciones

Ciclo EGM completo (Goldfish → Elephant) sobre el encargo del dueño en la
rama `v1.1.0-dp4-paridad`. Registro detallado en `HALLAZGOS_v28.md`.

- **Tipografía de 4 tamaños** (`VeType`, core/theme.dart): caption 11 · body
  13.5 · title 17 · display 30. Barrido completo de `lib/` (47 archivos): el
  inventario final es EXACTAMENTE esos 4 valores. Piso de `labelCaps` subido
  a 11.
- **Cero recortes «…»**: los 85 `TextOverflow.ellipsis` se resolvieron sin
  segunda línea — `FittedBox(scaleDown)` para datos dinámicos (el texto
  escala, nunca se corta) y textos cortados corregidos a mano en
  `DefaultTextStyle`.
- **Moneda: símbolo SIEMPRE después del número**: `fmtCurrency` produce
  «915,38 $» / «10.000,00 Bs»; el Conversor mueve el símbolo tras el monto.
  Punto=miles, coma=decimales (es-VE ya nativo). +3 tests en `fmt_test`.
- **Dos vías de envío**: COMPARTIR solo archivos (PNG/JPEG/PDF, jamás con
  texto: el menú del sistema ya no ofrece «enviar texto») y COPIAR para todo
  texto. `export_sheet.dart` reescrito (`ExportKind`/`ExportMode`); Pago
  Móvil queda con «Copiar mensaje»; ticket viaja sin texto.
- **Interfaz**: iconos PERFECTAMENTE centrados en su caja (`VeIconBtn`
  Stack center; bug topStart) y del tamaño de su letra (sm 11 · md 13.5 ·
  lg 17); ghost y secondary delineados (nada de texto-plano clicable);
  chevron en toda fila de tasa; **cero sobrecapas**: 3 PopupMenu fuera
  (acciones inline / hoja inferior), tips contextuales y tour automático
  desactivados (la guía vive en la descripción de cada sección).
- **Inicio**: tarjeta de equivalencia **«1 USD = 922,5637 Bs»** (el «=» como
  pieza gráfica en tinta primaria) — sin gráfica, sin paralelo, sin brecha:
  UNA sola moneda (fuente activa del país, BCV por defecto, configurable en
  Ajustes). Nombre de tasa en UNA forma («BCV · Oficial»; «Oficial» siempre).
  Composición `VS | ▲/▼ % ayer`.
- **Tasas**: secciones con jerarquía completa — TÍTULO (bandera + «USD ·
  Dólar»), DESCRIPCIÓN de una línea, DETALLES (filas) y ACCIÓN («Configurar
  fuentes»); separadas por espacio en blanco + hairline, sin cajas dentro de
  cajas; «Tus tasas» gana su propia sección.
- **Herramientas (Fase 2)**: skills `flutter-unslop`, `unbland`,
  `anti-slop-design` instaladas en `.agents/skills/` (skills-lock.json
  actualizado); REA CLI 6.10.1 operativa; EGM aplicado de punta a punta.
- **Tests**: 329/329 verdes; `rate_sheet_test`, `custom_rates_test`,
  `tips_test` y `widgets_test` actualizados al contrato v28 (estructura
  nueva, intención protectora intacta). Gate visual web (Inicio, Tasas,
  Conversor) sin recortes ni overlays.

## v27.3 — Modo Cachea (Cashea) en la Lista + GUI: botones centrados, bordes y teclado

Corrección del encargo anterior: el «Modo Caché» se retira. Lo que el dueño
pedía era **Modo Cachea**, el esquema de compra con inicial + cuotas
quincenales sin intereses que Cashea popularizó en Venezuela. Se implementa
como **utilidad de cálculo**, no como método de pago:

- **Modo Cachea** en la Lista (botón junto al total): total de la compra,
  inicial 20/30/40/50 % y 3/6/9/12 cuotas; muestra inicial, valor de cada
  cuota y total a pagar en la moneda de cálculo, con equivalente en USD y
  bolívares. Aviso claro de que es informativo y no procesa pagos.
- **Lógica pura** en `lib/core/cachea.dart` con tests de matemática y
  bordes; hoja en `lib/features/lista/cachea_sheet.dart`.
- **GUI**: texto centrado en todos los botones (antes los no expandidos
  arrancaban a la izquierda); borde visible solo en botones secundarios y
  en los accesos rápidos del Inicio (no en toda la UI). Ajustes vuelve a
  la cabecera del Inicio como acceso directo, sin quitarlo de «Más».
- **Teclado**: el shell deja de restar el IME dos veces; la barra inferior
  se esconde mientras se escribe y el contenido queda pegado al teclado,
  sin franja vacía. `resizeToAvoidBottomInset: false` + `AnimatedPadding`.
- **Herramientas**: skills `impeccable-uxui`, `humanizer`, `egm-lite`,
  `egm-draft`, `egm-review`, `egm-drift-report` instaladas en
  `.agents/skills/`; REA CLI 6.10.1 verificada.
- Gates: analyze 0 · **326/326** tests · auditoría de prohibiciones VERDE.

## v27.2 — (RETIRADO en v27.3) Modo caché de cálculo + herramientas instaladas

Investigación REA del APK 1.1.0: `RateCacheValidator`,
`cached_rates_dolarvzla_v1`, `history_rates_cache_v3`, `isCacheValid`,
«Invalidando cache y forzando actualización» y «Forzar actualización».
CalculaYa congela la tasa para calcular con ella y la invalida cuando el
usuario fuerza la actualización. Se aplicó el mismo concepto, **no** como
método de pago sino como modo de cálculo:

- **Modo caché**: ajuste persistido `Settings.cacheMode` que congela el
  tablero (`setRateBoard` no pisa la tasa mientras está activo). Como
  `contextOf()` alimenta todos los módulos, el conversor, la lista, los
  productos y el análisis calculan con **la misma tasa congelada**.
- **Aviso global** `CacheModeBanner` en el shell: «Modo caché · Tasa
  congelada: hace X» con botón **Actualizar** (apaga el caché, refresca y
  vuelve a congelar). También hay un chip **Caché** en la línea de fuente
  del Conversor y un interruptor en Ajustes → General.
- **Pull-to-refresh y Reintentar** respetan el modo: actualizan el caché
  en vez de pisarlo.
- **Herramientas instaladas y verificadas**: skills `impeccable-uxui`,
  `humanizer`, `egm-lite`, `egm-draft`, `egm-review` y `egm-drift-report`
  en `.agents/skills/`; CLI **REA 6.10.1** instalada con `npx` (el análisis
  nativo requiere Ghidra/Hopper, no configurado en el sandbox; la
  extracción del APK se hizo con unzip/strings). EGM se aplicó como
  SDD-lite: evidencia, diseño, revisión y drift.
- Gates: analyze 0 · **325/325** tests · auditoría de prohibiciones VERDE.

## v27.1 — REA del APK de CalculaYa 1.1.0: logos reales, titular y precisión BCV

Se analizó el APK `CalculaYa-1.1.0.apks` (base + splits) con ingeniería
inversa: unzip de assets, strings del AOT y revisión de los 27 PNG de
`assets/banks/`. Hallazgos aplicados:

- **Logos reales de los 27 bancos**: se copiaron y normalizaron a 128×128
  sobre fondo blanco (`assets/banks/`), con el nombre exacto del catálogo.
  La fila de cuentas y la hoja de Pago Móvil los usan; el monograma original
  queda como respaldo si el PNG tarda en decodificar.
- **Sistema de cuentas de CalculaYa**: además del alias y la cuenta
  principal de v27, cada cuenta guarda el **titular** («Account holder» del
  APK), banco, tipo, número, cédula y teléfono. El mensaje de cobro incluye
  al titular; el alta la pide con etiqueta propia.
- **Precisión BCV (REA)**: el APK alterna «Decimales» y «Redondear»; el modo
  decimales usa todos los decimales de la tasa BCV. La app ahora arranca en
  4 decimales (BCV publica 4) y el ajuste permite 2, 3 o 4. Se aplicó a la
  tasa del Inicio, a las filas de Tasas y al resultado del conversor.
- **Investigación de herramientas**: impeccable (lenguaje de diseño y
  antipatrones), humanizer (patrones de escritura IA) y EGM (Google
  Elephant-Goldfish Model: SDD con brief, design doc, review, drift). Se
  aplicó el espíritu EGM: evidencia del repo, diseño por fases, revisión y
  gate visual; REA MCP se usó de forma manual (unzip/strings) porque el
  servidor no está instalado en el sandbox.
- Gates: analyze 0 · **322/322** tests (más 2 capturas visuales del gate) ·
  auditoría de prohibiciones VERDE.

## v27 — GUI/UX reconstruida: Inicio de verdad, hub «Más», Ajustes en capas y precisión CalculaYa (orden del dueño)

Encargo: «reconstruir las GUI/UX de la app móvil de la forma más completa
posible, mantener el contexto, usar impeccable y humanizer, quitar ETH,
usar los decimales de CalculaYa (REA), copiar su sistema de cuentas y
facilitar el acceso a los módulos». Metodología EGM: lectura de evidencia
del repo (v19–v26), auditoría doble pez→elefante (UX/visual + datos/
textos) y gate visual con capturas reales a 390×844.

- **Inicio de verdad (v27)**: una sola cifra protagonista (tasa activa +
  fuente + frescura + chispa real de 14 días), cuatro acciones de uso
  diario (Convertir · Lista · Precios · Cuentas), «Tu mes» con la cifra
  gastada y su presupuesto, y «Actividad reciente». Se retiran del Inicio
  el acordeón «Todo lo demás», la tabla de cotización, las divisas del
  foco, las alertas, las tiendas, los registros, las herramientas, el
  bloque «Libro» y la tarjeta de App Widgets. Nada se pierde: la
  cotización completa vive en **Tasas**, las herramientas en **Más**, los
  widgets en **Ajustes → General**, las alertas en **Productos** y las
  tiendas en **Historial/Análisis**.
- **Navegación lógica (5 pestañas)**: Inicio · Conversor · Lista ·
  Análisis · **Más**. «Más» es un hub con buscador local que reúne
  Productos, Historial, Tickets, Sala Viva, Cuentas, Ajustes,
  Actualizaciones y Privacidad. Las rutas sin pestaña propia marcan
  «Más» en la barra; el sidebar de escritorio conserva Productos en
  «Libro». Paleta ⌘K y tour actualizados a las cinco pestañas.
- **Ajustes reconstruido**: hub con seis grupos y el valor actual a la
  vista; cada grupo abre su pantalla (General · Tasas · Cuentas ·
  Apariencia · Datos y acerca de). General reúne país, **decimales
  2/3/4**, modo sin red, intervalo y widgets; Tasas reúne fuentes,
  manuales, tasas propias, alertas y diagnóstico; Cuentas es la pantalla
  de cobro; Datos reúne respaldo, registros, actualizaciones, tutorial y
  legal. Se acabó la lista interminable con secciones escondidas al final.
- **Precisión decimal (REA CalculaYa)**: ajuste persistido 2/3/4
  decimales (`Settings.precision`), aplicado a la tasa protagonista, a
  las filas de Tasas y al resultado del conversor; `fmtRatePrecise` y
  `fmtMoneyPrecise` con tests. La API de CalculaYa publica 4 decimales;
  el usuario elige cuántos ver sin perder la cifra exacta.
- **Cuentas de cobro (sistema CalculaYa)**: cada cuenta tiene alias
  («Cuenta principal»), banco, tipo, número, CI, teléfono y una estrella
  de **cuenta principal**; el Conversor abre el Pago Móvil con esa cuenta
  por defecto. Se añaden insignias originales por banco (27 monogramas
  sobre el color de marca, pintadas en Flutter) — no logos de terceros —
  con fallback de monograma. Borrar la principal promueve a la siguiente.
- **ETH retirado**: fuera del enum `Currency`, de las fuentes, del tema,
  del painter de banderas, del welcome (rejilla 4+3) y de las pruebas.
  Quedan 7 divisas: VES · USD · EUR · COP · BRL · MXN · USDT.
- **Textos humanizados**: Inicio, navegación, Ajustes, Cuentas, Tasas,
  Más, avisos y mensajes de cobro; menos párrafos, cero guiones largos en
  la UI y una idea por línea. Se conserva el español venezolano y el
  vocabulario local.
- **APIs al servicio de la pantalla**: Tasas muestra qué proveedores
  responden y cuáles no (`providers`/`degraded` del tablero); Ajustes
  mantiene diagnóstico por región, GitHub Releases, biometría, SSE,
  respaldo JSON y registros locales. Sin cifras inventadas.
- Gates: analyze 0 · **322/322** tests (nuevos: precisión, cuentas
  principales/alias, insignias, hub, tasas y navegación) · auditoría de
  prohibiciones VERDE · gate visual 9 capturas a 390×844 (Inicio, Tasas,
  Más, Ajustes, General, Cuentas, Datos y shell).

## v26 — dispositivos nuevos: vertical y horizontal + noche limpia (orden del dueño)

«Configura todo para vertical y horizontal en los móviles nuevos
(plegables), quita la cinta del Inicio y sus configuraciones, que no se
interrumpe la noche ni los botones de navegación de Android, arregla el
área blanca sobre el teclado, y quita textos pequeños que el usuario ya
sabe (el día)». Evaluación del aplanado v25 pedido por el dueño: lo
esencial SIGUE TODO (grupos USD/EUR de la Cotización, TUS TASAS con
brecha, hints de sección, stats de tiendas, GASTO ACUMULADO, pie del
Historial, Libro al pie) — nada faltaba; lo que salió fue ruido.

- **Responsivo de verdad (móvil girado · plegable · tablet ·
  escritorio)**: orientación desbloqueada (portraitUp + landscapeLeft/Right;
  sin portraitDown por la cámara) y shell adaptativo por AMBOS
  ejes: en un móvil girado (alto útil < 500 px) la barra de pestañas se
  conserva — el sidebar de 224 px se comería el paisaje —; el sidebar es
  para pantallas holgadas (≥ 700 px de ancho Y alto ≥ 500: tablets,
  plegables abiertos, escritorio). El SafeArea del shell en modo ancho
  consume el inset inferior: en un móvil girado la barra de gestos queda
  DEBAJO del contenido, no encima.
- **Conversor a DOS PANELES en horizontal**: LayoutBuilder decide con el
  espacio real (el sidebar ya descontó sus px) — si el lienzo es más
  ancho que alto (≥ 560 px), cifras/fichas/secciones a la izquierda
  (scroll) y acciones + VeKeypad como PANEL fijo a la derecha (340 px;
  scrollea solo en paisajes comprimidos). En VERTICAL el patrón
  calculadora v24.1a queda INTACTO (piso fijo permanente — cerrado). El
  pad funciona igual en su panel: teclas → campo activo.
- **No se interrumpe la noche + fin del «área blanca sobre el
  teclado»**: el fondo de la ventana Android pasa de blanco heredado a
  los colores EXACTOS del tema (values: #FAFAFA papel · values-night:
  #08080A grafito) — al abrir el teclado y redimensionarse la vista, la
  franja expuesta pinta la MISMA noche, no blanco puro. Edge-to-edge
  (SystemUiMode.edgeToEdge): el papel pinta detrás de la barra de estado
  y de la barra de navegación, sin franjas ajenas al tema; splash
  alineado al papel/grafito exactos; corte de pantalla shortEdges
  (notch y plegables también en horizontal).
- **La cinta del Inicio SE RETIRA con todo su árbol** (no aportaba: las
  tasas ya viven en la sección Cotización): fuera el RateTicker del
  shell, fuera la sección «Personalización» de Ajustes (modo/tamaño/
  velocidad) y fuera los campos tickerMode/tickerSize/tickerSpeed del
  modelo. Los respaldos viejos que traigan esas claves cargan igual
  (fromJson ignora lo extinto) — verificado por test de round-trip.
- **El día ya lo sabe el usuario**: la línea «lun 24 nov · 14:30» sale
  del héroe del Inicio (el reloj del sistema vive en la barra de
  estado); el papel arranca con las acciones de cabecera a la derecha y
  el saludo como titular, ahora a 24 px Space Grotesk.
- Tests: **315/315** (nuevos: horizontal con pad-panel a la derecha y
  teclas funcionando, cinta + configuración ausentes en Ajustes, fecha
  fuera con saludo titular; reescrito el de fecha v19) · analyze 0 ·
  auditoría de prohibiciones VERDE · web rebuilt y verificado en vivo a
  390×844 y 844×390.

## v24.1 — patrón calculadora cerrado + deep link web + pulido de posicionamiento (orden del dueño)

Captura → corrección → recaptura sobre la v24.0d, con el encargo directo:
«el conversor debe ser como tipo calculadora… si yo subo todo sube… hay
elementos mal ubicados».

- **Conversor = calculadora de verdad**: los dos campos de monto son de
  SOLO LECTURA (`MoneyField.readOnly`) — el teclado del sistema JAMÁS
  aparece (en el teléfono el IME comprimía todo el layout: «si yo subo,
  todo sube»). La única vía de entrada es el VeKeypad, como una
  calculadora; tocar un campo cambia el lado ACTIVO (símbolo de divisa en
  tinta plena + cursor visible) y tocar el lado INACTIVO abre una entrada
  NUEVA (no concatena sobre el valor pasivo).
- **El pad es PISO FIJO permanente**: fuera el toggle «ocultar teclado» y
  el AnimatedSize — el VeKeypad vive SIEMPRE abajo, SIEMPRE en el mismo
  lugar; lo único que sube o baja es el contenido de arriba. El toggle ya
  no tiene sentido: sin pad no habría vía de entrada.
- **Deep link web arreglado (bug real desde v20.3)**: abrir/recargar
  /conversor, /ajustes o /historial CAÍA EN INICIO. Diagnóstico con probes
  de consola (boot → router → redirect): el histórico por defecto (hash)
  reescribe la URL (/conversor → '/') durante el arranque del motor, antes
  de que el router exista — Uri.base y defaultRouteName ya llegan tarde.
  Fix: la ruta de entrada se CAPTURA en main() (primer renglón, `Uri.base`
  todavía prístino), el router arranca con ella explícita +
  `overridePlatformDefaultLocation` y el history.state de la sesión previa
  se limpia en web/index.html. Verificado en vivo: /conversor /ajustes
  /historial /analisis abren directo.
- **Canal web que sirve builds frescos**: el preview server mandaba
  `main.dart.js` con `max-age=3600` — tras cada rebuild los usuarios
  navegaban hasta 1 h sobre el build VIEJO (y la auditoría con VLM leía
  código desactualizado). Ahora `Cache-Control: no-cache` para todo
  (main.dart.js no está fingerprinteado).
- **Eje X del gráfico de Análisis con 4 anclas exactas**: los múltiplos de
  intervalo de fl_chart no calzan con los extremos y fabricaban solapes al
  borde («19/11 24/11» pegados). `baselineX: minX` ancla la rejilla de
  títulos en las 4 anclas + filtro de anclas + `SideTitleFitInsideData`
  (los de borde se meten dentro). Verificado en vivo: 09/10 · 24/10 ·
  08/11 · 24/11.
- **Welcome equilibrado**: el Wrap de divisas dejaba a ETH sola en una
  segunda fila (7+1) — ahora rejilla 4+4 (VES USD EUR COP / BRL MXN USDT
  ETH), un elemento mal ubicado a la vista.
- **Inicio**: las barras de «Últimos 7 días» pasan de tinta fg (vigas
  negras) al verde de marca con ancho adaptativo (18 px con 2-3 datos) y
  esquinas 6; la chispa del héroe se muestra desde 3 puntos (con 2 era un
  guion plano flotante).
- **Test del conversor reescrito al patrón calculadora** (tap al campo +
  teclas del pad, no enterText) y goldens regenerados (conversor, inicio
  móvil y desktop).

## 1.16.0-beta+49 · v24.0d — polish impeccable + gate visual al día (iconos con tinta, tooltips de marca, techo fiel)

Vuelta de polish sobre el Material 3 nuevo con auditoría visual VLM de las
6 capturas + zoom de evidencia (la metodología de v23.3):

- **Iconos de botón con la tinta del texto (fix REAL de la auditoría)**: el
  icono `leading` de VeBtn/VeIconBtn caía al negro del IconTheme de la app
  y DESAPARECÍA sobre el botón primario (el «+» de Agregar producto era
  casi invisible — el zoom lo confirmó). `IconTheme.merge` con la tinta
  del texto, como la era shadcn.
- **Tooltips de tinta invertida** en AppTheme (la piel de shadcn, en
  Material puro): claro = tinta #09090B con texto blanco; oscuro =
  superficie accent con texto claro; 450 ms de espera.
- **Techo del sheet fiel al notch** (v24.0b): el 88 % se resuelve con el
  MediaQuery del contexto que ABRE — el bottom sheet de useSafeArea exponía
  padding cero y el techo se inflaba; el test del notch lo guarda.
- **Gate visual regenerado** (6 capturas, Material 3 + fl_chart) y
  auditado: 1 defecto real (el icono, corregido arriba); lecturas falsas
  documentadas con zoom y medición (el sparkline mide SU caja exacta de
  200 px; el ticker corta al borde porque es marquee; LIBRO vive bajo la
  barra al hacer scroll; el sidebar muestra 2 decimales por diseño
  compacto).

Gates: analyze 0 · 313/313 · auditoría VERDE · visual gate 6/6.

## 1.16.0-beta+49 · v24.0c — todas las gráficas sobre fl_chart (la librería de CalculaYa)

Orden del dueño: «arregla las gráficas todas las gráficas usando la misma
librería de gráficas que tiene CalculaYa». fl_chart **1.3.1** (confirmada
por REA del APK de la app de referencia) — la misma que pinta su historial.

- **VeTimelineChart → `LineChart`**: multi-serie con eje Y COMPARTIDO (la
  normalización por serie de la era syncfusion era un truco del pintor;
  todas las series de la app viven en la misma unidad y el eje único dice
  la verdad), rejilla punteada 25/50/75 % (`--border`), ejes X 0/⅓/⅔/1 con
  `xLabel` e Y opcional con `yLabel`, áreas degradadas 28 %→0, series
  punteadas (proyecciones), crosshair + puntos por serie (indicador de
  fl_chart punteado en `--faint`) y el chip de valores de SIEMPRE
  (`tooltipBuilder`/TipBox intacto — el tooltip interno apagado, el
  overlay de la app pinta el chip; `onScrub` sigue sincronizando el panel
  del día en Brecha).
- **VeSparkline → `LineChart`** mini (polyline 1.6 px, sin ejes; vacío =
  línea punteada al 30 %). **VeBars → `BarChart`** (barras 26 px
  redondeadas, tooltip al tocar, etiquetas abajo, crece con kEaseVe).
  **VeDonut → `PieChart`** (anillo 68 %, ciclo de tonos, leyenda propia
  intacta).
- **Retirados**: VeAreaChart y VeHeatmap (cero llamadas en producción —
  vivían solo en el test del kit) y el Sparkline legacy de ui.dart (código
  muerto desde v20). CustomPainter queda para lo decorativo (banderas ₮/Ξ,
  ambientes, bordes punteados) — los DATOS viven en fl_chart.

Gates: analyze 0 · 313/313 · auditoría VERDE.

## 1.16.0-beta+49 · v24.0b — Material 3 nativo: shadcn_ui fuera

Orden del dueño: «usa la nativa de Material 3 que tiene Flutter, una
interfaz más simple y mejor». La capa shadcn_ui (TASK-33/34) se retira
COMPLETA y el kit Ve se reconstruye sobre Material puro — misma piel,
mismas medidas.

- **`VeThemeData` (core/ve_theme.dart)**: fachada con la MISMA superficie
  que `ShadTheme.of` (`context.ve.colorScheme.*` + `.brightness`) — las
  102 llamadas de pantallas son un rename mecánico. Tokens 1:1 con
  VeColors (guardián: test/ve_theme_test.dart, el sucesor de
  shad_theme_test). Radii firma 10/8 (`kVeRadius`/`kVeControlRadius`).
- **Kit Ve sobre Material puro**: `VeBtn`/`VeChip` sobre un botón crudo
  propio (Material + InkWell, estados hover/pressed animados, alturas
  exactas 28/36/44); `VeIconBtn` con `Tooltip` nativo; `VeBadge` Container
  puro; `VeToggle` 32×18 propio con Semantics(toggled); `VeCheckbox` 18 px
  con InkWell y el pop intacto; `VeInput` sobre `TextField` (36 px, sin
  contador); `VeSelect` sobre `MenuAnchor` — controlado, sin remount.
- **Hojas**: `showVeSheet` = `showModalBottomSheet` (móvil) + `showDialog`
  (escritorio) con el chrome intacto; TECHO del 88 % ahora resuelto con el
  MediaQuery del contexto que ABRE (useSafeArea del bottom sheet exponía
  padding cero y el techo se inflaba — fix con test del notch al verde).
- **main.dart**: `MaterialApp.router` directo (adiós ShadApp.custom y
  GlobalShadLocalizations); DynamicColorBuilder + AppTheme intactos.
- **Lucide directo** (`lucide_icons_flutter`) en los 25 archivos que lo
  tomaban del re-export de shadcn; `intl` explícito donde shadcn lo
  re-exportaba.
- **pubspec**: `shadcn_ui` FUERA (cero referencias). Tests: 13 harnesses
  sin el wrapper ShadApp; ve_kit_test mide el Material interno (contrato
  28/36/44) y los CustomPaint de gráficos acotados al widget.

Gates: analyze 0 · 316/316 · auditoría VERDE.

## 1.16.0-beta+49 · v24.0a — Riverpod como estado (patrón CalculaYa), provider fuera

Orden del dueño: «usa riverpod para manejar los estados como lo hace
CalculaYa». flutter_riverpod **3.5.0** (la misma línea mayor que la app de
referencia, confirmada por REA de su APK): notifiers manuales, sin codegen.

- **`lib/providers/` nueva (patrón CalculaYa)**:
  `sharedPreferencesProvider` (fail-fast: se sobrescribe en main — el
  assert textual de CalculaYa), `appStoreProvider`, `themeControllerProvider`
  (override con instancia hidratada antes del primer frame, offline-first
  intacto), `notificationsProvider`, `connectivityProvider`,
  `alertsProvider`, `ratesPollerProvider` y `roomControllerProvider`
  (nacen solos bajo demanda, el `RatesNotifier`/`ratesProvider` de CalculaYa
  en dialecto ValoraVE). Puente legacy `ChangeNotifierProvider` (riverpod 3)
  mantiene AppStore/RatesPoller/RoomController tal cual: la REGLA DE ORO de
  v23.0e sigue — cero cambios en el core de persistencia.
- **main()**: `runApp(ProviderScope(overrides: [...]))` — lo que hidrata
  antes del primer frame entra por overrides (igual que CalculaYa), lo
  demás nace solo. `appProviders()` (mundo provider) retirado.
- **UI**: 29 archivos migrados a `ConsumerWidget`/`ConsumerStatefulWidget`;
  114 `context.watch/read` → `ref.watch/read(xProvider)`; los 11 `select`
  de perf conservados como `ref.watch(x.select(...))` (mismo contrato de
  rebuild mínimo en el shell). Funciones de hoja top-level
  (showRateSheet/showManualRateEditor/showNotificationCenter/showPagoMovilSheet/
  toggleVeTheme/veEffectiveDark/tips/tour) reciben `WidgetRef` — el mismo
  patrón de CalculaYa con providers como valor de primera clase.
- **Tests**: 12 harnesses `MultiProvider` → `ProviderScope(overrides:)` +
  visual gate; tips/tour tolerantes a harness parcial (el ProviderException
  de riverpod ocupa el lugar del viejo ProviderNotFoundException).
- **pubspec**: `provider` y `nested` FUERA (cero referencias en el árbol).

Gates: analyze 0 · 318/318 · auditoría VERDE.

## 1.15.0-beta+48 · v23.3a — cierre H2 de la revisión EGM: avisos suaves simétricos en el alta de cuentas

El parche `0002-fix-pago-movil` (turno v23.0h) quedó fuera de la cadena
que el dueño aplicó (0002-feat…0005, ver PROGRESS «v23.2-RECUPERA»);
este turno lo cierra ENCIMA de v23.3, adaptado a la hoja Ve del kit.

- **H2 · `pagoMovilSoftWarnings()` pura**: cuenta 20 dígitos · cédula
  5-9 (la letra no cuenta) · teléfono 11; vacío no avisa, espacios y
  guiones no son dígitos. El alta junta TODOS los avisos en UN solo
  snackbar y el guardado NUNCA se bloquea (la longitud real varía por
  banco — hallazgo goldfish). Antes: un único chequeo de la cuenta.
- **Bug latente cazado por el test del alta**: los controllers se botaban
  al resolver la hoja, ANTES de que terminara su animación de salida
  («used after being disposed» en el fade). Dispose diferido 400 ms —
  viven lo que dura el texto.
- **6 tests** (4 puros + 2 de widget con la hoja Ve real a 390×844: CI
  corto avisa Y la cuenta queda guardada; datos completos → sin
  snackbar). Los de widget adaptados al chrome Ve de v23.3: los campos
  son `VeField`+`VeInput` (rótulo fuera del campo), se direccionan por
  orden de `EditableText`, no por el `labelText` viejo.

## 1.15.0-beta+48 · v23.3 — auditoría doble pez→elefante: integridad de datos, chrome unificado y gate visual con iconos reales

Orden del dueño: subagentes TOTALEMENTE sin contexto en modo fish para un
análisis completo y terminar sin nada pendiente, ejecutar todo y darle
polish a las pantallas. Dos peces auditaron (solo lectura, archivo:línea):
2-a UX/visual (21 piezas: pantallas core + sheets + kit) y 2-b
arquitectura/data-layer (board, estado, persistencia, inventario ticker
completo: 24 ocurrencias — 20 OK, 3 sospechosas, 0 fugas). Elefante
ejecutó TODOS los hallazgos P0/P1/P2 + el ítem Análisis pendiente.

**Integridad de datos (pez 2-b):**
- **P0-1 · Import «Reemplazar» perdía `customRates` y `accounts`**: el
  `AppData` reconstruido de ambos caminos (backup.dart + la ruta paralela
  de settings_system) omitía las listas v23 → caían a `[]` en silencio.
  Arreglado en ambos + conteos en `MergeCounts`/toast de fusión + test de
  round-trip que fija el contrato.
- **P1-1 · El SSE REEMPLAZABA el tablero fusionado del poll**: un payload
  parcial (despliegue web sin cripto/CO) borraba fuentes hasta el próximo
  poll. Ahora `mergeSseSources` (pura, testeada) FUSIONA por id: lo
  ausente sobrevive y un push viejo no pisa un dato fresco.
- **P1-2 · El poll revivía en background**: un flap de red tras el
  stopAuto de los 10 min re-armaba el ciclo para siempre (y el callback en
  vuelo re-armaba tras la cancelación). Bandera `_autoPaused`: nada se
  re-arma sin startAuto (markActive al volver).
- **P1-3 · CalculaYa se consultaba en TODAS las rondas**: la condición se
  evaluaba antes del fetch de euros (con `eur-ves-oficial` aún ausente) →
  request desperdiciado en cada poll. El respaldo vive DESPUÉS del bloque
  de euros; y `mergeRegionBlocks` filtra claves `__` (el contrato del
  puente de derivación ya no depende del caller).
- **P1-4 · El sello de la derivación Bs/USDT mentía**: usaba el máx de
  updatedAt (CoinGecko estampa ahora()) → «hace 0 min» sobre un paralelo
  con horas. Sello honesto = mín (test actualizado al comportamiento
  verdadero); guard de finitud explícito (P2-4) + bordes exactos 0.2/2.0
  con tests.
- **P2-1..P2-9**: timeout cancela DE VERDAD el request (CancelToken + no
  reintentar cancelaciones); backoff muerto y catch muerto de `_brBlock`
  fuera; memo del Worker de CalculaYa (1 consulta por ventana de 30 s
  compartida por VE/CO/cripto — antes hasta 3 idénticas por ronda);
  `_PopCheck` solo anima al marcar (patrón VeFlash); flush final en
  `detached` (`AppStore.flushAll`); doble merge de `_import` eliminado
  usando el resultado de `importBackup`.
- **Inventario ticker/timer completo** (pez 2-b, encargo del dueño): 24
  ocurrencias documentadas con veredicto por ocurrencia; las 2 sospechosas
  de verdad se cerraron (P1-2 y _PopCheck).

**UX/visual (pez 2-a + gate visual):**
- **P0-1 · Chrome de hojas UNIFICADO**: las 7 hojas que quedaban crudas
  (fuentes del Conversor, export×2, Pago Móvil, alta de tasa propia, alta
  de cuenta, calendario histórico, galería de App Widgets — esta última
  hallada al ejecutar la auditoría) migran a
  `showVeSheet`/`showVeHalfSheet`: radio 14, asa, cabecera 48 + ✕, pie
  con VeBtn, `VeField`/`VeInput`/`VeSelect`/`VeSegmented` en los formularios
  (adiós a OutlineInputBorder/DropdownButtonFormField/SegmentedButton
  Material/TextButton/FilledButton de segunda piel).
- **Ítem Análisis pendiente cerrado**: barra de anclas FIJA (título +
  anclas + rango fuera del scroll — los paneles largos ya no se llevan la
  navegación), 4 gráficos 190→184 (familia unificada), pestañas con
  `Semantics(selected)` + una línea con elipsis, sombra de la píldora en
  tokens (`VeColors.shadowLight/Dark`).
- **P1-1 · Targets táctiles**: VeIconBtn visual 32/pista 44 (GestureDetector
  opaco exterior), ✕ de hojas y swap del Conversor a 44, borrar-tasa de
  Ajustes 23→44 dp + `Semantics` (acción destructiva), lápiz del selector
  25→44, steppers de carrito/canasta a 36 (densidad de fila preservada,
  AA holgado), acciones del Conversor md→lg (44).
- **P1-2..P1-4**: hint offline del Inicio a UNA línea (el claim v23.2 no
  había llegado a ese estado); cifras del Historial en `VeNum` tabular;
  el chip «Plantillas» de Lista ahora SÍ scrollea a su ancla
  (`ensureVisible`; la GlobalKey existía pero nadie la usaba).
- **P2**: KpiTile 12/12 (el 13 rompía la rejilla que su propio comentario
  declara), borde del heatmap del esquema (el negro plano era invisible en
  dark), «BCV hoy»/«Paralelo hoy» → «BCV»/«Paralelo» (la etiqueta larga
  envolvía a 2 líneas a 390 — precedente «Brecha» v21), respiro 8 entre
  «TOTAL DE LA COMPRA» y el badge Bs.
- **Gate visual con iconos REALES**: MaterialIcons no es asset de la app
  y en tests la familia cae a Ahem — TODOS los `Icons.*` salían como tofu
  □ en los goldens desde v20 (pestañas de Análisis, swap, chevrons…).
  El gate ahora carga el OTF del caché del SDK (FLUTTER_ROOT con
  caminata de respaldo, portátil). Goldens regenerados y auditados por
  VLM: Conversor y Análisis APROBADOS directo; Inicio y Lista verificados
  por zoom (ticker-marquee y fixture de fechas son por diseño, no cortes).
  Nota honesta: el estado OfflineState se queda con su `Card` del tema
  (borde + sombra firma §8 ya de la paleta) — solo el copy cambió.

analyze 0 · 312/312 (20 tests nuevos: round-trip replace, fusión SSE ×3,
contrato `__tetherDerive__`, bordes de guardia, parsers tolerantes ×2,
galería a viewport móvil ×3) · auditoría de prohibiciones VERDE.

## 1.15.0-beta+48 · v23.2 — patrón calculadora, cripto USDT+ETH y failover CalculaYa (EGM pez→elefante + impeccable + humanizer)

Orden del dueño: «los elementos salen de pantalla — no es una calculadora
normal donde los datos no hay que subir y bajar», subir la calidad visual
de proporciones, escritura UX de claves cortas y, por REA del APK de
CalculaYa 1.1.0, usar su Worker público como respaldo y sumar USDT/ETH
con iconografía propia. Skills aplicadas: impeccable-uxui (proporciones,
jerarquía, anti-slop), humanizer (textos ≤1 línea). Modo pez: auditoría
verídica con archivo:línea de las Core 5 + sheets (12 correcciones TOP).

- **Cripto USDT + ETH** (orden del dueño): 8 divisas del foco — fuentes
  15→20: `usdt-ves` (referencia P2P, arista DIRECTA Bs↔USDT),
  `usdt-usd` (tether global), `eth-usd` (CoinGecko) + manuales; símbolos
  ₮/Ξ (cmap verificado en Inter/JetBrainsMono) y sello PINTADO
  `CryptoFlagPainter` (₮ teal Tether · rombo indigo ETH, cero assets
  nuevos); tintas `usdt`/`eth` en VeColors/VeInk/currencyInk.
- **Failover CalculaYa/CoinGecko en el tablero**: Worker público
  `calculaya-api.jalvarezgw19.workers.dev/tasas` (hallado por REA del APK;
  `usd` = BCV oficial verificado AL DÍGITO en vivo) como respaldo VE #2
  que NUNCA pisa dato fresco + COP mercado #2 (remesas); bloque cripto
  (`_cryptoBlock`): USDT P2P desde CalculaYa, ETH/tether desde CoinGecko;
  derivación honesta de último recurso Bs/USDT = paralelo × tether con
  guard 0.2–2 USD; diagnóstico añade «Cripto».
- **Conversor = patrón calculadora** (hallazgo pez #1/#2): teclado
  VeKeypad como PISO FIJO (teclas 44dp) — la cifra SIEMPRE a la vista, en
  modo «Hoy» no hay scroll; Fuentes·Tabla·Recientes·Notas → half-sheets
  (adiós al ListView de 2.200dp); fichas 1-100 en una línea; acciones con
  iconos + Semantics; dual input comprimido (34/40) con cifras
  FittedBox-blindadas; fecha sin tarjeta envolvente; textos humanizados.
- **Lista despejada** (hallazgo pez #3): captura manual de 3 filas → 2
  (tienda deja de robar una fila); héroe 64→48 (escala única con el
  Conversor); frecuentes + totales por moneda + plantillas viven tras
  «Más» (despliegue progresivo, patrón del Home); «Presupuesto y vuelto».
- **Inicio de primera pantalla**: Cotización con RateTile compacto
  (filas ~50dp, mismas fuentes); Divisas del foco + Tu mes pasan tras
  «Ver todo» con alertas/tiendas/herramientas; textos-ensayo de estados
  offline/primera carga → una línea (humanizer).
- **Libro**: chips de categoría → UNA línea con desplazamiento horizontal (dejan
  de comer 2-3 filas).
- **Kit** (evolución, no reemplazo): `VeChip` gana `dense` (padding 6) e
  `icon` (13px, alto 28 intacto — ve_kit verde); techo de `showRateSheet`
  unificado al 88 % de `showVeSheet` (adiós a los dos techos).
- **Provider optimizado** (decisión del dueño: NO Riverpod): selects
  granulares donde el watch era grueso; el conversor y el shell ya usaban
  select — los rebuilds por ciclo del poller quedan aislados con
  RepaintBoundary en los pisos.
- **Tests al teléfono real**: viewport 390×844 (fin del 1600 que delataba
  el scroll del conversor) + fuentes reales en pago_movil_test; contratos
  de banderas fiat/cripto separadas; foco = 8 divisas; parsers de
  CalculaYa/CoinGecko con payloads reales de curl 21/11/2026;
  derivación con guards; goldens del gate regenerados y verificados a la
  vista (conversor y lista sin scroll). analyze 0 · suite verde ·
  auditoría VERDE.

## 1.15.0-beta+48 · v23.0 — GUI simple «Instrumento directo» (EGM goldfish + comparativa CalculaYa 1.1.0)

Orden del dueño: «un GUI más simple», comparar las funciones en común con
CalculaYa 1.1.0 (ingeniería inversa con REA/apktool sobre su APK) y usar
la mejor de cada una — **resumir sin quitar**. Diseño en modo goldfish:
cada decisión trazada a evidencia del repo o del APK; hallazgos
resueltos antes de implementar. Todo dentro de «El Instrumento» (§8), que
se evoluciona y no se reemplaza.

- **Inicio en 4 bloques con despliegue progresivo**: héroe + cotización +
  «tu mes» a la vista (la cifra que importa, ui-nice-skill: un foco);
  alertas de precios, tiendas, registros, herramientas y la tarjeta de
  App Widgets viven tras el eyebrow «TODO LO DEMÁS · Ver todo» con
  AnimatedSize. Mismas secciones FIJAS de v19.6, mismo orden, a un toque.
- **«Libro» visible en móvil** (mal configurado corregido): la sección
  «Libro» del sidebar de escritorio (Historial · Tickets · Ajustes)
  ahora vive SIEMPRE al pie del Inicio — antes solo se alcanzaban por
  deep-links dispersos y en teléfono no existía puerta visible.
- **VeKeypad en el Conversor** (patrón estrella de CalculaYa): teclado
  propio 0-9 · «,» es-VE · ⌫ — Inter tabular, borde 100 %, háptica
  sutil, Semantics por tecla, blancos ≥48dp — desplegado por defecto y
  plegable; escribe en el campo ACTIVO (la edición bidireccional v19
  queda intacta) + fichas 1/5/10/20/50/100 + toggle
  [Decimales|Redondear] persistido: el redondeo toca SOLO la vista del
  resultado, la línea «≈» y la ruta conservan la cifra exacta.
- **Tasas personalizadas con nombre y brecha** (patrón de CalculaYa):
  «Zelle», «Efectivo»… (máx 8) en la Cotización del Inicio con
  GapChip «+x,x % vs BCV» (tinta warn si la prima >5 %; sin BCV no hay
  chip, jamás «NaN»). REGLA DE ORO: aplicar una tasa propia reusa el
  mecanismo manual EXISTENTE del motor — cero cambios en el core; las
  manuales por fuente siguen intactas como modo avanzado. Merge de
  respaldo por id (unión): la «Zelle» del respaldo sobrevive.
- **Cuentas y Pago Móvil** (función estrella de CalculaYa): cuentas de
  cobro propias (banco · tipo · número · CI · teléfono, máx 4) en
  Ajustes con catálogo de los 27 bancos de pago móvil en TEXTO (sin
  logos de terceros), validación suave (aviso ≠20 dígitos, sin bloqueo)
  y candado biométrico OPT-IN (default OFF). El botón «Pago Móvil» del
  Conversor —solo con destino VES— arma el mensaje de cobro con el
  monto en bolívares + los datos, aviso de sensibilidad y
  copiar/compartir. Texto legal al día en el mismo commit;
  allowBackup=false ya vigente.
- **Textos al día**: el tour decía «Inicio · Divisas · …» y «la lupa» —
  la pestaña es «Conversor» desde v22.0 y la lupa de la CABEZA sigue
  viva (la retirada v20 fue del FAB flotante). Paleta ⌘K unificada y
  los ajustes señalados al bloque «Libro» del Inicio.
- **Tests con fuentes reales**: widgets_test carga las Inter/
  SpaceGrotesk del asset (patrón de gui_correcta_test) — la fuente de
  fallback del entorno de test fabrica overflows falsos («+10 %» mide
  60 px ahí, ~34 en Inter).
- **No adoptado de CalculaYa** (privacidad/peso, política §1 del repo):
  AdMob, compras IAP/premium, FCM/Firestore, RemoteConfig con kill
  switch, OCR ML Kit (+6,7 MB/ABI), multi-idioma (es-VE es identidad).

Gates: analyze 0 · 291/291 tests (25 nuevos) · auditoría de
prohibiciones VERDE.

## 1.14.4-beta+47 · v22.4 — instalación in-app: la app descarga el APK y lanza el instalador de Android

Orden del dueño: «No quiero eso, quiero que la app se descargue el APK de
la release (temporalmente) instale no un atajo y descargar e instalar
manual». v22.3 avisaba y mandaba al navegador; esta ronda cierra el ciclo
COMPLETO dentro de la app.

- **Descarga in-app con progreso** (`lib/services/instalador_apk_vm.dart`):
  baja el APK de la Release a `<cache>/valora_update/<nombre>.apk`
  (carpeta declarada al FileProvider) con porcentaje en vivo por fila —
  el tamaño esperado ya viaja en la Release, así el % marcha aunque el
  servidor no mande content-length. El caché del sistema es el hogar del
  archivo: Android puede reciclarlo sin pedir nada al dueño y si eso
  pasa la fila vuelve a «pendiente» con un aviso honesto.
- **Instalador de Android first-party** (canal `valorave/instalador` en
  MainActivity.kt): el APK descargado se sirve como `content://` vía
  FileProvider de autoridad PROPIA (`${applicationId}.instalador` —
  sufijo que ningún plugin usa; las del lock son `.flutter.*`) y el
  intent ACTION_INSTALL_PACKAGE abre la ventana de instalación del
  sistema sobre él. Sin plugins terceros: el manifest lo escribe el
  propio repo, que era justamente el riesgo del updater de pub.dev
  descartado en v22.3.
- **El permiso de Android 8+ se pide bien**: «Instalar apps
  desconocidas» se consulta ANTES de gastar la descarga
  (`puedeInstalar`) y el diálogo ofrece abrir el ajuste exacto de
  ValoraVE (`abrirAjustesOrigen`), no el menú general. Una sola vez y de
  ahí en adelante las rondas se instalan directo. `REQUEST_INSTALL_PACKAGES`
  declarado en el manifest con su porqué al lado.
- **Sin tokens ni credenciales**: la descarga sale de la URL pública de
  la Release (repo público) y la consulta sigue anónima (60/h por IP,
  con su mensaje propio si GitHub limita). Nada sale del teléfono.
- **Web conserva la vía navegador** (v22.3): el stub del facade
  responde «no disponible» y las filas vuelven a abrir el navegador —
  en web no hay filesystem compartible ni instalador de sistema. El pie
  de la pantalla cuenta la verdad de cada plataforma.
- androidx.core declarado EXPLÍCITO en build.gradle.kts (el manifest ya
  referencia androidx.core.content.FileProvider; la versión no depende de
  la transitividad de terceros).
- 5 tests nuevos (266 en total): descarga real con adaptador de dio sin
  red (archivo en disco temporal + progreso por chunk), gate honesto de
  disponibilidad fuera de Android, y la pantalla con instalador
  fabricado — ciclo completo, permiso con diálogo, fallo de descarga y
  reintento limpio.

## 1.14.3-beta+46 · v22.3 — actualizador del canal dev: la app se entera de las Releases de GitHub

Orden del dueño: crear el actualizador «adecuado para todo el desarrollo
de la App (no para producción)». CI ya publicaba cada tag «v*» como
Release (v17.9/v19.2: los 4 APK + AAB + ZIP); faltaba el lado de la app.

- **Nueva pantalla `/actualizaciones` (Ajustes → «Buscar actualizaciones»)**:
  consulta anónima a api.github.com, compara el build instalado
  (PackageInfo) con el tag más reciente y anuncia si hay algo nuevo — con
  las notas de la Release (el markdown de GitHub aplana a texto), la
  fecha y las 4 filas de descarga por ABI con su tamaño (arm64,
  universal, v7a, x64). Con el kit Ve de siempre: PushScreen con
  «Volver», VeCard, toasts, safe-areas.
- **Comparador propio de versiones** (`lib/data/github_releases.dart`):
  lee los DOS formatos que ha tenido el repo (`v1.0.2-beta` histórico y
  `1.14.3-beta+46` de pubspec), estable > pre-release, build number de
  desempate. Un tag raro no rompe la comparación — se muestra y ya.
- **Sin permisos nuevos, sin código nativo, sin tokens**: la descarga va
  por el navegador del sistema (`url_launcher`, first-party — su familia
  ya viajaba transitiva en el lock) y la instalación por el instalador
  de Android: el mismo gesto de siempre, solo que la app ahora avisa
  cuándo hay algo nuevo. El repo es público: la lectura de Releases no
  lleva credenciales y jamás va un PAT dentro del APK.
- **Plugin tercero descartado** (`github_release_apk_updater`, 1.0.11):
  exige FileProvider con external-path y REQUEST_INSTALL_PACKAGES en el
  manifest anfitrión, y su propio registro arregla conflictos de fusión
  de manifest hasta 1.0.11. Lastre para un canal de desarrollo; esta vía
  no toca el manifest de producción.
- **Fallos en cristiano**: rate-limit de GitHub (60/h anónimas por IP),
  sin conexión, 404 y respuestas raras tienen mensaje propio y
  «Reintentar». La nota al pie declara la consulta anónima, en el mismo
  lenguaje de la pantalla Legal.
- 18 tests nuevos (261 en total): comparador, parser del payload real con
  ambos estilos de nombre de APK, cliente vía adaptador de dio sin
  red, y la pantalla completa (novedad / al día / sin Releases /
  reintento / aviso cuando el navegador no puede abrir).

## 1.14.2-beta+45 · v22.2 — documentación de proceso recuperada

Orden del dueño: «recupera todos los MDs o lo que borraste por
equivocación». Vuelven al repo los archivos de proceso retirados por
error en la ronda v22.0, EXACTAMENTE como estaban (fuente: historial
git):

- `AGENT.md`, `MVP-CRUD.md`, `PROGRESS.md`, `PROGRESS_WARM.md`,
  `PROGRESS_COLD.md`, `CHANGELOG_WARM.md`, `CHANGELOG_COLD.md`,
  `skills-lock.json` y `.agents/skills/` completa (201 archivos de
  skills del agente) — 209 archivos en total.
- `server/lista-sync/README.md` vuelve a tener su referencia canónica
  (MVP-CRUD.md §6).
- La app no cambia: mismo código de v22.1 (compila nativo y web), solo
  sube la versión visible.
- El changelog y la bitácora HOT se pasaron por el tamiz del dueño:
  fuera toda mención a la herramienta que ya no existe en el repo.

## 1.14.0-beta+35 · v21.1 — pulido de instrumento (continuación de la ronda GUI)

Segunda pasada sobre la v21.0, rebase incluido. Refinamiento que preserva
el mundo visual zinc/Linear — nada de rediseño, todo con los tokens de
siempre:

- **Superficies del navegador tematizadas**: `TextSelectionThemeData`
  (cursor tinta, selección `--muted` al 28 %) y `ScrollbarThemeData`
  (pulgar fino 4 px redondeado que sube al hover/arrastre, sin pista).
  La selección de texto y el scroll dejaron de ser azules de fábrica.
- **Píldora activa en la barra inferior**: el tab vivo se apoya en
  `--subtle` (muted) con la curva firma kEaseVe (220 ms) y el rótulo pasa
  a w700; el inactivo queda plano. Mismo patrón en ambos brillos.
  ESTRUCTURA SENSIBLE documentada en el código: dentro de
  `bottomNavigationBar` nada puede expandirse al alto ofertado (un
  Container/Align con `alignment` llenaba la pantalla y dejaba el body en
  0 px — el test de notch del dueño cazó el bug en el primer intento).
- **Presión táctil en VeCard**: las tarjetas interactivas se asientan
  1.5 % al tocar (140 ms) y respetan `disableAnimations`. El hover de
  escritorio sigue igual.
- **Vacío de Productos con criterio de búsqueda**: el medallón
  scanBarcode solo se pinta sin filtro — con una búsqueda sin resultados
  el vacío queda solo-texto, que es lo honesto.
- **pubspec.lock al día**: el lock comprometido databa de gui-33 y no
  contenía csv/talker* (v20.4) — `pub get` lo completa; ahora está en el
  repo.

Gates: flutter analyze 0 · 238/238 tests · detector Impeccable sin
hallazgos · build web verificado en 127.0.0.1:3000 (Inicio/Divisas/Lista/
Análisis en claro y oscuro).

## 1.13.0-beta+33 · v20.4 — auditoría de paquetes (orden del dueño)

Verificación punto por punto del análisis del dueño contra el código real
(los 7 puntos eran reales; el alcance real de cada uno era mayor de lo que
decía el análisis) y corrección completa:

- **Fotos de ticket FUERA del JSON de estado (impacto crítico, confirmado)**:
  `Purchase.ticketPhoto` guardaba un data URL base64 de ~200 KB DENTRO del
  `AppData` — el `jsonEncode` de cada interacción movía megabytes. Ahora
  (nativo) la foto vive una sola vez como JPEG en `<docs>/tickets/*.jpg`
  (path_provider) y la compra guarda SOLO la ruta relativa. Migración única
  en el arranque (`migrateTicketPhotosToFiles`, fire-and-forget, falla suave:
  lo que no migra queda como data URL). Web sin filesystem: data URL como
  siempre. Al quitar/reemplazar foto el archivo se borra del disco (cero
  huérfanos) y `compressOldTicketPhotos` re-encodifica EN el archivo.
- **IsolatedHive para 2º plano (confirmado — hive_ce corrompe cajas si dos
  isolates abren la misma caja)**: en nativo la app Y el worker de
  workmanager pasan por `IsolatedHive` con el `IsolateNameServer` del
  proceso (`lib/data/ins_server*.dart`): quien llegue primero crea el
  isolate de Hive y el otro SE CONECTA — un solo dueño de los archivos.
  Web sin isolates (delega en Hive plano) y tests con el camino plano de
  siempre (`_BoxRef` esconde la diferencia al store).
- **uuid v4 para IDs P2P (confirmado)**: `newId()` era
  `v<microsegundos><contador>` — colisionable si dos teléfonos crean
  compras/ítems en el mismo microsegundo y fusionan la Sala Viva sin
  internet. Ahora `Uuid().v4()` (paquete promovido de transitiva a directa).
- **syncfusion_flutter_charts RETIRADO** — el análisis decía «la única
  instancia»; la realidad eran **6 gráficos en 3 archivos** (brecha, canasta,
  devaluación BCV, producto, gasto por mes, tasas superpuestas) más un
  donut. Todos viven ahora en CustomPainter propio: `VeTimelineChart`
  (multi-serie con escala por serie = eje secundario, área degradada,
  punteados, leyenda, crosshair + chip/TipBox y `onScrub` que sigue
  sincronizando el panel de día de la brecha), `VeBars` y `VeDonut` que ya
  existían en el kit Ve. APKs/AAB sensiblemente más livianos y cero
  condiciones de licencia comercial.
- **package:csv adoptado (punto débil del análisis: el toCSV a mano ya
  escapaba bien)**: se adopta igual por robustez — RFC 4180 estricto con
  CRLF canónico; `parseCSV` ya toleraba CRLF y los tests ganan un
  round-trip con comillas+comas+saltos embebidos. Versión 6.x: la última
  que acepta el Dart 3.9 del CI (7/8 exigen 3.10.1).
- **flutter_secure_storage: DESCARTADO con motivo** — exige minSdk 24 y el
  repo cierra minSdk 21 (§4.13: «se sube solo si un plugin oficial lo
  exige»; este no es un caso). El hardening REAL va por donde le duele
  a la fuga: `allowBackup=false` + `dataExtractionRules` vacías — el
  estado jamás viaja en copias cloud ni migraciones de dispositivo; la copia de seguridad es la de la app
  (JSON local, retención 4). El storage app-privado ya va cifrado en reposo
  (FBE, Android 7+).
- **Observabilidad 100 % LOCAL con talker_flutter**: `VeLog` (buffer de 500
  en memoria del teléfono, sin nube) captura errores de proveedores del
  tablero, cortes SSE, fallos del worker en fondo y fallos de conexión de
  la Sala. Visor nuevo en Ajustes → Diagnóstico → «Registros de la app».
  El buffer del worker es del isolate de fondo (se documenta en el hook).
- **Paquetes**: hive_ce 2.20.0 (vigente, `IsolatedHive` incluido y ahora en
  uso), dio 5.11.x, image_picker 1.2.x, flutter_image_compress 2.5.x al
  día en el lock; uuid/csv/talker entran con su mayor vigente compatible.

## 1.12.0-beta+32 · v20.2 — GUI correcta, rondas 2 y 3 (TASK-35 · p5–p13)

- **Auditoría de rutas a 390 px con notch y fuentes REALES**: nuevo test
  que recorre las 10 rutas (`/`·`/conversor`·`/lista`·`/productos`·
  `/analisis`·`/historial`·`/ajustes`·`/tickets`·`/sala`·`/legal`) a
  390×844 con insets físicos de notch (59/34 lógicos) cargando las fuentes
  Inter/SpaceGrotesk/JetBrainsMono del asset (Ahem mide cada glifo al
  ancho del fontSize y fabricaba overflows falsos). Cualquier RenderFlex
  overflow o excepción de layout revienta en CI, no en el teléfono del
  dueño. La bienvenida se audita además a 320 px (el más estrecho).
- **Conversor (fix auditado)**: los chips de ajuste rápido (±10 % · ±100)
  ahora LLENAN su celda (`VeChip.expands`) — alineados siempre, sin Wrap
  que los reordene; a 390 con fuente real la etiqueta «−10 %» no desborda.
- **Historial (fix doble, hallado por la auditoría)**: los botones de
  export de la barra pegadiza vuelven al prototipo (Btn lg flex-1 SOLO
  texto, sin icono: a 390 icono+«CSV movimientos» desbordaba 1.4 px el
  Row interno del botón) y se elimina el `Expanded` manual que duplicaba
  el que `VeStickyBar` ya pone a cada hijo (ParentData conflictivo
  detectado por la auditoría al navegar a `/historial`).
- **Sala · lobby (fix visual)**: las descripciones de los 4 modos de
  conexión (Cerca · WiFi o Hotspot · Bluetooth · Servidor) ahora muestran
  el texto completo en 3 líneas — antes quedaban «Sin configurar…»
  «el Hot…» «los tel…» «la URL d…» truncados con elipsis a 390 px.
- **Sala · hoja Unirse (fix de paso vivo)**: «Paso X de 3» vuelve a la
  cuenta del prototipo (1 + nombre + código): arranca en 1 (o 2 si el
  nombre viene pre-llenado) en vez de clavar 3, y avanza al dializar las
  ruedas del código — la barra de progreso acompaña (33 % → 66 % → 100 %).
- **Verificación visual con compilación web + VLM (nueva etapa del
  flujo)**: `flutter build web --release` servido en puerto interno +
  recorrido por las 10 pantallas y los sheets (centro de avisos, hoja de
  Unirse) con análisis VLM: techo de sheets respetado (avisos ~40 % de la
  pantalla con fondo visible arriba; Unirse con borde superior a ~35-40 %),
  toggle claro/oscuro funcional y persistido en ambos sentidos, Sala viva
  completa (lobby + unirse por código de 6 ruedas + PIN de emojis).

### Ronda 3 (p6–p12 · orden del dueño)

- **Auditoría de rutas a 390 con fuentes reales (p5)**: test que recorre las
  10 rutas con notch 118/68 — encontró y mató el doble Expanded del
  Historial; export UNIFICADO en un botón «Exportar» (hoja canónica con los
  dos CSV). Bienvenida sin overflow a 320.
- **Selector de moneda profesional (p6)**: CurrencySelect abre
  showCurrencySheet — filas estilo RateTile (bandera · nombre · fuentes
  reales · símbolo mono · check) — UNA sola forma de elegir moneda en toda
  la app. RateTile gana sello de categoría (OFICIAL/MERCADO/PROMEDIO/
  MANUAL). Referencia de fuentes con colores. ELIMINADOS Ruta del cálculo y
  Matriz 6×6. Recientes: dedupe por día calendario.
- **Presupuesto entendible (p7)**: _PanelPresupuesto unifica presupuesto +
  «Cálculos en» (moneda + fuente compactas); hoja con leyenda de la barra y
  «Quitar tope». Tachado mejorado: nombre tachado legible, total sin tachar.
- **Menús contextuales a media pantalla (p8)**: showVeHalfSheet — nace al
  50 % con asa y snap [0.5 → 0.95]; ficha/alta de producto y editor de
  ítem dejan ver la app debajo.
- **Headers limpios + siempre volver (p9)**: subtítulo DEBAJO del título;
  botón Volver en Historial y PushScreen robusto (canPop→pop, sino Inicio);
  lupa flotante móvil retirada.
- **Análisis trabajado (p10)**: KPIs con insignia de color + iconos de
  trazo; lookup de fecha como píldora tocable; fuera la prosa decorativa.
  Fix de harness: el «ribbon diagonal» de los goldens era el banner DEBUG
  de Flutter — desactivado en los harnesses.
- **Sala con INTENCIÓN + escáner contextual (p11)**: segmentado
  «Unirme | Crear» con flujos exclusivos; FIX REAL: «Escanear QR» abría el
  lector de EAN y un QR de sala jamás se leía — modo QR con copy propio.
- **Widgets del launcher remodelados (p12)**: acento por categoría (BCV
  verde · Paralelo rojo · Brecha ámbar), día/noche real, cifra 34 sp y
  previews regenerados.



## 1.11.0-beta+31 · v20.1 — GUI del prototipo en TODAS las pantallas (TASK-34 · p9–p11)

- **Historial (p9) reescrito al prototipo**: título con contador vivo
  («N compras · $X»), chips de periodo con etiquetas legibles (7 días · 30
  días · 90 días · 1 año), búsqueda compacta Ve, y las compras como FILAS
  en grupo dividido (tienda + fecha/ítems + badge de ticket/fuente, total
  tabular a la derecha) que abren la ficha en sheet Ve: cifra 32 px,
  equivalente Bs + tasa, renglones con su tienda (multitienda v17.2),
  miniatura del ticket → visor zoom 8×, editar/anular desde el pie.
  Paginador «Anterior · Página X de Y · Siguiente» y export unificado
  (compras CSV · movimientos CSV) en la barra pegadiza con blur.
- **Análisis (p9) con cromática Ve**: PanelCard/KpiTile migran a la
  superficie shad (borde `--line`, radio 10, sin elevación Material) y la
  cabecera pasa a eyebrow del prototipo; barra de anclas segmentada Ve
  (muted + píldora activa card/borde/sombra, iconos intactos), chips de
  rango Ve, títulos de sección VeEyebrow. Los 6 anclas, el trackball y la
  matemática testeada quedan intactos.
- **Tickets (p10) del prototipo con MEJORA real**: grilla de tarjetas con
  foto 4:3 (2 columnas en móvil, 3 en ≥560 px), tienda semibold +
  fecha·total tabular, borde que sube a line-strong al hover; tile punteado
  «Agregar» que **adjunta la foto a una compra existente** del historial
  (picker de compras sin ticket → cámara → compresión 1024 px) — algo que
  el prototipo no hace desde la galería. Contador de fotos + peso MB,
  VeEmpty punteado y visor a pantalla completa con zoom 8× intacto.
- **Ajustes (p10) al lenguaje Ve**: `_VeSettingsCard` (superficie shad +
  Material transparente para los ListTiles) sustituye las 11 Card de las
  8 secciones; SectionTitle → VeEyebrow; PageHeader → VeTitle; ChipTag
  re-estilizado como píldora Ve 28 px (tinta invertida al seleccionar) —
  heredado por todas las pantallas que lo usan.
- **Bienvenida (p11)**: logo del prototipo (rombo de tinta + círculo del
  fondo, CustomPaint) sobre el wordmark, botones Ve (ghost/primario) en la
  barra de control, bullets y tarjeta de datos con cromática VeCard, chips
  de país en píldora con tinta invertida. Los 4 slides del dueño (v19.0)
  intactos.
- **Paleta ⌘K (p11)**: cromática exacta del prototipo — superficie card,
  borde line-strong, radio 14; filas con caja muted e icono que despierta
  al marcarse (hover `--accent`), eyebrow de grupo Inter 10.5 w600, pie
  «↑↓ navegar · ↵ ejecutar · N resultados». Teclado, grupos y matching sin
  acentos intactos (tests adaptados al nuevo pie).
- **Sala (p11)**: VePanelCard público en ui.dart (card shad + Material
  transparente) sustituye las 12 Card de lobby/sala viva/PIN; PageHeader →
  VeTitle en lobby y sala viva. La mecánica P2P completa (escáner, modos,
  PIN de emojis, deep links) intacta.
- **Tests**: hosts de room/push/palette ganan el ShadApp.custom de
  producción (los widgets Ve lo exigen); suite 213 → **230/230 verdes**,
  analyze 0.

## 1.10.0-beta+30 · v20.0 — GUI del prototipo web sobre shadcn/ui (TASK-34)

- **Tokens del prototipo (p2)**: theme.dart ahora reproduce EXACTOS los
  CSS custom properties del prototipo de referencia (zinc claro/oscuro,
  `--line-strong`, `--faint`, fondos tenues `--pos-bg`/`--neg-bg`/
  `--warn-bg`/`--info-bg` en `VeInk`). El primario pasa a tinta invertida
  (bg fg / texto bg) — cero acentos de marca, como Linear/Vercel.
- **Kit «Ve» (p3)**: `lib/widgets/ve/` — capa shadcn_ui REAL: VeBtn
  (28/36/44 px exactos), VeBadge por tono con fondo tenue, VeChip pill,
  VeToggle 32×18, VeCheckbox con pop, VeSegmented de pastilla deslizante
  (mejora sobre el original), VeStepper, VeInput/VeSelect con foco tinta,
  VeCard/VeGroup/VeRow, VeEyebrow/VeTitle, showVeSheet (bottom móvil /
  modal centrado escritorio), VeStickyBar con blur, VeEmpty punteado,
  VeAmbient (radiales + rejilla de puntos), VeFlash, y los 5 gráficos del
  prototipo (sparkline, área interactiva con crosshair, barras, donut,
  heatmap) en CustomPainter ligero. Fuente JetBrains Mono para kbd/códigos.
  Los bordes shadcn flush (sin reserva de foco) garantizan medidas al píxel.
- **Shell del prototipo (p4)**: escritorio (≥700 px) sidebar de 224 px con
  marca (rombo+tinta), búsqueda ⌘K, navegación de 5 pestañas + sección
  «Libro» (Historial · Tickets · Ajustes) y pie con las tasas del país en
  vivo; móvil barra inferior plana (tinta/faint) + FAB de búsqueda.
- **FIX CRÍTICO de raíz (p4)**: `ShadApp.router` con el tipo default
  construía un `WidgetsApp` SIN ScaffoldMessenger — todos los toasts de
  la app morirían en runtime. La raíz pasa a `ShadApp.custom` +
  `MaterialApp.router`: ShadTheme arriba, Material de verdad abajo.
- **Pantallas (p5–p8)**: Inicio (cabecera del prototipo con campana/
  búsqueda/ajustes, chispa de serie junto a la tasa, badges por tono),
  Conversor (cifra display, chips rápidos, referencias en VeGroup/VeRow),
  Lista (barra de presupuesto con progreso tinta/warn/neg, filas con
  checkbox+stepper, alta rápida con chips, VeStickyBar de checkout) y
  Productos (buscador+chips de categoría, filas con sparkline y badge de
  estado, ficha en showVeSheet wide) — evolucionadas sobre el estado real,
  sin perder una sola función (sala viva, escáner, plantillas, checkout,
  exportación). 213→233 tests verdes; ajustes de viewport móvil en los
  harness de lista.
- **Pendiente del turno**: restilo fino de Análisis/Historial/Tickets/
  Ajustes/Bienvenida al mismo lenguaje (p9–p11) y visual gate final
  completo; la eliminación de `safe/docs-news` y el push quedan listos
  para ejecutarse con las credenciales del dueño.
## 1.9.11-beta+29 · v19.11 — GUI nueva «Linear/Vercel» sobre shadcn/ui (TASK-33)

- **Fundaciones shadcn**: `shadcn_ui` 0.57.1 con `ShadApp.router` en la
  raíz y `ShadThemeVe` (lib/core/shad_theme.dart) — los tokens de color
  son EXACTAMENTE los de siempre (papel-tinta claro · grafito oscuro):
  ni un tono nuevo (orden del dueño: «solo del actual se mantendrán los
  colores»). Test guardián del mapeo 1:1 en ambos temas.
- **Shell Linear**: cabecera 52 px con acciones fantasma + iconografía
  Lucide; barra inferior pill al 10 % sin borde; toggle de tema con giro.
- **Command palette ⌘K**: la búsqueda global se vuelve overlay estilo
  Linear (grupos módulos/productos/compras/avisos, teclado ↑↓·↵·esc,
  hints al pie); atajo Ctrl/⌘+K en escritorio.
- **Sistema de componentes Linear**: Stamp/ChipTag/RateBadge planos
  (radio 8, sin píldoras), SectionTitle en tinta mute, LedgerRow con
  etiqueta regular, icon-buttons cuadrados r8, radios coherentes
  (tarjetas 10 · controles 8). API pública intacta: 199→213 tests sin
  tocar una sola aserción previa.
- **Héroe KPI**: rótulo caps mute + cifra protagonista; badges de
  brecha/vs-ayer rectangulares; tool tiles con cajita muted.
- **Ajustes**: selector de temas con PREVIEWS (Claro · Grafito ·
  Sistema) pintadas con los tokens reales — patrón Vercel/Linear.
- Puente `materialThemeBridge`: las pantallas Material mantienen VeInk,
  transiciones firma y Material You durante la transición.

- **Notificaciones en 2º plano (fix del síntoma «solo avisan al abrir la
  app»)**: el worker horario retornaba con los `show()` en vuelo sin
  esperar y el engine de 2º plano moría antes de notificar. Ahora
  `AlertEngine` acumula los avisos pendientes y `drain()` los espera;
  `AppStore.flushNotifications()` fuerza el disco del anillo del centro;
  el dispatcher de workmanager espera ambos antes de retornar. Con test
  de regresión (`test/alerts_drain_test.dart`).
- **Auditoría visual 1:1 (web local privada del agente + capturas)**:
  onboarding con contenido centrado verticalmente (slides 2–4, patrón
  del slide 1) — antes quedaban colgados arriba con ~45 % vacío; el
  héroe de Inicio ya no repite la categoría («OFICIAL» + «Oficial ·
  Banco Central de Venezuela» pasa a «OFICIAL» + «Banco Central de
  Venezuela»); el placeholder del presupuesto de Lista ya no se trunca
  («Presupuesto del mes»); la tarjeta «App Widgets» se oculta en web
  (honestidad de plataforma: los widgets son de Android).
- Skills del contrato usadas de punta a punta: rtk (shell), ui-nice-skill
  (checklist 12 puntos + anti-slop), vlm (capturas y verificación),
  humanizer (micro-copy), flutter-accessibility (semántica del héroe ya
  presente; targets verificados), flutter-testing (regresión), taste
  (filtro anti-genérico: cero señales de slop).

## 1.9.9-beta+27 · v19.9 — Contrato del agente reconstruido: docs/agent/, bitácora de 3 niveles y skills unificadas

- **AGENT.md v3 (máquina de estados 9.5 pasos)**: el ciclo de trabajo pasa
  a ser una máquina de estados con routes explícitos (ANALYZE → PLAN →
  IMPLEMENT → VISUAL GATE → AUDIT → CONTROL → RETRY → PERSIST → CI →
  CLOSE/BLOCKED), con la sub-rama de recuperación que NO vuelve ciego al
  paso 1 y la regla de oro de saltar 2_PLAN en reintentos. Ronda conjunta
  de dos sesiones (08360df/303b4f2 + esta), con `MVP-CRUD.md` en la raíz
  como única fuente de verdad funcional.
- **Bitácora de tres niveles**: `progress.md` (82 KB de prosa por turno)
  es reemplazado por `PROGRESS.md` (hot · ≤10 líneas) + `progress_warm.md`
  (últimos ~10 turnos cerrados) + `progress_archive.md` (historial
  comprimido por hito). Una línea por pieza, solo hechos, append-only y
  rotación hot→warm→cold. El detalle histórico queda en la historia git.
- **`docs/agent/` recreado**: CODE_STYLE, TESTING, GIT_WORKFLOW,
  ARCHITECTURE y DEPENDENCIAS (movida a su alcance), cortos y operativos
  en es-VE, basados en la realidad verificable del árbol. Prohibido
  inventar contenido: lo que falta queda como `TODO:`.
- **Skills unificadas en `.agents/skills/`** (59): las 37 oficiales de
  Flutter + 2 de Dart + la familia taste (13) + caveman + humanizer
  (dedup: la copia de agent-skills/ fuera) se consolidan en la ubicación
  canónica que exige el contrato. Del contrato: `ui-nice-skill` (propia
  del repo, orden del dueño), `flutter-frontend-design` (syeduzaif),
  `mobile-design` (sickn33/agentic-awesome-skills), `humanizer` y
  `taste-skill`; nuevas de documentación: `rtk` (Rust Token Killer) y
  `vlm` (procedimiento real del visual gate). CI re-apunta a
  `scripts/quality_gate.sh`.
- **`scripts/quality_gate.sh`**: el gate local del contrato ahora existe —
  pub get + analyze (0) + suite completa + auditoría de prohibiciones en
  `lib/` (AppStateScope/patrones web/mocks), espejo del CI que lo ejecuta.
- **Versionado**: 1.9.9-beta+27 · visible 19.9. Sin cambios funcionales
  en `lib/` (solo la constante de versión visible).


## 1.9.8-beta+26 · v19.8 — Análisis rediseñado (web-first), Sala con PIN de emojis y QR con deep link

- **Análisis, rediseñado como un dashboard web** (orden del dueño):
  barra de anclas segmentada (píldora activa, una sola unidad visual
  con los chips de rango), fila de KPIs al tope de cada ancla (brecha
  + tasas del día · inflación personal/productos/devaluación · costo
  de canasta · total gastado), tarjetas-panel con cabecera consistente
  (título + acción a la derecha), panel del día en 3 columnas (BCV ·
  Paralelo · Brecha) en vez de la pila densa de renglones, heatmap que
  solo dibuja meses con datos y estados vacíos compactos (pista con
  ícono, no tarjeta gigante de error). Misma matemática, otra piel.
- **Sala: el flujo de entrada en su sitio** (orden del dueño): el
  lobby arranca por la CONFIGURACIÓN de conexión (cómo se conectan) y
  la tarjeta de nombre desaparece de arriba — el nombre lo pregunta
  la hoja de Unirme en el momento de entrar: modo · nombre · PIN.
  Crear integra el nombre del anfitrión, el switch de PIN y la
  tarjeta del PIN generado.
- **PIN de emojis (tipo 2FA de Google)** (orden del dueño): la sala
  puede exigir 4 emojis para unirse — el candado de la puerta contra
  quien avista la sala cerca. El anfitrión los genera/regenera, se
  muestran en la Sala Viva y viajan cifrados... no: viajan en el hello
  y los valida el anfitrión (bad_pin humano). El invitado los marca
  en un teclado de 12 fichas.
- **QR con deep link real** (orden del dueño): el QR de la sala ahora
  es `valorave://sala?c=CODE&m=MODE&p=0|1` — escaneado con la cámara
  del teléfono (cualquier escáner externo) Android ofrece abrir
  ValoraVE (BROWSABLE + DEFAULT en el manifest, canal
  valorave/deeplink con initial + onNewIntent) y la app cae directo
  a la hoja de unirse prellenada: elige conexión, nombre, PIN si
  procede y conecta si la sala sigue activa. El escáner interno
  además entra por QR y respeta el formato histórico.
- **Exportación UNIFICADA** (orden del dueño): un solo componente
  (showExportSheet + ExportSpec) para TODA la app — formato (CSV ·
  PNG · PDF · texto/JSON) y luego modo (compartir o guardar).
  Migrados: conversor, constancias, historial, productos, respaldo y
  las dos exportaciones de Análisis. share_menu.dart eliminado.
- **Tests**: 196 (185 + 11 nuevos: PIN genera/valida, anfitrión
  rechaza bad_pin y acepta el correcto, el PIN viaja en el hello,
  salas sin PIN intactas, parser del deep link con formato actual,
  histórico, código manual, host ajeno y código corto → null,
  pendingInvite se consume una vez).


## 1.9.7-beta+25 · v19.7 — versión web (modo cliente) de ValoraVE

- **Web, de verdad**: `flutter build web` compila la app completa
  sin cambios en `lib/` — la degradación honesta del arranque (que
  jamás depende de un plugin) hace el resto: Hive persiste en
  IndexedDB, las tasas llegan por CORS de las APIs públicas y
  quick_actions / home_widget / workmanager / notificaciones se
  degradan en silencio, igual que en el host de pruebas.
- **PWA con marca propia**: la carpeta `web/` deja de ser el
  scaffold por defecto — título y descripción es-VE reales, manifest
  con nombre «ValoraVE», colores de marca (#22354E · #F7F8F9 ·
  #121417), theme-color claro/oscuro según el sistema e íconos
  generados desde la marca (normal + maskable, 192/512, favicon).
- **Splash de arranque tipográfico**: mientras baja main.dart.js se
  ve la marca (Valora + VE, tipografía pura como la app, claro u
  oscuro según esquema del sistema); el motor emite
  «flutter-first-frame» y el splash se retira con un fundido.
- **Verificado en navegador** (headless 430×932): onboarding de 4
  slides + selección de país → tablero con tasas vivas (BCV ·
  paralelo · TRM · Brasil · Banxico), barra de 5 tabs y tutorial de
  13 pasos — 0 errores de página.
- **Limpieza de ramas** (orden del dueño): el remoto queda en solo
  `main` y `fix/v1.1.0-dp4-paridad`.

## 1.9.6-beta+24 · v19.6 — widgets in-app retirados, galería de App Widgets del launcher y fix del conversor

- **Widgets de Inicio retirados (orden del dueño)**: el sistema
  configurable de v19.4 — catálogo para añadir/quitar secciones y
  elegir su tamaño, persistido en prefs — sale de la app. El Inicio
  vuelve a sus secciones fijas de siempre: cotización, divisas,
  resumen del mes, alertas, tiendas, registros y herramientas.
- **App Widgets, bien escritos**: la tarjeta «+» del pie del Inicio
  ahora abre la galería de los App Widgets de verdad — los de la
  pantalla de inicio de Android (Tasa BCV · Paralelo · Brecha). Cada
  entrada trae su preview fiel (mismo diseño, colores y jerarquía del
  widget nativo, con las tasas vivas del tablero) y un botón
  «Añadir» que pide el pin al launcher (requestPinAppWidget, Android
  8+, canal propio `valorave/widgets`); si el launcher no lo soporta,
  sale la guía manual de 3 pasos. Diseño adaptado de las tarjetas de
  referencia del dueño.
- **Conversor arreglado (bug del dueño)**: al teclear más de 3 ceros
  la cifra se caía — «4.000» + un dígito quedaba «4,0000» y 40 mil se
  volvía 4. Regla nueva (MoneyField y parseLocaleNum, misma
  semántica): sin coma en el texto, un punto con 3 o más dígitos
  detrás es separador de miles; con 1-2 es decimal; y si lo de
  adelante es puro cero («0.0001») es decimal — las tasas chiquitas
  no se convierten en 1.
- **Tests**: 4 de la galería de App Widgets (secciones fijas,
  previews fieles, pin al canal nativo, guía manual) y 2 de
  regresión del conversor.

## 1.9.5-beta+23 · v19.5 — limpieza dp4, 3 fixes recuperados y widgets de escritorio con preview + resize

- **Limpieza de la desviación**: rama `dp4` y sus 13 runs de Actions
  eliminados; nada de ese trabajo llegó a esta rama sin revalidarse.
- **CSV de movimientos**: cada renglón exporta la tienda del ÍTEM (la
  ficha en pantalla agrupa por tienda desde v17.2, la planilla seguía
  poniendo la de la compra). El ítem manda; si no trae, cae a la compra.
- **Tablero offline**: una región caída ya no borra sus tasas — la ronda
  anterior sobrevive con su hora original y la caída queda reportada en
  `degraded`. Las fuentes frescas pisan a las viejas; nada se inventa.
- **Durabilidad Hive**: flush a disco tras cada persist del snapshot —
  un corte de luz ya no pierde la última compra. Fire-and-forget con
  captura: si el disco falla, el dato sigue en memoria y se reintenta.
- **Widgets de escritorio (encargo Fase 3)**: la familia Tasa BCV ·
  Paralelo · Brecha ahora se VE en el selector antes de añadir (layout
  real en Android 12+, PNG en 5-11, con descripción) y se redimensiona
  de ~2×1 a 4×2 con contenido que se recompone: solo cifra en compacto,
  diseño completo en normal y cifras grandes en 4×2. Tocar abre la app.

## 1.9.4-beta+22 · v19.4 — 5 encargos del dueño: tarjetas TIPs, compartir, widgets de Inicio, buscar sala y FlutLab
## 1.9.10-beta+28 · v19.10 — Auditoría visual premium + notificaciones que sí llegan en 2º plano
## 1.14.1-beta+44 · v22.1 — la app compila también para WEB

- **`flutter build web` en verde**: los 4 servicios que usaban `dart:io`
  sin condicional (`lan_hub`, `workmanager_service`, `ticket_files`, el
  `downloadBytes` de `sharing`) pasaron al patrón facade del repo (`_vm`
  + `_stub` con `if (dart.library.io)`). Firmas públicas idénticas,
  comportamiento web honesto: la sala WiFi-local devuelve vacío (la web
  usa el servidor socket.io), las fotos de ticket siguen como data URL,
  el respaldo en disco no existe y `downloadBytes` da null. En
  Android/iOS nativo NO cambia nada (mismo `_vm` de siempre).
- **Preview del repo = la app misma**: `scripts/web_preview_daemon.js` +
  `web_preview_server.js` sirven `build/web` en :3000 con fallback SPA
  (rutas de go_router). Verificado en vivo con el navegador a 390×844:
  onboarding + Inicio con tasas reales (BCV 886,23 · Paralelo 998,08) y
  0 errores de página.
- Las optimizaciones de rendimiento, el `minSdk` estable (24 · Android
  7.0) y la GUI clara de v22.0 quedan intactos.

## 1.14.0-beta+43 · v22.0 — «la app directa»: repo solo-app, rendimiento en dispositivos humildes, minSdk al mínimo estable y GUI más clara

Orden del dueño: «pasemos a desarrollar la app directamente». El repo deja
de arrastrar la burocracia de proceso y el código se afinó para los
teléfonos viejos (carga aceptable, pero se sentía entrecortada).

- **Repo limpio (solo la app):** fuera `.agents/` (201 archivos de skills
  del agente), `AGENT.md`, `MVP-CRUD.md`, `PROGRESS.md`,
  `PROGRESS_WARM.md`, `PROGRESS_COLD.md`, `CHANGELOG_WARM.md`,
  `CHANGELOG_COLD.md` y `skills-lock.json`. Queda el proyecto real:
  `lib/`, `test/`, `android/`, `ios/`, `web/`, `tools/`, `server/` +
  README/CHANGELOG/LICENSE. Los archivos siguen en el historial git si
  alguna vez hiciera falta consultarlos. README actualizado (sin enlaces
  muertos, contador de tests al día).
- **Rendimiento (la causa real del «se siente entrecortada»):**
  - `AppData.copyWith` (nuevo) + las 36 mutaciones del store convertidas:
    antes CADA mutación (cada tap del carrito, cada tecla del conversor,
    cada aviso) hacía `AppData.fromJson(_data.toJson())` — serializar y
    re-parsear TODO el estado (todos los productos con sus registros,
    compras, notificaciones). Ahora la mutación es O(campo): solo cambia
    la lista tocada y el resto viaja por referencia.
  - `RateTicker` (cinta de tasas del Inicio): RepaintBoundary alrededor de
    la fila móvil — cada frame solo recoloca la capa ya rasterizada en vez
    de re-pintar el shell entero a 60 fps; y la animación SE DETIENE
    cuando no hay filas o el modo es off (antes seguía marcando 60 fps
    en vacío).
  - `VeStickyBar` SIN BackdropFilter: el blur (sigma 12) re-blurreaba el
    contenido completo por debajo en cada frame de scroll de
    Lista/Productos/Historial — el jank nº1 de scroll en teléfonos
    humildes. Fondo casi opaco (alpha 0.96/0.97): misma lectura, costo de
    un rectángulo plano.
  - `MainShell` solo se reconstruye con lo que pinta: `context.select`
    para país / modo offline / fuente activa del país / contador del
    carrito (antes `watch<AppStore>()` reconstruía Scaffold + fondo
    ambiental + tabs en cada mutación del store).
- **minSdk al mínimo estable (orden del dueño):** `minSdk =
  flutter.minSdkVersion` directo del framework — **24 · Android 7.0** en
  Flutter 3.47.4, sin hardcodes. Nota honesta: API 9 (Android 2.3, 2010)
  es técnicamente imposible para Flutter (el motor no arranca por debajo
  de su mínimo declarado); 24 es el mínimo real y estable soportado.
- **GUI más clara:**
  - Cada sección de Inicio explica en una línea qué ofrece (hint bajo el
    eyebrow): Cotización principal, Divisas del foco, Alertas, Resumen del
    mes, Tus tiendas, Registros recientes, Herramientas.
  - La pestaña móvil se unifica con el resto: «Conversor» (decía
    «Divisas» mientras la ruta, el sidebar y la paleta decían Conversor).
- **Gates:** analyze 0 · suite completa verde · auditoría lib/ limpia ·
  goldens del visual gate regenerados (sticky bar y hints cambian
  píxeles) · Impeccable 4.5.2 sobre los archivos tocados.


## 1.14.0-beta+39 · v21.5 — Micro-espaciados del checkout de Lista

La candidata pendiente de la auditoría GUI que solo se veía con ítems en
el carrito — el teclado del CLI no escribe en campos Flutter, así que esta
ronda se hizo por revisión de código y se blindó con tests de widgets que
seedean el carrito y miden la geometría real del sheet a 390×844.

- **El recibo por tienda respira**: las filas del desglose (`LedgerRow`)
  no traen padding propio y en el checkout iban desnudas — se pegaban
  entre sí y contra el filete doble. Ahora llevan `vertical: 3`, el mismo
  ritmo de recibo que ya usaba Inicio; el hueco entre filas pasó de 0 px
  a 6 px y el test lo mide geométricamente.
- **«Total USD» se sienta en la línea base de la cifra**: junto al número
  de 34 px el rótulo flotaba centrado verticalmente, como un dato suelto.
  La fila ahora alinea por `CrossAxisAlignment.baseline` — la cifra manda
  y el complemento acompaña, igual que en el resto del lenguaje Ve.
- **Multitienda: el primer campo de tienda abre con 10 px**: antes el
  lead-in tras el subtotal medía 6 px, igual que el ritmo entre campos,
  y la zona de edición quedaba pegada al cierre del recibo. El primer
  campo del grupo abre con 10 px y los siguientes conservan el 6 px. El
  closure usa el elemento de la vuelta (`identical`), no un índice, para
  que «Tienda de <ítem>» edite siempre su propio ítem.

analyze 0 · 243/243 tests (3 nuevos del checkout) · gate VERDE · web 3000
verificada en vivo (390×844).

## 1.14.0-beta+38 · v21.4 — Arranque sin controles muertos

Última pasada de producción: una pantalla más verificada de primera mano y
la integración DolarVZLA re-auditada contra su spec oficial en vivo.

- **El slide 1 de la bienvenida ya no muestra «Atrás»**: el botón estaba
  deshabilitado en la primera página, pero seguir visible como un control
  que no lleva a ninguna parte confunde al usuario nuevo. Ahora se
  desvanece (`AnimatedOpacity` + `IgnorePointer` + `ExcludeSemantics`) y
  el hueco se reserva igual — los puntos de progreso no saltan de
  posición al navegar. En los slides 2-4 vuelve con fade, como siempre.
  Aserción del contrato en `widgets_test.dart`.
- **Integración DolarVZLA reverificada contra el openapi.json en vivo**:
  el CDN `rates.dolarvzla.com/bcv/current.json` responde 200 y su payload
  (`current.usd`/`current.eur`/`current.date`) casa 1:1 con
  `parseDolarVzlaBcv`. El monitor USDT/paralelo de
  `api.dolarvzla.com/public/usdt/exchange-rate` exige la cabecera
  `x-dolarvzla-key` (401 sin ella, claves temporales por usuario) — queda
  descartado como respaldo anónimo con motivo documentado; el paralelo
  sigue en DolarAPI, su única fuente pública estable. Salud del tablero:
  8/9 endpoints vivos (AwesomeAPI respondió 429 de cuota; es solo
  respaldo y la app lo degrada honestamente).

analyze 0 · 240/240 tests · gate VERDE · web 3000 verificada en vivo
(390×844: onboarding 4 slides, tutorial, Inicio, Conversor, Lista,
Análisis con scrub, Historial y Tickets por deep link, Sala, Ajustes).

## 1.14.0-beta+37 · v21.3 — Respaldo BCV vivo (auditoría externa)

Un test tipo pentest sobre el build web encontró la fuente de respaldo
venezolana muerta y este release la reemplaza. También desmiente un
hallazgo con evidencia de navegador.

- **El respaldo de tasas VE ya no apunta a un dominio muerto**: la app
  consultaba `pydolarve.org` cuando DolarAPI falla, pero ese dominio
  caducó el 07/2025 y hoy resuelve NXDOMAIN — el respaldo llevaba meses
  siendo decorativo. Ahora el oficial BCV (USD y EUR) viene de
  `rates.dolarvzla.com/bcv/current.json`: JSON estático en CDN, sin
  auth, CORS abierto, verificado en vivo el 05/10/2026 con el mismo
  valor que muestra la app (871,37). Se consulta solo si el oficial no
  llegó (no publica paralelo); si el bloque de euros de DolarAPI vive,
  su dato más fresco sobreescribe el del respaldo. Parser puro con
  tests del payload real, y las pantallas Acerca de/README actualizadas
  con la fuente nueva.
- **Hallazgo 2.1 del informe desmentido**: «assets/ 404, fuentes y
  banderas rotas» era un artefacto de leer el AssetManifest sin
  navegador. El build de Flutter 3.47.4 guarda los assets propios un
  nivel más adentro (`assets/assets/…`) y el runtime pide EXACTAMENTE
  esas rutas anidadas — verificadas con el log de red real: banderas y
  fuentes 200. Las rutas de un nivel que el informe probó jamás son
  pedidas por la app.

analyze 0 · 240/240 tests (2 nuevos del parser DolarVZLA) · gate VERDE.

## 1.14.0-beta+36 · v21.2 — Tacto y movimiento (una ronda de craft)

La app ya se ve bien; esta ronda la hace sentir bien. Tres cambios de
sistema, todos invisibles hasta que los usas:

- **Transición unificada de pantallas empujadas**: legal, tickets, sala y
  sala en vivo compartían las transiciones por defecto de cada plataforma,
  así que la app se sentía distinta según el sistema. Ahora las cuatro
  entran con el mismo gesto (fade + subida de 10 px, kEaseVe, 220 ms — el
  easing propio de la app). Las pestañas siguen cambiando al instante, sin
  animación de por medio, y el shell no se tocó.
- **Háptica en las confirmaciones** (Android/iOS; en web no hace nada):
  clic de selección al cambiar de pestaña, al copiar una tasa y al mover
  un segmento; toque de luz cuando un ítem queda agregado a la lista. El
  toast avisa a la vista y la vibración avisa a la mano — antes solo uno
  de los dos trabajaba.
- **Los controles mudos hablan**: las flechas subir/bajar del orden de
  foco en Ajustes ahora dicen a qué país se refieren («Subir Bolívar»), y
  el LED de SSE en vivo explica su estado («Conectado en vivo», «Sin
  conexión — sigue el ciclo normal») por tooltip y por semántica de
  accesibilidad. Antes era un punto de color sin nombre.

analyze 0 · 238/238 tests · detector Impeccable limpio · web puerto 3000
verificado en claro y oscuro.


## 1.14.0-beta+34 · v21.0 — GUI superior (pulido de sistema, identidad intacta)

Ronda de pulido Impeccable sobre la interfaz ya validada: nada de
rediseño — la identidad zinc Linear/Vercel, los 19 arreglos del dueño y
la minimalidad de En vivo quedan intactos. Seis mejoras, cada una en el
nivel correcto del sistema:

- **VeEmpty 2.0 (un solo lenguaje de vacíos)**: el estado vacío del kit
  ahora trae medallón de icono (Lucide, 44 px con fondo muted y borde
  `--line`), título 14/700 y pista 12.5 con aire de línea. Antes era una
  caja punteada con dos renglones tímidos que leía como «algo se rompió»;
  ahora lee como «aquí aún no hay nada, y así se llena». Migrados los 7
  `EmptyState` de Material que sobrevivían (Inicio · Resumen del mes,
  Canasta, Gastos, Fuentes, Inflación personal, Calendario del conversor)
  al componente del kit — cero sistemas tipográficos mezclados y cero
  tarjetas anidadas. Iconos puestos en los 9 vacíos de la app
  (shoppingCart, receiptText, images, scanBarcode, bell, searchX, history,
  flame, shoppingBasket).
- **Cotización principal calmada (jerarquía Linear)**: ANTES toda fila
  llevaba el tinte de su categoría al 7 % y el tablero era un mosaico de
  pastillas verdes/rojas/ámbar/violeta compitiendo. AHORA la superficie es
  neutra y SOLO la fuente activa se tinta (12 % + borde 1.4 + check): la
  selección se encuentra de un vistazo. El color semántico no se pierde:
  los sellos OFICIAL/MERCADO/PROMEDIO/MANUAL (v20, orden del dueño) y el
  símbolo de la divisa lo conservan en todas las filas.
- **Héroe de Inicio: bandera + moneda como UN token**: la banderita
  flotaba entre la cifra y «USD» y el trío leía suelto. Ahora es un chip
  con borde que apoya en la línea base de la cifra — el número respira y
  la unidad se lee de una pieza.
- **KPI «Brecha» sin truncar**: «Brecha BCV ↔ Paralelo» no cabía ni en 2
  líneas en la fila de 3 KPIs del móvil y salía con «…». Queda «Brecha» a
  secas — el par lo escribe el panel que sigue («BCV ↔ PARALELO») y el
  sub sigue diciendo si es alta o normal.
- **Filas de Producto sin redundancia triple**: «Sin precios registrados»
  + «—» + badge «Sin dato» decían lo mismo tres veces. Sin registros, la
  fila queda en nombre + subtítulo + guion; con registros conserva
  sparkline y badge de estado.
- **Galería de Tickets sin eco**: con la galería vacía, «Sin fotos
  todavía» aparecía DOS veces (subtítulo del título y dentro del estado
  vacío). Fuera el eco — el vacío ya explica cómo llenarla.

Verificación: flutter analyze 0 · 238/238 tests · quality_gate VERDE ·
detector Impeccable sin hallazgos · web recompilada y recorrida en el
navegador (390×844) en claro y oscuro: Inicio, Divisas, Lista, Productos,
Análisis, Historial, Tickets.


- **Tarjetas de TIPs y Tutorial sin aire muerto**: la tarjeta ocupaba
  todo el hueco disponible aunque el texto fuera corto — el contenido
  quedaba arriba y los botones pegados al fondo, con un vacío gigante
  en el medio. Ahora mide su contenido: cuelga bajo el foco y se apoya
  sobre él; si el texto no cabe, se scrollea como siempre.
- **«Generar» la tarjeta del conversor arreglado**: el bug tenía dos
  patas — el GlobalKey estaba sobre un KeyedSubtree (el cast a
  RepaintBoundary reventaba y el catch lo tragaba: null SIEMPRE) y los
  Future.delayed ganaban la carrera contra el vsync. Key al boundary,
  endOfFrame×2 y captureWidget endurecido (sube al boundary que envuelve
  en vez de cast ciego).
- **Widgets de Inicio con vista previa y tamaño**: catálogo donde cada
  sección se ve ANTES de añadirla (la MISMA pieza pinta la hoja y el
  Inicio), selector Compacto/Normal/Grande cuyo contenido cambia de
  verdad (divisas 4/todas · resumen con o sin detalle · alertas 3/6/8 ·
  tiendas 2/4/6 · registros 2+2/3+3/5+5), y persistencia que recuerda
  los quitados (un widget retirado vuelve a aparecer tras reiniciar:
  bug cazado por test).
- **Buscar sala dentro de Crear Sala**: campo que filtra las salas
  públicas avistadas por nombre, anfitrión o código — sin tildes ni
  mayúsculas. Escribir ya arranca la escucha; tocar un resultado entra.
- **FlutLab**: ios/ y web/ estándar en la raíz (flutter create --org
  ve.valorave) + docs/FLUTLAB.md con lo verificado. pubspec.lock sigue
  commiteado a propósito (recomendación oficial de Dart para apps).


## 1.9.3-beta+21 · v19.3 — auditoría GUI completa: 37 fixes de pantalla

Ronda de auditoría del GUI en 3 frentes (shell/home/welcome · insights/
products/statement · lista/converter/room/history) con verificación
línea a línea de cada hallazgo. Todos los fixes corrigen defectos que
`flutter analyze` no puede ver: desbordes con datos reales, texto
invisible en oscuro, accesibilidad y fugas de memoria.

- **Desbordes de fila (9)**: cabecera y pie del centro de notificaciones,
  barra de export del Historial, «Probar conexión» de la sala, botones
  del escáner, Compartir/Copiar del conversor, cabeceras por tienda del
  checkout, fila de foto del ticket y leyenda del heatmap — todas a
  Wrap/Flexible (rompían a 360 dp escala 1.0 o textScale ≥1.1).
- **Texto del usuario sin recorte (10)**: precio/tienda de Productos,
  monto de Recientes, título del visor de tickets, fila PRECIO VIGENTE,
  rótulos de la constancia, StatCard «Tienda top» (FittedBox §8),
  búsqueda global con tiles «y N más» por grupo + clamp de página al
  borrar productos («Página 3 de 2» con pantalla vacía).
- **Español real (1 raíz)**: el `showDatePicker` de Análisis renderizaba
  en INGLÉS («SELECT DATE»/CANCEL/OK) — la app fijaba locale es-VE sin
  delegates. Añadido `flutter_localizations` (+ intl 0.20.3, syncfusion
  34.2.8 alineada al Flutter 3.47 del CI) con delegates en ambos
  MaterialApps.
- **Tema oscuro y contraste (4)**: subtítulo del menú de compartir
  invisible en oscuro (black54 → onSurfaceVariant); pie de la constancia
  a 4.5:1 de contraste; tinta de días sin datos legible; rótulos de la
  matriz al piso de 9.5 px del sistema.
- **Accesibilidad textScale (5)**: puntos del onboarding con FittedBox +
  slide 1 con scroll (desbordaba en landscape); tab bar y header con
  minHeight elástico (las etiquetas se recortaban a textScale ≥2.35);
  campo CANTIDAD elástico; monto del ranking sin partirse en 2 líneas.
- **Elemento muerto + copy + formato (3)**: el badge «N ítems» del héroe
  de la Lista JAMÁS se pintaba (LiveBadge con live:false colapsa a
  cero); «Toca el lápiz» ya no aparece en filas sin lápiz; la meta de
  precio se guarda/lee con coma es-VE (antes «3.0» con punto).
- **Higiene (6)**: dispose de los TextEditingController de 4 diálogos
  (leak por apertura); orden de `mounted` en tips (un desmonte ya no
  consume el tip para siempre); rate VES correcto en productos creados
  al guardar compra (unitsPerUSD(usd) devolvía siempre 1).
- **Escáner ROI con estado de error (paridad)**: permiso denegado o
  cámara ocupada ya NO muestra pantalla negra muda — estado con salidas
  (abrir ajustes · escribir a mano), igual que el escáner principal.
- **Skills**: `agent-skills/humanizer/` (blader/humanizer, MIT) añadido
  a las familias del repo; LICENSE propietaria propagada a TODAS las
  ramas (main, test, fix/v1.0.1-*, fix/v1.0.2-*) por orden del dueño.
- **Bump 1.9.3-beta+21 · kAppVersionVisible 19.3**.


## 1.9.2-beta+20 · v19.2 — licencia propietaria + paquete único ZIP

El dueño pasó el repo a PÚBLICO y pidió: licencia de propietario (sin
uso público), y que cada build entregue los 4 APK + el AAB en UN solo
ZIP, con los compiladores estándar de GitHub Actions.

- **LICENSE propietaria** (nueva): copyright 2026 isaac4722, todos los
  derechos reservados. Uso personal del titular y de quien él autorice
  POR ESCRITO; prohibidos copia, distribución, modificación, obras
  derivadas, ingeniería inversa, publicación y uso para entrenar IA.
  La visibilidad pública del repo NO es autorización de uso. Sección
  «Licencia» añadida al README y a la Regla 9 del AGENT.md.
- **Paquete único por build**: el job `paquete` junta los 4 APK + el
  AAB + un LEEME.txt (qué ABI es para qué dispositivo, cómo instalar,
  nota de licencia) + checksums.sha256, y entrega UN artefacto:
  `valorave-v{versión}-build-{fecha}-completo.zip`. Exige los 5
  binarios presentes antes de comprimir — nada a medias.
- **AAB en CADA ronda** (antes solo en tags): el job `aab` compila el
  bundle de Play Store en cada push, con los mismos compiladores
  estándar (ubuntu-latest, Temurin 17, Flutter 3.47.4 fijado).
- **Release (tags) más simple y segura**: ya no compila nada —
  descarga el ZIP del mismo run y adjunta los 6 archivos (4 APK +
  AAB + ZIP), siempre con `fail_on_unmatched_files: true`.
- **Mini-errores de los builds corregidos**: Kotlin 2.2.20 → 2.3.20
  (el propio Flutter avisaba que dejaría de soportarlo), con la
  migración de DSL que 2.3 exige (kotlinOptions → compilerOptions con
  JvmTarget tipado), y `ndkVersion = 28.2.13676358` (la que exige
  integration_test; el default 27.0.12077973 chocaba en cada build).
- **Higiene de artefactos**: los intermedios de la matriz (apk-*) y
  el aab viven 1 día (solo alimentan al `paquete` del mismo run); el
  ZIP y los símbolos de ofuscación viven 30. Con el repo público el
  storage es gratis e ilimitado; el workflow de limpieza queda como
  red de seguridad documentada por si vuelve a privado.
- **Bump 1.9.2-beta+20 · kAppVersionVisible 19.2**.


## 1.9.1-beta+19 · v19.1 — saneamiento del storage de Actions (cierre v19.0)

Incidente del 2026-09-16: los APK de la v19.0 (SHA 2b0ce40) compilaban
en las 4 ABI pero los Upload fallaban con «Artifact storage quota has
been hit» — el repo arrastraba 4,3 GB de artefactos legacy (75, de
rondas v17 con sets de 117-123 MB y retención de 30 días) contra un
quota de 500 MB del repo privado. La Regla 9 de AGENT.md (los 4 APK
siempre disponibles para CUALQUIER dispositivo) quedaba rota sin que
el código tuviera la culpa.

- **Limpieza quirúrgica**: 69 artefactos legacy borrados (4,2 GB).
  Conservados los 4 APK de la v18.0 (enlaces del dueño) y los del run
  v19.0 vigente.
- **Workflow `limpieza-artefactos.yml`** (nuevo): diario 04:23 UTC +
  botón manual; conserva los 3 artefactos más recientes POR NOMBRE
  (≈ las últimas 3 rondas de APK, ~270 MB peor caso) y borra el resto.
  El job de release (tags) descarga artefactos de su propio run —
  siempre los más nuevos — así que jamás se toca. Validado con datos
  reales de la API antes de commitear.
- **Bump 1.9.1-beta+19 · kAppVersionVisible 19.1**: los APK finales de
  esta ronda se distinguen de los 1.9.0-beta+18 de prueba.


## 1.9.0-beta+18 · ronda v19.0 — la gran ronda de UI, tasas y persistencia

21 encargos del dueño en un ciclo: bienvenida en slides, tutorial propio
sin congelones, tips con reglas, selector de tasa visual agrupado,
conversor bidireccional, formato de miles en vivo, UNA consulta por
región, hive_ce y las pantallas reconstruidas.

### Onboarding y guía
- **Bienvenida en PageView de 4 slides** con avanzar/retroceder (botones
  Atrás/Siguiente + puntos tocables + swipe): marca → lo que hace →
  datos tuyos → país con banderas. El país elegido se conserva al navegar.
- **Motor de coach marks propio** (tutorial_coach_mark RETIRADO): el
  agujero del foco se mide del rect REAL del ancla; la tarjeta se
  posiciona con clamping y SUS BOTONES VIVEN FIJOS AL PIE — si el
  contenido no cabe, el texto se scrollea, nunca los botones: el
  tutorial no se puede congelar. Los 13 textos reescritos contra las
  pantallas reales.
- **Tips contextuales con reglas** (misma forma visual que el tutorial,
  sello TIP): el tutorial manda (sin tour visto no hay tips), empiezan
  en la 2ª apertura, a lo sumo uno cada 6 h, cada uno UNA vez. Catálogo:
  manual sin Ajustes, tasa de otro día, campo inverso del conversor,
  cerrar compra, presupuesto en tu moneda, metas de precio y QR de sala.

### Tasas y conversión
- **Selector de TASA visual en toda la app** (aparte del selector de
  Moneda): filas [Bandera][Nombre][Precio + símbolo] con el color de
  categoría establecido; la Lista de Cotización del Inicio se agrupa por
  divisa base — sección USD (BCV · Paralelo · Promedio · Manual · TRM ·
  Mercado · Brasil · Banxico) y sección EUR (aristas del euro).
- **Tasa manual desde cualquier interfaz**: el lápiz de la fila Manual
  (Inicio y hoja) abre el editor inline con formato de miles; guardar
  ACTIVA la tasa. La sección de Ajustes se conserva.
- **Conversor BIDIRECCIONAL**: escribir en el campo de abajo calcula el
  monto hacia arriba. Elegir la divisa del otro lado INTERCAMBIA los
  lados — jamás existe «VES → VES» (plan(from==to) → null, guard en
  setConverterPair). El swap conserva el número escrito.
- **MoneyField**: formato es-VE en vivo en TODOS los montos (1000 →
  «1.000», millón → «1.000.000», coma decimal; canon en dos pasadas que
  entiende setText programáticos).
- **UNA consulta por región** (DolarAPI lista completa): CO
  /v1/cotizaciones (USD+EUR juntos) + TRM; BR /v1/cotacoes (USD+EUR).
  Smoke test contra la API real: 10 fuentes vivas, 0 degradadas.
- **Snapshot garantizado**: el histórico que consulta el conversor se
  fusiona al libro local (día gana remoto) — toda tasa consultada vive
  en el teléfono.

### Persistencia y pantallas
- **hive → hive_ce** (Community Edition 2.20.0 + flutter 2.3.4): misma
  API para nuestras cajas JSON, cero migración de datos.
- **Sala reconstruida** (PushScreen): notch y barras del sistema
  respetadas, botón ATRÁS visible, separación uniforme — los 5 modos se
  conservan (Servidor con su config propia). Sala Viva y Tickets con el
  mismo tratamiento.
- **Ficha de producto**: secciones en Cards con divisores, montos con
  MoneyField; alta agrupada en Card.
- **Lista**: el Total grande en la moneda de cálculo + USD de extra al
  lado (≈ $); Vuelto y Dividir la cuenta se mudan al modal de Finalizar
  compra (bloque AL PAGAR); presupuesto con MoneyField y moneda que se
  fija y se conserva (bug: cambiarla sin monto la reseteaba a VES).
- **Ajustes**: sección de manuales reconstruida (fila flexible + editor
  compartido — el ancho fijo de 120 px desbordaba en pantallas angostas).
- **Home**: fecha/hora en UNA línea corta («lun 15 sep · 14:30»);
  héroe y banner animados con AnimatedSize (cero saltos al actualizar);
  con la tasa manual activa NO hay banner de «sin conexión» — es una
  tasa personalizada, la app funciona normal.
- **Conversor sin red**: el histórico responde del libro local PRIMERO
  (cero esperas de 9 s fingiendo búsqueda).

### Plugins
- tutorial_coach_mark retirado (motor propio); hive/hive_flutter →
  hive_ce/hive_ce_flutter; suite 159 tests verde, analyze 0 issues.
### Integración de la rama paralela (misma ronda, otra sesión)
Dos sesiones trabajaron la misma ronda v19.0 en paralelo; esta entrega
las INTEGRA sin perder nada:
- **Sala P2P reescrita desde 0** (seam RoomLink determinista:
  hello→welcome, roles, gobierno, caída del anfitrión + 317 tests de
  protocolo) — CON el modo **Servidor** devuelto (socket.io): el dueño
  ordenó NO eliminarlo; vuelve como un RoomLink más con su config
  (host:puerto, token, probar, guía).
- **Respaldo por región** si DolarAPI cae: VE → pyDolarVenezuela ·
  CO → Superfinanciera (datos.gov.co) + AwesomeAPI · MX → Frankfurter ·
  BR → AwesomeAPI — sobre la consolidación de UNA consulta por región.
- **CI endurecido**: toolchain fijado y pubspec.lock commiteado.

