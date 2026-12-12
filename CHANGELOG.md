# Changelog

## v47 — Ronda diaria Goldfish EGM: la compra cierra COMPLETA y el borde sin conexión es honesto

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `09706b1`
(v46, CI/Build verdes). Registro completo en `HALLAZGOS_v47.md`.

**Código (9):** el checkout en hoja VACÍA el carrito tras guardar
(COD-1, P1 — regresión TASK-34 que duplicaba asientos e inflaba «Tu
mes»/Análisis); `flushAll` drena LAS 4 cajas — el outbox de sala
sobrevive al kill (COD-2/C-16); el Modo offline corta y reabre el SSE
con punto de estado honesto (COD-3); el lobby honra el fallo silencioso
del escaneo y los anuncios de error BT — nunca más «Buscando…» eterno
(COD-4); 4 guards `_disposed` en RoomController (COD-5); parser de
GitHub Releases tolerante campo a campo (COD-6); tope de 256 KB a los
buffers de recepción P2P (COD-7); el candado de Cuentas SE REARMA con
el toggle (COD-8, `_abierta = !v`); `mounted` tras guardar el ticket
(COD-9).

**GUI/AA (12):** selector de moneda con rol y golpe 44 en trigger y
tiles (B-1); `VeRow` anuncia `selected` en modos de conexión, rangos de
sala, tickets y fuentes por módulo (B-2); tarjetas de tema con rol y
selección (B-3); paleta ⌘K con filas a 44 + estado marcado y chip «esc»
a golpe 44 (B-4); sugerencia de tienda a 44 con nombre (B-5); calendario
histórico con rol/selected y días sin dato al contraste AA (B-6, 2.20→
5.15 en claro); error del diagnóstico a tinta plena (B-7); teclas del
PIN de emojis son botones y se deshabilitan con el PIN lleno (B-8); el
héroe de Tasas con país US muestra guía honesta en vez del par USD/USD
degenerado (B-9); el ✕ de todas las hojas golpea 44×44 real (B-10); el
QR de la sala se anuncia a TalkBack (B-11); píldora «Buscar…» del
sidebar con pista 44 (B-12).

**Docs/config (5):** MVP-CRUD §4.16 a la realidad del pin 3.47.5 (la
mitad documental del CONF-1 v41 nunca aterrizó — C-15); §3 a la ventana
real de 180 días, PICKER_MIN no existe (C-17); comentario residual del
PIN 3-o-4 (C-18); `cache: true` en ci.yml — el gate ya no re-descarga
~1 GB por push (C-19); cabecera de store.dart y `kBoxBoard` muerta
fuera (C-16).

Goldfish final del diff: APROBADO CON MENORES (bloqueante mecánico de
`hasFlag` deprecado y M-1 de honestidad SSE, aplicados; M-2 verificado
sin cambio). Gate visual: 12 goldens regenerados, 7 auditados con VLM +
diff de píxeles — LIMPIO, sin slop nuevo. Suite: 435/435 (7 tests
nuevos). Reparación del Build: el job arm64-v8a cayó por 429 de Maven
Central resolviendo las versiones DINÁMICAS del módulo integration_test
del SDK — pin de androidx.test (runner 1.5.2 · rules 1.5.0 · espresso
3.5.1) en `android/build.gradle.kts`: sin consulta de metadatos, el
riesgo de rate-limit desaparece de raíz.

## v46 — Ronda diaria Goldfish EGM: el borde de red es tolerante de verdad y TalkBack oye TODO

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `cc9b62b`
(v45). Registro completo en `HALLAZGOS_v46.md`.

- **Sala tolerante (P2)**: los saneadores del protocolo P2P lanzaban
  `TypeError` si un par remoto mandaba números como String
  («"quantity": "3"») y el evento moría en silencio en el zone guard.
  Ahora parsean con contrato «null si inválido» y el listener lleva
  `onError` con rastro y `room_error` honesto (tests incluidos).
- **Ingesta tolerante (P3)**: casts crudos en el borde de RED de las
  tasas (`promedio as num?` en board/history/worker) — un campo como
  String perdía ves-bcv Y ves-parallel JUNTAS; campo a campo con los
  helpers tolerantes del v45 y el worker deja rastro con `VeLog.w`.
