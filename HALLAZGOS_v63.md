# HALLAZGOS v63 · Ronda Goldfish diaria (3 auditorías fresh-context)

Encargo: ronda EGM diaria — Goldfish read-only ×3 (código/lógica ·
GUI/accesibilidad · config/docs) sobre HEAD d5c5320 (v62), Elephant
aplica todo lo aplicable, cierre con gate. Gate: `flutter analyze` 0 ·
**611 tests** (596 + 15 nuevos de v63) · `quality_gate.sh` VERDE · gate
visual VLM LIMPIO (16/17 goldens idénticos píxel a píxel + el de Sala
regenerado determinista). 19 hallazgos: **cero de severidad ALTA** (la
base v62 sigue sólida) · 7 MEDIA + 12 BAJA · **18 aplicados + 1 escalado
al dueño**.

## A. Hallazgos de código/lógica (Goldfish A)

- **GF-A1 · [MEDIA] Desmarcar un ítem en sala no limpiaba «marcó X» en
  los demás pares.** El diff del controlador emitía `checkedBy: null`,
  `sanitizePatch` saltaba los valores nulos y el anfitrión aplicaba y
  retransmitía el parche SIN el borrado: divergencia §6 (el autor ve el
  ítem limpio; el resto conserva la atribución). `room_transport.dart`
  `sanitizePatch` + `room_controller.dart` diff. **APLICADO:** la clave
  PRESENTE con null es un borrado (→ `''`) en el protocolo y el emisor
  viaja con `''` (el lenguaje del clear); `applyRemoteRoomEvent` ya
  interpreta `''`. Tests del sentido CLEAR en `test/v63_test.dart`.
- **GF-A2 · [MEDIA] El Modo offline ELEGIDO no cubría el cargador
  histórico del Conversor (y `preferLocal` no era local-ÚNICO).** Con
  «Modo offline» encendido y red disponible, `_loadHistoric` consultaba
  APIs igual (miraba el estado de red, no la opción — v17.2 promete
  «NO consulta ninguna API»); y `rateOn(preferLocal:)` es local-PRIMERO:
  sin punto local salía a la serie remota igual. `converter_screen.dart`
  + `history_api.dart`. **APLICADO:** guarda doble en `_loadHistoric` y
  `_diasRemotos` (`settings.offlineMode || offlineNet`) y nuevo parámetro
  `localOnly` en `rateOn` — con la opción ELEGIDA jamás dispara la serie
  remota (sin punto local → «sin tasa» honesto). Test de contrato en
  `test/v63_test.dart`.
- **GF-A3 · [MEDIA] «Promedio» de COP moría en «sin tasa» en
  Ayer/Fecha — y la primera corrección quedó en un API sin consumidores.**
  El contexto histórico solo siembra `ves-avg`, no su gemelo `cop-avg`;
  la ruta REAL del Conversor (`plan()`/`unitsPerUSD`) mataba el puente
  en el early-exit `r <= 0` (la rama ves-avg estaba DESPUÉS). El
  Goldfish FINAL lo pescó: `activeRate` no tiene consumidores en
  producción. `currencies.dart` + `converter_screen.dart`. **APLICADO
  (3 capas):** ramas de promedios DERIVAN de operandos ANTES del
  early-exit en `unitsPerUSD` (ves-avg + gemelo cop-avg, con operandos
  0 → null, jamás inventa); `activeRate` suma su rama cop-avg; y
  `_loadHistoric` siembra `cop-avg` con la Regla 4. Test sobre la ruta
  que corre (`unitsPerUSD`/`plan`/`toUSD`) en `test/v63_test.dart`.
- **GF-A4 · [BAJA] El tope de gasto se saltaba en silencio cuando la
  divisa del ÍTEM no tiene tasa.** `itemUsd <= 0` → `'add'` mudo: §9
  promete el pop-up y «no se puede medir» se callaba. `lista_screen.dart`
  `_preguntarSobreTope`. **APLICADO:** aviso honesto «No se pudo medir el
  tope» con las MISMAS tres salidas (agregar igual · editar · cancelar);
  el caso gratis (raw 0) sigue entrando mudo.
- **GF-A5 · [BAJA] `RateEntry.copyWith` no podía limpiar
  `usdDerivedRate`: la derivada vieja sobrevivía a su pata muerta.**
  `copyWith(usdDerivedRate: null)` conservaba (patrón `??`) y una arista
  EUR sin pareja arrastraba la derivada del ciclo anterior (JSON de
  trazabilidad que miente). `models.dart` + `board.dart`. **APLICADO:**
  bandera `clearUsdDerivedRate` en el kit y `mergeRegionBlocks` limpia
  cuando la pata no vive (recalcula cuando vive — Regla 1 intacta).
  Tests de copyWith y fusión en `test/v63_test.dart`.

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **G-B1 · [MEDIA] Los TextButton de diálogo medían ~40 px de golpe.**
  Filled/Outlined tenían el piso 44 (§9) pero `textButtonTheme` no:
  todas las acciones de diálogo (Vaciar, Cerrar sala, zona de peligro)
  quedaban bajo el piso del producto. `theme.dart`. **APLICADO:**
  `minimumSize: Size(64, 44)` — una línea cubre ~28 sitios. Test en
  `test/v63_test.dart`.
