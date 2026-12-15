# HALLAZGOS v51 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-15 · **Versión de
entrada:** 1.18.0-beta+74 (visible 51). **Salida:** 1.18.0-beta+75
(visible 52). **Alcance:** 3 Goldfish EGM con contextos frescos y
read-only — (A) código/configuración, (B) GUI/accesibilidad y (C)
dependencias/permisos/drift documental — sobre el estado `f958747`
(v50, orden del dueño, CI/Build verdes por API). EGM operativo:
egm.dev respondió 200; skills repo `.agents/skills` (67 ≡ lock — la
«68.ª» entrada del listado es el README, no una skill) y del entorno
(flutter-unslop · anti-slop-design · unbland · VLM · REA) presentes.
**No re-reportados:** los hallazgos v42–v49 (verificados por los tres
Goldfish: siguen reparados — GF-A1..A7/B-1/B-2/C-1/C-2 v49 y el bloque
«Verificado limpio» confirmados en el código, incl. el fix v50
`f958747` del pin del widget) ni los escalados ESC-4/ESC-5 y csv 7/8
(sigue en pie, decisión del dueño). La v50 fue ronda del dueño sin
auditoría Goldfish propia: su código nuevo era el sospechoso principal
y concentró la mayoría de los hallazgos de esta ronda.

---

## A · Código y configuración

### GF-A1 · P2 — El modo histórico del Conversor perdía los PUNTOS del promedio y los pares manuales, y el punto USDT jamás resolvía en línea
**Evidencia (pre-fix):** dos vías compuestas. (1)
`lib/features/converter/converter_screen.dart:315` — `_context()`
reconstruía `RateContext(rates: _historicRates!, selected:)` SIN
plomerar `avgPoints` ni `manualPairs`: el Promedio de «Ayer/Fecha»
re-derivaba con los puntos DEFAULT aunque el usuario hubiera elegido
otros (cifra que contradecía su configuración, divergente incluso con
el `plan()` de la misma pantalla) y los pares manuales de la v42
dejaban de aplicar en el histórico. (2) `lib/data/history_api.dart:219`
— `rateOn` llamaba `seriesForSource` fuera de guard y el switch v50 no
tiene rama `usdt-ves` → lanzaba «sin serie para usdt-ves» y la
excepción saltaba el `localFallback` final: el punto USDT del histórico
nunca resolvía EN LÍNEA aunque el libro local lo tenga a diario
(`appendSnapshots` guarda `usdt-ves`); con red el Promedio de «Ayer»
era solo-BCV y sin red era (BCV+USDT)/2 — dos verdades para el mismo
día. **Fix:** (a) el contexto histórico hereda `avgPoints` y
`manualPairs` del contexto vivo; (b) `rateOn` envuelve la serie remota
en try/catch y cae al libro local igual que una serie vacía (las
fuentes sin serie remota quedan cubiertas en AMBOS modos). Test: 2
tests de `rateOn` (con y sin libro local; sin red implicada — la
excepción del switch es determinista).

### GF-A2 · P3 — El widget nativo «Dólar BCV» seguía PROMETIENDO el paralelo (≡ B-2)
**Evidencia:** `android/.../res/values/strings.xml:4` —
`widget_bcv_description` = «El dólar oficial, con el paralelo al lado»
(texto VISIBLE del selector de widgets, referenciado por
`widget_bcv_info.xml:19`) y `res/layout/widget_bcv.xml:47` — texto
inicial `android:text="Paralelo —"` en el `TextView` secundario: al ser
`initialLayout` y `previewLayout` (API 31+), el picker renderiza el
layout CRUDO sin pasar por `BcvWidgetProvider.render()` — el usuario ve
«Paralelo —» hasta la primera escritura de home_widget. **Fix:**
description → «El dólar oficial, con la referencia USDT al lado» (como
ya dice `app_widgets.dart:119`), texto inicial → `USDT —` (lo que el
Kotlin pinta: `"USDT ${r.usdt}"`). El id interno `widget_parallel` se
conserva (invisible, lo usa el Kotlin). 0 píxeles de lógica. Test de
strings/layout incluido (con B-2/C-1/C-3).

### GF-A3 · P3 — Recursos huérfanos de los widgets retirados (≡ C-3)
**Evidencia:** sin NINGUNA referencia (verificado con grep):
`strings.xml:5-6` (`widget_parallel_description` /
`widget_gap_description`), `widget_colors.xml:12-13` y
`values-night/widget_colors.xml:12-13` (`widget_accent_parallel` /
`widget_accent_gap`) y `drawable-nodpi/widget_preview_parallel.png` +
`widget_preview_gap.png` (solo `widget_preview_bcv` se usa).
**Fix:** borrados (4 colores + 2 strings + 2 PNG). Evita que una ronda
futura los «reviva» por confusión.

