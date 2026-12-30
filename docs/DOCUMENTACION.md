# DOCUMENTACION.md · Guía y verdad funcional de ValoraVE

> **Consolidación (limpieza dp4, orden del dueño · 2026-12-27):** este archivo
> une y reemplaza a `GUIA_DE_LA_APP.md` (→ Parte I) y `MVP-CRUD.md` (→ Parte
> II). La Parte II **conserva la numeración §1–§14** del MVP-CRUD para que las
> citas «§n» del código y del historial sigan siendo localizables; los
> originales completos viven en el historial de Git.
>
> Contrato de trabajo y gobernanza: **`AGENTS.md`** (raíz) · Bitácora:
> `PROGRESS.md` · Historial de versiones: `CHANGELOG.md` · Índice de hallazgos
> abiertos: `docs/archivo_hallazgos.md`.

## Parte I · La app (antes GUIA_DE_LA_APP)

### I.1 · Qué es

ValoraVE es un **libro de precios y divisas de Venezuela** que vive en el
teléfono: ¿a cuánto está el dólar (y el euro) hoy?, ¿cuánto es mi dinero de
una moneda a otra? y ¿cuánto me cuesta lo que compro? Todo lo que guardas
permanece en el teléfono: **offline primero, sin cuentas, sin nube**.
Versión descrita: **1.19.0-beta (ronda v72)** · rama `v1.1.0-dp4-paridad`.

### I.2 · Principios del producto

- **Una cifra protagonista** por pantalla (equivalencia en Inicio, total en
  Lista, resultado en Conversor).
- **Formato venezolano**: miles con punto, decimales con coma
  (`1.500,100 Bs`).
- **Compartir = imagen, Copiar = texto.**
- **El texto nunca se corta ni se encoge ilegible**: la cifra grande reduce
  tamaño gradualmente antes de romper la línea (`FittedBox.scaleDown` solo en
  valores); los subtítulos envuelven a 13.5 px reales.
- **Títulos/headers solos**, con su separación; la puerta de la SALA ACTIVA
  bajo la zona de captura de la Lista (banner v55: punto vivo + código +
  dispositivos) y «Cálculo Cashea» en la barra inferior; el Historial de
  compras vive en Más.
- **Iconos grandes y centrados**: `VeIconBtn` 36/17 por defecto; escáner
  40/18; «atrás» de pantallas internas 40/20.

### I.3 · Mapa de pantallas

