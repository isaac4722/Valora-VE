# HALLAZGOS v46 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-11 · **Versión de
entrada:** 1.18.0-beta+69 (visible 46). **Salida:** 1.18.0-beta+70
(visible 47). **Alcance:** 3 Goldfish EGM con contextos frescos y
read-only — (A) código/configuración, (B) GUI/accesibilidad y (C)
dependencias/permisos/drift documental — sobre el estado `cc9b62b`
(v45). **No re-reportados:** los hallazgos v41–v45 (verificados por
muestreo: siguen reparados) ni los escalados ESC-4/ESC-5 (siguen en
pie, decisión del dueño). EGM operativo: egm.dev respondió 200 en esta
ronda (primera vez verificable en línea); skills repo `.agents/skills`
(67 ≡ lock) y del entorno presentes.

---

## A · Código y configuración

### COD-1 · P2 — Los saneadores del protocolo P2P rechazaban con EXCEPCIÓN datos de un par remoto
**Evidencia:** `lib/room/room_transport.dart` — el contrato propio de
`sanitizeItem`/`sanitizePatch` es «null si inválido», pero
`(m['quantity'] as num?)` lanzaba `TypeError` si el par manda el campo
como String (`"quantity": "3"` — cliente defectuoso o par forjador). La
excepción escapaba del listener sin `onError`
(`room_controller.dart`: `link.events.listen(_onEvent)`) y moría en el
zone guard de `main.dart`: evento descartado en silencio, sin
`room_error` ni rastro — el último agujero de la clase que el
endurecimiento v40 COD-7 / v41 COD-1 vino a cerrar. **Fix:** helper
tolerante `_numOf` (num real o String parseable, otra cosa → null) en
los 4 puntos de los saneadores + `onError` en el listen de eventos que
convierte cualquier sorpresa futura en `room_error` honesto con
`VeLog.e`. **GF final:** misma familia cerrada en el anuncio LAN
(`lan_hub_vm.dart` `parseAd` y `room_controller.dart` RoomAd — un
`'port': "6150"` de un par forjador ya no tumba el anuncio; cae al
puerto del kit). Tests: String parseable acepta, basura rechaza con
null sin excepción.

### COD-2 · P3 — Casts crudos en el borde de RED de la ingesta de tasas (misma familia del COD-6 v45, en la calle)
**Evidencia:** `lib/data/board.dart` (6 sitios: `row['promedio'] as
num?`, `fechaActualizacion as String?`, `v['valor'] as num?` y el
`n(String k)` de `_mid` que lanzaba ANTES de llegar a su
`num.tryParse`), `lib/data/history_api.dart` (`promedio as num?`) y
`lib/services/workmanager_service_vm.dart` (ídem). Un proveedor que
pasara `promedio` de número a String abortaba el bloque entero del
`for`: **ves-bcv Y ves-parallel se perdían juntas** aunque DolarAPI
respondió con datos usables (degradadas con error interno). **Fix:**
campo a campo con los helpers tolerantes ya existentes del v45
(`numOrNull`/`sOfN`) para que un campo mal tipado bote SOLO ese campo;
en el worker el `catch (_) {}` mudo ahora deja rastro con `VeLog.w`.
**GF final:** misma familia en `parseDolarVzlaBcv` (CDN del respaldo
BCV) y en el par de Frankfurter — también tolerantes.

### COD-3 · P3 — Red de seguridad del código nuevo v44.1/v45 (el gate dejó pasar COD-1/COD-2 v45 por huecos)
**Evidencia:** (a) el selector BCV/Paralelo de Análisis tenía NI UN
test; (b) `renderConversionPng` por formato (el corazón del COD-2 v45)
solo probaba la vía cuenta/cobro — feed 4:5 y post 16:9 del Conversor
sin prueba de dimensiones; (c) `cachea_test` asertaba solo los
`initialPct`, no los TOPE DE CUOTAS por nivel (el dato nuevo v44.1):
un nivel mal escrito pasaba el gate. **Fix:** `test/v46_test.dart` —
6 tests: String tolerante en la sala, niveles Cashea completos
(inicial 60/50/40/40/40/40 + cuotas 3/3/3/6/9/12), PNG del Conversor
1080×1350 y 1600×900, y widget test del selector (chips conmutan,
«Ambas» solo con datos de ambas series).

