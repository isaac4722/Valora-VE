# HALLAZGOS v49 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-14 · **Versión de
entrada:** 1.18.0-beta+72 (visible 49). **Salida:** 1.18.0-beta+73
(visible 50). **Alcance:** 3 Goldfish EGM con contextos frescos y
read-only — (A) código/configuración, (B) GUI/accesibilidad y (C)
dependencias/permisos/drift documental — sobre el estado `b9afbf1`
(v48, CI/Build verdes). EGM operativo: egm.dev respondió 200; skills
repo `.agents/skills` (67 ≡ lock, verificado en memoria 0 huérfanas en
ambos sentidos) y del entorno (flutter-unslop · anti-slop-design ·
unbland · VLM · REA×5) presentes. **No re-reportados:** los hallazgos
v42–v48 (verificados por muestreo por los tres Goldfish: siguen
reparados — COD-1..4 v48, B-1..3 v48, DEP-1 v48 y el bloque «Verificado
limpio» v48 confirmados uno a uno en el código) ni los escalados
ESC-4/ESC-5 y csv 7/8 (siguen en pie, decisión del dueño).

---

## A · Código y configuración

### GF-A1 · P1 — El invitado Bluetooth quedaba SORDO tras `connectToHost`: los listeners temporales del EventChannel pisan/nulan el `sink` único del plugin nativo
**Evidencia (pre-fix):** `lib/services/bt_hub.dart:212` (_listen),
`:132` (espera del bond) y `:143` (listener del connect) creaban TRES
instancias distintas de `receiveBroadcastStream()` sobre el MISMO canal;
cada una termina en `cancel()`. El lado nativo
(`BtSppPlugin.kt:89-97`) es un StreamHandler con UN campo `sink`
mutable — Flutter dispara `onListen`/`onCancel` POR CADA stream
creado, así que la secuencia del invitado terminaba con `sink == null`
y el listener persistente vivo: welcome, datos, pulsos y `peerClosed`
morían en el sink nulo. Efecto: el invitado caía a «El anfitrión no
respondió (¿código correcto?)» AUNQUE el anfitrión contestara (síntoma
idéntico al COD-1 v48, pero aguas arriba del reensamblado — ese fix
sigue siendo necesario); si la sala abría, el watchdog de 60 s la
cerraba con `host_lost` porque `_lastHostData` jamás se refrescaba.
El anfitrión no estaba afectado (un solo listener). **Fix:** el stream
se instancia UNA vez — `late final Stream<dynamic> _nativeEvents =
_e.receiveBroadcastStream()` (`bt_hub.dart:56`) — y los tres sitios
escuchan ESA instancia; el broadcast controller hace el fan-out local
con un solo `listen` nativo. Puerta `@visibleForTesting
nativeEventsForTest` (`:63`) + test de regreso: el invitado recibe el
`welcome` DESPUÉS de conectar, con los listeners temporales ya
cancelados (el test inyecta los eventos del plugin por el canal real
con `StandardMethodCodec`).

### GF-A2 · P3 — `emit()` de BT y Cerca iteraba la colección VIVA de pares con `await` adentro
**Evidencia (pre-fix):** `lib/services/bt_hub.dart:330`
(`_peers()` devolvía el Set vivo `_knownPeers`, mutado por `_trackPeer`
desde `peerClosed`) y `lib/services/nearby_hub.dart:329`
(`_endpoints.keys`, borrado desde `onDisconnected`); en ambos el `await`
del envío abría la ventana a un `ConcurrentModificationError` que
abortaba el broadcast a medias — los pares posteriores al caído no
recibían el evento (divergencia de lista hasta el próximo
`list_replace`/traspaso, misma clase de impacto que COD-3 v48).
**Fix:** iterar copias — `_peers().toList()` y `[..._endpoints.keys]`
(2 líneas). Test de regreso: el write a `bt0` dispara `peerClosed(bt0)`
DESDE el mock durante el `await`; sin el fix, el `moveNext` del Set vivo
lanzaba; con el fix, `bt1` recibe (`writes == ['bt0','bt1']`).

### GF-A3 · P3 — LanHub procesaba UN datagrama por evento de lectura (no drenaba el socket UDP)
**Evidencia (pre-fix):** `lib/services/lan_hub_vm.dart:285-287` —
`_pumpUdp` hacía un solo `socket.receive()`. Una ráfaga de N datagramas
simultáneos (varios anuncios cada 2 s + respuestas WHO) dejaba N−1
diferidos hasta el PRÓXIMO datagrama entrante: descubrimiento lagoso en
redes concurridas (se autocuraba por el anuncio repetido; nada del
protocolo TCP real se perdía). **Fix:** drenar en bucle — `Datagram? d;
while ((d = socket?.receive()) != null) { ... }` — más puerta
`@visibleForTesting pumpUdpForTest` (`:315`). Test de regreso: 3
datagramas pendientes se procesan en UNA llamada (sin el fix: 1 de 3).