| Pestaña / ruta | Qué hace |
| --- | --- |
| `/` Inicio | Equivalencia «1 USD = X Bs» de la fuente activa (Dólar BCV por defecto), acciones del día, resumen del mes y actividad. Header sin lupa (avisos · tema · ajustes). |
| `/tasas` | Héroe «Cualquier par» (dos divisas y su tasa efectiva: directa, cruzada o manual de par) + tablero de fuentes por divisa (Oficial · Promedio · Mercado · Manual), brecha, diagnóstico; fuente por módulo. |
| `/conversor` | Conversión con fecha **Ayer · Hoy · Fecha** (v59: sin «Mañana»; findes usan la última tasa publicada y la app lo dice); selector activo con SOLO nombre de la tasa + frescura (v60); precisión Redondeo/Preciso propia del conversor (la escala de Ajustes pinta toda la app solo con «Aplicar en toda la app»); pares sin conversión directa eligen tipo referencial (Oficial/Mercado/Promedio por puente USD) o Manual del par; panel de cobro (pago móvil, transferencia, Zelle) con Compartir (imagen) y Copiar (texto). |
| `/lista` | Calculadora de compras: tarjeta héroe PLANA (v55: «CÁLCULO DE LA LISTA» + fuente con su tinta + cifra viva y píldora de moneda en una fila), captura QUÉ·CUÁNTO con etiquetas flotantes (Fase 3: sin campo de tienda — la tienda se elige SOLO en «Cerrar compra»), banner de SALA ACTIVA, **tope de gasto del mes** (v59: barra, porcentaje, aviso configurable y pop-up si un ítem lo sobrepasa), barra pegadiza con **Cálculo Cashea** (inicial + cuotas quincenales, solo cálculo — v59: solo con país Venezuela) y **Cerrar compra** (checkout con vuelto multi-divisa, división de cuenta y foto de ticket; v62: sin tasa viva el vuelto avisa honesto y el reparto respira en USD). Honestidad v56: el héroe dice «sin tasa» cuando la divisa de cálculo no tiene tasa viva, con conteo de ítems por divisa sin tasa. |
| `/sala-viva` | La sala en vivo (v52): héroe del anfitrión con «CÓDIGO DE LA SALA» (código grande XXXX-XXXX, chips pública/PIN, emojis, QR desplegable) o del invitado, PERSONAS con rangos y gobierno, LISTA COMPARTIDA con sello «Sincronizado»; roles anfitrión/co-propietario/editor/visualizador; si el anfitrión se cae en modo Servidor, el primer co-propietario reclama la sala; sin co-propietario la sala cierra honesta con `host_lost` (v61: ventana extra 2×30 s) y en Cerca/WiFi/Bluetooth cierra con aviso honesto. |
| `/sala`, `/sala/unirse`, `/sala/crear` | Hub de la sala (v52): tarjeta MODO DE CONEXIÓN (Cerca/WiFi/BT/Servidor + URL del servidor propio), dos puertas — **Unirme** (nombre, 8 celdas del código, «Vía [modo]», QR/deep link que SOLO LLENA el contexto, PIN de emojis, overlay de conexión con reintentar) y **Crear** (anfitrión, sala, pública, PIN 3-4 aleatorio/manual) — y SALAS CERCANAS con escucha explícita (radar, orden, búsqueda). El «conectando» jamás es eterno (guardián con corte honesto). |
| `/productos`, `/tickets`, `/historial` | Libro de precios, fotos de recibos, compras cerradas con constancia. |
| `/cuentas` | Cuentas de cobro (v42: en «Más»): pago móvil, transferencia y Zelle por país — VE · CO · MX · US · BR (v53) con catálogo de bancos y campos. |
| `/ajustes` | Una pantalla por secciones (v69: 4 grupos — Básico (país y decimales · datos y conexión) · Tasas · Personalización · Avisos y eventos — con diagnóstico, apariencia y la tarjeta principal del Inicio; Respaldo y «Acerca de» viven en «Más»). |
| `/respaldo` | Respaldo completo (v69: módulo propio en «Más»): JSON replace/merge + automático semanal, con la Zona de peligro. |
| `/actualizaciones` | Actualizaciones (v70): canal dev rodante — pre-release «dev-latest» del propio repo (versión real del `dev-version.json` adjunto, best-effort; los tags «v*» siguen mandando si el canal no responde), descarga in-app cancelable (v71) e instalación por el canal nativo. |

### I.4 · Cuentas y cobro por tipo (H-43)

| Tipo | Campos | Nota |
| --- | --- | --- |
| Pago Móvil | banco · cédula · teléfono (11) | el panel del Conversor arma el cobro; Compartir = imagen (chat 1:1 · historia 9:16), Copiar = texto; el teléfono VE se formatea en vivo («0414-123 4567») |
| Transferencia | banco · tipo · número · cédula — en US: **routing ABA (9)** + número, sin cédula; en MX: CLABE 18 + RFC | sin teléfono — el tipo decide qué existe |
| Zelle | titular · correo o teléfono US | validación suave de correo/teléfono |
| Brasil (v53) | CPF (11) o CNPJ (14) · banco · Agência (4-5) · cuenta | transferencia; bancos BR por monograma de marca; también en Pago Móvil/transferencia según el tipo |

`PayAccount.dataLines` es la única fuente para fila, copiado, mensaje y
tarjeta; la migración de respaldos viejos no pierde datos.

### I.5 · Exportación (PDF/imágenes)

- Composición a **360 px lógicos** con la tipografía real (11 · 13.5 · 17 ·
  30) y rasterizado ×3 → 1080 px (constancia 4:5 exacto 1080×1350).
- Compartir como imagen en los **estándares de compartir** (v50): chat 1:1
  (1080×1080) e historia 9:16 (1080×1920) — el motor conserva feed 4:5 y
  publicación 16:9 pero no se ofrecen. El Conversor, el cobro de Pago Móvil
  y la tarjeta CUENTA+DATOS con QR honran el formato elegido.
