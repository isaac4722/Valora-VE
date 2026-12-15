# Changelog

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

## v49 — Ronda diaria Goldfish EGM: el invitado Bluetooth vuelve a oír

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `b9afbf1`
(v48, CI/Build verdes). Registro completo en `HALLAZGOS_v49.md`.

**Código (7):** el invitado BT vuelve a oír — el stream de eventos del
plugin se instancia UNA VEZ: los listeners temporales de
`connectToHost` (bond/connect) dejaban el `sink` único del plugin
nativo a null al cancelarse y el welcome jamás llegaba — el invitado
caía a «El anfitrión no respondió» con la sala viva al otro lado y el
watchdog cerraba con `host_lost` (GF-A1, P1, con test de regreso por
el canal real); `emit` de BT/Cerca itera COPIA de pares — un
peerClosed en plena difusión ya no lanza ConcurrentModificationError
ni aborta el broadcast a medias (GF-A2, P3); el hub LAN DRENA todos
los datagramas pendientes — una ráfaga de anuncios ya no queda
diferida hasta el próximo (GF-A3, P3); el respaldo semanal OMITE un
store vacío — si hydrate cae al blindaje, la retención ya no borra los
respaldos buenos con uno vacío y el dueño ve el aviso (GF-A4, P3);
`flushOutbox` captura el enlace localmente — leave() en pleno drenaje
ya no lanza null-check en un futuro unawaited (GF-A5, P3); el
comentario del test v48 ya no invierte la regresión COD-1 (GF-A6,
P3); y hallazgo encontrado por la propia red de seguridad de la
ronda: el log exportado vuelve a ser LEGIBLE — talker 5.x no
sobreescribe `toString()` y el visor de Diagnóstico mostraba
«Instance of TalkerLog» en cada línea; ahora usa
`generateTextMessage()` (GF-A7, P2).

**GUI/AA (2):** el trigger de `VeSelect` (el campo «Banco» del alta de
cuenta — único trigger del kit sin rol) anuncia `button` a TalkBack
(B-1, P2); el peso de la galería de Tickets usa coma decimal es-VE —
«0,5 MB», era la única cifra de UI con punto (B-2, P3).

**Higiene (2):** los jobs de CI/Build ganan `timeout-minutes`
(25/10/10/15) — un paso colgado ya no retiene el runner 360 min
(C-1, P3); el comentario de `banks_ve.dart` ya no dice que CO/MX/US
pintan monograma cuando desde v44 llevan logos reales con fallback
(C-2, P3).

Goldfish final del diff: **APROBADO**. Gate visual: 12 goldens
regenerados — 11 idénticos byte a byte y `sala_viva_dark` por su
regeneración aleatoria documentada (**VLM: LIMPIO**). Suite: 450/450
(10 tests nuevos en `v49_test.dart`, incl. el que destapó GF-A7).
