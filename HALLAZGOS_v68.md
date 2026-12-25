# HALLAZGOS v68 · Ronda Goldfish diaria

Encargo: ronda EGM diaria 2026-12-25 (trace …202612251200) — Goldfish
read-only ×3 (código/lógica · GUI/accesibilidad · config/docs/estructura)
sobre el hot v67, HEAD `1de6624` (1.19.0-beta+91 · 633 tests). Las rondas
12-22/12-23/12-24 de este job quedaron cerradas por otras sesiones
(v63-v67); la de hoy estaba abierta y se ejecutó completa. Cruce contra
HALLAZGOS_v67 (y el historial v61-v66): **15 ítems → 14 aplicados + 1
escalado al dueño por escrito** (GF-C12) — los 2 últimos los pescó el
Goldfish FINAL del diff (GF-A6, misma familia del GF-A1) y se aplicaron
al tiro, precedente v63. Severidad de los 15: **0 ALTA · 6 MEDIA ·
9 BAJA**. Gate: `flutter analyze` 0 · **637 tests** (633 + 4
nuevos de v68) · `quality_gate.sh` VERDE · gate visual VLM: los 17
goldens — solo cambian `vg_movil_mas*` por el pie de versión 69 (VLM
LIMPIO ×2; los otros 15 byte-idénticos al hot v67).

## A. Hallazgos de código/lógica (Goldfish A)

- **GF-A1 · [MEDIA] Cinco gemelos del GF-A2b v67 disponían sus
  controllers mientras la ruta aún animaba la salida.** El future de
  `showDialog`/`showModalBottomSheet` resuelve ANTES de que termine la
  transición de salida (mismo diagnóstico que v67 arregló SOLO en
  `_RecordEditDialog`): «used after being disposed» en debug, oyentes
  perdidos en release. Puntos: `_askValue` de meta de tasa
  (`settings_alertas.dart`), `_abrirAlta` de tasa propia
  (`settings_sections.dart`, además disponía un `ValueNotifier` en uso),
  `_renameDialog` (`sala_viva.dart`) y los dos «Código a mano»
  (`lista_screen.dart` y `product_sheet.dart` `scanBarcode`).
  **APLICADO:** `VeDisposeOwner` NUEVO en el kit (`ui.dart`) — dueño del
  ciclo de vida que dispone al desmontarse la ruta de verdad (tras la
  animación de salida); los 5 puntos lo envuelven y pierden el dispose
  pos-pop.
- **GF-A2 · [BAJA] El invitado «Cerca» (Nearby) seguía descubriendo
  endpoints toda la sesión** tras conectar (radio/batería; sin daño
  funcional por el guard `_joined`) — gemelo del GF-A4 v67 (WiFi) en el
  transporte que quedó atrás. `nearby_hub.dart` `onConnectionResult`.
  **APLICADO:** `stopDiscovery()` en la rama `CONNECTED` (en la vía
  `dial()` `_scanning` es false y el guard de `stopScan()` lo bloqueaba).
- **GF-A3 · [BAJA] `showManualPairEditor` jamás disponía su
  TextEditingController** — fuga por cada edición de «Tasa manual del
  par» (`rate_sheet.dart`). **APLICADO:** el contenido de la hoja es dueño
  del ciclo de vida con `VeDisposeOwner` (mismo molde GF-A1).
- **GF-A4 · [BAJA] `updateRecord`/`deleteRecord` no reevalúan `metSince`**
  — editar el récord vigente hacia arriba de la meta o borrarlo dejaba el
  estado «bajo meta» rancio toda la sesión (el único sanador era el alta
  o la tarea horaria de WorkManager; la cifra en pantalla era correcta).
  **APLICADO:** `_editRecord` y `_confirmDeleteRecord` de la ficha
  invocan `checkProductTargets` tras la mutación — el mismo camino del
  2º plano, en try/catch como `_submitPrice`.
- **GF-A5 · [BAJA] El comentario de `main.dart` prometía un
  «zone-guarded» que no existe** (drift doc↔código: la frontera global
  de errores se retiró en v55 junto al talker; cero
  `runZonedGuarded`/`FlutterError.onError` en lib/). **APLICADO:** el
  comentario cuenta la verdad (seam de pruebas `documentsDir` + nota de
  la retirada v55). Restaurar la frontera global queda como decisión del
  dueño, no como fix silencioso.

