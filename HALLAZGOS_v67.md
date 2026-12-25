# HALLAZGOS v67 · Ronda Goldfish diaria (rebasada a la v66)

Encargo: ronda EGM diaria 2026-12-24 — Goldfish read-only ×3 (código/
lógica · GUI/accesibilidad · config/docs) sobre HEAD d5c5320 (v62).
**Colisión de sesiones resuelta en vuelo:** mientras esta ronda trabajaba,
otra sesión cerró v63→v66 (build 90 · 630 tests · CI/Build verdes) sobre
la MISMA base v62; el hot se rebasó a la v66 y el cruce de hallazgos deja
**24 ítems de esta auditoría → 20 vigentes + 4 ya aplicados por las
rondas v63-v65** (guard de welcome = GF-A7 v65 · checkbox de sala
nombrado · «Fuentes: 19» · Privacidad api.github.com). Gate: `flutter
analyze` 0 · **633 tests** (630 + 3 nuevos de v67) · `quality_gate.sh`
VERDE · gate visual VLM 17/17 LIMPIO (los goldens que cambian —
`vg_movil_mas*` por el pie de versión — salen limpios; el tofu del «PIN
DE EMOJIS» sigue siendo limitación del harness, documentada en su día y
anotada en el veredicto). Severidad de los 20 aplicados: **1 ALTA ·
10 MEDIA · 9 BAJA · 0 escalados** (cuenta armonizada por el Goldfish
final — precedente C6/v62: el tally se corrige antes del push).

## A. Hallazgos de código/lógica (Goldfish A)

- **GF-A1 · [ALTA] El doble toque en «Guardar compra» duplicaba el
  asiento y los productos del libro.** `VeBtn` no deboncea y
  `confirmAndClose` no tenía guard de reentrada: dos toques rápidos (o el
  retap durante el `await closeAfterPurchase()`, que en sala espera el
  broadcast `room_closed` a cada invitado) ejecutan `_save()` dos veces —
  el snapshot local `_cart` sigue lleno (el `clearCart()` limpia el STORE,
  no el snapshot) y la segunda pasada vuelve a `addPurchase` + recrea TODOS
  los productos: dos compras idénticas («Tu mes»/Tiendas contaban doble) +
  producto duplicado por cada ítem nuevo. `checkout_modal.dart`
  `confirmAndClose`. **APLICADO:** guard `_saving` con el patrón `_picking`
  del propio archivo (try/finally, ANTES del await). Test en
  `test/v67_test.dart` (doble llamada en la ventana del guard → 1 compra,
  1 producto, carrito vacío).
- **GF-A2 · [MEDIA] «Editar registro» del libro pisaba el USD normalizado
  con el crudo de la divisa del récord.** El diálogo pide «Precio
  (VES/COP…)» y `parseLocaleNum` entrega el crudo en ESA moneda, pero se
  guardaba tal cual en `price` (que es USD normalizado por contrato §2):
  un récord VES 100 (priceUSD 0,0025) editado a «150» quedaba con
  `priceUSD=150` — sparkline, meta, CSV y `recordPriceBS` saltaban a
  cifras absurdas. El ALTA sí normaliza (`normalizePriceUSD`) — la edición
  quedó atrás. `product_sheet.dart` `_editRecord`. **APLICADO:** misma
  normalización del alta con la divisa del récord; sin tasa activa →
  aviso honesto y NO se corrompe el récord. Tests en `test/v67_test.dart`
  (VES 100→«150» = 3,75 USD · USD conserva la identidad).
- **GF-A2b · [MEDIA] Hallazgo del test: el diálogo de edición disponía
  sus controllers durante la animación de salida.** El future de
  `showDialog` resuelve ANTES de que termine la transición de salida y el
  TextField se reconstruía cada frame con un controller muerto («used
  after being disposed» en debug — descubierto al correr el test de
  GF-A2; oyentes perdidos en release). El FIX 9P leía antes de disponer
  pero disponía demasiado pronto. **APLICADO:** el diálogo es ahora un
  widget CON ESTADO (`_RecordEditDialog`) dueño de sus controllers — el
  dispose corre cuando la ruta se desmonta de verdad; el pop entrega el
  par (precioCrudo, tienda) y nada se lee fuera del diálogo.
