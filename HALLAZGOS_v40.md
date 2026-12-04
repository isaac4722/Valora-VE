# HALLAZGOS v40 — Revisión Goldfish (código · escritura · visual · zoom-out)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-04 · **Versión de entrada:** 1.18.0-beta+62 (visible declarado 39)
**Alcance:** 4 Goldfish EGM en paralelo con contextos frescos y read-only
(personas EGM: `codebase-details` · `style` · `design-critic` · `zoom-out`;
estándares: implementation-readiness · feature-spec · zoom-out). El Elephant
aplicador es esta misma ronda v40. Hallazgo estructural de la ronda: la ronda
v38 (HALLAZGOS_v38) quedó a medias — declaró ~40 correcciones (secciones B
escritura, C rescates visuales, D docs) que nunca aterrizaron en el código;
esta ronda las recupera y completa.

---

## A · Código y paridad (Goldfish codebase-details)

**Fecha:** 2026-12-04 · **Rama:** `v1.1.0-dp4-paridad` · **Versión declarada:** 1.18.0-beta+62
**Alcance:** auditoría adversarial read-only del módulo Sala (protocolo lista-sync §4.10/§6), Lista/checkout, paridad app ↔ `server/lista-sync` y cobertura de tests. Sin ejecutar Flutter (entorno sin SDK); verificación por lectura y grep.

**Archivos revisados (con evidencia línea a línea):**
`lib/room/room_controller.dart` (1271 ln) · `lib/room/room_transport.dart` (767) · `lib/features/room/{sala_viva, room_screen, code_cells, pin_emoji, join_sheet, room_sheet}.dart` · `lib/features/lista/{lista_screen, item_editor, checkout_modal, cachea_sheet, roi_scanner}.dart` · `lib/state/app_state.dart` · `lib/data/store.dart` · `lib/data/board.dart` · `server/lista-sync/index.ts` · `server/lista-sync/README.md` · `test/room_test.dart` · `test/push_screen_test.dart` · soporte: `lib/services/{nearby_hub, lan_hub, lan_hub_vm, deep_link}.dart`, `lib/providers/room_provider.dart`, `pubspec.yaml`, `lib/core/version.dart`, `scripts/quality_gate.sh`.

**No repetidos:** todo lo resuelto en HALLAZGOS_v38 (A-1 SSE, A-3 checkout mounted, A-5 deep links, A-6 chips precisión…) se verificó como APLICADO y va a «Verificado sin problemas». Lo que aquí aparece como regresión de v38 se dice explícitamente.

---

### P0 — Bloqueante

#### COD-1 · Unirse por código (panel ÚNETE) y por QR NO puede conectar en NINGÚN transporte: el roomId nunca llega a `join()`

**Evidencia:**
- `lib/room/room_controller.dart:331-337` — firma de `join()`: solo recibe `name, code, mode, ad, pin`. No hay parámetro para el roomId de una invitación.
- `lib/room/room_controller.dart:352` — `_roomId = ad?.roomId ?? '';` → sin `ad`, el roomId queda vacío SIEMPRE.
- `lib/features/room/join_sheet.dart:89-94` — el flujo QR/deep link llama `room.join(name:…, code:…, ad: widget.ad, pin:…)`; con QR `widget.ad` es null → el `r=ROOMID` del QR (parseado en `SalaInvite`) se DESCARTA. La hoja solo usa `invite.mode` (líneas 71-75).
- `lib/features/room/room_screen.dart:192-196` — el panel ÚNETE (manual, 8 celdas) llama `room.join(name:, code:, pin:)` sin `ad`.
- `lib/services/nearby_hub.dart:212-213` — Cerca solo conecta si `final byRoomId = '${meta['r']}' == _roomId; if (!byTarget && !byRoomId) return;` → con `_roomId == ''` NUNCA coincide (los anuncios no llevan código desde F12: `nearby_hub.dart:104-109`, `lan_hub_vm.dart:199-206`).
- `lib/services/lan_hub_vm.dart:294` — WiFi igual: `if (ad['r'] == _roomId) { _connectGuest(…) }` → `''` jamás matchea; la sonda `WHO|` + roomId vacío (`:148`, `:247-257`) tampoco recibe respuesta.
- Servidor: `lib/room/room_transport.dart:664-668` — el invitado sin roomId hace `join_room {'code': roomCode}`; pero `server/lista-sync/index.ts:314-319` crea la sala claveada por **roomId** (`'room': roomId` del anfitrión) → `index.ts:340-347` busca por `code` → `not_found` SIEMPRE.
- Bluetooth: `room_transport.dart:312-315` — `dial` exige MAC (`Elige el dispositivo del anfitrión en la lista`): unirse por código/QR es estructuralmente imposible (diseño asumido, pero confirma el patrón).

**Cadena de efecto:** §6 v39 promete «código de sala de EXACTAMENTE 8 caracteres… se escribe DIRECTO del teclado en 8 celdas» y «Invitación por QR: valorave://sala?r=ROOMID…». En el código real: escribir los 8 caracteres (o escanear el QR del anfitrión) termina SIEMPRE en timeout («No se encontró esa sala» / «El anfitrión no respondió») porque ningún transporte puede resolver código→sala desde F12 (el código salió de los anuncios y no hay mecanismo de búsqueda por código). La ÚNICA entrada que conecta es tocar una sala avistada en «Salas cercanas»/búsqueda (`ad != null`), que además solo existe para salas PÚBLICAS en modos P2P: una sala privada + código compartido de palabra es INALCANZABLE para cualquier invitado. Los tests no lo detectan porque `FakeLink.dial` (test/room_test.dart:78-89) conecta incondicionalmente.

**Fix propuesto (concreto):** añadir `String? roomId` a `RoomController.join()`; en `join()` hacer `_roomId = ad?.roomId ?? roomId ?? ''`; en `join_sheet._connect` pasar `roomId: widget.invite?.roomId` (y en `_UnirsePanel`, vacío). Para el caso manual SIN roomId en modos P2P: o (a) el anfitrión responde sondas `WHO|CODE` comparando por código (nuevo mensaje en lan_hub/nearby con el código hasheado), o (b) §6 se evoluciona con orden del dueño para declarar que P2P solo se entra por sala avistada/QR. En Servidor, el relay debe aceptar `join_room {code}` indexando también por código (o el host crea la sala con clave doble roomId→code).

---

### P1 — Error evidente

#### COD-2 · Paridad app ↔ servidor rota: la app habla `create_room`/`join_room` + relay `room_event`/`room_event_to`; `lista-sync` no implementa el relay, y la guía in-app documenta un TERCER contrato (`join`) que nadie emite

**Evidencia:**
- `lib/room/room_transport.dart:660` — `final event = host ? 'create_room' : 'join_room';`; `:726` — `emit('room_event', …)`; `:735` — `emit('room_event_to', …)`. Contrato documentado en `:582-588`.
- `server/lista-sync/index.ts` — handlers existentes: `create_room` (:308), `join_room` (:335), `typing` (:372), `item_add` (:381), `item_update` (:398), `item_remove` (:419), `list_clear` (:433), `list_replace` (:445), `leave_room` (:466), `presence_ping` (:473), `disconnect` (:475). **No existe `socket.on('room_event'|'room_event_to')`** → todo el protocolo v19+ (hello, welcome, ping, room_pulse, members, host_transfer, role_change, your_role, kicked, room_closed, room_renamed, item_*) se EMITE y el servidor lo TIRA.
- `lib/features/room/room_screen.dart:1364-1370` — la guía que ve el usuario: «server.js mínimo: al recibir `join` mete el socket al room del código y responde {ok: true, id: socket.id}; reenvía `room_event`…» — la app no emite `join` (emite `join_room`/`create_room`): un servidor escrito siguiendo la guía NO funciona con la app.
- `server/lista-sync/README.md:18` — «Código de sala: 6 caracteres de `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`» — README estancado en v13.3: contradice `index.ts:92-93` (8 caracteres A-Z0-9) y §6.
- Extra: `index.ts:318-319` — `rooms.set(room.code, room)` sin verificar si la sala ya existe: un `create_room` con roomId colidente PISA la sala viva de otro anfitrión (miembros/ítems del mapa reemplazados en silencio).

**Cadena de efecto:** §4.10 dice «el MISMO protocolo lista-sync sobre cuatro transportes» y el README dice «El protocolo es idéntico en los tres transportes». Realidad: contra `lista-sync` el anfitrión «crea» (ack ok) y el invitado entra al room socket (ack ok), pero `hello` nunca llega al anfitrión → welcome timeout 10 s → «El anfitrión no respondió (¿código correcto?)». El modo Servidor es no-funcional con el único servidor que vive en el repo, y la guía in-app manda al usuario a construir un servidor con el evento equivocado. El modelo autoritativo de `lista-sync` (items/miembros/presencia en el servidor) además NO es el que la app usa (la app corre el protocolo en el teléfono del anfitrión): son dos protocolos distintos conviviendo en el mismo repo.

**Fix propuesto:** decidir y cerrar UNA de las dos vías: (a) añadir a `index.ts` los handlers `room_event` (reenvío al room con `from: socket.id`) y `room_event_to` (1:1) + renombrar la guía in-app a `create_room`/`join_room` + corregir el README (8 A-Z0-9); o (b) eliminar el modo Servidor de la app por orden del dueño y actualizar §4.10/§6. Añadir `if (rooms.has(roomId)) return ackError(ack, 'exists')` en `create_room`.

#### COD-3 · `create()` en modo Servidor declara ÉXITO aunque el handshake haya fallado (sala fantasma con código repartible)

**Evidencia:**
- `lib/room/room_transport.dart:686-689` — `if (res == null || res['ok'] != true) { await disconnect(); return false; }` — `_handshake` devuelve `false` SIN lanzar; `startHost` (`:695-707`) devuelve ese bool como `Future<void>` (descartado). `disconnect()` deja el status del link en `disconnected` (no `error`).
- `lib/room/room_controller.dart:473` — `if (_isHost) _status = s;` (cada status del link pisa el del controlador): la secuencia del link es `error` → `disconnected`; el ÚLTIMO gana.
- `lib/room/room_controller.dart:301-312` — tras `startHost` + 400 ms: `if (_status == RoomStatus.error) {…}` — ya es `disconnected` → se salta → `_status = RoomStatus.connected; _startTimers(); notifyListeners(); return null;` (éxito).

**Cadena de efecto:** anfitrión con URL mal pegada/servidor caído: la app le muestra la Sala Viva «En vivo», QR y código de 8; los pulsos van a `_socket` nulo (`ServerLink.send` usa `_socket?.emit`, no-op). Nadie puede entrar jamás y el anfitrión no se entera. Es exactamente el «salas fantasma» que la reescritura v19 decía haber enterrado, resucitado en el modo Servidor.

**Fix propuesto:** en `ServerLink.startHost`/`dial`, lanzar `Exception('Sin respuesta del servidor')` cuando `_handshake` devuelva false (mismo patrón que `LanLink.dial` → «Sin respuesta del anfitrión», room_transport.dart:257); o en `create()` exigir `link.status == RoomStatus.connected` tras el delay en lugar de solo comparar contra `error`.

#### COD-4 · Relevo automático con ≥2 co-propietarios → doble reclamación y split-brain: `host_transfer` no reinicia el reloj del vigilante

**Evidencia:**
- `lib/room/room_controller.dart:649-657` — rama «otro miembro lleva la sala» de `_onHostTransfer`: solo `_applyMembers` + notificación; **no toca `_lastPulseMs`**.
- `:801-805` — el nuevo anfitrión pulsa cada **10 s** (`Timer.periodic(Duration(seconds: 10))`): el primer `room_pulse` sale ~t+10 s.
- `:791-794` — el vigilante del invitado tick cada **5 s**; `:811-817` — `_watchdog` reclama si `_nowMs - _lastPulseMs > _staleMs` (30 s) y es el primer coprop.

**Cadena de efecto:** anfitrión enmudece → el primer coprop reclama en t0 y difunde `host_transfer` → los DEMÁS coprops reciben la nueva lista (el reclamante ahora es id `host`) pero su `_lastPulseMs` sigue anclado al último pulso del anfitrión MUERTO (>30 s) → su tick de t0+5 s los ve elegibles (`firstCoprop` = ellos mismos) y el primer `room_pulse` del nuevo anfitrión solo llega en t0+10 s → **segundo `_claimHost` casi determinista**: el segundo coprop se autoproclama anfitrión, borra al primero de SU lista (`_claimHost` remueve id `host`, :827) y difunde otro `host_transfer`. Dos anfitriones pulsando a la vez, miembros recibiendo item_* de dos estrellas, ítems divergiendo. La promesa §6 «la sala no cae» se convierte en «la sala se parte». Los tests solo cubren 1 coprop (test/room_test.dart:842-907).

**Fix propuesto:** en `_onHostTransfer` (ambas ramas, o en el `case 'host_transfer'` de `_onEvent`) fijar `_lastPulseMs = _nowMs` — le da al nuevo anfitrión el presupuesto completo de 30 s. Opcionalmente endurecer: solo reclamar si `now - _lastPulseMs > _staleMs + 15_000` para cubrir la ventana de red entre claim y transfer. Test nuevo: 2 coprops, `debugPulseStale` + `debugWatchdog` en el segundo DESPUÉS de inyectarle el `host_transfer` del primero.

#### COD-5 · El relevo automático PIERDE el PIN: la sala sigue viva sin candado y los que entran después solo necesitan el código

**Evidencia:**
- `lib/room/room_controller.dart:355` — el invitado arranca con `_pinEmoji = ''` y nunca guarda el PIN con el que entró.
- `:821-843` — `_claimHost` no restaura PIN y su payload de `host_transfer` NO lleva `'pin'` (contrasta con `_handoffToCoprop:866` — `'pin': _pinEmoji, // el candado sobrevive al traspaso`).
- `:624` — el receptor hace `_pinEmoji = '${p['pin'] ?? ''}'` → cadena vacía tras relevo.
- `:689` — la validación de entrada `if (_pinEmoji.isNotEmpty && …)` queda desarmada: `hello` con solo el código pasa.

**Cadena de efecto:** §6: el traspaso voluntario viaja «con la sala completa: miembros + ítems + PIN» — el relevo por silencio pierde el candado en silencio. Sala con PIN → anfitrión se queda sin batería → el coprop hereda → cualquier persona con el código (que circula en el QR/anuncio… y en el caso COD-10 incluso predecible) entra SIN PIN. Todos los que ya estaban dentro no reciben aviso del cambio de política de puerta.

**Fix propuesto:** guardar el PIN usado al unirse (`_joinedPin = pin` en `join()` cuando la sala exige PIN, o simplemente conservar el valor en `_pinEmoji` en vez de limpiarlo) y en `_claimHost` setear `_pinEmoji` desde ese valor e incluir `'pin': _pinEmoji` en el payload del `host_transfer`. Test: relevo → `expect(c.pinEmoji, pin)` y `hello` sin PIN → `bad_pin`.

---

### P2 — Inconsistencia real

#### COD-6 · El outbox offline es INALCANZABLE: §6 promete «los cambios salen al reconectar» y ningún camino de código encola nada

**Evidencia:**
- `lib/room/room_controller.dart:997` — `final wasSuppressed = _suppress || !connected || _link == null;` — desconectado ⇒ ni emite NI encola.
- `:1155-1174` — la rama de outbox de `_emit` (`if (_link == null || !connected) { _store.outbox.add(…) }`) solo es alcanzable si `_emit` se llama desconectado… y sus únicos llamantes están guardados por `connected` (`_onStoreChanged` :998, `pushMyList` :974).
- `:1197-1205` — `flushOutbox` no re-valida `isViewer` (un viewer degradado con cola residual enviaría item_*) y `leave()` (:1210-1234) NUNCA limpia `_store.outbox`: cola de la sala A se vaciaría dentro de la sala B en el próximo welcome.
- `lib/data/store.dart:1249-1254` + `:1161-1173` — persistencia/hidratación del outbox intactas (maquinaria viva, motor muerto).

