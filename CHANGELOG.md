# Changelog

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

