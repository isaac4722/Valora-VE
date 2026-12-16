# HALLAZGOS v54 — Goldfish diario: la atribución honesta, el tope que por fin existe y el pulido AA

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-16 · **Versión de
entrada:** 1.18.0-beta+77 (visible 54, estado `ec9b9f5`, CI/Build
verdes). **Salida:** 1.18.0-beta+78 (visible 55). **Alcance:** ronda
EGM diaria (cron 12:00, Job 564512). Tres auditorías Goldfish de
contexto fresco y read-only en paralelo (código/lógica · GUI y
accesibilidad · drift documental, dependencias y permisos) sobre el
cierre v53 — 24 hallazgos, 22 aplicados, 2 de entorno/proceso. EG:
analyze 0 · 523/523 · gate visual VLM LIMPIO (goldens regenerados y
auditados) · quality_gate VERDE.

---

## A · Código y lógica (8 hallazgos)

### GF-A1 · P1 — en sala, marcar un ítem decía «marcó Yo» a cualquier par
**Evidencia:** `lista_screen.dart` (fila del carrito) pasaba
`checkedBy: 'Yo'` fijo en `onChecked`; la Sala Viva ya atribuía
`room.myName`. Los invitados veían «marcó Yo» de cualquier compañero.
**Fix:** `room.connected ? room.myName : 'Yo'`. **Test:** v54.

### GF-A2 · P1 — el Cálculo Cashea moría entero sin tasa de la divisa de cálculo
**Evidencia:** con la tasa muerta, `totalInCalc = 0.0` →
`cacheaQuote(total: 0)` → `null` → la hoja decía «Agrega productos a la
lista para simular una compra» con el carrito LLENO. El fallback USD
(`hasCalc:false`) ya existía más abajo — el `quote == null` lo cortaba.
**Fix:** `quoteBasis` (totalInCalc si > 0, si no totalUsd); el aviso de
carrito vacío solo cabe con `totalUsd <= 0`. **Test:** v54.

### GF-A3 · P1 — el checkout pintaba «0,00 USD» decorativo y guardaba en silencio
**Evidencia:** ítem cuya divisa no tiene tasa entraba con `priceUSD 0`
(`u > 0 ? … : 0`) y el desglose imprimía «0,00 USD» — viola §1.2
(nada de número decorativo); el asiento se persistía con el total
sub-contado sin aviso alguno.
**Fix:** fila «sin tasa» (helper `_hasRate`) + aviso honesto «Sin tasa
viva para COP: N ítems no suman al total en USD. Se guardan con su
precio y moneda originales» (lo que `buildPurchase` ya hacía de verdad).
**Test:** v54.

### GF-A4 · P2 — «Cerrar sala» del anfitrión sin co-propietario no cerraba nada
**Evidencia:** `_confirmLeave` llamaba `leave()` SIEMPRE — y `leave()`
nunca difunde `room_closed`. El diálogo ya decía «¿Cerrar tu sala?» y
los invitados descubrían el cierre por caída de socket («Se perdió al
anfitrión»). `closeRoom()` no tenía NI UN caller en la UI.
**Fix:** anfitrión sin co-prop → `closeRoom()`; con co-prop o invitado →
`leave()`. Goldfish final: guard `ctrl.connected` (closeRoom es no-op
silencioso con el enlace caído — el fallback leave() limpia igual).

### GF-A5 · P2 — el tope de 120 ítems era letra muerta
**Evidencia:** `'list_full' => 'La sala llegó a 120 ítems'` en el
transport era inalcanzable: ni `item_add` ni `list_replace` imponían el
tope heredado del servidor v13.3 — una lista podía inflarse sin techo
(solo el límite de 16 KB por mensaje la acotaba).
**Fix:** `kRoomListCap = 120` — el anfitrión lo impone ANTES de aplicar
y de retransmitir (item_add con `cart.length >= cap` · list_replace con
`items.length > cap` → `room_error {'reason':'list_full'}`). El
list_replace del PROPIO anfitrión (respaldo/traspaso) no pasa por el
guard — es la autoridad. **Test:** v54 (120 lleno, replace de 121
rechazado, ítem entra con hueco libre).

### GF-A6 · P2 — «Salas cercanas» por BT ofrecía audífonos y carros como salas
**Evidencia:** `bt_hub.dart` listaba TODO dispositivo emparejado como
sala pública (`'pub': true`) con la MAC como «anfitrión» — el discovery
BT no lleva metadata de la app y el dial solo fallaba tras el `hello`.
**Fix:** la fila dice la verdad: «Dispositivo emparejado · <nombre>» /
«Dispositivo emparejado (no sala)».

