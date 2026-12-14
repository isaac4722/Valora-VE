# Changelog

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

## v48 — Ronda diaria Goldfish EGM: la sala P2P vuelve a ser honesta byte a byte

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `ecbfc45`
(v47, CI/Build verdes). Registro completo en `HALLAZGOS_v48.md`.

**Código (4):** el hub BT re-añade SIEMPRE la cola tras `takeBytes` —
un `welcome`/traspaso con lista poblada (> 8192 B, el `read()` nativo)
se perdía EN SILENCIO porque el chunk sin ningún `\n` destruía el
fragmento y el invitado caía a «El anfitrión no respondió» con la sala
viva al otro lado (COD-1, P2, con test de regreso real); Cerca
decodifica los bytes del par como UTF-8 — `String.fromCharCodes`
convertía CUALQUIER acento en mojibake («Café» → «CafÃ©») en ambos
sentidos, violando §6 «misma base de caracteres» (COD-2, P2); el
`item_add` remoto entra CON SU ID — caer a `addToCart` absorbía el
renglón por nombre+precio, perdía el id del autor y los
`item_update`/`item_remove` granulares quedaban mudos para el otro lado
(COD-3, P3); el respaldo semanal automático deja rastro `VeLog.w` al
fallar — disco lleno o permiso revocado ya no es silencio total
(COD-4, P3).

**GUI/AA (3):** el selector de tasa del Conversor — la ÚNICA vía a
«Fuentes de USD → VES» desde allí — anuncia su rol `button` (gemelo
`_SelectorTasa` de la Lista; sin label: el texto visible ES el estado)
(B-1, P2); el rango de Análisis y el «Tipo de cuenta» de Cuentas pasan
de una fila táctil real de 28 px al golpe 44 de sus gemelos H-22/H-39
(B-2, P2); los ListTile crudos de exportación (formatos y salidas),
Actualizaciones (release y la CTA de descarga del APK) y las opciones
de tienda del editor anuncian rol y acción (B-3, P3).

**Higiene (1):** el `.gitignore` cubre `.env`, `.env.*`, `*.env` y
`.secrets/` (con `!.env.example` del GF final) — la convención más
común para colar un token ya no queda commiteable (DEP-1, P3).

Goldfish final del diff: **APROBADO** (verificación hunco por hunco;
0 regresiones, prohibiciones AGENT.md limpias; único menor aplicado:
`!.env.example`). Gate visual: 12 goldens regenerados — SOLO
`vg_movil_analisis` cambia por el fix real (diff de píxeles
y 142-432 = rango a 44 + desplazamiento ~12 px; **VLM: LIMPIO**) y
`sala_viva_dark` por su regeneración aleatoria documentada. Suite:
440/440 (5 tests nuevos en `v48_test.dart` + adaptación que conserva y
refuerza la aserción del segmented a 44).
