# HALLAZGOS v57 — Goldfish diario: el respaldo blindado, el golpe de 44 universal y el reposo que ya no se apaga

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-18 · **Versión de
entrada:** 1.18.0-beta+80 (visible 57, estado `0947445`, CI run
49981777991 y Build run 49981777865 verdes). **Salida:**
1.18.0-beta+81 (visible 58). **Alcance:** ronda EGM diaria (cron 12:00,
Job 564512). Tres auditorías Goldfish de contexto fresco y read-only en
paralelo (código/lógica · GUI y accesibilidad · drift documental,
dependencias y permisos) sobre el cierre v56 — 21 hallazgos, 21
aplicados, 0 escalados nuevos. EG: analyze 0 · 510/510 · gate visual
VLM LIMPIO (17 goldens regenerados y auditados, entra `/tasas`) ·
quality_gate VERDE.

> Nota de serie (GF-C1): no existe `HALLAZGOS_v55.md` POR DISEÑO — la
> v55 fue ronda del dueño sin auditoría Goldfish propia, el mismo patrón
> de la v50 documentado en `HALLAZGOS_v51.md:16-18`. Queda dicho aquí
> para que ningún rastreador de huecos lo busque en vano.

---

## A · Código y lógica (11 hallazgos)

### GF-A1 · P2 — `ticketFile` resolvía rutas sin validar: un respaldo hostil lee/escribe FUERA de `tickets/`
**Evidencia:** `lib/services/ticket_files_vm.dart:69-78` — el ref viaja
directo al path y `isTicketPath` solo descarta `data:`. Vía de
ESCRITURA (`restoreTicketFiles`): un respaldo con
`'tickets/../valorave.data.hive'` sobrescribía la caja de datos al
rehidratar. Vía de LECTURA (`collectTicketFiles` vía `loadTicketBytes`):
un REPLACE hostil planta `Purchase.ticketPhoto = 'tickets/../<archivo>'`
y el respaldo semanal lo incrusta base64 en el JSON que el usuario
comparte. **Fix:** token `kTicketRefPattern`
(`^tickets/[A-Za-z0-9._-]+\.jpg$` — solo el patrón que `saveTicketFile`
produce) como punto de CHOKE en `ticketFile`: leer, reescribir, borrar y
restaurar pasan todos por ahí. Sin cambios de formato. **Test:** v57
(8 refs legítimos/hostiles).

### GF-A2 · P3 — el import de Ajustes duplicaba la construcción de backup.dart
**Evidencia:** `settings_system.dart:161` llamaba `importBackup` y luego
RECOMPUTABA todo: el merge corría DOS veces (dedupe O(records²) doble,
`:177-183`) y el replace se reconstruía a mano (`:204-234`, familia
COD-1 — el fix v44 vivió solo en backup.dart). **Fix:** `BackupResult`
lleva el `AppData` FINAL (`data`) y la UI importa `data` directo; una
sola verdad (§1.4). **Test:** v57 (merge conserva pares manuales
locales; replace restaura los del respaldo por construcción; errores con
`data: null`).

### GF-A3 · P3 — override de módulo con id muerto PINABA la fuente default
**Evidencia:** `store.dart:84-95` (`contextOf`): un id muerto
(`'ves-parallel'` de pre-v50) que llegaba por settings de un respaldo
viejo resolvía al default `'ves-bcv'` y SE APLICABA — el Conversor
quedaba clavado a BCV aunque la fuente global del usuario fuera otra.
El setter defendía «inválido borra»; la lectura no. **Fix:** guard
`if (valid != sourceId) return;` — el id solo se aplica si es VIVO, el
módulo cae a la fuente GLOBAL. **Test:** v57 (respaldo con id muerto →
global `ves-avg`; override VÁLIDO sigue aplicándose).

### GF-A4 · P3 — código huérfano con trampa latente
**Evidencia:** `currencies.dart:698-706` — `missingFocusCurrencies()` sin
ningún uso vivo (el aviso honesto real vive en Lista/checkout con
conteo propio desde v54/v56); `room_transport.dart:108-113` —
`RoomMode.from` sin rama `'servidor'` (si se cablea para el `m=` de un
QR, modo Servidor → Cerca en silencio). **Fix:** función muerta
RETIRADA con su test (evoluciona sin peso muerto) y `'servidor' =>
RoomMode.servidor` añadido a `from`.

