# HALLAZGOS v48 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-13 · **Versión de
entrada:** 1.18.0-beta+71 (visible 48). **Salida:** 1.18.0-beta+72
(visible 49). **Alcance:** 3 Goldfish EGM con contextos frescos y
read-only — (A) código/configuración, (B) GUI/accesibilidad y (C)
dependencias/permisos/drift documental — sobre el estado `ecbfc45`
(v47, CI/Build verdes). EGM operativo: egm.dev respondió 200; skills
repo `.agents/skills` (67 ≡ lock, hashes verificados 6/6 por muestreo)
y del entorno (flutter-unslop · anti-slop-design · unbland · VLM ·
REA×5) presentes. **No re-reportados:** los hallazgos v42–v47
(verificados por muestreo por los tres Goldfish: siguen reparados —
destacados v47 COD-1..9 y B-1..B-12 confirmados uno a uno en el
código) ni los escalados ESC-4/ESC-5 y csv 7/8 (siguen en pie,
decisión del dueño).

---

## A · Código y configuración

### COD-1 · P2 — El hub BT PERDÍA el primer fragmento de cualquier línea partida en varios eventos de datos
**Evidencia:** `lib/services/bt_hub.dart:284-304` — `takeBytes()`
VACÍA el builder; si el chunk llegó sin NINGÚN `0x0A`, `start == 0` y
el re-add condicional (`if (start > 0)`) destruía el fragmento
completo. El plugin nativo lee en ráfagas de 8192 (`BtSppPlugin.kt:288/
292/361`) y `jsonEncode` escapa los saltos internos: en un mensaje
> 8191 B la ÚNICA `0x0A` es el terminador final, así que todo fragmento
previo caía en el caso `start == 0`; el «renglón» reconstruido era solo
la cola, `jsonDecode` fallaba y el `catch (_) {}` lo descartaba en
silencio. Efecto determinista: el `welcome`/`host_transfer` con una
lista poblada (items + members superan 8 KB con ~60 renglones) NUNCA
llegaba — el invitado se quedaba en «El anfitrión no respondió (¿código
correcto?)» aunque el anfitrión contestó, y el traspaso/relevo entregaba
una sala sin lista. Los transportes gemelos no tienen el bug
(`lan_hub_vm.dart` acumula String parcial; el test de v47 solo cubría
el tope 256 KB, no la fragmentación). **Fix:** re-añadir la cola
INCONDICIONALMENTE — `b.add(pending.sublist(start))` (con `start == 0`
se re-preserva el chunk completo; con la línea cerrada `sublist(len)`
es vacío e inocuo) + puerta de test `feedForTest` (`@visibleForTesting`)
+ test de regreso: un `welcome` de 100 ítems partido en 8192+N llega
COMPLETO (sin el fix, `expect(welcome, hasLength(1))` falla).

### COD-2 · P2 — «Cerca» (Nearby) decodificaba el payload con `String.fromCharCodes`: todo carácter no-ASCII llegaba mojibake
**Evidencia:** `lib/services/nearby_hub.dart:255` — el emisor manda
UTF-8 real (`nearby_hub.dart:313-314`: `utf8.encode(jsonEncode(...))`);
`fromCharCodes` sobre bytes crudos mapea cada byte a Latin-1: «Papel
higiénico» llegaba «Papel higiÃ©nico», «Café molido» → «CafÃ©».
Afectaba a nombres de ítems, `checkedBy`, nombres de sala y de miembros
en AMBAS direcciones. Los otros tres transportes sí decodifican bien
(`bt_hub.dart:292` `utf8.decode(line)`, `lan_hub_vm.dart` con
`allowMalformed`) — era el único sitio del repo con este patrón en un
borde de red. El contrato v39 citado en el propio saneador
(`room_transport.dart:402-406`) y MVP-CRUD §6 quedaban rotos en el
transporte Cerca. **Fix:** helper top-level `decodePeerPayload` —
`utf8.decode(bytes, allowMalformed: true)` — usado por el callback de
recepción. Tests: acentos íntegros (con aserción inversa que documenta
que `fromCharCodes` SÍ corrompía) y byte malformado sin lanzar.