### COD-4 · P3 — `VeSparkline` seguía mudo para TalkBack en su otra llamada
**Evidencia:** el fix v45 B-2 envolvió SOLO la línea de Tasas; la
ficha de producto (`product_sheet.dart`) usaba el widget crudo y el
widget en sí no declara Semantics (sus hermanos VeBars y
VeTimelineChart sí). **Fix:** parámetro `semantic` + `Semantics` dentro
de `VeSparkline` (patrón VeBars, default «Gráfico de tendencia») y la
ficha pasa «Tendencia del precio en esta tienda».

### COD-5 · P3 — Helper muerto con semántica rota: `bOf`
**Evidencia:** `lib/core/models.dart` — las dos ramas del ternario de
`bOf` eran idénticas (`v == true`): el parámetro `fallback` era inerte;
nadie lo llamaba. **Fix:** eliminada (el patrón del archivo es
`j['x'] == true` en línea).

### COD-6 · P3 — Drift de comentarios (patrón COD-7 v45)
**Evidencia:** `room_controller.dart` «PIN de **4** emojis» vs real
3-o-4 desde v39 (MVP §6); cabecera de `room_transport.dart` «código de
**6 letras**» vs código real de 8 alfanuméricos (v39); doc de
`isDefault` DUPLICADO en `models.dart` (bloque huérfano); typo
«escrible» en la cabecera de `pubspec.yaml`. **Fix:** los 4
comentarios a la realidad. Solo comentarios, cero comportamiento.

## B · GUI y accesibilidad

### B-1 · P2 — Filas-selección sin anuncio «selected»: la clase B-3 v45 quedó incompleta fuera del kit
**Evidencia:** `RateTile` (hoja de fuentes de «Cotización principal»
— la acción es literalmente «toca una fila para usarla»),
`_CustomRateRow` (TUS TASAS) y `_CountryChip` (paso 0 del onboarding):
`InkWell` sin Semantics; el estado activo era SOLO visual (check,
tinta sólida). El estándar propio (`VeSegmented`, `VeChip` v45,
`RateBadge`) sí lo declara. **Fix:**
`Semantics(button: true, selected:, label:)` en las 3 — cero cambios
visuales.

### B-2 · P2 — El sidebar ancho (tablets/plegables) navegaba sin rol de botón ni estado activo, y con golpe de 36 px
**Evidencia:** `main_shell.dart` `_SideNavButton`: `GestureDetector` +
`Container(height: 36)` sin Semantics — su gemelo móvil `_BottomTab`
SÍ declara `button/selected/label`. El sidebar aparece con
`width ≥ 700 && height ≥ 500`: tablets y plegables ABIERTOS con dedo,
no solo escritorio. **Fix:** mismo `Semantics` que el gemelo + golpe
44 vía `SizedBox + Center` (la fila visual queda en 36). Goldens del
sidebar regenerados (posiciones centradas en la caja de 44).

### B-3 · P3 — Miniatura del ticket en el asiento de Historial: golpe anónimo
**Evidencia:** `history_screen.dart` — `GestureDetector` sobre el
`Image.memory` 56×56 que abre el visor, sin `Semantics(button:)` (el
patrón B-10 v44 arregló los hermanos de producto y recientes; este
sitio quedó fuera). **Fix:** `Semantics(button, label: 'Ver el ticket
de esta compra')`.

### B-4 · P3 — Renglón de la Lista: el tap edita pero no se anunciaba como botón
**Fix:** `button: true` en el Semantics existente del cuerpo (patrón
B-10).

### B-5 · P3 — Celda del calendario histórico: golpe efectivo de 38 px
**Evidencia:** `converter_history.dart` — `SizedBox(height: 42)` +
`Padding(all: 2)` interno: el `InkWell` medible quedaba en 38 (<44).
Precedente exacto B-6 v44 sin compensación aquí. **Fix:** Material
pinta la celda completa (golpe 44) y el padding respira DENTRO.

