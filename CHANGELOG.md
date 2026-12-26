# Changelog

## v71 — El rechazo honesto, el canal cancelable y la Sala Viva que dice la verdad (deuda v70 cerrada)

Ronda Goldfish diaria 2026-12-26 sobre el cierre v70 (`5d797f0`). Tres
auditorías fresh-context y 21 hallazgos (12 MEDIA · 9 BAJA · 0 ALTA):
20 aplicados + 1 escalado al dueño (GF-C13). Esta ronda SÍ tuvo SDK
local: el gate completo corrió en la máquina y la deuda widget de
sala_viva de la v70 quedó cerrada.

**(1) SALA (GF-A1/A3/A4/A5):** un `room_error` de VALIDACIÓN en sesión
(`bad_item` · `bad_update` · `list_full` — el ítem 121 con tope 120) ya
NO tumba la sala del invitado: el sello «Enlace caído» mentía con el
enlace CONNECTED y la lista viviendo, y las mutaciones quedaban mudas —
el aviso vive en `lastError` (el banner lo pinta en cualquier estado) y
solo los motivos de sala/enlace MUERTA pasan el estado a error. La
unión manual por Cerca ENCOLA los candidatos descubiertos mientras un
dial está en el aire (`_requestEndpoint` + `_candidates` — el segundo
anfitrión cercano ya no se descarta para siempre) y el guard de
`onEndpointLost` deja de ser condición muerta (el objetivo perdido EN
FASE connecting; la sala cuajada intocable, v70 D4). El desconecto real
cierra las hojas abiertas ANTES de volver a la Lista (no más hojas
flotando sobre un controlador muerto) y editar con el enlace caído SE
AVISA («tus cambios son locales…») sin bloquear. Subtítulo de la sala
CORTO en error (GF-B20 — el lastError largo se leía a ~5 px en el
FittedBox de la cabecera).

**(2) ACTUALIZADOR (GF-A2):** la descarga del canal dev es CANCELABLE —
`CancelToken` por asset, `dispose()` corta al salir de la pantalla y la
cancelación queda en silencio (sin toast ni error mentiroso); el stub
comparte firma. En el workflow, `dev-version.json` separa
`pubspecBuild` (el z del pubspec) del `runNumber` de Actions (GF-C18) y
el job dev-latest SOLO publica desde la rama activa (GF-C19 — un push a
main ya no re-publica el canal dev).

**(3) CHECKOUT + RELAY (GF-A6/A7):** `_pickTicket` avisa si la cámara
falla (cámara negada o actividad cancelada ya no escapaban mudos); el
relay limpia la sala anterior en `create_room` (sin salas huérfanas ni
hash zombis) y tiene guardia de inundación por socket (>30 eventos/s se
descarta; 3 s de abuso → desconexión) — el cliente legítimo jamás la
dispara. Smoke del relay VERDE tras el cambio.

**(4) AA (GF-B16-B19/B21/B22):** los ± del `VeStepper` son botones
NOMBRADOS («Quitar una de X» / «Agregar una a X» — un punto del kit
cubre Lista y editor); liveRegion en el estado del tope de gasto
(«Te quedan/Excedido» + «Vas al N %»), en el aviso de día sin tasa del
Conversor y en el snapshot de Ajustes · Diagnóstico; golpe 44 en la
fila del QR de la Sala Viva y en la línea «Vía» de Unirme; el chip del
modo del PIN refleja su `selected` y la linterna anuncia ON/OFF en sus
dos pantallas.

**(5) DOCS + BITÁCORA (GF-C14/15/16/17):** MVP-CRUD §6 registra los
estados honestos v70/v71 y §9 gana las filas Más · Respaldo y Más ·
Actualizaciones (con el Ajustes rediseñado v69); GUIA con ronda v71,
mapa `/respaldo` + `/actualizaciones`, updater por «Más» y §8 con la
cadena completa 587→…→655; README Más/Ajustes al día; las rondas v69 y
v70 quedaron REGISTRADAS en la bitácora (ronda+cierre cada una).
Deuda v70 CERRADA: la Sala Viva widget dice la verdad por estado
(conectada · conectando · error + re-dial del mismo código) con 8
guardianes nuevos en `test/v71_test.dart`.

Escalado nuevo al dueño (GF-C13): la Release/tag `v1.20.0-beta+86` de la
rama kotlin es el único tag del canal de RESPALDO del updater con
versión legible — borrarla (o renumerarla) cierra la escalada v63 y
evita un «hay novedad» FALSO si `dev-latest` llegara a faltar.

