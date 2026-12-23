# Changelog

## v65 — Ronda Goldfish diaria: el libro que no siembra ceros y la sala que guarda secretos

Auditoría fresh-context (3 Goldfish read-only: código/lógica · GUI/AA ·
config/docs/deps/permisos/ramas) con 19 hallazgos — **1 ALTA ESCALADA AL
DUEÑO** (credenciales de keystore en la HISTORIA pública de la rama
kotlin: purga con filter-repo o rotación de credenciales, decisión de
producto), 9 MEDIA + 9 BAJA, 18 aplicados. **(1) LIBRO HONESTO:** el
ítem sin tasa viva (o gratis) entra SOLO al asiento con su precio y
moneda originales — ya no siembra «0,00 USD» en el libro (sparkline
hundida, cifra vigente falsa) ni estampa metSince de mentira
(`addRecord` exige precio > 0). **(2) SALA QUE GUARDA SECRETOS (§6):** la
unión manual por código en Servidor adopta el roomId que el relay
devuelve en el ack y el `hello` viaja como prueba HMAC — el código y el
PIN JAMÁS pasan en claro (contrato v62 aplicado también al manual); el
welcome fuera del handshake se ignora (gemelo COD-1 v41 del lado
invitado) y el tope de nombre 200 vive en los tres campos de captura (un
paste largo ya no elimina el ítem en los pares). **(3) CICLO QUE
OBEDECE:** apagar el Modo offline re-arma el latido de consulta (antes
quedaba muerto hasta un flap) y cambiar el período aplica al tiro
(v23.3 intacto: pausado por idle no revive). **(4) UNA SOLA VERDAD DE
TOTALES:** el `cartTotals` vivo delega en el motor Decimal de analytics.
**(5) CADENA IME COMPLETA:** captura de la Lista (Producto → Cant. →
Precio → Tienda → agregar, el foco vuelve al nombre) y editor de ítems
(→ Código → Contenido → guardar) — el barrido G-B7 v63 arregló solo el
alta de producto. **(6) TOPE HONESTO ×2:** la divisa del TOPE sin tasa
también dice «No se pudo medir el tope» (gemelo GF-A4 v63). **(7) AA
FINA:** «Buscando en GitHub…» en vivo; los botones de carga se nombran
(spinner desnudo = botón anónimo); VeStepper/VeChip respiran con Dynamic
Type (FittedBox — a escala 1.0 ni un píxel); los 3 diálogos de un solo
campo confirman con Enter. **(8) REPO SIN DRIFT:** bloque v64 del
CHANGELOG (faltaba), MVP-CRUD §3 dice 19 fuentes (el test lo fija),
comentario del visual gate al día, fail-fast del keystore en Build (sin
secret no quema 13 min ×4), badges del README a la ronda viva,
dependabot vigila pub + npm del relay. **(9) GATE VISUAL:** goldens
regenerados por la deuda de v64 (10 actualizados — la banda retirada del
shell) y DETERMINISTAS (hash idéntico entre regeneraciones); VLM LIMPIO.
Gate: analyze 0 · 623 tests (612 + 11 v65) · quality_gate VERDE ·
bump 1.19.0-beta+89 (visible 66).

## v64 — Orden del dueño: fin de la banda en blanco bajo los botones

El dueño pidió cerrar el espacio en blanco entre el contenido y la barra
de tabs. Dos runs de diagnóstico V64DEBUG midieron el gap real (49,97 px)
y hallaron la causa raíz: la cadena de wrappers del shell leía el
MediaQuery del CONTEXTO (el ambient de la app) y el ÚLTIMO wrapper
(`removeViewInsets`) GANABA, reintroduciendo el inset de gestos completo
para TODO el navigationShell — las sticky bars consumían el inset del
sistema DEBAJO de sus botones y quedaban ~34 px sobre la barra de tabs
(≈46 px hasta los iconos; invisible para goldens y tests: corren con
insets 0). Fix en `main_shell.dart`: UN solo MediaQuery explícito con la
intención real del shell — viewInsets bottom y padding.bottom ANULADOS
(el teclado lo aplica el AnimatedPadding una vez; el inset de gestos lo
consume la barra de tabs con su SafeArea) y los botones ABRAZAN a la
barra (c00a218). Diagnóstico V64DEBUG retirado al cerrar. Goldens REGENERADOS
en v65 (deterministas). Gate: CI run 51140799392 y
Build run 51140799684 en success — analyze 0 · 612 tests ·
bump 1.19.0-beta+88 (visible 65).