- PDF de constancia: fuentes de marca embebidas (Inter + Space Grotesk con
  degradación honesta), márgenes 44 pt, encabezado y pie en todas las hojas
  («Página n»), cabecera de tabla repetida.
- UNA tubería de render (`renderSharePng` → `renderOffstagePng`); errores en
  tres capas con mensajes en cristiano (generar / compartir / imprimir).

### I.6 · Builds (solo APK)

El paquete de cada ciclo lleva **exactamente 4 APK** + LEEME + checksums
(sin `.aab`, sin binarios no instalables): `universal` (cualquier teléfono),
`arm64-v8a` (mayoría desde 2016), `armeabi-v7a` (teléfonos antiguos) y
`x86_64` (emuladores/tablets Intel).

La app avisa de versiones nuevas en **Más → Actualizaciones** (v70: canal
dev rodante «dev-latest» que el Build re-publica en cada push a la rama; su
versión real viaja en el `dev-version.json` adjunto; los tags «v*» siguen
siendo el respaldo si el canal no responde). La descarga in-app es cancelable
(v71): salir de la pantalla corta la bajada sin colgar radio ni dejar
archivos a medias.

### I.7 · Datos y privacidad

Base local (Hive) · respaldo JSON exportable/importable (reemplazar o
fusionar) · fotos de tickets viajan dentro del respaldo. (v55: el buffer de
registros técnicos y su visor se retiraron con el módulo; v59: el candado
biométrico se retiró por completo — sin huella en toda la app, respaldos
viejos con esas claves cargan igual.)

### I.8 · Verificación de cada ciclo

- `flutter analyze` 0 (SDK pineado 3.47.5, §4.16 de la Parte II).
- Suite completa verde (666 tests al cierre de la Fase 4 · 24 archivos en
  test/ + integration_test/ · desglose armonizado en v68, GF-C10).
- Gate visual: goldens 390×844 regenerados y auditados (`scripts/visual_gate`
  — 19 desde v72: /respaldo y /actualizaciones entraron al gate, GF-B23).
- CI (analyze+tests+auditoría de prohibiciones) y Build (APKs) en GitHub
  Actions; ambos verdes antes de cerrar la ronda.

## Parte II · Verdad funcional (antes MVP-CRUD)

**Qué es esta Parte:** la única fuente de verdad funcional. Si el código y
esta Parte II discrepan, manda esta Parte II; la desviación se anota en
`PROGRESS.md` y se decide: o se corrige el código, o se evoluciona este
documento con la orden del dueño. Un cambio de comportamiento visible
SIEMPRE actualiza la § correspondiente en el mismo commit (Definición de
Hecho).

### §1 · Principios

1. **Offline-first:** la app vive del teléfono; la red es un lujo. Todo
   funciona sin conexión (caché, estados honestos; v55: sin outbox).
2. **Honestidad de datos:** nada de cifras inventadas. Sin fuente hay «sin
   dato» visible, jamás un número decorativo.
3. **es-VE:** idioma, formato (1.234,56) y vocabulario local (vuelto, cesta,
   punto).
4. **Una cosa a la vez:** cada módulo resuelve SU trabajo sin invadir al
   vecino.
5. **Las órdenes del dueño mandan:** toda desviación consciente queda
   documentada en `PROGRESS.md` con la orden que la originó.

### §2 · Modelo de datos (`lib/core/models.dart`)

| Entidad | Rol | Operaciones (CRUD) |
|---|---|---|
| `Product` + `PriceRecord` | libro de precios por producto/tienda | crear/editar/retirar producto; agregar/editar récord de precio; disponibilidad; meta (TARGET_EPS, metSince auto) |
| `Purchase` + `PurchaseItem` | compra cerrada (asiento) | crear por checkout; filtrar/listar (pág. 20); exportar; anular |
| `CartItem` | renglón del carrito vivo | agregar/editar/tachar (checked/checkedBy)/borrar |
| `Transaction` | (LEGADO) transacciones del módulo Finanzas retirado | solo round-trip de respaldos viejos |
| `RateEntry` / `RateBoard` | tasas por fuente con frescura | lectura del motor; manuales editables |
| `Settings` / `Budget` / `ConverterState` | preferencias (16 claves AppData: 13 originales + `customRates` y `accounts` de v23 + `manualPairRates` de v42) | editar; persistir |
| `NotificationItem` (9 kinds) | centro de notificaciones | listar; leer; limpiar |
| `RecentConversion` / `SnapshotPoint` | recientes (dedupe mismo día — v20, orden del dueño) / «vs ayer» | agregar/podar; snapshots diarios |
| `CustomRate` (v23) | tasa propia con nombre + brecha vs BCV (máx 8) | crear/retirar; aplicar (por el mecanismo manual) |
| `PayAccount` (v23) | cuenta de cobro para Pago Móvil (máx 4) | crear/retirar (v59: sin candado biométrico) |
| Semillas | ~~21 productos de arranque~~ (v59: retiradas — el libro nace VACÍO) | — |