- **G-B2 · [MEDIA] El estado vivo del héroe de Inicio era mudo para
  TalkBack (residual de G5 en archivo no barrido).** El spinner de
  frescura y el título «Buscando tasas…»/«Sin tasa todavía» no
  anunciaban nada — es el dato más importante de la app.
  `home_screen.dart`. **APLICADO:** `Semantics(liveRegion)` ×2 (spinner
  con label «Actualizando tasas…», título vivo).
- **G-B3 · [MEDIA] La casilla del renglón compartido de Sala era anónima
  — y el «arreglo» inicial fue un no-op.** `VeCheckbox(value:)` sin
  label en `sala_viva.dart` (gemelo de G4 v62)… pero el Goldfish FINAL
  descubrió que **el parámetro `label` del kit era MUERTO** (nunca llegaba
  al Semantics — también en la Lista). `controls.dart`. **APLICADO:**
  `Semantics(label:)` en `VeCheckbox.build` + `label: 'Marcar …'` en
  Sala; test de semántica con `find.bySemanticsLabel` en
  `test/v63_test.dart` (el que habría atrapado el no-op).
- **G-B4 · [MEDIA] La hoja de modos de Unirme iba a ras del borde físico,
  sin SafeArea.** Única hoja viva fuera del chrome `showVeSheet`: la
  última fila de modo y la nota de seguridad quedaban bajo la zona de
  gesto. `join_screen.dart`. **APLICADO:** `useSafeArea: true` — el
  `DraggableScrollableSheet` conservó su padding (verificado por el
  Goldfish FINAL: mismo chrome que `showVeHalfSheet`).
- **G-B5 · [BAJA] El contorno discontinuo del tile «Agregar foto» de
  Tickets medía ~2.2:1 (residual de G8).** **APLICADO:** token `input`
  (≥3:1), mismo patrón del contorno del finde v62 (`tickets_screen.dart`).
- **G-B6 · [BAJA] VeBars, VeDonut y Settle animaban sin guard de
  «quitar animaciones» (residual de G10, piezas sin uso en producción —
  profiláctico).** **APLICADO:** guard en las tres (`charts.dart`,
  `ui.dart`) — gráfico nace en su valor final, Settle entrega el hijo
  directo.
- **G-B7 · [BAJA] El alta de producto no encadenaba el IME — y la
  primera corrección hacía que Enter abriera el ESCÁNER.** Sin
  `onSubmitted`, «Listo» solo cerraba el teclado; pero `nextFocus()`
  genérico recorre el árbol COMPLETO y caía en el VeIconBtn del escáner
  (¡Enter disparaba la cámara!) y en el selector de moneda, sin llegar a
  la tienda. El Goldfish FINAL lo verificó con sonda de foco.
  `product_sheet.dart`. **APLICADO:** FocusNodes EXPLÍCITOS
  nombre → código → tamaño → precio → tienda → `create()` (molde
  `item_editor.dart`), escáner y moneda fuera de la cadena; dispose de
  los 5 nodos.
- **G-B8 · [BAJA] «Ticket adjunto» no se anunciaba en vivo (residual de
  G5).** **APLICADO:** `Semantics(liveRegion)` en el texto de éxito
  (`checkout_modal.dart`, patrón v54/v62).
- **G-B9 · [BAJA] El punto de notificación del `VeIconBtn` no llegaba al
  árbol semántico.** TalkBack decía el mismo «Avisos» con y sin
  pendientes. `controls.dart` + `home_screen.dart`. **APLICADO:**
  parámetro `dotLabel` que REEMPLAZA el label (el FINAL validó el
  reemplazo también en Tooltip; la primera versión concatenaba y
  duplicaba) — Inicio pasa «Avisos, hay avisos sin leer». Tests
  positivo/negativo en `test/v63_test.dart`.

## C. Hallazgos de config/docs/estructura (Goldfish C)

- **D-C1 · [MEDIA] La Privacidad del README seguía sin declarar el host
  del canal de actualizaciones (api.github.com).** Misma clase que D1
  v62 (PTAX): el doc negaba por omisión el único contacto de red que no
  es API de tasas (`github_releases.dart:277`). **APLICADO:** línea
  honesta en Privacidad (comprobar y descargar Releases, anónimas, sin
  credenciales).