### B-6 · P3 — El contador «N resultados» de la paleta ⌘K caía bajo AA en ambos brillos
**Evidencia:** `command_palette.dart` — `onSurfaceVariant` al 75 % en
texto de 11 px: 3.24:1 claro / 4.44:1 oscuro (mismo patrón que VIS-25
v41 ya quitó del propio palette). **Fix:** tinta plena (5.43 / 6.92).

### B-7 · P3 — Residual de la clase B-10: filas tappable que TalkBack leía como texto
**Evidencia:** chip del código de la Sala (tocar COPIA), fila de
miembro de la Sala (abre el gobierno del anfitrión), card de sala
activa del lobby, fila de aviso del centro de notificaciones (tocar
MARCA LEÍDA), `_ModuleRow` de «Más», fila App Widgets y fila SSE de
Ajustes, fila de tasa manual de Ajustes — 8 sitios. **Fix:**
`Semantics(button: true, label: …)` con el nombre real de cada fila;
no cambia píxel alguno.

### B-8 · P3 — `VeInput` no ofrecía `textInputAction`: en formularios encadenados el IME nunca avanzaba campo
**Evidencia:** el `TextField` del kit cerraba con «Listo» (solo cierra
el teclado); el alta de cuenta encadena 6-7 campos y el usuario debía
volver a tocar cada uno. **Fix:** parámetro opcional
`textInputAction` + el default del kit propone `next` cuando hay
`onSubmitted`; el alta de cuenta cableada campo a campo (el último
campo de cada flujo cierra con done — en transferencia US es el
número, en VE/CO/MX la cédula).

## C · Dependencias, permisos y drift documental

### C-9 · P3 — MVP-CRUD §3: «Fuentes: 18» quedó corto — son 19
**Evidencia:** `all` tiene 19 `RateSource` (4 VES + 3 COP + 2 BRL +
2 MXN + 5 EUR + 3 USDT); `eur-manual` entró en v42. **Fix:** «Fuentes:
19 …».

### C-10 · P3 — MVP-CRUD §2: «15 claves AppData» quedó corto desde v42 — son 16
**Evidencia:** `toJson` escribe 16 claves: 13 originales +
`customRates` + `accounts` (v23) + `manualPairRates` (v42). **Fix:**
ambas menciones (§2 tabla y §10 del párrafo de persistencia).

### C-11 · P3 — `pubspec.yaml` floor `sdk: ^3.9.2` incoherente con el lock real
**Evidencia:** `pubspec.lock` exige `dart: >=3.13.0` y el CI pinnea
Flutter 3.47.5 · Dart 3.13.4 (v41 CONF-1) — con 3.9–3.12 el `pub get`
falla aunque el pubspec declara soporte; el comentario de csv quedó
congelado en la era v33. **Fix:** `sdk: ^3.13.0` + comentario al día
(subir csv a 7/8 queda como decisión del dueño, «preguntar primero»).

### C-12 · P3 — `AndroidManifest.xml`: doble drift del comentario del allowBackup
**Evidencia:** decía «minSdk 24 … el repo cierra minSdk 21 (§4.13)» —
el minSdk real ES 24 (`flutter.minSdkVersion`) y §4.13 ya no existe en
MVP-CRUD. **Fix:** comentario a la realidad (el tope es justo el
mínimo del framework). Solo comentario.

### C-13 · P3 — `PROGRESS_WARM.md` recurrencia del patrón C-8: el cierre v45 terminó en 7_PERSIST sin la ruta 8_CI→9_CLOSE
**Fix:** línea de cierre AÑADIDA (nunca reescrita) con el run verde de
esta ronda cuando CI/Build terminen — se hace al cierre, tras el push.

### C-14 · P3 — `docs/PROTOCOLO_SALA.md`: cabecera «Versión del protocolo: v40» mientras el cuerpo ya documenta v41
**Fix:** «v41 (sobre v40/F12)». Solo la cabecera; el cuerpo estaba al
día.

## Goldfish final del diff (paso 4 del cierre) — APROBADO

