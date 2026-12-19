# HALLAZGOS v61 · Ronda Goldfish diaria (3 auditorías fresh-context)

Encargo: ronda EGM diaria — Goldfish read-only ×3 (código/lógica ·
GUI/accesibilidad · config/docs) sobre HEAD 5f4010a (v60), Elephant
aplica todo lo aplicable, cierre con gate. Gate: `flutter analyze` 0 ·
**587 tests** (581 + 6 nuevos de v61) · `quality_gate.sh` VERDE · gate
visual VLM LIMPIO ×2 sobre 17 goldens regenerados. 24 hallazgos: 23
aplicados + 1 escalado al dueño.

## A. Hallazgos de código/lógica (Goldfish A)

- **A1 · [MEDIA] El libro de snapshots escribió respaldos como dato del
  día.** `appendSnapshots` (`lib/data/rate_history.dart`) recorría TODO
  `board.sources` sin filtrar `isSnapshotFallback`: en un apagón de
  fuente, la tasa del viernes se escribía como punto de HOY, el
  calendario histórico marcaba días rellenos y el sello del conversor
  mentía (rompía el finde honesto de v59). **APLICADO:** `continue` en
  las copias de respaldo; test en `test/v61_test.dart`.
- **A2 · [MEDIA] La vía SSE se saltaba la verificación §5.2.** El
  listener ingería `mergeSseSources` directo y `_liveVerified`
  (`lib/services/alerts.dart`) cuenta `verification?.valid ?? true` —
  un push sin verificar disparaba picos/brecha/daily y entraba al libro.
  **APLICADO:** `verifySseSources` (`lib/data/board.dart`, pura y
  testeada) en el listener (`lib/state/app_state.dart`): rechazado = no
  entra; aceptado viaja con verificación (degradado si la fecha es
  vieja, como el poll).
- **A3 · [MEDIA] Lost-update del worker sobre `valorave.data`.** El
  worker hidrata su copia, muta metSince (`_persist()` COMPLETO) y
  sobreescribía el anillo: toda compra hecha mientras vivía se
  restauraba al JSON viejo. **APLICADO:** `AppStore(backgroundWorker:)`
  — setMetSince/clearMetSince/pushNotification difieren la escritura y
  `persistBackgroundPatches()` aplica SOLO el parche (read-modify-write
  de la clave `store` + fusión del anillo por id, disco manda) antes del
  flush (`lib/data/store.dart`, `lib/services/workmanager_service_vm.dart`).
- **A4 · [MEDIA] El banner «>15 min» era inalcanzable en degradación
  parcial.** `_ingestBoard` refrescaba `_lastBoardOk` en CADA ingesta y
  `fetchBoard` jamás lanza por fuente caída: VES muerto 3 h con COP vivo
  no mostraba nada. **APLICADO:** el reloj de frescura solo avanza con
  `boardHasLiveSources(board)` (`lib/data/board.dart`); el ciclo deja su
  evidencia en el nuevo `lastIngestAt`; `connectivity_test.dart` al día
  (no debilitado: la evidencia del intento cambia de reloj).
- **A5 · [MEDIA] El registro de producto vinculado llevaba `rate: 1`
  SIEMPRE.** `recordPurchaseItemOnProduct` usaba `unitsPerUSD(Currency.usd)`
  (identidad USD→USD) — el mismo bug que v44 arregló SOLO en la vía UI
  del checkout; mentía en el CSV de Productos y en `recordPriceBS`.
  **APLICADO:** tasa de VES (patrón checkout_modal); test.
- **A6 · [MEDIA] §6 declara «LWW por timestamp» y no existía.** Los
  parches de `item_update` viajaban sin `ts` y el orden de LLEGADA
  ganaba: un mensaje retrasado pisaba la última escritura. **APLICADO:**
  `RoomProtocol.filterPatchLww/recordPatchLww`
  (`lib/room/room_transport.dart`, puras y testeadas); el parche propio
  viaja con `ts` (`_onStoreChanged`), el anfitrión filtra por
  (itemId, campo) y retransmite el ts original; limpieza del sello en
  item_remove y leave. Clientes sin sello (ts 0) compatibles.