- **GF-A3 · [MEDIA] Un `welcome` tardío reemplazaba la lista local del
  invitado después de que su join ya falló o fue cancelado.**
  `room_controller.dart` `_onWelcome`. **YA APLICADO POR LA V65 (GF-A7):**
  guard `if (_isHost || _welcome == null) return;` — mismo diagnóstico de
  esta auditoría, cerrado por la otra sesión. **COMPLEMENTO v67
  APLICADO:** endurecimiento con `|| _welcome!.isCompleted` — cubre la
  ventana entre `complete(err)` (hello rechazado) y `_welcome = null`
  (el guard solo por null la deja pasar).
- **GF-A4 · [BAJA] El invitado WiFi conectado seguía difundiendo sondas
  WHO cada 3 s hasta salir de la sala.** Tras conectar por TCP, `_probe`
  seguía disparando broadcast UDP «VALORAVE2|WHO» y los sockets
  `_udp`/`_scanSocket` del invitado seguían abiertos toda la sesión
  (batería/ruido; la respuesta no causaba daño por el guard
  `_joining || _guestSocket != null`). `lan_hub_vm.dart` `_connectGuest`.
  **APLICADO:** al conectar, `stopScan()` (que ya muere probe +
  scanSocket + udp del invitado desde v43 P3) — la emisión de la sesión
  es TCP-only.

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **GF-B1 · [MEDIA] El checkbox de la lista compartida era anónimo para
  TalkBack** (`_SalaItemRow`, WCAG 4.1.2). **YA APLICADO POR LAS RONDAS
  v63-v66** — verificado en el hot (`label: 'Marcar ${item.name}'`).
- **GF-B2 · [MEDIA] El error inline de los detalles de la ficha era mudo
  para TalkBack.** `_detailsError` se pintaba como `Text` plano; su gemelo
  del alta (`_error`) recibió liveRegion en v61 B3 y este segundo punto de
  error de la MISMA pantalla quedó fuera. **APLICADO:**
  `Semantics(liveRegion: true)` (mismo archivo, patrón B3 v61).
- **GF-B3 · [MEDIA] Los avisos «Sin tasa viva para X» de la Lista eran
  mudos.** Dos filas de aviso (divisa de cálculo y conteo de ítems por
  divisa) entran/salen con el tablero sin liveRegion — el aviso gemelo del
  checkout sí lo lleva desde G5 v62. **APLICADO:** liveRegion por fila,
  solo el texto (sin el ícono para no duplicar la lectura).
- **GF-B4 · [MEDIA] La fila «Agregar un widget de Android» medía ~38 px
  de golpe** (bajo el piso 44 del producto, §9). `settings_screen.dart`
  `_AppWidgetsRow`. **APLICADO:** `BoxConstraints(minHeight: 44)` + centro
  (molde G9 v62).
- **GF-B5 · [MEDIA] Las filas «Tasa manual VES/COP/BRL/MXN» medían ~34 px
  de golpe** (la fila entera es el golpe — ya declara `Semantics(button)`,
  v46 B7). `settings_sections.dart` `_ManualField`. **APLICADO:**
  `minHeight: 44` + `centerLeft` (mismo molde G9).
- **GF-B6 · [MEDIA] El paginador del Historial cambiaba de página en
  silencio** (Row propia sin liveRegion, mientras Productos usa el
  `Paginator` del kit). **APLICADO:** la Row propia se sustituye por el
  `Paginator` del kit — mismo lenguaje visual, liveRegion incluida
  (`history_screen.dart`).
- **GF-B7 · [MEDIA] El command palette «⌘K» no anunciaba sus resultados**
  (estado vacío y contador sin liveRegion, WCAG 4.1.3; el patrón vive en
  el gemelo de salas cercanas, v61 B4). **APLICADO:**
  `Semantics(liveRegion: true)` en ambos.