- **D-C2 · [BAJA] Colisión de build number entre la rama activa y la
  experimental kotlin — ESCALADO AL DUEÑO.** `origin/experimental/v1.1.0-dp4-paridad-kotlin`
  vive con `1.20.0-beta+86` mientras la activa iba en `+86` (hoy `+87`):
  si la kotlin se fusiona o publica, colisiona `versionCode` y el
  drift-checker del gate no lo ve (compara solo el checkout). **Es una
  decisión de producto del dueño:** o renumerar la kotlin a build ≥ 88
  al retomarla, o documentarla como archivo muerto. Pendiente de su
  palabra — nada se toca en esa rama desde aquí.
- **D-C3 · [BAJA] Rótulo huérfano «Semillas del catálogo VE» en
  `models.dart`** — v59 retiró las semillas y el comentario seguía
  contando una sección inexistente. **APLICADO:** línea de historia
  (el libro nace VACÍO, §2) sin numeración activa.
- **D-C4 · [BAJA] El manifest justificaba `NEARBY_WIFI_DEVICES` con el
  mecanismo equivocado** (el broadcast UDP del WiFi local no exige ese
  permiso — lo pide Nearby WiFi-Direct en API 33+). **APLICADO:**
  comentario fiel al código; el permiso en sí ya estaba bien pedido.
- **D-C5 · [BAJA] El relay `lista-sync` no declaraba `engines` y su
  README exige Node ≥ 23.6** (npm arrancaba feliz en Node ≤ 22 y el
  relay moría al primer arranque). **APLICADO:** `"engines": {"node":
  ">=23.6"}` en `package.json`.

## D. Gate visual (3.5 · VLM)

- **D-VLM (LIMPIO):** 16/17 goldens idénticos píxel a píxel tras la
  ronda (el toque GUI no alteró la gramática del sistema) y el golden de
  Sala regenerado **determinista**: seam `code:` en `RoomController.create`
  + harness hornea `ABCD2345` — verificado byte a byte entre 3
  regeneraciones (antes el RNG masca el pixel-compare; hallazgo BAJA del
  Goldfish FINAL). VLM sobre Inicio/Lista/Sala: LIMPIA (la observación
  de Lista es el diseño v25 documentado: barra sólida que tapa el scroll,
  ya aceptada en v62).

## E. Cobertura de tests nueva (test/v63_test.dart · 15)

1. `sanitizePatch`: checkedBy null presente → `''` (GF-A1).
2. `sanitizePatch`: `''` sigue siendo clear y un nombre pasa (GF-A1).
3. `applyRemoteRoomEvent`: parche con `checkedBy ''` limpia el «marcó»
   (GF-A1, extremo a extremo del store).
4. `activeRate` deriva cop-avg en contexto histórico sin sembrar (GF-A3).
5. Un solo operando vivo → promedio del vivo (Regla 4, GF-A3).
6. Sin operandos → 0 (el promedio no inventa, GF-A3).
7. `unitsPerUSD`/`plan`/`toUSD` en la ruta REAL del conversor sin sembrar
   la clave (GF-A3, el test que pedía el Goldfish FINAL).
8. `rateOn` con `localOnly` jamás toca la serie remota (GF-A2).
9. `copyWith(clearUsdDerivedRate:)` limpia de verdad y el null sin
   bandera conserva (GF-A5).
10. `mergeRegionBlocks`: eur sin pata viva → derivada limpia (GF-A5).
11. `mergeRegionBlocks`: pata viva → derivada recalculada (GF-A5).
12. TextButton del tema mide ≥ 44 (G-B1).
13. `VeCheckbox` anuncia su ítem (`Marcar Café`) (G-B3).
14. `VeIconBtn` con `dotLabel` reemplaza la etiqueta semántica (G-B9).
15. `VeIconBtn` sin `dotLabel` queda como siempre (G-B9).

## F. Proceso del FINAL (revisión del diff antes de subir)

- Goldfish FINAL ronda 1: **NO APTO** — 4 MEDIA (G-B7 rompía el flujo;
  GF-A3 en API sin consumidores; G-B3 parámetro muerto; GF-A2 fuga de
  red) + 1 BAJA (golden aleatorio). Las 4 correcciones aplicadas en el
  punto correcto del código.
- Goldfish FINAL ronda 2: **APTO PARA SUBIR** — verificación punto por
  punto, determinismo del golden comprobado empíricamente (hash idéntico
  entre regeneraciones), sin regresiones en el reorden de `unitsPerUSD`,
  `analyze` 0 · 611 tests · es-VE y contrato AGENT.md intactos.
  Residual no bloqueante registrado: test de widget del encadenado G-B7
  para una ronda futura.