- **GF-A6 · [BAJA] Dos gemelos MÁS del patrón «dispose pos-pop», pescados
  por el Goldfish FINAL del diff** (fuera del alcance de las 3 auditorías:
  el diálogo «Servidor SSE en vivo» de Ajustes — `settings_screen.dart`
  `_askSseUrl` disponía tras el await — y la hoja «Editar compra» del
  Historial — `history_screen.dart` disponía en `whenComplete`, que
  resuelve en el pop igual que el future). **APLICADO AL TIRO**
  (precedente v63: los hallazgos del FINAL entran en la ronda):
  `VeDisposeOwner` en ambos.

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **GF-B11 · [MEDIA] Actualizaciones: los RESULTADOS de la comprobación
  eran mudos para TalkBack** — «Buscando…» sí anunciaba (v65 G-B2) y
  después silencio: «No se pudo comprobar», «Hay una actualización»,
  «Estás al día», «Aún no hay Releases legibles» y el subtítulo de
  descarga interrumpida cambiaban sin anuncio. **APLICADO:**
  `Semantics(liveRegion: true)` en los 4 títulos y en el subtítulo de la
  fila de descarga (patrón del gemelo `_TarjetaCargando`, solo el texto).
- **GF-B12 · [MEDIA] Ficha de producto: dos gemelos de aviso mudos** —
  `_priceError` (error del formulario «Registrar precio») y
  `_barcodeWarn` (la ÚNICA señal de que el código de barras duplica un
  producto); sus gemelos del mismo archivo ya lo llevaban (B3 v61,
  GF-B2 v67). **APLICADO:** liveRegion en ambos, solo el texto.
- **GF-B13 · [MEDIA] El `RateHealthBanner` aparecía y cambiaba de
  mensaje en silencio** — el aviso de honestidad de datos (§5) vive sobre
  TODAS las tabs y conmuta 3 mensajes dinámicos sin Semantics (v41 VIS-21
  solo arregló el golpe de «Reintentar»). **APLICADO:** liveRegion en el
  `Text` dentro del widget — un punto cubre los 3 estados y todos los
  usos.
- **GF-B14 · [MEDIA] Los 3 sliders de umbrales de alertas eran anónimos
  para TalkBack** («Brecha Dólar BCV ↔ USDT», «Cambio diario», «Subida de
  producto» — se anunciaban «35 %, slider» sin QUÉ ajustan; WCAG
  4.1.2/1.3.1). **APLICADO:** `Semantics(label: titulo)` en `_UmbralRow`
  — un punto cubre los tres usos.
- **GF-B15 · [BAJA] Cambiar de período era mudo en Historial calendario y
  Constancias** — el mes activo (`converter_history.dart`) y el rótulo
  del período + scope (`statement_screen.dart`) re-renderizaban sin
  anuncio (las celdas sí anuncian su estado). **APLICADO:** liveRegion en
  el texto del mes y del período del documento (cubre scope
  Mensual→Trimestral→Anual).

## C. Hallazgos de config/docs/estructura (Goldfish C)

- **GF-C10 · [MEDIA] GUIA §8: el desglose de «633 tests» atribuía mal las
  rondas** — el fix GF-C7 de la v67 congeló una cifra internamente falsa:
  la base «596» ya incluye los 9 de v62 y faltaban el guardián de la v64
  (1) y la v65 (11, no 3); la suma cuadraba en 633 por compensación.
  Cadena real verificada contra CHANGELOG/PROGRESS: 587 → 596 → 611 →
  612 → 623 → 630 → 633. **APLICADO:** GUIA §8 con la cadena correcta y
  **nota de corrección en HALLAZGOS_v67 §C (GF-C7)** — precedente
  GF-C6/v67: la cuenta del registro se armoniza antes del push.
- **GF-C11 · [BAJA] NOMENCLATURA §5bis: el ejemplo de puente «EUR → USD»
  quedó atrás de la arista directa `eur-usd` (v58)** — el doc decía que
  el par se calcula en dos tramos por VES; el catálogo tiene la arista
  directa «Euro BCE» desde v58. **APLICADO:** ejemplo real sin arista
  (`BRL → MXN` por puente USD) + nota de la directa EUR-USD con la fuente
  por defecto `eur-ves-oficial`.