### GF-A5 · P3 — «13 claves» superviviente en tres comentarios
**Evidencia:** `models.dart:1153/:1827` y `backup.dart:53` citaban el
agregado con 13 claves; MVP-CRUD §2 (verdad): 16 (13 originales +
customRates/accounts v23 + manualPairRates v42). **Fix:** «16 claves»
en los tres sitios (familia GF-C4 v56).

### GF-A6 · P3 — nombre de test describiendo el comportamiento retirado en v20
**Evidencia:** `store_test.dart:444` — «dedupe <60s y máx 10»: la
ventana de 60 s murió con v20 (hoy dedupe mismo día). **Fix:**
renombrado a «dedupe mismo día y máx 10 (v20)», asserts intactos.

### GF-A7 · P3 — el cliente SSE solo partía por `\n\n`: un servidor CRLF quedaba mudo
**Evidencia:** `sse_stream.dart:68-72` — el spec SSE permite `\r\n` y
con CRLF jamás hay dos `\n` consecutivos: el stream «conectaba» y NO
empujaba nada (el peor modo de fallar para un push silencioso).
**Fix:** normalización CRLF→LF del buffer antes de buscar el separador
(segura ante un `\r\n` partido entre chunks: el buffer se re-normaliza
entero por chunk). **Test:** v57 con adaptador dio falso: servidor CRLF
emite (2 casos, incl. frame partido entre chunks).

### GF-A8 · P3 — `ConverterState.fromJson` no reparaba el par igual
**Evidencia:** `models.dart:1173-1176` — el invariante «jamás X→X»
(§2.1) solo se defendía en escritura (`setConverterPair`); un respaldo
con `{"from":"USD","to":"USD"}` revivía el par prohibido (Conversor a
«sin tasa» con selects iguales). **Fix:** reparación al revés en el
parse, espejo del guard del setter. **Test:** v57 (USD→USD → VES;
COP→COP → USD; par legítimo intacto).

### GF-A9 · P3 — el recordatorio del worker nunca llegaba al centro de notificaciones
**Evidencia:** `workmanager_service_vm.dart:60` — `reminderCheck` sin
`persist:` mientras su gemelo `checkProductTargets` sí lo pasaba: el
aviso con la app CERRADA salía solo por el canal del sistema y el anillo
(50) quedaba sin la entrada kind reminder (§7; el camino in-app sí
persistía). **Fix:** mismo `persist` que el gemelo; el claim por día ya
deduplica contra el camino in-app. **Test:** cubierto por el patrón
`alerts_drain_test` (persist 1:1); el cableado del worker es
inaccesible para unit (Workmanager), verificado por revisión.

### GF-A10 · P3 — `AlertEngine._pending` no se drenaba nunca in-app
**Evidencia:** `alerts.dart:41/:366-391` — el acumulador solo lo vaciaba
el worker (`drain`); en la app viva crecía monótonamente con futuros
completados (singleton de sesión). **Fix:** autolimpieza
`job.whenComplete(() => _pending.remove(job))` — el drain del worker
sigue intacto (copia antes de limpiar).

### GF-A11 · P3 — `addRecord` persistía y notificaba A MEDIAS
**Evidencia:** `store.dart:581` — `addStore` corría DENTRO del
`.map()` perezoso: reasignaba `_data`, persistía (jsonEncode COMPLETO)
y notificaba con el estado intermedio, y el persist final volvía a
serializar todo. **Fix:** el alta de tienda sale del map (mismo
criterio: trim + sin duplicados case-insensitive) y entra UNA vez con
un solo persist/notify. **Test:** v57 (listener cuenta 1; tienda
agregada; sin duplicados case-insensitive).

## B · GUI y accesibilidad (5 hallazgos)

