# Changelog


## v65 — Ronda Goldfish diaria: el libro que no siembra ceros y la sala que guarda secretos

Auditoría fresh-context (3 Goldfish read-only: código/lógica · GUI/AA ·
config/docs/deps/permisos/ramas) con 19 hallazgos — **1 ALTA ESCALADA AL
DUEÑO** (credenciales de keystore en la HISTORIA pública de la rama
kotlin: purga con filter-repo o rotación de credenciales, decisión de
producto), 9 MEDIA + 9 BAJA, 18 aplicados. **(1) LIBRO HONESTO:** el
ítem sin tasa viva (o gratis) entra SOLO al asiento con su precio y
moneda originales — ya no siembra «0,00 USD» en el libro (sparkline
hundida, cifra vigente falsa) ni estampa metSince de mentira
(`addRecord` exige precio > 0). **(2) SALA QUE GUARDA SECRETOS (§6):** la
unión manual por código en Servidor adopta el roomId que el relay
devuelve en el ack y el `hello` viaja como prueba HMAC — el código y el
PIN JAMÁS pasan en claro (contrato v62 aplicado también al manual); el
welcome fuera del handshake se ignora (gemelo COD-1 v41 del lado
invitado) y el tope de nombre 200 vive en los tres campos de captura (un
paste largo ya no elimina el ítem en los pares). **(3) CICLO QUE
OBEDECE:** apagar el Modo offline re-arma el latido de consulta (antes
quedaba muerto hasta un flap) y cambiar el período aplica al tiro
(v23.3 intacto: pausado por idle no revive). **(4) UNA SOLA VERDAD DE
TOTALES:** el `cartTotals` vivo delega en el motor Decimal de analytics.
**(5) CADENA IME COMPLETA:** captura de la Lista (Producto → Cant. →
Precio → Tienda → agregar, el foco vuelve al nombre) y editor de ítems
(→ Código → Contenido → guardar) — el barrido G-B7 v63 arregló solo el
alta de producto. **(6) TOPE HONESTO ×2:** la divisa del TOPE sin tasa
también dice «No se pudo medir el tope» (gemelo GF-A4 v63). **(7) AA
FINA:** «Buscando en GitHub…» en vivo; los botones de carga se nombran
(spinner desnudo = botón anónimo); VeStepper/VeChip respiran con Dynamic
Type (FittedBox — a escala 1.0 ni un píxel); los 3 diálogos de un solo
campo confirman con Enter. **(8) REPO SIN DRIFT:** bloque v64 del
CHANGELOG (faltaba), MVP-CRUD §3 dice 19 fuentes (el test lo fija),
comentario del visual gate al día, fail-fast del keystore en Build (sin
secret no quema 13 min ×4), badges del README a la ronda viva,
dependabot vigila pub + npm del relay. **(9) GATE VISUAL:** goldens
regenerados por la deuda de v64 (10 actualizados — la banda retirada del
shell) y DETERMINISTAS (hash idéntico entre regeneraciones); VLM LIMPIO.
Gate: analyze 0 · 623 tests (612 + 11 v65) · quality_gate VERDE ·
bump 1.19.0-beta+89 (visible 66).

## v64 — Orden del dueño: fin de la banda en blanco bajo los botones

El dueño pidió cerrar el espacio en blanco entre el contenido y la barra
de tabs. Dos runs de diagnóstico V64DEBUG midieron el gap real (49,97 px)
y hallaron la causa raíz: la cadena de wrappers del shell leía el
MediaQuery del CONTEXTO (el ambient de la app) y el ÚLTIMO wrapper
(`removeViewInsets`) GANABA, reintroduciendo el inset de gestos completo
para TODO el navigationShell — las sticky bars consumían el inset del
sistema DEBAJO de sus botones y quedaban ~34 px sobre la barra de tabs
(≈46 px hasta los iconos; invisible para goldens y tests: corren con
insets 0). Fix en `main_shell.dart`: UN solo MediaQuery explícito con la
intención real del shell — viewInsets bottom y padding.bottom ANULADOS
(el teclado lo aplica el AnimatedPadding una vez; el inset de gestos lo
consume la barra de tabs con su SafeArea) y los botones ABRAZAN a la
barra (c00a218). Diagnóstico V64DEBUG retirado al cerrar. Goldens REGENERADOS
en v65 (deterministas). Gate: CI run 51140799392 y
Build run 51140799684 en success — analyze 0 · 612 tests ·
bump 1.19.0-beta+88 (visible 65).

## v63 — Ronda Goldfish diaria: la sala que converge, el offline que obedece y el AA que se oye

