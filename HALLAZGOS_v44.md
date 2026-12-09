# HALLAZGOS v44 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-09 · **Versión de entrada:** 1.18.0-beta+66 (visible 43)
**Salida:** 1.18.0-beta+67 (visible 44). **Alcance:** 3 Goldfish EGM con
contextos frescos y read-only — (A) código/configuración, (B)
GUI/accesibilidad y (C) dependencias/permisos/drift documental — sobre el
estado `9f179a9` (v43). **No re-reportados:** hallazgos v41/v43 y escalados
ESC-1/ESC-2/ESC-3 (verificados por muestreo: siguen escalados).

---

## A · Código y configuración

### COD-1 · P1 — El REPLACE de Ajustes borraba los pares manuales (duplicado sin fix v43)
**Evidencia:** `lib/features/settings/settings_system.dart:208` — la UI
re-implementa la construcción del `AppData` que `importBackup` ya hace y la
copia vivía sin `manualPairRates`; el fix v43 (A-2) solo tocó
`backup.dart:296`. «Importar → Reemplazar» borraba en silencio los pares
manuales de par. **Fix:** `manualPairRates: incoming.manualPairRates` en la
copia de la UI (comentario v44 que documenta el duplicado).

### COD-2 · P1 — `paidUSD` devolvía el «MONTO PAGADO» crudo: un pago de «50.000 Bs» sumaba 50.000 dólares
**Evidencia:** `lib/core/models.dart:685` — `paidUSD => paidTotal ??
totalUSD` ignora `paidCurrency` (default = 1ª moneda del carrito,
típicamente VES); infla Tu mes (`home_screen.dart:610`), Análisis
(`insights_utils.dart:281/430/465`, `insights_panels.dart:565`) y Tickets
(`tickets_screen.dart:732`). **Fix:** campo nuevo `Purchase.paidTotalUSD`
normalizado al guardar (`buildPurchase` divide entre `unitsPerUSD`
de la moneda elegida), el crudo queda como metadata de display; el getter
usa `paidTotalUSD` y para registros LEGADOS (pre-v44) convierte el pago VES
con la tasa guardada de la propia compra (`rate > 0`); el CSV de Historial
exporta `paidUSD` en USD (la columna no declara moneda). Tests: round-trip
`paidTotalUSD` + 4 casos del getter (nuevo, legado VES, sin ajuste, legado
USD). Limitación documentada: legados en COP/MXN (ventana mínima, la
función llegó en v42) quedan tal cual — sin tasa guardada no hay conversión
honesta.

### COD-3 · P2 — La barra del tope del Home comparaba USD contra el monto crudo
**Evidencia:** `lib/features/home/home_screen.dart:688` — `spent / budget`
con `budget.amount` en la moneda del tope (default VES): la barra quedaba
clavada en ~0%. La barra de la Lista sí convertía. **Fix:** `budgetUsd`
con `contextOf(calculator).unitsPerUSD` (mismo patrón de Lista) y guard
división por 0.

### COD-4 · P3 — Carrera del histórico del Conversor: la respuesta vieja pisaba la fecha nueva
**Evidencia:** `lib/features/converter/converter_screen.dart:169` —
`_loadHistoric` sin token: dos cargas solapadas («Ayer» → «Fecha»)
resolvían en orden arbitrario y la vieja pisaba `_historicRates` con tasas
de otra fecha. **Fix:** token `_historicGen++` en cada cambio de fecha; al
completar, `setState` solo si `gen == _historicGen`.

### COD-5 · P3 — Un `ring` de notificaciones corrupto dejaba la app en blanco tras el splash
**Evidencia:** `lib/data/store.dart:1164` — el decode del ring en
`hydrate` era el único SIN try/catch (snapshots y outbox sí); un JSON
corrupto lanzaba `FormatException` fuera de la política «nunca lanza» del
archivo. **Fix:** mismo blindaje que snapshots/outbox (ring corrupto →
lista vacía).

### COD-6 · P3 — El reintento rápido tras fallo se autodestruía
**Evidencia:** `lib/state/app_state.dart:383` — el callback del timer
ejecutaba `_scheduleNext()` sin condición y CANCELABA el timer rápido de
60 s que el catch de `refreshNow` acababa de armar: con `pollMinutes > 1`
el fallo esperaba el intervalo largo, contradiciendo el contrato del
propio método. **Fix:** el callback solo rearma el ciclo normal si
`_timer == null` (el fallo conservó su reintento rápido).

