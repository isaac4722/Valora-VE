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