Persistencia: Hive en 3 cajas JSON (`lib/data/store.dart`; v55 retiró la
caja `valorave.outbox`), migración tolerante y merge HMR-safe. `AppData` es
el agregado de las 16 claves.

### §3 · Motor de tasas

- **Fuentes:** 19 con kind/category + DEFAULT oficiales (Dólar BCV oficial,
  Promedio por puntos del usuario, manuales) + cripto v23.2 por orden del
  dueño: USDT (P2P «Referencia P2P», Global «tether» y Manual) —
  `lib/core/currencies.dart`. USDT↔Bs es arista DIRECTA. ETH se retiró en
  v27 y las tasas «Paralelo» (VES/EUR) en v50, ambos por orden del dueño —
  el mercado vive en la P2P USDT.
- **Respaldos por capas (v58):** cada fuente recorre Capa 1 (bancos
  centrales: BCV, Superfinanciera, PTAX, Banxico, BCE vía Frankfurter) →
  Capa 2 (Binance P2P mediana robusta, CriptoYa, AwesomeAPI,
  open.er-api.com, Worker de CalculaYa, DolarVZLA como espejo CDN del BCV,
  CoinGecko) → Capa 3 (DolarAPI, 4 regiones, último recurso). El respaldo
  NUNCA pisa dato fresco: lo obtenido y validado en Capa 1 no se
  sobrescribe. VE: BCV → DolarVZLA/CalculaYa/er-api → DolarAPI. COP mercado
  nace en su capa nativa (DolarAPI CO principal, AwesomeAPI y remesas
  CalculaYa de respaldo). MXN con respaldo en Frankfurter si falta Banxico.
  Cripto: USDT P2P por Binance (mediana) con CriptoYa y CalculaYa de
  respaldo; tether global desde CoinGecko (`usdt-usd`). v50: SIN derivación —
  al retirarse el «Paralelo» no hay insumo para «Bs por USDT = paralelo ×
  tether»; sin la cascada la fuente queda vacía (honesto, no se inventa).
- **Plan de conversión:** `RateContext.plan` devuelve la ruta VISIBLE (path
  + sourceIds), incl. puente USD y ruta EUR de 4 tramos
  (`ConversionPlan.direct`).
- **v60 (orden del dueño) · criterios por mercado:** la regla
  `marketAverages` declara por MERCADO (no por par) dónde se promedia —
  Venezuela SÍ promedia (su BCV-USDT sigue siendo fuente elegible de VES);
  el «Promedio Referencial» queda EXCLUIDO del cruce COP↔VES (Colombia no
  promedia la TRM) y CON tasa directa de API no se fuerzan promedios (el
  cruce referencial devuelve vacío y la hoja del par sirve la directa).
- **Histórico honesto:** fecha elegible = días con dato en la ventana de 180
  días (`kMaxDays`, `lib/data/rate_history.dart`: snapshots locales + serie
  remota; la celda sin dato no navega; v61: las copias de respaldo
  `isSnapshotFallback` jamás entran al libro); día sin dato = «sin dato», no
  relleno.
- **v61 (Goldfish) · verificación también en SSE:** el push del stream pasa
  por `verifySseSources` (mismo `verifyRate` §5.2 que el poll) antes de la
  ingesta — un dato sin verificar jamás cuenta como «vivo y verificado» para
  las alertas. El reloj de frescura (banner >15 min) SOLO avanza con fuentes
  vivas (`boardHasLiveSources`).