### COD-7 · P3 — `fetchBoardSimple` del worker dejaba el `HttpClient` abierto
**Evidencia:** `lib/services/workmanager_service_vm.dart:86` — sin
`client.close()` en éxito ni error; cada corrida horaria dejaba sockets
vivos. **Fix:** try/finally con `client.close(force: true)`.

### COD-8 · P3 — El WeekSpark etiquetaba «Ayer» a una cifra que podía ser de hace 2-4 días
**Evidencia:** `lib/features/rates/rates_screen.dart:527` — `pts[length-2]`
con serie que admite huecos (BCV no publica fines de semana): la etiqueta
mentía. **Fix:** etiqueta derivada del DÍA real del punto (`Hoy` / `Ayer` /
`Lun.` · `Mar.` …) con `dayKey`.

## B · GUI y accesibilidad

### B-4 · P2 — El ✕ de TODAS las hojas Ve era «sin etiqueta» para TalkBack
**Evidencia:** `lib/widgets/ve/compose.dart:1045` — `InkWell`+`Icon` sin
`Semantics(button)` ni `Tooltip`, único control del kit sin nombre
(afecta checkout, alta de cuenta, editor de ítem, exportar, elegir moneda…).
**Fix:** `Semantics(button: true, label: 'Cerrar')` + `Tooltip('Cerrar')`
(mismo contrato que `VeIconBtn`).

### B-5 · P2 — Montos VES con millones desbordaban celdas fijas
**Evidencia:** `lib/features/lista/lista_screen.dart:1150` — total de
línea en `SizedBox(width: 68)` partía la fila con «150.000,00»; igual el
`_CacheaTile` (ancho 100) partía «110.400,00» a 15 px. **Fix:**
`FittedBox(scaleDown)` + `maxLines: 1` en ambas cifras (patrón del héroe).

### B-6 · P2 — Chips de país de la Bienvenida con golpe de 40 px
**Evidencia:** `lib/features/welcome/welcome_screen.dart:663` — `InkWell`
con `Container(height: 40)` sin compensación, bajo el estándar 44 de
MVP-CRUD §9. **Fix:** contenedor de golpe a 44 con `Center(widthFactor: 1)`
— la píldora visual sigue midiendo 40.

### B-7 · P3 — Drift de la escala tipográfica canónica (11 / 13.5 / 17 / 30)
**Evidencia:** 10.5 ×2 (products_screen:713, insights_panels:877), 11.5 ×6
(join_sheet:188, lista:530/1294, rates:175, insights:223, products:647),
19 (code_cells:162) y 20 (sala_viva:296) — la mayoría introducidos en
v42/v43. **Fix:** 10.5/11.5 → 11; 19/20 → 17 (título de sala y dígitos de
código mantienen peso/mono). **Excepción deliberada:** los 15 de
`cachea_sheet` y `lista:1283` se CONSERVAN — son el agrandamiento v42
pedido por el dueño (legibilidad de las cifras del Cálculo Cashea);
documentado aquí como excepción sancionada, no drift.

### B-8 · P3 — La hora del widget del launcher fallaba AA en ambos temas
**Evidencia:** `widget_colors.xml` — dark `#5F6672` sobre `#121417` =
3.19:1; light `#A1A1AA` sobre blanco = 2.56:1 (el preview del app_widgets
espeja el dark). **Fix:** dark → `#8A909B` (5.75:1), light → `#71717A`
(4.83:1), jerarquía muted conservada; preview espejado.

### B-9 · P3 — Padding de teclado DUPLICADO en dos hojas
**Evidencia:** `rates_screen.dart:257` (editor de tasa de par) y
`cuentas_pago_movil.dart:159` (alta de cuenta) añadían un `Padding(bottom:
viewInsets)` DENTRO de `showVeSheet`, que ya reserva el IME (v42): franja
muerta del alto del teclado sobre el pie. **Fix:** `Padding` interno fuera
en ambas (el chrome lo hace).

### B-10 · P3 — Filas tappable sin anuncio de botón
**Evidencia:** `products_screen.dart:521` (card de producto con
`GestureDetector` crudo) y `home_screen.dart:743` (recientes con `InkWell`
sin rol): TalkBack las leía como texto. **Fix:** `Semantics(button: true)`
con nombre real (producto; tienda · fecha).

## C · Dependencias, permisos y drift documental

