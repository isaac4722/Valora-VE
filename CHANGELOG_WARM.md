# Changelog


## v69 — Orden del dueño: el respiro leve, la sala al tope, los ítems en bloques, los títulos unificados, Ajustes rediseñado y el alta sin tienda

Ronda 2026-12-25 sobre el hot v68 (`b2f759a`). Cinco pedidos de GUI del
dueño, todos aplicados con guardianes.

**(1) EL RESPIRO LEVE (v64 → v69):** tras el pegado absoluto de la v64
(eliminar la banda en blanco de ~34 px bajo los botones), el dueño pidió
«dejar un espacio leve de separación… que se respete cuando se desplace
al usar el teclado»: la barra pegadiza (`VeStickyBar`) gana 6 px de
respiro bajo los botones — lejos de la banda muerta original (~20-34 px
de papel). El guardián `pegado` de `gui_correcta_test` se recalibra a
banda `18 ≤ hueco ≤ 28`: el mínimo caza el re-pegado a 0, el máximo caza
la banda muerta del v64. Con el teclado abierto la barra ya se esconde
(v62 G1) y el respiro lo sostiene el propio cuerpo scrolleable de cada
pantalla (padding inferior ≥ 24 del ListView) — el contenido nunca queda
pegado al IME al desplazarse escribiendo.

**(2) LISTA · LA SALA AL TOPE Y LOS ÍTEMS EN BLOQUES:** la sala SUBE al
tope, debajo del título (v55 la había bajado bajo la captura) — quien
compra en sala lo primero que ve es que la sala vive. Los ítems dejan de
ser filas fundidas con divisores y pasan a BLOQUES delineados (la misma
piel del héroe/captura/tope: superficie + hairline + radio 16) con: el
NOMBRE COMPLETO en su propia línea (antes: UNA línea con puntos
suspensivos en una fila apretada); el detalle (precio c/u · tienda ·
peso · quién marcó) PINTADO bajo el nombre (antes solo vivía en TalkBack
y en la hoja de edición); y TODOS los atajos a la vista: marcar
(checkbox) · cantidad (stepper) · total tabular · editar (lápiz nuevo) ·
**ELIMINAR (basura, tinta negativa, directo — sin pasar por la hoja de
edición)**. En modo visualizador de sala los atajos avisan como siempre
(COD-13).

**(3) TÍTULOS UNIFICADOS:** «que los títulos o headers estén todos del
mismo tamaño y lugar originalmente» — Productos, Historial y Ajustes
vuelven al `VeTitle` de 30 px naciendo al ras del tope, como
Lista/Conversor/Inicio/Más. DOS causas del salto, ambas cerradas: el
eyebrow `MÁS ▸ Pantalla` del v60 (`VeModuleHeader`, retirado del kit)
desplazaba el título ~19 px más abajo que sus hermanas; Y la alineación
`.end` del propio `VeTitle` bajaba el texto hasta el FONDO de las
acciones de la fila (leading/right) — con acciones presentes el título
nacía ~14 px más abajo (medido en CI) y los headers saltaban al cambiar
de pestaña. El título ahora se ANCLA AL TOPE de la fila
(`CrossAxisAlignment.start`): nace al ras SIEMPRE, con o sin acciones.
Guardianes: test de tope idéntico entre las 4 ramas del shell
(v69_test) y el test de Ajustes actualizado (título ÚNICO, sin eyebrow).

**(4) AJUSTES REDISEÑADO DE VERDAD:** «necesita un rediseño total… debes
investigar qué puede estar en él o qué se mueve a independiente a Más».
Investigación: la pantalla tenía 9 tarjetas de todo tipo. **Respaldo**
(gestión de DATOS: exportar/importar JSON + zona de peligro) se muda a
«Más» como MÓDULO PROPIO `/respaldo` (mismo veredicto que Cuentas en
v42 — el panel intacto, ahora público como `RespaldoPanel`, con
PushScreen y camino MÁS ▸ Respaldo). **Acerca de** SALE: duplicaba a
los módulos «Actualizaciones» y «Privacidad y licencias» que ya viven en
«Más». La pantalla queda SOLO con preferencias en 4 grupos por orden de
uso: BÁSICO (País y decimales · Datos y conexión) · TASAS (Tasas y
fuentes · Diagnóstico) · PERSONALIZACIÓN (Apariencia) · AVISOS Y EVENTOS
(Alertas · Repetir eventos), con pie de mudanza para quien busca lo
movido. La ruta `/respaldo` entra a la auditoría de rutas del test
guardián (390 + notch).

