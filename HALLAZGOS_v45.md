# HALLAZGOS v45 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-10 · **Versión de
entrada:** 1.18.0-beta+68 (visible 45). **Salida:** 1.18.0-beta+69
(visible 46). **Alcance:** 3 Goldfish EGM con contextos frescos y
read-only — (A) código/configuración, (B) GUI/accesibilidad y (C)
dependencias/permisos/drift documental — sobre el estado `b73bae9`
(v44.1, la ronda del dueño del mismo día). **No re-reportados:** los
hallazgos v41/v43/v44 (verificados por muestreo: siguen reparados) ni
los escalados ESC-1..ESC-5 (siguen en pie, decisión del dueño).

---

## A · Código y configuración

### COD-1 · P1 — El alta de «Transferencia» en EE. UU. era imposible: el Routing ABA no tenía campo
**Evidencia:** `lib/core/models.dart:1470` exige routing para US
(orden v44.1) pero la hoja (`lib/features/settings/cuentas_pago_movil.dart`)
creaba `routingCtrl` sin enlazarlo a NINGÚN `VeField` — el guard de
guardar mostraba «Falta el routing (9 dígitos)» SIEMPRE y la cuenta
jamás se creaba. El test v44.1 validaba el modelo con routing
inyectado a mano, no la forma. **Fix:** `VeField('Routing ABA')` con
`VeInput` (número, maxLength 9) cuando `kind == transferencia &&
country == 'US'`, antes del número de cuenta; hint del número propio
por país. Tests: alta US guarda (fallaba antes del fix) + guard sin
routing sigue bloqueando con mensaje.

### COD-2 · P2 — El «motor de imágenes 4 formatos» ignoraba el formato: feed, post y TODO el Pago Móvil salían 1:1 en silencio
**Evidencia:** `lib/widgets/share_card.dart` — `renderConversionPng`
recibía `ShareFormat` y lo DESCARTABA (delegaba siempre en la tarjeta
cuadrada); `renderPagoMovilPng` ídem; `ConversionShareCard` pintaba
`width: _size, height: _size` con el parámetro `height` muerto;
`converter_screen._renderCard` solo distinguía `story`. El usuario
elegía «Historia 9:16» y recibía 1080×1080. Solo `renderAccountPng`
honraba el spec. **Fix:** despacho por `shareFormatSpec(format)` en
los tres motores (Historia usa su maqueta 9:16 propia de v42; feed y
post re-maquetan la tarjeta al papel del spec con su targetWidth),
`width`/`height` reales en `ConversionShareCard` y `PagoMovilShareCard`,
`_ShareFormat` muerto fuera del Conversor, nombre de archivo con el
formato en el Pago Móvil. Tests: PNG decodificado 1080×1080 / 1080×1920
/ 1080×1350 / 1600×900 para cuenta, y 1080×1920 para el cobro.

### COD-3 · P2 — Regresión v44.1: la etiqueta «Ayer» volvió a mentir (el fix v44 se revirtió con la reescritura a línea)
**Evidencia:** `lib/features/rates/rates_screen.dart` — el commit
`85dc749` reemplazó WeekSpark por `_WeekLine` (VeSparkline, pedido del
dueño) y en el diff se ELIMINÓ el bloque v44 que etiquetaba por el día
real (`prevPoint/hoyKey/ayerKey/prevLabel`): con serie con huecos
(BCV no publica fines de semana) el penúltimo punto (de hace 2-4 días)
volvió a llamarse «Ayer». **Fix:** re-plantado el mapeo por `dayKey`
(Hoy / Ayer / «MIÉ. ») en `_WeekLine`. Test: snapshot con hueco de 4
días etiqueta el día real, no «Ayer».

### COD-4 · P3 — `AppStore.updatePurchase` perdía `patch.paidTotalUSD`
**Evidencia:** `lib/data/store.dart` — la copia pasaba `paidTotal` y
`paidCurrency` pero no el campo v44: la primera edición futura del
monto pagado habría devuelto `paidUSD` al fallback de legado (el bug
COD-2 v44 en nueva forma). **Fix:** `paidTotalUSD: patch.paidTotalUSD`.

