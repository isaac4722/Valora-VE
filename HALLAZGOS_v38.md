# HALLAZGOS v38 — Revisión Goldfish (escritura · código · visual) + rescate del prototipo

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-03 · **Versión:** 1.18.0-beta+62 · visible 39
**Alcance:** ronda de contexto fresco (3 Goldfish en paralelo: escritura es-VE ·
código/completitud · visual HTML↔app) y Elephant aplicador. El prototipo de
referencia es el kit HTML integral (15 pantallas) del dueño; el estilo manda
en el app V37 (zinc plano, 4 tamaños, sin sombras), el prototipo aporta
gestos y piezas.

---

## A · Código (con prioridad de severidad)

### A-1 · P0 — El SSE nunca actualizaba una tasa
- **Evidencia:** `lib/state/app_state.dart` (ingesta del stream, antes de v38):
  `sources['$e.key'] = entry`. En Dart, `'$e.key'` interpola el `MapEntry`
  COMPLETO y le pega el literal `.key`: la clave era
  `MapEntry(ves-bcv: Instance of …).key`.
- **Cadena de efecto:** `mergeSseSources` fusionaba por esa clave basura →
  `setRateBoard` purgaba la fuente (`RateSource.of(id) == null`) → el stream
  entraba, nada cambiaba y `fetchedAt` se refrescaba igual: el sello decía
  «hace instantes» con tasas viejas (el «m8 residual» de HALLAZGOS_v36).
- **Fix:** `normalizeSsePayload()` pura en `lib/data/board.dart` (ids no
  String fuera, payloads no Map fuera, tasas ≤ 0 fuera — la misma política
  de `RateEntry.tryParse`) + 3 tests en `test/board_test.dart` (payload
  real, basura fuera, normalizar→fusionar→sobrevive la purga).
- **Archivos:** `lib/state/app_state.dart`, `lib/data/board.dart`,
  `test/board_test.dart`.

### A-2 · P2 — Héroe de Inicio podía lanzar sobre null
- **Evidencia:** `home_screen.dart` usaba `store.board.fetchedAt ?? e!.updatedAt`
  con un guard que solo protegía el caso manual: una tasa manual guardada
  bajo un id NO manual (respaldo importado con tablero vacío) tumbaba la
  tarjeta héroe.
- **Fix:** fallback honesto `?? e?.updatedAt ?? DateTime.now()`.

### A-3 · P2 — `setState` tras desmontarse en el checkout
- **Evidencia:** `checkout_modal.dart`: el último `if (!mounted)` era ANTES
  del `await saveTicketFile(...)` (IO de disco); el `setState` podía correr
  con el modal desmontado.
- **Fix:** guardia `if (!mounted) return;` tras el await.

### A-4 · P2 — El aviso de meta de precio caía a Inicio (F11 a medias)
- **Evidencia:** `notifications.dart` `routeForPayload` no mapeaba
  `valorave-threshold` (los avisos de meta usan tag `valorave-<kind>` con
  kind `threshold`): caía al `_ => '/'`.
- **Fix:** `valorave-threshold` → `/productos` + fila en
  `docs/NOTIFICACIONES.md` §5.

### A-5 · P2 — `/sala-viva` fuera del set de deep links web
- **Evidencia:** `app_router.dart` `kDeepLinkRoutes` no la incluía pese a ser
  ruta top-level (v18.0): una recarga web a la sala viva caía a `/`.
- **Fix:** añadida al set + comentario de cabecera del router al día
  (shell 5 pestañas + 8 ramas; la constancia NO es ruta).

### A-6 · P2 — «Preciso» (6 decimales) no existía en Ajustes
- **Evidencia:** la píldora del conversor alterna 2↔6, pero los chips de
  Ajustes eran solo `[2, 3, 4]`: tras usar «Preciso», Ajustes mostraba
  NINGÚN chip seleccionado.
- **Fix:** chip «Completo» (6) añadido a la fila de precisión de Ajustes
  (`settings_screen.dart`); GUIA §35 vuelve a ser verdad.

### A-7 · P2 — Código muerto de features retiradas
- **Evidencia:** con 0 referencias en producción: recientes y notas del
  conversor (`pushRecentConversion`, `readRecentConversions`,
  `clearRecentConversions`, `readConversionNotes`, `writeConversionNotes`),
  `setNumMode` (la UI se retiró en v34), `quickAmounts`,
  `quickAdjustments` + helpers, `edgeName`, `kSeedBoardNote`.
- **Fix:** eliminados junto con sus tests (los que solo los mantenían
  vivos). `Settings.numMode` y `RecentConversion` PERMANECEN como legado
  de persistencia (round-trip de respaldos viejos).
- **Archivos:** `lib/data/store.dart`, `lib/core/currencies.dart`,
  `test/store_test.dart`, `test/currencies_test.dart`.

