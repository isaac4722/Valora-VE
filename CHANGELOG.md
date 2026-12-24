# Changelog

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

