# Changelog

## v46 — Ronda diaria Goldfish EGM: el borde de red es tolerante de verdad y TalkBack oye TODO

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `cc9b62b`
(v45). Registro completo en `HALLAZGOS_v46.md`.

- **Sala tolerante (P2)**: los saneadores del protocolo P2P lanzaban
  `TypeError` si un par remoto mandaba números como String
  («"quantity": "3"») y el evento moría en silencio en el zone guard.
  Ahora parsean con contrato «null si inválido» y el listener lleva
  `onError` con rastro y `room_error` honesto (tests incluidos).
- **Ingesta tolerante (P3)**: casts crudos en el borde de RED de las
  tasas (`promedio as num?` en board/history/worker) — un campo como
  String perdía ves-bcv Y ves-parallel JUNTAS; campo a campo con los
  helpers tolerantes del v45 y el worker deja rastro con `VeLog.w`.
- **TalkBack completo (P2 ×2 + P3 ×6)**: filas-selección anuncian
  «selected» (fuentes, TUS TASAS, países del onboarding), el sidebar
  de tablets es botón con estado y golpe 44, sparkline de la ficha
  habla, 8 filas tappable son botones, miniatura del ticket anuncia
  su acción, celda del calendario a golpe 44 y el contador de la
  paleta ⌘K a contraste pleno (3.24:1 → 5.43:1).
- **IME que avanza (P3)**: `VeInput` expone `textInputAction` y el alta
  de cuenta pasa de campo en campo con «Siguiente» (el último cierra).
- **Red de seguridad (P3)**: `test/v46_test.dart` — 6 tests sobre lo
  nuevo: String tolerante en la sala, NIVELES Cashea completos (tope
  de cuotas 3/3/3/6/9/12), PNG del Conversor en feed 4:5 y post 16:9,
  y el selector BCV/Paralelo conmutando (tenía cero tests).
- **Robustez (P3 ×2)**: `VeSparkline` con `Semantics` propio (la ficha
  de producto quedó muda fuera del fix v45 B-2); helper muerto `bOf`
  con semántica rota, fuera.
- **Drift (P3 ×6)**: goldens del gate regenerados y auditados con VLM
  (3 cambiaron — sidebar 44 y Sala aleatoria — 12 sin slop nuevo);
  MVP-CRUD con 19 fuentes y 16 claves; floor Dart `^3.13.0` al lock
  real; comentario del manifest al minSdk verdadero; protocolo de
  sala v41 en su cabecera; comentarios «PIN de 4»/«6 letras»/doc
  duplicado/typo pubspec a la realidad.
- **Versionado**: 1.18.0-beta+70 · visible 47 (= build − 23).

---

## v45 — Ronda diaria Goldfish EGM: el Routing ABA se puede escribir y el formato de imagen se honra de verdad

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `b73bae9`
(v44.1). Registro completo en `HALLAZGOS_v45.md`.

- **Alta US usable (P1)**: el Routing ABA era obligatorio para una
  transferencia de EE. UU. pero la hoja de alta no mostraba el campo —
  el guard bloqueaba el alta para siempre. Campo nuevo en la hoja
  (tests: guarda y el guard sigue bloqueando sin routing).
- **Motor de imágenes real (P2)**: los 4 formatos ahora producen su
  papel — chat 1:1 · historia 9:16 · feed 4:5 · publicación 16:9 — en
  el Conversor, el cobro de Pago Móvil y la tarjeta CUENTA+DATOS; antes
  el parámetro se descartaba y todo salía 1:1 en silencio. El pie de la
  tarjeta de cuenta ya no promete un QR que no lleva.
- **Regresión cerrada (P2)**: v44.1 pisó el fix v44 al re-maquetar Ver
  Tasas a línea — «Ayer» volvió a mentir con huecos de fin de semana;
  restaurado el día real por `dayKey` y la línea lleva `Semantics` para
  TalkBack.
- **AA (P2 ×4)**: placeholders al contraste real (3.23:1 → 5.43:1),
  heatmap con tinta plena en celdas con dato, banner de salud con sus
  tokens §8 (4.46:1 → 4.51:1) y chips-selección anunciando «selected»
  (BCV/Paralelo, niveles Cashea).
- **Paleta al nativo (P2)**: splash, NormalTheme y widget_colors
  migrados a la paleta blanco+azul-gris de v44.1 (la franja del
  teclado vuelve a ser el papel) + preview del launcher espejo.
- **Robustez (P3 ×3)**: `updatePurchase` conserva `paidTotalUSD`; la
  carga de Análisis lleva token de generación; `AppData.fromJson` es
  tolerante de verdad (18 casts crudos fuera) y `importBackup` falla
  con mensaje en vez de morir.
- **Drift (P3 ×8)**: goldens del gate regenerados en la paleta nueva y
  auditados con VLM (12/12 sin slop nuevo); MVP-CRUD §3/§8/§9/§13,
  GUIA y README al día; cabecera de `banks_ve` honesta con sus logos;
  4 hashes del skills-lock recomputados; CHANGELOG con su H1 arriba;
  cierre administrativo del turno v44.1.
- **Versionado**: 1.18.0-beta+69 · visible 46 (= build − 23).

---

## v44.1 — Motor de imágenes por destino, bancos con logos y paleta blanco + azul gris (orden del dueño)

