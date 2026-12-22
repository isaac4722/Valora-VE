# Changelog


## v60 — Los selectores del dueño: la tasa sin ruido, el promedio por mercado y la precisión completa

Ronda de producto con las órdenes del dueño sobre selectores de tasas,
precisión y ajustes de interfaz. **(1) CRITERIOS DEL SELECTOR:** sin
promedios forzados cuando existe tasa directa de API — el cruce
referencial devuelve vacío y la hoja de fuentes del par sirve la
directa; el «Promedio Referencial» se EXCLUYE del cruce COP↔VES porque
Colombia no suele promediar la TRM con la del mercado (la nueva regla
`marketAverages` lo declara por mercado, no por par: Venezuela SÍ
promedia — su BCV-USDT sigue siendo fuente elegible de VES); la
evaluación contextual no es obligatoria: nada se decide por país a
ciegas. **(2) SELECTOR ACTIVO:** solo el nombre de la tasa y su fecha de
actualización — la línea «1 FROM = N TO» se retiró del Conversor y la
fila de cálculo de la Lista quedó en nombre + frescura (sin el «1 USD =
X» de siempre). **(3) MENÚ SOLO BANDERA + NOMBRE:** las filas del
selector muestran únicamente el nombre junto a su bandera — fuera la
línea secundaria (par · frescura · pista) y todo valor de cálculo; la
hoja de pares igual (bandera de la divisa destino + nombre del tipo).
**(4) OPCIÓN GLOBAL INTEGRADA:** «Seguir usando la global» vive DENTRO
del menú (Conversor directo, hoja de pares y Lista); el botón externo
«Seguir global» se retiró, y elegir la fuente global limpia el override
del módulo. **(5) PRECISIÓN Y REDONDEO:** redondeo = parte entera, coma
y dos decimales; preciso = parte entera, coma y TODOS los decimales
posibles — `fmtNumFull` perdió el techo de 6 de v29 (1/3 →
«0,3333333333333333»; los exponenciales conservan el techo honesto).
**(6) BOTÓN AGREGAR PRODUCTO:** la barra de pestañas se pliega y
despliega ANIMADA (120 ms, en sincronía con el padding del teclado) —
fin de los saltos de ~64 px y del hueco de papel al cerrar el teclado.
**(7) MODAL DE EDICIÓN:** «Quitar» y «Guardar cambios» miden lo mismo
(mitad y mitad, la pauta del kit) y la hoja de media pantalla ya no
reserva el teclado DOS veces (se fue el hueco muerto entre los campos y
los botones). **(8) MÓDULO «MÁS»:** encabezado prominente
`VeModuleHeader` (camino MÁS ▸ pantalla + título grande) en
Productos/Historial/Ajustes y camino MÁS ▸ en las pantallas empujadas
(Tickets, Cuentas, Legal, Actualizaciones). **(9) GALERÍA → LISTA:**
«Ir a la lista de compras» navega directo con `go()` — el `push()` de
una ruta de rama dejaba la pantalla en blanco. **(10) HISTORIAL:** los
botones «CSV compras»/«CSV movimientos» pasan a md — el pie uniforme
del kit, sin apretujón. **(11) CUENTAS DE COBRO:** el estado vacío se
centra vertical y horizontalmente y se enriquece con medallón, guía de
tres pasos y acción directa; el ALTA es pública (`abrirAltaCuenta`) y
la comparten la pantalla y Ajustes.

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