- **GF-C12 · [BAJA] PROGRESS_COLD: hitos por encima del tope «10 líneas
  por sección»** («Hito 2026-11» 41 líneas, «Hito 2026-12» 84 — las
  entradas bajaron de WARM línea a línea sin compresión mensual). Sin
  duplicación entre niveles (fronteras limpias). **ESCALADO AL DUEÑO POR
  ESCRITO:** Cold es append-only («nunca reescribir entradas») — la
  compresión de secciones ya escritas exige orden expresa suya; sin ella
  el registro queda como está.

## D. Gate visual (3.5 · VLM sobre los 17 goldens)

- **D-VLM (LIMPIO):** los goldens regenerados tras la ronda cambian SOLO
  en `vg_movil_mas.png` y `vg_movil_mas_dark.png` (pie de versión
  «ValoraVE 69») — ambos **LIMPIO con VLM** (tipografía, jerarquía,
  contraste y hairlines consistentes, sin slop); los otros 15 son
  byte-idénticos al hot v67 (rondas previas ya pasaron el gate). Los
  cambios de esta ronda son Semantics/dispose: ningún pixel de UI distinto
  del pie de versión, como esperaba el análisis previo.

## E. Cobertura de tests nueva (test/v68_test.dart · 4)

1. GF-A1: `VeDisposeOwner` dispone al desmonte de la ruta, NO en el pop
   (regresión del patrón v67-class: pop → pump → vivo; pumpAndSettle →
   dispuesto).
2. GF-A4: récord bajo meta (5) editado a «15» → `metSince` rearmado a
   null vía `checkProductTargets` tras `updateRecord` (flujo real del
   diálogo).
3. GF-B13: `RateHealthBanner` anuncia su mensaje con liveRegion (flags
   del nodo de Semantics).
4. GF-B12: «Ingresa un precio mayor que 0» es liveRegion (flags del
   nodo).

## F. Revisión Goldfish final del diff (pre-push)

Veredicto: **APTO PARA PUSH** — primera pasada APTO con 2 observaciones
BAJA de la misma familia del GF-A1 → aplicadas al tiro como GF-A6 →
`quality_gate.sh` VERDE con el diff completo (analyze 0 · 637 tests ·
versión sin drift). Spot-check uno a uno
de los 14 aplicados sobre el hot v67 con evidencia file:line, cifras
armonizadas (14 aplicados + 1 escalado = 15), cero secretos en el diff,
ningún test debilitado — la suite crece 633→637 sin tocar los
existentes — y versión sin drift 1.19.0-beta+92 · visible 69 = 92 − 23.
Los 4 transportes de RoomLink intactos; los guards v67 (checkout
_saving, welcome isCompleted) intactos; la arquitectura de
teclado/barra del MainShell sin cambios; `VeDisposeOwner` no altera
píxeles (verificado con goldens).

## G. Deuda y decisiones documentadas

- **F1:** escalado ABIERTO nuevo — **GF-C12**: autorización del dueño
  para comprimir una sola vez los hitos de `PROGRESS_COLD.md`
  (2026-11 y 2026-12) a ≤10 líneas por sección (Cold es append-only; sin
  su orden, el tope del contrato no se puede cumplir sin violar el
  «nunca reescribir»).
- **F2:** restaurar la frontera global de errores (`runZonedGuarded` +
  `FlutterError.onError`) es decisión del dueño (GF-A5 corrigió el
  comentario, no introdujo la frontera).
- **F3:** el A9 de v61 (sal por sala contra el relay) sigue escalado al
  dueño — sin reabrir. El tofu del «PIN DE EMOJIS» en goldens sigue
  siendo la limitación del harness documentada (no reapareció).
- **F4:** `VeDisposeOwner` es el molde canónico para TODO diálogo/hoja
  futuro con controllers externos (precedente `_RecordEditDialog` v67 +
  los 6 puntos de v68) — los revisores próximos NO deben re-reportar
  estos puntos como fuga/dispose prematuro.