### GF-A4 · P3 — `spikeWatch` podía quedar VACÍO tras la purga de ids retirados, sin fallback (asimetría con `parseAvgPoints`)
**Evidencia:** `lib/core/models.dart:1101-1105` — `fromJson` filtraba
`spikeWatch` con `where((s) => RateSource.of(s) != null)`: un respaldo
cuya lista SOLO contuviera fuentes retiradas (p. ej. `['ves-parallel']`
pre-v50) se convertía en lista VACÍA (el default solo calzaba si la
clave no existía) — los «Picos de tasa» morían en silencio con
`spikeAlerts` ON, y sin editor en Ajustes el usuario no podía repararlo.
Contraste: `parseAvgPoints` sí repone el default al quedar vacía.
**Fix:** función top-level `parseSpikeWatch` (mismo patrón) — purgada
completa → `['ves-bcv']`; el comentario del campo ya no promete una UI
que no existe. Tests: solo-retirados → default; vacío/nulo → default;
lista viva se conserva.

### GF-A5 · P3 — Drift documental: MVP-CRUD.md quedó atrás en 6+ secciones tras la v50
**Evidencia:** el commit v50 no tocó MVP-CRUD.md (violando su propia
regla «cambio visible ⇒ § actualizada en el mismo commit»): §3 decía
«19 fuentes (BCV oficial, paralelo, manuales)» (hoy 17, sin Paralelo) y
prometía la derivación Bs/USDT retirada; §5 «paralelo rojo» (hoy
«mercado rojo · promedio naranja»); §9 «selector BCV/Paralelo» (hoy
Dólar BCV/USDT con serie USDT de snapshots) y «4 FORMATOS» en el
Conversor; §12.1 shortcut «Tasa BCV» (hoy «Dólar BCV»); §12.2 «familia
BCV/Paralelo/Brecha» (hoy familia de UNO); §13 «4 formatos». **Fix:**
pasada de §3/§5/§9/§12/§13 alineando con v50 (solo docs; las «16 claves
AppData» de §2 siguen exactas — `avgPoints` vive DENTRO de settings).

## B · GUI y accesibilidad

### B-1 · P2 — El RFC de México quedó TECLEABLE SOLO con dígitos: el teclado numérico de la mejora VE/CO no tiene letras
**Evidencia (pre-fix):** `lib/features/settings/cuentas_pago_movil.dart:398`
— la v50 añadió `keyboardType: TextInputType.number` al campo de
documento COMPARTIDO por los 3 países; para VE (solo dígitos tras el
tipo) y CO es correcto, pero el RFC mexicano es alfanumérico
(«GODE561231GR6»): el usuario ya no podía escribirlo (solo pegarlo).
El guard duro no lo exige para MX, así que el alta se guardaba — campo
inservible para su propósito, único país roto. **Fix:**
`keyboardType: country == 'MX' ? TextInputType.text : TextInputType.number`
(1 línea; píxeles intactos). Tests: MX → teclado texto; VE → numérico.

### B-2 · P2 — El selector de widgets de Android todavía decía «con el paralelo al lado» (≡ GF-A2)
**Evidencia:** mismo desalineo que GF-A2 visto desde la GUI — la
app dice lo contrario desde v50 (`app_widgets.dart:119`), pero el
launcher mostraba la description vieja y el preview crudo «Paralelo —».
**Fix:** el de GF-A2 (description + texto inicial del layout + recursos
huérfanos fuera con C-3). Tests de strings/layout incluidos.

### B-3 · P3 — El lápiz del «Promedio» anunciaba «Editar tasa manual» a TalkBack
**Evidencia:** `lib/widgets/rate_sheet.dart:387-389` — `Semantics(label:
'Editar tasa manual')` estático; desde v50 el mismo lápiz vive en la
fila `ves-avg` y abre el editor de PUNTOS. **Fix:** label condicional —
`'Editar puntos del promedio'` para `ves-avg`. Test incluido (y el de
la manual intacto).