- **TalkBack completo (P2 ×2 + P3 ×6)**: filas-selección anuncian
  «selected» (fuentes, TUS TASAS, países del onboarding), el sidebar
  de tablets es botón con estado y golpe 44, sparkline de la ficha
  habla, 8 filas tappable son botones, miniatura del ticket anuncia
  su acción, celda del calendario a golpe 44 y el contador de la
  paleta ⌘K a contraste pleno (3.24:1 → 5.43:1).
- **IME que avanza (P3)**: `VeInput` expone `textInputAction` y el alta
  de cuenta pasa de campo en campo con «Siguiente» (el último cierra).
- **Red de seguridad (P3)**: `test/v46_test.dart` — 6 tests sobre lo
  nuevo: String tolerante en la sala, NIVELES Cashea completos (tope
  de cuotas 3/3/3/6/9/12), PNG del Conversor en feed 4:5 y post 16:9,
  y el selector BCV/Paralelo conmutando (tenía cero tests).
- **Robustez (P3 ×2)**: `VeSparkline` con `Semantics` propio (la ficha
  de producto quedó muda fuera del fix v45 B-2); helper muerto `bOf`
  con semántica rota, fuera.
- **Drift (P3 ×6)**: goldens del gate regenerados y auditados con VLM
  (3 cambiaron — sidebar 44 y Sala aleatoria — 12 sin slop nuevo);
  MVP-CRUD con 19 fuentes y 16 claves; floor Dart `^3.13.0` al lock
  real; comentario del manifest al minSdk verdadero; protocolo de
  sala v41 en su cabecera; comentarios «PIN de 4»/«6 letras»/doc
  duplicado/typo pubspec a la realidad.
- **Versionado**: 1.18.0-beta+70 · visible 47 (= build − 23).

---

## v45 — Ronda diaria Goldfish EGM: el Routing ABA se puede escribir y el formato de imagen se honra de verdad

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `b73bae9`
(v44.1). Registro completo en `HALLAZGOS_v45.md`.

- **Alta US usable (P1)**: el Routing ABA era obligatorio para una
  transferencia de EE. UU. pero la hoja de alta no mostraba el campo —
  el guard bloqueaba el alta para siempre. Campo nuevo en la hoja
  (tests: guarda y el guard sigue bloqueando sin routing).
- **Motor de imágenes real (P2)**: los 4 formatos ahora producen su
  papel — chat 1:1 · historia 9:16 · feed 4:5 · publicación 16:9 — en
  el Conversor, el cobro de Pago Móvil y la tarjeta CUENTA+DATOS; antes
  el parámetro se descartaba y todo salía 1:1 en silencio. El pie de la
  tarjeta de cuenta ya no promete un QR que no lleva.
- **Regresión cerrada (P2)**: v44.1 pisó el fix v44 al re-maquetar Ver
  Tasas a línea — «Ayer» volvió a mentir con huecos de fin de semana;
  restaurado el día real por `dayKey` y la línea lleva `Semantics` para
  TalkBack.
- **AA (P2 ×4)**: placeholders al contraste real (3.23:1 → 5.43:1),
  heatmap con tinta plena en celdas con dato, banner de salud con sus
  tokens §8 (4.46:1 → 4.51:1) y chips-selección anunciando «selected»
  (BCV/Paralelo, niveles Cashea).
- **Paleta al nativo (P2)**: splash, NormalTheme y widget_colors
  migrados a la paleta blanco+azul-gris de v44.1 (la franja del
  teclado vuelve a ser el papel) + preview del launcher espejo.
- **Robustez (P3 ×3)**: `updatePurchase` conserva `paidTotalUSD`; la
  carga de Análisis lleva token de generación; `AppData.fromJson` es
  tolerante de verdad (18 casts crudos fuera) y `importBackup` falla
  con mensaje en vez de morir.
- **Drift (P3 ×8)**: goldens del gate regenerados en la paleta nueva y
  auditados con VLM (12/12 sin slop nuevo); MVP-CRUD §3/§8/§9/§13,
  GUIA y README al día; cabecera de `banks_ve` honesta con sus logos;
  4 hashes del skills-lock recomputados; CHANGELOG con su H1 arriba;
  cierre administrativo del turno v44.1.
- **Versionado**: 1.18.0-beta+69 · visible 46 (= build − 23).

---
