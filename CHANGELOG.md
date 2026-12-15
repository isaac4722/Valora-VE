# Changelog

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