- **GF-B8 · [BAJA] `MiniRateCard` (grid «Divisas del foco» de Tasas) sin
  rol botón** — los otros dos triggers de selección del kit sí lo declaran
  (CurrencySelect v47 B-1, RateBadge). **APLICADO:**
  `Semantics(button: onTap != null, label:)` dentro del widget — un punto
  del kit cubre todos los usos.
- **GF-B9 · [BAJA] El aviso «no puedo convertir ese pago» del vuelto sin
  liveRegion** (el aviso mayor de la calculadora y el resultado
  «Vuelto/Faltan» ya lo llevan desde G5 v62). **APLICADO:** mismo
  envoltorio.
- **GF-B10 · [BAJA] Los estados de bloque del tablero en Tasas sin
  liveRegion** (vacío → datos → offline sin anuncio; G5 cubrió textos
  puntuales, no estados de bloque). **APLICADO:** liveRegion en el sitio
  de llamada para los tres (OfflineState ×2, LoadingState) — kit intacto
  (patrón v54).

## C. Hallazgos de config/docs/estructura (Goldfish C)

- **GF-C1 · [MEDIA] MVP-CRUD §3 documentaba la cadena de respaldos de
  v23.2, invertida por la cascada por capas de v58.** El doc decía
  «VE → DolarAPI → DolarVZLA → Worker CalculaYa», «COP mercado →
  AwesomeAPI → remesas» y «USDT P2P desde CalculaYa»; el código real: VE
  es Capa 1 BCV directo → Capa 2 DolarVZLA/CalculaYa/er-api → Capa 3
  DolarAPI (último recurso); COP mercado nace en su capa nativa (DolarAPI
  CO principal, AwesomeAPI/CalculaYa respaldo); USDT P2P por Binance con
  CriptoYa y CalculaYa de respaldo. **APLICADO:** el bullet reescrito con
  la cascada por capas v58 (mismo contrato board.dart 3-15: «el respaldo
  NUNCA pisa dato fresco»).
- **GF-C2 · [MEDIA] MVP-CRUD §3 decía «Fuentes: 17» y el catálogo real
  tiene 19.** **YA APLICADO POR LAS RONDAS v63-v66** («Fuentes: 19» está
  en el hot).
- **GF-C3 · [MEDIA] docs/NOMENCLATURA_TASAS.md §3 contradecía la regla de
  frescura aplicada en v62 (GF-A2).** El doc pedía `board.fetchedAt`
  SIEMPRE y «no updatedAt» — justo lo que v62 revirtió para manuales y
  copias `isSnapshotFallback`. **APLICADO:** §3 actualizado a la regla
  vigente.
- **GF-C4 · [BAJA] README Privacidad: faltaba api.github.com** (la app
  consulta la API de releases en Actualizaciones). **YA APLICADO POR LAS
  RONDAS v63-v66** — verificado en el hot.
- **GF-C5 · [BAJA] NEARBY_WIFI_DEVICES atribuido al transporte
  equivocado** (README decía «sala por WiFi local»; el permiso lo pide el
  transporte «Cerca»). **MITAD YA APLICADA (manifest, D-C4 v63) · MITAD
  APLICADA v67:** la fila de la tabla de permisos del README ahora dice
  «transporte „Cerca" (Nearby) en API 33+».
- **GF-C6 · [BAJA] HALLAZGOS_v62.md §E: cabecera «· 8» frente a 9 tests
  listados.** **APLICADO:** cabecera «· 9» (precedente v62: la cuenta del
  registro se armoniza antes del push).
