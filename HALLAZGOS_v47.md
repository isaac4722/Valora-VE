# HALLAZGOS v47 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-12 · **Versión de
entrada:** 1.18.0-beta+70 (visible 47). **Salida:** 1.18.0-beta+71
(visible 48). **Alcance:** 3 Goldfish EGM con contextos frescos y
read-only — (A) código/configuración, (B) GUI/accesibilidad y (C)
dependencias/permisos/drift documental — sobre el estado `09706b1`
(v46, CI/Build verdes). EGM operativo: egm.dev respondió 200; skills
repo `.agents/skills` (67 ≡ lock, 0 hashes discordantes) y del entorno
(flutter-unslop · anti-slop-design · unbland · REA) presentes. **No
re-reportados:** los hallazgos v42–v46 (verificados por muestreo: siguen
reparados) ni los escalados ESC-4/ESC-5 (siguen en pie, decisión del
dueño; la subida de `csv` a 7/8 sigue documentada como decisión del
dueño).

---

## A · Código y configuración

### COD-1 · P1 — El checkout guardaba la compra pero NUNCA vaciaba el carrito (regresión del refactor TASK-34)
**Evidencia:** `lib/features/lista/checkout_modal.dart` — `_save()` hace
addPurchase + productos vinculados/creados + compresión de tickets, y
`confirmAndClose()` solo cierra sala + pop; NO había ninguna llamada a
`clearCart()` en todo el flujo. El checkout original en pantalla sí la
hacía (`e759973`): la limpieza se perdió al mover el checkout a hoja y
ninguna ronda v42–v46 lo reportó. Tras «Guardar compra» el héroe seguía
mostrando el total: un toque más creaba el asiento DUPLICADO que infla
«Tu mes»/Análisis/CSV; en sala, la lista de TODOS quedaba llena tras una
compra que auto-cierra la sala. **Fix:** `_store.clearCart()` tras el
paso de productos (el listener de sala difunde los item_remove a los
invitados antes del closeAfterPurchase). Test de regresión real en
`test/v47_test.dart` (sin el fix, `expect(store.cart, isEmpty)` falla).

### COD-2 · P2 — `flushAll` no flusheaba la caja del outbox (3 de 4)
**Evidencia:** `lib/data/store.dart` — el drenaje final de `detached`
solo flusheaba data/notifs/snapshots; el outbox (cambios de lista hechos
sin conexión, sellados por sala, v41) se escribe con `put` sin flush:
un kill del SO perdía la cola. MVP-CRUD §10 promete «flush final de LAS
4 cajas». **Fix:** `await _boxOutbox?.flush()` en `flushAll`. Test de
round-trip: encolar → persist → flushAll → re-hydrate → la cola vive.

### COD-3 · P2 — El toggle de Modo offline no cortaba el stream SSE conectado (ni lo reabría al desactivarse)
**Evidencia:** `lib/state/app_state.dart` — `_onStoreChanged` solo
comparaba `sseUrl`; el flip de `offlineMode` no disparaba nada y
`_syncSse` retornaba temprano por `url == _sseLiveUrl`. Con stream
conectado, activar Ajustes→Modo offline dejaba el SSE ingiriendo
tableros por red (contrato v17.2 «la app NO consulta ninguna API»
violado); al desactivar, el stream no volvía hasta un resume/flap.
**Fix:** par de estado efectivo `(url, offline)` en `_syncSse` +
disparo por flip en `_onStoreChanged`. **GF final M-1:** el corte ahora
también baja `_sseConnected` con notify — el indicador de Ajustes no
puede seguir en «conexión activa» con el stream cerrado (honestidad §1).