- **Ingesta:** polling + SSE opcional (`sse_stream.dart`) comparten
  pipeline.
- **Fase 2 · núcleo sin duplicados:** el conocimiento de FORMATO de los
  proveedores vive UNA vez en `lib/data/parsers.dart` (puros, sin dio) y lo
  comparten la cascada y el worker de background; el orden/tiempo de las
  consultas sale del mapa declarativo (`kProviderRules` +
  `providerTimeout`, TODO call-site); pydolarve.org (muerto 07/2025) se
  retiró del mapa. **Regla del viernes** (`referenceRateDay` +
  `isOfficialSource` en `provider_rules.dart`, punto único): los oficiales
  no publican sábado/domingo — su punto del finde se sella bajo el VIERNES
  en el libro y `rateOn` consulta con ese día (un espejo que «actualiza» en
  finde jamás gana sobre el viernes real); mercado/cripto publican los 7
  días. **Puente EUR→USD único** (`kEurUsdPairs` en `currencies.dart`): la
  misma tabla alimenta `usdDerived`, `resolveEur` y la Regla 1 del tablero.
  **Regla país** (`kCountryUtilities` + `countryHas` en `currencies.dart`):
  UN mapa declara qué utilidades dependen del país (Cashea y la arista EUR
  del ticker: solo VE); divisas y conversor son globales y la fuente por
  módulo sigue la divisa del país (antes 'VES' fijo).
- **Cálculo Cashea (v27.3 · v39 · v44.1):** simulador de compra con inicial
  + cuotas quincenales sin interés en la Lista, con los NIVELES REALES 1-6
  de la FAQ oficial (inicial 60/50/40 % · máximo de cuotas 3-12 según
  nivel) y selector de nivel con chips. Es un cálculo, no un método de pago
  (BNBL de referencia: Cashea): `lib/core/cachea.dart` y `cachea_sheet.dart`.

### §4 · Decisiones técnicas

- **§4.10 — Sala multi-transporte:** el MISMO protocolo lista-sync sobre
  DOS transportes (Fase 4: se recortó de cuatro): Servidor socket.io (URL
  configurable) y Cerca (Nearby Connections, sin internet). Bluetooth
  clásico (RFCOMM/SPP) y WiFi local (ServerSocket 48130 + broadcast UDP)
  se retiraron con sus hubs y su plugin nativo.
- **§4.16 — Flutter PINNADO en CI/Build: 3.47.5** (la stable 3.50 deprecó
  `material.dart`; el pin se actualiza con decisión del dueño y gate
  verde). El gate protege de roturas (analiza y testea en cada push).
- Obfuscación de release con `--split-debug-info`; firma v2; símbolos aparte
  en artefactos.
- Cobertura total de builds (v31, orden del dueño): **solo APK** — 1
  universal + arm64-v8a + armeabi-v7a + x86_64 — más ZIP único con LEEME y
  checksums. El AAB se retiró del CI en v31 por orden del dueño; prohibido
  retirar un ABI o el ZIP sin orden expresa. (x86 32 bits no es construible:
  Flutter no distribuye ese motor.)
- Software PROPIETARIO: licencia de titular privado (LICENSE).

### §5 · Reglas de tasas y salud

- Frescura visible por `fetchedAt` («hace X min»).
- **Banner de salud:** tasas con más de 15 min sin refrescar activan
  `RateHealthBanner`; `stale` jamás instantáneo.
- Récord de precio del producto = último válido por tienda; disponibilidad
  con aviso al usuario.
- Color de datos SOLO con significado: oficial verde · mercado rojo ·
  promedio naranja · manual violeta (v51: «paralelo» era el nombre viejo de
  la categoría Mercado); sube/baja pos/neg.
- **v23.3 · Ingesta:** el stream SSE FUSIONA por id contra el tablero
  vigente (`mergeSseSources`: lo ausente sobrevive, un push viejo no pisa un
  dato fresco del poll); el respaldo de CalculaYa se consulta solo tras el
  bloque de euros y con memo de 30 s compartido por VE/CO/cripto; el sello
  de una tasa DERIVADA es el mín de sus insumos; el auto-poll pausado en
  background no revive con flaps de red (`_autoPaused` hasta startAuto).

