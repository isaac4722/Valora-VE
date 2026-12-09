## 1.18.0-beta+68 · visible 45 — Motor de imágenes + bancos + paleta (v44.1)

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
# Changelog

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

## v43 — Ronda diaria Goldfish EGM: respaldo de pares manuales y cuentas por país al detalle

Revisión diaria con 2 Goldfish EGM de contexto fresco (código/config y
GUI/drift) sobre el estado `24c3f79` (v42). Registro completo en
`HALLAZGOS_v43.md`; la ronda v42 quedó documentada en `HALLAZGOS_v42.md`
(backfill) además del CHANGELOG.

- **Respaldo (P1 ×2)**: `mergeBackupData` borraba en silencio los pares
  manuales locales y el REPLACE perdía los del respaldo — ambos caminos
  conservan/restauran `manualPairRates` (tests).
- **Cuentas por país (P1+P2)**: la transferencia US ya no exige cédula que
  el alta no muestra; `accountSoftWarnings` respeta el país (CLABE MX = 18,
  US sin check de cédula); `PayAccount.tryParse` clampea países raros a VE.
- **Cobro compartido (P2)**: el encabezado/mensaje dice el TIPO del cobro —
  «Transferencia» cuando la cuenta lo es, no siempre «Pago Móvil».
- **GUI (P1 ×2 + P3)**: el swap del héroe «Cualquier par» ya no degenera el
  par a X→X; el texto del heatmap evalúa la luminancia sobre el color
  compuesto (AA real en claro); `VeCard` tiene UNA sola piel (la
  interactiva también pinta superficie+hairline); aire entre el código de
  sala y su rótulo (gate visual VLM).
- **Motor de divisas (P3 ×2)**: `eur-manual` entra al fallback de
  `resolveEur` (offline la matriz EUR vuelve a rondar) y la ruta EUR→X ya
  no repite la bandera USD.
- **Sala (P3 ×2)**: el socket UDP del invitado se cierra al dejar de
  escanear; re-chequeo de estado antes de marcar `connecting` (doble tap).
- **Documentación**: cabecera del pubspec y `version.dart` al día; README,
  GUIA_DE_LA_APP (ronda v43 + `/cuentas`), MVP-CRUD §9 (fila «Más ·
  Cuentas») y NOMENCLATURA_TASAS (tasa manual de par); `taste-llms.txt` a
  su carpeta de skill.
- **Gate visual**: 12 goldens regenerados y auditados con VLM — sin
  defectos bloqueantes; hallazgos menores aplicados (aire del código).

## v42 — Corrección integral de la app: 16 pedidos del dueño

Ronda de corrección sobre `v1.1.0-dp4-paridad` con revisión Goldfish EGM
de entrada (código, sala P2P, divisas, cuentas, imágenes, GUI) y gate
visual de contraste/accesibilidad. Todos los pedidos del dueño quedaron
atendidos; los hallazgos y su reparación se resumen abajo.

- **Imágenes para compartir (1)**: el conversor elige el formato según el
  destino — chat 1:1 (1080×1080), estado/historia 9:16 (1080×1920) e
  Instagram feed 1:1. Nueva `StoryConversionShareCard` con la misma marca;
  `renderOffstagePng` acepta alto lógico.
- **Espacios y contraste (2 · 3)**: `VeBtn` encoge su etiqueta en vez de
  partir en dos líneas; la barra de Lista ya no deja bandas muertas;
  tokens zinc con más separación papel/tarjeta y bordes de control
  visibles; `VeCard` siempre pinta superficie + hairline (Presupuesto y
  héroes ya no flotan como texto).
- **Cuentas por país (4)**: Cuentas se muda a «Más» (ruta `/cuentas`,
  deep link viejo redirige). El alta elige país (VE · CO · MX · US): banco
  del catálogo local, campos y validaciones propios, insignia por color de
  marca. `PayAccount.country` viaja en el respaldo.
- **Errores y registros (5)**: `VeLog.install()` engancha
  `FlutterError.onError`, `PlatformDispatcher.onError` y `runZonedGuarded`
  en el arranque; los stacks ya no se pierden y el buffer se exporta como
  texto para un reporte.
- **Sala en vivo (6)**: `setMode` ya no muta una sala viva; el modo viaja
  como argumento al `join`; `welcome` entrega `roomId` (el invitado vuelve
  a tener QR), el QR lleva `IP:puerto` del anfitrión WiFi, `leave()` cierra
  el saludo pendiente, `startScan` captura errores de plugin y el host
  ignora `room_error` de peers. El lobby pone el modo ANTES de crear/unirse
  y las hojas reservan el teclado.
- **Historial (7)**: botones de exportación con etiqueta en una línea.
- **Calendario y gráfica (8)**: cada día del heatmap lleva su número con
  tinta según luminancia; la gráfica se pinta si CUALQUIERA de las dos
  series tiene datos y la brecha tolera ±1 día (BCV no publica fines de
  semana).
- **Presupuesto (9)**: misma maquetación de tarjeta que agregar producto.
- **Lista (10)**: el selector de moneda de cálculo sube junto al total.
- **Cashea (11)**: chips compactos sin renglones vacíos y tiles de 100 px
  con cifra de 15.
- **Todas las conversiones (12)**: la matriz completa resuelve por arista
  directa, cruce por USD o tasa manual de PAR («1 COP = X VES»); EUR tiene
  arista manual propia y la manual USDT ya no rompe `unitsPerUSD`.
- **Ver Tasas (13)**: héroe «Cualquier par» con dos divisas, tasa efectiva,
  origen (directa/cruzada/manual) y editor simple de par; lista de tasas
  propias de par.
- **Productos (15)**: lista de cards; las gráficas viven solo en la ficha.
- **Personalización (16 · 10)**: Ajustes → Apariencia elige la tarjeta
  principal del Inicio (Tasa · Tu mes · Actividad); `Settings.homeCard`.
