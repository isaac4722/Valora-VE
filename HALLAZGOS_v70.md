# HALLAZGOS v70 · Ronda del dueño: el intento de Cerca rompía la sala y la UI mentía

Encargo: mensaje del dueño probando Sala en vivo (Cerca) en
`v1.1.0-dp4-paridad`: el intento de conexión rompe la sala y deja la UI
mintiendo sobre el estado — en Lista sale «En sala · la lista se
sincroniza» (con 0 íTEMS), en Sala en vivo se queda pegada en
«Conectando por Cerca…» / «Sincronizando…», el pill del código junto a
«Anfitrión» sale vacío y en Opciones solo aparece «Copiar código». Más
el encargo del actualizador sin llenar el repo de Releases. El ambiente
de esta sesión no tiene SDK de Flutter local (el mismo caso de v64/v69):
`analyze` y la suite corren en CI al subir; se aplicó el chequeo de
balance sintáctico por script en cada archivo tocado.

## Causas raíz y su cierre

- **D1 · `startScan()` sin permisos (nearby_hub.dart).** El escaneo
  lanzaba `startDiscovery` directo — sin BLUETOOTH_SCAN /
  NEARBY_WIFI_DEVICES concedidos el descubrimiento moría en silencio.
  **Cerrado:** `await _granted()` al inicio + try/catch alrededor del
  discovery (radios apagadas / plugin a medias → fallo honesto, no
  crash).
- **D2 · `_joined = true` ANTES de `requestConnection`.** Sin try/catch:
  si la solicitud fallaba (permiso tardío, radio a medias, par ido), el
  intento quedaba colgado hasta el guardián de 25 s SIN estado de error —
  y la UI seguía diciendo «Conectando…». **Cerrado:** try/catch +
  `_failedDial()` limpia y canta el error (o, en unión manual, libera el
  candidato); `_dialing` corta dial dobles en el aire.
- **D3 · unión manual bloqueada en el primer endpoint.** Con manual ==
  true, el primer endpoint de ValoraVE que aparecía se quedaba con el
  dial aunque no fuera la sala. **Cerrado:** `_triedIds` — el fallado no
  se repite y el siguiente cercano se intenta dentro del plazo del
  guardián.
- **D4 · `onEndpointLost` mataba la conexión activa.** Con
  `id == _targetEndpointId && _joined` pasaba a error incluso estando ya
  CONNECTED (la pérdida era solo del descubrimiento). **Cerrado:** solo
  tumba en fase de descubrimiento (`_status != connected`).
- **D5 · registro de pares en `initiated`.** `_endpoints[id]` se fijaba
  antes de `acceptConnection` y antes del CONNECTED — endpoints fantasma
  en el mapa de difusión. **Cerrado:** `_pendingNames` en initiated;
  registro real en `onConnectionResult` CONNECTED (ambos lados, huésped
  y anfitrión).
- **D6 · `_onWelcome` podía borrar el código.** `_code = '${p['code'] ??
  _code}'` — un '' PRESENTE (no null) sobrescribía la credencial: pill
  hueco y «Copiar código» copiando nada. **Cerrado:** solo se acepta un
  code no vacío tras trim.
- **D7 · los TRES indicadores con `!room.connected`.** Subtítulo,
  carrusel `_Conectando` y sello de sincronía decían «Conectando…» /
  «Sincronizando…» también en error y desconectado. **Cerrado:**
  `room.status` explícito: connecting → conectando · error → mensaje
  real + «Reintentar conexión» (nuevo `retryLastJoin()` repite el último
  intento con sus mismos argumentos) · disconnected → «Desconectado» /
  sello «Enlace caído». La sala solo devuelve a la Lista con el
  DESCONECTO real.
- **D8 · el actualizador.** Los artifacts de Actions exigen token
  personal (la app no puede bajarlos anónima). **Cerrado con la
  pre-release rodante «dev-latest»** (la opción recomendada del dueño,
  sin terceros): job nuevo en `build.yml` que en cada push a la rama
  borra la anterior (Release + tag) y re-publica UNA sola pre-release
  con APKs de nombre fijo `valorave-dev-latest-{abi}.apk` y un
  `dev-version.json` con la versión REAL del pubspec (la que reporta
  PackageInfo — sin ella el «hay novedad» mentiría). La app la encuentra
  en la propia lista de Releases y lee su versión del adjunto
  (`versionDev()`): best-effort, si el canal no responde los tags «v*»
  siguen mandando. nightly.link se descartó: proxy externo + .zip que
  exigiría la dependencia `archive`.

## Guardianes (test/v70_test.dart)

- El welcome con `code: ''` NO borra la credencial del invitado.
- `retryLastJoin` repite el intento con SUS MISMOS argumentos (re-dial,
  mismo código) y sin intento previo no hay reintento que ofrecer.
- `versionDev` lee el dev-version.json del adjunto (adaptador de dio sin
  red) y sin adjunto devuelve null SIN tocar la red.

## Pendientes honestos

- El chequeo de radios (Wi-Fi/Bluetooth encendidos) queda en manos del
  SO: el try/catch del hub convierte cualquier radio a medias en un
  error honesto y visible, no en un colgado.
- Los tests de sala_viva a nivel widget (carrusel/sello por estado)
  quedan como deuda de la próxima ronda con SDK: el gate local no
  disponible es el mismo caso registrado de v64/v69.