### §6 · Sala en vivo (protocolo lista-sync)

- **Sincronización:** operaciones granulares, LWW por timestamp, GC de ítems,
  presencia, typing; el que se une pierde su lista previa (por diseño: la
  del anfitrión manda). **v39 · misma base de caracteres:** el nombre del
  ítem viaja EXACTO (sin trim ni transformaciones).
- **Acceso (v39):** código de sala de EXACTAMENTE 8 caracteres
  alfanuméricos (A-Z · 0-9, `RoomProtocol.isValidCode` como única verdad,
  EN el teléfono — el relay lista-sync es sin estado y jamás ve el código,
  solo su SHA-256 en mayúsculas; v62) + nombre; se escribe DIRECTO del
  teclado en 8 celdas con avance automático (`CodeCells`). **PIN de 3 o 4
  emojis** opcional (paleta fija de 12, longitud y generación las elige el
  anfitrión; validación del anfitrión, reintento con mensaje humano).
- **Roles (v39):** anfitrión · co-propietario · editor · visualizador
  (`kRoomRoles`). El propietario expulsa y cambia rangos desde la hoja de
  gobierno de cada persona.
- **Continuidad (v39 · v41):** si el propietario SALE, la sala se ENTREGA al
  co-propietario (traspaso con la sala completa, esperando cada envío); si
  ENMUDECE (> 30 s sin pulso) EN MODO SERVIDOR, el PRIMER co-propietario
  reclama la sala automáticamente. En Cerca/WiFi/Bluetooth la topología
  estrella no permite relevo — el silencio > 30 s cierra con aviso honesto
  (`host_lost`). `closeRoom` sigue siendo cierre explícito para todos.
- **Invitación por QR:** `valorave://sala?r=ROOMID&n=…&h=…&m=…&p=0|1` — abre
  la app (BROWSABLE) y la pantalla de UNIRSE con el contexto LLENO (v52: el
  QR y el escáner interno SOLO llenan — jamás entran solos); el código
  NUNCA viaja en el QR.
- **Offline (v55):** sin enlace el evento no sale, sin cola intermedia.
- **v70/v71 — estados honestos del intento:** la UI evalúa `room.status`
  explícito (connecting → «Conectando por vía…» · error → mensaje real +
  «Reintentar conexión» (`retryLastJoin` repite el ÚLTIMO intento con SUS
  argumentos) · disconnected → «Desconectado» y regreso a la Lista). El
  `room_error` de VALIDACIÓN en sesión (`bad_item` · `bad_update` ·
  `list_full`) NO tumba la sala del invitado; solo los motivos de
  sala/enlace muerta (`not_found` · `room_full` · `link_lost` · `host_lost`
  · `permissions`…) pasan el estado a error. Un rechazo de mutación con el
  enlace caído se AVISA sin bloquear la edición local (v71). **v72:** la
  validación es COMPLETA (también `bad_remove` y `bad_items`), el LWW decide
  también en el SALTO INVITADO y el aviso de mutación es POR ESTADO — y en
  el alta rápida la cláusula viaja FUSIONADA con la confirmación en un solo
  toast. Cambiar de modo en el hub corta la escucha del modo viejo (v72).
- **v52 — lobby (prototipo del dueño):** el hub tiene la tarjeta MODO DE
  CONEXIÓN (Fase 4: Cerca y Servidor segmentados + URL del servidor
  propio), dos PUERTAS con
  pantalla propia — Unirme y Crear — y SALAS CERCANAS con escucha EXPLÍCITA.
  La unión MANUAL por código conecta a cualquier sala pública del modo y el
  anfitrión valida el código en el `hello` (v52 · fix del bug v19). El
  «conectando» JAMÁS es eterno: guardián que corta con leave() + error
  honesto (dial del modo + 30 s).

### §7 · Alertas

Nueve kinds (centro con anillo a 50): spikes (cooldown 30 min), targets
(histéresis), gap, daily, reminder + centro + descartables. Recordatorio
diario REAL (prefs + claim por día; camino in-app y WorkManager ±1 h).
Motor: `lib/services/alerts.dart` + `workmanager_service.dart`.

### §8 · Diseño «El Instrumento»