### Motor de imágenes por destino
- **Chat 1:1** (1080×1080): WhatsApp, Telegram, cualquier chat.
- **Historia 9:16** (1080×1920): WhatsApp Status, Instagram Stories.
- **Feed 4:5** (1080×1350): Instagram, Facebook, LinkedIn.
- **Publicación 16:9** (1600×900): X, Threads, previews de enlaces.
- Tarjeta de **CUENTA + DATOS** con QR: comparte los datos de cobro como
  imagen escaneable (logo del banco, bandera del país, líneas exactas).

### Bancos de Colombia, México y EE. UU. con logos reales
- Catálogos actualizados (12 CO · 9 MX · 10 US) con logos de Wikimedia
  Commons normalizados a 256×256. `BankBadge` con teja blanca + hairline.
- **Routing ABA (9 dígitos)** en transferencias de EE. UU.; validación y
  avisos suaves por país (CLABE 18 en MX, cédula 6-10 en CO, cuenta 20 en VE).
- Cuentas **agrupadas por país** con bandera + nombre.

### Cálculo Cashea con niveles reales
- Niveles 1-6 de la FAQ oficial: 60/50/40 % inicial · 3-12 cuotas máximas.
- Selector de nivel + chips de inicial/cuotas para cálculo manual.
- Calendario de pagos (inicial + cuotas quincenales).

### Ver Tasas sin barras
- VeSparkline (línea) sustituye a VeBars — pedido del dueño.
- Etiqueta «Ayer» con el DÍA real (v44 del remoto: ya no dice «ayer» a
  una cifra de hace 2-4 días).

### Análisis: selector BCV / Paralelo
- Cuando las series NO comparten fechas, se ve UNA por vez con chips
  BCV/Paralelo; «Ambas» solo cuando ambas tienen datos.

### Paleta blanco + azul gris
- Claro: fondo #F7F9FC, tarjetas #FFFFFF, tinta #111827,
  primario #1F4E79 (azul-gris profundo), borde #D5DEE9.
- Oscuro: grafito azulado (#0B0F17 / #111827 / #2A3850).
- `primaryForeground` claro = blanco (el botón primario es azul, no tinta).

---
## v44 — Ronda diaria Goldfish EGM: el pago en Bs ya suma como Bs, no como dólares

Revisión diaria con 3 Goldfish EGM de contexto fresco (código/config,
GUI/accesibilidad y deps/permisos/drift) sobre el estado `9f179a9` (v43).
Registro completo en `HALLAZGOS_v44.md`; la serie HALLAZGOS quedó
completa con el backfill `HALLAZGOS_v39.md`.

- **Monto pagado (P1 ×2)**: `paidUSD` devolvía el «MONTO PAGADO» crudo —
  un ajuste de «50.000 Bs» inflaba a 50.000 $ en Tu mes, Análisis y
  Tickets. Nuevo `Purchase.paidTotalUSD` normalizado al guardar; legados
  VES se convierten con la tasa guardada de la compra (tests). Además el
  REPLACE de Ajustes conservaba el bug v43 a medias: su copia de la
  construcción borraba los pares manuales — fuera del duplicado ciego.
- **Presupuesto (P2)**: la barra del tope del Home compara USD contra
  USD (convierte el tope con la tasa viva, patrón de la Lista).
- **Robustez (P3 ×4)**: carrera del histórico del Conversor cerrada con
  token de generación; `hydrate` blindado contra un ring de notificaciones
  corrupto (ya no queda la app en blanco); el reintento rápido de 60 s
  sobrevive al callback del poller; el `HttpClient` del worker se cierra
  siempre.
- **Honestidad (P3)**: el WeekSpark etiqueta el DÍA real del punto
  (Hoy/Ayer/Lun.) en vez de llamar «Ayer» a cualquier penúltimo dato.
- **Accesibilidad (P2 ×3 + P3 ×2)**: el ✕ de las hojas anuncia «Cerrar»
  (Semantics+Tooltip); montos VES con millones ya no parten la fila ni el
  tile Cashea (FittedBox); golpe 44 en los chips de país de la
  Bienvenida; Semantics de botón en la card de Productos y los recientes
  del Inicio; padding de teclado duplicado fuera (editor de par y alta de
  cuenta).
- **Escala tipográfica (P3)**: 10.5/11.5 → 11 y 19/20 → 17; los 15 de
  Cashea se conservan (agrandamiento v42 del dueño, excepción sancionada).
- **Widget (P3)**: la línea de hora pasa AA en ambos temas (dark 5.75:1,
  claro 4.83:1) y el preview replica el valor.
- **Repo**: comentario del gate a Flutter 3.47.5, `computedHash` de
  `mobile-design` en el lock, backfill `HALLAZGOS_v39.md`. Escalados
  nuevos: ESC-4 (Release/tagging huérfanos desde v22.4 — decisión del
  dueño) y ESC-5 (política de migración para legados COP/MXN).
- **Gate visual**: 12 goldens regenerados y auditados con VLM — sin
  defectos nuevos (los artefactos señalados son preexistentes y quedaron
  verificados: scroll bajo barra fija y fuente emoji del entorno de
  goldens). La revisión Goldfish final del diff rechazó la primera vuelta
  y cazó dos bloqueantes introducidos por la propia ronda (el ciclo de
  auto-refresco moría tras el primer fetch; los chips de país se
  expandían a toda la línea) — corregidos antes del push.
