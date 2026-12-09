# HALLAZGOS v39 — Lista clara y Sala en vivo reconstruida (backfill)

> **Nota de procedencia (v44, Goldfish D-4):** la ronda v39 vivió solo en
> `CHANGELOG_WARM.md` — el archivo `HALLAZGOS_v39.md` nunca existió y la
> serie quedaba con un hueco sin explicación (v29/v30/v35 sí lo tienen
> documentado). Este backfill reconstruye el registro desde la entrada
> v39 del CHANGELOG, mismo patrón que el backfill de `HALLAZGOS_v42.md`
> (C-3). No se reescribió ninguna bitácora: solo se AÑADE este archivo.

**Rama:** `v1.1.0-dp4-paridad` · **Versión de salida:** 1.18.0-beta+62 (visible 39)
**Alcance:** requerimientos de rediseño del dueño sobre la Lista (captura,
cierre, presupuesto, Cashea) y reconstrucción de la Sala en vivo (código
de 8, 2FA de emojis, rangos con co-propietario, relevo y fidelidad).

## A · Lista (pedidos del dueño)

- **A-1** — Alta rápida retirada: un SOLO punto de entrada; la captura
  manual vive en su propia tarjeta (nombre · cantidad · precio + moneda ·
  tienda · escáner).
- **A-2** — Barra inferior: «Cálculo Cashea» toma el puesto de «Dividir
  cuenta» (el reparto vive SOLO dentro del checkout); «Cerrar compra»
  limpio y estático, del mismo tamaño que su gemela.
- **A-3** — «Presupuesto» → «Tope de gasto del mes»: input + moneda +
  «Fijar tope» a la vista (sin hoja intermedia), chips de montos, barra y
  estado sin cortes.
- **A-4** — «Modo Cachea» pasa a «Cálculo Cashea» en toda la interfaz y
  los textos (es un cálculo de inicial + cuotas, no un «modo»).

## B · Sala en vivo (pedidos del dueño)

- **B-1** — Código de sala: EXACTAMENTE 8 caracteres alfanuméricos
  (A-Z · 0-9), escritura directa en 8 celdas con avance automático
  (`CodeCells`); sin candados ni ruedas; misma verdad en app y servidor.
- **B-2** — 2FA opcional: PIN de 3 o 4 emojis; el anfitrión elige
  longitud y generación (aleatoria o manual con `PinPickPad`).
- **B-3** — Lobby reconstruido: ÚNETE (centrado, celdas) y CREA
  (formulario) en paneles fijos; la hoja de unirse por invitación (QR ·
  deep link · sala avistada) nunca autocoloca el código.
- **B-4** — Rangos: anfitrión · co-propietario · editor · visualizador;
  expulsión y cambio de rango desde la hoja de gobierno.
- **B-5** — Continuidad: si el dueño sale, la sala se ENTREGA al
  co-propietario (traspaso con la sala completa, esperando cada envío);
  si enmudece (> 30 s), el primer co-propietario la reclama — no cae.
- **B-6** — Datos: misma base de caracteres — el nombre del ítem viaja
  EXACTO, sin transformaciones (validación sí, reescritura no).
- **B-7** — Sala Viva reconstruida: tarjeta hero con nombre editable
  (solo el propietario) + QR + código + PIN; gobierno por persona en hoja;
  salida de una pieza (entregar / cerrar / salir).

## Verificación y cierre

- Base: referencia huérfana a `quickAmounts` del turno anterior fuera.
- Verificación de la ronda: analyze 0 · suite verde · quality gate VERDE.
- Versión 1.18.0-beta+62 · visible 39.
