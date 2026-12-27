# MVP-CRUD.md · Verdad funcional de ValoraVE

**Qué es este archivo:** la ÚNICA fuente de verdad funcional (AGENT.md).
Si el código y este MD discrepan, manda este MD; la desviación se anota
en `PROGRESS.md` y se decide: o se corrige el código, o se evoluciona
este documento con la orden del dueño.

> Nota de procedencia: el MVP-CRUD original (privado) nunca estuvo en
> git. Esta es la reconstrucción canónica desde el código implementado
> y el historial de órdenes del dueño (los antiguos archivos de paridad
> y el resumen del sistema de diseño, retirados en la consolidación
> documental, viven en el historial git). La numeración § respeta las
> citas históricas del repo
> (§4.10, §4.16, §5, §6, §7, §8, §9, §12.2, §14…), para que ninguna
> referencia vieja quede huérfana.

## §1 · Principios

1. **Offline-first:** la app vive del teléfono; la red es un lujo.
   Todo funciona sin conexión (caché, estados honestos; v55: sin outbox).
2. **Honestidad de datos:** nada de cifras inventadas. Sin fuente hay
   «sin dato» visible, jamás un número decorativo.
3. **es-VE:** idioma, formato (1.234,56) y vocabulario local
   (vuelto, cesta, punto).
4. **Una cosa a la vez:** cada módulo resuelve SU trabajo sin invadir
   al vecino.
5. **Las órdenes del dueño mandan:** toda desviación consciente queda
   documentada en `PROGRESS.md` con la orden que la originó.

## §2 · Modelo de datos (`lib/core/models.dart`)

| Entidad | Rol | Operaciones (CRUD) |
|---|---|---|
| `Product` + `PriceRecord` | libro de precios por producto/tienda | crear/editar/retirar producto; agregar/editar récord de precio; disponibilidad; meta (TARGET_EPS, metSince auto) |
| `Purchase` + `PurchaseItem` | compra cerrada (asiento) | crear por checkout; filtrar/listar (pág. 20); exportar; anular |
| `CartItem` | renglón del carrito vivo | agregar/editar/tachar (checked/checkedBy)/borrar |
| `Transaction` | (LEGADO) transacciones del módulo Finanzas retirado | solo round-trip de respaldos viejos |
| `RateEntry` / `RateBoard` | tasas por fuente con frescura | lectura del motor; manuales editables |
| `Settings` / `Budget` / `ConverterState` | preferencias (16 claves AppData: 13 originales + `customRates` y `accounts` de v23 + `manualPairRates` de v42) | editar; persistir |
| `NotificationItem` (9 kinds) | centro de notificaciones | listar; leer; limpiar |
| `RecentConversion` / `SnapshotPoint` | recientes (dedupe mismo día — v20, orden del dueño; antes ventana 60 s) / «vs ayer» | agregar/podar; snapshots diarios |
| `CustomRate` (v23) | tasa propia con nombre + brecha vs BCV (máx 8) | crear/retirar; aplicar (por el mecanismo manual) |
| `PayAccount` (v23) | cuenta de cobro para Pago Móvil (máx 4) | crear/retirar (v59: el candado biométrico se retiró — sin huella en toda la app) |
| Semillas | ~~21 productos de arranque~~ (v59: retiradas — el libro nace VACÍO) | — |

Persistencia: Hive en 3 cajas JSON (`lib/data/store.dart`; v55 retiró la
caja `valorave.outbox` con el outbox), migración
tolerante y merge HMR-safe. `AppData` es el agregado de las 16 claves.

## §3 · Motor de tasas

- **Fuentes:** 19 con kind/category + DEFAULT oficiales (Dólar BCV
  oficial, Promedio por puntos del usuario, manuales) + cripto v23.2 por
  orden del dueño: USDT (P2P «Referencia P2P», Global «tether» y Manual) —
  `lib/core/currencies.dart`. USDT↔Bs es arista DIRECTA. ETH se retiró en
  v27 y las tasas «Paralelo» (VES/EUR) en v50, ambos por orden del dueño
  — el mercado vive en la P2P USDT.