- **A7 · [MEDIA] Servidor sin co-propietario = limbo eterno.** El
  vigilante regresaba cuando `firstCoprop == null`: invitados
  «conectados» para siempre con pings a un anfitrión muerto y sello
  «Sincronizado» mentiroso. **APLICADO:** ventana extra (2×30 s) y corte
  `host_lost` + leave() honesto (`_watchdog`,
  `lib/room/room_controller.dart`).
- **A8 · [BAJA] «Reintentar» mudo con autoRefresh apagado.** El
  early-return de `retryNow` asumía que la transición de red refrescó,
  pero `_onNetChanged` solo refresca con autoRefresh activo y ciclo no
  pausado. **APLICADO:** si la transición NO refrescó, el toque consulta
  (`refreshNow` ya guarda offlineMode y sin red).
- **A9 · [BAJA] ESCALADO AL DUEÑO — la credencial de sala es
  recuperable offline por el relay.** `codeHash` = SHA-256 sin sal del
  código de 8 (36^8 ≈ 2,8×10¹²) y la prueba HMAC usa como llave el
  `_roomId`, público en QR/anuncios: «el código NUNCA viaja» vale
  literalmente, no en secreto. Corregir exige sal por sala entregada en
  el ack de create/join — cambio de protocolo en
  `server/lista-sync/index.ts` + clientes (modelo de confianza del relay
  propio: decisión de producto).
- **A10 · [BAJA] Drift MVP-CRUD §2 ↔ orden del dueño v20.** El código
  dedupea recientes por MISMO DÍA (orden del dueño, comentado en el
  propio método) y el MVP decía «dedupe 60s». **APLICADO:** §2 actualizado
  citando la orden v20.

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **B1 · [ALTA] La cifra de la fila de Tasas desbordaba.** `RateTile`
  (`lib/widgets/rate_sheet.dart`) pintaba sin tope de ancho y con v60
  `fmtNumFull` sin techo, promedios/manuales producen 17-22 caracteres →
  rayas amarillas en pantallas ≤360 o textScale ≥1.3. **APLICADO:**
  ConstrainedBox (45 % del ancho) + FittedBox scaleDown del kit; el
  nombre (Expanded) absorbe el resto; sin cambio visual cuando cabe.
- **B2 · [MEDIA] Monogramas BR bajo 3:1.** Los 10 bancos BR pintaban
  iniciales con el color de marca puro: Banco do Brasil #FAA61A 1,86:1 ·
  Inter 2,38:1 · BTG 2,39:1 · Itaú 2,75:1. **APLICADO:** `_monogramInk`
  (`lib/widgets/bank_badge.dart`): la tinta de iniciales se oscurece
  hacia el mismo matiz hasta ≥3:1 sobre el blanco real de la teja; el
  tinte de marca al 10 % y la identidad se conservan (decisión estética
  fina queda disponible para el dueño).
- **B3 · [MEDIA] Errores inline mudos para TalkBack.** Alta de producto
  (`product_sheet.dart`), código no encontrado (`join_screen.dart`), error
  de sala viva (`sala_viva.dart`) y error de escucha (`room_screen.dart`)
  aparecían sin anuncio. **APLICADO:** `Semantics(liveRegion: true)` en
  los cuatro (patrón connection_overlay v54).
- **B4 · [MEDIA] Progreso de la escucha sin liveRegion.** «Escuchando
  salas públicas…» y «Sin coincidencias…» (`room_screen.dart`).
  **APLICADO:** liveRegion en ambos.
- **B5 · [MEDIA] El subtítulo vivo de la sala cambiaba en silencio.**
  `PushScreen.subtitle` («En vivo · modo · N personas») sin liveRegion.
  **APLICADO:** `Semantics(liveRegion: true)` en el componente único
  (`lib/widgets/ui.dart`) — los subtítulos estáticos nunca cambian, sin
  ruido de anuncios.
- **B6 · [BAJA] La validación del alta no llevaba al campo que falta.**
  El toast decía qué faltaba pero el foco quedaba en «Guardar».
  **APLICADO:** FocusNode por campo (doc · teléfono · routing · número ·
  titular) + `enfocarPrimerFaltante()` (mismo orden que
  `PayAccount.missingFields`) con ensureVisible + requestFocus; el toast
  queda como refuerzo (`cuentas_pago_movil.dart`).

## C. Hallazgos de config/docs/estructura (Goldfish C)