### COD-3 · P3 — `applyRemoteRoomEvent('item_add')` sin id conocido caía a `addToCart`, que fusiona por nombre+precio y DESAPARECÍA el id remoto
**Evidencia:** `lib/data/store.dart:1309-1317` — un `item_add` remoto
cuyo id NO está en el carrito pero cuyo (nombre, precio, moneda) SÍ, no
se insertaba: se absorbía en la fila local (que conserva SU id) y el id
del autor se perdía. Escenario real: dos editores agregan el mismo
renglón a la vez (el caso de uso de la sala — «Huevos» concurrentes);
cada lado terminaba con UNA fila qty 2 con ids distintos; el siguiente
`item_update`/`item_remove` por id del lado contrario era un no-op
silencioso (§6 «operaciones granulares» incumplido; nada
re-sincronizaba hasta un re-join). El test de store solo cubría
item_add con nombre fresco, nunca la colisión. **Fix:** en la rama
`else` el ítem remoto se inserta CON SU ID (push directo con espejo del
guard de `addToCart` para el id vacío) — la fusión por nombre es
semántica de captura LOCAL, no de eventos con id. Test: mismo renglón
concurrente → DOS filas con SUS ids, y los granulares por `remote-9`
aplican (checked/remove).

### COD-4 · P3 — El respaldo semanal automático fallaba en silencio total
**Evidencia:** `lib/services/workmanager_service_vm.dart:146-148` —
`autoBackup` (§10: «respaldo … automático semanal con retención 4»)
tragaba la excepción sin rastro: disco lleno, `path_provider` sin
resolver o permiso revocado podían fallar indefinidamente sin UNA línea
en el registro local — el dueño creía tener respaldos y no tenía
ninguno. En el MISMO archivo los otros dos catches del worker ya dejaban
rastro desde v46 COD-A2 (`VeLog.e('worker:rates-sync', ...)`,
`VeLog.w('respaldo-widget:dolares', ...)`) y el bloque de alertas
también; solo la pieza que protege los datos del usuario quedó muda.
**Fix:** `} catch (e) { VeLog.w('worker:backup', 'respaldo semanal
falló: $e'); }` (patrón del propio archivo; el worker sigue sin
bloquearse).

## B · GUI y accesibilidad

### B-1 · P2 — El selector de tasa del Conversor era tappable sin rol `button`; su gemelo de la Lista sí lo declara
**Evidencia:** `lib/features/converter/converter_screen.dart:1138-1196`
— el `InkWell` del control primario delineado («BCV · hace X min») sin
ningún `Semantics`; es la ÚNICA vía para abrir la hoja «Fuentes de USD
→ VES» desde el Conversor. El gemelo del kit, `_SelectorTasa` de la
Lista (`lista_screen.dart:987-993`), sí cumple con el mismo layout.
Clase exacta corregida en B-1 v46 (RateTile), B-7 v46 y B-2 v47.
**Fix:** `Semantics(button: true)` alrededor del InkWell (patrón B-2
v47, sin cambiar un píxel). **Sin label a propósito:** el texto visible
ES el estado real (fuente + frescura) y TalkBack debe seguir oyéndolo;
el gemelo de la Lista sí lleva label porque allí el texto es contextual.

### B-2 · P2 — `VeSegmented` del rango de Análisis y de «Tipo de cuenta» a golpe real ~28 px
**Evidencia:** `lib/features/insights/insights_screen.dart:104-113` y
`lib/features/settings/cuentas_pago_movil.dart:272-279` — sin
`height:` → default 32 menos el padding interno de 2 px = fila táctil
real de 28 px, fuera de las excepciones documentadas §9 (botones
sueltos 32, steppers 36, chips Cashea 36). Sus gemelos del MISMO kit ya
van a 44: anclas de Análisis (H-39), fecha del Conversor (H-22) y los
segmented «Tipo de cobro»/«País» de la MISMA hoja de Cuentas — dos
controles apilados en la misma pantalla con golpe distinto. **Fix:**
`height: 44` en ambos (el parámetro ya existía; el visual de píldora no
cambia). El test H-39 de widgets_test se adaptó conservando y
reforzando la intención (ahora exige DOS VeSegmented a 44 — barra y
rango — y ubica la barra por su «Divisas»).

### B-3 · P3 — ListTiles crudos con `onTap` sin rol `button` (familia B-2 v47/B-7 v46) en exportación, Actualizaciones y editor
**Evidencia:** `lib/widgets/export_sheet.dart:217-230` (formatos «CSV /
Imagen PNG / PDF») y `258-282` («Compartir»/«Copiar» y «Guardar en el
dispositivo»); `lib/features/actualizaciones/actualizaciones_screen.dart:669-694`
(release → abrir página) y `802-818` (fila de APK — la CTA principal de
descarga/instalación de la pantalla); `lib/features/lista/item_editor.dart:161-167`
(opciones del autocompletado de tienda). Todos `ListTile` con `onTap`
sin `Semantics(button:)`: el nodo anunciaba el texto sin rol, la acción
vivía solo como gesto del InkWell. **Fix:** `Semantics(button: true,
label: …)` por fila con la acción REAL en el label («Exportar como
CSV», «Descargar e instalar Teléfonos modernos · arm64-v8a», «Abrir la
release …», «Usar la tienda «X»» — gemelo B-5 v47) y solo `button`
donde el texto visible ya ES el estado. Cero píxeles.

