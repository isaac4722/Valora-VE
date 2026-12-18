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