Fuente canónica de tokens y firmas: `lib/core/theme.dart` +
`lib/widgets/ui.dart`. Resumen operativo: papel blanco + azul-gris (v44.1 ·
orden del dueño: claro #F7F9FC con tarjeta blanca y primario #1F4E79;
oscuro grafito azulado #0B0F17), Inter cuerpo / Space Grotesk display con
cifras tabulares, borde `border` SIEMPRE 100 %, sin gradientes ni tricolor,
`label-caps` para rótulos técnicos, componentes firma (ReadWindow, Stamp,
LedgerRow, SkeletonPaper; RateTicker se retiró en v26 con la cinta del
Inicio). **El sistema se evoluciona; no se reemplaza.**

### §9 · Pantallas y flujos (por módulo)

| Módulo | Pantalla | Flujo esencial |
|---|---|---|
| Shell | `main_shell` | 7 rutas / móvil 4 tabs (v55: sin bienvenida — abre directa en Inicio); tasas del país al pie del sidebar de escritorio; badge carrito; banner salud; búsqueda global |
| Inicio | `home_screen` | v42: héroe según la «tarjeta principal» de Ajustes (Tasa · Tu mes · Actividad); acciones del día (Convertir · Lista · Precios · Cuentas); cabecera con avisos · tema · ajustes; estados offline/primera carga a una línea |
| Conversor | `converter` + reference + history | v23.2 patrón calculadora (depurado v29): teclado VeKeypad (0-9 · «,» · ⌫, teclas 44) como PISO FIJO abajo — cifra del resultado SIEMPRE a la vista; arriba: fecha (Ayer/Hoy/Fecha — v59: findes con la ÚLTIMA disponible) + dual input + ajustes ± y acciones; precisión Redondeo/Preciso LOCAL (v59: `ConverterState.precision`, default 2 — la escala global pinta toda la app solo con el toggle); puente USD + EUR visible, fecha histórica honesta; v60: selector activo con SOLO nombre de la tasa + frescura, menú de fuentes con SOLO bandera + nombre, «Seguir usando la global» DENTRO del menú; pares SIN arista directa eligen TIPO referencial o Manual del par; v50: selector «Tasa:» al lateral con sello de frescura SIEMPRE, teclado full-width y cursor vivo; v44.1/v50: compartir como imagen en estándares chat 1:1 · historia 9:16 (`shareFormatSpec`) |
| Lista | `lista_screen` (+checkout, item_editor) | v59: tope de gasto SOBRE la lista (barra + porcentaje + aviso configurable default 90 % + POP-UP al sobrepasar); **Cálculo Cashea** SOLO con país Venezuela (v59), vuelto y reparto DENTRO del checkout, foto de ticket, sala en vivo. v39: UN SOLO punto de entrada — captura manual en tarjeta propia, sin alta rápida ni plantillas. v40: el visualizador no muta (la UI lo avisa). v55: héroe PLANO y banner de sala BAJO la zona de captura. v56: «sin tasa» honesto con conteo por divisa. Fase 3: la captura queda QUÉ·CUÁNTO — la tienda vive SOLO en el checkout (multitienda u única), y el editor de ítems ya no la toca |
| Productos | `products_screen` (+product_sheet) | libro de precios, sparklines, metas, CSV⇄, escáner. v23.2: chips de categoría en una línea deslizable |
| Historial | `history_screen` | asientos por compra, filtros, pág. 20, 2 CSV |
| Constancias | `statement_screen` | estado de cuenta exportable · E9/§12: la tarjeta «Tu mes» del Inicio suma paidUSD (el monto pagado real declarado por el usuario — decisión de producto, no el total teórico); el alcance «Últimos 3 meses» es un rango MÓVIL de 3 meses hacia atrás (no trimestre calendario) y el documento muestra el rango exacto inicio–fin |
| Sala | `room_*` + `sala_viva` + `join_screen` + `create_screen` + `connection_overlay` + `pin_emoji` | hub (modos + puertas + cercanas), unirse, crear, sala viva (código+QR+PIN+personas+lista compartida), PIN emojis, QR |
| Ajustes | `settings_*` | UNA pantalla por secciones (v69: 4 GRUPOS), tema, fuentes por módulo; v42: «Tus tasas con nombre» (máx 8) bajo Monedas y tasas; v23.3: altas con chrome+kit Ve (VeField/VeInput/VeSelect, pie VeBtn); v56: el rechazo del alta de tasa propia SE DICE (toast warn, sin guardado silencioso) |
| Más · Cuentas | `more/cuentas_screen` + `cuentas_pago_movil` | v42: en «Más» (ruta `/cuentas`; el deep link `/ajustes/cuentas` redirige). Alta por país (v53: VE · CO · MX · US · **BR**): catálogo con LOGO por banco (`BankBadge`; BR con monogramas), campos por país (CLABE 18 MX, ROUTING ABA 9 US, CPF/CNPJ + Agência BR), teléfono VE formateado en vivo |
| Más · Respaldo | `more/respaldo_screen` | v69 (orden del dueño): módulo PROPIO (ruta `/respaldo`) — JSON replace/merge + automático semanal con retención 4, Zona de peligro |
| Más · Actualizaciones | `actualizaciones_screen` | v70: actualización desde la pre-release rodante «dev-latest» (versión real del `dev-version.json`; tags «v*» de respaldo) — descarga in-app cancelable (v71) e instalación nativa con el permiso concedido UNA vez |
| Escáner | `scanner_screen` | continuo + linterna + fallback manual + debounce; Productos/Lista consumen |
| Tickets | `tickets_screen` | foto de ticket 1024px ≤12MB, zoom 1–8× |

v23.3 · Chrome de hojas UNIFICADO: las hojas usan `showVeSheet`/
`showVeHalfSheet` — radio 20 (v25), asa, cabecera 48 + ✕, pie con VeBtn.
Targets táctiles: botones sueltos 44 (visual 32), steppers de fila 36.

### §10 · Persistencia y respaldo

Hive 3 cajas JSON; `migrate` + merge tolerante; respaldo JSON replace/merge
manual + **automático semanal con retención 4** (WorkManager). Round-trip de
respaldos viejos garantizado (tests). v23: customRates y accounts fusionan
por id (unión, empate=local) — distinto del criterio local-only de
manualRates. v23.3: el modo REPLACE también restaura customRates y accounts
del respaldo (conteos en el toast de fusión — v56: honestos también en el
borde del tope); `detached` hace flush final de las 3 cajas.

### §11 · Escáner y códigos

Escáner real continuo (cámara) con linterna, fallback manual y debounce;
código de barras abre ficha de producto o alta con código prellenado, o
agrega a la lista con precio vigente. QR de sala: §6.

### §12 · Nativo Android

- **§12.1 — Shortcuts:** retirados en la Fase 4 (el plugin quick_actions
  y sus 4 atajos del launcher salieron con la poda de satélites; la PWA
  conserva los suyos en `web/manifest.json`). El intent `valorave://sala`
  del deep link SIGUE (canal `valorave/deeplink`).
- **§12.2 — AppWidgets:** familia de UNO — «Dólar BCV» con secundaria USDT
  (`BcvWidgetProvider`; Paralelo y Brecha retirados en v50 por orden del
  dueño), refresco desde `widget_service.dart`.
- v59: la biometría se retiró POR COMPLETO (ver §2 y §9).
- Canal deep link `valorave/deeplink` en `MainActivity.kt`.

### §13 · Exportación y compartir

Todo módulo exporta por el componente unificado `export_sheet.dart`
(ExportSpec: formato → compartir|guardar): CSV de compras, CSV de
movimientos, constancias, PNG del conversor y del cobro en los estándares de
compartir (chat 1:1 · historia 9:16 — v50) más la tarjeta CUENTA+DATOS con
QR, JSON de respaldo. Foto 1024px comprimida ≤12MB; print nativo.

### §14 · Matriz de paridad

La matriz viva con evidencia archivo/test por ítem se registraba en los
archivos de paridad retirados en la consolidación documental (18 ítems +
desviaciones conscientes D1–D5; scorecard histórico por fase, recuperable
del historial git). Regla: cerrar un ítem de §14 exige evidencia (archivo o
test), no declaración.

---

**Cómo evoluciona este archivo:** con orden del dueño o con desviaciones
conscientes documentadas en `PROGRESS.md` y aceptadas por él.
