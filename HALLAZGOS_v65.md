# HALLAZGOS v65 · Ronda Goldfish diaria (3 auditorías fresh-context)

Encargo: ronda EGM diaria — Goldfish read-only ×3 (código/lógica ·
GUI/accesibilidad · config/docs/dependencias/permisos/ramas) sobre HEAD
ad9674a (v64), Elephant aplica todo lo aplicable, cierre con gate.
Gate: `flutter analyze` 0 · **623 tests** (612 + 11 nuevos de v65) ·
`quality_gate.sh` VERDE · gate visual VLM LIMPIO (17/17 goldens; 10
regenerados con la deuda de v64 — la banda retirada por el fix del shell
— y hash idéntico entre regeneraciones: deterministas). 19 hallazgos:
**1 ALTA — ESCALADA AL DUEÑO** (credenciales de keystore en la HISTORIA
pública de la rama kotlin; purga/rotación es decisión de producto, no se
reescriten ramas remotas desde aquí) · 9 MEDIA + 9 BAJA · **18 aplicados**.

## A. Hallazgos de código/lógica (Goldfish A)

- **GF-A1 · [MEDIA] El ítem sin tasa viva (o gratis) sembraba un
  «0,00 USD» en el libro y estampaba metSince de mentira.**
  `buildPurchase` escribe `priceUSD: 0` cuando la divisa no tiene tasa —
  y el checkout registraba igualmente el `PriceRecord(price: 0)` en el
  producto (vinculado o creado): el libro mostraba «0,00 USD» vigente,
  la sparkline se hundía a 0 y `addRecord` contaba `0 < target*(1-eps)`
  como «bajo meta» (§1.2). `checkout_modal.dart` `_save` +
  `store.dart` `addRecord`. **APLICADO (2 capas):** `_save` salta el
  libro cuando `priceUSD <= 0` (el asiento conserva el precio y moneda
  originales — el aviso v54 ahora lo dice: «no entran al libro de
  precios») y `addRecord` exige `r.price > 0` para estampar metSince.
  Tests positivo/negativo en `test/v65_test.dart`.
- **GF-A2 · [MEDIA] La unión MANUAL por código en Servidor mandaba
  código y PIN en claro por el relay.** Sin roomId el invitado caía al
  `hello['code']/_pin` — contradice §6 v62 («el relay jamás ve el código
  ni el PIN; viajan como HMAC»). El ack de `join_room` YA devolvía
  `room: roomId` y el cliente solo leía `res['id']`.
  `room_transport.dart` `_handshake` + `room_controller.dart` `join`.
  **APLICADO:** `RoomLink.resolvedRoomId` (contrato con default '' —
  Cerca/WiFi/BT descubren por anunciación), `ServerLink` captura
  `res['room']`, y `join` lo ADOPTA antes del hello → la prueba HMAC
  (v36/F12) cubre también la unión manual; un PIN erróneo responde
  `not_found` (igual que el QR hoy). Test con enlace falso: hello sin
  `code`/`pin`, con `proof`.
- **GF-A3 · [MEDIA] El ciclo de polling no re-armaba con la config.**
  `_onStoreChanged` solo re-sincronizaba el SSE: apagar el Modo offline
  tras una caída de red dejaba el latido MUERTO hasta un flap (con
  sseUrl vacío las tasas no refrescaban jamás) y cambiar `pollMinutes`
  no aplicaba hasta el disparo del Timer viejo (hasta 60 min).
  `app_state.dart`. **APLICADO:** clave «vista» de config
  (`offlineMode|autoRefresh|pollMinutes`) sembrada en el constructor —
  el flip re-agenda vía `startAuto()`/cancel con el guard v23.3 intacto
  (pausado por idle/background NO revive con settings; markActive manda).
  Test del ciclo completo en `test/v65_test.dart` (con seam
  `debugPollTimerActive` sobre `_timer?.isActive`).