Auditoría fresh-context (3 Goldfish read-only: código/lógica · GUI/AA ·
config/docs) con 19 hallazgos — cero de severidad ALTA (la base v62 sigue
sólida), 7 MEDIA + 12 BAJA, 18 aplicados + 1 escalado al dueño. El
Goldfish FINAL del diff pescó 4 fixes que no llegaban al código que corre
y se corrigieron antes de subir (dos rondas de FINAL: NO APTO → APTO).
**(1) SALA CONVERGE (§6):** desmarcar un ítem limpia el «marcó X» en
TODOS los pares — el clear (`checkedBy` → `''`) sobrevive al protocolo y
al anfitrión (antes el parche con null se quedaba sin borrado y la sala
divergía). **(2) OFFLINE QUE OBEDECE:** el Modo offline ELEGIDO ya cubre
el cargador histórico del Conversor y es local-ÚNICO (`rateOn` gana
`localOnly` — jamás dispara la serie remota; sin punto local dice «sin
tasa», no consulta APIs). **(3) PROMEDIO COP VIVO EN AYER/FECHA:** el
gemelo de `ves-avg` deriva de sus operandos ANTES del early-exit de
`unitsPerUSD` (la primera corrección quedó en un API sin consumidores —
el FINAL lo exigió sobre la ruta real `plan()`/`unitsPerUSD`/`toUSD`) y
el histórico siembra `cop-avg` con la Regla 4. **(4) TOPE HONESTO:** la
divisa del ítem sin tasa ya no pasa muda («No se pudo medir el tope» con
las mismas tres salidas; el caso gratis sigue entrando). **(5) TRAZA:** la
derivada USD de una arista muere con su pata (`clearUsdDerivedRate` en el
kit — antes la vieja sobrevivía al `null`). **(6) AA:** piso de golpe 44
en los TextButton de diálogo (`minimumSize` en el tema — una línea, ~28
sitios); el punto rojo de avisos se anuncia (`dotLabel` — TalkBack
distingue «Avisos» de «hay avisos sin leer»); las casillas se nombran (el
parámetro `label` de `VeCheckbox` era MUERTO en el kit — Lista y Sala
ahora sí se oyen, con test de semántica); estado vivo del héroe de Inicio
con `liveRegion` (spinner y título); «Ticket adjunto» en vivo; la hoja de
modos de Unirme respira con la barra de gestos (`useSafeArea`); contorno
de «Agregar foto» de Tickets al 3:1; VeBars/VeDonut/Settle respetan
«quitar animaciones»; y el encadenado IME del alta de producto con
FocusNodes EXPLÍCITOS (nombre → código → tamaño → precio → tienda →
crear — la primera versión con `nextFocus()` genérico hacía que Enter
abriera el escáner: pescado por el FINAL). **(7) DOCS/REPO sin drift:**
api.github.com entra a la Privacidad (canal de actualizaciones);
`engines` Node ≥ 23.6 en el relay; comentario del manifest fiel al
código (WiFi-Direct pide `NEARBY_WIFI_DEVICES`, el UDP no); y fuera el
rótulo huérfano de las semillas retiradas en v59. **(8) GATE VISUAL
DETERMINISTA:** el golden de Sala deja de cambiar en cada regeneración
(seam `code:` en `create` + harness hornea `ABCD2345` — verificado byte a
byte). Escalado al dueño: colisión de build number con la rama
experimental kotlin (`1.20.0-beta+86` vs activa — decisión de producto:
renumerar al retomar o documentar como archivo muerto). Gate: analyze 0 ·
611 tests (596 + 15 v63) · quality_gate VERDE · bump 1.19.0-beta+87
(visible 64).

## v62 — Ronda Goldfish diaria: el checkout que no miente y la AA fina que faltaba

