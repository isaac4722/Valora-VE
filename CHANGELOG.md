# Changelog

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