### COD-4 · P2 — El lobby podía quedar en «Buscando…» eterno y mudo
**Evidencia:** `lib/room/room_controller.dart` — los tres
`startScan()` ignoraban el bool de retorno (Nearby/LAN devuelven false
sin lanzar: discovery sin Play Services, bind UDP ocupado) y `_onAd`
descartaba en la primera línea los anuncios de ERROR del hub BT
(`{'via':'bt','error':'off'|'unavailable'|'permissions'}` — roomId
vacío → return). El fix v42 (M-9) solo cubría la vía de EXCEPCIÓN.
**Fix:** honrar el bool (`throw Exception('scan-failed')` que cae en el
catch M-9 existente) y en `_onAd`, `ad['error']` → `_scanning=false` +
`RoomProtocol.errorMessage` humano (ya soportaba off/unavailable/
permissions).

### COD-5 · P3 — `notifyListeners` sin guard `_disposed` tras awaits (familia COD-18 v40 incompleta)
**Evidencia:** `room_controller.dart` en 4 sitios — listener de
`statusStream`, `_sweep`, `setMemberRole` y `leave()`: un callback en
vuelo que retome tras `dispose()` lanzaba la aserción de ChangeNotifier
en debug. **Fix:** `if (!_disposed) notifyListeners()` en los 4 (una
línea cada uno).

### COD-6 · P3 — Casts crudos en el borde de red de GitHub Releases (familia COD-2 v46 sin cubrir aquí)
**Evidencia:** `lib/data/github_releases.dart` — `(j['size'] ?? 0) as
int` y familia: un proxy o cambio de la API con un campo mal tipado
botaba la LISTA ENTERA de releases al mensaje de error. **Fix:** campo
a campo tolerante (`int.tryParse`, `prerelease` bool o `'true'`, fechas
por tryParse) para que un campo malo bote SOLO ese campo. Test: asset
con `size: '12 MB'` → la lista sigue completa, `bytes` honesto en 0.

### COD-7 · P3 — Buffers de recepción P2P sin tope (el límite de 16 KB solo aplicaba al ENVIAR)
**Evidencia:** `lan_hub_vm.dart` (`_guestBuffer`, `_buffers[id]`) y
`bt_hub.dart` (`BytesBuilder` en `_rx`): un par forjador/defectuoso que
mandara megas sin `\n` crecía la memoria sin techo mientras la sala
viviera. **Fix:** `RoomProtocol.maxRxBuffer = 256 KB` (16 mensajes
legítimos al máximo de envío) — al rebotar: buffer fuera y par cortado
(`_dropClient` solo a ese par en LAN-host; `member_left` /
`too_large` en BT; `destroy` + estado error en LAN-guest) con rastro
`VeLog.w`. **GF final M-2 (verificado, no aplicado):** el guard se
evalúa antes del drenaje, pero una ráfaga legítima siempre drena por
`\n` en el mismo evento (envío ≤16 KB, lecturas ≤64 KB) — el cap solo
puede trippear con ≥256 KB de basura SIN un solo salto de línea:
inalcanzable con tráfico legítimo.

### COD-8 · P3 — Expresión muerta en el candado de Cuentas: `_abierta = !v || true` (siempre true)
**Evidencia:** `cuentas_pago_movil.dart` — la puerta biométrica nunca
se rearmaba al activar el candado (la lista sensible quedaba abierta el
resto de la visita). **Fix:** `_abierta = !v` — activar cierra la puerta
al instante (el desbloqueo vuelve por el botón de huella), desactivar
la abre.

### COD-9 · P3 — `setState` tras `await saveTicketFile` sin re-chequeo de `mounted`
**Evidencia:** `checkout_modal.dart` — el guard de la línea previa no
cubría el segundo await; cerrar el sheet durante la escritura lanzaba
la aserción setState-after-dispose en debug. **Fix:** `if (!mounted)
return;` entre el await y el setState (patrón item_editor).

## B · GUI y accesibilidad

