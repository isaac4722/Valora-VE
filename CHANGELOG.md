# Changelog

## Limpieza dp4 — Gobierno del repo: contrato AGENTS.md, docs consolidadas y skills esenciales

Orden del dueño (2026-12-27) para dejar la rama limpia antes de seguir
sumando cambios. **(1) Reportes:** los 37 `HALLAZGOS_v28–v72.md` se retiran
de la raíz (el historial queda en Git); los pendientes abiertos se preservan
en `docs/archivo_hallazgos.md` (GF-C13, GF-C22, A9 v61, GF-A5 v68, tofu del
PIN en goldens — GF-C12 y la decisión de duplicados taste de v33 quedan
CERRADOS por esta misma limpieza) y `.gitignore` bloquea `HALLAZGOS_*.md`,
`AUDIT_*.md` y `docs/tmp/`. **(2) Documentación:** `GUIA_DE_LA_APP.md` +
`MVP-CRUD.md` se consolidan en `docs/DOCUMENTACION.md` (Parte II conserva la
numeración §1–§14); la bitácora queda en un solo nivel (`PROGRESS.md`) y se
retiran `PROGRESS_WARM/COLD.md`, `CHANGELOG_WARM/COLD.md` y
`tools/rotar_bitacora.sh`. **(3) Skills:** de 67 a las 4 esenciales
(`flutter-performance`, `flutter-security`, `flutter-accessibility`,
`flutter-testing`) con `skills-lock.json` sincronizado y hashes verificados.
**(4) Gobernanza:** nuevo contrato `AGENTS.md` (jerarquía de autoridad,
evidencia `exit 0`, código mínimo, límites y flujo obligatorio) con symlinks
`CLAUDE.md`/`GEMINI.md` y compuertas nuevas: `scripts/bootstrap.sh`,
`scripts/impact_check.sh` y `.githooks/` (pre-commit y pre-push). Gate VERDE
tras la limpieza: analyze 0 · 661 tests OK · lib/ limpia · versión
1.19.0-beta+95 visible 72 sin drift. Sin cambios funcionales en `lib/`
(solo comentarios que citaban archivos movidos).

## v72 — La credencial de un solo anfitrión, el LWW invitado y las dos pantallas nuevas en el gate

Ronda Goldfish diaria 2026-12-27 sobre el cierre v71 (`47d642a`). Tres
auditorías fresh-context y 13 hallazgos (4 MEDIA · 9 BAJA · 0 ALTA):
**13 aplicados, 0 escalados nuevos** (la vía nativa del GF-C22 queda
como propuesta escrita al dueño) y la deuda F5 de v71 TOMADA. SDK local
(Flutter 3.47.5): gate completo en la máquina.

**(1) SALA (GF-A8/A9/A10/A11/A12):** el dial de Cerca suelta el candado
`_dialing` con el RESULTADO real (`onConnectionResult`), no con el
acuse del Task — dos `requestConnection` en paralelo ya no cruzan el
`hello` con el código y el PIN en claro ante un anfitrión ajeno (la
cura v71 GF-A3 del encadenado queda, pero solo avanza con un resultado
real, `_encadenarSiguiente`). Los otros dos rechazos de VALIDACIÓN que
el anfitrión emite en sesión (`bad_remove` · `bad_items`) ya NO tumban
la sala del invitado (gemelos del GF-A1 fuera del set v71). El LWW
también decide en el SALTO INVITADO: el parche retransmitido más viejo
que la escritura propia se descarta (`filterPatchLww`, el comentario
v61 por fin se cumple) y el más nuevo entra. Cambiar de modo corta el
radar del modo viejo (`setMode` → `stopScan` — el «Salas públicas por
WiFi» ya no escucha anuncios de Cerca). Y la puerta de mutación habla
POR ESTADO (conectando → «tus cambios por ahora son locales — al
conectar la sala vuelve a la lista del anfitrión»; el anfitrión en
connecting no avisa) con la cláusula FUSIONADA con la confirmación en
UN solo toast — el test destapó que el toast de éxito del alta rápida
REEMPLAZABA al aviso desde v71 (hideCurrentSnackBar).

**(2) MOTOR (GF-A13):** Banxico entra al patrón P2-1 del propio
`board.dart` — `CancelToken` al vencer el timeout (un SIE colgado ya no
queda vivo en el fondo); `_fetchJsonResponse` gana cabeceras opcionales.

**(3) AA fina (GF-B24/B25/B26):** el diálogo de Meta Dólar BCV deja de
ser un TextField anónimo (labelText + hintText, molde de su gemelo SSE);
los buscadores de Historial y del hub de salas llevan nombre fijo para
TalkBack (el placeholder desaparece al teclear y el campo quedaba
mudo); y el centro de avisos dice el estado en el NOMBRE accesible:
«Sin leer · título» ↔ título.

**(4) GATE VISUAL + CI (GF-B23 · F5):** las DOS pantallas nuevas entran
al gate — goldens `vg_movil_respaldo` y `vg_movil_actualizaciones`
(19 totales; el cliente del canal dev horneado, versión por seam,
estado «al día» determinista) auditados con VLM: LIMPIOS. El job
dev-latest de la deuda F5 deja la ventana delete→create: la release
NUNCA desaparece (assets fijos reemplazados en sitio con `--clobber`,
`dev-version.json` DE ÚLTIMO, create con 3 reintentos y verificación de
los 5 assets publicados) — si la publicación fallara, el updater ya no
caería al canal de tags.

**(5) DOCS (GF-C20/C21/C22):** los textos del flujo Bluetooth mandan a
«Ajustes del sistema» (en la app no hay sección Bluetooth); familia de
rutas muertas «Ajustes → …» corregida en README, cabecera de version,
AndroidManifest, data_extraction_rules, doc de Pago Móvil y README del
relay (Más → Actualizaciones · pie de «Más» · Más → Respaldo · Más →
Cuentas · hub de Sala); y el límite del WiFi local (broadcast filtrado
en power-save) queda documentado honestamente en el manifest, con la
vía nativa MulticastLock como propuesta escrita al dueño.

**Guardianes:** 6 nuevos en `test/v72_test.dart` (validación completa ×2
· LWW invitado ×2 · aviso por estado · «Sin leer ·»). Suite 655 → 661.
Versión 1.19.0-beta+95 (visible 72 = 95 − 23).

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