### B-4 · P3 — Tocar la fila «Promedio» sin valor la SELECCIONABA aunque el usuario CANCELARA el editor
**Evidencia (pre-fix):** `lib/widgets/rate_sheet.dart:484-491` y
`:505-511` — la fila manual solo hace `pop(s.id)` si `saved`; la de
`ves-avg` hacía pop SIN condicional: con «Cancelar» la hoja cerraba
igual y la fuente quedaba activa con rate 0 («sin tasa»), gemelo del
path manual que sí respetaba el cancel. **Fix:**
`showAvgPointsEditor` devuelve `Future<bool>` (true solo si GUARDÓ —
`showVeSheet<bool>` con `pop(false)`/`pop(true)`) y ambos callers hacen
el pop condicional, espejando la manual. Tests: Cancelar → false;
Guardar → true + store con los puntos elegidos.

### B-5 · P3 — En modo histórico el sello SIEMPRE-visible mostraba el «hace X min» del tablero VIVO junto a una tasa de otro día
**Evidencia:** `lib/features/converter/converter_screen.dart:566-576` —
`when = store.board.fetchedAt ?? entry?.updatedAt` (tablero vivo, fix
v34) y el sello v50 es SIEMPRE presente: junto al resultado de AYER
decía «hace 12 min». El segmento de fecha debajo sí decía «Tasa de
ayer» — el selector contradecía. Comportamiento pre-v50 que la ronda
agudizó al hacer el sello siempre visible. **Fix:** en históricos el
sello dice el DÍA de la tasa — `tasa del ${fmtDate(_fechaActiva())}`
(mismo formato que «Tasa del día elegido» del histórico custom).
Cobertura: visual gate (el conversor canónico es modo HOY — sin cambio
de píxeles) + revisión hunco a hunco.

### B-6 · P3 — El Semantics de «⌫» quedó en «Borrar último dígito» cuando v50 borra ANTES DEL CURSOR
**Evidencia:** `lib/widgets/ui.dart:1859-1863` y `:1874-1876` — con el
cursor a mitad de texto (contrato nuevo v50) la tecla borra el carácter
ANTERIOR al cursor, no «el último». **Fix:** labels «Borrar el dígito
anterior al cursor» (y la forma larga con «mantén pulsado para limpiar
el campo»). Solo labels, 0 píxeles. Test incluido.

### B-7 · P3 — Divisas: el error «Sin conexión y sin snapshots guardados» se pintaba ENCIMA de una gráfica que SÍ mostraba datos
**Evidencia (pre-fix):** `lib/features/insights/insights_screen.dart:323-331`
— en el catch, con serie BCV local < 2 puntos pero serie USDT local
poblada, se fijaba `_error = 'Sin conexión y sin snapshots guardados'`
mientras el render pintaba esa hint sobre la gráfica `ready` de la
serie USDT (mensaje deshonesto con datos a la vista). **Fix:** el
mensaje duro solo si NO hay gráfica (`localUsdt.length < 2`); con serie
USDT local cae al mensaje honesto «Serie local (sin conexión al
histórico remoto)» (el ya existente). Cobertura: revisión hunco a hunco
+ visual gate (la captura canónica tiene datos — sin cambio).

### B-8 · P3 — El botón «Agregar» de la galería de App Widgets medía 34 px de golpe
**Evidencia:** `lib/features/home/app_widgets.dart:218-228` —
`SizedBox(height: 34, child: FilledButton.icon(...))`: un FilledButton
de Material crudo comprimido, bajo el 44 del producto (MVP-CRUD §9).
Preexistente de v27 (el «Verificado limpio» cubría el kit Ve, no este
crudo); escapó al barrido anterior. **Fix:** caja de golpe 44 (visual
intacto, padding horizontal igual). Test: el botón mide 44.

## C · Higiene y drift documental

### C-1 · P3 — `deriveUsdtVesFromGlobal` quedó MUERTA tras v50 y su comentario afirmaba lo contrario
**Evidencia:** `lib/data/board.dart:249-267` — «se usa solo si el Worker
de CalculaYa no dio la referencia P2P» con 0 callers en `lib/` (la
pipeline ya no deriva desde la retirada del «Paralelo»); solo un grupo
de test la ejercitaba. Además `fetchBoard` conservaba el no-op
`crypto.$1.remove('__tetherDerive__')` (el filtro real vive en
`mergeRegionBlocks`). **Fix:** función, grupo de test (3 tests) y no-op
retirados; el comentario de `fetchBoard` documenta el porqué v50. El
filtro de claves internas de `mergeRegionBlocks` queda intacto.