### C-1 (D-2) · P3 — Comentario del gate citaba Flutter 3.47.4 (el CI pinnea 3.47.5)
**Fix:** `scripts/quality_gate.sh:6` actualizado.

### C-2 (D-3) · P3 — `mobile-design` con `computedHash` vacío en `skills-lock.json`
**Fix:** SHA-256 real del SKILL.md (`f66841ab…`), resto del lock intacto.

### C-3 (D-4) · P3 — Hueco en la serie HALLAZGOS: faltaba `HALLAZGOS_v39.md`
**Fix:** backfill desde la entrada v39 de `CHANGELOG_WARM.md` (patrón C-3
de v42), con nota de procedencia; ninguna bitácora reescrita.

## Verificado limpio (sin defecto, no se re-reporta)

39 dependencias con import real (lock coherente, sin rangos abiertos);
los 14 uses-permission del manifest con uso verificable (iOS Info.plist
OK); versión pubspec ↔ visible = build − 23 sin drift; ramas limpias
(main + v1.1.0-dp4-paridad); README/GUIA/MVP-CRUD ≡ realidad (sin drift
nuevo); 68 skills en `.agents/skills` ≡ lock ≡ «67 + README»; grep de
tokens/secretos en trackeados → 0; heatmap v43 y TOCTOU de sala
verificados reparados; kit Ve (VeChip/VeIconBtn/VeBtn) con Semantics y
golpe correcto; redirects y deep links del router sanos.

## Artefactos preexistentes verificados (no son defectos de v44)

- **«Vaciar» bajo la barra fija de la Lista:** el golden de lista es
  píxel-idéntico al comprometido en v43 — es el scroll pasando bajo la
  barra sticky (comportamiento estándar), no oclusión de UI.
- **Chips de PIN «rotados» en el golden de sala:** artefacto del entorno
  de goldens sin fuente emoji (los emojis se pintan como su nombre CLDR);
  idéntico en v43 y en dispositivo renderiza correcto. El header del
  visual_gate ya documentaba que el pixel-compare no aplica a la Sala.

## Revisión Goldfish final del diff (pre-push)

Goldfish de contexto fresco sobre el diff staged completo. Veredicto
inicial: RECHAZADO — dos bloqueantes introducidos por la propia ronda
(lo que analyze/414 tests no ven: lógica y layout). Corregidos y
re-verificados:

- **F-1 · P1** — El fix COD-6 mataba el ciclo de auto-refresco: en el
  callback del Timer, `_timer` conserva la referencia al timer DISPARADO
  (solo se anula en `_onNetChanged`), así que `_timer == null` era SIEMPRE
  falso y `_scheduleNext()` nunca rearmaba el ciclo normal. **Fix:**
  primera línea del callback `_timer = null;` (el timer que disparó ya no
  vive) — el guard `_timer == null` ahora discrimina de verdad entre éxito
  (rearma normal) y fallo (respeta el rápido de 60 s).
- **F-2 · P1** — El fix B-6 rompía el Wrap de chips de país:
  `Container(height: 44, alignment: center)` con ancho acotado expande al
  maxWidth (RenderPositionedBox solo shrink-wrapea con widthFactor) — cada
  chip ocupaba la línea entera. **Fix:** `alignment` fuera; el
  `Center(widthFactor: 1)` interno ya shrink-wrapea el ancho y llena los 44.
- **F-3 · P3** — WeekSpark: ramas Hoy/Ayer sin el espacio final del viejo
  `'Ayer '` y día en minúscula. **Fix:** separador común en las tres ramas
  y `.toUpperCase()` como las iniciales de las barras.

## Escalado al dueño (nuevo)

- **ESC-4** — El flujo de Releases está huérfano: el último tag es
  `v1.14.4-beta+47` (v22.4) y `build.yml` solo publica Release con
  `refs/tags/v*` — 16 rondas sin Release, mientras README §«Cómo hacer una
  release» documenta el tagging y la pantalla Actualizaciones (canal dev)
  lee Releases. **Decisión del dueño:** (a) retomar el tagging por ronda
  (`git tag v1.18.0-beta+NN` + push del tag) o (b) actualizar README y
  Actualizaciones al mecanismo real (artefactos de Actions por push). No
  se toca por iniciativa propia: es decisión de producto.
- **ESC-5** — Legados de pago en COP/MXN (pre-v44) no tienen tasa guardada
  para normalizarse a USD en el getter; si el dueño quiere migración
  retroactiva hay que definir la política por escrito (¿tasa de qué día?).