Auditoría fresh-context (3 Goldfish read-only: código/lógica · GUI/AA ·
config/docs) con 22 hallazgos aplicables — cero de severidad ALTA (la base
v61 sigue sólida), 11 MEDIA + 11 BAJA, todos aplicados. **(1) CHECKOUT
HONESTO:** sin tasa viva para la divisa de cálculo, el vuelto muestra el
aviso §1.2 en vez de «Vuelto: 0,00» verde y el reparto respira en USD
(patrón v54 de Cashea); de paso, el héroe y el hint del monto pagado ya no
pintan «VES 0,00» decorativo (dicen «VES sin tasa» o solo hablan en USD) y
el segundo renglón homónimo con precio distinto entra al libro de precios
como récord (antes se descartaba sin aviso). **(2) MOTOR:** `cop-avg` por
fin aplica la Regla 4 tal cual está escrita — cuenta los operandos con
valor > 0 (con TRM viva y mercado caído el «Promedio» de COP ya no muere en
«sin tasa»). **(3) SELLOS HONESTOS:** conversor, Inicio y el widget 4×1 ya
no se «actualizan» con copias de respaldo — `isSnapshotFallback` manda su
fecha real (el widget ni refresca con la copia; su sello dice la fecha de
publicación). **(4) DINERO:** el pago legado en COP/MXN/EUR sin
`paidTotalUSD` ya no se suma como USD crudo (50 COP eran 50 «USD» en Tu
mes/Tiendas) — cuenta el total de la compra; el crudo USD sigue siendo
honesto. **(5) SALA:** el error del enlace dice lo que pasa («Se perdió el
enlace de la sala» — «Cambio inválido» queda para validaciones reales).
**(6) AA:** Unirme/Crear conservan su CTA con el teclado abierto
(`persistWithKeyboard` — el botón único ya no se desmonta de debajo del
foco); el alta de tasa propia valida ANTES de cerrar (error inline dentro
de la hoja — nada de perder lo escrito); el foco viaja al primer campo que
falta en el editor de ítems y la captura de Lista (molde B6 v61); los 8
interruptores de Ajustes se nombran para TalkBack (WCAG 4.1.2); liveRegion
en 10 estados vivos (histórico del conversor, diagnóstico, descarga,
«Probar conexión», sello de sincronía, pista de Unirme, vuelto, avisos);
`ReadWindow` aísla la lectura (el héroe se dice UNA vez, no resumen +
textos crudos); borde de Tienda y contorno del finde al 3:1 (AA 1.4.11);
filas del menú de tasas con golpe 44 (§9); 4 animaciones (VePulseDot,
VeFlash, VeEntry, AnimatedNumber) respetan «quitar animaciones» del
sistema. **(7) DOCS/REPO sin drift:** PTAX (olinda.bcb.gov.br) entra a la
Privacidad del README; Historial con sus 2 CSV; fuera las referencias
fantasma a docs/RELEASE.md; el smoke del relay sin cifra que envejece;
«mismo alfabeto en el servidor» corregido a la verdad (el relay jamás ve
el código — solo su SHA-256, en MVP §6 y README del relay); y el wrapper
de Gradle 8.14 vuelve a ser real (gradlew · gradlew.bat · jar commiteados
— el pin ya no es config muerta). Goldens regenerados y auditados con VLM.
Gate: analyze 0 · 596 tests (587 + 9 v62) · quality_gate VERDE · bump
1.19.0-beta+86 (visible 63).

## v61 — Ronda Goldfish diaria: el motor honesto, la sala que cumple §6 y la AA fina

Auditoría fresh-context (3 Goldfish read-only: código/lógica · GUI/AA ·
config/docs) con 24 hallazgos: 23 aplicados + 1 escalado al dueño. **(1)
TASAS:** el libro de snapshots ignora las copias de respaldo
(`isSnapshotFallback` jamás entra — el calendario del finde vuelve a ser
honesto con v59); el push SSE pasa por `verifySseSources` (mismo
`verifyRate` §5.2 que el poll — un dato sin verificar ya no cuenta como
«vivo y verificado» para las alertas); el reloj de frescura solo avanza
con fuentes vivas (`boardHasLiveSources` — el banner «>15 min» vuelve a
ser alcanzable cuando VES muere y COP vive) y el ciclo deja su evidencia
propia en `lastIngestAt`. **(2) WORKER:** el workmanager aplica SOLO sus
parches al cerrar (`persistBackgroundPatches`: read-modify-write del
metSince tocado + anillo de avisos fusionado por id) — una compra hecha
mientras el worker vivía ya no se restaura al JSON viejo. **(3) STORE:**
el registro de producto vinculado desde el checkout estampa la tasa VES
real (era la identidad USD→USD, SIEMPRE 1 — el mismo bug que v44 arregló
en la vía UI y sobrevivía en el camino «vincular»; el CSV y
`recordPriceBS` dejan de mentir). **(4) SALA:** LWW por (itemId, campo)
según §6 — los parches viajan con el `ts` del autor, el anfitrión
descarta lo viejo y retransmite el ts original (un mensaje retrasado ya
no pisa la última escritura; clientes sin sello compatibles); el
vigilante cierra el limbo de Servidor sin co-propietario (2×30 s de
silencio → `host_lost` honesto). **(5) GUI/AA:** la cifra de la fila de
Tasas escala dentro del 45 % de la pantalla (`fmtNumFull` sin techo
desbordaba el Row con 17-22 caracteres); monogramas BR legibles (la
tinta de iniciales se oscurece hasta ≥3:1 — Banco do Brasil pasaba de
1,86:1 — el tinte de marca al 10 % intacto); TalkBack anuncia los errores
inline y el progreso de la escucha (`liveRegion` en ficha de producto ·
unirse · sala viva · hub · subtítulo de PushScreen) y el foco del alta
de cuentas viaja al PRIMER campo que falta (ensureVisible +
requestFocus; el toast queda como refuerzo). **(6) DOCS/REPO:**
MVP-CRUD sin la biometría fantasma de §12 y al día con v60 (selector
solo nombre+fecha, `marketAverages`, dedupe mismo día); README lista
TODOS los hosts consultados (binance · criptoya · er-api · banxico ·
bcv.org.ve); GUIA a v61; `quality_gate.sh` caza secretos; los goldens
del visual gate quedan declarados assets de regresión permanentes
(AGENT.md 3.5 alineado) y se regeneraron con VLM LIMPIO ×2; comentario
residual del AAB fuera.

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

