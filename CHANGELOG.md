# Changelog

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