## C · Higiene y drift documental

### DEP-1 · P3 — `.gitignore` NO cubría `.env` ni `.secrets` (hueco de higiene de secretos)
**Evidencia:** `.gitignore:34-38` — el bloque «Keystore y secretos»
contenía solo `*.pem`, `*.p12`, `*.pfx` y `secrets/` (carpeta SIN
punto); ninguna entrada para `.env`/`.secrets`. No había ningún `.env`
trackeado (0 hits) y ninguna ronda previa lo trató: hallazgo NUEVO. La
dominancia del contrato («Commitear tokens, API keys o secretos:
NUNCA») dejaba la convención más común de colar un token sin cubrir.
**Fix:** `.env`, `.env.*`, `*.env`, `.secrets/` + `!.env.example`
(menor del GF final, blindaje latente). Verificado con
`git check-ignore`: `keystore.properties.example` NO queda ignorado y
ningún archivo trackeado matchea los patrones nuevos.

## Test de la ronda

`test/v48_test.dart` — 5 tests: (1) COD-1 un `welcome` de 100 ítems
> 8192 B partido en dos chunks llega COMPLETO (sin el fix falla —
regresión real); (2) COD-2 los acentos llegan íntegros con aserción
inversa documental (`fromCharCodes` corrompía); (3) COD-2 byte
malformado no lanza (allowMalformed); (4) COD-3 mismo renglón
concurrente → dos filas con SUS ids y los granulares aplican; (5) B-2
`VeSegmented(height: 44)` mide 44 reales. `test/widgets_test.dart`
adaptado (H-39): conserva y refuerza la aserción del segmented a 44
(2 en pantalla + barra ubicada por «Divisas»). Suite completa: 440/440
(435 de v47 + 5).

## Goldfish final del diff (paso 4 del cierre) — APROBADO

Revisión fresh-context read-only del diff completo (14 archivos + test
nuevo), hunco por hunco contra el código real. Los 8 hallazgos
correctamente implementados; 0 regresiones ocultas; prohibiciones
AGENT.md limpias (0 mocks en lib/, sin tokens, es-VE, tests solo
reforzados). Verificaciones destacadas: el re-add incondicional es
correcto en los 3 casos (chunk sin `\n`, línea cerrada exacta,
varias líneas) y el tope 256 KB sigue antes; el `catch (e)` del worker
no bloquea; los Semantics envuelven sin romper hit tests y cada label
matchea su `onTap` real; `git check-ignore` confirma que
`keystore.properties.example` no queda ignorado; ningún test previo
dependía de la absorción remota (`store_test`/`room_test` usan
nombres/ids únicos). Único menor APLICADO antes del commit:
`!.env.example` tras `.env.*`. Riesgos documentados sin acción:
verbosidad TalkBack en los 6 ListTiles con label+texto (patrón
aceptado v47) y los renglones pre-v48 absorbidos sanan en el próximo
`list_replace`/traspaso (progresivo por diseño).

## Gate visual (3.5) — 12 goldens regenerados; SOLO 1 cambia por el fix real

- `vg_movil_analisis` — el ÚNICO cambio real: diff de píxeles
  (16,142)-(374,433) = el rango a 44 + el desplazamiento ~12 px del
  contenido inferior. Auditado con VLM (recortes antes/después):
  **VEREDICTO: LIMPIO** — control alineado, píldora sin desbordar, sin
  texto cortado, sin slop nuevo, es-VE intacto.
- `vg_movil_sala_viva_dark` — regeneración aleatoria documentada del
  gate: el diff (111,204)-(279,394) es EXACTAMENTE el tile del QR (el
  golden de la Sala se regenera siempre con datos aleatorios de la
  corrida).
- Los otros 10 goldens quedaron IDÉNTICOS byte a byte — incluidos los
  dos del Conversor (B-1 es Semantics sin píxeles) y los de Inicio/
  Productos/Lista/Ajustes/Historial.

## Verificado limpio (sin defecto, no se re-reporta)

