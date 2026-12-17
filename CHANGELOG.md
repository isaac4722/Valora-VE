# Changelog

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
