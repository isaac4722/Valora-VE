# HALLAZGOS v42 — Ronda de corrección integral (16 pedidos del dueño + Goldfish)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-08 · **Versión de salida:** 1.18.0-beta+65 (visible 42)
**Alcance:** los 16 pedidos del dueño (imágenes de compartir, espaciados y
contraste, Cuentas a «Más» con bancos por país, registro de errores real,
Sala en vivo, Historial, Calendario, Presupuesto, Lista, Cashea, tasas para
todos los cruces, Ver Tasas, alineación, Productos, personalización) más una
revisión Goldfish EGM de entrada y una final sobre el diff. Commit `24c3f79`.

---

## A · Sala en vivo (pedidos 6 · hallazgos Goldfish H-3/H-4/M-6/M-8/M-9/M-10/M-11)

- **H-3 · P1** — `setMode` mutaba el modo de una sala VIVA (selector
  compartido u hoja de invitación abierta mientras se era anfitrión): el QR
  mentía el modo y `lanAddress` desaparecía. **Fix:** guard en `setMode`
  (`room_controller.dart:223`); el modo de la invitación viaja como
  argumento a `join` y ya no se muta en `initState` de la hoja.
- **H-4 · P1** — `leave()` no cerraba el `Completer` del saludo ni la
  espera del dial: cancelar seguía esperando 10–50 s y terminaba con
  «El anfitrión no respondió». **Fix:** `leave()` completa `_welcome`
  con «Cancelado»; `_waitForStatus` corta con `disconnected`.
- **M-6 · P2** — el `welcome` no traía `roomId`: el invitado quedaba SIN
  QR ni forma de invitar a nadie. **Fix:** el anfitrión envía `roomId` e
  `isPublic` en el welcome; `_onWelcome` los adopta.
- **M-8 · P2** — un peer podía tumbar al anfitrión con `room_error`
  falsificado. **Fix:** `case 'room_error' when _isHost → return`.
- **M-9 · P2** — `startScan` sin try/catch: un plugin que lanza dejaba la
  UI en «Buscando…» eterno. **Fix:** captura con `VeLog.e` + error humano y
  `_scanMode` para no mezclar transportes al cambiar de modo.
- **M-10 · P2** — unión manual sin modo: dial al transporte equivocado con
  error genérico. **Fix:** error con el modo («¿el anfitrión la creó en otro
  modo?») y el lobby pone el selector ANTES de crear/unirse.
- **M-11 · P2** — el QR no llevaba `IP:puerto`: el invitado caía al
  broadcast UDP, que falla en redes con aislamiento de clientes.
  **Fix:** el QR lleva `a=IP:puerto` y `SalaInvite` lo parsea.

## B · Divisas (pedidos 12 · hallazgos del dueño + Goldfish)

- **P1** — `unitsPerUSD` retornaba `r` para CUALQUIER manual: la manual
  USDT («Bs por USDT») se leía como si fueran USD por USDT y toda la
  matriz USDT/USDT→COP quedaba absurdamente errada. **Fix:** retorno
  dirigido por dirección real (`base USD → r`; otra base →
  `unitsPerUSD(quote)/r`) + tests.
- **P2** — EUR sin arista manual: sin red, los 12 pares con EUR quedaban
  sin tasa. **Fix:** `eur-manual` (1 EUR = X USD) resuelve el puente.
- **P2** — sin tasa manual de PAR: había que derivar «1 COP = X VES» a
  mano. **Fix:** `manualPairRates` (clave `BASE/QUOTE`, inverso derivado),
  manda sobre aristas vivas y, con USD, también en la normalización;
  editor simple en Tasas.

## C · GUI (pedidos 2 · 3 · 9 · 11 · 15)

- **P1** — hojas sin teclado: `showVeSheet` no reservaba el IME y la hoja
  de media pantalla llevaba el asa duplicada del tema (48 px muertos).
  **Fix:** Padding de `viewInsets` + techo recalculado + `showDragHandle: false`.
- **M** — `VeBtn` con `FittedBox` por fuera reducía el botón a 45 px con
  bandas muertas (barra de Lista) y las etiquetas largas partían a dos
  líneas (Historial). **Fix:** el propio botón encoge su etiqueta; sin
  FittedBox externo.
- **M** — tokens zinc: papel/tarjeta casi iguales (1.01:1) y botones
  secundarios fantasma (1.12:1). **Fix:** bg #F4F4F6, border #DFDFE3,
  mutedFg #5E5E67, borde de control `input` (#C9C9CF), dark equivalente.
- **M** — `VeCard` sin onTap no pintaba nada: Presupuesto y héroes flotaban
  como texto. **Fix:** piel única superficie+hairline+radio.
- **M** — heatmap sin número de día y «sin datos» invisible (1.03:1);
  gráfica BCV↔Paralelo exigía BCV. **Fix:** día con número y tinta por
  luminancia; la gráfica vive si CUALQUIER serie tiene datos y la brecha
  tolera ±1 día (`nearestPoint`).
- **M** — Productos amontonados con sparkline por fila. **Fix:** cards con
  badge en línea; las gráficas solo en la ficha.

## D · Cuentas por país (pedido 4)

- `PayAccount.country` (JSON migrado), catálogos CO/MX/US con insignias por
  color de marca, alta por país con campos propios (CLABE 18, sin cédula en
  US), Cuentas en «Más» (ruta `/cuentas`, deep link viejo redirige).

## E · Registro de errores (pedido 5) · Imágenes (pedido 1) · Personalización (pedido 16)

- `VeLog.install()`: `FlutterError.onError` + `PlatformDispatcher.onError` +
  `runZonedGuarded` en el arranque; stacks conservados; exportación a texto.
- Motor de imágenes por destino: chat 1:1 (1080×1080), historia 9:16
  (1080×1920, `StoryConversionShareCard`) y feed 1:1; `renderOffstagePng`
  acepta alto lógico.
- `Settings.homeCard`: la tarjeta principal del Inicio se elige en
  Ajustes → Apariencia (Tasa · Tu mes · Actividad).

## Escalados al dueño (sin cambio de código)

- **ESC-1** — Los catálogos de bancos CO/MX/US son universales (12·10·10
  bancos); si el dueño quiere bancos específicos o insignias PNG de terceros,
  hay que enviar la lista/activos.
- **ESC-2** — La proporción feed 4:5 (1080×1350) se entregó como 1:1:
  Instagram la acepta, pero si se exige 4:5 hace falta una maquetación de
  historia recortada.