### B-1 · P2 — El selector de moneda (10+ sitios) sin rol y con golpe ~35 px
**Evidencia:** `ui.dart` — trigger píldora sin Semantics y a ~35 px; las
filas de la hoja «Elegir moneda» sin `button`/`selected` (la activa era
solo visual). Es la ÚNICA forma de elegir moneda de la app; el estándar
hermano (RateBadge, VeChip) sí lo declara. **Fix:** `Semantics(button,
label 'Moneda USD')` + `height: 44` en el trigger; tiles con
`button+selected+label`. Test de golpe y flags en v47_test.

### B-2 · P2 — `VeRow` no soportaba `selected`: cuatro grupos de filas-radio mudas
**Evidencia:** modos de conexión del lobby, rangos de la hoja de
gobierno de la Sala ×3 (vía `_OpcionRango`), «Compra asociada» de la
hoja de ticket ×N, y fuentes por módulo (ListTile crudo con check solo
visual). **Fix:** parámetro `selected` en `VeRow` (null no toca el
nodo) + los 4 sitios; para el ListTile, Semantics wrapper sin cambiar
un píxel.

### B-3 · P2 — Las tarjetas de tema (Claro · Grafito · Sistema) sin rol ni selección
**Evidencia:** `settings_sections.dart` — `_ThemePreviewCard` es un
TapScale mudo; única forma de cambiar el tema en Ajustes. **Fix:**
`Semantics(button, selected, label 'Tema …')` alrededor. Cero píxeles.

### B-4 · P2 — Paleta ⌘K: filas con golpe 40 sin rol y chip «esc» tappable de ~19 px
**Evidencia:** `command_palette.dart` — filas de resultado sin
`button`/`selected` y a 40 px; el `_KeyHint('esc')` con onTap era un
GestureDetector de ~19 px (42 % del piso). **Fix:** filas a 44 (28+2×8)
con `Semantics(button, selected: marked)`; el esc con pista 44×44
centrada + botón «Cerrar (esc)» (patrón VeIconBtn). El test del shell
se adaptó con un scroll honesto (la lista siempre fue scrollable; la
intención de la aserción se conserva).

### B-5 · P2 — Sugerencia anti-duplicado de la Lista: botón de ~19 px invisible para TalkBack
**Evidencia:** `lista_screen.dart` — TapScale sobre texto suelto que
REEMPLAZA el campo tienda. **Fix:** `Semantics(button, label 'Usar la
tienda «X»')` + pista 44 con Align (visual intacto).

### B-6 · P2 — Calendario histórico: celdas sin rol y días sin dato a 2.20:1 en claro
**Evidencia:** `converter_history.dart` — el InkWell no declaraba nada
(el día elegido no oye «selected») y la tinta de días SIN snapshot era
`onSurfaceVariant @ 0.55` → 2.20:1 claro / 3.02 oscuro (texto 13.5 w600,
exige 4.5). El número del día es información operativa (el propio repo
exigía AA al 0.72 del heatmap v45 y al 0.75 del contador v46). **Fix:**
tinta plena (5.15/7.48) + `Semantics(button: disponible, selected:
elegido, label 'Día N[, sin datos]')`.

### B-7 · P3 — Mensaje de error del diagnóstico de fuentes a 4.47:1 en claro
**Evidencia:** `settings_sections.dart` — `ink.neg @ 0.8` a 11 px
(una pestaña bajo AA; el detalle real de «Sin respuesta»). **Fix:**
tinta plena (6.23 claro / 6.57 oscuro). Cero cambios de layout.

### B-8 · P3 — Las teclas del PIN de emojis no eran botones (ambos teclados) y el pad lleno ignoraba el toque en silencio
**Evidencia:** `pin_emoji.dart` — `InkWell > Text(emoji)` sin Semantics;
el teclado del anfitrión hacía `return` cuando el PIN estaba lleno.
**Fix:** `Semantics(button, label: emoji, enabled: hay espacio)` en las
12 teclas de AMBOS teclados — con el PIN lleno se anuncian
deshabilitadas. Golpe ya cumplía (VIS-7 v40).