**Código:** motor de tasas completo (manualPair con inverso, plan()
manual→directa→EUR→USD, unitsPerUSD con guard anti-ciclo, avgVes
derivado, gapPct); persistencia (hydrate blindado, flushAll LAS 4
cajas ✓v47, setManualPairRate retira inversa ✓v42, addPurchase id,
updatePurchase conserva paidTotalUSD ✓v45, backup merge con
manualPairRates, AppData.fromJson nunca lanza ✓v45); estado (flip
offline corta/reabre SSE y baja _sseConnected ✓v47, _scheduleNext
anula timer ✓v44, _sseDown con backoff, dispose completo); sala
(COD-4/COD-5/COD-6/COD-7/COD-8/COD-9 v47 confirmados uno a uno,
TOCTOU create/join ✓v43, listener con onError ✓v46, outbox sellado
✓v41, watchdog/relevo ✓v41, PIN sobrevive traspaso ✓v40); ingesta
campo a campo VE/CO/MX/BR/cripto/CDN/Frankfurter ✓v46, memo 30 s,
poda 180 días; features con guards mounted y tokens de generación;
alertas (claims/cooldown/histeresis/drain TASK-32); arranque (zone
guard + VeLog antes del primer await).
**GUI/AA:** regresión v47 B-1..B-12 los 12 confirmados en el código;
contraste con tokens reales (mutedFg claro ≈5.02-5.16:1, oscuro ≈7:1;
todas las opacidades de texto residuales decorativas o ≥3:1);
estados Loading/Empty/Offline/Error honestos con CTA; golpes 44
muestreados (VeIconBtn/VeCheckbox/VeToggle/PIN/swap/precisión);
escala canónica documentada (steppers 36, chips Cashea 36, VeBtn sm
36) NO re-reportada; es-VE sin textos en inglés; escape/foco OK en
todas las hojas; fixes v42-v46 sin regresión por muestreo.
**Deps/permisos/drift:** 42 dependencias con import real y floors ≡
lock ≡ pin 3.47.5 (0 dependencias nuevas desde v47); las 15
uses-permission verificadas una a una con uso real hoy; manifest sin
drift (deep link, FileProvider, 3 receivers ≡ 3 clases Kotlin ≡
widget_service); pins androidx.test 1.5.2/1.5.0/3.5.1 presentes
(reparación v47); CI/Build con cobertura §4 intacta (4 APK + ZIP con
LEEME y checksums, cache en ambos, secretos solo por env, sin echo);
skills 67 carpetas ≡ 67 entradas de lock con hashes verificados 6/6;
drift documental LIMPIO por muestreo amplio (§2 16 campos/21 semillas,
§3 19 fuentes/kMaxDays 180, §5 banner 15 min/memo, §6 code 8/PIN
3-o-4/outbox sellado, §7 9 kinds/worker 1 h, §9 22 pantallas/9 rutas
shell, §10 flushAll 4 cajas/retención 4, §11 escáner, §12 4
shortcuts, §13 ShareFormatSpec, §14 matriz retirada); cabeceras
al día; version.dart = build − 23 (48 = 71 − 23 al entrada);
CHANGELOG hot = 3 versiones y WARM 10/10 en límites; README «58
bancos» ≡ realidad (el asset 59 es el badge Zelle usado); secretos
0 hits en tracked files (los 5 «sk-» son falsos positivos de prosa y
nombres de fuente); ramas limpias (main + dp4-paridad, sin
huérfanas); scripts del contrato correctos (quality_gate con drift
4/4, rotar_bitacora con --prueba, visual_gate con goldens v47);
`setup_flutter.sh` NO existe en el repo y nada lo referencia — sin
drift asociado (el pin de Flutter vive en los workflows).

## Escalado al dueño (sin cambios)

- **ESC-4** (Releases huérfanas desde v22.4) y **ESC-5** (política de
  normalización de legados COP/MXN) siguen en pie, sin decisión del
  dueño a la fecha. No se tocan por iniciativa propia.
- **csv 7/8** (instalable con el floor 3.13 desde v46 C-11): sigue como
  decisión del dueño.

## Cierre (7_PERSIST → 8_CI → 9_CLOSE)

- Push único de la ronda: `ecbfc45..b7afdfb` (8 commits conventional
  es-VE: fix sala COD-1/2/3 · fix worker COD-4 · fix a11y B-1/2/3 ·
  chore repo DEP-1 · test v48 · bump+goldens · docs · bitácora).
- **CI: run 49068133826 · success.** **Build: run 49068133827 ·
  success** — artefactos verificados por API: valorave-apk-universal
  (43,9 MB) · valorave-apk-arm64-v8a (18,4 MB) · valorave-apk-armeabi-
  v7a (17,7 MB) · valorave-apk-x86_64 (18,9 MB) · valorave-completo
  ZIP (87,3 MB) · valorave-simbolos (4,6 MB). Cobertura §4 intacta
  (4 APK + ZIP).