**Cadena de efecto:** drift directo contra §6 «Offline: outbox común; los cambios salen al reconectar». Un editor cuyo enlace cae (y la sala sigue viva por relevo) edita localmente: esos cambios NO viajan jamás ni se encolan. La maquinaria (caja Hive `valorave.outbox`, `persistOutbox`, `flushOutbox`) es código muerto con riesgo latente de fuga entre salas.

**Fix propuesto:** decidir con el dueño: (a) implementar de verdad — en `_onStoreChanged`, encolar en outbox cuando la sala existe lógicamente pero el enlace está caído, y limpiar el outbox en `leave()`; o (b) evolucionar §6 quitando la promesa del outbox y retirar la maquinaria muerta (caja, persist, flush) para no cargar estado zombi.

#### COD-7 · El anfitrión aplica y retransmite `item_update`/`list_replace` de invitados SIN sanitizar (solo `item_add` se sana) — el store acepta parches fuera de regla

**Evidencia:**
- `lib/room/room_controller.dart:561-588` — `item_add` pasa por `RoomProtocol.sanitizeItem` (:572-584, con rechazo `bad_item`); el `else` (:585-587) hace `_relay(ev.type, ev.payload, fromId)` tal cual para `item_update`/`item_remove`/`list_clear`/`list_replace`.
- `lib/data/store.dart:1276-1308` — `item_update` aplica `name` (sin tope/blank), `price` (sin `>=0`), `currency` (cualquier String) directamente con `copyWith`; `:1313-1321` — `list_replace` hace `CartItem.fromJson` sin `sanitizeItem`.
- Contraste: el servidor sí valida parches (`sanitizePatch`, index.ts:160-194: price<0 fuera, currency `^[A-Z]{3}$`, name ≤200 no vacío) y la app no replica esa regla en el anfitrión. `tooLarge` solo se aplica a la SALIDA (`_emit` :1172), nunca a lo que entra o se retransmite.

**Cadena de efecto:** un invitado (versión bugueada o cliente modificado) manda `item_update {price: -50}` o `{name: ''}` → el anfitrión lo aplica a SU carrito (persistido en Hive) y lo retransmite a todos: corrupción de lista propagada desde la autoridad. El protocolo tiene el mensaje `bad_update` definido (room_transport.dart:423) que nunca se usa en la app.

**Fix propuesto:** extraer `sanitizePatch` a `RoomProtocol` (espejo de index.ts:160-194) y en el `case 'item_update' || …` del anfitrión: validar parche/ítems; inválido → `sendTo(fromId, 'room_error', {'reason': 'bad_update'|'bad_items'})` y no aplicar ni retransmitir. Test: parche con price negativo → no muta el carrito del anfitrión y responde error.

#### COD-8 · Drift de versión TRIPLE re-introducido + el paso 4/4 del gate que HALLAZGOS_v38 dice que existe NO está en el script

**Evidencia:**
- `pubspec.yaml:5` — cabecera «1.18.0-beta+59 · v36» vs `pubspec.yaml:14` — `version: 1.18.0-beta+62`.
- `lib/core/version.dart:9-14` — comentario «ronda v34» y `kAppVersionVisible = '38'` (con build 62 el visible debería ser 39, regla build−23).
- `scripts/quality_gate.sh:11-18` — el gate tiene SOLO 3 pasos (pub get, analyze, test) + auditoría de prohibiciones; el «paso 4/4 — drift de versión (cabecera pubspec ↔ version: ↔ visible = build − 23)» que HALLAZGOS_v38 D-10 reporta como aplicado NO EXISTE en el script.

**Cadena de efecto:** exactamente «el mismo error que mordió dos veces» (v38 D-10), ahora por tercera vez, y sin el freno que se reportó como instalado. Cualquier documento exportado (constancias, PDF, Acerca de) dirá 38 con build 62; el propio HALLAZGOS_v38 quedó driftado respecto al repo (afirma cosas del script que no están).

**Fix propuesto:** bump real de los tres puntos (cabecera pubspec a v40/beta+62 o el build que toque, `kAppVersionVisible = '39'`, comentario de versión.dart) y AÑADIR al script el paso 4/4: extraer `version:` del pubspec, la cabecera del comentario, y `kAppVersionVisible`, y fallar si `build − 23 != visible` o la cabecera no cita el build actual.

#### COD-9 · Cupo de miembros inconsistente: servidor 8 vs app 10 (y el texto de error dice 10)

**Evidencia:** `server/lista-sync/index.ts:77` — `const MAX_MEMBERS = 8`; `lib/room/room_transport.dart:339` — `static const int maxMembers = 10`; `:420` — `'room_full' => 'La sala está llena (10 personas)'`; `room_controller.dart:694` — el anfitrión corta a los 10 invitados. `nearby_hub.dart:28` también fija `kMaxMembers = 10`.

**Cadena de efecto:** en Servidor, la sala se llena a los 8 SOCKETS (anfitrión incluido = 7 invitados) con mensaje «(10 personas)»; en P2P a los 10 invitados (11 personas). El usuario ve límites distintos según transporte con el mismo texto.

**Fix propuesto:** unificar en una sola constante compartida (10 en ambos, actualizando `MAX_MEMBERS` y el conteo del servidor que hoy incluye al anfitrión) o alinear el texto de error al valor real por modo.

#### COD-10 · `newCode()`/`generatePinEmoji()` usan RNG de RELOJ en producción: códigos predecibles y, en web, `code == roomId` (el secreto viaja en el QR)

**Evidencia:**
- `lib/room/room_transport.dart:354-362` — `final rnd = nextInt ?? ((max) => DateTime.now().microsecondsSinceEpoch % max);` — en Dart→JS `DateTime.now()` tiene precisión de MILISEGUNDOS: las 16 llamadas de `create()` caen en el mismo ms.
- `lib/room/room_controller.dart:275-278` — `_code = RoomProtocol.newCode(); … _roomId = RoomProtocol.newCode();` consecutivos → mismo timestamp ⇒ **`_code == _roomId`** y ambos de un solo carácter repetido («QQQQQQQQ»).
- `lib/features/room/pin_emoji.dart:54-55` — mismo fallback en `generatePinEmoji`; `room_screen.dart:466` lo usa SIN inyectar `nextInt` en producción.

**Cadena de efecto:** v36/F12 sostiene «el código es el secreto… el QR lleva la identidad pública». En web (blanco del gate visual y de la ruta `/sala-viva`), roomId == código ⇒ el QR/annonce ENTREGA la credencial: cualquiera que aviste la sala entra (solo el PIN lo frena, si lo hay). Además los códigos son función del reloj: predecibles por fuerza bruta acotada. En VM (Android) los códigos también derivan del timestamp (entropía ~µs, deducible).

**Fix propuesto:** usar `Random.secure()` como default en `newCode` y `generatePinEmoji` (`nextInt ?? (max) => Random.secure().nextInt(max)`, creando una instancia por llamada o una field), y en `create()` regenerar `_roomId` si saliera igual que `_code` (defensa en profundidad). Los tests ya inyectan `nextInt`, no se rompen.

#### COD-11 · «escribiendo…» muerto de extremo a extremo: nadie envía, nadie recibe, la UI nunca lo pinta

**Evidencia:**
- `lib/room/room_controller.dart:967-970` — `sendTyping()` con CERO llamantes en lib/ (grep en todo lib/).
- `:491-494` — `case 'typing': if (_isHost && fromId.isNotEmpty)` — el INVITADO ignora los `typing` que el anfitrión difunde (`:892-899`).
- `lib/features/room/sala_viva.dart:609-620` — `if (m.typing) … 'escribe…'` — `RoomMember.typing` NUNCA se asigna a true (`RoomMember.fromMap` no lo parsea, room_transport.dart:457-462).

**Cadena de efecto:** §6 lista «typing» entre las funciones de sincronización; el indicador de la Sala Viva es una rama inalcanzable y `sendTyping` + `_typingUntilMs` + la difusión del `_sweep` son código muerto operativo.

**Fix propuesto:** o completar el circuito (llamar `sendTyping` desde el editor/Nombre en sala, y en el `case 'typing'` del invitado marcar `RoomMember.typing` con expiración — el barrido del anfitrión ya difunde `{names}`), o retirar sendTyping/_typingUntilMs/la rama `m.typing` y quitar «typing» de §6 con orden del dueño.

#### COD-12 · `ServerLink` sin `onDisconnect` ni re-join: la caída del socket a mitad de sala es silenciosa y la reconexión automática desincroniza para siempre

**Evidencia:** `lib/room/room_transport.dart:633-646` — el socket solo escucha `onConnect`, `onConnectError` y `'room_event'`; NO hay `onDisconnect`. socket_io_client reconecta solo (default) con un `socket.id` NUEVO, pero `_handshake` (que hacía `create_room`/`join_room`) no se re-ejecuta: el relay ya no sabe que ese socket pertenece a la sala.

**Cadena de efecto:** servidor se cae 20 s: anfitrión e invitados quedan «En vivo» (status nunca cambia), pulsos/hellos van al vacío; si el socket revive, los `emit` salen pero el relay no los enruta (no está en el room) y los `room_event_to {to: idViejo}` apuntan a ids muertos. Nadie recibe `host_lost`: la sala es un zombi hasta que cada usuario sale a mano. Combinado con COD-4, el watchdog puede «relevar» a un coprop cuyo enlace está igual de muerto.

**Fix propuesto:** añadir `..onDisconnect((_) => _setStatus(RoomStatus.error))` (el controlador ya convierte error→host_lost en invitados, :456-469) y desactivar la reconexión automática (`OptionBuilder().disableAutoConnect()`/reconnection false) o re-ejecutar el handshake tras `onConnect` si ya se había unido.

#### COD-13 · El visualizador puede editar la Lista localmente: el gate solo existe al emitir y la divergencia es silenciosa

**Evidencia:** `grep isViewer lib/` → solo `sala_viva.dart:188` (aviso) y el controlador. `lista_screen.dart` no bloquea agregar/editar/tachar para `myRole == 'viewer'`; el gate está en `_emit` (`room_controller.dart:1157-1162`) que DESCARTA el evento sin error.

**Cadena de efecto:** §6/§7 del rango: «Puedes VER la lista, pero no modificarla». El viewer que toca «+» o edita cantidades ve su cambio aplicado LOCALMENTE (y persistido), nunca sale, y el próximo `item_*` remoto lo pisa. Pérdida de trabajo silenciosa y confusión («guardé y no se sincronizó»).

**Fix propuesto:** en `lista_screen`, cuando `room.connected && room.isViewer`, deshabilitar las acciones de mutación (FAB, edición de filas, stepper, tachar) con el aviso ya existente («Eres visualizador…»), igual que sala_viva muestra el suyo.

---

### P3 — Pulido

#### COD-14 · Regresión de los plurales v38 B-1: «1 ítems · 1 unidades · 1 monedas» y «1 personas» vuelven a existir

**Evidencia:** `lib/features/lista/checkout_modal.dart:439` — `'${_cart.length} ítems · ${t.units} unidades · ${t.byCurrency.length} monedas'` (sin condicional); `:951` — `'$people personas → …'`; `lib/room/room_controller.dart:713` y `:772` — `'${_members.length + 1} personas en la sala.'` (con 0 miembros queda «1 personas»). HALLAZGOS_v38 B-1 reportaba estos plurales como corregidos.
**Fix:** condicionales `== 1 ? 'ítem' : 'ítems'` etc. (el patrón ya vive en sala_viva.dart:326-327 y room_screen.dart:704-706).

#### COD-15 · Código muerto / estado vestigial en el módulo Sala

**Evidencia:** `room_controller.dart:973-978` — `pushMyList()` sin llamantes en lib/; `room_transport.dart:448/455/461` — `RoomMember.typing` nunca true y `online` siempre true tras `_sweep` (:887-889 marca vivos y EXPULSA a los demás: el campo nunca comunica offline); `room_controller.dart:60` — `pendingInvite` jamás se asigna en producción (solo tests, test/room_test.dart:1112-1117; el lobby consume `salaInviteRequest`, room_screen.dart:58); `lib/data/store.dart:35` — `kSeedBoardNote` sin ninguna referencia en lib/ ni test/ pese a que HALLAZGOS_v38 A-7 lo reporta ELIMINADO.
**Fix:** retirar `pushMyList` (o darle el botón «empujar mi lista» que §6 sugiere), decidir el destino de typing (COD-11), eliminar `pendingInvite`/`kSeedBoardNote` o documentarlos como seams.

#### COD-16 · `deep_link.dart` documenta el formato de QR ANTERIOR a F12 (con el código dentro)

**Evidencia:** `lib/services/deep_link.dart:2` — «El QR de una sala es un enlace `valorave://sala?c=CODE&m=MODE&p=0|1`» — contradice el formato real `?r=ROOMID&n=…&h=…&m=…&p=…` (SalaInvite.tryParse, room_transport.dart:536-537; sala_viva.dart:354-359) y el propio principio «el código NUNCA viaja en el QR» (§6).
**Fix:** reescribir el docstring de cabecera al formato v36/F12.

#### COD-17 · `tooLarge` descarta en silencio y el tope de 120 ítems no se aplica en la app

**Evidencia:** `room_controller.dart:1172` — `if (RoomProtocol.tooLarge(payload)) return;` sin error ni log: un `list_replace` >16 KB (posible con 120 ítems × nombres de 200 chars) se pierde sin rastro; el mensaje `'list_full' => 'La sala llegó a 120 ítems'` (room_transport.dart:426) no tiene enforcement en lib/ (solo `MAX_ITEMS` del servidor, index.ts:78, que la app no usa en el flujo actual).
**Fix:** al menos `VeLog.w` + `room_error/too_large` al emisor; decidir si el tope de ítems se aplica en el anfitrión (paridad con el mensaje).

#### COD-18 · `dispose()` puede notificar tras la muerte (teórico: el provider nunca se dispone)

**Evidencia:** `room_controller.dart:1264` — `unawaited(stopScan())` dentro de `dispose()`; `stopScan` hace `notifyListeners()` (:1091-1094) DESPUÉS de awaits (:1082-1090) → si `_scanning` era true, la notificación cae post-dispose (excepción en debug de Flutter). El controller es de ciclo de vida de app (room_provider.dart:10-12, sin autoDispose), por eso P3 y no P2.
**Fix:** flag `_disposed` que `stopScan`/`notifyListeners` respeten, o capturar la porción síncrona antes de `super.dispose()`.

#### COD-19 · Los chips de longitud del PIN pueden discrepar con el PIN real del controlador

**Evidencia:** `room_screen.dart:471-485` — `_setPinLen` limpia `_manualPin` pero NO el `room.pinEmoji` (queda el PIN de la otra longitud hasta que el manual se completa); igual al borrar con «Borrar» en modo manual (el setPin del controller conserva el último completo).
**Cadena de efecto:** crear la sala a mitad de edición manual → el chip dice «3 emojis» y la sala exige un PIN de 4.
**Fix:** en `_setPinLen`/`_onManualPin`, si el manual quedó incompleto hacer `room.setPin(generatePinEmoji(length: _pinLen))` o deshabilitar «Crear» hasta `_manualPin.length == _pinLen`.

#### COD-20 · Asignación muerta en el `catch` de `create()`

**Evidencia:** `room_controller.dart:316-323` — `_lastError = RoomProtocol.errorMessage(…)` (:316-318) se pisa SIEMPRE por la segunda asignación (:320-323); la primera es código muerto que solo confunde.
**Fix:** eliminar la primera asignación y quedarse con la rama del mensaje humano.

---

### Verificado sin problemas (no re-auditar en próximas rondas)

