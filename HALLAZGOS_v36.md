# HALLAZGOS v36 — F1..F12 del dueño

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-11-29 · **Versión:** 1.18.0-beta+60 · visible 37
**Alcance:** F1 botones/espaciado · F2 selector de tasas a una línea · F3
Historial en Más · F4 conversor (tamaño, inputs, swap) · F5 precisión
Redondeo/Preciso · F6 fuentes y nomenclatura ISO 4217 · F7 Lista · F8
Producto y su capa · F9 Análisis · F10 Ajustes y repetición de eventos ·
F11 Notificaciones · F12 Sala en vivo (GUI + seguridad).

**Nota de entorno:** el sandbox se recicló y se perdió el clon local de v35.
Se reconstruyó el entorno (Flutter 3.47.4, repo dp4 en v34) y se
**reaplicaron los hallazgos v35** (frescura de la Lista, clipboard sin
etiqueta duplicada, AA del nombre de tasa, pills sin salto, Sala sin rol
duplicado, plurales) junto con F1..F12.

---

## Causa raíz y cambios

### F1 · Botones y espaciado (transversal)
- **Causa:** `VeStickyBar` dejaba 6 px de papel bajo los botones; la barra de
  la Bienvenida medía 76 px + 10 px extra; el pie del producto tenía una
  sola acción a todo lo ancho.
- **Cambios:** `VeStickyBar` padding `8/0`; barra de Bienvenida 60 px sin
  respiro extra; pies del producto con dos `Expanded` (Eliminar/Agregar y
  Cancelar/Crear); puntos de Bienvenida acotados al hueco real (130 px por
  lado).
- **Archivos:** `widgets/ve/compose.dart`, `welcome_screen.dart`,
  `product_sheet.dart`.

### F2 · Selector/sección de tasas a una línea
- **Causa:** el selector del Conversor era un `Column` de dos líneas y la
  tarjeta de la Lista añadía «· Oficial».
- **Cambios:** una sola línea `Text.rich` — nombre coloreado (17) +
  secundaria (11) con `1 BASE = N QUOTE`, dirección de la fuente si es
  puente y frescura. La Lista usa el mismo lenguaje y elimina la etiqueta
  secundaria. La fila de fuentes muestra `BASE → QUOTE · hace X`.
- **Archivos:** `converter_screen.dart`, `lista_screen.dart`,
  `rate_sheet.dart`, `currencies.dart` (`shortLabel`, `pairCode`).

### F3 · Historial en Más
- **Causa:** el acceso vivía en la Lista y en el atajo de Inicio.
- **Cambios:** módulo «Historial» en `MoreScreen` (ruta `/historial`,
  `push`, back conservado); la tarjeta se retiró de la Lista. La ruta, el
  estado y la navegación de retorno se conservan.
- **Archivos:** `more_screen.dart`, `lista_screen.dart`,
  `app_widgets_test.dart`.

### F4 · Conversor: tamaño, inputs y swap
- **Causa:** el teclado medía 56 px por tecla y el selector dos líneas → el
  cuerpo scrolleaba; los inputs iban amount-left/selector-right sin foco
  visual; el swap tenía una fila de 44 px que solo medía el botón.
- **Cambios:** teclas 50 px (font 28); selector a una línea (F2); filas
  `[De/A] [divisa] [símbolo] [monto derecha]` con caja delineada en el lado
  activo; swap a todo el ancho, botón 44×44 centrado, rotación intacta.
  Verificado: `H-30` `maxScrollExtent == 0` en 390×844.
- **Archivos:** `converter_screen.dart`, `ui.dart` (`VeKeypad`).

### F5 · Conmutador de precisión
- **Causa:** la precisión solo vivía en Ajustes; el conversor no la exponía.
- **Cambios:** píldora «Redondeo» (2 decimales) / «Preciso» (todos los
  decimales) en la fila del rótulo de fecha, sin sumar altura. Persiste con
  `store.setPrecision(2|6)` y actualiza los resultados al instante.
- **Archivos:** `converter_screen.dart` (`_PrecisionPill`, `_FechaTasas`).

### F6 · Fuentes y nomenclatura ISO 4217
- **Causa:** la hoja mostraba **todas** las fuentes de la divisa base (EUR
  con todas las tasas de EUR) y usaba «EUR Oficial a Bs», ambiguo.
- **Cambios:** `showRateSheet(sourceIds: plan.sourceIds)` muestra solo las
  fuentes del par; `RateSource.shortLabel` y `pairCode` (`USD → VES`);
  título `Fuentes de BASE → QUOTE`; convención en
  `docs/NOMENCLATURA_TASAS.md`.
- **Archivos:** `currencies.dart`, `rate_sheet.dart`,
  `converter_screen.dart`, `lista_screen.dart`, `docs/NOMENCLATURA_TASAS.md`.