- **Respaldos por capas (v58):** cada fuente recorre Capa 1 (bancos
  centrales: BCV, Superfinanciera, PTAX, Banxico, BCE vía Frankfurter) →
  Capa 2 (Binance P2P mediana robusta, CriptoYa, AwesomeAPI,
  open.er-api.com, Worker de CalculaYa
  `calculaya-api.jalvarezgw19.workers.dev/tasas` — hallado por REA del
  APK 1.1.0, `usd` = BCV verificado al dígito en vivo —, DolarVZLA como
  espejo CDN del BCV, CoinGecko) → Capa 3 (DolarAPI, 4 regiones, último
  recurso). El respaldo NUNCA pisa dato fresco: lo obtenido y validado
  en Capa 1 no se sobrescribe (§2.1). VE: BCV → DolarVZLA/CalculaYa/
  er-api → DolarAPI. COP mercado nace en su capa nativa (DolarAPI CO es
  la vía principal del mercado, con AwesomeAPI y remesas CalculaYa de
  respaldo). MXN con respaldo en Frankfurter si falta Banxico. Cripto:
  USDT P2P por Binance (mediana) con CriptoYa y CalculaYa de respaldo
  («referencia P2P histórica»); tether global desde CoinGecko (queda
  como `usdt-usd`). v50: SIN derivación — al retirarse el «Paralelo» no
  hay insumo para «Bs por USDT = paralelo × tether»; sin la cascada la
  fuente queda vacía (honesto, no se inventa).
- **Plan de conversión:** `RateContext.plan` devuelve la ruta VISIBLE
  (path + sourceIds), incl. puente USD y ruta EUR de 4 tramos
  (`ConversionPlan.direct`).
- **v60 (orden del dueño) · criterios por mercado:** la regla
  `marketAverages` declara por MERCADO (no por par) dónde se promedia —
  Venezuela SÍ promedia (su BCV-USDT sigue siendo fuente elegible de VES);
  el «Promedio Referencial» queda EXCLUIDO del cruce COP↔VES (Colombia no
  promedia la TRM) y CON tasa directa de API no se fuerzan promedios (el
  cruce referencial devuelve vacío y la hoja del par sirve la directa).
- **Histórico honesto:** fecha elegible = días con dato en la ventana de
  180 días (`kMaxDays`, `lib/data/rate_history.dart`: snapshots locales +
  serie remota; la celda sin dato no navega; v61: las copias de respaldo
  `isSnapshotFallback` jamás entran al libro — el día rellenado no es «con
  tasa propia»);
  día sin dato = «sin dato», no relleno.
- **v61 (Goldfish) · verificación también en SSE:** el push del stream pasa
  por `verifySseSources` (mismo `verifyRate` §5.2 que el poll) antes de la
  ingesta — un dato sin verificar jamás cuenta como «vivo y verificado»
  para las alertas. El reloj de frescura (banner >15 min) SOLO avanza con
  fuentes vivas (`boardHasLiveSources`): un tablero 100 % servido del libro
  ya no refresca el «vivo».
- **Ingesta:** polling + SSE opcional (`sse_stream.dart`) comparten
  pipeline.
- **Cálculo Cashea (v27.3 · v39 · v44.1, antes «Modo Cachea»):** simulador
  de compra con inicial + cuotas quincenales sin interés en la Lista, con
  los NIVELES REALES 1-6 de la FAQ oficial (inicial 60/50/40 % · máximo
  de cuotas 3-12 según nivel) y selector de nivel con chips de inicial y
  cuotas. Es un cálculo, no un método de pago (BNPL de referencia:
  Cashea — compra ahora, paga después, con pago inicial y cuotas
  quincenales sin interés): `lib/core/cachea.dart` y `cachea_sheet.dart`.

## §4 · Decisiones técnicas

- **§4.10 — Sala multi-transporte:** el MISMO protocolo lista-sync sobre
  cuatro transportes: Servidor socket.io (URL configurable),
  Cerca (Nearby Connections, sin internet), Bluetooth clásico
  (RFCOMM/SPP) y WiFi local (ServerSocket 48130 + broadcast UDP).
- **§4.16 — Flutter PINNADO en CI/Build: 3.47.5** (la stable 3.50 deprecó
  `material.dart`; el pin se actualiza con decisión del dueño y gate
  verde). El gate protege de roturas (analiza y testea en cada push).
  (v47 C-15: la frase «SIEMPRE última stable» databa de v38 y el fix v41
  CONF-1 pinnó los workflows sin llegar a esta §.)