### GF-A7 · P2 — Servidor sin URL: la cortina esperaba 8-12 s sobre un ServerLink('')
**Evidencia:** `create`/`join` en modo servidor sin `serverAddress`
armaban `ServerLink(serverUrl: '')` y el usuario esperaba la cortina
hasta «Sin respuesta del servidor» (o error técnico crudo).
**Fix:** guard temprano con la MISMA frase honesta de `probeServer()`
(«Pega la URL de tu servidor (host:puerto)»); el ServerLink del relay
SOLO lee prefs — no hay destino que salvar. **Test:** v54 (guard en
create y join + caso negativo con URL puesta).

### GF-A8 · P2 — la invitación del deep link no expiraba
**Evidencia:** `salaInviteRequest` retenía el QR para siempre — un
enlace visto horas antes llenaba el formulario de «Unirme» como contexto
fantasma de una sala que ya murió (el `initState` de RoomScreen ya
corrió y nadie re-escucha).
**Fix:** `SalaInviteRequest(invite, at)` con `expired` a 2 minutos;
`_consume` limpia incluso expiradas y room_screen solo navega con
invitaciones vivas. **Test:** v54 (unidad de `expired`).

## B · GUI y accesibilidad (10 hallazgos)

### GF-B1 · P1 — la cuenta brasileña encabezaba como «VENEZUELA» con bandera VE
**Evidencia:** `_CountryHeader` no tenía caso `'BR'` (el loop de
secciones sí lo incluía desde v53 D-4) — el switch caía al default.
**Fix:** `'BR' => br.png` + «Brasil» (el modelo ya traía los getters).
**Test:** v54.

### GF-B2 · P2 — la piel v53 del banner quedó A MEDIAS
El banner del HUB conservaba radio 18 y el borde `foreground @ 20 %`
(~1.35:1) sobrevivía en la rama VIVA del banner de Lista. **Fix:**
`border` al 100 % + radio 16 en ambos (§8: borde SIEMPRE pleno).

### GF-B3 · P2 — VeKeypad: doc mentiroso (h 56 vs 50 real) y dígito que no escalaba
La cifra fija 30 con caja fija 50 partía el dígito a textScale ≥1,5
(a11y 1.4.4). **Fix:** `keyH = textScaler.scale(50).clamp(50, 90)` +
comentarios honestos (el 50 viene de v36; B-4 v53 arregló VeInput y este
se escapó).

### GF-B4 · P2 — la pista del PIN perdía el dato
«Marca el PIN de emojis (faltan)» sin cantidad. **Fix:** «(llevas N ·
son 3 o 4)» / «(son 3 o 4)». **Test:** v54.

### GF-B5 · P2 — la cortina no era modal para TalkBack
Sin `Semantics(container/scopesRoute/explicitChildNodes)` el lector
paseaba el formulario oculto; los cambios de paso y el error no se
anunciaban. **Fix:** scope propio + `liveRegion` en el título y la caja
de error (el `Positioned.fill` raíz del fix v53 intacto).

### GF-B6 · P2 — bordes de celdas bajo el 3:1 del 1.4.11
«completa» al 55 % (~2.2:1) y «llena» al 35 % (~2.2:1). **Fix:** tinta
PLENA (`ink.pos` / `foreground`) — mismo patrón de la celda activa
(VIS-5).

### GF-B7 · P2 — el lado ACTIVO del Conversor se distinguía por un borde al 28 %
~1.6:1 claro / ~2.2:1 oscuro, único indicador de estado. **Fix:** anillo
primario pleno.

### GF-B8 · P2 — el teléfono VE expulsaba el cursor al final en cada tecla
**Fix:** offset lógico por conteo de dígitos antes del cursor (patrón
MoneyField): corregir un dígito del prefijo ya no saca del punto de
edición.

### GF-B9 · P2 — dos fontSize 15 fuera del canon (11/13.5/17/30)
La pregunta del tope («¿Cuánto puedes gastar este mes?») → 17; la cifra
de tile de Cashea → 13.5 con tabularFigures.

### GF-B10 · P2 — el rótulo flotante de «NOMBRE DE LA SALA» era un EJEMPLO
**Fix:** `label: 'Nombre de la sala'` + `placeholder: 'Compra del
sábado'` (el flotante de Material persiste y se leía como nombre del
campo).

## C · Drift documental, dependencias y permisos (6 hallazgos)