- **GF-A4 · [MEDIA] Renombrar un ítem a un nombre > 200 caracteres lo
  ELIMINABA en los pares.** `sanitizeItem` rechaza `name.length > 200`
  (contrato «null si inválido»), `_sanitizedCart` lo dejaba fuera, el
  diff lo veía «desaparecido» y emitía `item_remove` — divergencia §6 en
  silencio con un paste largo. `room_controller.dart` +
  `item_editor.dart` / `lista_screen.dart` / `sala_viva.dart`.
  **APLICADO:** `LengthLimitingTextInputFormatter(200)` en los TRES
  campos de nombre (sin contador visual — el formatter, no `maxLength`).
  Test: paste de 300 → el campo queda en 200.
- **GF-A5 · [BAJA] El TOPE en divisa sin tasa pasaba mudo (residual del
  GF-A4 v63, que cubrió el ítem).** `uBudget <= 0` → `'add'`: ningún
  ítem pasaba por el pop-up del §9 y «no se pudo medir» no se decía (el
  panel muestra «—» pero la promesa quedaba desactivada).
  `lista_screen.dart` `_preguntarSobreTope`. **APLICADO:** pieza común
  `_topeInmedible` con las MISMAS tres salidas (agregar igual · editar ·
  cancelar) para el tope y para el ítem. Test de widget: diálogo
  presente, Cancelar no agrega, Agregar igual sí.
- **GF-A6 · [BAJA] Segunda `cartTotals` (Decimal, exacta) sin
  consumidores en producción — dos verdades que podían divergir (misma
  familia del GF-A3 v63).** La app vivía con la copia double de
  `checkout_modal.dart`. **APLICADO:** el `cartTotals` vivo DELEGA en
  `analytics.cartTotals` con la closure `usdOf` (una sola verdad
  Decimal); el mapeo Currency↔código queda en el adaptador. Test de
  igualdad contra el motor exacto.
- **GF-A7 · [BAJA] `_onWelcome` corría ante CUALQUIER `welcome`, sin
  verificar que se esperara el handshake.** Un welcome repetido/fuera de
  tiempo re-aplicaba `list_replace` + `members` sobre la sala viva del
  invitado — el par COD-1 v41 (blindado del lado anfitrión) quedó
  abierto del lado invitado. `room_controller.dart`. **APLICADO:** guard
  `if (_isHost || _welcome == null) return;` — el welcome solo vale
  durante el `hello→welcome`. Test: welcome tardío con ítems inyectados
  no toca la sala.

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **G-B1 · [MEDIA] La cadena del IME estaba rota en los DOS formularios
  que faltaron del barrido G-B7 v63 (solo product_sheet quedó
  arreglado).** La captura manual de la Lista (el flujo principal del
  módulo) y el editor de ítems: ningún `VeInput` pasaba `onSubmitted` —
  «Listo» solo cerraba el teclado. `lista_screen.dart` +
  `item_editor.dart`. **APLICADO:** nodos EXPLÍCITOS con el molde G-B7 —
  captura: Producto → Cant. → Precio → Tienda → agregar (el foco vuelve
  al nombre para el siguiente ítem); editor: Producto → Precio → Código
  → Contenido → guardar (la tienda-autocomplete y el escáner fuera de la
  cadena). Tests de widget de la cadena completa (residual v63 saldado).
- **G-B2 · [BAJA] «Buscando en GitHub…» de Actualizaciones era mudo para
  TalkBack (residual de la clase G-B2/G5 — héroe, Conversor y
  diagnóstico de regiones quedaron; esta tarjeta faltó).**
  `actualizaciones_screen.dart`. **APLICADO:** `Semantics(liveRegion)`.
- **G-B3 · [BAJA] Los botones «Foto del ticket» y «Probar conexión»
  cambiaban su hijo por un spinner desnudo: botón ANÓNIMO durante la
  carga.** `checkout_modal.dart` + `room_screen.dart`. **APLICADO:**
  `semantic:` condicional («Buscando la foto…» / «Probando conexión…»)
  — el parámetro existía en el kit.