- Obfuscación de release con `--split-debug-info`; firma v2; símbolos
  aparte en artefactos.
- Cobertura total de builds (v31, orden del dueño): **solo APK** — 1
  universal + arm64-v8a + armeabi-v7a + x86_64 — más ZIP único con LEEME
  y checksums. El AAB se retiró del CI en v31 por orden del dueño;
  prohibido retirar un ABI o el ZIP sin orden expresa del dueño. (x86 32
  bits no es construible: Flutter no distribuye ese motor.)
- Software PROPIETARIO: licencia de titular privado (LICENSE).

## §5 · Reglas de tasas y salud

- Frescura visible por `fetchedAt` («hace X min»).
- **Banner de salud:** tasas con más de 15 min sin refrescar activan
  `RateHealthBanner`; `stale` jamás instantáneo.
- Récord de precio del producto = último válido por tienda; disponibilidad
  con aviso al usuario.
- Color de datos SOLO con significado: oficial verde · mercado rojo ·
  promedio naranja · manual violeta (v51: «paralelo» era el nombre viejo
  de la categoría Mercado); sube/baja pos/neg.
- **v23.3 · Ingesta:** el stream SSE FUSIONA por id contra el tablero
  vigente (`mergeSseSources`: lo ausente sobrevive, un push viejo no pisa
  un dato fresco del poll); el respaldo de CalculaYa se consulta solo tras
  el bloque de euros (antes en cada ronda) y con memo de 30 s compartido
  por VE/CO/cripto; el sello de una tasa DERIVADA es el mín de sus
  insumos (tan fresco como el más viejo); el auto-poll pausado en
  background no revive con flaps de red (`_autoPaused` hasta startAuto).

## §6 · Sala en vivo (protocolo lista-sync)

- **Sincronización:** operaciones granulares, LWW por timestamp, GC de
  ítems, presencia, typing; el que se une pierde su lista previa (por
  diseño: la del anfitrión manda). **v39 · misma base de caracteres:**
  el nombre del ítem viaja EXACTO (sin trim ni transformaciones) — el
  receptor ve carácter a carácter lo que el autor envió.
- **Acceso (v39):** código de sala de EXACTAMENTE 8 caracteres
  alfanuméricos (A-Z · 0-9, `RoomProtocol.isValidCode` como única
  verdad, EN el teléfono — el relay lista-sync es sin estado y jamás ve
  el código, solo su SHA-256 en mayúsculas; v62) + nombre; se escribe
  DIRECTO del teclado en 8 celdas con avance automático (`CodeCells`),
  sin selectores ni ruedas. **PIN de 3 o 4 emojis** opcional (paleta
  fija de 12, longitud y generación —aleatoria o manual— las elige el
  anfitrión; validación del anfitrión, reintento con mensaje humano).
- **Roles (v39):** anfitrión · co-propietario · editor · visualizador
  (`kRoomRoles`). El propietario expulsa y cambia rangos desde la hoja
  de gobierno de cada persona en la Sala Viva.
- **Continuidad (v39 · v41):** si el propietario SALE, la sala se ENTREGA al
  co-propietario (traspaso con la sala completa: miembros + ítems + PIN,
  esperando cada envío); si ENMUDECE (> 30 s sin pulso) EN MODO SERVIDOR,
  el PRIMER co-propietario reclama la sala automáticamente — el relay
  re-enruta al nuevo anfitrión. v41: en Cerca/WiFi/Bluetooth la topología
  estrella no permite relevo entre invitados — el silencio > 30 s cierra
  con aviso honesto (`host_lost`).
  Cerrar la sala (`closeRoom`) sigue siendo cierre explícito para todos.
- **Invitación por QR:** `valorave://sala?r=ROOMID&n=…&h=…&m=…&p=0|1` —
  desde la cámara/navegador abre la app (BROWSABLE) y abre la pantalla de
  UNIRSE con el contexto LLENO (v52: el QR y el escáner interno SOLO
  llenan — jamás entran solos); el código NUNCA viaja en el QR.
- **Offline (v55):** el outbox se retiró (orden del dueño — no hacía nada
  en la práctica); sin enlace el evento no sale, sin cola intermedia.