### B-9 · P3 — País «Global / USD»: el héroe de Tasas nacía degenerado («1 USD = — USD») con botón muerto sin explicación
**Evidencia:** `rates_screen.dart` — `_PairHero(USD, USD)` para
Country.US: fila de botones con «Fijar tasa manual» deshabilitado sin
razón alguna. **Fix:** cuando `_from == _to` la UI muestra UNA línea
honesta («Elige dos divisas distintas para fijar una tasa») en lugar de
los botones muertos (§1).

### B-10 · P3 — El ✕ de TODAS las hojas Ve medía 32×32 de golpe real
**Evidencia:** `compose.dart` — el doc prometía «pista 44×44 centrada»
pero el `Center` y el `Material` no capturan toques: el hit del InkWell
era su hijo de 32. En móvil (sin drag) el ✕ es el único cierre. **Fix:**
el InkWell PINTA la caja 44×44 y el icono respira en un Center interno
(patrón B-5 v46 en la celda del calendario); cabeceras intactas.

### B-11 · P3 — El QR de invitación de la Sala Viva era una imagen informativa muda
**Evidencia:** `sala_viva.dart` — `QrImageView` sin Semantics; TalkBack
no anunciaba nada del tile que ES la forma de compartir la sala
(hermanos: BankBadge, banderas, gráficos Ve). **Fix:**
`Semantics(label 'Código QR para invitar a la sala', image: true)`.

### B-12 · P3 — La píldora «Buscar…» del sidebar quedó en golpe 36 (la clase B-2 v46 la dejó fuera)
**Evidencia:** `main_shell.dart` — el gemelo `_SideNavButton` recibió
golpe 44 en v46 con el argumento exacto de que el sidebar aparece en
tablets/plegables abiertos con dedo; la píldora de ARRIBA conservaba 36
sin estar en las excepciones documentadas. **Fix:** `SizedBox(44) +
Center` alrededor (visual intacto).

## C · Dependencias, permisos y drift documental

### C-15 · P3 — MVP-CRUD §4.16 seguía mandando «Flutter SIEMPRE última stable» con el CI pinnneado (el fix CONF-1 v41 llegó a medias)
**Evidencia:** la mitad documental del fix v41 NUNCA aterrizó
(arqueología git: el commit del pin no tocó MVP-CRUD; `git log -S` sin
hits). MVP-CRUD manda: un agente futuro que la obey des-pinnearía el CI.
**Fix:** §4.16 reescrita a la realidad («Flutter PINNADO en CI/Build:
3.47.5 — la stable 3.50 deprecó material.dart; el pin se actualiza con
decisión del dueño y gate verde»).

### C-16 · P3 — La composición real de las «4 cajas» era data·snapshots·notifs·outbox: la cabecera de store.dart listaba `board` (caja muerta)
**Evidencia:** `kBoxBoard` con cero referencias en todo el repo; el
outbox fuera del «drenaje final» (ver COD-2). **Fix:** cabecera a la
realidad + constante muerta eliminada + flush del outbox (COD-2). MVP
§10 queda verdadero sin tocarlo.

### C-17 · P3 — MVP-CRUD §3 vendía «fecha elegible desde 2023-01-03 (PICKER_MIN)»: la constante no existe, la ventana real es 180 días
**Evidencia:** única mención de PICKER_MIN en todo el repo; realidad
`kMaxDays = 180` (`rate_history.dart`), celda sin dato no navegable.
**Fix:** §3 reescrita («días con dato en la ventana de 180 días»).

### C-18 · P3 — Residual del COD-6 v46: la cabecera de `room_controller.dart` seguía vendiendo «PIN de 4 emojis»
**Evidencia:** el fix v46 corrigió solo el doc de `_pinEmoji`; la frase
gemela de la cabecera quedó fuera (el real es 3-o-4 desde v39). **Fix:**
comentario a la realidad con la historia (v19.8 lo trajo con 4; v39 dejó
la longitud al anfitrión).

