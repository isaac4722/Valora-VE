# HALLAZGOS v56 — Goldfish diario: la Lista honesta hasta el héroe, el alta que habla y el «Más» que vuelve a iluminarse

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-17 · **Versión de
entrada:** 1.18.0-beta+79 (visible 56, estado `e83526e`, CI/Build
verdes). **Salida:** 1.18.0-beta+80 (visible 57). **Alcance:** ronda
EGM diaria (cron 12:00, Job 564512). Tres auditorías Goldfish de
contexto fresco y read-only en paralelo (código/lógica · GUI y
accesibilidad · drift documental, dependencias y permisos) sobre el
cierre v55 — la limpieza del dueño dejó 18 hallazgos de pulido, 18
aplicados, 0 escalados nuevos. EG: analyze 0 · 500/500 · gate visual
VLM LIMPIO (16 goldens regenerados y auditados) · quality_gate VERDE.

---

## A · Código y lógica (4 hallazgos)

### GF-A1 · P2 — «Cuentas» en Más seguía diciendo «VE · CO · MX · US»
**Evidencia:** `more_screen.dart:48` — la descripción del módulo omitía
Brasil (el alta lo vive desde v53: `cuentas_pago_movil.dart:38/:247`,
CPF/CNPJ/Agência). GF-C1 de v54 corrigió MVP-CRUD y README; esta copia
visible se le escapó. **Fix:** «…VE · CO · MX · US · BR.» **Test:** no
requiere (copia estática cubierta por la auditoría de rutas).

### GF-A2 · P1 — el héroe de Lista pintaba «0,00» decorativo y sub-contaba en silencio
**Evidencia:** `lista_screen.dart:354-358` — con la divisa de cálculo
sin tasa viva, `totalInCalc = 0.0` y el héroe imprimía «0,00 Bs» con el
carrito LLENO (viola §1.2; el patrón GF-A3 de v54 arregló el checkout y
se quedó a las puertas del héroe). Y con el cálculo vivo pero ítems sin
tasa (COP muerto), el total USD los omitía sin aviso alguno — el
checkout sí avisa desde v54 (`checkout_modal.dart:83` suma `u > 0 ?
line / u : 0`). **Fix:** héroe `calcSinTasa && hasCart` → «sin tasa»
(17 w800, guard `hasCart`: el carrito vacío sí es un 0 honesto) + bloque
de avisos por divisa con CONTEO de ítems («Sin tasa viva para COP: 1
ítem no suma al total.»), fusionado con el aviso v54 de la divisa de
cálculo para no duplicar. **Test:** v56 (héroe «sin tasa», aviso con
conteo, cálculo vivo + ítem muerto, carrito vacío sin aviso falso).

### GF-A3 · P2 — «Nueva tasa tuya» guardaba en silencio el rechazo
**Evidencia:** `settings_sections.dart:486-488` — el `bool` de
`store.addCustomRate` (`store.dart:222-240` rechaza duplicado
case-insensitive, valor ≤ 0 y tope de 8) se ignoraba: la hoja cerraba y
nada aparecía. **Fix:** `validarTasaPropia()` (validación pura,
testeable) + toast warn con la causa exacta; el guardado solo procede si
procede (patrón R-30c del alta de cuentas). **Test:** v56 (5 casos).

### GF-A4 · P3 — el toast de fusión contaba entrantes que el tope descarta
**Evidencia:** `backup.dart:191-197/:206-212` contaban al entrar al mapa
y `:231-232` hacía `take(kMax)` después: con el local en el tope (8
tasas / 4 cuentas) el toast anunciaba altas que jamás entraron — la
honestidad de conteos v23.3 rota en el borde. **Fix:** el conteo vive en
la lista FINAL (`merged.length - local.length`). **Test:** v56 (local
en 8 → 0; hueco de 2 → 2; cuentas en 4 → 0).

## B · GUI y accesibilidad (6 hallazgos)