Revisión fresh-context read-only del diff completo (35 archivos). Los
menores sugeridos se APLICARON en esta ronda antes del commit:

- Sin botón muerto para TalkBack en los estados de borde:
  `button: canManage` en la fila de miembro de la Sala y
  `button: !s.offlineMode` en la fila SSE (GF-2).
- Cabecera de `GUIA_DE_LA_APP.md` al día (v46 — GF-3).
- Comentario de `csv` preciso (7/8 exigen ≥3.10.1, hoy instalable con
  el floor 3.13 — la subida queda como decisión del dueño) (GF-4).
- `VeSparkline` de la línea de tasas via `semantic:` del kit — un solo
  nodo Semantics, sin doble envoltorio redundante (GF-5).
- Familia COD-1/COD-2 en los sitios que el hallazgo inicial no cubría
  (anuncio LAN ×2, DolarVzla CDN, Frankfurter) — integrada arriba en
  COD-1/COD-2 (GF-1).

Tras los menores: analyze 0, suite completa verde y gate VERDE de
nuevo. Todo hallazgo quedó corregido o documentado; nada pendiente.

## Gate visual (3.5) — 12 goldens regenerados y auditados con VLM

3 goldens cambian frente a `cc9b62b` y los 3 se auditan con VLM:

- `vg_desktop_inicio` — **VEREDICTO: LIMPIO.** El único cambio visual
  es el centrado de las filas del sidebar en su caja de golpe 44
  (B-2). Notas del VLM fuera de alcance: el texto del héroe dice
  «sin dato del día anterior» CON tilde (falsa alarma) y «vs» es la
  palabra de comparación del §9 (diseño, no defecto).
- `vg_desktop_productos` — sin slop NUEVO. Los 9 señalamientos son
  preexistentes ya clasificados (chips deslizable §9, CTA fijo abajo
  del alta única v39 — orden del dueño, sparkline vive en la FICHA,
  seed de 2 productos en el viewport, metadatos con mutedFg AA
  verificado en v45) o falsos positivos (la fecha 01-oct-2026 es el
  PASADO real: hoy es 2026-12-11). El diff de píxeles es solo el
  sidebar (B-2).
- `vg_movil_sala_viva_dark` — **VEREDICTO: LIMPIO (sin slop nuevo).**
  El tofu del PIN de emojis es el artefacto conocido del entorno de
  goldens sin fuente emoji (clasificado v44/v45; en dispositivo
  renderiza con la fuente del sistema).

## Verificado limpio (sin defecto, no se re-reporta)

Fixes v41–v45 sin regresión por muestreo (paidTotalUSD en checkout y
getter, token `_historicGen` y `_loadGen`, hydrate blindado, poller
`_timer`/`_autoPaused`, `manualPairRates` en merge/replace/UI, motor
de tasas con manual-pair/inverso/EUR/USDT-derive, ingesta SSE/poll con
memo 30 s, etiqueta «Ayer» por día real, routing ABA en la hoja US,
motor de imágenes por spec y pie QR honesto, heatmap/banner/chips/
placeholders v45); sala (protocolo 8 chars con RNG seguro, outbox
sellado, relevo/traspaso, TOCTOU create/join, timers/listeners
emparejados); 0 hits de patrones prohibidos y 0 mocks en lib/; 38
dependencias con import real y lock coherente; 15 uses-permission con
uso verificable; paleta v44.1 coherente en TODO el nativo; secretos →
0 (grep de patrones de credenciales); CI/Build sin retirar cobertura
(4 APK + ZIP con LEEME y checksums); skills-lock 67/67 hashes OK;
ramas limpias (main + dp4-paridad); version.dart visible = build − 23.

## Escalado al dueño (sin cambios)

- **ESC-4** (Releases huérfanas desde v22.4) y **ESC-5** (política de
  normalización de legados COP/MXN) siguen en pie, sin decisión del
  dueño a la fecha. No se tocan por iniciativa propia. **Nuevo
  contexto de C-11:** subir `csv` a 7/8 (Dart 3.10.1+) ahora es
  instalable en el CI con el floor 3.13 — queda documentado como
  decisión del dueño.