**(5) ALTA DE PRODUCTO SIN TIENDA:** «que en el agregar producto no salga
el input de tienda, ya que no es obligatorio… pero que se mantenga el
indicador de tiendas en el apartado de cerrar compra»: el input se
retira del alta (menos scroll, menos ruido; Enter en el precio LANZA
«Crear producto» directamente — la cadena IME queda nombre → código →
tamaño → precio → crear) y el primer precio nace SIN tienda (la ficha
del producto y «Registrar precio» siguen capturándola como siempre). El
indicador de tiendas del CHECKOUT queda INTACTO: el desglose
multitienda y las etiquetas «Sin tienda» siguen pintándose igual.

Gate: analyze 0 · **642 tests** (637 + 5 v69: sala al tope · bloques
con atajos · títulos al mismo tope · alta sin tienda · «Más» ofrece
Respaldo) · `/respaldo` en la auditoría de rutas · CI run 51773287449 y
Build run 51773287425 en success sobre `190dc69` · goldens a
regenerar en la próxima ronda con GUI (el pie de versión cambia a 70 y
«Más» gana la fila Respaldo).

## v68 — Ronda Goldfish diaria: el ciclo de vida de los diálogos, el radar que se apaga y la AA que ya oye resultados

Ronda 2026-12-25 auditorizada sobre el hot v67 (`1de6624`) — las rondas
12-22/12-23/12-24 las cerraron otras sesiones (v63-v67). 15 hallazgos
(0 ALTA · 6 MEDIA · 9 BAJA): **14 aplicados + 1 escalado al dueño**
(GF-C12: comprimir los hitos de PROGRESS_COLD exige su orden — Cold es
append-only); los 2 últimos los pescó el Goldfish FINAL del diff
(GF-A6) y entraron al tiro, precedente v63. **(1) CICLO DE VIDA DE
DIÁLOGOS:** `VeDisposeOwner` nuevo en el kit — el dispose corre cuando
la RUTA se desmonta de verdad (tras la animación de salida), no cuando
el future resuelve en el pop; los 5 gemelos del GF-A2b v67 quedan
cubiertos (meta de tasa, alta de tasa propia, renombrar sala y los dos
«Código a mano»), `showManualPairEditor` deja de fugar su controller en
cada edición de «Tasa manual del par» y el FINAL añadió el diálogo
«Servidor SSE» de Ajustes y la hoja «Editar compra» del Historial
(7 puntos en total).
**(2) SALA/CERCA:** el invitado Nearby deja de descubrir endpoints al
conectar (gemelo del GF-A4 v67 en WiFi — radio/batería; `stopDiscovery`
directo porque el guard de `stopScan()` bloquea en la vía `dial()`).
**(3) METAS HONESTAS:** editar o borrar el récord vigente reevalúa
`metSince` vía `checkProductTargets` (mismo camino del 2º plano) — el
estado «bajo meta» ya no queda rancio toda la sesión tras una edición
hacia arriba o un borrado. **(4) AA:** liveRegion en el banner de salud
(vive sobre todas las tabs), los 4 resultados de Actualizaciones y el
subtítulo de descarga, el error del alta de precio y el aviso de código
duplicado de la ficha, el mes del calendario histórico y el período de
Constancias; los 3 sliders de umbrales anuncian QUÉ ajustan
(`Semantics(label:)`). **(5) DOCS/REPO sin drift:** el desglose de la
suite en GUIA §8 se ARMONIZA (GF-C10: el congelado por la v67 atribuía
mal las rondas — cadena real 587→596→611→612→623→630→633, con nota de
corrección en HALLAZGOS_v67); NOMENCLATURA §5bis con ejemplo real de
puente (`BRL → MXN`) y la directa `EUR → USD` («Euro BCE», v58); el
comentario de bootstrap cuenta la verdad (sin zone-guarded desde v55).
Gate visual: solo cambian los 2 goldens de «Más» por el pie de versión
(«ValoraVE 69») — VLM LIMPIO ×2, los otros 15 byte-idénticos. Gate:
analyze 0 · 637 tests (633 + 4 v68: dispose-owner, metSince, banner y
error de precio en vivo) · quality_gate VERDE · bump 1.19.0-beta+92
(visible 69).

## v67 — Ronda Goldfish diaria rebasada: el guard que frena el doble toque, el libro que no se pisa y la AA que cierra los huecos