### F7 · Lista
- **Causa:** filas del carrito de dos líneas, tarjeta héroe con otra piel y
  secciones que se ensanchaban.
- **Cambios:** filas de una línea (el detalle va a `Semantics` y a la hoja de
  edición); tarjeta del total con la piel v34 (superficie + hairline + radio
  16); frescura por `fetchedAt` (Goldfish M1); selector coloreado y sin
  «· Oficial».
- **Archivos:** `lista_screen.dart`.

### F8 · Producto y su capa
- **Causa:** el pie del sheet tenía una sola acción; el teclado podía tapar
  campos; las acciones no eran simétricas.
- **Cambios:** pie de alta con «Cancelar»/«Crear producto» simétricos; pie de
  ficha con «Eliminar»/«Agregar a la lista» simétricos; el cuerpo de todas
  las hojas Ve reserva `MediaQuery.viewInsets.bottom`; el interior del alta
  se agrupa en tres bloques (lo básico · categoría/presentación · primer
  precio) con error visible.
- **Archivos:** `product_sheet.dart`, `widgets/ve/compose.dart`.

### F9 · Análisis
- **Causa:** la pestaña no tenía un punto de entrada claro.
- **Cambios:** `_AnchorIntro` con «qué se analiza y con qué datos» por
  sección; estado vacío de Gastos con acción «Ir a Lista». La lógica de
  métricas no se tocó.
- **Archivos:** `insights_screen.dart`, `insights_panels.dart`.

### F10 · Ajustes y repetición de eventos
- **Causa:** la bienvenida/tutorial/avisos/estado de sala estaban dispersos
  o no se podían repetir.
- **Cambios:** nueva sección «Repetir eventos»: volver a ver la bienvenida,
  repetir el tutorial (`runAppTour`), marcar avisos como no leídos
  (`markAllUnread`) y reiniciar el estado de la sala (`leave()`); la
  pantalla se agrupa en Básico · Personalización · Datos y eventos ·
  Acerca de.
- **Archivos:** `settings_screen.dart`, `settings_system.dart`, `store.dart`.

### F11 · Notificaciones
- **Causa:** el sistema existía (5 canales, alertas, WorkManager) pero no
  tenía toque→navegación, cancelación ni documentación de OEM/reboot.
- **Cambios:** `onDidReceiveNotificationResponse` + `routeForPayload`;
  `cancel`/`cancelAll`; botón «Cancelar avisos»; nota de WorkManager/reboot/
  OEM en Ajustes; **seguimiento**: iOS (`DarwinInitializationSettings`,
  permisos y `DarwinNotificationDetails`) y alarma exacta del recordatorio
  con `zonedSchedule` + `flutter_timezone` + `SCHEDULE_EXACT_ALARM`
  (fallback a WorkManager si el OEM la niega); `docs/NOTIFICACIONES.md`.
- **Archivos:** `notifications.dart`, `main.dart`, `settings_alertas.dart`,
  `docs/NOTIFICACIONES.md`.

### F12 · Sala en vivo (GUI + seguridad)
- **Causa:** el QR y el anuncio P2P llevaban el **código**; la hoja de unirse
  lo prellenaba y las ruedas nacían en «AAAAAA» (un código válido). El
  `welcome` y el outbox también guardaban el código.
- **Cambios:** identidad pública `roomId` separada del `roomCode`; QR
  `valorave://sala?r=ROOMID&n=…&h=…&m=…&p=…` sin código; anuncio
  `{"r":…}` sin código; hoja de unirse con `TextField` **vacío** y escritura
  manual; sin código en `welcome` ni outbox; QR antiguo `?c=` se marca
  `legacy` y se ignora; **seguimiento**: el `hello` viaja como
  `HMAC-SHA256(code|pin, roomId)` y el relay usa `roomId` como clave de sala
  (el relay no ve el código ni el PIN en uniones por QR/anuncio);
  `docs/PROTOCOLO_SALA.md` con el modelo de amenaza.
- **Archivos:** `room_transport.dart`, `room_controller.dart`,
  `join_sheet.dart`, `room_screen.dart`, `sala_viva.dart`,
  `nearby_hub.dart`, `lan_hub_vm.dart`, `lan_hub_stub.dart`, `bt_hub.dart`,
  `room_test.dart`, `docs/PROTOCOLO_SALA.md`.

---

## Criterios de aceptación y pasos de prueba