- **G-B4 · [BAJA] Alturas fijas del kit sin Dynamic Type:** el valor del
  `VeStepper` (caja 36) y el texto del `VeChip` (píldora 28) desbordaban
  a textScale ≥ 1,5 (999 envolvía y rompía la fila). `controls.dart`.
  **APLICADO:** `FittedBox(scaleDown)` en ambos (molde del VeKeypad,
  GF-B3 v54) — a escala 1.0 ni un píxel cambia (verificado por el gate).
  Tests de desborde a textScale 2.0.
- **G-B5 · [BAJA] Los tres diálogos de un solo campo («Código a mano»,
  umbral «Fijar», «Servidor SSE») tenían `TextField` sin `onSubmitted`:
  Enter no confirmaba — el teclado físico/bluetooth quedaba sin salida.
  `product_sheet.dart` + `settings_alertas.dart` + `settings_screen.dart`.
  **APLICADO:** `onSubmitted` → pop con el resultado (en SSE, con la
  URL escrita y trimmed).

## C. Hallazgos de config/docs/deps/permisos/ramas (Goldfish C)

- **D-C1 · [ALTA] — ESCALADA AL DUEÑO: credenciales de keystore reales
  en la historia pública de la rama kotlin.** El commit 03d585b
  (12-19, ancestro de `origin/experimental/v1.1.0-dp4-paridad-kotlin`)
  versionó `android-native/keystore/valorave-release.properties` con
  alias/contraseñas reales (borrado en 4a27ac8 pero RECUPERABLE de la
  historia; el binario .jks NUNCA estuvo en el repo). La purga
  (`git filter-repo` en rama remota) y la rotación de credenciales son
  decisión de producto del dueño — no se reescriben ramas remotas desde
  aquí. Registro honesto: sin su palabra, nada se toca en esa rama.
- **D-C2 · [MEDIA] El cierre de v64 no dejó rastro en el registro:**
  CHANGELOG sin bloque v64 y PROGRESS hot acumulando 3 turnos sin
  rotar. **APLICADO:** bloque v64 escrito desde los commits reales
  (causa raíz del MediaQuery del shell, gap 49,97 px, guardián nuevo) y
  la rotación de bitácora corre al cerrar ESTA ronda.
- **D-C3 · [MEDIA] MVP-CRUD §3 decía «Fuentes: 17» y el código tiene 19**
  (`cop-avg` y `eur-usd` entraron en v58; el test fija 19).
  **APLICADO:** una línea en la verdad funcional.
- **D-C4 · [BAJA] La cabecera del harness del visual gate seguía
  describiendo el golden de Sala como aleatorio — desde v63 es
  determinista.** **APLICADO:** comentario al día (pixel-compare aplica
  a los 17).
- **D-C5 · [BAJA] El paso «Decodificar keystore» de Build no fallaba
  rápido con un secret ausente:** compilaba ~13 min ×4 jobs para morir
  en Gradle con error opaco. `build.yml`. **APLICADO:** fail-fast
  (`: "${SECRET:?…}"` ×4 + `test -s` tras decodificar).
- **D-C6 · [BAJA] Los badges del README apuntaban a main (divergió hace
  33 días) sin `?branch=`** — mostraban la línea v1.0.x, no la ronda
  viva. **APLICADO:** badges con `?branch=v1.1.0-dp4-paridad`. El rol de
  main (histórico vs sincronizar al cerrar release) queda COMO DECISIÓN
  DEL DUEÑO, anotada aquí por escrito.
- **D-C7 · [BAJA] dependabot solo vigilaba `github-actions`:** pub y el
  npm del relay quedaban fuera del aviso semanal. **APLICADO:** bloques
  `pub` (raíz) y `npm` (`/server/lista-sync`) — SOLO avisos; ninguna
  dependencia se toca sin el «preguntar primero» del AGENT.md.

## D. Gate visual (3.5 · VLM)