### GF-A4 · P3 — El respaldo semanal podía reescribir los respaldos BUENOS con uno VACÍO
**Evidencia (pre-fix):** `lib/services/workmanager_service_vm.dart:119`
— `autoBackup` escribía sin ningún guard de contenido; si Hive caía al
blindaje de `hydrate` (`store.dart`: datos corruptos → `AppData()` sin
marca), el respaldo del AppData vacío salía con fecha nueva, quedaba
como «el más reciente» y la retención 4 borraba los buenos tras semanas.
Un respaldo de un store vacío no protege nada en ningún escenario
(instalación fresca incluida): omitir es estrictamente seguro. **Fix:**
guard al inicio — si products/purchases/transactions/customRates y
accounts están TODOS vacíos: `VeLog.w('worker:backup', 'respaldo
omitido: store vacío (¿datos perdidos?)')` y `return`. Test: store
vacío no escribe y deja el rastro; store con datos sigue escribiendo el
JSON completo (el guard no sobre-actúa).

### GF-A5 · P3 — `flushOutbox` usaba `_link!` DESPUÉS de awaits dentro del bucle
**Evidencia (pre-fix):** `lib/room/room_controller.dart:1532` — el
`_link!` que corre UNAWAITED tras awaits en un bucle (el resto de
`_link!` del archivo son accesos síncronos a una sola línea;
`leave() → _teardown` pone `_link = null` (`:1596`) y el flush corre
`unawaited` desde `_onWelcome`/`_onHostTransfer`: un leave en pleno
drenaje lanzaba null-check en un futuro unawaited (familia COD-A1
v46). Ruta fría (el invitado sin enlace suprime emisiones), por eso
P3-higiene. **Fix:**
captura local por iteración — `final link = _link; if (link == null)
break;` — con enlace nulo se corta el drenaje y la cola sellada sale al
reconectar (v41). Test de regreso con enlace «compuerta»: el m1 en
vuelo sale, `leave()` limpia, el m2 corta SIN lanzar y `flushing`
completa.

### GF-A6 · P3 — El comentario de cabecera del test v48 INVERTÍA la regresión COD-1
**Evidencia:** `test/v48_test.dart:4-5` decía «llegó SIEMPRE antes de
v48 en lugar de perderse en silencio» cuando la regresión era que NUNCA
llegaba (el propio HALLAZGOS_v48 COD-1 y el `reason` del test lo decían
al revés). Documentación de la red de seguridad mal legible para las
rondas siguientes. **Fix:** «NO llegaba antes de v48: se perdía en
silencio…».

### GF-A7 · P2 — `VeLog.exportText()` devolvía «Instance of TalkerLog»: el log exportado era basura
**Evidencia:** `lib/services/ve_log.dart:78-84` — `exportText()` unía
las entradas del historial con `e.toString()`, pero talker 5.x NO
sobreescribe `toString()` (el texto real vive en
`generateTextMessage()`): el visor de Diagnóstico (Ajustes) y la
exportación del reporte mostraban «Instance of TalkerLog» en CADA
línea. Hallazgo ENCONTRADO POR LA PROPIA RED DE SEGURIDAD DE ESTA RONDA
(el test GF-A4 esperaba el mensaje en `exportText()` y falló con
«Instance of TalkerLog»). **Fix:** `buf.writeln(e.generateTextMessage())`.
Test dedicado: el texto exportado contiene el mensaje real.

## B · GUI y accesibilidad

### B-1 · P2 — El trigger de `VeSelect` era tappable sin rol `button`
**Evidencia (pre-fix):** `lib/widgets/ve/controls.dart:1307-1309` — el
`Semantics(label:)` del wrapper SIN `button:`; el trigger real es el
InkWell de `_VeRawButton` que abre/cierra el menú. Único uso en
producción: el campo «Banco» del alta de cuenta
(`cuentas_pago_movil.dart:252`), la ÚNICA vía de selección de banco en
VE/CO/MX (las opciones del menú sí son `MenuItemButton` con rol). Era
el único trigger del kit sin rol — VeBtn/VeChip/VeRow/VeSegmented/
CurrencySelect/RateBadge ya lo declaran. **Fix:** `button: true` en el
`Semantics` (patrón B-1 v48; 0 píxeles). Test: `flagsCollection.isButton`.

### B-2 · P3 — El peso de la galería de Tickets usaba PUNTO decimal («0.5 MB»)
**Evidencia:** `lib/features/tickets/tickets_screen.dart:788` —
`mb.toStringAsFixed(1)` crudo: única cifra de UI con separador decimal
EN, violando el contrato de cifras es-VE «1.234,56» (el patrón correcto
ya existía en `github_releases.dart:139`). **Fix:** función top-level
`pesoGaleriaFmt` — `mb < 0.1 ? '≤0,1' :
mb.toStringAsFixed(1).replaceAll('.', ',')` — visible para el test.
Test: «0,5» · «≤0,1» · «12,3» · «104,5».

## C · Higiene y drift documental

### C-1 · P3 — Jobs de CI y Build SIN `timeout-minutes`
**Evidencia:** `.github/workflows/build.yml` — jobs `apk` (antes :66),
`paquete` (:163) y `release` (:258) sin la clave; `ci.yml:19` job
`gates` ídem. Contraste: `limpieza-artefactos.yml:41` sí lo declara.
Sin la clave, GitHub aplica 360 min por job: un paso colgado (Gradle
esperando red, upload trabado) retenía el runner ~6 h en vez de fallar
rápido y habilitar el rerun. **Fix:** `timeout-minutes: 25` al job
`apk` (por encima de la ventana histórica 11-19 min por ABI), `10` a
`paquete` y `release`, `15` a `gates` — con comentario de procedencia
v49. No toca lógica, artefactos ni secretos.

### C-2 · P3 — Comentario envejecido en `banks_ve.dart`: decía que CO/MX/US caen a MONOGRAMA cuando desde v44 llevan logos reales
**Evidencia:** `lib/core/banks_ve.dart:181-185` — «sin assets de
terceros: la insignia es el monograma…» cuando `kBankBadgeAssetsLatam`
(`:120-153`) mapea TODOS los bancos de `kCoBanks`/`kMxBanks`/`kUsBanks`
a logos Wikimedia y los 31 PNG `co-*/mx-*/us-*` existen y están
referenciados (59 assets ≡ 59 referencias, verificado). Contradecía la
cabecera del propio archivo y el README («logos reales de 58 bancos»).
**Fix:** el comentario ahora dice «logos REALES (kBankBadgeAssetsLatam
→ assets Wikimedia) con fallback al monograma cuando el asset falta».

## Test de la ronda

`test/v49_test.dart` — 10 tests: (1) GF-A1 el invitado recibe el
welcome DESPUÉS de conectar (eventos inyectados por el canal real con
`StandardMethodCodec`; sin el fix, el sink nulo los traga);
(2) GF-A1 la instancia del stream es UNA (puerta de test);
(3) GF-A2 el write a bt0 dispara peerClosed durante el await y bt1
recibe igual (sin el fix: ConcurrentModificationError); (4) GF-A3 una
ráfaga de 3 datagramas se procesa en UN evento de lectura;
(5) GF-A4 store vacío no escribe y deja rastro; (6) GF-A4 store con
datos escribe el JSON completo; (7) GF-A7 el texto exportado contiene
el mensaje real (no «Instance of TalkerLog»); (8) GF-A5 leave() en
pleno drenaje no lanza y m2 corta limpio; (9) B-1 VeSelect anuncia
`button`; (10) B-2 coma decimal. Suite completa: **450/450** (440 de
v48 + 10).

## Gate visual (3.5) — 12 goldens regenerados; SOLO 1 cambia y es el aleatorio documentado

- Los otros 11 goldens quedaron IDÉNTICOS byte a byte — B-1 es
  Semantics sin píxeles y B-2 vive en Tickets (no está en las 12
  capturas canónicas).
- `vg_movil_sala_viva_dark` — regeneración aleatoria documentada del
  gate (el código de sala/QR/PIN se genera aleatorio por corrida, mismo
  patrón v48). Auditado con VLM (capturas antes/después): **VEREDICTO:
  LIMPIO** — sin cambios de diseño, sin texto cortado, sin desbordes,
  sin slop nuevo, es-VE intacto.

## Verificado limpio (sin defecto, no se re-reporta)

**Código:** motor de tasas completo (plan() manual→directa→EUR 4
tramos→USD, unitsPerUSD con visited-guard, resolveEur con eur-manual
v43, avgVes, gapPct); tablero/ingesta (parsers tolerantes, memo 30 s
con dedupe de fetch, derivación USDT guard 0.2–2 + sello mín,
mergeSseSources); SSE (stop/start idempotente, backoff 60 s/5 min,
_syncSse reacciona a (url, offline), _autoPaused, _scheduleNext anula
timer v44); store (hydrate blindado 4/4, flushAll las 4 cajas, _persist
con catchError, setManualPairRate retira inversa, addPurchase id,
updatePurchase paidTotalUSD, applyRemoteRoomEvent incl. COD-3 v48,
replaceAll/resetAll); sala (TOCTOU create/join v43, _wire con onError
v46, guard _disposed v47, watchdog/relevo solo-Servidor v41, traspaso
con PIN v40, outbox sellado y limpio por sala, sanitizers tolerantes,
tope RX 256 KB v47, HMAC proof v36, ServerLink sin reconexión zombi);
fragmentación BT re-add incondicional COD-1 v48 ✓ y utf8 nearby COD-2
v48 ✓; alertas (claims/cooldown/histeresis/drain); worker (COD-4 v48
con rastro, HTTP cerrado en finally); arranque (VeLog antes del primer
await, runZonedGuarded, wiring markIdle/markActive, flushAll en
detached); respaldo (merge por id, manualPairRates v43, replace
sanea rateSource, importBackup con guard v45); servicios de
red/releases/instalador sin fugas (inventario de timers y
StreamSubscriptions verificado).
**GUI/AA:** kit completo a golpe 44 sin hitBox <44 (0 usos), hojas con
IME vivo y ✕ con label, VeInput hint mutedFg, VeKeypad 50 + Semantics;
Inicio con estados honestos y héroe con Semantics; Conversor B-1 v48
intacto, fecha/precisión/swap a 44; Lista con captura semántica por
campo, renglón botón, viewer sin mutar, checkout honesto; Análisis
B-2 v48 intacto, panel de día con «sin dato», heatmap v42-v45; Sala
con lobby selected, PIN botones, QR Semantics y tile claro;
Ajustes/Cuentas con B-3 v48 intacto, ThemePreview, candado con rearme;
Más/Historial/Tickets/Constancia/Productos con filas accesibles y
estados honestos («foto no disponible»); Shell con sidebar/tabs
selected, ⌘K 44+rol, banner de salud sin icono wifi en carga; Escáner
con salidas de error y contraste ≥8:1; Welcome con chips 44+selected
y puntos con rol; contraste con tokens reales (todas las opacidades
residuales decorativas o ≥3:1); es-VE sin textos duros en inglés
(sellos técnicos «OK» solo en diagnóstico); sin gradientes nuevos;
colores crudos solo en artefactos exportados con procedencia
comentada; visual gate 12 capturas canónicas ≡ test.
**Deps/permisos/drift:** 45 dependencias declaradas ≡ lock con floors
respetados y 0 nuevas desde v47 (43 con import real + integration_test
+ flutter_lints vía analysis_options); 0 imports sin dep declarada;
override path_provider_android ≡ lock con 0 entradas jni; 15 permisos
Android con uso real hoy (INTERNET/CAMERA/VIBRATE/POST_NOTIFS/alarmas/
BT familia/NEARBY_WIFI/REQUEST_INSTALL — ninguna sobra ni falta);
componentes nativos ≡ clases Kotlin (3 receivers, FileProvider, deep
link BROWSABLE, 4 shortcuts); iOS con NS keys mínimas; workflows con
pin 3.47.5, 4 APK + ZIP con LEEME/checksums/símbolos, cache, secretos
solo por env (resto limpio salvo C-1); skills 67 ≡ lock; drift §2-§14
limpio por muestreo amplio (16 campos/21 semillas/tope 8 y 4/19
fuentes/kMaxDays 180/Cashea niveles reales/banner 15 min/memo 30 s/
código 8/PIN 3-4 de 12/relevo 30 s/QR sin código/9 kinds/cooldown 30
min/worker 1 h/17 GoRoutes/tour 13 pasos/4 cajas/retención 4/4
shortcuts/ExportSpec + 4 formatos); bitácoras en límites (PROGRESS
hot 1, WARM 10/10, CHANGELOG hot 3, WARM 10/10) con rotar_bitacora
correcto; secretos 0 hits en tracked; .gitignore DEP-1 v48 aplicado
(verificado con check-ignore); binarios trackeados solo PNG/TTF
legítimos; ramas limpias (main + dp4-paridad, sin huérfanas); version
.dart = build − 23 (49 = 72 − 23 al entrada, 50 = 73 − 23 al salida);
README «58 bancos» ≡ realidad.

## Escalado al dueño (sin cambios)

- **ESC-4** (Releases huérfanas desde v22.4) y **ESC-5** (política de
  normalización de legados COP/MXN) siguen en pie, sin decisión del
  dueño a la fecha. No se tocan por iniciativa propia.
- **csv 7/8** (instalable con el floor 3.13 desde v46 C-11): sigue como
  decisión del dueño.