### COD-5 · P3 — Carrera de cargas en Análisis → Divisas (`_load` sin token de generación)
**Evidencia:** `lib/features/insights/insights_screen.dart` — dos
cambios rápidos de rango resolvían fuera de orden y el viejo pisaba las
series; el patrón gemelo ya se arregló en el Conversor (v44 COD-4).
**Fix:** token `_loadGen` — los tres `setState` solo si
`gen == _loadGen && mounted`.

### COD-6 · P3 — `AppData.fromJson` violaba «NUNCA lanza» con casts crudos `as String?`
**Evidencia:** 18 campos (`PriceRecord`, `Product`, `CartItem`,
`PurchaseItem`, `Purchase`) usaban `j['x'] as String?` — un
`"store": 123` en un respaldo lanzaba `TypeError`; `importBackup`
ejecutaba la construcción FUERA del try (que solo cubría el decode) y
moría sin mensaje. **Fix:** helper tolerante `sOfN()` (null si no es
String) en los 18 campos; la construcción del AppData dentro del guard
con `error: 'Estructura no válida'`.

### COD-7 · P3 — Drift de comentarios: la cabecera de `banks_ve.dart` negaba los logos que el propio archivo define, y «máx 18» vs tope real 8
**Evidencia:** `lib/core/banks_ve.dart` decía «SIN logos ni códigos…
no engorda el APK con assets ajenos» con 58 PNG de logos dentro;
`lib/core/models.dart` decía «customRates (máx 18)» vs
`kMaxCustomRates = 8`. **Fix:** cabecera a la realidad v44.1 (logos
Wikimedia + fallback monograma, catálogos por país) y «máx 8». Solo
comentarios.

### COD-8 · P3 — Hueco de tests de la ronda v44.1: formatos y alta US sin ni un test (por eso COD-1/COD-2 pasaron el gate)
**Fix:** `test/v45_test.dart` — 8 tests: alta US guarda con routing,
guard sin routing, PNG por formato (cuenta ×4 + cobro historia) y
etiqueta por día real.

## B · GUI y accesibilidad

### B-1 (GFB-3) · P2 — La tarjeta CUENTA+DATOS «Chat · 1:1» salía SIN QR pero con el pie «Escanea el QR para copiar los datos»
**Evidencia:** `lib/widgets/share_card.dart` — el QR se pinta solo
`if (showQr && !compact)` pero el pie era incondicional: el PNG más
usado de la tarjeta nueva prometía un QR que no llevaba. **Fix:** el
pie comparte el predicado del QR; sin QR dice «Comparte tus datos de
cobro».

### B-2 (GFB-4) · P2 — La línea de tasas nueva era muda para TalkBack
**Evidencia:** `VeSparkline` es CustomPaint sin `Semantics` (sus
hermanos VeBars y VeTimelineChart sí lo declaran): TalkBack perdió el
rótulo al reemplazarse VeBars en v44.1. **Fix:**
`Semantics(label: 'Tasa de los últimos 7 días')`.

### B-3 (GFB-5) · P2 — Los chips-selección no anunciaban «selected» (BCV/Paralelo, niveles y cuotas Cashea)
**Evidencia:** `VeChip` declaraba solo `button` aunque el visual
depende de `active` — el estándar del propio kit (`VeSegmented`) sí lo
declara. **Fix:** parámetro `selected` en `VeChip` con default
`active` → `Semantics(selected:)` — cero cambios en los chips
existentes, los selectores nuevos quedan anunciados.