| F | Criterio | Cómo probar |
|---|---|---|
| F1 | Sin aire muerto bajo botones; pares iguales | Abrir Bienvenida, Lista, Historial y ficha de producto; medir el alto de los botones paralelos. |
| F2 | Selector de una línea; sin scroll | 390×844: `H-30` exige `maxScrollExtent == 0`; el selector muestra nombre + `1 BASE = N QUOTE` + frescura. |
| F3 | Historial en Más, ruta y retorno | Más → Historial → back; filtros y estado se conservan. |
| F4 | Inputs ordenados, foco y swap | Escribir en «De», ver la caja activa; tocar swap: invierte monedas y valores. |
| F5 | Redondeo/Preciso persistente | Tocar la píldora: 2 decimales ↔ todos; cerrar y abrir: conserva. |
| F6 | Solo fuentes del par, ISO 4217 | EUR→USD: la hoja muestra solo las fuentes del puente; títulos `EUR → VES`/`USD → VES`. |
| F7 | Filas de una línea | Lista con 2 ítems: cada fila cabe en una línea; el detalle está en el lector de pantallas. |
| F8 | Hoja de producto simétrica | Abrir «Nuevo producto»: Cancelar/Crear iguales; teclado no tapa campos. |
| F9 | Entrada de Análisis | Abrir Análisis: tarjeta «qué se analiza»; Gastos vacío → «Ir a Lista». |
| F10 | Repetir eventos | Ajustes → Repetir eventos: bienvenida, tutorial, avisos no leídos, reiniciar sala. |
| F11 | Toque → módulo, cancelación | «Probar aviso» → tocar: abre `/ajustes`; «Cancelar avisos» limpia. |
| F12 | QR sin código; código manual | Crear sala, escanear QR: campo vacío; código incorrecto → `bad_code`; QR no contiene `c=`. |

---

## Antes / después (layout y densidad)

| Pieza | Antes | Después |
|---|---|---|
| Selector del Conversor | 2 líneas, ~58 px | 1 línea, ~40 px |
| Teclas del Conversor | 56 px / 30 px | 50 px / 28 px |
| Scroll del Conversor | presente | `maxScrollExtent == 0` (H-30) |
| Filas del carrito | 2 líneas | 1 línea; detalle en Semantics |
| Barra de Bienvenida | 76 + 10 px | 60 px, sin extra |
| Pie de producto | 1 acción a todo el ancho | 2 acciones simétricas |
| Fila de la Lista | radio 14, sin hairline | superficie + hairline + radio 16 |

---

## Documentación del repo actualizada

- `docs/NOMENCLATURA_TASAS.md` — convención ISO 4217, dirección y formato.
- `docs/PROTOCOLO_SALA.md` — identidad vs código, QR, handshake, amenazas.
- `docs/NOTIFICACIONES.md` — canales, triggers, background, reboot, OEM,
  pruebas en dispositivo real.
- `CHANGELOG.md` — entrada v36 (y recuperación de v35).
- `PROGRESS.md` — línea del turno.

---

## Otros hallazgos (propuesta, sin ejecutar sin aprobación)

- **Pantalla de Productos**: la GUI de la pantalla (no del sheet) sigue
  siendo la v34; conviene un hero con resumen y una rejerarquía de filtros.
- **Ajustes**: la jerarquía ya se agrupa en cuatro bloques; la reescritura
  visual completa de cada tarjeta queda pendiente.
- **Prueba en dispositivo físico**: pendiente; se verificó el código, los
  canales y la lógica con tests, no un teléfono real.
- **Unión manual por código (sin roomId)**: el fallback sigue enviando el
  código al relay; para máxima confidencialidad usar QR/anuncio o P2P.
- **iOS**: inicializado y con permisos, pero sin prueba en iPhone físico.
- **Goldens permanentes** para Bienvenida/Ajustes/Sala: el gate visual cubre
  Inicio/Lista/Conversor/Análisis/Productos; conviene promover capturas de
  esas tres pantallas.
- **m8 residual (v35)**: si una región de tasas falla, `fetchedAt` avanza y
  el sello puede decir «hace instantes» sobre una tasa conservada; requiere
  modelar `degradedSources` por fuente.

---

## Confirmación de no regresión

- `flutter analyze` (3.47.4): **0 issues**.
- Suite completa: **381/381 verdes** (se añadió la prueba HMAC del `hello`).
- `scripts/quality_gate.sh`: **VERDE** (analyze 0 · suite verde · `lib/`
  limpia de patrones prohibidos).
- Gate visual `scripts/visual_gate/visual_gate_test.dart`: **6/6** con los
  goldens regenerados.
- Navegación: router único, `/historial` conservado, `/mas` con el nuevo
  módulo, deep links intactos.
- Persistencia: Hive/prefs sin cambios de esquema; la precisión usa el campo
  existente; las salas no guardan el código en el outbox.
- Cálculos: la suite de `fmt`, `analytics`, `insights_utils` y conversión
  sigue verde; la precisión Redondeo/Preciso usa el mismo motor.