1. **Exactitud de caracteres v39 (§6):** `RoomProtocol.sanitizeItem` NO reescribe el nombre (solo valida blanco/tope 200) — `room_transport.dart:379-398`; `applyRemoteRoomEvent('item_update')` aplica el nombre tal cual — `store.dart:1284`; round-trip probado carácter a carácter con «Café ÅÜ 🍌 ×—¿? ñÑ 3.5% » y «Queso llanero 500g ñÜ×¿… «delicioso»» — `test/room_test.dart:643-721`. El trim del `item_editor` (:275) es de AUTORÍA (pre-v39), no de transporte: no rompe la garantía.
2. **Código de sala 8 A-Z0-9:** `isValidCode` regex `^[A-Z0-9]{8}$` y `codeAlphabet` idénticos al servidor (`room_transport.dart:346-366` ↔ `index.ts:92-93`); `CodeCells` filtra `[A-Za-z0-9]`, upper-case y tope 8 con test (`room_test.dart:441-479`); PIN `isValidPin` 3-4 de paleta fija de 12 con tests (`:956-965`).
3. **Handshake hello→welcome sin salas fantasma (a nivel controlador):** `join()` solo conecta con `welcome` del anfitrión; `room_error` completa el Completer con mensaje humano; timeouts por modo (BT 50 s, Cerca 25 s) — `room_controller.dart:390-427`, tests `:219-262`.
4. **HMAC v36/F12:** `_proofFor` HMAC-SHA256(code|pin, roomId) en ambos extremos, probado con aceptación y rechazo (`room_controller.dart:662-666`, `:675-680`, test `:1045-1072`); el QR lleva `r/n/h/m/p` y JAMÁS el código (`SalaInvite.tryParse`, tests `:1074-1110`); formato legacy marcado y sin credencial.
5. **Traspaso voluntario (v39):** `leave()` con coprop entrega sala completa (miembros + ítems + PIN) esperando cada envío; el heredero asume SIN cerrar; el no-heredero sigue en sala — tests `:726-840` (incluye aserción del PIN en el payload).
6. **Relevo — reclamante único:** la fila de coprops es determinista (orden de `_members` idéntico en todos por `_allMembers`), y «el que no es primero jamás reclama» está testeado (`:882-907`). El problema no es la elección: es la ventana post-transfer (COD-4).
7. **Roles:** `kRoomRoles` editor/viewer/coprop; `setMemberRole` valida, difunde `role_change` al resto y `your_role` 1:1; roles inválidos ignorados; kick 1:1 + aviso — `room_controller.dart:953-962`, `:945-949`, tests `:316-360`, `:406-429`. Sala Viva: gobierno por hoja por persona, expulsión con confirmación, renombrar solo anfitrión, salida del dueño = entrega/cierre según heredero (`sala_viva.dart:81-128` — coincide con §6).
8. **Presencia/pulsos (caso simple):** ping 8 s invitado, barrido 5 s, silencio mata a 30 s; `_relay`/`_broadcast` iteran sobre COPIAS de `_members` (hello simultáneo no revienta) — `room_controller.dart:753-760`, `:1184-1194`; todos los timers se cancelan en `leave()` y `dispose()` (:1214-1221, :1256-1268).
9. **Sanitización de ítems (ambos lados):** `sanitizeItem` app ↔ servidor con las mismas reglas (id ≤64, qty 1-999 redondeado, price ≥0, currency `^[A-Z]{3}$`, checkedBy ≤24) — `room_transport.dart:375-413` ↔ `index.ts:135-157`; `tooLarge` 16 KB idéntico (app `:342-343` ↔ servidor `:79`, `:105-111`); `cleanName` trim ≤24 «Comprador» idéntico (`:369-372` ↔ `:114-117`).
10. **División por cero y montos:** reparto clamp(1,50) antes de dividir (`checkout_modal.dart:940-943`); Cashea con cuotas fijas 3/6/9/12 y guards `hasCalc`/`hasBs` (`cachea_sheet.dart:61-84`, `:225-235`); precio por kg/litro con guard `_size <= 0 || _price <= 0` (`item_editor.dart:256-260`); presupuesto con `budgetUsd > 0`/`u > 0` (`lista_screen.dart:1174-1192`); monedas distintas manejadas por desglose con «Sin tasa» honesto (`checkout_modal.dart:884-896`).
11. **Fixes v38 intactos en el alcance:** SSE con `normalizeSsePayload` + `mergeSseSources` (`app_state.dart:245-274`, `board.dart:651-660`); guard `mounted` del checkout tras el save (`checkout_modal.dart:416-425`); dispose de TextEditingControllers en sala_viva/room_screen/join_sheet/code_cells; `_SalasCercanas` apaga el escaneo al salir del lobby.
12. **Tests de sala (cobertura existente):** 33 tests cubren protocolo, roles, PIN, QR, relevo (caso único), exactitud de caracteres y UI del lobby (búsqueda sin tildes, CodeCells). Los GAPS que quedan están anotados en COD-1 (transporte real sin FakeLink), COD-4 (2 coprops), COD-5 (PIN tras relevo), COD-7 (parche inválido) y outbox (COD-6) — ninguno tiene test hoy.

---

**Resumen:** 20 hallazgos (1×P0, 4×P1, 8×P2, 7×P3). El eje del problema no es cosmético: la cadena de ACCESO a la sala (código→transporte→relay) tiene tres eslabones rotos (COD-1, COD-2, COD-3) que hacen que el flujo v39 «escribe los 8 caracteres» solo funcione de punta a punta en el ecosistema de tests (FakeLink). La continuidad v39 (relevo) funciona en el caso feliz y se parte con ≥2 coprops o pierde el PIN (COD-4/COD-5). Recomiendo orden de ataque: COD-1 → COD-2 → COD-3 → COD-4/COD-5 → COD-8 (el drift de versión bloquea el propio gate) antes de cualquier P2/P3.

---

## B · Escritura es-VE (Goldfish style)

**Fecha:** 2026-12-04 · **Rama observada:** `v1.1.0-dp4-paridad` @ `7d841b1` (1.18.0-beta+62 · visible 39)

### Alcance

- **Cadenas de UI en `lib/**/*.dart`** (109 archivos; ~45 con texto visible): extracción sistemática de
  ~1.350 literales de cadena candidatas (≈1.150 con lenguaje natural) + revisión guiada por greps de las
  20+ clases de error del contrato (terminología fija de HALLAZGOS_v38 §B, tildes, plurales
  condicionales, puntuación `· — ↔`, mayúsculas, placeholders que mienten). Cubre `Text(...)`, `label`,
  `hint`, `tooltip`, `semanticsLabel`/`semantic`, `placeholder`/`hintText`/`labelText`, títulos de hojas
  y diálogos, toasts/snackbars, cuerpos de notificaciones (`alerts.dart`, `notifications.dart`,
  `room_controller.dart`, `room_transport.dart`) y cabeceras CSV exportadas.
- **Documentación:** `README.md`, `GUIA_DE_LA_APP.md`, `MVP-CRUD.md`, `CHANGELOG.md`,
  `docs/NOTIFICACIONES.md`, `docs/NOMENCLATURA_TASAS.md`, `docs/PROTOCOLO_SALA.md`,
  `server/lista-sync/README.md`, `android/app/src/main/res/values/strings.xml` (590 líneas de docs).
- **Tests cruzados:** localizados los tests que fijan cadenas afectadas (ver ESC-1, ESC-5, ESC-7).

### ⚠ Nota de proceso (leer antes de aplicar)

HALLAZGOS_v38 §B declara «28 hallazgos, todos aplicados». **El commit que decía aplicarlos
(`aebfc23`, "textos es-VE (28 hallazgos Goldfish) · parte 1/8") solo tocó 2 archivos** (`cachea.dart`
2 líneas y `currencies.dart` −28 líneas de código muerto): los 28 cambios de texto descritos en su
mensaje **nunca estuvieron en el diff**, y las «partes 2/8…8/8» no existen en el historial. El árbol
actual está, salvo el rebranding Cashea (v39, ese sí llegó), en estado *pre-v38*. Consecuencia
práctica: la mayoría de los hallazgos de abajo **no son decisiones nuevas** — son decisiones YA
aceptadas por el dueño en v38 que quedaron pendientes de implementar. Verificado con
`git log -S` (p. ej. «vuelve a intentarlo» nunca existió en `lib/`).

---

### P1 · Errores evidentes

#### ESC-1 · Plurales sin condicional en el checkout y el reparto («1 ítems · 1 unidades · 1 monedas», «1 personas»)
- **Evidencia:**
  - `lib/features/lista/checkout_modal.dart:439` — `'${_cart.length} ítems · ${t.units} unidades · ${t.byCurrency.length} monedas'` (cabecera del sheet «Finalizar compra»; con 1 ítem/1 unidad/1 divisa pinta «1 ítems · 1 unidades · 1 monedas»).
  - `lib/features/lista/checkout_modal.dart:951` — `'$people personas → ${fmtCurrency(perPerson, widget.calcCur)} c/u'` (texto copiado del reparto; `_people` puede ser 1 → «1 personas»).
  - Test que fija la forma rota: `test/widgets_test.dart:1389` — `expect(find.text('2 ítems · 3 unidades · 1 monedas'), findsOneWidget);`
- **Propuesta:** condicional real como el que ya vive en `lista_screen.dart:1437` y `sala_viva.dart:327`
  (`${n == 1 ? 'ítem' : 'ítems'}` etc.) o el helper `plural()` que ya usa `settings_system.dart:196`.
  Actualizar `widgets_test.dart:1389` a la forma condicional.
- **Razón:** gramática visible; es exactamente el hallazgo B-1 de v38 (P1), nunca aplicado.

#### ESC-2 · «vuelve a intentar» sin pronombre (scanner ×2)
- **Evidencia:**
  - `lib/features/scanner/scanner_screen.dart:136-137` — `'…Actívalo en Ajustes del sistema y vuelve a '` + `'intentar — o escribe el código a mano.'` (concatenado: «…y vuelve a intentar — o escribe el código a mano.»).
  - `lib/features/lista/roi_scanner.dart:127-128` — idéntico.
- **Propuesta:** «…y vuelve a **intentarlo** — o escribe el código a mano.»
- **Razón:** verbo transitivo quedado sin pronombre; error que un hablante ve. Hallazgo B-3 de v38 (P1), nunca aplicado.

#### ESC-3 · Tickets cita controles que no existen: «(Checkout · Añadir foto)»
- **Evidencia:** `lib/features/tickets/tickets_screen.dart:278` — `'Fotografía el recibo al cerrar una compra (Checkout · Añadir foto) '` (estado vacío de Tickets).
- **Propuesta:** «Fotografía el recibo al cerrar una compra (**Finalizar compra · Foto del ticket**) y aparecerá aquí, con su fecha y total.»
- **Razón:** en la UI no existe ninguna pantalla «Checkout» ni botón «Añadir foto»; los controles reales son «Finalizar compra» (barra de Lista) y «Foto del ticket» (checkout_modal.dart:643). Doble regresión: cita inexistente + «Añadir». Hallazgo B-2 de v38 (P1), nunca aplicado.

#### ESC-4 · «automatica» — tilde/verbo faltante en doc de protocolo
- **Evidencia:** `docs/PROTOCOLO_SALA.md:71` — «El emparejamiento es del sistema; la app no **automatica** la conexión.»
- **Propuesta:** «…la app no **automatiza** la conexión.»
- **Razón:** «automatica» no existe: o falta la tilde del adjetivo («automática») o es el verbo mal escrito («automatiza»). Ortografía evidente. **Nuevo** (no estaba en v38).

---

### P2 · Inconsistencias terminológicas reales

#### ESC-5 · «Añadir» en 5 cadenas de UI (la convención fijada es «Agregar»)
- **Evidencia (texto visible):**
  - `lib/features/home/app_widgets.dart:244` — `label: const Text('Añadir')` (botón de la galería de widgets).
  - `lib/features/home/app_widgets.dart:387` — `title: const Text('Añadir a mano')` (título del diálogo).
  - `lib/features/home/app_widgets.dart:393` — «Tu pantalla de inicio no deja **añadir** widgets desde la app.»
  - `lib/features/settings/settings_screen.dart:448` — `'Añadir un widget de Android'` (fila de Ajustes).
  - `lib/features/settings/settings_screen.dart:607` — `s.sseUrl.isEmpty ? 'Añadir' : 'Editar'` (acción de la fila SSE).
  - `lib/features/tickets/tickets_screen.dart:278` — el «Añadir foto» de ESC-3.
- **Tests que fijan el estado actual:** `test/app_widgets_test.dart:130, 135, 286, 323, 327`.
- **Propuesta:** «Agregar», «Agregar a mano», «…no deja **agregar** widgets…», «Agregar un widget de Android», «Agregar». Actualizar los 5 asserts de `app_widgets_test.dart`.
- **Razón:** decisión terminológica del dueño (v38 B-4: «Agregar» 29 vs «Añadir» 6; hoy el resto de la app usa «Agregar» en 12+ acciones: «Agregar producto», «Agregar ítem», «Agregar cuenta», «Agregar tasa», «Agregar ticket»…). Nunca aplicado a estos archivos.

#### ESC-6 · «carrito» en textos de usuario (la pantalla se llama Lista)
- **Evidencia:**
  - `lib/features/lista/lista_screen.dart:1188 y 1190` — `'En carrito: $cartCount ${…} ítems'` (se pinta en `lista_screen.dart:1351`, tarjeta de tope de gasto).
  - `lib/features/settings/settings_system.dart:90` — «Fusionar suma por id y no toca tu **carrito** ni tus ajustes.» (ayuda del respaldo).
- **Propuesta:** «En lista: N ítem/ítems…» (alternativa más clara: «Marcados: N ítem/ítems…») y «…no toca tu **lista** ni tus ajustes.»
- **Razón:** decisión v38 B-5: «carrito» → «lista» en textos de usuario. El resto de la app ya habla de «la lista» («ya está en tu lista», «En lista · la lista se sincroniza»). Nunca aplicado.

#### ESC-7 · Chip del alta de cuenta: «Pago móvil» (la grafía fijada es «Pago Móvil»)
- **Evidencia:** `lib/features/settings/cuentas_pago_movil.dart:169` — `VeSegment(value: PayAccountKind.pagoMovil, label: 'Pago móvil')`.
  El mismo concepto aparece como «Pago Móvil» en `lib/core/models.dart:1267` (`pagoMovil('Pago Móvil')`, que alimenta «Banesco · Pago Móvil»), el botón del Conversor (`converter_screen.dart:664`), la tarjeta compartida (`share_card.dart:356` «COBRO POR PAGO MÓVIL»), el command palette y Legal.
- **Test que fija el estado actual:** `test/pago_movil_test.dart:555` — `expect(find.text('Pago móvil'), findsOneWidget);`
- **Propuesta:** `label: 'Pago Móvil'` + actualizar `pago_movil_test.dart:555`.
- **Razón:** decisión v38 B-7 (era exactamente «el chip del alta»); hoy el tipo tiene dos nombres según la pantalla. «pago móvil» en prosa corrida (`pago_movil_sheet.dart:131`, `cuentas_pago_movil.dart:381`) se queda como está.

#### ESC-8 · «Modo offline activo» / «modo offline» en Tasas (el término fijado evita el anglicismo)
- **Evidencia:** `lib/features/rates/rates_screen.dart:234` — `'Modo offline activo'` (título del estado) y `:236` — «…Pega una tasa o desactiva el **modo offline**.»
- **Propuesta:** «**Modo sin conexión activo**» y «…o desactiva el **modo sin conexión**.»
- **Razón:** decisión v38 B-10 («Modo sin conexión»); es el único texto de usuario que aún llama «offline» al modo elegido (la app ya dice «Sin conexión · sin tasas guardadas todavía», «sin conexión» en Ajustes/insights). Nunca aplicado.

