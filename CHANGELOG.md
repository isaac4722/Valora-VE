# Changelog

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