- **C1 · [ALTA] MVP-CRUD §12 con la biometría fantasma.** «Biometría
  opcional (puerta de marca al abrir)» sobrevivía a su retiro total de
  v59 y la fuente de verdad se contradecía. **APLICADO:** línea
  sustituida por la nota del retiro (v59).
- **C2 · [MEDIA] MVP-CRUD §9 con el selector retirado en v60.** La fila
  Conversor aún documentaba «1 FROM = X TO» (retirado) y no existía
  `marketAverages`. **APLICADO:** §9 al día (selector SOLO nombre+fecha,
  menú SOLO bandera+nombre, Seguir global DENTRO del menú) + línea §3 de
  criterios por mercado.
- **C3 · [MEDIA] GUIA_DE_LA_APP congelada en v56.** Cabecera v56,
  `/conversor` con la tasa del par retirada en v60 y «500 tests».
  **APLICADO:** cabecera v61, fila del conversor al día, conteo real.
- **C4 · [MEDIA] README subnotificaba los hosts consultados.** Faltaban
  p2p.binance.com, criptoya.com, open.er-api.com, banxico y bcv.org.ve
  (Capa 1/2 de v57-v58). **APLICADO:** lista completa en Privacidad.
- **C5 · [BAJA] Comentario de pubspec mentía sobre los gráficos.** Decía
  «CustomPainter propio» cuando desde v24 los datos viven en fl_chart.
  **APLICADO:** comentario al día.
- **C6 · [BAJA] quality_gate no cazaba secretos.** La auditoría cubría
  patrones web y mocks, no el «jamás commitear tokens» del contrato.
  **APLICADO:** grep de credenciales (`\bsecret\b` — que no pega con la
  prosa es-VE «secreto» — `api[_-]?key`, `Bearer`, `sk-…`).
- **C7 · [BAJA] Goldens «temp» que son permanentes.** El header del
  harness decía «BORRAR tras el gate» mientras los 17 goldens son assets
  de regresión versionados. **APLICADO:** header y AGENT.md 3.5 alineados
  (regeneración por ciclo, versionado).
- **C8 · [BAJA] Comentario residual del AAB.** `limpieza-artefactos.yml`
  mencionaba `valorave-aab` (retirado en v31). **APLICADO:** fuera.

## D. Gate visual (3.5 · VLM sobre los 17 goldens regenerados)

- **D1 (LIMPIO):** tasas + conversor claro/oscuro — sin desbordes, sin
  slop; observación (ya auditada y aceptada en v59 B1): la coma del
  teclado es tenue; el verde oficial pierde algo de nitidez en oscuro
  (tokens vigentes).
- **D2 (LIMPIO):** inicio claro/oscuro + lista oscuro + sala viva
  oscuro — el subtítulo vivo «En vivo · Cerca · 2 personas» se lee claro
  (valida B5); badge «3» de la lista pequeño pero legible; cero
  superposiciones.

## E. Cobertura de tests nueva (test/v61_test.dart · 6)

1. `appendSnapshots` no escribe copias de respaldo en el libro (A1).
2. `verifySseSources` rechaza salto ~900 % y no-positivos, y adjunta
   verificación a lo aceptado (A2).
3. `boardHasLiveSources`: tablero 100 % respaldo no es «fetch OK» (A4).
4. `recordPurchaseItemOnProduct` estampa la tasa VES real (A5).
5. `filterPatchLww` descarta por (item, campo) el parche retrasado y el
   campo viejo en un parche mixto; ts 0 compatible (A6).
6. `recordPatchLww` estampa la escritura propia y frena el eco tarde (A6).
   Más: `connectivity_test.dart` actualizado a la semántica honesta de
   dos relojes (lastIngestAt = corrió · lastBoardOk = fuente viva).

## F. Deuda y decisiones documentadas

- **F1 (escalado al dueño):** hallazgo A9 — sal por sala contra el
  relay exige cambiar `server/lista-sync` y clientes; decisión de
  producto sobre el modelo de confianza.
- **F2:** el endurecimiento estético de los monogramas BR (B2) puede
  revertirse con una orden del dueño — la función `_monogramInk` es el
  único punto a tocar.
- **F3:** la política «Aplicar en toda la app» (preciso sin techo) en la
  LISTA de Tasas escala la cifra (B1) sin cambiar la política; si el
  dueño prefiere recortar en lista, es su orden (el Conversor y la ficha
  quedan intactos).