### A-8 · CONTEST — «hace instantes» NO se cambia a «hace un instante»
- El Goldfish de escritura lo propuso (P3); se CONTESTA: la etiqueta exacta
  «hace instantes» es un criterio de aceptación EXPLÍCITO del dueño en
  HALLAZGOS_v37 (C-1) y `test/fmt_test.dart` la fija. Intacta.

### A-9 · FALSA ALARMA del entorno — workflows «corruptos»
- Las lecturas locales de `ci.yml`/`build.yml` mostraban
  `branches: ain, …` (falta «[m») de forma INTERMITENTE. La verificación
  contra GitHub API (fuente autoritativa) muestra ambos archivos
  PERFECTOS (`[main, …]`). Es un artefacto de lectura del sandbox, no un
  bug del repo. Lo real y aplicado: el CI duplicaba `pub get` (el gate ya
  lo corre) y el paso decía «auditoría UI» — deduplicado y renombrado a
  «auditoría del contrato».

---

## B · Escritura es-VE (28 hallazgos, todos aplicados salvo A-8)

### P1 (errores evidentes)
1. Plurales sin condicional → «1 ítems · 1 unidades · 1 monedas» en el
   checkout, «1 personas» en reparto y sala. Ahora condicionales reales
   (el patrón que Insights ya usaba). `test/widgets_test.dart` actualizado.
2. Tickets citaba controles inexistentes («Checkout · Añadir foto») →
   «Finalizar compra · Foto del ticket» (los nombres reales).
3. «vuelve a intentar» → «vuelve a intentarlo» (scanner y roi_scanner).

### P2 (terminología)
4. «Agregar»/«Añadir» → «Agregar» (29 vs 6; tests de App Widgets al día).
5. «carrito» → «lista» en textos de usuario (la pantalla se llama Lista).
6. Nomenclatura del módulo de precios → «Productos» (acción rápida de
   Inicio y golpes del command palette; «catálogo» queda solo en prosa).
7. «Pago móvil» → «Pago Móvil» (chip del alta; test al día).
8. «Modo Cachea» → «Modo Cashea» (la marca real que el propio descargo
   de la hoja ya citaba).
9. Validación en tres formas → una: «Escribe nombre y precio válidos (> 0)».
10. «Modo offline activo» → «Modo sin conexión activo» (Ajustes evita el
    anglicismo).

### P3 (pulido)
11. «ej.» → «p. ej.» en placeholders y hints de Productos/CSV.
12. «Archivo respaldo inválido» → «Archivo de respaldo inválido».
13. «registro(s)» → condicional «registro/registros».
14. «Sin precio igual se crea…» → «Si no registras precio, igual se crea…».
15. «Regístrale precio primero» → «Regístrale el precio primero» (3 sitios).
16. Cabecera CSV «Items» → «Ítems».
17. «La tasa movió…» → «La tasa se movió…» en avisos (spike/daily).
18. «Euro Oficial» → «EUR Oficial» (misma fuente, un solo nombre; el
    sidebar ya usaba `convSourceNames`).
19. «Meta de tasa paralelo» → «Meta de tasa Paralelo» · «Brecha BCV↔paralelo»
    → «Brecha BCV ↔ Paralelo».
20. «grupos lejos» → «grupos lejanos» (transporte Servidor).
21. «Leídas» → «Leídos» (el concepto es «avisos», masculino).
22. Placeholder «ABC123» → «ABCDEF» (la regla dice «6 letras»).
23. «PAGADO (AJUSTADO)» → «MONTO PAGADO (OPCIONAL)» (lo que el campo pide).
24. Tip «Elegir fecha» → «Fecha» (el segmento real se llama así).
25. «Buscando tasa…» → «Buscando tasas…» (mismo estado que Inicio/Tasas).
26. Onboarding: fuentes con nombre completo en tour y bienvenida
    («BCV, paralelo, TRM, Banxico y Banco Central de Brasil»).

---

## C · Rescate visual del prototipo (app primero)

Dirección: la piel del app V37 (zinc plano Linear/Vercel, hairlines,
4 tamaños, HOJA sin cajas) es la que manda; del kit HTML se rescatan
PIEZAS y GESTOS, repintados con tokens del app. Nada de menta, nada de
gradientes, nada de sombras (los tells del kit quedan fuera por diseño).

### C-1 · RESCATADO-ALTO — Píldora de versión con punto (Más)
- El kit cierra su pantalla Más con una píldora `.version-tag` con status
  dot; el app tenía un texto suelto. Ahora: píldora hairline radio 999 +
  `LiveDot` neutro + `labelCaps(11)`.
- **Archivo:** `more_screen.dart`.

### C-2 · RESCATADO-ALTO — Divisores verticales entre KPIs
- Las métricas del kit se separan con `border-left` (`.metric`); las filas
  KPI del app usaban solo aire. Ahora: hairline 1 px al 55 % entre cifras.
- **Archivo:** `insights_panels.dart` (`KpiRow`).

### C-3 · RESCATADO-ALTO — Calendario de devaluación legible y vivo
- Número del día DENTRO de la celda (tinta por luminancia del relleno real:
  contraste AA sin inventar tonos), punto 3.5 px en el peor día del período
  (el `.day.max:after` del kit) y toque→hoja Ve con el % del día (el gesto
  del kit, en lenguaje del app; `onDayTap` permite redirigir).
- **Archivo:** `insights_panels.dart` (`HeatmapCalendar`).

### C-4 · RESCATADO-MEDIO — Plan Cashea completo en tiles
- El kit muestra las cuotas como grid 3-col (`.installments`); la hoja del
  app solo decía «N cuotas de X». Ahora: tiles «Inicial + Cuota i» con la
  cifra de cada pago (0 % interés → todas iguales), fondo `muted` HOJA sin
  borde, caption 11 + cifra 13.5 tabular; la hoja ahora scrollea (12 cuotas
  ya caben). Bloque de propina/Añadir sin cambios.
- **Archivo:** `cachea_sheet.dart`.

### C-5 · RESCATADO-MEDIO (consistencia) — Legal en lenguaje Ve
- Era la única pantalla fuera del sistema: AppBar Material + Cards que el
  tema disuelve (texto suelto sin jerarquía). Ahora `PushScreen`
  (cabecera hairline + vuelta 44) y secciones delineadas (superficie +
  hairline + radio 12, el patrón de la intro de Análisis).
- **Archivo:** `legal_screen.dart`.

### C-6 · NO RESCATADO (ya existía o contradice el sistema)
- Gradientes de `.rate-card`/`.more-feature` y acentos menta.
- Tooltip flotante + crosshair del gráfico (el app lo resolvió mejor con
  scrub + panel del día).
- Papel de recibo dashed (el checkout usa LedgerRow y PDF real; el dashed
  queda donde es semántico: VeChip dashed y tickets).
- Grid 2×2 de Más (retirado por orden del dueño en v30; volver es retroceder).
- Caja dashed del código de sala (ya hay código mono 30 px + QR + PIN).
- Teclado 3×4, switches, steppers, segmentados, quick-actions, bottom-nav,
  empty states: ya viven en el app (VeKeypad, VeToggle, VeStepper,
  VeSegmented, VeEmpty…).

---

## D · Drift documental y completitud (todo aplicado)

1. `pubspec.yaml`: cabecera clavada en «beta+59 · v36» con `version:
   beta+61` → cabecera v38 + bump a `1.18.0-beta+62` (visible 39).
2. `lib/core/version.dart`: comentario describía «ronda v34» con valor '38'
   → comentario v38 + valor '39'.
3. README: Historial SÍ vive en Más (desde v36/F3); Conversor sin
   notas/recientes (fuera v34) y precisión Redondeo/Preciso; Lista sin
   plantillas (fuera v29) y «Modo Cashea».
4. GUIA: versión descrita v38; precisión (chips 2/3/4 + «Completo»);
   suite 383 tests.
5. MVP-CRUD (fuente de verdad): fila `ShoppingTemplate` fuera; recientes
   como legado; §9 de Inicio/Conversor/Lista reescrito a la realidad
   v34–v37.
6. `docs/NOMENCLATURA_TASAS.md` §5: la hoja ya muestra TODAS las fuentes
   directas del par (`_sourcesForPair`, v37), no `plan.sourceIds`.
7. `docs/NOTIFICACIONES.md`: fila `valorave-threshold` → `/productos`; §7
   ya no niega las alarmas exactas (v36 las usa SOLO para el recordatorio).
8. Bitácora: cierre tardío de v34 en WARM (no existía en ningún nivel);
   línea v38 en hot; rotación warm→cold aplicada (v26 → hito propio).
9. CHANGELOG: hot con 6 versiones (política: 3) → v38/v37/v36 en hot y
   v34..v31 a WARM; transposición v29/v30 reparada; COLD reordenado por
   número de build (bloques v19.10/v22.1/v21.x habían quedado fuera de
   sitio por el script viejo que partía entradas).
10. `scripts/quality_gate.sh`: paso 4/4 — drift de versión
    (cabecera pubspec ↔ `version:` ↔ visible = build − 23), el mismo error
    que mordió dos veces.

---

## Verificación

- `flutter analyze` (3.47.4): **0 issues**.
- Suite completa: **383/383 verdes** (381 + 3 del SSE − 1 del código
  retirado).
- `quality_gate.sh`: VERDE (con el nuevo paso de drift).
- Versión 1.18.0-beta+62 · visible 39.