### C-2 · P3 — Comentarios y un detalle de UI envejecidos (era paralelo) en 9 sitios
**Evidencia:** `controls.dart:477` («BCV/Paralelo» como ejemplo de chip
selector), `share_card.dart:476` doc huérfano «/// conversor.» y `:499`
ejemplos «BCV»/«Paralelo», `insights_screen.dart:395` («BCV ↔
PARALELO»), `ui.dart:1932` («vs BCV») y `:2566` («rojo mercado/paralelo»),
`rates_screen.dart:915` («brecha vs BCV»), `app_widgets.dart:64/:72`
(«tres previews» — quedó UNA) y `currencies.dart:301` — el DETALLE de
la fuente EUR decía «EUR Oficial a Bs · BCV» (UI visible en el borde
«tablero sin entry» de `RateTile`): «· Dólar BCV». **Fix:** 8
comentarios + 1 detalle de UI alineados con la realidad v50.

### C-3 · P3 — README/GUIA/docs/web sin rebranding v50 (el dueño lo ordenó, la documentación no lo sabía)
**Evidencia:** `README.md:17` «tasas BCV y paralelo» y `:31` «brecha BCV
↔ paralelo»; `docs/NOTIFICACIONES.md` canal «Picos y metas de tasa
BCV/paralelo», meta «BCV o paralelo» y brecha «BCV ↔ paralelo»;
`docs/NOMENCLATURA_TASAS.md` shortLabels con «BCV, Paralelo», ejemplo
«(`BCV · hace instantes`)» y el contrato de los campos «De/A» retirados;
`GUIA_DE_LA_APP.md` «ronda v47», «4 formatos» ×2 y «435 tests»;
`web/manifest.json:8` + `web/index.html:14` «Tasas BCV y paralelo»
(descripción visible de la PWA). **Fix:** pasada completa — README
(Dólar BCV + referencia USDT), NOTIFICACIONES (Dólar BCV · brecha
Dólar BCV ↔ USDT), NOMENCLATURA (catálogo vivo sin Paralelo, selector
«Tasa:» con sello «tasa del 12/12» en históricos), GUIA (ronda v51,
estándares de compartir chat/historia, suite actualizada), web
(«Tasas del Dólar BCV y referencia USDT»).

## Test de la ronda

`test/v51_test.dart` — 16 tests: (1-2) GF-A1 `rateOn` cae al libro
local sin serie remota (con y sin fallback; nunca lanza); (3-5) GF-A4
`parseSpikeWatch` (solo-retirados → default, vacío/nulo → default,
lista viva intacta); (6-7) B-1 teclado por país (MX texto · VE
numérico); (8-9) B-3 lápiz del Promedio/Manual (labels Semantics);
(10-11) B-4 el editor de puntos devuelve true solo si GUARDÓ (Cancelar
→ false sin tocar el store · Guardar → true + puntos persistidos);
(12) B-6 ⌫ anuncia el borrado antes del cursor; (13) B-8 «Agregar» de
la galería mide 44; (14-16) B-2/GF-A2/C-3 nativo (strings.xml sin
«paralelo» ni huérfanas · widget_bcv.xml pinta «USDT —» · acentos de la
familia retirada fuera). Suite completa: **480/480** (467 de v50 − 3
tests del grupo de la derivación retirada con su función + 16).

## Gate visual (3.5) — 12 goldens regenerados; 4 cambian y NINGUNO por diseño

- `vg_movil_inicio`, `vg_movil_inicio_dark`, `vg_desktop_inicio` — el
  SALUDO por hora del día («Buenas noches» → «Buenos días»): variación
  ambiental del reloj, única región de diff (~140×20 px, verificado
  píxel a píxel con PIL). Auditado con VLM: sin slop, es-VE intacto;
  las notas de «tarjeta cortada» son el recorte del viewport con datos
  del fixture (01-oct-2026) — preexistente, idéntico antes/después.
- `vg_movil_sala_viva_dark` — regeneración aleatoria documentada del
  gate (código de sala/QR/PIN por corrida, mismo patrón v48/v49); el
  código aleatorio de ESTA corrida («BMELSKIA») se auditó con VLM y a
  ojo: legible, sin diseño roto (el «texto rotado» del VLM era el
  espaciado amplio del código de 8 caracteres).
- Los otros 8 goldens IDÉNTICOS byte a byte (B-1/B-2/B-5 son Semantics
  o teclado sin píxeles; B-4 solo cambia en modo histórico — la captura
  canónica es HOY; B-6 solo en el path de error; B-7 vive en la
  galería, fuera de las 12 capturas).