### GF-B1 · P2 — el trigger de VeSelect conservaba la línea `border` que v56 sacó de los inputs (1.4.11)
**Evidencia:** `controls.dart:1426-1429` — la línea de reposo del
trigger (la ÚNICA frontera del control, con uso vivo en el selector de
banco del alta de cuentas) medía 1.36:1 claro / 1.50:1 oscuro: el 4.º
sitio que GF-B1 v56 dejó atrás. **Fix:** `scheme.input` (line-strong,
≥3:1), mismo apuntado que VeInput. **Gate:** golden ajustes
regenerado + VLM.

### GF-B2 · P2 — las celdas VACÍAS del código de sala eran casi invisibles (1.4.11)
**Evidencia:** `code_cells.dart:207-216` — el reposo (celda vacía sin
foco) usaba `scheme.border` sobre su propio fill `muted`: 1.21:1 claro
/ 1.31:1 oscuro. Las 8 celdas son la única frontera del campo de
código (Sala → Unirme, §6). **Fix:** reposo → `scheme.input` (3.16:1
sobre `muted` claro / 3.08:1 oscuro); activo/lleno/error/completo
intactos. **Gate:** golden sala_unirse regenerado + VLM (observación
subjetiva de tenue en oscuro registrada en §E: la cifra calculada da
3.08:1, el estándar del repo).

### GF-B3 · P2 — `VeBtn` sm (36) era el ÚNICO control del kit sin caja de golpe 44
**Evidencia:** `controls.dart:84-90/:244-247` — 48 usos por debajo del
piso del producto (§9: botones sueltos 44): «Vaciar» de la Lista, pads
de PIN, banner de sala, centro de avisos, filtros. **Fix:** envoltorio
de golpe 44 centrado para sm (patrón VeChip/VeIconBtn): el visual NO
cambia, el golpe sí; md=44 y lg=52 intactos. **Test:** suite completa
verde (sin overflow); golpe 44 del kit ya cubierto por
`ve_kit_test`/`v47_test` (Material interno sigue 36/44/52).

### GF-B4 · P3 — `RateBadge` medía ~30 px de golpe
**Evidencia:** `ui.dart:1130-1140` — la píldora de fuente (único uso
vivo: SourcePills en Ajustes → Monedas) sin el wrapper de golpe que sus
hermanos sí tienen. **Fix:** caja de golpe 44 centrada solo con onTap
(la píldora pasiva no reserva aire). **Gate:** golden ajustes + VLM.

### GF-B5 · P3 — el gate visual no capturaba `/tasas` (Cotización)
**Evidencia:** `visual_gate_test.dart` — la pantalla de datos
protagonistas (ruta top-level, puerta «Ver tasas» del Inicio, todas las
filas de tasa con su código de colores) jamás pasó por el VLM.
**Fix:** rama `/tasas` en el arnés + captura `vg_movil_tasas` → 17
goldens. **Gate:** auditada LIMPIA (§E).

## C · Drift documental, dependencias y estandarización (5 hallazgos)

### GF-C1 · P3 — `HALLAZGOS_v55.md` ausente sin nota que lo explique
**Evidencia:** los huecos v29/v30/v35 están documentados y la v50
justificada; la v55 (ronda del dueño) quedó sin decir. **Fix:** nota de
serie en la cabecera de ESTE archivo (no se reescribe historia).

### GF-C2 · P3 — bits de ejecución invertidos: 158 archivos con +x y los 4 scripts sin él
**Evidencia:** `git ls-files -s` — pubspec/CHANGELOG/README y hasta un
PNG con 100755; `quality_gate.sh`, `rotar_bitacora.sh` y los dos
servidores de preview con 100644. Impacto funcional nulo (todos los
invocadores usan `bash`/`node`), ruido de estandarización. **Fix:**
`git update-index --chmod` — 4 scripts ejecutables, 158 archivos al
modo normal.

### GF-C3 · P3 — `ci.yml` era el ÚNICO workflow sin bloque `permissions:`
**Evidencia:** `ci.yml` heredaba el default del repo para el token del
job; `build.yml` (contents: write, comentado) y `limpieza-artefactos.yml`
(actions: write) sí lo declaran. **Fix:** `permissions: contents: read`
a nivel de workflow (mínimo privilegio).