### GF-B1 · P2 — la línea de reposo de TODO input vivía bajo el 3:1 del 1.4.11
**Evidencia:** `controls.dart:1228-1230` (VeInput `enabledBorder` con
`scheme.border` ≈ 1.36:1 claro / 1.63:1 oscuro, contradiciendo su propio
doc en `theme.dart:66-72`), `theme.dart:443-446` (InputDecorationTheme
global: `border`/`enabledBorder` con `border`) y
`room_screen.dart:617-619` (buscador de salas, borde sobre fill `muted`).
La línea de reposo es la ÚNICA frontera del campo en el lenguaje
subrayado «HOJA» (v25). **Fix:** el token `line-strong` evoluciona UNA
VEZ — `lineStrongLight` #B9C6D6 → **#758AA1** (3.56:1 blanco · 3.37:1
bg · 3.16:1 muted) y `lineStrongDark` #3B4A60 → **#5E7188** (3.54:1
tarjeta · 3.83:1 bg · 3.08:1 mutedDark) — y los tres sitios apuntan al
token (`scheme.input` / lineStrong): VeInput, la decoración global y el
buscador. Beneficia igual a VeBtn secondary/ghost que comparten el
token. Sin rediseño. **Gate:** goldens regenerados (14 tocados + 2
nuevos) y auditados con VLM: LIMPIO.

### GF-B2 · P2 — la fila plana v55 reintrodujo dos tamaños fuera del canon
**Evidencia:** `lista_screen.dart:1039` — nombre de la fuente en
`_FuenteCalculo` a 15 (v54 GF-B9 había retirado los últimos 15) y
`:1066` la línea de tasa/frescura a 12. Canon §8 = 11/13.5/17/30.
**Fix:** nombre → 17 w800 (gemelo del Conversor) · metadata → 11.

### GF-B3 · P3 — el gate visual no capturaba la 4.ª pestaña «Más»
**Evidencia:** `scripts/visual_gate/visual_gate_test.dart` — el arnés
montaba las ramas viejas sin `/mas`: MoreScreen jamás pasó por el VLM
desde que el shell quedó en 4 pestañas (v55). **Fix:** rama `/mas` en el
arnés + capturas `vg_movil_mas` y `vg_movil_mas_dark` (16 goldens).

### GF-B4 · P3 — tres SnackBars crudos fuera del aviso unificado
**Evidencia:** `cuentas_pago_movil.dart:524-528` («Falta…» del alta) y
`:546-549` («Ojo…» suave) · `app_widgets.dart:348-354` (pin del widget).
El contrato de `ui.dart` (v17.5) es UN lenguaje de feedback efímero.
**Fix:** los tres migran a `showToast` (warn/warn/info) — mismos textos
(los tests que los citan siguen verdes).

### GF-B5 · P3 — la tarjeta Historia 9:16 rompía su propia convención
**Evidencia:** `share_card.dart:6-11` declara la tipografía del papel
(11 · 13,5 · 17 · 30) pero `StoryConversionShareCard` usaba 19/12/38/16.
Es un PNG exportado (sin impacto AA en pantalla), pero es drift de
sistema en un artefacto de marca. **Fix:** 19→17 (wordmark) · 12→11
(POR… y Fuente) · 38→30 (cifra, con FittedBox) · 16→17 (rateLine).

### GF-B6 · P3 — TalkBack: botón anunciado que no hacía nada
**Evidencia:** `lista_screen.dart:1007-1013` — `Semantics(button: true)`
incondicional mientras el `InkWell` queda `onTap: null` con USD como
divisa de cálculo («Directo — el dólar es la base de la app»). **Fix:**
`button: hasSources` (el patrón de VeChip).

## C · Drift documental, dependencias y estandarización (8 hallazgos)

### GF-C1 · P2 — la barra móvil quedó SIN pestaña activa tras v55
**Evidencia:** `main_shell.dart:825` — `effective = current >= 4 ? 4 :
current` era el clamp de la era de 5 pestañas; tras dejar el shell en 4
(v55), Productos (4), Historial (5) y Ajustes (6) caían a `effective=4`
que no coincide con ningún índice de la barra (0-3): la pestaña activa
desaparecía (el docstring prometía «la barra marca «Más»»). El sidebar
de escritorio SÍ fue renumerado en v55 — el clamp móvil se quedó atrás.
**Fix:** `tabEfectiva(current)` (helper público, testeable) + docstring
«4 pestañas». **Test:** v56 (0-6 → 0,1,2,3,3,3,3).