## Verificado limpio (sin defecto, no se re-reporta)

**Código:** motor de tasas completo (plan() manual→directa→EUR 4
tramos→USD, resolveEur sin arista paralela, avgVes promedia solo vivos,
gapPct BCV↔USDT con guard ≤ 0, catálogo 17 coherente con retiradas →
default honesto); parseAvgPoints/round-trip de settings; store
(contextOf valida ids retirados → default, ves-avg derivado local con
puntos del usuario, hydrate/flushAll/applyRemoteRoomEvent intactos);
ingesta board.dart sin fuente paralelo ni derivación (memo 30 s,
mergeSseSources, filtro `__` en su contrato); historial (snapshotDepth
bcv→usdt v50, parsers tolerantes v46); Análisis (serie USDT de
snapshots locales — nunca serie remota que no existe, gapForDay ±1,
_loadGen); SSE/ciclo (stop/start idempotente, backoffs, _autoPaused);
servicios (bt_hub con UNA instancia de stream v49, GF-A5 v49 intacto,
worker v50 con guard de store vacío, widget_service solo BcvWidget con
claves ≡ Kotlin, quick_actions «Dólar BCV», alerts sin meta Paralelo,
banks_ve 27 códigos ≡ catálogo); conversor (cursor correcto en bordes,
_historicGen, sello siempre presente con «sin tasa» honesto); respaldo
(merge no toca settings, replace sana rateSource, manualPairRates v43);
MainActivity f958747 limpio (pin SOLO BcvWidgetProvider).
**GUI/AA:** conversor (teclado full-width sin overflow, «Tasa:» + sello,
calendario histórico, 44 en «Hoy»/«Retirar override»); share_card
(chat/historia con rol, MISMA Visual de Cuenta verificada filas a filas,
FittedBox contra RFC/CLABE largos, paleta de artefacto con procedencia);
pago móvil sheet con salida única; rate_sheet (editor de puntos con
guard ≥1, RateTile roles v46); rates_screen sin restos de Paralelo en
UI; Análisis honesto («Serie insuficiente», «sin registro hoy», chips
44); Inicio (héroe Dólar BCV, estados v42/v44); rebranding Flutter
COMPLETO (0 strings UI con «Paralelo» o «BCV» a secas — ~45 hits
restantes son comentarios de procedencia); es-VE (separadores, fechas,
coma decimal de Tickets B-2 v49); contrato (sin gradientes nuevos,
colores crudos solo en artefactos exportados, sin rediseños).
**Deps/permisos/drift:** 41 direct main + 4 dev ≡ lock, todas con import
real (0 sin uso, 0 imports sin dep); floors OK (csv 6.0.0 con la nota
7/8 vigente — decisión del dueño); override path_provider_android ≡
lock; 15 permisos Android con uso real y sin cambios en v50/v51
(diff solo retiró receivers de widgets); iOS NS keys mínimas; workflows
con pin 3.47.5, timeouts v49 C-1, secretos solo por env, 4 APK + ZIP
con verificación dura; skills 67 ≡ lock; bitácoras en límites tras la rotación
del cierre (hot vacío · WARM 10/10 · CHANGELOG hot v51/v50/v49 ·
CHANGELOG_WARM 10/10 · v48 y la más vieja de WARM bajaron a COLD); secretos 0 hits (patrones duros); ramas
limpias (main + dp4-paridad, sin huérfanas); version.dart = build − 23
(51 = 74 − 23 entrada · 52 = 75 − 23 salida); assets: 59 bancos ≡
referencias, 6 flags, 7 TTF — los únicos huérfanos del repo eran los 2
previews de widget (borrados en esta ronda); «16 claves AppData» de
MVP-CRUD §2 sigue exacta.

## Escalado al dueño (sin cambios)

- **ESC-4** (Releases huérfanas desde v22.4), **ESC-5** (política de
  normalización de legados COP/MXN) y **csv 7/8** (instalable con el
  floor 3.13 desde v46 C-11) siguen en pie, sin decisión del dueño a la
  fecha. No se tocan por iniciativa propia.
- **Nota de proceso (sin acción propia):** la v50 tocó motor/UI/nativo
  pero dejó atrás MVP-CRUD/README/GUIA/docs/web — los 7 hallazgos de
  documentación de esta ronda (GF-A5/C-2/C-3) son de esa familia. Un
  grep barato de «paralelo|BCV a secas|De/A» sobre docs, README, web y
  MVP-CRUD como paso fijo del 9_CLOSE habría evitado la serie entera.
