# Changelog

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