- **D-VLM (LIMPIO):** la ronda tocó GUI → goldens regenerados por la
  regla 3.5 y por la DEUDA de v64 («goldens a regenerar en la próxima
  ronda con GUI»): 10 actualizados (ajustes, conversor ×2, historial,
  inicio ×2, lista ×2, más ×2 — la banda retirada por el fix del shell,
  en claro y oscuro). 17/17 VERDES y **deterministas**: hash combinado
  idéntico entre DOS regeneraciones (`5decb9d8…`). VLM sobre Lista
  (regenerada): sin slop; textos legibles, sin solapes, sin estética
  plantilla; la franja que marca sobre el corte del scroll es el diseño
  v25 documentado (barra sólida que tapa el scroll, aceptado en v62) —
  comparativa píxel viejo/nuevo confirma que los botones HOY abrazan a
  la barra.

## E. Cobertura de tests nueva (test/v65_test.dart · 11)

1. `addRecord` con precio 0 no estampa metSince (GF-A1).
2. Control positivo: precio real bajo meta SÍ estampa (GF-A1).
3. `cartTotals` vivo == motor Decimal exacto + mapeo de divisas (GF-A6).
4. Unión manual por Servidor: hello con `proof`, SIN `code`/`pin`, y
   roomId adoptado (GF-A2).
5. Welcome fuera del handshake no re-aplica la sala (GF-A7).
6. Ciclo: offline apaga, offline off re-arma, pollMinutes re-agenda,
   idle no revive y markActive manda (GF-A3).
7. `VeStepper` 999 a textScale 2.0 no desborda (G-B4).
8. `VeChip` largo a textScale 2.0 no desborda (G-B4).
9. Paste de 300 caracteres queda en el tope 200 (GF-A4).
10. Enter encadena Producto → Cant. → Precio → Tienda y agrega; el foco
    vuelve al nombre (G-B1).
11. Tope sin tasa: «No se pudo medir» se dice; Cancelar no agrega,
    Agregar igual sí (GF-A5).

## F. Proceso del FINAL (revisión del diff antes de subir)

- **Goldfish FINAL ronda 1: NO APTO — 1 bloqueador mecánico.** Los 2
  goldens `más` (claro/oscuro) quedaron STALE frente al bump: se
  regeneraron ANTES del bump y la píldora de versión de «Más» decía
  «ValoraVE 65» mientras el render ya dice «ValoraVE 66» (gate manual
  15/17; los 15 restantes pasaban). +2 OBSERVACIONES: el adaptador de
  divisas de `cartTotals` PISABA la entrada ante colisión (last-wins)
  en vez de acumular, y nota de verbosidad del GF-A5 (por diseño «se
  dice», sin acción).
- **Correcciones aplicadas:** goldens regenerados con la versión final
  (solo cambian bytes los mismos 10 — incluidos los 2 `más` — el resto
  hash-idéntico: determinismo confirmado de paso); gate 17/17 VERDE sin
  `--update-goldens`; hash combinado idéntico entre DOS regeneraciones
  (`c91635be…`); `failures/` limpio; y el adaptador ACUMULA
  (`by[cur] = (by[cur] ?? 0) + v`) — un código no canónico ya no borra
  la entrada de otra divisa.
- **Goldfish FINAL ronda 2: APTO PARA SUBIR** — verificación punto por
  punto: GF-A2 adopción en el punto correcto (tras dial, antes del
  hello) sin romper QR/advertised ni el fallback `code` de los P2P; el
  guard de `_onWelcome` no rompe la primera bienvenida; GF-A3 sin
  re-entrada peligrosa y v23.3 intacto; GF-A1 asiento preservado y la
  alerta de subida nunca corre con 0; GF-A6 con los 3 consumidores en
  una sola función; kit FittedBox sin constraints infinitas en ~30
  puntos de uso; 11 tests reales (no tautologías) 11/11; analyze 0 ·
  623 tests; versión 1.19.0-beta+89 ↔ visible 66 ↔ cabecera al día; sin
  secretos en el diff (el fail-fast `${VAR:?…}` jamás imprime valores);
  es-VE en todo el texto nuevo. Residual no bloqueante registrado: el
  test de `pollMinutes` no distingue re-agenda de timer viejo (la
  lectura de `_scheduleNext` confirma el comportamiento).