Ronda 2026-12-24 auditorizada sobre la v62 y **rebasada a la v66** (otra
sesión cerró v63-v66 mientras esta corría; el cruce de hallazgos deja 20
vigentes de los 24 — 4 ya aplicados por esas rondas). **(1) CHECKOUT A
PRUEBA DE DOBLE TOQUE:** «Guardar compra» estrena guard de reentrada —
dos toques rápidos (o el retap durante el cierre de sala) ejecutaban
`_save()` dos veces con el snapshot del carrito aún lleno: compra
duplicada en «Tu mes»/Tiendas y producto duplicado por cada ítem del
libro. **(2) LIBRO DE PRECIOS:** «Editar registro» ya no pisa el USD
normalizado con el crudo de la divisa del récord (un VES 100 editado a
«150» dejaba priceUSD=150 y el sparkline, la meta y el Bs saltaban a
cifras absurdas) — normaliza como el alta y sin tasa avisa en vez de
corromper; de paso el diálogo posee sus controllers (los tests destaparon
el «used after being disposed» en cada frame de la animación de salida).
**(3) SALA/WIFI:** el guard del welcome de la v65 se endurece con
`isCompleted` (la ventana entre `complete(err)` y `_welcome = null`) y el
invitado WiFi conectado deja de sondear WHO cada 3 s (probes y sockets
UDP mueren en `stopScan`; la sesión es TCP-only). **(4) AA:** liveRegion
en el error de detalles de la ficha, los avisos sin tasa de la Lista y
del vuelto, el estado vacío y el contador del palette ⌘K y los bloques de
estado del tablero de Tasas; filas «Agregar un widget de Android» y
«Tasa manual» al golpe 44 (§9, molde G9 v62); el Historial usa el
`Paginator` del kit (el contador anuncia la página, igual que Productos);
`MiniRateCard` declara su rol botón. **(5) DOCS/REPO sin drift:** MVP §3
reescrito con la cascada por capas v58 (el doc llevaba la cadena de
respaldos de v23.2 invertida); NOMENCLATURA §2-§3 al día con la frescura
v62 y los shortLabels completos (Euro BCE, USDT, Global);
NEARBY_WIFI_DEVICES atribuido a «Cerca (Nearby)» en el README (el
manifest ya lo decía la v63); HALLAZGOS_v62 §E «· 9»; GUIA al día (ronda
v67 · 633 tests); JetBrainsMono sin asset duplicado (mismo .ttf en dos
pesos). Gate visual: 17/17 goldens con VLM — LIMPIO (solo cambian los de
«Más» por el pie de versión). Gate: analyze 0 · 633 tests (630 + 3 v67) ·
quality_gate VERDE · bump 1.19.0-beta+91 (visible 68).

## v66 — Orden del dueño: «el módulo de Lista no carga» — el motor Decimal jamás lanza

Reporte del dueño tras instalar la v65: el módulo de Lista muere al
cargar. **Reproducido con causa raíz (SDK 3.47.5 local + insets reales de
teléfono):** el `cartTotals` del v65 (GF-A6 «una sola verdad de totales»)
normaliza el carrito con el motor Decimal exacto — `Decimal.parse(…)`
**lanza `FormatException` con un double NO FINITO** (inf/NaN). Un
precio corrupto (dato viejo de Hive/relay) o una tasa infinita — la
derivada `q / e.rate` que el tablero fabricaba cuando la fuente EUR
llegaba muerta y su par seguía vivo — mataban el build ENTERO de la
pantalla: «no carga». Invisible para CI: los tests corren con carritos
sanos, tableros finitos e insets 0. **El parche es GENERAL** — la
filosofía de la app es «nunca lanza» (parseLocaleNum, CurrencyX.from y
fmtNum ya degradan): **(1)** `core/analytics.dart` gana `_decOf` — no
finito → 0 (la línea corrupta queda sin medir, el RESTO del carrito
sigue sumando), la tasa no finita queda sin medición en USD (mismo
bacheo que `u <= 0`) y `computeChange` aplica el mismo blindaje; la
capa de pintura ya degradaba (`fmtNum` pinta «—»). **(2)**
`data/board.dart` ya no fabrica derivadas infinitas: `usdDerivedRate`
solo nace con las DOS patas vivas y finitas (la pata muerta limpia la
derivada — v63 GF-A5 extendida a la propia fuente `e.rate`; antes
`q / e.rate` con `e.rate` 0/inf producía inf que llegaba viva al
motor). **(3)** Guardián `test/v66_test.dart`: 7 tests en tres niveles
(motor · tablero · GUI con insets reales — la Lista CARGA con precio
inf/NaN y con tasa viva infinita). Gate: analyze 0 · 630 tests (623 +
7 v66) · bump 1.19.0-beta+90 (visible 67).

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

