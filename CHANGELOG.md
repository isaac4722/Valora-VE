# Changelog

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

## v41 — Ronda Goldfish EGM: la sala blindada y el gate visual con oscuro

Revisión de 5 Goldfish EGM con contextos frescos (49 hallazgos: código ·
configuración · dependencias/permisos · visual/accesibilidad · zoom-out).
Registro completo en `HALLAZGOS_v41.md`. Scanners del propio repo de
entrada: flutter-unslop 37/100 · craftlint FAIL 80/WARN 54/REFLEX 1013.

- **Sala · estrella sobre el relay (P1)**: el servidor lista-sync ya no
  difunde `room_event` de cualquiera: solo el TITULAR difunde a todos; un
  invitado le habla SOLO al anfitrión (que valida y reenvía 1:1) — y con
  el anfitrión VIVO ni un `host_transfer` fraguado se entrega: queda como
  reclamo en espera que solo se ejecuta cuando el titular cae (revisión
  de diff pre-push: ataque reproducido y cerrado). El anfitrión ignora
  eventos de gobierno forjados y no obedece mutaciones de no-miembros —
  con el roomId (público) ya nadie vacía ni secuestra la sala.
- **Sala · relevo honesto (P1)**: el relevo por silencio (> 30 s) pasa a
  ser EXCLUSIVO del modo Servidor (donde el relay re-enruta y el
  `host_transfer` entrega la titularidad); en Cerca/WiFi/Bluetooth la
  topología estrella no puede repartirlo: la sala cierra con `host_lost`
  honesto en vez de partirse en silencio.
- **Sala · salas cercanas de Cerca viven (P1)**: el aviso de Nearby
  recupera la identidad `r` (roomId) — desde v36/F12 la lista de salas
  cercanas quedaba SIEMPRE vacía en Cerca.
- **Sala · outbox sellado (P2)**: la cola viaja marcada con su roomId —
  al reconectar solo sale lo de ESA sala; lo de otra se descarta con
  rastro (antes: la cola de una sesión muerta se disparaba contra la
  próxima sala). Typing por id (homónimos ya no encienden juntos);
  `room_full` con el cupo real; `online` muerto fuera.
- **Servidor**: `allowEIO3: true` — la app habla socket.io 2.x (engine.io
  v3) y el handshake contra server 4.x moría «Unsupported protocol
  version» (smoke 9/9 con el cliente real de la app); lockfile del
  servidor + `start:node` para Node ≥ 23.6.
- **Accesibilidad AA**: golpe 44 en el toggle de precisión del Conversor
  (~22) y en los CTAs de recuperación (Reintentar del banner y acción del
  toast, ~19); ChipTag retirado — sus 6 selectores migrados a VeChip del
  kit (44 + Semantics); fila de periodos del Historial sin clamp de 30;
  puntos de la Bienvenida visibles (1.17:1) con golpe 44 y Semantics;
  placeholder de la paleta y texto del sidebar de búsqueda a AA.
- **Gate visual (VIS-27)**: los goldens ya corren TAMBIÉN en oscuro (los
  P1 dark de v40 eran invisibles para el gate) + Sala Viva, Ajustes e
  Historial reales (antes stubs) — 12 capturas auditadas con VLM.
- **Config/estándares**: CI y Build en Flutter 3.47.5 (portada la
  decisión de main; §4.16 corregida: la stable 3.50 deprecó
  material.dart), rama muerta «safe/» fuera de los workflows, PR hacia
  la rama activa también corre gates; `enableJetifier` y wrapper `-all`
  fuera; `.gitattributes` (LF determinista de los .sh), `.editorconfig`,
  dependabot de actions; splash real de Android (drawable-v21) y web
  con el papel EXACTO del tema (#FAFAFA/#08080A); iOS con sus llaves NS*
  y «ValoraVE»; skills-lock 67/67 con hashes verificables (57
  regenerados).
- **Limpieza**: cupertino_icons (0 usos) y 7 assets muertos (~112 KB por
  build) fuera; SpaceGrotesk w600→w700 en 3 sitios (renderizaba Bold en
  silencio); tres componentes muertos del kit fuera (SectionTitle,
  SegmentedChips, SheetHeader); tooltips en los steppers de la Canasta.
- **Docs/bitácora**: la ronda v38 restituida (sección en CHANGELOG +
  líneas v38/v34 en la bitácora — el ZOO-4 de v40 quedó a medias);
  divulgación de endpoints COMPLETA (Frankfurter, CoinGecko, CalculaYa);
  PROTOCOLO_SALA con los DOS formatos reales de anuncio + modelo de
  amenaza con la estrella; MVP-CRUD §3/§6/§9 al día (relevo servidor,
  outbox sellado, «Cuentas y cobro»).

Versión 1.18.0-beta+64 · visible 41 · analyze 0 · 405/405 · gate VERDE
(smoke del relay 10/10 · revisión de diff pre-push corregida)