### B-4 (GFB-6) · P2 — Placeholder del tema a 75 % de mutedFg: 3.23:1 claro (AA) en 5 TextField crudos
**Evidencia:** `lib/core/theme.dart` `hintStyle` con `alpha: 0.75`
(#8590A0 sobre blanco = 3.23:1; dark 4.43:1) — lo consumían
product_sheet, lista, item_editor, sala_viva y settings_screen. El
precedente VIS-9 (v40) ya fijó mutedFg pleno para VeInput (5.43/6.92).
**Fix:** `alpha` fuera — mutedFg pleno, un solo token.

### B-5 (GFB-7) · P2 — Heatmap claro: el número del día a 72 % caía a 3.79-4.20:1 en celdas CON dato
**Evidencia:** `lib/features/insights/insights_panels.dart` — la rama
de texto tenue usaba `onSurface` al 72 % también en celdas con dato a
11 px. **Fix:** tinta plena en celdas con dato (≥9.5:1); el 0.72 solo
para «sin datos» (sobre outlineVariant pasa).

### B-6 (GFB-8) · P3 — Banner de salud claro a 4.46:1 por no usar los tokens §8
**Fix:** fondo `sem.warnBg` / `sem.infoBg` (tokens de fábrica) en vez
del blend warn al 9 % — ≥4.51:1 ambos temas.

### B-7 (GFB-9) · P3 — Deriva tipográfica del código nuevo v44.1
**Evidencia:** fontSize 10 ×2 y 14 en `AccountShareCard`; 11.5 ×2 en
el hint del selector BCV/Paralelo y en `cachea_sheet` (reescrita por
v44.1). **Fix:** 10 → 11, 14 → 13.5, 11.5 → 11 (pesos/tracking
intactos; patrón B-7 v44).

### B-8 (GFB-11) · P3 — Tercer sitio del patrón IME duplicado (la clase B-9 v44)
**Evidencia:** `lib/features/settings/settings_sections.dart` — el alta
de «Nueva tasa tuya» envolvía su contenido en `Padding(viewInsets)`
DENTRO de `showVeSheet` (que ya reserva el IME). **Fix:** `Padding`
fuera (el chrome lo hace).

## C · Dependencias, permisos, paleta nativa y drift documental

### C-1 (GF-C-1) · P2 — La paleta v44.1 no migró al lado nativo: splash, NormalTheme y widget_colors seguían en zinc v20 con comentarios ya falsos
**Evidencia:** `styles.xml` claro `#FAFAFA` (comentado «= bgLight
exacto» — falso desde v44.1) y night `#08080A`; `launch_background`
×2 igual; `widget_colors.xml` claro/oscuro con borde zinc y textos que
no son los tokens; el preview de `app_widgets.dart` hardcodeaba los
tonos viejos (y un borde que ni coincidía con su XML); los rótulos de
`theme.dart` aún decían «zinc v42». **Fix:** los 4 XML de splash a
`#F7F9FC` / `#0B0F17` (la franja del teclado vuelve a ser el papel —
motivo del fix v26 del dueño), widget_colors a cardDark/borderDark/
mutedFg (acentos de categoría intactos, AA verificado), preview espejo
actualizado y rótulos del tema al día. `ic_launcher_background`
#2749CB se DEJA como marca (decisión del dueño, no del agente).

### C-2 (GF-C-2) · P2 — Los goldens del gate visual quedaron en la paleta vieja tras cambiar TODA la paleta en v44.1
**Evidencia:** último commit en `scripts/visual_gate/goldens` era v44
(`81b4151`) — v44.1 no dejó evidencia del 3.5_VISUAL_GATE. **Fix:**
12 goldens regenerados con `--update-goldens` y auditados con VLM en
esta ronda (ver abajo).

### C-3 (GF-C-3) · P2 — Drift documental MVP-CRUD §3/§8/§9/§13 tras v44.1 (la § debió actualizarse en el mismo commit)
**Fix:** §3 Cashea con los niveles reales 1-6; §8 papel blanco +
azul-gris con los hex del orden del dueño; §9 Conversor con los 4
formatos de imagen, Más·Cuentas con routing ABA y logos por banco,
Análisis con el selector BCV/Paralelo; §13 exportación con los 4
formatos y la tarjeta CUENTA+DATOS.

### C-4 (GF-C-4) · P3 — GUIA_DE_LA_APP.md quedó en ronda v43
**Fix:** cabecera a v45, Transferencia US con routing ABA, §5 con los
4 formatos, conteo de tests al día.

### C-5 (GF-C-5) · P3 — README: «logos reales de 27 bancos» quedó corto tras los catálogos CO/MX/US (son 58)
**Fix:** «58 bancos — VE · CO · MX · US».

### C-6 (GF-C-6) · P3 — `skills-lock.json` con 4 `computedHash` stale (el hash nunca cuadró con el SKILL.md instalado)
**Evidencia:** recomputación SHA-256 de las 67 entradas →
anti-slop-design, flutter-frontend-design, flutter-unslop y unbland
con hash de otro archivo (trauma de la instalación `78b8f6a`; v44 solo
arregló mobile-design). 63/67 OK; lock ≡ dirs. **Fix:** los 4 hashes
recalculados (patrón C-2 v44).

### C-7 (GF-C-7) · P3 — CHANGELOG.md con la entrada v44.1 ENCIMA del H1 y fuera del patrón «## vNN —»
**Fix:** H1 primero, entrada movida debajo del título y su
ENCABEZADO re-nombrado «## v44.1 — …» al patrón del archivo (los
cuerpos de todas las entradas intactos, nada reescrito).