### C-19 · P3 — `ci.yml` no cacheaba el SDK de Flutter (build.yml sí): cada gate re-descargaba ~1 GB
**Evidencia:** asimetría sin razón documentada entre los dos workflows.
**Fix:** `cache: true` en el paso de `subosito/flutter-action@v2` (misma
sintaxis de build.yml). Higiene/latencia; sin tocar cobertura.

## Test de la ronda

`test/v47_test.dart` — 7 tests: (1) COD-1 el checkout vacía el carrito
y deja UN asiento (regresión real: sin el fix falla); (2) COD-2/C-16 el
outbox sobrevive al flush final de detached (round-trip con re-hydrate);
(3) COD-3 el flip del Modo offline re-sincroniza el SSE sin crash ni
timer huérfano; (4) COD-6 un campo mal tipado de Releases bota SOLO ese
campo; (5) COD-7 tope de recepción ≥ 16 mensajes legítimos; (6-7) B-1/
B-2 flags de Semantics reales (`flagsCollection`) y golpe 44 medidos.
`test/command_palette_test.dart` adaptado al golpe 44 con scroll honesto.
Suite completa: 435/435 (428 de v46 + 7).

## Goldfish final del diff (paso 4 del cierre) — APROBADO CON MENORES (aplicados)

Revisión fresh-context read-only del diff completo (31 archivos).
26/26 hallazgos confirmados en el diff (muestreo 18 con evidencia);
prohibiciones AGENT.md limpias (0 mocks en lib/, sin tokens, es-VE,
sin debilitar tests — el cambio del palette test conservó la aserción).
Los menores se APLICARON antes del commit:

- **BLOQUEANTE mecánico:** `hasFlag` deprecado en Dart 3.13 → analyze
  rojo con fatal-infos. Fix: `flagsCollection.isButton` /
  `flagsCollection.isSelected == Tristate.isTrue` en v47_test.
- **M-1:** `_syncSse` no bajaba `_sseConnected` al cortar por offline →
  integrado en COD-3 arriba (honestidad del punto de estado de Ajustes).
- **M-2 (verificado, no requiere cambio):** el cap 256 KB se evalúa
  antes del drenaje, pero una ráfaga legítima siempre drena por `\n` en
  el mismo evento — el cap solo trippea con ≥256 KB de basura sin un
  salto de línea: inalcanzable con tráfico legítimo. Documentado en
  COD-7.

Tras los menores: analyze 0, suite 435/435 verde y gate VERDE de nuevo.
Todo hallazgo quedó corregido o documentado; nada pendiente.

## Reparación del Build (8_CI → 6_RETRY → 7_PERSIST) — BLOQUEANTE de entorno con causa latente en el repo

El push de la ronda (`167d941`) dejó CI VERDE pero Build FALLÓ en el job
`arm64-v8a` (los otros 3 APK pasaron; ZIP/release saltados): Gradle no
pudo resolver `androidx.test:runner:1.2+` — Maven Central respondió
**429 Too Many Requests** al consultar `maven-metadata.xml`.

**Causa latente (no es un defecto del código de esta ronda):** el módulo
`integration_test` del SDK de Flutter pide androidx.test con versiones
DINÁMICAS (`runner:1.2+`, `rules:1.2+`, `espresso-core:3.3+`,
`build.gradle.kts` del SDK) — Gradle consulta maven-metadata.xml en CADA
build, y corridas paralelas de 4 ABI pueden chocar con el rate-limit de
Maven Central.

**Fix en el repo (no se toca el SDK):** pin de la familia en
`android/build.gradle.kts` vía `subprojects { configurations.configureEach
{ resolutionStrategy.force(...) } }` — `androidx.test:runner:1.5.2` ·
`androidx.test:rules:1.5.0` · `androidx.test.espresso:espresso-core:3.5.1`
(pareja estable de androidx.test; minSdk 14+, compileSdk 33+ — la app usa
flutter.minSdkVersion 24 y compileSdk ≥ 34). Sin pin NO hay consulta de
metadatos: el riesgo de 429 desaparece de raíz.