#### ESC-9 · «Euro Oficial» en el pie del sidebar (el nombre único de la fuente es «EUR Oficial»)
- **Evidencia:** `lib/features/shell/main_shell.dart:65` — `label: 'Euro Oficial'` para `eur-ves-oficial`, mientras la MISMA fuente se llama «EUR Oficial» en `convSourceNames` (`currencies.dart:413`), que es justo el mapa que usa la línea 53 del mismo archivo para las demás.
- **Propuesta:** usar `convSourceNames['eur-ves-oficial']` («EUR Oficial») en lugar del literal.
- **Razón:** decisión v38 B-18 (un solo nombre por fuente); hoy la misma tasa se lee «EUR Oficial» en el Conversor y «Euro Oficial» en el sidebar de escritorio. Nunca aplicado.

#### ESC-10 · Ajustes → Alertas: «Meta de tasa paralelo» y «Brecha BCV↔paralelo»
- **Evidencia:**
  - `lib/features/settings/settings_alertas.dart:118` — `titulo: 'Meta de tasa paralelo'` (la fila BCV paralela dice «Meta de tasa BCV», `:94`).
  - `lib/features/settings/settings_alertas.dart:176` — `titulo: 'Brecha BCV↔paralelo'` (sin espacios, minúscula).
  - Forma canónica ya vigente en el resto de la app: `alerts.dart:197` «Brecha BCV ↔ Paralelo» (título de la notificación), `insights_screen.dart:433` «Brecha BCV ↔ Paralelo», `app_widgets.dart:138` «BRECHA BCV ↔ PARALELO».
- **Propuesta:** «Meta de tasa **Paralelo**» y «Brecha BCV ↔ **Paralelo**».
- **Razón:** decisión v38 B-19 (nombre propio de la fuente + espacios alrededor de ↔); hoy Ajustes y las notificaciones nombran distinto el mismo aviso. Nunca aplicado.

---

### P3 · Pulido

#### ESC-11 · «ej.» / «Ej.» → «p. ej.» (convención v38 B-11)
- **Evidencia:**
  - `lib/features/products/products_screen.dart:384` — «(se espera encabezado + filas, **ej.:** Código,Nombre,Fecha)».
  - `lib/features/products/product_sheet.dart:1417-1420` — «Tamaño total en g (**ej.** 1000)» · «…en ml (ej. 2000)» · «Unidades del paquete (ej. 4)» · «Contenido (opcional, ej. 355 ml)».
  - `lib/features/products/product_sheet.dart:1746` — placeholder «**ej.** Pasta larga 500 g».
  - `lib/features/products/product_sheet.dart:1513` — hintText «**Ej.** 2,50».
  - `lib/features/products/product_sheet.dart:1553` — placeholder «**Ej.** Bicentenario».
- **Propuesta:** «p. ej.» en los seis sitios (p. ej.: «p. ej. 2,50», «p. ej. Bicentenario»).
- **Razón:** decisión v38 B-11 para placeholders y hints de Productos/CSV; hoy no queda ni un «p. ej.» en la UI. (En comentarios de código hay «p. ej.» correcto: `rate_sheet.dart:319`, `coach_mark.dart:51`, etc.)

#### ESC-12 · «Archivo respaldo inválido» (falta «de»)
- **Evidencia:** `lib/features/settings/settings_system.dart:166` — `'Archivo respaldo inválido'` (toast al importar un respaldo roto).
- **Propuesta:** «Archivo **de** respaldo inválido».
- **Razón:** decisión v38 B-12; el resto de la app dice «respaldo JSON», «Exportar respaldo JSON». Nunca aplicado.

#### ESC-13 · «Sin precio igual se crea: …» (telegráfico)
- **Evidencia:** `lib/features/products/product_sheet.dart:1862` — «**Sin precio igual se crea**: lo añades después desde su ficha.»
- **Propuesta:** «**Si no registras precio, igual se crea**: lo agregas después desde su ficha.»
- **Razón:** decisión v38 B-14 (frase gramatical completa; de paso alinea «añades»→«agregas» con ESC-5). Nunca aplicado.

#### ESC-14 · «Regístrale precio primero» (falta el artículo)
- **Evidencia:** `lib/features/products/product_sheet.dart:520` y `lib/features/lista/lista_screen.dart:1553` — toast «Regístrale precio primero».
- **Propuesta:** «Regístrale **el** precio primero» (la ficha ya lo hace bien en `product_sheet.dart:861`: «…regístrale el primer precio abajo»).
- **Razón:** decisión v38 B-15 (3 sitios); quedan 2. Nunca aplicado.

#### ESC-15 · Cabecera CSV «Items» sin tilde
- **Evidencia:** `lib/features/history/history_screen.dart:502` — `'Items'` (columna del CSV de compras; el resto de la fila es español: Fecha, Tienda, TotalUSD…, Pagado).
- **Propuesta:** `'Ítems'`.
- **Razón:** decisión v38 B-16; la convención del repo es «Ítems» con tilde (`lista_screen.dart:1188`, `insights_panels.dart:329`, `room_transport.dart:426` «120 ítems»). Nunca aplicado.

#### ESC-16 · «La tasa … movió» (falta el pronombre «se»)
- **Evidencia:**
  - `lib/services/alerts.dart:164` — «La tasa de $label **movió** X % (de … a …).» (cuerpo del aviso de pico).
  - `lib/services/alerts.dart:223` — «La tasa oficial **movió** X % hoy.» (cambio diario).
- **Propuesta:** «La tasa de X **se movió**…» y «La tasa oficial **se movió**…».
- **Razón:** decisión v38 B-17; el propio `docs/NOTIFICACIONES.md:27` ya redacta «la tasa **se mueve** más del 5 %». Nunca aplicado.

#### ESC-17 · «grupos lejos» (transporte Servidor)
- **Evidencia:** `lib/room/room_transport.dart:103` — «…sirve para **grupos lejos** o por datos móviles.»
- **Propuesta:** «…sirve para **grupos lejanos** o por datos móviles.»
- **Razón:** decisión v38 B-20 (adjetivo, no adverbio suelto). Nunca aplicado.

#### ESC-18 · «Leídas» (el concepto es «avisos», masculino)
- **Evidencia:** `lib/features/shell/notifs_center.dart:61` — botón `const Text('Leídas')` (marca todos los avisos como leídos). La propia pantalla habla de avisos: «Marcar avisos como no leídos» (`settings_system.dart:342`), grupo «Avisos» del palette.
- **Propuesta:** «Leídos».
- **Razón:** decisión v38 B-21. Nunca aplicado.

#### ESC-19 · Tip del Conversor cita «Elegir fecha», un control que no existe
- **Evidencia:** `lib/widgets/app_tips.dart:81` — «Toca «Ayer» o «**Elegir fecha**» para calcular con la tasa real de ese día…». El segmento real es «Fecha» (`converter_screen.dart:788`); «Elegir fecha histórica» es solo el título de la hoja del calendario (`:333`).
- **Propuesta:** «Toca «Ayer» o «**Fecha**»…» (el tour ya lo dice bien: `app_tour.dart:165` ««Ayer» o «Fecha» cargan la tasa REAL…»).
- **Razón:** decisión v38 B-24 (el tip debe citar el segmento real). Nunca aplicado.

#### ESC-20 · «Buscando tasa…» en singular (los otros dos estados dicen «tasas»)
- **Evidencia:** `lib/features/converter/converter_screen.dart:802` — `'Buscando tasa…'` (carga de fecha histórica). Mismo estado: `home_screen.dart:427` «Buscando tasas…» y `rates_screen.dart:260` «Buscando tasas…».
- **Propuesta:** «Buscando **tasas**…».
- **Razón:** decisión v38 B-25 (un mismo estado, una sola etiqueta). Nunca aplicado.

#### ESC-21 · Tour abrevia la fuente: «Banxico y Brasil»
- **Evidencia:** `lib/widgets/app_tour.dart:123-124` — «…APIs públicas (BCV, paralelo, TRM, **Banxico y Brasil**)…». La bienvenida ya usa el nombre completo: `welcome_screen.dart:494-495` «(BCV, paralelo, TRM, Banxico, **Banco Central de Brasil**)».
- **Propuesta:** «…TRM, Banxico y **Banco Central de Brasil**…».
- **Razón:** decisión v38 B-26 (nombres completos en tour Y bienvenida). Nunca aplicado en el tour.

#### ESC-22 · Rótulo «PAGADO (AJUSTADO)» no describe el campo
- **Evidencia:** `lib/features/lista/checkout_modal.dart:596` — `VeEyebrow(child: const Text('PAGADO (AJUSTADO)'))` sobre un input opcional cuyo `semantic` ya es «Monto pagado» (`:607`).
- **Propuesta:** «**MONTO PAGADO (OPCIONAL)**».
- **Razón:** decisión v38 B-23 (decir lo que el campo pide). Nunca aplicado.

#### ESC-23 · La validación del alta de ítem volvió a tener tres redacciones
- **Evidencia:**
  - `lib/features/lista/lista_screen.dart:239` y `:773` — toast «**Nombre y precio válidos (> 0) requeridos**».
  - `lib/features/lista/lista_screen.dart:255` — toast «**Escribe nombre y precio válidos**».
  - `lib/features/lista/item_editor.dart:280` — «**Escribe nombre y precio válidos (> 0)**» (la forma unificada).
- **Propuesta:** una sola: «Escribe nombre y precio válidos (> 0)» en los tres sitios de `lista_screen.dart`.
- **Razón:** decisión v38 B-9 (una forma, no tres). Nunca aplicado en `lista_screen.dart`.

#### ESC-24 · Plurales condicionales restantes
- **Evidencia:**
  - `lib/features/products/products_screen.dart:441-442` — `'$added importados'` → con 1 fila nueva pinta «1 importados».
  - `lib/features/products/products_screen.dart:653` — `'productos guardados'` bajo la cifra del héroe → «1 productos guardados».
  - `lib/features/insights/insights_utils.dart:235` — `'$points días con datos'` → el primer día de uso pinta «1 días con datos».
- **Propuesta:** condicional (`$added ${added == 1 ? 'importado' : 'importados'}` etc.) o helper `plural()`.
- **Razón:** misma clase que B-1/B-13 de v38, aplicada ya en `history_screen.dart:521` y `settings_system.dart:196`; estos tres quedaron fuera. **Nuevo** (no catalogado en v38).

#### ESC-25 · «sólo» con tilde (norma RAE 2010+ y convención del repo)
- **Evidencia:** `server/lista-sync/README.md:34` («…emite `presence`/`typing` **sólo** cuando cambia la firma») y `:40` («**sólo** cambia cómo viajan los bytes»). Todo el resto de la documentación escribe «solo» (README, GUIA, MVP-CRUD, NOMENCLATURA, PROTOCOLO, CHANGELOG).
- **Propuesta:** «solo» en ambos. (Opcional, comentarios no visibles: `server/lista-sync/index.ts:14, 83, 159, 280`.)
- **Razón:** consistencia ortográfica con la norma vigente y con el propio repo. **Nuevo**.

#### ESC-26 · «BCV↔paralelo» sin espacios alrededor de ↔ en prosa
- **Evidencia:** `lib/widgets/app_tour.dart:228` («brecha BCV↔paralelo, inflación personal…»), `README.md:31` («brecha BCV↔paralelo»), `docs/NOTIFICACIONES.md:26` («BCV↔paralelo supera el 15 %»).
- **Propuesta:** «BCV ↔ paralelo» (espacios alrededor de ↔, como en `alerts.dart:197`, `insights_screen.dart:415/433` y `app_widgets.dart:138`).
- **Razón:** regla de puntuación del contrato (espacios alrededor de `· — ↔`) y forma ya fijada por v38 B-19 para el mismo término. **Nuevo** en cuanto a prose/docs (el título de Ajustes está en ESC-10).

#### ESC-27 · Leyenda de categorías: «EUR oficial» en minúscula
- **Evidencia:** `lib/widgets/ui.dart:2732` — `'BCV · TRM · Banxico · Real · EUR oficial'` (CategoryLegend, visible en Bienvenida y Ajustes). El nombre fijado de la fuente es «EUR Oficial» (`currencies.dart:413`, sidebar, hoja de fuentes).
- **Propuesta:** «BCV · TRM · Banxico · Real · EUR **O**ficial».
- **Razón:** un nombre por fuente (v38 B-18); es la única lista donde sale en minúscula. **Nuevo** (variante menor de B-18).

#### ESC-28 · GUIA: la tabla de tipos dice «Pago móvil»
- **Evidencia:** `GUIA_DE_LA_APP.md:47` — fila `| Pago móvil | banco · cédula · teléfono (11) | …`.
- **Propuesta:** `| Pago Móvil | …` (el nombre del tipo en la app; la prosa de `:36` «(pago móvil, transferencia, Zelle)» puede quedarse).
- **Razón:** la tabla nombra tipos de cuenta, que en la app se llaman «Pago Móvil» (enum + chip tras ESC-7). **Nuevo**.

#### ESC-29 · Dos nombres para la misma sección: «Cuentas y cobro» vs «Cuentas y Pago Móvil»
- **Evidencia:** La sección de Ajustes se llama «Cuentas y cobro» (`settings_screen.dart:96`; README:34 y GUIA §4 lo usan), pero `legal_screen.dart:42` dice «**Cuentas y Pago Móvil**: si guardas tus datos de cobro…» y remite a «Ajustes».
- **Propuesta:** «**Cuentas y cobro**: si guardas tus datos de cobro (banco, número de cuenta, cédula y teléfono)…» en Legal. (Nota para el dueño: MVP-CRUD §9 también conserva «Cuentas y Pago Móvil»; unificar el nombre de sección en la fuente de verdad va en la misma dirección.)
- **Razón:** el usuario que busca en Ajustes la sección que Legal promete no encuentra ese título exacto. **Nuevo** (P3: es prosa descriptiva, no un control citado).

---

### Verificado sin problemas

- **«hace instantes»**: intacto en `lib/core/fmt.dart:191` y fijado por `test/fmt_test.dart:66` — **intocable** por decisión del dueño (HALLAZGOS_v37 C-1 / v38 A-8). No se propone cambio.
- **«Cálculo Cashea»**: rebranding v39 COMPLETO en UI y docs (`cachea_sheet.dart:26`, `lista_screen.dart:340`, README:28, GUIA:25/37, CHANGELOG v39); el descargo legal de la hoja («Cashea es una marca de terceros…») está correcto. Identificadores `Cachea*` en código: correcto dejarlos (no visibles).
- **Plurales condicionales ya correctos**: `lista_screen.dart:1437` (persona/personas), `sala_viva.dart:327`, `insights_panels.dart:329` (ítem/ítems), `history_screen.dart:521` (compra guardada/compras guardadas), `settings_system.dart:196` (helper `plural()`), `room_transport.dart:420` (10 personas, número fijo).
- **Placeholder «ABC123»** (v38 B-22): no existe ninguna ocurrencia; los placeholders de cédula/teléfono/cuenta («V12345678», «04141234567», «20 dígitos») cumplen sus propias reglas (5-9, 11, 20 dígitos). Limpio.
- **Nombres de módulos**: tabs del shell (Inicio · Conversor · Lista · Análisis · Más), sidebar, command palette (títulos), Más y rutas — todos consistentes con la fuente de verdad. «Catálogo» solo aparece en prosa/hints («Catálogo y metas de precio», «ya existe en tu catálogo», 'Catálogo · precio' como subtítulo de golpe), permitido por la decisión v38 B-6.
- **«Pago Móvil»** en botón del Conversor, título de hoja, mensaje «Pago Móvil · 1.234,50 Bs», tarjeta «COBRO POR PAGO MÓVIL», palette y Legal: correcto (solo el chip de ESC-7 desentona).
- **Marcas y fuentes**: BCV, Paralelo, TRM, Banxico, Real, USDT/Tether, «EUR Oficial»/«EUR Paralelo» en `currencies.dart` y `convSourceNames` — correctos (salvo ESC-9 y ESC-27).
- **Bienvenida (B-26)**: fuentes con nombre completo OK en `welcome_screen.dart:494-495`.
- **Puntuación `·`**: revisado todo el corpus; separador siempre con espacios (la única secuencia compacta, «QUÉ·CUÁNTO·DÓNDE» en GUIA:37, es un rótulo de diseño deliberado, no se toca).
- **Mayúsculas de secciones (label-caps)**: consistentes en todos los `VeEyebrow`/`labelCaps` (YA EN TU LIBRO · LO BÁSICO · CÓDIGO DE BARRAS · TOPE DE GASTO DEL MES · CUOTAS QUINCENALES · QUÉ TRAE · TU VERSIÓN…).
- **«Full Changelog»** (`actualizaciones_screen.dart:44`): NO es texto de usuario — es el filtro que elimina esa línea de las notas de GitHub. Falso positivo descartado.
- **Ortografía general** (tildes, concordancia, «p. ej.» en comentarios de código, «solo» sin tilde en lib/): limpia en el corpus revisado; los otros idiomas/términos técnicos (outbox, payload, widget, launcher, momentum) son vocabulario técnico aceptado del repo.
- **docs/NOTIFICACIONES.md** (redacción), **docs/NOMENCLATURA_TASAS.md** (redacción), **MVP-CRUD.md**, **CHANGELOG.md**, **strings.xml** (descripciones de widgets idénticas a las de la galería): sin errores de escritura.
- **Bancos VE** (`banks_ve.dart`): nombres oficiales correctos y repetidos idénticos en las tres listas.