### GF-C2 · P2 — MVP-CRUD en «4 cajas» y «8 rutas»: la app vive con 3 y 7
**Evidencia:** `MVP-CRUD.md:46/:208/:215` («4 cajas» — la caja
`valorave.outbox` se retiró en v55: `store.dart:2/:29-31` y
`v47_test.dart:151` ya decían 3) y `:186` («8 rutas» — el
StatefulShellRoute tiene 7 ramas, `app_router.dart:130-180`). Además la
fila Inicio de §9 describía una pantalla de la era v23 («TODO LO
DEMÁS», «Libro», «TUS TASAS», «registros» — muertos con la
reconstrucción v27/v28 y el retiro v55) y la fila Ajustes seguía en
«VE·CO·MX·US» (el GF-C1 v54 solo tocó una de las dos filas). **Fix:** 3
cajas (×3), 7 rutas, fila Inicio reescrita a la realidad actual (héroe
v42 + acciones + tarjetas v34) y fila Ajustes con BR.

### GF-C3 · P2 — GUIA_DE_LA_APP dos rondas atrás
**Evidencia:** cabecera «ronda v54»; fila `/analisis` de una ruta
retirada en v55; `/lista` con la jerarquía v52 («CÁLCULO encima del
total en la MISMA tarjeta») que la fila plana reemplazó; §2 con la SALA
ACTIVA «al tope»; §7 con «registros técnicos» (buffer retirado en v55);
§8 con «515 tests» y un gate descrito por su mecánica vieja. **Fix:**
pasada única al estándar v56 (cabecera, /analisis fuera, Lista fila
plana + honestidad v56, sala bajo la captura, sin registros, suite 500,
gate por goldens+VLM).

### GF-C4 · P3 — comentarios de lib/ citando lo retirado como si viviera
**Evidencia:** `main_shell.dart:121-122` («análisis» en las rutas con
búsqueda) y `:805` («5 pestañas»); `models.dart:381` («los gastos ahora
viven en Análisis») y `:859` (`onboarded // bienvenida + tutorial`);
`history_api.dart:44/:188` (Análisis); `charts.dart:445` (TipBox de
Análisis); `checkout_modal.dart:105` (el agregado lee USD «Tu mes,
Análisis, Tickets»); `alerts.dart:46` («igual que los coach-marks»);
`settings_system.dart:1-2` («tutorial/legal»); `more_screen.dart:1-7`
(Análisis en el hub); `cuentas_pago_movil.dart:294-296` («el rango de
Análisis» como gemelo del segmented);
`lista_screen.dart:875` («la Sala en vivo vive
ARRIBA (banner v52)» — contradice a v55 en el propio archivo);
`room_transport.dart:6-16` (cabecera congelada en v19: «El modo
«Servidor» queda FUERA» mientras el `ServerLink` de 200 líneas y el
`RoomMode.servidor` viven en el mismo archivo). **Fix:** pasada de
comentarios — pasado tense, nota v55/v19 donde corresponde, la cabecera
del transporte ahora dice CUATRO modos y describe el Servidor devuelto
por orden del dueño.

### GF-C5 · P3 — comentarios de pubspec con drift v55
**Evidencia:** `pubspec.yaml:32` («shell 8 rutas» — son 7), `:37`
(hive_ce «libro, snapshots, outbox» — la caja se retiró), `:40`
(shared_preferences «ticker, tema, tips» — ticker v26, tips v55). Las
dependencias en sí están sanas: talker_flutter fuera de pubspec y lock,
40 directas (+4 dev) con import real, sin altas nuevas. **Fix:** los
tres comentarios al día.