- **GF-C7 · [BAJA] GUIA_DE_LA_APP citaba la ronda v62 y la cifra 587 de la
  v61.** **APLICADO:** cabecera «ronda v67» y suite vigente «633 tests:
  596 + 9 v62 + 15 v63 + 3 v65 + 7 v66 + 3 v67».
  **CORRECCIÓN v68 (GF-C10):** el desglose congelado atribuía mal las
  rondas — la base «596» ya incluye los 9 de v62, y faltaban el guardián
  de la v64 (1) y la v65 (11, no 3): la suma cuadraba en 633 por
  compensación de errores. Cadena real verificada contra
  CHANGELOG/PROGRESS: 587 → 596 (9 v62) → 611 (15 v63) → 612 (1 v64) →
  623 (11 v65) → 630 (7 v66) → 633 (3 v67); GUIA §8 corregida en v68
  (precedente GF-C6/v67: la cuenta del registro se armoniza antes del
  push).
- **GF-C8 · [BAJA] NOMENCLATURA §2: la lista de `shortLabel` omitía la
  familia cripto y el euro BCE** («Euro BCE», «USDT», «Global» — fuentes
  que el catálogo ya tenía). **APLICADO:** lista completa con nota de la
  ronda.
- **GF-C9 · [BAJA] pubspec.yaml: JetBrainsMono declaraba el mismo archivo
  para dos pesos** (mismo .ttf en weight 400 y 500 — legal pero
  redundante). **APLICADO:** una sola entrada (weight 400) con comentario
  del porqué.

## D. Gate visual (3.5 · VLM sobre los 17 goldens)

- **D-VLM (LIMPIO 17/17):** los goldens de esta ronda solo cambian en
  `vg_movil_mas.png` y `vg_movil_mas_dark.png` (pie de versión 67→68 en la
  tarjeta de la app) — ambos LIMPIO con VLM. El resto es byte-idéntico al
  hot v66 (las rondas de la otra sesión ya pasaron el gate) y los 4
  re-auditados con VLM confirman LIMPIO; el «SLOP» del tofu del «PIN DE
  EMOJIS» en Unirme es la limitación del harness documentada (fuente
  emoji del sistema ausente en tests; la app real la pinta con la fuente
  del sistema). Los cambios de golpe 44 en Ajustes quedan bajo el pliegue
  del golden (390×844) — verificados por código y patrón G9/v62.

## E. Cobertura de tests nueva (test/v67_test.dart · 3)

1. GF-A1: doble `confirmAndClose` en la ventana del guard → 1 compra,
   1 producto, carrito vacío (test de widget).
2. GF-A2: récord VES 100 editado a «150» → priceUSD 3,75 y
   originalPrice 150 (test de widget del diálogo real, dueño de sus
   controllers).
3. GF-A2: récord USD editado conserva la identidad (crudo = USD).

## F. Revisión Goldfish final del diff (pre-push)

Veredicto: **APTO PARA PUSH**. Spot-check uno a uno de los 20 ítems
aplicados sobre la v66, cifras armonizadas (20 = 1 ALTA + 10 MEDIA +
9 BAJA · 4 cerrados por las rondas v63-v65), cero secretos en el diff,
ningún test debilitado, la suite pasa íntegra (633) y la versión sin
drift (1.19.0-beta+91 · visible 68 = 91 − 23). Los 4 transportes de
RoomLink intactos; la arquitectura de teclado/barra del MainShell sin
cambios; el A9 de v61 sigue escalado al dueño (sin reabrir).

## G. Deuda y decisiones documentadas

- **F1:** sin escalados nuevos — el único asunto abierto del repo sigue
  siendo el A9 de v61 (sal por sala contra el relay, decisión de producto
  del dueño).
- **F2:** las dos filas de Ajustes con golpe 44 (GF-B4/B5) y el
  endurecimiento del guard de welcome (GF-A3) se pueden revertir con una
  orden del dueño — puntos a tocar identificados (patrón F2 v61/v62).
- **F3:** el tofu del PIN de emojis en goldens es del harness (fuente de
  plataforma ausente en tests), no de la app — si el dueño quiere el
  golden literal, habría que commitear una fuente emoji (decisión suya).
- **F4:** la colisión de sesiones de esta ronda (dos cron a la misma hora
  sobre la misma base) sugiere acordar un lock de ronda: el hot mandó —
  el rebaso a la v66 y el cruce de hallazgos evitó duplicar trabajo.