---

### Notas de drift documental (fuera del alcance de escritura — para el Goldfish de completitud)

1. `README.md:27` — el Conversor aún ofrece «notas, recientes»; v38 A-7/D-3 los retiró del código y del README (nunca aterrizó). `MVP-CRUD.md §9` también conserva «Notas inline (v29)… notas (5000), recientes 10».
2. `GUIA_DE_LA_APP.md:4` — «Versión descrita: 1.18.0-beta (ronda v33)» y `:89` «380 tests en v32»; la rama está en v39 con 393 tests (commit 7d841b1).
3. `docs/NOMENCLATURA_TASAS.md §5` — aún dice que la hoja muestra «solo las fuentes del plan (`plan.sourceIds`)»; v37/v38 D-6 dicen que muestra TODAS las fuentes directas del par (`_sourcesForPair`).
4. `docs/PROTOCOLO_SALA.md` — documenta código de 6 caracteres, PIN de 4 emojis y «Versión del protocolo: v36»; v39 cambió a 8 caracteres alfanuméricos (A-Z · 0-9) y PIN de 3 o 4 emojis (MVP-CRUD §6).
5. `server/lista-sync/README.md:18-20` — «6 caracteres» de un alfabeto de 32 símbolos y «8 miembros»; la app v39 dice 8 caracteres (A-Z · 0-9) y sala llena a 10 personas (`room_transport.dart:420`).
6. Proceso: el commit `aebfc23` («parte 1/8») anuncia en su mensaje 28 cambios de texto que su diff no contiene, y las partes 2-8 no existen (ver nota inicial). Recomendar al Elephant auditar qué más de lo «aplicado» en v38 quedó solo en el mensaje del commit.

---

*Goldfish B · Escritura es-VE · 2026-12-04 · 29 hallazgos (4 P1 · 6 P2 · 19 P3) · Solo lectura, sin cambios en el árbol.*

---

## C · Visual y accesibilidad (Goldfish design-critic)

**Fecha:** 2026-12-04 · **Rama:** `v1.1.0-dp4-paridad` (HEAD 7d841b1, visible 39)
**Alcance:** revisión READ-ONLY de tells de AI-slop (flutter-unslop/unbland/anti-slop-design), accesibilidad WCAG 2.1 AA + estándar del producto (§8/§9: targets 44, 4 tamaños tipográficos, zinc plano, hairlines, sin sombras, sin gradientes) y coherencia del sistema de diseño.
**Pantallas/componentes auditados:** `room/{sala_viva, room_screen, code_cells, pin_emoji, join_sheet, room_sheet}.dart` · `lista/{lista_screen, item_editor, checkout_modal, cachea_sheet}.dart` · `home/home_screen.dart` · `more/more_screen.dart` · `settings/settings_screen.dart` (+parts) · `legal/legal_screen.dart` · `widgets/ve/{compose, controls, charts, ve}.dart` · `widgets/ui.dart` · `core/{theme, ve_theme}.dart`.
**Método:** lectura de código (sin flutter instalado; sin píxeles → hallazgos `code`), contrastes calculados con luminancia relativa WCAG (python3, valores hex literales de `theme.dart`/`ve_theme.dart`).

---

### Hallazgos P1 (violación de accesibilidad)

#### VIS-1 · P1 — Toast unificado: icono info y texto de acción INVISIBLES (1.00:1) en ambos temas
- **Evidencia:** `lib/widgets/ui.dart:2282-2292`:
  ```dart
  final bool inv = Theme.of(context).brightness == Brightness.light;
  final Color infoInk = inv ? VeColors.primaryDark : VeColors.primaryLight;
  ...
  final Color toastBg  = inv ? VeColors.fgDark : VeColors.fgLight;
  ```
  En claro: `infoInk` = `primaryDark` = `fgDark` = `#F4F4F5` y `toastBg` = `fgDark` = `#F4F4F5` → **el icono `ToastKind.info` (el default) y el `TextButton` de acción (`foregroundColor: infoInk`, ui.dart:2320-2328) se pintan EXACTAMENTE del color del fondo: 1.00:1**. En oscuro: `infoInk` = `primaryLight` = `#09090B` sobre `toastBg` = `fgLight` = `#09090B` → también 1.00:1. Trampa de nombres: `fgDark` significa "fg del tema oscuro" (color claro), no "fg oscuro".
- **Impacto real:** `checkout_modal.dart:58-64` muestra el toast «Compra guardada en el historial» con acción **«Ver historial» invisible** en ambos modos. Todo toast `info` (default) lleva un icono muerto + hueco de 17 px.
- **Además (misma función):** iconos semánticos bajo 3:1 en claro (ok `#3ECF9A` 1.80:1 · warn `#F0A560` 1.86:1 · error `#F0705F` 2.66:1 sobre `#F4F4F5`; ui.dart:2287-2289, 2304) y **superficie del toast indistinguible del papel**: `#F4F4F5` flotando sobre página `#FAFAFA` (1.05:1) en claro y `#09090B` sobre `#08080A` (1.01:1) en oscuro, con `elevation: 0` (ui.dart:2299) — el `snackBarTheme` del tema (`backgroundColor: fg`, tinta invertida real, theme.dart:519-528) queda anulado por este override. El comentario («superficie de tinta invertida: en claro es tinta oscura») describe lo contrario de lo que el código pinta.
- **Fix:** en claro usar `toastBg = VeColors.fgLight` / `toastFg = VeColors.bgLight` (y espejo en oscuro); `infoInk` debe ser la tinta de TEXTO del toast (p. ej. `toastFg`), no `primaryDark/Light`.

#### VIS-2 · P1 — QR de la Sala Viva ilegible en modo oscuro (1.17:1)
- **Evidencia:** `lib/features/room/sala_viva.dart:344-363`: el QR vive en un tile `color: scheme.muted` y `QrImageView(... backgroundColor: Colors.transparent)` **sin `eyeStyle`/`dataModuleStyle`** → módulos con el default del paquete (qr_flutter 4.1.0, pubspec.lock:1023-1029): **negro**. En oscuro `mutedDark = #17171B` → negro sobre `#17171B` = **1.17:1**: el QR no se distingue ni se escanea (paridad dark rota justo en el elemento que comparte la sala). En claro funciona (19.11:1 sobre `#F4F4F5`).
- **Fix:** `eyeStyle`/`dataModuleStyle` con `scheme.foreground` por brillo, o tile de superficie fija clara en ambos modos.

#### VIS-3 · P1 — VeCheckbox: objetivo táctil de 18×18 en la acción principal de la Lista
- **Evidencia:** `lib/widgets/ve/controls.dart:747-769`: `Material(shape: CircleBorder, child: InkWell(child: SizedBox(width: 18, height: 18)))` — el hit-test del InkWell es la caja de 18×18, sin envoltorio de golpe. Uso: `lista_screen.dart:1032-1036` (marcar ítem del carrito). El estándar del producto fija botones sueltos a 44 y hasta los steppers de fila a 36 (MVP-CRUD §9 v23.3); `VeIconBtn`/`VeChip`/`_VeSheetCloseBtn` sí tienen caja ≥44 (v23.3 P1-1) — el checkbox no la recibió.
- **Fix:** envolver en `SizedBox(44×44, child: Center(...))` con `GestureDetector` opaco, el patrón de `VeIconBtn` (controls.dart:422-438).

#### VIS-4 · P1 — VeToggle: objetivo táctil de 32×18, único control de su fila
- **Evidencia:** `lib/widgets/ve/controls.dart:685-691`: `GestureDetector` directo sobre `AnimatedContainer(width: 32, height: 18)`. Callers donde el switch es la ÚNICA cosa tocable de la fila (la fila no es tappable): `settings_screen.dart:372`, `room_screen.dart:859` (`_ToggleRow`), `checkout_modal.dart:561-566` («Varias tiendas») y `checkout_modal.dart:1066-1071` («Propina incluida»). 18 dp de alto < 44 del producto y < 24 de WCAG 2.2 AA (2.5.8).
- **Fix:** caja de golpe ≥44 (44×44 con el toggle centrado) y/o hacer toda la fila tappable como `_ToggleRow` ya anuncia en `Semantics`.

#### VIS-5 · P1 — CodeCells: indicador de foco invisible en ambos temas (1.14:1 / 1.15:1)
- **Evidencia:** `lib/features/room/code_cells.dart:143-153`: la celda activa con foco pinta `border: Border.all(color: scheme.accent)` y fondo `scheme.accent.withValues(alpha: 0.10)`. `accent` no es un acento saturado: es `--hover` (`accentLight #F0F0F1` / `accentDark #1D1D22`, ve_theme.dart:89/112). Sobre tarjeta `#FFFFFF`: borde **1.14:1**; sobre `#0E0E11`: **1.15:1**; el relleno activo (`#FEFEFE` efectivo) contra la celda vecina `muted #F4F4F5` es **1.09:1**. Las 8 celdas vacías se ven idénticas: el usuario no sabe dónde caerá el próximo carácter (WCAG 2.4.7 Focus Visible, AA). El propio `VeInput` lo hace bien: `focusedBorder: primary, width: 2` (controls.dart:1109-1111).
- **Fix:** borde del activo = `scheme.primary` (o `scheme.ring`) a 2 px, como el input subrayado del sistema.

#### VIS-6 · P1 — Botón danger: texto a 4.13:1 en modo claro
- **Evidencia:** `lib/widgets/ve/controls.dart:117-122`: variante danger = texto `ink.neg` (`#D33A2C`) sobre `ink.negBg` (`negBgLight #FCEBE9`, theme.dart:118) → **4.13:1** (texto 13.5 w600, no es "large text": AA exige 4.5). En oscuro pasa (5.89:1). Controles afectados: «Salir de la sala»/«Cerrar sala» (`sala_viva.dart:238-245`), «Expulsar de la sala» (`sala_viva.dart:728-757`).
- **Fix:** en claro usar `SourceCategory.textInk`-style oscurecido (el patrón ya existe: `lerp(black, neg, 0.85)` da `#B33125` = 5.95:1 sobre papel) o un `negBg` un tono más claro.

#### VIS-7 · P1 — Teclado de PIN de emojis: teclas de ~33-37 dp de alto (< 44)
- **Evidencia:** `lib/features/room/pin_emoji.dart:213-241` y `316-341`: `GridView.count(crossAxisCount: 6, childAspectRatio: 1.35, spacing 6)`. En un cuerpo de hoja de 360 dp (328 útiles): ancho ≈ 49.7 → alto ≈ 36.8 dp; dentro del panel ÚNETE del lobby (296 útiles): ancho ≈ 44.3 → alto ≈ **32.8 dp**. El propio doc lo asume («rejilla de 6 columnas con teclas de 36 px», pin_emoji.dart:163). Es la ÚNICA vía de entrada del PIN (v39): control principal bajo el piso de 44 del producto.
- **Fix:** `childAspectRatio: 1` con las mismas 6 columnas (teclas ≈ 49×49 en hoja) o pasar a 4 columnas × 3 filas de ≥44.

---

### Hallazgos P2 (desviación real del sistema/accesibilidad secundaria)

#### VIS-8 · P2 — VeBtn sm = 36 dp sin caja de golpe ≥44 (46 sitios)
- **Evidencia:** `controls.dart:86` (`VeBtnSize.sm => (36, …)`) y `_VeRawButton` mide EXACTO su altura («el control mide exactamente `height`», controls.dart:167) — sin envoltorio. `rg "size: VeBtnSize.sm" lib/features` = **46 sitios** («Cancelar», «Borrar», «Escuchar», «Cambiar», «Ver análisis»…). El estándar v23.3 dice «botones sueltos 44 (visual 32)»: `VeIconBtn`/`VeChip` cumplieron esa orden con envoltorio; `VeBtn.sm` no.
- **Fix:** envolver el botón sm en la caja de golpe 44 (patrón VeIconBtn) o subir sm a 44 visual en hojas.

#### VIS-9 · P2 — Placeholders por debajo de AA: 2.56:1 claro · 2.92:1 oscuro
- **Evidencia:** `VeInput` usa `faint` para hints (`controls.dart:1063, 1092-1096`) y `VeSelect` para su placeholder (`controls.dart:1214`); `faintLight #A1A1AA` sobre `#FFFFFF` = **2.56:1**, `faintDark #5C5C66` sobre `#0E0E11` = **2.92:1**. El hint del tema (`mutedFg@0.75`, theme.dart:453-456) queda en 3.01:1. Los placeholders aquí son instrucciones reales de entrada («Tu nombre en la sala», «Buscar sala por nombre o código») → 1.4.3 aplica.
- **Fix:** subir `faint` un escalón (p. ej. zinc-400 `#A1A1AA`→`#71717A` ya usado por mutedFg pasa 4.83:1) o pintar el placeholder con `mutedForeground`.

#### VIS-10 · P2 — Ajustes: tile de icono con GRADIENTE decorativo (único del app fuera de las excepciones documentadas)
- **Evidencia:** `settings_screen.dart:265-281`: cada sección lleva un tile 36×36 con `LinearGradient(topLeft→bottomRight, primary 12%→4%)` + icono — gradiente diagonal "premium" + tell R13 (icono en tile tintado abriendo cada tarjeta). §8 dice «sin gradientes»; los otros gradientes del repo son difuminados semánticos del tipo de tasa ordenados por el dueño (v34/v36, `converter_screen.dart:1124-1131`, `lista_screen.dart:920-928`, `rate_sheet.dart:94`), relleno data-ink de gráficos (`charts.dart:667`) y placeholder 4:3 de tickets (`tickets_screen.dart:346`). Ningún otro tile de icono del app usa gradiente (`more_screen.dart:151-157` y `home_screen.dart:543-551` usan muted plano).
- **Fix:** fill `muted` plano (como Más/Inicio) conservando el icono en `primary`.

