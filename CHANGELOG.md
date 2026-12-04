# Changelog

## v40 — Ronda Goldfish EGM: la v38 aterrizada, acceso y accesibilidad

Revisión de 4 Goldfish EGM con contextos frescos (85 hallazgos: código ·
escritura es-VE · visual/accesibilidad · zoom-out). Registro completo en
`HALLAZGOS_v40.md`. Hallazgo estructural: la ronda v38 quedó FANTASMA
(declaró ~40 correcciones que nunca llegaron al código) — esta ronda las
recupera todas y blinda los frenos que solo existían en mensajes de
commit.

- **Sala · acceso (P0)**: el roomId de la invitación (QR/deep link) LLEGA
  al `join` — antes se descartaba y NINGÚN transporte encontraba la sala
  («No se encontró esa sala» siempre).
- **Sala · servidor**: `lista-sync` reescrito como RELAY puro (un solo
  protocolo: el del teléfono del anfitrión); unión manual por código con
  `codeHash` (SHA-256 — el código jamás viaja al relay); `create_room`
  sobre sala viva → `exists`; `ServerLink` lanza cuando el handshake
  falla (sin salas fantasma «En vivo») y sin sockets zombis.
- **Sala · continuidad**: el relevo ya no parte la sala con ≥2
  co-propietarios (el `host_transfer` reinicia el reloj del vigilante) y
  el PIN sobrevive al relevo; RNG seguro para códigos y PINs; el
  anfitrión valida parches/listas ANTES de aplicar y retransmitir.
- **Sala · UX**: circuito «escribiendo…» completo de punta a punta; el
  visualizador no muta la Lista (la UI lo avisa); el outbox cumple §6
  (el anfitrión encola sin enlace, sin fugas entre salas).
- **Escritura es-VE**: la tanda v38 B (28 correcciones) aterrizada de
  verdad + 29 hallazgos nuevos — plurales condicionales, «Agregar»,
  «Pago Móvil», «Modo sin conexión», «p. ej.», controles reales citados.
- **Accesibilidad AA**: el toast era invisible (icono y acción a 1.00:1);
  el QR de la Sala Viva era inescaneable en oscuro (1.17:1); checkbox,
  toggle y teclas del PIN con golpe de 44; foco de CodeCells visible;
  danger, placeholders e ítems marcados a AA.
- **GUI**: rescates del kit aterrizados (píldora de versión en Más,
  divisores entre KPIs, tiles de cuotas en Cashea, Legal en lenguaje Ve
  con los 4 transportes) + chip «Completo» en Ajustes (A-6) + el único
  gradiente decorativo fuera.
- **Docs y contrato**: PROTOCOLO_SALA a v40 (8 caracteres, PIN 3-4,
  codeHash, continuidad), README (conversor sin notas/recientes, permisos
  completos, sin AAB), MVP-CRUD §2/§9 a la realidad v39/v40, GUIA al día,
  skills-lock 67/67 con convención de hash, CI sin pasos duplicados y el
  **paso 4/4 del gate**: drift de versión (cabecera ↔ version: ↔
  visible = build − 23).

Versión 1.18.0-beta+63 · visible 40 · analyze 0 · 401/401 · gate VERDE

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