## Gate visual (3.5) — 12 goldens regenerados; 7 cambian y se auditan con VLM + diff de píxeles

- `vg_desktop_inicio` / `vg_desktop_productos` — el diff de píxeles es
  EXACTAMENTE el sidebar (x<215: caja de golpe 44 de la píldora de
  búsqueda, B-12). Los señalamientos del VLM fuera del diff son
  preexistentes ya clasificados (fecha 01-oct-2026 = el PASADO real;
  «vs» = palabra de comparación del §9; botón del bloque de actividad
  bajo el pliegue = scroll del viewport del golden).
- `vg_movil_conversor` — píxeles IDÉNTICOS (0.000 % cambiado: solo
  re-codificación del PNG). `vg_movil_conversor_dark` — el diff está en
  la zona de las píldoras USD/VES a 44 (B-1); la tecla «,» del keypad
  señalada por el VLM está FUERA del diff (preexistente sin cambio).
- `vg_movil_lista` / `vg_movil_lista_dark` — el diff es el desplazamiento
  vertical ~9 px de todo lo que está debajo de la píldora VES a 44 (B-1)
  en la tarjeta de captura; campos alineados y underline centrados —
  revisado recorte a recorte: sin slop nuevo.
- `vg_movil_sala_viva_dark` — el diff es el tile del QR con datos
  ALEATORIOS de la corrida (el golden de la Sala se regenera siempre,
  documentado en el propio gate; el tofu del PIN es el artefacto
  conocido del entorno sin fuente emoji).

**VEREDICTO: LIMPIO, sin slop nuevo.** No se rediseñó nada.

## Verificado limpio (sin defecto, no se re-reporta)

Fixes v41–v46 sin regresión por muestreo (saneadores P2P con `_numOf` +
onError, ingesta campo a campo board/history/worker/CDN/Frankfurter,
manualPairRates con inverso y unitsPerUSD, merge/replace con las 16
claves, hydrate blindado, poller con `_autoPaused` y token de timer,
mergeSseSources + memo 30 s, motor de imágenes por spec con pie QR
honesto, sala: protocolo 8 chars con RNG seguro, outbox sellado,
relevo/traspaso, TOCTOU create/join, timers/listeners emparejados);
42 dependencias con import real y lock coherente (floor 3.13 ≡ lock ≡
pin 3.47.5); 15 uses-permission con uso verificable hoy; manifest y
nativo sin drift (deep links, FileProvider, 3 receivers de widgets);
CI/Build sin retirar cobertura (4 APK + ZIP con LEEME y checksums);
skills-lock 67/67 hashes OK; secretos → 0 hits; ramas limpias; 0 hits
de patrones prohibidos en lib/; version.dart visible = build − 23.

## Escalado al dueño (sin cambios)

- **ESC-4** (Releases huérfanas desde v22.4) y **ESC-5** (política de
  normalización de legados COP/MXN) siguen en pie, sin decisión del
  dueño a la fecha. No se tocan por iniciativa propia.
- **csv 7/8** (instalable con el floor 3.13 desde v46 C-11): sigue como
  decisión del dueño.

## Cierre (8_CI → 9_CLOSE) — runs verdes verificados por API

- Push de la ronda: `09706b1..167d941` (11 commits convencionales es-VE).
- Build FALLÓ en `167d941` (429 de Maven — ver arriba) → reparación
  `fix(build)` → push `167d941..d8ff340`.
- **CI: run 48935705177 · success.** **Build: run 48935705167 · success**
  — artefactos verificados por API: valorave-apk-universal (43,9 MB) ·
  valorave-apk-arm64-v8a (18,4 MB) · valorave-apk-armeabi-v7a (17,7 MB) ·
  valorave-apk-x86_64 (18,9 MB) · valorave-completo ZIP (87,3 MB) ·
  valorave-simbolos (4,6 MB). Cobertura §4 intacta (4 APK + ZIP).
