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