### GF-C1 · P2 — MVP-CRUD §9 seguía en «VE·CO·MX·US» (la v53 metió BRASIL y no lo tocó)
Violaba su propia regla de cierre («cambio visible ⇒ § actualizada en el
mismo commit»). **Fix:** ambas filas a «VE · CO · MX · US · BR» + nota
CPF/CNPJ/Agência + teléfono VE en vivo.

### GF-C2 · P2 — README: «58 bancos» cuando el catálogo suma 68
27 VE + 12 CO + 9 MX + 10 US + 10 BR = 68; los 10 de BR son monogramas
de color de marca, no logos Wikimedia. **Fix:** «68 bancos» + matiz.

### GF-C3 · P2 — GUIA_DE_LA_APP desactualizada dos rondas
Cabecera «ronda v51» · §3 sin BR · §4 sin CPF/CNPJ/Agência · §8 «480
tests» (suite real 515) · typos «la puerta de la banner» y «Vía odo]».
**Fix:** pasada única al estándar v54.

### GF-C4 · P2 — `main` sin fast-forward al cierre (política CONF-6 de HALLAZGOS_v41)
**Evidencia:** `main` (aa84ada) NO es ancestro de la rama de trabajo —
divergieron en `4d8ec24` (era v1.0.3-beta): el fast-forward que pide la
política es IMPOSIBLE sin reescribir historia (force-push) o sin un
merge. Los workflows también disparan sobre `main` → el verde de la
rama principal certifica código viejo (aa84ada) hasta que el dueño
decida.
**Resolución v54:** ESCALADO AL DUEÑO (ver Escalados) — no se fuerza
nada sin orden expresa; el repo queda tal cual y la excepción queda
documentada aquí.

### GF-C5 · P3 — HALLAZGOS_v53 prometía «cada hallazgo con test»
6 P2 de pulido quedaron sin test dedicado. **Fix:** cabecera matizada
(fix + gate para todos; tests para los citados) + nota de que la
numeración GF de v54 es OTRO espacio.

### GF-C6 · P3 — higiene del ENTORNO (no del repo)
El clone local incrustaba la credencial en la URL de origin (patrón
token-in-URL del contrato del cron). El REPO está limpio: 0 hits de
patrones de secretos en archivos tracked, `.gitignore` cubre
`.env/.secrets/keystores`, sin keystore commiteado. Registrado como nota
de proceso; sin cambio en el repo.

## D · Verificado limpio (sin cambios)

- **RoomController:** los 8 timers cancelados en leave/dispose, guardián
  v52 + guards COD-18/v47, outbox sellado, emit anti-ConcurrentModification
  — intactos. Los fixes v53 (cortina, lastScanError, pasos por rol, sello
  Sincronizado) verificados EN CÓDIGO.
- **Motor de tasas:** plan() manual→directa→EUR→USD con anti-ciclo;
  mergeSseSources; memo 30 s — intactos.
- **Store/persistencia:** hydrate blindado, kMaxAccounts=4/kMaxCustomRates=8,
  merge/replace v23.3 — intactos.
- **Permisos y workflows:** 15 permisos del manifest cada uno con uso real;
  pin Flutter 3.47.5; 4 APK + ZIP con verificación dura; skills 67 ≡
  skills-lock.json; assets 59 logos ≡ referencias — sin drift.
- **Dependencias:** 41 direct + 4 dev, TODAS con import real; sin
  dependencias nuevas (orden del dueño respetado).
- **Terminología del dueño:** «escuchar»/«escanear» y cero «Paralelo» en
  strings de UI.

## E · Escalados

- **ESC-7 (nuevo · GF-C4):** la política CONF-6 («fast-forward de main
  al cierre de cada versión») es INEJECUTABLE desde hace rondas —
  `main` (aa84ada, v1.0.3-beta) divergió de la rama de trabajo en
  `4d8ec24` y ya no es ancestro. Requiere ORDEN DEL DUEÑO: (a)
  force-push de main a la punta de paridad (reescribe la punta de
  main) o (b) merge de paridad → main (historia con merge) o (c)
  retirar la política y documentar main como rama congelada. Mientras
  tanto, CI/Build siguen también sobre main certificando código viejo.
- **ESC-4 / ESC-5 / ESC-6 y csv 7/8:** siguen en pie (decisión del dueño).
- **Tofu de emojis en goldens:** el entorno de tests no carga fuente de
  emojis — el pad del PIN pinta ▯ en las capturas del gate visual. En
  dispositivo real renderiza por la fuente del sistema. Nota de
  herramienta, no defecto del producto.