## v70 — Sala en vivo honesta (el intento de Cerca ya no rompe la sala ni la UI miente) + actualizador con pre-release rodante «dev-latest»

Ronda 2026-12-25 sobre el cierre v69 (`5603934`). El dueño probó Sala en
vivo (Cerca) y el intento de conexión rompía la sala con la UI mintiendo:
Lista decía «En sala · la lista se sincroniza» (0 ítems) mientras Sala en
vivo quedaba pegada en «Conectando por Cerca…» / «Sincronizando…», el pill
del código junto a «Anfitrión» salía VACÍO y en Opciones solo aparecía
«Copiar código». Causas raíz cerradas de una a una.

**(1) NEARBY HUB (`nearby_hub.dart`):** `startScan()` ahora pide permisos
(`await _granted()`) y envuelve el discovery en try/catch — antes lanzaba
`startDiscovery` directo y sin permisos concedidos moría en silencio. En
`dial()`, `requestConnection` va en try/catch y `_joined` SOLO se fija si
la solicitud arrancó sin error (antes se marcaba ANTES: un fallo dejaba
el intento colgado hasta el guardián de 25 s SIN estado de error). La
unión MANUAL por código ya no se bloquea en el primer endpoint: los
fallados van a `_triedIds` y el siguiente cercano se intenta dentro del
plazo. `onEndpointLost` ya NO tumba una conexión activa (solo la fase de
descubrimiento). El registro de pares pasa a `onConnectionResult`
CONNECTED vía `_pendingNames` — no más endpoints fantasma en la difusión.

**(2) CONTROLADOR (`room_controller.dart`):** `_onWelcome` blindado — un
`code` vacío presente ('', no null) NUNCA sobrescribe la credencial del
invitado (el welcome del anfitrión no reenvía el código y el pill quedaba
hueco). Y «Reintentar conexión»: el intento queda grabado
(`_lastJoin`) y `retryLastJoin()` repite la unión con sus mismos
argumentos — sin re-tipear nombre, código ni PIN.

**(3) SALA VIVA (`sala_viva.dart`):** los TRES indicadores que evaluaban
`!room.connected` ahora evalúan `room.status` explícito — subtítulo:
connecting → «Conectando por {vía}…» · error → el mensaje real ·
disconnected → «Desconectado»; el carrusel `_Conectando` SOLO durante la
conexión real; el sello de sincronía con «Enlace caído» (neg) cuando el
enlace murió en vez del ámbar eterno. El error es ACCIONABLE: mensaje +
botón «Reintentar conexión» (la sala ya no rebota a la Lista con el error
invisible — solo el descuento real devuelve). El pill del código se
oculta cuando está vacío, igual que «Copiar código» en Opciones.

**(4) ACTUALIZADOR SIN LLENAR EL REPO:** los artifacts directos de
Actions exigen token personal — la app no puede bajarlos anónima. La
solución (orden del dueño): PRE-RELEASE RODANTE «dev-latest» en
`build.yml` — en cada push a la rama se re-publica UNA sola pre-release
(borra la anterior: Release + tag) con nombres FIJOS
`valorave-dev-latest-{abi}.apk` y un `dev-version.json` con la versión
REAL del pubspec (la misma que reporta PackageInfo, para que el «hay
novedad» no mienta). La app (`github_releases.dart` +
`actualizaciones_screen.dart`) la encuentra en la propia lista de
Releases, lee su versión del adjunto (best-effort: si el canal no
responde, los tags «v*» siguen mandando) y baja el APK por la URL pública
fija — sin terceros, sin .zip, sin paquetes nuevos (dio +
instalador_apk.dart ya estaban).

Guardianes: `test/v70_test.dart` — el welcome con `code: ''` no borra la
credencial; `retryLastJoin` repite el intento con sus mismos argumentos;
`versionDev` lee el dev-version.json del adjunto (adaptador de dio sin
red) y sin adjunto devuelve null sin tocar la red.

Cierre de la ronda: CI run `51803459906` y Build run `51803459978` en
success con el gate VERDE (analyze 0 · 647 tests = 642 + 5 v70 · lib/
limpia · versión 1.19.0-beta+93). La pre-release rodante `dev-latest`
queda publicada con los 4 APK de nombre fijo + `dev-version.json`
(versión 1.19.0-beta+93 · build 308 · commit 1da103f). **Aviso al
dueño:** el secret `ACTIONS_TOKEN` del repo responde 401 Bad
credentials (caducado) — el job de Release de los tags usaba ese
fallback; ahora tanto dev-latest como release usan el `github.token`
del workflow (contents: write) y publican bien. Si quieres que las
Release salgan con tu identidad de PAT, renueva el secret.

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