### C-8 (GF-C-8) · P3 — PROGRESS.md hot cerraba en 7_PERSIST sin la ruta 8_CI→9_CLOSE
**Fix:** línea de cierre AÑADIDA (nunca reescrita) con el run verde
48317661892, y rotación del turno con `tools/rotar_bitacora.sh`.

## Gate visual (3.5) — 12 goldens regenerados y auditados con VLM

12/12 sin slop NUEVO. Los tres señalamientos del VLM son los
artefactos preexistentes ya clasificados en v44 (no se re-abren):

- «Vaciar» bajo la barra fija de la Lista y contenido que pasa por
  debajo: scroll bajo la barra sticky — el golden es píxel-idéntico en
  estructura al comprometido en v43.
- Chips de PIN «rotados» en la Sala oscura: el entorno de goldens no
  tiene fuente emoji (los emojis se pintan como su nombre CLDR); en
  dispositivo renderiza correcto.
- «Ir al historial» a medio corte en el desktop: diff PIL old-vs-new =
  0 % de píxeles estructurales fuera de la banda del héroe (160-320) —
  el corte es el scroll del viewport 1280×860, presente e idéntico en
  el golden v44.
- Nota del VLM en Conversor oscuro («chip Hoy blanco»): es el chip
  activo invertido del kit (tinta↔papel), contrato v25 — no defecto.

## Verificado limpio (sin defecto, no se re-reporta)

Fixes v41-v44 sin regresión por muestreo (REPLACE con pares manuales,
paidTotalUSD en checkout y getter, budgetUsd con unitsPerUSD, token
`_historicGen`, hydrate blindado, poller rápido, HttpClient del
worker); motor de tasas (manual-pair, inverso, plan EUR, gapPct);
ingesta SSE/poll (memo 30 s, fusiones, `_autoPaused`); round-trip de
las 15 claves; Cashea con guards; paleta v44.1 AA en ambos brillos
(mutedFg/primario/semánticas ≥4.48:1, bordes = hairline decorativa);
golpe 44 en lo nuevo de v44.1; kit Ve con Semantics; 39 dependencias
con import real y lock coherente; 15 uses-permission con uso
verificable y el compartir de imágenes sin permiso nuevo (share
en memoria); Build/CI con 4 APK + ZIP y firma; secretos → 0;
59 PNG de bancos ≡ referencias (0 muertos, 0 faltantes); ramas
limpias; version.dart visible = build − 23 sin drift.

## Escalado al dueño (sin cambios)

- **ESC-4** (Releases huérfanas desde v22.4 — decisión de producto) y
  **ESC-5** (política de normalización de legados COP/MXN) siguen en
  pie, sin decisión del dueño a la fecha. No se tocan por iniciativa
  propia.
