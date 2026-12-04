# Changelog

## v39 — Lista clara y Sala en vivo reconstruida

Requerimientos de rediseño del dueño sobre la Lista (captura, cierre,
presupuesto, Cashea) y reconstrucción de la Sala en vivo (código de 8,
2FA de emojis, rangos con co-propietario, relevo y fidelidad de datos).

- **Lista · captura**: un SOLO punto de entrada — el input de alta
  rápida (tipo búsqueda) se retiró; la captura manual vive en su propia
  tarjeta (nombre · cantidad · precio + moneda · tienda · escáner).
- **Lista · barra inferior**: «Cálculo Cashea» toma el puesto de
  «Dividir cuenta» (el reparto vive SOLO dentro del checkout);
  «Cerrar compra» limpio y estático, sin monto, del mismo tamaño que su
  gemela.
- **Lista · tope de gasto**: rebranding completo del «presupuesto» →
  «Tope de gasto del mes»: input + moneda + «Fijar tope» a la vista
  (sin hoja intermedia), chips de montos, barra y estado sin cortes.
- **Lista · Cashea**: «Modo Cachea» pasa a ser «Cálculo Cashea» en toda
  la interfaz y los textos (es un cálculo de inicial + cuotas, no un
  «modo»).
- **Sala · código**: EXACTAMENTE 8 caracteres alfanuméricos (A-Z · 0-9),
  escritura directa de teclado en 8 celdas con avance automático
  (`CodeCells`); sin candados ni ruedas; misma verdad en app y servidor
  lista-sync.
- **Sala · 2FA opcional**: PIN de 3 o 4 emojis; el anfitrión elige
  longitud y generación (aleatoria o manual con `PinPickPad`).
- **Sala · lobby reconstruido**: ÚNETE (centrado, celdas) y CREA
  (formulario) en paneles fijos y diferenciados; la hoja de unirse por
  invitación (QR · deep link · sala avistada) nunca autocoloca el código.
- **Sala · rangos**: anfitrión · co-propietario · editor · visualizador;
  el propietario expulsa y cambia rangos desde la hoja de gobierno.
- **Sala · continuidad**: si el dueño sale, la sala se ENTREGA al
  co-propietario (traspaso con la sala completa, esperando cada envío);
  si enmudece (> 30 s), el primer co-propietario la reclama — no cae.
- **Sala · datos**: misma base de caracteres — el nombre del ítem viaja
  EXACTO, sin transformaciones (validación sí, reescritura no).
- **Sala Viva reconstruida**: tarjeta hero con nombre editable (solo el
  propietario) + QR + código + PIN; gobierno por persona en hoja;
  salida de una pieza (entregar / cerrar / salir).
- Base: referencia huérfana a `quickAmounts` del turno anterior fuera.
- Verificación: analyze 0 · suite verde · quality gate VERDE.
- Versión 1.18.0-beta+62 · visible 39.


## v37 — Conversor: una línea, todas las tasas y compartir imagen

Ajustes ordenados por el dueño sobre el conversor. Registro en
`HALLAZGOS_v37.md`.

- **Selector**: una sola línea — `BCV` a la izquierda y `hace instantes` a
  la derecha; nada de conversión afuera. El resultado vive en los campos.
- **«≈» fuera**: se eliminó la línea de cifra exacta y sus variables.
- **Swap**: fila de 56 px; el botón 44×44 respira y no colisiona con los
  inputs.
- **Todas las tasas del par**: la hoja muestra BCV, Paralelo, Promedio y
  Manual en USD→VES (antes solo la del plan); en puentes muestra las
  fuentes de cada tramo.
- **Precisión**: «Redondeo / Preciso» en la cabecera, junto al título.
- **Compartir**: solo genera la imagen PNG; el texto queda en Copiar.
- **Identidad visual**: selector, campos y swap comparten la piel
  superficie + hairline + radio de la app.
- Verificación: analyze 0 · 381/381 · quality gate VERDE · gate visual 6/6.
- Versión 1.18.0-beta+61 · visible 38.

## v36 — F1..F12 del dueño: conversor claro, tasas ISO, sala segura

Ciclo de doce frentes ordenado por el dueño sobre la rama dp4. El sandbox
se recicló y se perdió el clon de v35; se reconstruyó el entorno y se
**reaplicaron los hallazgos Goldfish v35** (frescura de la Lista por
`fetchedAt`, clipboard sin etiqueta duplicada, AA del nombre de tasa, pills
sin salto, Sala sin rol duplicado, plurales) junto con F1..F12. Registro
completo en `HALLAZGOS_v36.md`.

- **F1 Botones y espaciado**: `VeStickyBar` sin papel muerto; Bienvenida 60
  px; pies del producto simétricos; puntos acotados al hueco real.
- **F2 Selector de tasas a una línea**: nombre + `1 BASE = N QUOTE` +
  dirección si es puente + frescura; la Lista elimina «· Oficial».
- **F3 Historial en Más**: ruta `/historial`, estado y back intactos.
- **F4 Conversor**: teclas 50 px, selector a una línea, filas
  `[De/A][divisa][símbolo][monto derecha]`, swap centrado; sin scroll.
- **F5 Precisión**: «Redondeo» (2) / «Preciso» (todos), persistente.
- **F6 Fuentes y nomenclatura**: solo las fuentes del par; ISO 4217;
  `docs/NOMENCLATURA_TASAS.md`.
- **F7 Lista**: filas de una línea; tarjeta del total con la piel v34.
- **F8 Producto**: pies simétricos; hojas con inset de teclado; interior del alta agrupado en tres bloques; hero del libro con productos, metas, sin stock y tiendas.
- **F9 Análisis**: `_AnchorIntro` + «Ir a Lista» en Gastos.
- **F10 Ajustes**: «Repetir eventos» (bienvenida, tutorial, avisos, sala); grupos Básico/Personalización/Datos y eventos/Acerca; tarjeta con tile degradado y hairline.
- **F11 Notificaciones**: toque→módulo, `cancelAll`, OEM/reboot, **iOS**
  (`DarwinInitializationSettings` + permisos) y **alarma exacta** del
  recordatorio con `flutter_timezone` + `SCHEDULE_EXACT_ALARM` (fallback a
  WorkManager); `docs/NOTIFICACIONES.md`.
- **F12 Sala**: `roomId` separado del código; QR/anuncio sin código; campo
  de código vacío; **hello como HMAC-SHA256(code|pin, roomId)** y relay con
  `roomId` como clave (el relay no ve el código ni el PIN en uniones por
  QR/anuncio); `docs/PROTOCOLO_SALA.md`.
- Verificación: analyze 0 · 381/381 · quality gate VERDE · gate visual 6/6.
- Versión 1.18.0-beta+60 · visible 37.