- **v70/v71 — estados honestos del intento:** la UI evalúa `room.status`
  explícito (connecting → «Conectando por vía…» · error → el mensaje real
  + «Reintentar conexión» (`retryLastJoin` repite el ÚLTIMO intento con
  SUS argumentos, sin re-tipear nada) · disconnected → «Desconectado» y
  regreso a la Lista). El `room_error` de VALIDACIÓN en sesión
  (`bad_item` · `bad_update` · `list_full`) NO tumba la sala del invitado:
  el enlace sigue vivo y el aviso vive en `lastError` (v71); solo los
  motivos de sala/enlace muerta (`not_found` · `room_full` · `link_lost` ·
  `host_lost` · `permissions`…) pasan el estado a error. Un rechazo de
  mutación con el enlace caído se AVISA («tus cambios son locales…») sin
  bloquear la edición local (v71). **v72:** la validación es COMPLETA
  (también `bad_remove` y `bad_items`), el LWW decide también en el SALTO
  INVITADO (el parche retransmitido más viejo que la escritura propia se
  descarta) y el aviso de mutación es POR ESTADO — conectando → «tus
  cambios por ahora son locales — al conectar la sala vuelve a la lista
  del anfitrión» (el anfitrión en connecting no avisa: su lista es la
  autoridad) — y en el alta rápida la cláusula viaja FUSIONADA con la
  confirmación en un solo toast. Cambiar de modo en el hub corta la
  escucha del modo viejo (v72).
- **v52 — lobby (prototipo del dueño):** el hub tiene la tarjeta MODO
  DE CONEXIÓN (4 modos segmentados + URL del servidor propio), dos
  PUERTAS con pantalla propia — Unirme (nombre · 8 celdas del código ·
  vía · QR que solo llena) y Crear (anfitrión · sala · pública · PIN con
  vista previa) — y SALAS CERCANAS con escucha EXPLÍCITA (radar ·
  orden · búsqueda). La unión MANUAL por código conecta a cualquier
  sala pública del modo y el anfitrión valida el código en el `hello`
  (v52 · fix del bug v19). El «conectando» JAMÁS es eterno: guardián
  que corta con leave() + error honesto (dial del modo + 30 s).

## §7 · Alertas

Nueve kinds (centro con anillo a 50): spikes (cooldown 30 min),
targets (histéresis), gap, daily, reminder + centro + descartables.
Recordatorio diario REAL (prefs + claim por día; camino in-app y
WorkManager ±1 h). Motor: `lib/services/alerts.dart` +
`workmanager_service.dart`.

## §8 · Diseño «El Instrumento»