#### VIS-11 · P2 — Legal sigue fuera del sistema y HALLAZGOS v38 §C-5 dice lo contrario (drift)
- **Evidencia:** `legal_screen.dart:15-16` usa `AppBar` Material y `Card` en 21/63/95 — con el `cardTheme` v25 (Card invisible, theme.dart:386-394) el resultado es texto suelto sin jerarquía sobre cabecera Material: exactamente el estado «única pantalla fuera del sistema» que `HALLAZGOS_v38.md:169-174` (C-5) afirma haber resuelto con `PushScreen` + secciones delineadas. El archivo no fue tocado desde v36 (git: c8e856a). Documento promete, código no cumple.
- **Fix:** aplicar C-5 de verdad (PushScreen + superficie/hairline/radio 12) o corregir HALLAZGOS.

#### VIS-12 · P2 — Escala tipográfica: 13 tamaños fuera de los 4 canónicos
- **Evidencia:** el contrato dice «La app usa EXACTAMENTE 4 tamaños… Ningún otro tamaño existe en `lib/`» (`theme.dart:17-32`). Inventario real (`rg fontSize`): **11.5**×4 (`lista_screen.dart:1225`, `insights_screen.dart:223`, `products_screen.dart:655`, `join_sheet.dart:181`), **10.5** (`products_screen.dart:721`), **15** (`lista_screen.dart:1214`), **19** (`code_cells.dart:160`), **20** (`sala_viva.dart:296` — además en Inter para un título display; el display del sistema es SpaceGrotesk), **26**×2 (`sala_viva.dart:381` y `:433`), **28** (`ui.dart:2042`), y **`labelCaps(12)`**×2 (`room_screen.dart:260-261`, `559-560`). Incluye dos drifts doc↔código: el doc del keypad dice «cifras… 30» y pinta 28 (ui.dart:2042 vs 1977-1979); MVP-CRUD §6/C-6 habla de «código mono 30 px» y Sala Viva pinta 26.
- **Fix:** mapear cada caso al canónico más cercano (19→17, 20→17/30, 26/28→30, 15→13.5, 11.5/10.5→11, labelCaps(12)→11) o documentar las excepciones firmadas (código mono del QR) en el propio `VeType`.

#### VIS-13 · P2 — Estados de reposo de VeCheckbox/VeToggle bajo 3:1 (contraste no-texto)
- **Evidencia:** sin marcar, el checkbox es `lineStrong` `#D4D4D8` sobre card `#FFFFFF` = **1.48:1** (claro) / `#34343B` sobre `#0E0E11` = **1.56:1** (oscuro) (controls.dart:748); la pista del toggle en reposo pinta el mismo `lineStrong` (controls.dart:693) y la pulgada `background #FAFAFA` sobre pista es **1.42:1**. WCAG 1.4.11 pide 3:1 para identificar el componente y su estado; el estado "off" es prácticamente invisible como forma.
- **Fix:** pista/casilla de reposo con `border` token (1.32:1→ tampoco) — mejor un tono más decidido (p. ej. `mutedFg` al 40-50% o línea 2 px `lineStrong` con borde interior).

#### VIS-14 · P2 — Ítems marcados: total a 2.27:1 y nombre a 3.01:1
- **Evidencia:** `lista_screen.dart:1063-1068` (nombre tachado `mutedFg@0.75` = `#94949B` sobre blanco = 3.01:1) y `1096-1098` (total «no se tacha, solo se atenúa» a `mutedFg@0.6` = `#AAAAAF` = **2.31:1**; sobre la fila `muted@0.5`, 2.27:1). El monto es información («dato útil aunque el ítem ya esté comprado», comentario v20 — atenuación ordenada por el dueño: se reporta, la decisión de ajustarla es del dueño).
- **Fix:** atenuar a `mutedFg` pleno (4.83:1) el total marcado; el tachado ya comunica el estado.

---

### Hallazgos P3 (pulido)

#### VIS-15 · P3 — Error de PIN pinta de rojo las CELDAS DEL CÓDIGO
- **Evidencia:** `room_screen.dart:287-293` y `join_sheet.dart:187-193`: `CodeCells(error: _pinError)` — cuando falla el PIN, las 8 celdas del código (que era CORRECTO: la sala respondió pidiendo PIN) se bordean de neg. La señal de error cae en el control equivocado. Fix: reservar `error` para fallos de código y marcar el `PinEmojiPad` (que ya tiene su tonal neg).

#### VIS-16 · P3 — Púrpura Zelle hardcodeado en pantalla
- **Evidencia:** `cuentas_pago_movil.dart:528`: `Color(0xFF6D1EDB)` crudo (marca de terceros, documentado en comentario). F3: color de terceros = token con nombre (`kZelleBrand`), nunca `Color(0x…)` en pantalla. Fix: mover a constante en `banks_ve.dart` junto al catálogo.

#### VIS-17 · P3 — CurrencyTag «BRL» a 4.42:1 en claro
- **Evidencia:** `ui.dart:2351-2358`: `sem.brl #12873C` sobre `#FAFAFA` = 4.42:1 (etiqueta 11 px w800, AA pide 4.5; falla por 0.08). El patrón `textInk` (oscurecer 15% en claro) ya existe para las tintas de tasas. Fix: aplicarlo a BRL en CurrencyTag.

#### VIS-18 · P3 — cachea_sheet: el «rescate C-4» de v38 no está en el código + radio 14 huérfano
- **Evidencia:** `HALLAZGOS_v38.md:161-167` (C-4) describe tiles «Inicial + Cuota i» en grid 3-col con caption 11/cifra 13.5; `cachea_sheet.dart:160-247` muestra un resumen de dos columnas en contenedor `radius 14` (único radio 14 del app; la piel de tarjetas v34 es 16, hojas 20, controles 8/10). Fix: o volver a pintar los tiles de C-4 o corregir HALLAZGOS; el contenedor al radio 16 de la familia.

#### VIS-19 · P3 — MVP-CRUD §9 dice hojas «radio 14»; el código usa 20
- **Evidencia:** `MVP-CRUD.md:178-183` («showVeSheet/showVeHalfSheet — radio 14, asa, cabecera 48») vs `compose.dart:578, 714-716` y `theme.dart:577-583` (radio 20). Por §1 el MD manda: o se evoluciona el §9 con la orden del dueño de v25 o el código vuelve a 14. Hoy es drift silencioso.

---

### Tabla de contrastes calculados (WCAG 2.1 · luminancia relativa)

| Par (uso) | Claro | Ratio | AA 4.5 | Oscuro | Ratio | AA 4.5 |
|---|---|---|---|---|---|---|
| fg / bg (texto principal) | #09090B/#FAFAFA | 19.06 | ✅ | #F4F4F5/#08080A | 18.21 | ✅ |
| fg / card | #09090B/#FFFFFF | 19.90 | ✅ | #F4F4F5/#0E0E11 | 17.53 | ✅ |
| mutedFg / bg (secundario 11px) | #71717A/#FAFAFA | 4.63 | ✅ | #8B8B95/#08080A | 5.93 | ✅ |
| mutedFg / card | #71717A/#FFFFFF | 4.83 | ✅ | #8B8B95/#0E0E11 | 5.71 | ✅ |
| fg / muted (chip/tecla tonal) | #09090B/#F4F4F5 | 18.10 | ✅ | #F4F4F5/#17171B | 16.26 | ✅ |
| onPrimary / primary (botón) | #FFFFFF/#09090B | 19.90 | ✅ | #08080A/#F4F4F5 | 18.21 | ✅ |
| faint / card (placeholder) | #A1A1AA/#FFFFFF | **2.56** | ❌ | #5C5C66/#0E0E11 | **2.92** | ❌ |
| hint tema (mutedFg@0.75)/card | #94949B/#FFFFFF | **3.01** | ❌ | — | — | — |
| pos / card | #0E7A57/#FFFFFF | 5.33 | ✅ | #3ECF9A/#0E0E11 | 9.73 | ✅ |
| neg / card | #D33A2C/#FFFFFF | 4.76 | ✅ | #F0705F/#0E0E11 | 6.60 | ✅ |
| warn / card | #B45309/#FFFFFF | 5.02 | ✅ | #F0A560/#0E0E11 | 9.41 | ✅ |
| manual / card | #5B4BC4/#FFFFFF | 6.46 | ✅ | #9D90F2/#0E0E11 | 7.07 | ✅ |
| usdt / card | #17805F/#FFFFFF | 4.90 | ✅ | #3FCB9C/#0E0E11 | 9.39 | ✅ |
| brl / bg (CurrencyTag 11px) | #12873C/#FAFAFA | **4.42** | ❌ | #5FCD84/#08080A | 10.06 | ✅ |
| textInk(pos/neg/warn/manual) / bg | #0C684A/#B33125/#994708/#4D40A7 | 6.50/5.95/6.17/7.72 | ✅ | (sin cambio) | ≥6 | ✅ |
| pos / posBg (badge) | #0E7A57/#E6F4EE | 4.71 | ✅ | #3ECF9A/#0F2A21 | 7.72 | ✅ |
| **neg / negBg (botón danger)** | #D33A2C/#FCEBE9 | **4.13** | ❌ | #F0705F/#2D1411 | 5.89 | ✅ |
| warn / warnBg (badge) | #B45309/#FDF1E1 | 4.51 | ✅ | #F0A560/#2B1E0F | 7.92 | ✅ |
| manual / infoBg (badge) | #5B4BC4/#EEEBFB | 5.51 | ✅ | #9D90F2/#1C1840 | 6.14 | ✅ |
| **Toast texto / fondo** | #09090B/#F4F4F5 | 18.10 | ✅ | #F4F4F5/#09090B | 18.10 | ✅ |
| **Toast icono info / fondo** | #F4F4F5/#F4F4F5 | **1.00** | ❌ | #09090B/#09090B | **1.00** | ❌ |
| **Toast acción / fondo** | #F4F4F5/#F4F4F5 | **1.00** | ❌ | #09090B/#09090B | **1.00** | ❌ |
| Toast icono ok / fondo | #3ECF9A/#F4F4F5 | **1.80** | ❌(3:1) | #0E7A57/#09090B | 3.73 | ⚠️(3:1 ok) |
| Toast icono warn / fondo | #F0A560/#F4F4F5 | **1.86** | ❌(3:1) | #B45309/#09090B | 3.96 | ⚠️(3:1 ok) |
| Toast icono error / fondo | #F0705F/#F4F4F5 | **2.66** | ❌(3:1) | #D33A2C/#09090B | 4.18 | ⚠️(3:1 ok) |
| **Toast fondo vs página** | #F4F4F5/#FAFAFA | **1.05** | ❌ | #09090B/#08080A | **1.01** | ❌ |
| **QR negro / tile muted** | #000000/#F4F4F5 | 19.11 | ✅(3:1) | #000000/#17171B | **1.17** | ❌(3:1) |
| **CodeCells borde activo / card** | #F0F0F1/#FFFFFF | **1.14** | ❌(3:1) | #1D1D22/#0E0E11 | **1.15** | ❌(3:1) |
| Checkbox/track reposo / card | #D4D4D8/#FFFFFF | **1.48** | ❌(3:1) | #34343B/#0E0E11 | **1.56** | ❌(3:1) |
| Pulgada toggle / pista reposo | #FAFAFA/#D4D4D8 | **1.42** | ❌(3:1) | — | — | — |
| Total ítem marcado / fila | #AAAAAF/#FFFFFF | **2.31** | ❌ | — | — | — |
| Icono neg@0.7 / card (sala_viva:762) | #E0756B/#FFFFFF | 3.03 | ✅(3:1) | #AC5348/#0E0E11 | 3.75 | ✅(3:1) |
| Borde error CodeCells / bg | #D33A2C/#FAFAFA | 4.56 | ✅(3:1) | — | — | — |

(⚠️ = pasa el umbral 3:1 de iconos/gráficos pero no el 4.5 de texto; los iconos del toast en oscuro cumplen 3:1, en claro no.)

---

### Verificado sin problemas

- **Cero sombras y cero blur:** `rg BoxShadow|BackdropFilter` en `lib/` = 0 resultados. El sistema plano se cumple de verdad (los tokens `shadowLight/Dark` de theme.dart:74-80 son residuales, nadie los usa).
- **Sin gradientes decorativos de plantilla:** los únicos LinearGradient son el difuminado semántico del selector de tasa (orden del dueño v34/v36, tinta del tipo 12-16%→1-2%), el relleno data-ink bajo curvas (charts.dart:667), el placeholder 4:3 zinc de tickets y el tile de Ajustes (VIS-10). Nada de morado-azul, nada de menta, nada de auroras.
- **Emoji solo como contenido:** los emojis del PIN son la mecánica del dueño (v19.8/v39), nunca iconos de chrome. Iconografía Lucide/Inter consistente en todo el alcance.
- **Copy es-VE concreto, sin placeholders «Lorem/Test»**; plurales condicionales correctos en los flujos auditados.
- **Semantics muy bien cableado:** `VeIconBtn` (label+tooltip+Semantics button), `VeChip` (Semantics button), `VeSegmented` (selected), `VeKeypad` (label por tecla, incl. long-press ⌫), los 3 gráficos `ve/charts` (label resumido), `Paginator` (liveRegion), `ReadWindow`, `CodeCells` (textField+label), `MoneyField`/`VeInput`/`VeSelect` (semantic), `RateBadge` (button+selected). Sin iconos-botón mudos en el alcance.
- **Cajas de golpe ≥44** correctamente implementadas en `VeIconBtn` (36 visual/44 golpe), `VeChip` (28/44) y ✕ de hojas (32/44) — el patrón v23.3 existe; faltaron VeToggle, VeCheckbox y VeBtn.sm (VIS-3/4/8).
- **Sin clamps de textScale:** `rg textScaleFactor|maxScaleFactor|TextScaler.noScaling` = 0. El patrón de desbordes es FittedBox scaleDown + maxLines/ellipsis por línea (§8).
- **Paridad dark de tokens 1:1** (VeScheme light/dark espejados; VeInk viaja en el tema) — salvo el QR (VIS-2) y los pares toast/faint ya listados.
- **Tarjetas delineadas v34 consistentes** (superficie + border 100% + radio 16) en Home, Ajustes, Lista (captura y tope) y los paneles v39 de Sala: un solo lenguaje de caja, sin cajas anidadas (F10 limpio en el alcance).
- **Hairlines 65%** en divisores de filas/grupos y cabeceras; `RuleDouble` respeta filete fuerte/débil.
- **Estados de UI completos:** `VeEmpty`/`EmptyState`/`LoadingState`/`ErrorState`/`OfflineState`/`SkeletonPaper` presentes y usados; Sala Viva cubre «sin sala», «conectando», «conexión caída» y visualizador; el lobby cubre escuchando/vacío/sin resultados.
- **Tinta semántica de dinero AA en papel** en ambos brillos (tabla superior), y el dispositivo `textInk` resuelve el caso claro de los nombres de tasa (≥5.95:1).
- **Radios:** familia coherente 8 (controles) · 10 (tarjetas Ve) · 12 (tiles QR/listas) · 16 (tarjetas delineadas) · 20 (hojas) — única excepción cachea 14 (VIS-18).
- **Tipografías:** Inter cuerpo / SpaceGrotesk display tabular / JetBrainsMono solo para códigos y kbd — sin mono-disfraz en labels (R10 limpio).

### Resumen por severidad

| Severidad | N | Hallazgos |
|---|---|---|
| **P1** | 7 | VIS-1 toast (icono info/acción invisibles 1.00:1) · VIS-2 QR ilegible en oscuro 1.17:1 · VIS-3 checkbox 18×18 · VIS-4 toggle 32×18 · VIS-5 foco de CodeCells invisible 1.14:1 · VIS-6 danger 4.13:1 · VIS-7 teclas PIN ~33-37 dp |
| **P2** | 7 | VIS-8 VeBtn sm 36 sin golpe (46 sitios) · VIS-9 placeholders 2.56:1 · VIS-10 gradiente en tiles de Ajustes · VIS-11 Legal fuera de sistema + drift HALLAZGOS C-5 · VIS-12 13 tamaños fuera de escala · VIS-13 reposo checkbox/toggle <3:1 · VIS-14 ítem marcado 2.27:1 |
| **P3** | 5 | VIS-15 error de PIN en celdas de código · VIS-16 púrpura Zelle sin token · VIS-17 BRL 4.42:1 · VIS-18 cachea C-4 drift + radio 14 · VIS-19 hojas radio 14 (doc) vs 20 (código) |