### GF-C4 · P3 — cifra de suite citada (500) vs conteo estático (494) — RESUELTO por medición
**Evidencia:** el conteo estático de `test(`/`testWidgets(` da 494
declaraciones pero el reporter de runtime contó **500** (y tras esta
ronda: 510). El desfase del conteo estático es un artefacto de grep
(declaraciones anidadas en bucles), NO un drift documental: las citas
de «500/500» de v56 eran correctas. **Fix:** sin cambio de docs —
verificación runtime registrada aquí.

### GF-C5 · P3 — el bloque de notas por ronda de version.dart se quedó en v55
**Evidencia:** `version.dart:10-37` acumula notas (v50/v51/v53/v55)
pero la constante '57' era de la ronda v56 sin nota (v52/v54 tampoco:
patrón irregular). **Fix:** notas v56 y v57 añadidas; constante →
'58'.

## D · Verificado limpio (sin cambios)

- **Motor de tasas, store/persistencia, RoomController/transport,
  alerts (9 kinds, cooldown, histéresis), workmanager (respaldo semanal,
  retención 4), rate_history, backup (merge por id, conteos v56),
  sse_stream (fusión, pausa en background), fmt (RFC-4180, parseLocaleNum),
  cachea, bancos (27 VE + catálogos), providers** — intactos salvo los
  hallazgos listados (patrón por patrón, con los 9 timers de sala
  cancelados y guards tras await verificados).
- **Permisos:** los 15 del manifest cada uno con uso real (BT/Nearby/
  WiFi/instalador/widget/cámara/biometría/post_notifications/
  exact_alarm/boot); firma v2 + minify + split-debug-info; deep link
  `valorave://sala` con su MethodChannel.
- **Workflows:** Flutter 3.47.5 pinneado en CI y Build; matriz 4 ABI +
  ZIP con LEEME y checksums; release verifica los 4 antes de publicar;
  dependabot de actions. (permissions de ci.yml: GF-C3.)
- **Dependencias:** 40 directas + 4 dev con import real, cero altas
  nuevas v55→v57, lock consistente, comentarios del pubspec al día.
- **Secretos:** 0 patrones en tracked; .gitignore cubre build/
  .dart_tool/keystore/.env; sin archivos sueltos (temp/log/capturas).
- **Skills:** 67 ≡ skills-lock.json; scripts/ y tools/ completos
  (quality_gate, visual_gate con arnés 17, web_preview con ROOT
  relativo, rotar_bitacora con modo prueba).
- **Terminología del dueño:** «escuchar»/«escanear» intacta en UI.

## E · Escalados y observaciones

- **Ninguno escalado nuevo esta ronda.** ESC-4/5/6/7, csv 7/8 y la
  política CONF-6 sobre `main` siguen en pie como decisiones del dueño
  (HALLAZGOS_v41..v54).
- **Tofu de emojis en goldens** (nota de herramienta v54): el pad del
  PIN y los chips del PIN de la Sala Viva pintan ▯ en las capturas
  porque el entorno de tests no carga fuente de emojis; en dispositivo
  renderiza. Sin cambios.
- **Icono «Pago Móvil» como rectángulo hueco en golden del Conversor**
  (nueva observación de herramienta, misma familia): el glifo Lucide no
  está en las fuentes cargadas por el arnés del gate; en dispositivo
  renderiza (los iconos del kit cargan por el bundle de la app). Sin
  cambios; si una ronda futura toca el arnés, añadir la fuente Lucide a
  `_cargarFuentes`.
- **Observaciones del gate visual (no bloqueantes, VLM):** el reposo de
  las celdas vacías del código se lee «tenue» en oscuro a juicio del
  VLM (la cifra calculada da 3.08:1 sobre `mutedDark`, estándar del
  repo cumplido); los saltos verticales del Conversor (cifra → acciones
  → keypad piso fijo) y el scroll bajo la barra son el patrón
  calculadora v23.2; «Bs» en violeta de las filas Manual es el color de
  dato §5 (manual violeta); la píldora activa de Historial se lee «más
  alta» por el relleno de tinta (píldora activa v25, todas VeChip con
  el mismo golpe); badge de versión y textos secundarios en oscuro
  dentro del AA (mutedFg 6.92:1).