## v63 — Ronda Goldfish diaria: la sala que converge, el offline que obedece y el AA que se oye

Auditoría fresh-context (3 Goldfish read-only: código/lógica · GUI/AA ·
config/docs) con 19 hallazgos — cero de severidad ALTA (la base v62 sigue
sólida), 7 MEDIA + 12 BAJA, 18 aplicados + 1 escalado al dueño. El
Goldfish FINAL del diff pescó 4 fixes que no llegaban al código que corre
y se corrigieron antes de subir (dos rondas de FINAL: NO APTO → APTO).
**(1) SALA CONVERGE (§6):** desmarcar un ítem limpia el «marcó X» en
TODOS los pares — el clear (`checkedBy` → `''`) sobrevive al protocolo y
al anfitrión (antes el parche con null se quedaba sin borrado y la sala
divergía). **(2) OFFLINE QUE OBEDECE:** el Modo offline ELEGIDO ya cubre
el cargador histórico del Conversor y es local-ÚNICO (`rateOn` gana
`localOnly` — jamás dispara la serie remota; sin punto local dice «sin
tasa», no consulta APIs). **(3) PROMEDIO COP VIVO EN AYER/FECHA:** el
gemelo de `ves-avg` deriva de sus operandos ANTES del early-exit de
`unitsPerUSD` (la primera corrección quedó en un API sin consumidores —
el FINAL lo exigió sobre la ruta real `plan()`/`unitsPerUSD`/`toUSD`) y
el histórico siembra `cop-avg` con la Regla 4. **(4) TOPE HONESTO:** la
divisa del ítem sin tasa ya no pasa muda («No se pudo medir el tope» con
las mismas tres salidas; el caso gratis sigue entrando). **(5) TRAZA:** la
derivada USD de una arista muere con su pata (`clearUsdDerivedRate` en el
kit — antes la vieja sobrevivía al `null`). **(6) AA:** piso de golpe 44
en los TextButton de diálogo (`minimumSize` en el tema — una línea, ~28
sitios); el punto rojo de avisos se anuncia (`dotLabel` — TalkBack
distingue «Avisos» de «hay avisos sin leer»); las casillas se nombran (el
parámetro `label` de `VeCheckbox` era MUERTO en el kit — Lista y Sala
ahora sí se oyen, con test de semántica); estado vivo del héroe de Inicio
con `liveRegion` (spinner y título); «Ticket adjunto» en vivo; la hoja de
modos de Unirme respira con la barra de gestos (`useSafeArea`); contorno
de «Agregar foto» de Tickets al 3:1; VeBars/VeDonut/Settle respetan
«quitar animaciones»; y el encadenado IME del alta de producto con
FocusNodes EXPLÍCITOS (nombre → código → tamaño → precio → tienda →
crear — la primera versión con `nextFocus()` genérico hacía que Enter
abriera el escáner: pescado por el FINAL). **(7) DOCS/REPO sin drift:**
api.github.com entra a la Privacidad (canal de actualizaciones);
`engines` Node ≥ 23.6 en el relay; comentario del manifest fiel al
código (WiFi-Direct pide `NEARBY_WIFI_DEVICES`, el UDP no); y fuera el
rótulo huérfano de las semillas retiradas en v59. **(8) GATE VISUAL
DETERMINISTA:** el golden de Sala deja de cambiar en cada regeneración
(seam `code:` en `create` + harness hornea `ABCD2345` — verificado byte a
byte). Escalado al dueño: colisión de build number con la rama
experimental kotlin (`1.20.0-beta+86` vs activa — decisión de producto:
renumerar al retomar o documentar como archivo muerto). Gate: analyze 0 ·
611 tests (596 + 15 v63) · quality_gate VERDE · bump 1.19.0-beta+87
(visible 64).