### GF-C6 · P3 — el fixture del gate enseñaba un id muerto
**Evidencia:** `visual_gate_test.dart:161-164` — `'ves-parallel'` con el
comentario «Id REAL del paralelo»: la fuente se retiró en v50 y el id no
existe en el catálogo vivo (`currencies.dart`), la entrada era inerte.
**Fix:** `'ves-avg'` (Promedio, id real) + comentario honesto.

### GF-C7 · P3 — el preview web apuntaba a un checkout inexistente
**Evidencia:** `scripts/web_preview_server.js:15` —
`ROOT = '/home/z/my-project/Valora-VE/build/web'` (case distinto del
checkout real; el directorio no existe → el daemon respondería vacío).
**Fix:** ROOT relativo al repo (`__dirname/..\/build/web`) + override
`VALORA_WEB_ROOT`.

### GF-C8 · P3 — la auditoría de rutas del test pintaba una pantalla muerta
**Evidencia:** `gui_correcta_test.dart:270` — `'/analisis'` en la lista
de rutas sin overflow: la ruta se retiró en v55 y el test venía
auditando la PÁGINA DE ERROR del router (verde vacío);
`app_widgets_test.dart:182-183` citaba «la pestaña «Análisis»» en su
comentario. **Fix:** `/analisis` fuera de la lista (con nota v56) y
comentario al día.

## D · Verificado limpio (sin cambios)

- **RoomController y transport:** los 9 timers, guardián v52, guards
  tras awaits, tope `kRoomListCap=120`, relevo/traspaso, `closeRoom`
  v54, saneadores y PIN de paleta fija — intactos (byte a byte en las
  líneas citadas por la auditoría, incluido el falso positivo
  `_lastSeenMs.id]`).
- **Motor de tasas:** `plan()` manual→directa→EUR→USD con anti-ciclo;
  `unitsPerUSD` con manuales; `mergeSseSources`; memo 30 s — intactos.
- **Store/persistencia:** hydrate blindado, 3 cajas coherentes, LWW con
  suppress, `applyRemoteRoomEvent` COD-3 — intactos.
- **Checkout v54:** «sin tasa» por ítem, aviso previo al guardado,
  `quoteBasis` de Cashea, atribución `room.myName` — aplicados y sanos.
- **Limpieza v55 sin restos FUNCIONALES:** cero referencias vivas a
  outbox/talker/VeLog/bienvenida/tips/Análisis en código ejecutable y
  cero imports muertos — los restos eran solo comentarios (GF-C4/C5).
- **Permisos y workflows:** los 15 permisos del manifest cada uno con
  uso real (BT/Nearby/WiFi/instalador/widget en Kotlin incluido);
  Flutter 3.47.5 pinneado en CI/Build; 4 APK + ZIP con verificación
  dura; server/lista-sync ≡ room_transport (8 chars, 16 KB, list_full
  del anfitrión); skills 67 ≡ skills-lock.json (el «68» era el README
  del catálogo); 0 patrones de secretos en tracked.
- **Terminología del dueño:** «escuchar»/«escanear» intacta en UI.

## E · Escalados

- **Ninguno nuevo esta ronda.** ESC-4 / ESC-5 / ESC-6 / ESC-7 y csv 7/8
  (HALLAZGOS_v41..v54) siguen en pie como decisiones del dueño; la
  política CONF-6 sobre `main` sigue documentada en v54 GF-C4.
- **Tofu de emojis en goldens** (nota de herramienta v54): el pad del
  PIN pinta ▯ en las capturas porque el entorno de tests no carga
  fuente de emojis; en dispositivo renderiza. Sin cambios.
- **Observaciones del gate visual (no bloqueantes):** el valor «1» del
  input USD del Conversor roza el borde del campo (padding preexistente,
  sin clipping real); microetiquetas «Cant.»/«FECHA DE LA TASA» en el
  límite del AA pero aceptables (VLM); el buscador de salas queda bajo
  el encuadre de la captura del hub — su contraste está garantizado por
  cálculo (3.16:1 sobre `muted` claro / 3.08:1 sobre `mutedDark`).