**Nota de método:** sin SDK de Flutter ni píxeles en el sandbox, todos los hallazgos son `code` (estáticos, con línea y cálculo). El tamaño real de teclas/objetivos se derivó de la geometría declarada (GridView/sheet paddings) a 360 dp. Ningún rediseño propuesto: la dirección (zinc plano, hairlines, HOJA) manda; los fixes sugeridos son quirúrgicos y dentro del sistema.

---

## D · Zoom-out y drift documental (Goldfish zoom-out)

**Fecha:** 2026-12-04 · **Rama:** `v1.1.0-dp4-paridad` · **Versión declarada:** 1.18.0-beta+62 · visible 39 · ronda v39 recién cerrada.
**Alcance:** drift de versión (pubspec ↔ version.dart ↔ CHANGELOG), muestreo adversarial doc↔código (README, GUIA, docs/, MVP-CRUD, server), bitácora de 3 niveles, contrato de skills, CI y completitud v39. Read-only; verificado con grep/git/python (sin flutter/dart).

**Resumen ejecutivo:** la ronda v39 está completa y bien registrada (las 9 promesas muestreadas existen en código), pero el repo arrastra una **ronda v38 fantasma**: HALLAZGOS_v38.md y el mensaje del commit `aebfc23` declaran ~40 correcciones aplicadas de las cuales solo ~5 aterrizaron, incluida la corrección del drift de versión y el paso 4/4 del gate que debía evitar que volviera a morder. Además, el servidor `lista-sync` que se envía en el repo habla un dialecto distinto al del modo Servidor de la app: desplegarlo tal cual rompe el 4.º transporte.

---

### P0 — Contradicciones que rompen el contrato del repo

#### ZOO-1 · Drift de versión triple, justo el que la ronda v38 decía haber corregido y blindado

- **Evidencia:**
  - `pubspec.yaml:5` — cabecera: `# 1.18.0-beta+59 · v36 — F1..F12 del dueño…` (describe v36).
  - `pubspec.yaml:14` — `version: 1.18.0-beta+62`.
  - `lib/core/version.dart:14` — `const String kAppVersionVisible = '38';` (y `:9` el comentario aún dice «ronda v34»).
  - `CHANGELOG.md:43` — «Versión 1.18.0-beta+62 · visible 39» (fórmula del contrato: 62 − 23 = 39).
  - `scripts/quality_gate.sh:11-30` — el gate tiene **3 pasos** (pub get · analyze · test + auditoría); el «paso 4/4 · drift de versión» prometido en `HALLAZGOS_v38.md:214-216` (D-10) no existe.
  - Historial: ningún commit toca `pubspec.yaml` entre `95d3abe` (v37, beta+61) y `7d841b1` (v39, bump a 62); `lib/core/version.dart` no se toca desde `95d3abe`. Las correcciones D-1/D-2 de HALLAZGOS_v38 (`:192-195`) nunca se commitearon.
- **Efecto:** la versión que el usuario ve (Ajustes → Acerca de, constancias PNG/PDF, totales compartidos) dice **38** mientras el changelog y la build dicen **39**; la cabecera del pubspec cuenta una historia de hace tres rondas. El mismo error que «mordió dos veces» quedó sin la trampa que se declaró instalada.
- **Fix propuesto:** bump `kAppVersionVisible` a `'39'` + comentario v39; cabecera del pubspec a `1.18.0-beta+62 · v39`; añadir a `quality_gate.sh` el paso 4/4 real (cabecera ↔ `version:` ↔ visible = build − 23, exit 1 si no cuadra). Un solo commit.

#### ZOO-2 · La ronda v38 es fantasma: el registro declara ~40 correcciones que no están en el código

- **Evidencia (documento ↔ código, muestra):**
  - `HALLAZGOS_v38.md:128` (B-23: «PAGADO (AJUSTADO)» → «MONTO PAGADO (OPCIONAL)») vs `lib/features/lista/checkout_modal.dart:596` — `'PAGADO (AJUSTADO)'` sigue intacto.
  - `HALLAZGOS_v38.md:97-98` (B-2: Tickets cita controles reales) vs `lib/features/tickets/tickets_screen.dart:278` — sigue «(Checkout · Añadir foto)».
  - `HALLAZGOS_v38.md:124-125` (B-25: «Buscando tasas…») vs `lib/features/converter/converter_screen.dart:802` — sigue «Buscando tasa…».
  - `HALLAZGOS_v38.md:120-121` (B-21: «Leídos») vs `lib/features/shell/notifs_center.dart:61` — sigue «Leídas»; y B-18 vs `lib/features/shell/main_shell.dart:65` — sigue «Euro Oficial».
  - `HALLAZGOS_v38.md:114` (B-11: «p. ej.» en placeholders) vs solo queda en comentarios (`lib/features/rates/rates_screen.dart:452`).
  - `HALLAZGOS_v38.md:104-105` (B-4/B-5: «Agregar» y «lista» no «carrito») vs `lib/features/settings/settings_screen.dart:607` («Añadir»), `lib/features/lista/lista_screen.dart:1188` («En carrito:»).
  - `HALLAZGOS_v38.md:60-62` (A-6: chip «Completo» (6) en Ajustes) vs `lib/features/settings/settings_screen.dart:396` — `const [2, 3, 4]`, sin «Completo».
  - `HALLAZGOS_v38.md:37-41` (A-3: guardia mounted tras IO) vs `lib/features/lista/checkout_modal.dart:284-285` — `await saveTicketFile(...)` seguido de `setState` sin guardia (el archivo no se toca desde v28).
  - `HALLAZGOS_v38.md:63-73` (A-7: código muerto fuera) vs `lib/data/store.dart:981` (`pushRecentConversion`) y `:1030` (`readConversionNotes`) siguen vivos (solo cayó la parte de `currencies.dart`).
  - `HALLAZGOS_v38.md:143-147,149-153,154-167` (C-1/C-2/C-4: píldora de versión, divisores KPI, tiles de cuotas) vs `lib/features/more/more_screen.dart:90` (texto suelto `ValoraVE $kAppVersionVisible`), `KpiRow` sin divisores en `insights_panels.dart`, `lib/features/lista/cachea_sheet.dart:203` («$_quotas cuotas de», sin tiles).
  - `HALLAZGOS_v38.md:222-226` («Verificación: … quality_gate.sh VERDE (con el nuevo paso de drift)») vs `scripts/quality_gate.sh` (3 pasos) — la verificación declarada es falsa.
  - Commit `aebfc23` («parte 1/8», mensaje con los 28 hallazgos B): el diff real toca **2 archivos** (`currencies.dart` −28, `cachea.dart` 2±). Las partes 2–8 nunca llegaron: la ronda v39 arrancó encima (`e9f0a84`, 4 h después).
- **Sí aterrizaron (verificado):** A-1 SSE (`lib/data/board.dart:651` `normalizeSsePayload`), A-2 héroe (`home_screen.dart:210`), A-4 código (`notifications.dart:65`), A-5 deep link (`app_router.dart:71`), A-7 parcial (`currencies.dart`: `edgeName`/`quickAmounts` fuera). El rebranding Cashea (B-8) llegó después por v39 con otro nombre («Cálculo Cashea», `lista_screen.dart:340`).
- **Efecto:** el registro histórico del repo (HALLAZGOS + mensajes de commit) no se puede usar como fuente de verdad: promete correcciones de UX/escritura y blinda que no existen. Los bugs P1/P2 de escritura de v38 siguen vivos en la app.
- **Fix propuesto:** decisión del dueño: (a) reaplicar de verdad la tanda v38 (los hallazgos siguen siendo válidos como spec), o (b) reabrir HALLAZGOS_v38.md marcando qué cayó y qué no («parte 1/8 aplicada; 2–8 pendientes»). En cualquier caso, prohibir mensajes de commit que describan diffs que no contienen.

#### ZOO-3 · El servidor lista-sync del repo es incompatible con el modo Servidor de la app

- **Evidencia:**
  - App: `lib/room/room_transport.dart:583-590` (contrato del relay: todo el protocolo en-sala viaja como `room_event`/`room_event_to`), `:726` (`emit('room_event', …)`), `:735` (`room_event_to`); `lib/room/room_controller.dart:398` (join exige handshake `hello` → `welcome` con timeout de 10 s); `:103-107` (`RoomMode.servidor => ServerLink`).
  - Servidor: `server/lista-sync/index.ts:304-480` — handlers: `create_room`, `join_room`, `typing`, `item_add`, `item_update`, `item_remove`, `list_clear`, `list_replace`, `leave_room`, `presence_ping`, `disconnect`. **No existe ningún handler `room_event`/`room_event_to`** (grep: 0 resultados).
  - Docs: `README.md:37-38` — «un servidor socket.io que tú decides (viene en `server/lista-sync/`, listo para desplegar con Bun o Node)»; `MVP-CRUD.md` §4.10 — «el MISMO protocolo lista-sync sobre cuatro transportes».
- **Efecto:** quien despliegue el servidor del repo y apunte la app a él obtiene un join que muere en el `hello`: el servidor ignora `room_event`, el anfitrión nunca recibe el saludo, nadie responde `welcome` y a los 10 s falla con «El anfitrión no respondió (¿código correcto?)». El 4.º transporte prometido por README/§4.10 no funciona con el artefacto que el propio repo distribuye (la guía dentro de la app, `room_screen.dart:1365-1371`, enseña un server.js *relay* distinto al que se envía).
- **Fix propuesto:** elegir uno: (a) convertir `index.ts` en el relay que el cliente espera (`join`/`create_room` + reenvío de `room_event`/`room_event_to`, sin estado de ítems), o (b) dejar `index.ts` como está y cambiar README/§4.10 para no venderlo como el servidor del transporte Servidor (apuntando al server.js de la guía). Hoy el repo contradice su propio contrato de 4 transportes.

---

### P1 — Drift real documento ↔ código

#### ZOO-4 · v38 no existe ni en CHANGELOG ni en la bitácora; v34 tampoco está en la bitácora

- **Evidencia:**
  - CHANGELOG: `CHANGELOG.md` top = v39, v37, v36; `CHANGELOG_WARM.md` = v34…v27.1; `CHANGELOG_COLD.md` = v27…. `grep "v38"` en los tres archivos: **0 resultados**. Los cambios de v38 (fix P0 del SSE, umbral → /productos, deep link /sala-viva) son invisibles en el historial de versiones.
  - Bitácora: `PROGRESS_WARM.md` — 10 entradas: v36×2, v37, v39×7. Sin v38 en WARM, sin v38 en COLD (`grep v38 PROGRESS_COLD.md`: 0), hot vacío. `HALLAZGOS_v38.md:208-209` (D-8) reclamaba «cierre tardío de v34 en WARM» — v34 tampoco está en ningún nivel (sí está en CHANGELOG_WARM).
- **Efecto:** rompe el contrato de bitácora («una línea por pieza», Definición de Hecho) y deja sin rastro una ronda con fix P0. El salto v37 → v39 en el changelog confunde a cualquiera que audite qué pasó entre medias.
- **Fix propuesto:** añadir (solo añadir) una entrada v39-hot o sección v38 en CHANGELOG resumiendo lo realmente aplicado (SSE, umbral, deep link, código muerto parcial), y las líneas de bitácora v38/v34 que faltan en WARM; luego rotar.

#### ZOO-5 · El servidor lista-sync quedó fuera de la verdad v39 del protocolo