Fuente canónica de tokens y firmas: `lib/core/theme.dart` +
`lib/widgets/ui.dart`. Resumen operativo:
papel blanco + azul-gris (v44.1 · orden del dueño: claro #F7F9FC con
tarjeta blanca y primario #1F4E79; oscuro grafito azulado #0B0F17),
Inter cuerpo / Space Grotesk display con cifras tabulares, borde `border` SIEMPRE 100 %,
sin gradientes ni tricolor, `label-caps` para rótulos técnicos,
componentes firma (ReadWindow, Stamp, LedgerRow, SkeletonPaper;
RateTicker se retiró en v26 con la cinta del Inicio). **El sistema se
evoluciona; no se reemplaza.**

## §9 · Pantallas y flujos (por módulo)

| Módulo | Pantalla | Flujo esencial |
|---|---|---|
| Shell | `main_shell` | 7 rutas / móvil 4 tabs (v55: sin bienvenida — la app abre directa en Inicio, ni tutorial ni tips); tasas del país al pie del sidebar de escritorio (RateTicker retirado de Inicio en v26); badge carrito; banner salud; búsqueda global |
| Inicio | `home_screen` | v42: héroe según la «tarjeta principal» de Ajustes (Tasa · Tu mes · Actividad); las otras dos quedan abajo como tarjetas hermanas (v34: superficie + hairline + radio 16); acciones del día (Convertir · Lista · Precios · Cuentas); cabecera con avisos · tema · ajustes; estados offline/primera carga a una línea |
| Conversor | `converter` + reference + history | v23.2 patrón calculadora (depurado en v29): teclado VeKeypad (0-9 · «,» · ⌫, teclas 44) como PISO FIJO abajo — cifra del resultado SIEMPRE a la vista, sin subir/bajar; arriba: fecha (Ayer/Hoy/Fecha — v59: «Mañana» retirada; los días sin tasa propia usan la ÚLTIMA disponible) + dual input + ajustes ± y acciones (compartir/copiar iconos · Pago Móvil con destino VES: mensaje de cobro); Fuentes/Tabla fuera; Notas y Recientes RETIRADOS en v34 (viven solo como legado de respaldos); precisión Redondeo/Preciso LOCAL del conversor (v59: `ConverterState.precision`, default 2 — la escala global de Ajustes pinta toda la app solo con el toggle «Aplicar en toda la app», default redondeo); puente USD + EUR visible, fecha histórica honesta; **v60 (orden del dueño):** el selector activo muestra SOLO el nombre de la tasa y su fecha de actualización (la línea «1 FROM = X TO» se retiró — v61: el MVP se pone al día), el menú de fuentes muestra SOLO bandera + nombre, y «Seguir usando la global» vive DENTRO del menú (limpia el override del módulo); los pares SIN arista directa eligen el TIPO referencial (Oficial/Mercado/Promedio · puente USD) o Manual del par — jamás las patas del dólar una por una; v50: selector «Tasa:» al lateral con sello de frescura SIEMPRE presente («sin tasa» solo sin dato), teclado full-width y cursor vivo (inserta/borra EN el cursor); v44.1: compartir como imagen — v50 ofrece los estándares de compartir chat 1:1 · historia 9:16 (el motor conserva feed 4:5 · publicación 16:9; el papel lo manda el spec, `shareFormatSpec`) |
| Lista | `lista_screen` (+checkout, item_editor) | v59: tope de gasto SOBRE la lista (guía la compra ANTES de capturar) con barra + porcentaje + aviso configurable (default 90 %) y POP-UP al agregar un ítem que sobrepasa el límite (agregar igual · editar · cancelar); **Cálculo Cashea** en la barra SOLO con país Venezuela (v59), vuelto y reparto DENTRO del checkout, checkout con foto de ticket, sala en vivo. v39: UN SOLO punto de entrada — captura manual en tarjeta propia (nombre·cant·precio+moneda·tienda·escáner), sin alta rápida ni plantillas (retiradas v29). v40: el visualizador no muta (la UI lo avisa). v55: héroe PLANO (CÁLCULO DE LA LISTA + fuente con su tinta + cifra viva y píldora de moneda en una fila) y banner de sala BAJO la zona de captura. v56: el héroe dice «sin tasa» cuando la divisa de cálculo no tiene tasa viva y la Lista avisa con el CONTEO de ítems por divisa sin tasa (el patrón honesto v54 del checkout, ahora también en la Lista) |
| Productos | `products_screen` (+product_sheet) | libro de precios, sparklines, metas, CSV⇄, escáner. v23.2: chips de categoría en una línea deslizable |
| Historial | `history_screen` | asientos por compra, filtros, pág. 20, 2 CSV |
| Constancias | `statement_screen` | estado de cuenta exportable |
| Sala | `room_*` + `sala_viva` + `join_screen` + `create_screen` + `connection_overlay` + `pin_emoji` | hub (modos + puertas + cercanas), unirse, crear, sala viva (código+QR+PIN+personas+lista compartida), PIN emojis, QR |
| Ajustes | `settings_*` | UNA pantalla por secciones (v69: 4 GRUPOS — Básico (país y decimales · datos y conexión) · Tasas · Personalización · Avisos y eventos — con diagnóstico y apariencia; el Respaldo y el «Acerca de» viven en «Más»), tema, fuentes por módulo; v42: «Tus tasas con nombre» (máx 8) bajo Monedas y tasas; v23.3: altas con chrome+kit Ve (VeField/VeInput/VeSelect, pie VeBtn); v56: el rechazo del alta de tasa propia SE DICE (toast warn, sin guardado silencioso) |
| Más · Cuentas | `more/cuentas_screen` + `cuentas_pago_movil` | v42: las cuentas de cobro viven en «Más» (ruta `/cuentas`; el deep link `/ajustes/cuentas` redirige). Alta por país (v53: VE · CO · MX · US · **BR**): catálogo de bancos propio con LOGO por banco (`BankBadge`, assets Wikimedia; BR con monogramas de color de marca), campos por país (CLABE 18 en MX, ROUTING ABA de 9 dígitos en transferencia US, sin cédula en US, CPF/CNPJ + Agência en BR), teléfono VE formateado en vivo («0414-123 4567») y el deep link del Conversor aterriza aquí |
| Más · Respaldo | `more/respaldo_screen` | v69 (orden del dueño): módulo PROPIO (ruta `/respaldo`) — JSON replace/merge + automático semanal con retención 4, Zona de peligro (antes vivía dentro de Ajustes) |
| Más · Actualizaciones | `actualizaciones_screen` | v70: la app se actualiza sola desde la pre-release rodante «dev-latest» (versión real leída del adjunto `dev-version.json`; los tags «v*» siguen mandando si el canal no responde) — descarga in-app cancelable (v71) e instalación nativa con el permiso de «Instalar apps desconocidas» concedido UNA vez |
| Escáner | `scanner_screen` | continuo + linterna + fallback manual + debounce; Productos/Lista consumen |
| Tickets | `tickets_screen` | foto de ticket 1024px ≤12MB, zoom 1–8× |

v23.3 · Chrome de hojas UNIFICADO: las 7 hojas que quedaban crudas
(fuentes del Conversor, export×2, Pago Móvil, alta de tasa propia, alta
de cuenta, calendario histórico, galería de App Widgets) usan
`showVeSheet`/`showVeHalfSheet` — radio 20 (v25), asa, cabecera 48 + ✕, pie
con VeBtn. Targets táctiles: botones sueltos 44 (visual 32), steppers de
fila 36.

## §10 · Persistencia y respaldo

Hive 3 cajas JSON; `migrate` + merge tolerante; respaldo JSON
replace/merge manual + **automático semanal con retención 4**
(WorkManager). Round-trip de respaldos viejos garantizado (tests). v23:
customRates y accounts fusionan por id (unión, empate=local) — distinto
del criterio local-only de manualRates. v23.3: el modo REPLACE también
restaura customRates y accounts del respaldo (antes se perdían en
silencio; conteos en el toast de fusión — v56: honestos también en el
borde del tope, se cuenta lo que ENTRA, no lo que se descarta);
`detached` hace flush final de las 3 cajas.

## §11 · Escáner y códigos

Escáner real continuo (cámara) con linterna, fallback manual y debounce;
código de barras abre ficha de producto o alta con código prellenado, o
agrega a la lista con precio vigente. QR de sala: §6.

## §12 · Nativo Android

- **§12.1 — Shortcuts:** 4/4 en el launcher (Lista · Conversor ·
  Escanear · Dólar BCV) + intent `valorave://sala`.
- **§12.2 — AppWidgets:** familia de UNO — «Dólar BCV» con secundaria
  USDT (`BcvWidgetProvider`; Paralelo y Brecha retirados en v50 por orden
  del dueño), refresco desde `widget_service.dart`.
- v59: la biometría se retiró POR COMPLETO (puerta, candado y campos; sin
  huella en toda la app — ver §2 y §9).
- Canal deep link `valorave/deeplink` en `MainActivity.kt`.

## §13 · Exportación y compartir

Todo módulo exporta por el componente unificado `export_sheet.dart`
(ExportSpec: formato → compartir|guardar): CSV de compras, CSV de
movimientos, constancias, PNG del conversor y del cobro en los estándares de
compartir (chat 1:1 · historia 9:16 — v50; el motor conserva feed/post)
más la tarjeta CUENTA+DATOS con QR (misma Visual de Cuenta que la de
monto), JSON de respaldo. Foto 1024px comprimida ≤12MB; print nativo. (v55:
las exportaciones de Análisis se retiraron con el módulo.)

## §14 · Matriz de paridad

La matriz viva con evidencia archivo/test por ítem se registraba en los
archivos de paridad retirados en la consolidación documental
(18 ítems + desviaciones conscientes D1–D5; scorecard histórico por
fase: A modelo/persistencia · B motor/tasas · C pantallas · D nativo,
recuperables del historial git).
Regla: cerrar un ítem de §14 exige evidencia (archivo o test), no
declaración.

---

**Cómo evoluciona este archivo:** con orden del dueño o con desviaciones
conscientes documentadas en `PROGRESS.md` y aceptadas por él. Un cambio
de comportamiento visible SIEMPRE actualiza la § correspondiente en el
mismo commit (Definición de Hecho).