- **Evidencia:**
  - Trim del nombre: `server/lista-sync/index.ts:127` — `name.trim().slice(0, 200)` (y `sanitizePatch` con trim en `:171` aprox.) vs `lib/room/room_transport.dart:374-380` — «el nombre viaja EXACTO — SIN trim ni transformaciones» y `MVP-CRUD.md` §6 «el receptor ve carácter a carácter lo que el autor envió», `CHANGELOG.md:37-38` («Sala · datos: misma base de caracteres»). El commit `61e5fbd` solo tocó `room_transport.dart` + tests; el servidor no se tocó.
  - Cupo: `lib/room/room_transport.dart:339` — `maxMembers = 10` (y `:420` «La sala está llena (10 personas)») vs `server/lista-sync/index.ts:77` — `MAX_MEMBERS = 8`.
  - README del servidor: `server/lista-sync/README.md` — «Código de sala: 6 caracteres de `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (sin O/I)» y «el protocolo es idéntico en los **tres** transportes» vs `index.ts:90-93` (8 · A-Z0-9, actualizado en v39) y `README.md:36-42` (cuatro transportes).
- **Efecto:** aunque se arregle el relay (ZOO-3), el servidor seguiría rompiendo «caracteres exactos» (recorta espacios que el autor escribió) y aplicando un cupo distinto al que la app anuncia. El README del servidor describe un protocolo de hace dos rondas.
- **Fix propuesto:** alinear `index.ts` con `RoomProtocol` (validar sin reescribir el nombre; mismo `MAX_MEMBERS`; mismo alfabeto ya está) y reescribir su README (8 A-Z0-9, 4 transportes, cupo único).

#### ZOO-6 · docs/PROTOCOLO_SALA.md quedó en v36 mientras el protocolo es v39

- **Evidencia:**
  - `docs/PROTOCOLO_SALA.md:3` — «Versión del protocolo: v36 (F12)»; `:11` roomId «(6 caracteres)»; `:12` roomCode «(6 caracteres)» vs `lib/room/room_transport.dart:346` (`codeLength = 8`) y `:275-278` (`_roomId = RoomProtocol.newCode()` — también 8) y `server/lista-sync/index.ts:93` (`CODE_LENGTH = 8`).
  - `:13` — PIN «(4 emojis)» vs `lib/features/room/pin_emoji.dart:66` (`isValidPin` acepta **3 o 4**) y `MVP-CRUD.md` §6.
  - El doc no menciona `room_pulse`, traspaso/relevo ni rangos con co-propietario (eventos v39: `lib/room/room_controller.dart:503` `room_pulse`, `:610-618` traspaso/relevo, `:27` `kRoomRoles`).
- **Efecto:** el modelo de amenaza y la spec del protocolo describen longitudes y mecanismos que ya no son; quien audite seguridad lee 6 caracteres cuando la credencial son 8.
- **Fix propuesto:** subir el doc a v39: 8 caracteres en roomId/roomCode (según aplique), PIN 3-4, y una sección breve de continuidad (pulso 10 s, relevo >30 s, traspaso) con su modelo de amenaza.

#### ZOO-7 · README: la fila del Conversor describe funciones retiradas en v34

- **Evidencia:** `README.md:27` — «…fecha histórica honesta, **notas, recientes** y Pago Móvil compartible… precisión de 2/3/4 decimales» vs `lib/features/converter/converter_screen.dart:125` — «v34: las notas de conversión se retiraron por orden del dueño» (recientes idem; las funciones viven solo como legado de respaldos, `store.dart:981/1030`) y `:851-877` — la precisión del conversor es «Redondeo» (2) / «Preciso» (todos). `HALLAZGOS_v38.md:196-198` (D-3) decía esta fila corregida — no lo está.
- **Efecto:** el escaparate del repo vende funciones que la app ya no tiene.
- **Fix propuesto:** reescribir la fila: «precisión Redondeo/Preciso (y 2/3/4 en Ajustes), puente USD + EUR, fecha histórica honesta y Pago Móvil compartible», sin notas ni recientes.

#### ZOO-8 · MVP-CRUD (la fuente de verdad) miente en §2 y §9

- **Evidencia:**
  - `MVP-CRUD.md:37` — fila `ShoppingTemplate` «plantilla de lista (máx. 20) · crear/aplicar/borrar» vs `lib/core/models.dart:753` — «v29 (H-35): ShoppingTemplate/ShoppingTemplateItem se ELIMINARON».
  - `MVP-CRUD.md:168` (§9 Lista) — «presupuesto, **plantillas**, vuelto, dividir cuenta… v23.2: captura en 2 filas… plantillas tras «Más»» vs `lib/features/lista/lista_screen.dart:3` («Tope de gasto del mes (v39, rebranding del presupuesto)»), `:13` («v29: plantillas y toggle «Más» ELIMINADOS»), `:467` («Zona de captura… captura manual con detalle en tarjeta propia», v39), y el reparto vive solo en el checkout (`:321-343`).
  - `MVP-CRUD.md:167` (§9 Conversor) — «Notas inline (v29)… notas (5000), recientes 10» vs `converter_screen.dart:125` (retiradas en v34).
  - `HALLAZGOS_v38.md:199-203` (D-5) decía §2/§9 reescritos a la realidad v34–v37 — no lo está.
- **Efecto:** el archivo que «manda» cuando el código discrepa describe un producto de hace 5–10 rondas en dos módulos completos (Lista y Conversor).
- **Fix propuesto:** un commit de verdad funcional: fila ShoppingTemplate fuera (o marcarla LEGADO como `Transaction`), §9 Lista a v39 (tope de gasto, captura en tarjeta, Cashea en barra, reparto en checkout), §9 Conversor sin notas/recientes.

---

### P2 — Inconsistencias menores

#### ZOO-9 · GUIA_DE_LA_APP.md: metadatos y un chip inexistente

- **Evidencia:** `GUIA_DE_LA_APP.md:4` — «Versión descrita: 1.18.0-beta (ronda **v33**)» vs `CHANGELOG.md:3` (v39); `:36` — «(y 2/3/4/**«Completo»** en Ajustes)» vs `lib/features/settings/settings_screen.dart:396` (`[2, 3, 4]`, sin «Completo») — el bug A-6 de v38 sigue vivo: tras usar «Preciso», Ajustes no muestra ningún chip seleccionado; `:89` — «380 tests en v32» vs 393 (`CHANGELOG.md:42`).
- **Efecto:** la guía del dueño se declara v33 y promete un control que no existe.
- **Fix propuesto:** actualizar la línea de versión, el conteo de tests, y resolver A-6 de una vez (añadir el chip «Completo» o quitar la mención de la GUIA).

#### ZOO-10 · docs/NOMENCLATURA_TASAS.md §5 contradice el comportamiento v37+

- **Evidencia:** `docs/NOMENCLATURA_TASAS.md:57-58` — «la hoja muestra **solo las fuentes del plan** (`plan.sourceIds`)» vs `lib/features/converter/converter_screen.dart:960-986` (`_sourcesForPair()`: TODAS las fuentes directas del par o de cada tramo) y `:996` (la hoja recibe `_sourcesForPair()`). `CHANGELOG.md:56-58` (v37) ya documentaba el cambio. D-6 de v38 decía corregido — no lo está.
- **Efecto:** la convención documentada para puentes no es la que la app muestra.
- **Fix propuesto:** reescribir §5: «la hoja muestra todas las fuentes directas del par (o de cada tramo del puente)».

#### ZOO-11 · docs/NOTIFICACIONES.md §5 sin la fila del umbral de producto

- **Evidencia:** `docs/NOTIFICACIONES.md:62-67` — la tabla de rutas lista spike/daily/gap, target/reminder, test y «otro», pero NO `valorave-threshold` vs `lib/services/notifications.dart:65` — `'valorave-threshold' … => '/productos'`. A-4 de v38 decía «fila en docs/NOTIFICACIONES.md §5» — no se añadió.
- **Efecto:** la tabla incompleta; un revisor creería que el umbral cae a `/`.
- **Fix propuesto:** añadir `valorave-threshold` a la fila de `/productos`.

#### ZOO-12 · README de permisos: «Nada más.» con 5 permisos sin listar

- **Evidencia:** `README.md:66-78` — tabla con 8 permisos + «Nada más.» vs `android/app/src/main/AndroidManifest.xml:15,16,23,25,39` — `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `BLUETOOTH`, `BLUETOOTH_ADMIN`, `REQUEST_INSTALL_PACKAGES` (los dos primeros sí documentados en `docs/NOTIFICACIONES.md` §3; `REQUEST_INSTALL_PACKAGES` — instalador de la actualización desde Ajustes — no está explicado en ningún doc de permisos).
- **Efecto:** la promesa de transparencia de permisos queda corta; un permiso sensible para el usuario (instalar paquetes) no tiene justificación visible en el README.
- **Fix propuesto:** completar la tabla con los 5 y su «por qué» (los legacy BT pueden agruparse con la fila Bluetooth).

#### ZOO-13 · Skills: 5 sin procedencia y huellas no verificables

- **Evidencia:** `.agents/skills/` tiene **67 dirs** (coincide con «67 skills» de `AGENT.md:117`) pero `skills-lock.json` solo tiene **62 entradas**: sin entrada quedan `egm-draft`, `egm-drift-report`, `egm-lite`, `egm-review`, `impeccable-uxui` (grep «egm-|impeccable» en el lock: 0). Además, el `computedHash` de las 62 entradas **no es reproducible** contra el repo: sha256 de `SKILL.md` no coincide en 62/62 (probado también README.md, concatenaciones y hash de directorio). Fuentes mezcladas: p. ej. `caveman` con `sourceType: local` no apunta a origen externo alguno.
- **Efecto:** el lock no cumple su función de procedencia/integridad: no se puede auditar de dónde vino cada skill ni si cambió desde su instalación.
- **Fix propuesto:** dar de alta las 5 faltantes (procedencia, aunque sea `local`), y documentar en `.agents/skills/README.md` cómo se calcula `computedHash` (o regenerar los hashes con el algoritmo documentado).

---

### P3 — Pulido

#### ZOO-14 · CI: pub get duplicado y nombre de paso desactualizado

- **Evidencia:** `.github/workflows/ci.yml:28` — paso `pub get` + `:31` «Gate de Calidad (analyze + test + **auditoría UI**)» vs `scripts/quality_gate.sh:11-12` (el gate ya corre `pub get`) y `:20` (la auditoría real es «de prohibiciones del contrato»). A-9 de v38 decía «deduplicado y renombrado» — no se aplicó (los workflows no se tocan desde `aaec126`).
- **Efecto:** un paso redundante (~30 s por run) y un nombre que describe otra auditoría.
- **Fix propuesto:** quitar el paso `pub get` del CI y renombrar el paso del gate.

#### ZOO-15 · Bitácora hot vacía vs letra del contrato

- **Evidencia:** `AGENT.md:86` — hot = «Solo el turno activo o el último cerrado» vs `PROGRESS.md` (solo cabecera; su propia nota remite a WARM). `PROGRESS_WARM.md` está en el límite exacto de 10 entradas (3 viejas: v36×2, v37).
- **Efecto:** ambigüedad de contrato; además, el próximo cierre debe rotar sí o sí (las 3 viejas a COLD).
- **Fix propuesto:** decidir una lectura (o el hot lleva el último turno, o AGENT.md adopta la nota del archivo) y dejarlo escrito en un solo sitio.

#### ZOO-16 · Referencias menores fuera de época

- **Evidencia:** `lib/core/version.dart:4` — «(Regla 5 del AGENT.md)»: AGENT.md ya no tiene reglas numeradas; `README.md:55-56` — «Cómo compilar» enseña `flutter build appbundle` pese a la política solo-APK desde v31 (`MVP-CRUD.md` §4.10; el propio README:10/64 dice «sin AAB»); `server/lista-sync/README.md` — «tres transportes» (cubierto en ZOO-5).
- **Efecto:** ruido para un lector nuevo; instrucciones de build que contradicen la política de distribución.
- **Fix propuesto:** actualizar la referencia y retirar (o anotar como «solo uso interno, sin distribución») el comando appbundle.

#### ZOO-17 · Tres skills de «gusto» conviven

- **Evidencia:** `.agents/skills/taste-skill/` (87 KB), `taste-skill-v1/` (21 KB) y `gpt-tasteskill/` (8 KB) — tres variantes simultáneas; el contrato (`AGENT.md:147`) solo invoca `taste-skill`.
- **Efecto:** peso y confusión de procedencia (las tres tienen entrada en el lock, así que no es ZOO-13, pero `v1` sugiere legado).
- **Fix propuesto:** confirmar con el dueño si `taste-skill-v1` y `gpt-tasteskill` se conservan; si no, retirarlas con su entrada del lock.

---

### Verificado sin problemas

- **Completitud v39 (muestreo de 9/9 promesas, todas con evidencia):** captura en tarjeta propia (`lista_screen.dart:467-480` + caja `915b812`); barra «Cálculo Cashea»/«Cerrar compra» (`:340/:353`); tope a la vista (`:1210` «¿Cuánto puedes gastar este mes?», `:1257` «Fijar tope»); código de 8 A-Z0-9 (`room_transport.dart:346-351` + servidor `index.ts:90-93`); PIN 3-4 emojis con aleatorio/manual (`pin_emoji.dart:66`, `PinPickPad :272`); lobby ÚNETE/CREA en paneles con CodeCells (`room_screen.dart:259/:558/:287`); rangos con co-propietario (`room_controller.dart:27` `kRoomRoles`); traspaso/relevo con pulso y vigilante (`:610-618`, `:789-793`); caracteres exactos **lado cliente** (`room_transport.dart:374-380`, sin trim). Nada de v39 quedó a medias (el tofu de emojis en goldens está documentado como aceptado en `915b812`).
- **MVP-CRUD §6** fue reescrito a v39 y coincide con el código (código 8, PIN 3-4, rangos, continuidad, lobby, caracteres exactos).
- **GUIA §3** filas `/lista` y `/sala-viva` al día con v39; README módulo Lista al día (`7d841b1`).
- **CHANGELOG hot** respeta la política de ~3 versiones (v39/v37/v36) con warm/cold rotados por el script; `tools/rotar_bitacora.sh` existe.
- **Bitácora v39:** las 7 piezas de la ronda están registradas en WARM con fecha/gate/route correctos; WARM no supera las 10 entradas.
- **Workflows sanos** (verificados byte a byte): ramas `[main, safe/v1.1.0-dp4-paridad, v1.1.0-dp4-paridad]` en CI y Build, Flutter 3.47.4 en ambos, matriz de 4 APK + ZIP + símbolos en build.yml, `limpieza-artefactos.yml` con cron diario y política documentada, badges del README apuntan a workflows existentes. **Nota metodológica:** la lectura «`branches: ain, …`» es un artefacto del sandbox que se come el texto `[m` al *mostrar* la salida (confirmado con python/ord() y `yaml.safe_load`, que parsea `[main, …]` correctamente) — mismo fenómeno ya catalogado en HALLAZGOS_v38 A-9; no es un bug del repo y **no debe volver a reportarse como tal**.
- **Canales de notificación** doc ↔ código: los 5 coinciden (`notifications.dart:15-39` vs `docs/NOTIFICACIONES.md` §1).
- **quality_gate.sh** coherente con AGENT.md en sus 3 pasos existentes (analyze + suite + auditoría de prohibiciones sobre `lib/`).
- **Fixes v38 que sí aterrizaron**, verificados: `normalizeSsePayload` (`board.dart:651`), umbral → `/productos` (`notifications.dart:65`), `/sala-viva` en deep links (`app_router.dart:71`), fallback del héroe (`home_screen.dart:210`), código muerto de `currencies.dart` fuera.
- **Sin TODO/FIXME reales** en `lib/` (solo «TODO» en prosa española) ni en docs; raíz sin archivos huérfanos (los HALLAZGOS_v29/v30 perdidos están documentados como caso conocido en `HALLAZGOS_v31.md:9-16`); `skills-lock.json` en raíz y `.agents/skills/README.md` presentes; 67 dirs = «67 skills» de AGENT.md.
- **Permisos base del README** coinciden con el manifest (los 5 extra van en ZOO-12).

---

### Recomendación de orden de aplicación (para el Elephant)

1. **ZOO-1** (bump visible 39 + cabecera + paso 4/4 del gate) — 15 min, corta la recurrencia.
2. **ZOO-2/ZOO-4** — decisión del dueño sobre la tanda v38 (reaplicar o re-etiquetar) + entradas que faltan de bitácora/changelog.
3. **ZOO-3/ZOO-5** — decidir el destino del servidor lista-sync (relay vs stateful) y alinearlo; mientras tanto, desmentir el README.
4. **ZOO-6/ZOO-7/ZOO-8** — un solo commit de docs (PROTOCOLO_SALA, README Conversor, MVP-CRUD §2/§9).
5. El resto (P2/P3) en una pasada de pulido.

---

## Verificación

- `flutter analyze` (Flutter 3.47.4 · Dart 3.13.3): **0 issues**.
- Suite completa: **401/401 verdes** (393 + 8 tests nuevos de sala).
- `quality_gate.sh`: **VERDE** — ahora con el paso 4/4 de drift de versión
  (cabecera pubspec ↔ `version:` ↔ visible = build − 23), el freno que la
  v38 declaró instalado y nunca existió.
- Versión **1.18.0-beta+63 · visible 40**.

### Aplicado por el Elephant (v40)

- **A · código**: COD-1 · 2 · 3 · 4 · 5 · 6 · 7 · 8 · 9 · 10 · 11 · 12 ·
  13 · 14 · 15 · 16 · 17 · 18 · 19 · 20 — TODO aplicado (el servidor
  reescrito como relay puro resuelve COD-2/9 y ZOO-3/5 de raíz).
- **B · escritura**: ESC-1..29 — TODO aplicado (ESC-25 quedó absorbido por
  la reescritura del README del servidor).
- **C · visual**: VIS-1..7 · 9 · 13 · 14 · 15 · 17 · 18 aplicados +
  rescates v38 **C-1 · C-2 · C-4 · C-5** aterrizados + chip «Completo»
  (A-6, que era de la v38).
- **D · zoom-out**: ZOO-1 · 2 (resuelto por restitución) · 3 · 4 · 5 · 6 ·
  7 · 8 · 9 · 10 · 11 · 12 · 13 · 14 · 16 aplicados.

### Escalado al dueño (registrado, pendiente de orden)

- **VIS-8 (P2)**: `VeBtn.sm` 36 visual sin caja de golpe 44 (46 sitios) —
  necesita decisión de diseño: la caja 44 infla cabeceras compactas
  (VeEyebrow.right). Propuesta v41: golpe 44 solo en hojas/diálogos, o sm
  visual 40.
- **VIS-12 (resto)**: 11.5 · 10.5 · 15 · 19 · 20 · 26 siguen fuera de la
  escala canónica — normalizar con gate visual (los anclados a docs ya
  subieron a 30: código de sala, PIN y cifras del keypad).
- **C-3**: calendario de devaluación del kit (día dentro de la celda,
  punto del peor día, toque→hoja) — la pieza más grande del rescate;
  requiere gate visual con VLM antes de aterrizar.
- **COD-1 (resto P2P)**: unirse por código A MANO en Cerca/WiFi necesita
  una sonda `WHO` por hash del código en los hubs (mensaje nuevo en
  lan_hub/nearby); Servidor ya resuelve por `codeHash` y BT entra por
  sala avistada por diseño.
- **ZOO-15**: el cierre usa el script del contrato (hot queda vacío tras
  rotar; el último turno vive al final de WARM) — decidir si AGENT.md
  adopta esa lectura como letra.
- **ZOO-17**: `taste-skill-v1` y `gpt-tasteskill` conviven con
  `taste-skill` — retirar las duplicadas requiere orden del dueño.
