# HALLAZGOS v52 — Ronda del dueño: la sala vuelve a funcionar + prototipo visual + jerarquización de Lista

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-16 · **Versión de
entrada:** 1.18.0-beta+75 (visible 52, estado `d6d5a4b`, CI/Build
verdes). **Salida:** 1.18.0-beta+76 (visible 53). **Alcance:** encargo
del dueño en cinco frentes — (1) «las salas dejaron de funcionar» (guía
del dueño: «revisa cómo funcionaba antes… alrededor de la 21»), (2) el
QR solo llena, (3) jerarquización de Lista con tres prototipos y pase
por skin de diseño + accesibilidad, (4) rebranding del total y (5)
replicar el prototipo visual «Sala en vivo» sobre las pantallas de la
sala. EG: gate visual con VLM LIMPIO (capturas nuevas
`vg_movil_sala`, `vg_movil_sala_unirse`, `vg_movil_sala_crear` +
`sala_viva` regenerada + `lista`/`lista_dark` con el héroe nuevo).

---

## A · El bug del dueño: la sala que no conectaba (raíz v19, guía v21)

### GF-A1 · P0 — La unión MANUAL por código JAMÁS tocaba al anfitrión en Cerca y WiFi (desde la reescritura P2P v19)
**Síntoma del dueño:** «Creo una sala correctamente… al intentar
conectarme desde otro dispositivo usando el mismo modo e introduciendo
el código, no logra conectarse. Se queda cargando… y luego muestra un
error indicando que no encuentra la sala». **Guía del dueño:**
«revisa cómo funcionaba antes para entender por qué ahora falla»
(un rediseño total desde cero «alrededor de la 21» — la reescritura
fue la v19.0, `12fbbdb`, «P2P desde 0»).
**Evidencia (pre-fix):** la v19 separó identidad pública (`roomId`,
v36/F12) de credencial (el código, §6) y los dial solo casaban por
identidad. (1) `lib/services/nearby_hub.dart` `dial()` →
`onEndpointFound` decidía por `byRoomId = meta['r'] == _roomId` — con
unión manual `_roomId` es `''` y NINGÚN anuncio casa: el invitado
DESCUBRÍA al anfitrión cada 2 s sin tocarlo, 25 s de «Buscando…» y
«No se encontró esa sala». (2) `lib/services/lan_hub_vm.dart`:
`_pumpUdp` solo conectaba con `ad['r'] == _roomId` (nunca con `''`) y
`_startProbes` sondaba `WHO|` + roomId vacío (que ninguna sala casa;
el WHO simple — que responden las públicas — nunca salía en manual).
El protocolo ya soportaba el caso: el `hello` con `code` en claro
existe desde v19 y el anfitrión ya validaba
(`room_controller.dart` `_hostOnHello`). Solo faltaba dejarlo llegar
a la puerta.
**Fix (V1):** `NearbyHubImpl.dialMatches` (pura, testeada) — unión
manual (sin roomId ni endpointId) acepta CUALQUIER sala de la app;
el anfitrión decide (welcome · not_found). **Fix (V2):**
`LanHubImpl.adIsGuestCandidate` — el manual conecta a cualquier
anuncio PÚBLICO (las privadas LAN siguen solo-por-identidad, §6) +
`whoProbeFor` — el manual sondaea con el WHO simple. **Tests:** 3 de
pureza + punta a punta del hub LAN con `ServerSocket` REAL: el
invitado CONECTA por TCP al anfitrión (antes: escuchaba sin tocarlo);
la privada no es candidata.

### GF-A2 · P0 — «La sala queda cargando indefinidamente… no se recupera a menos que se salga o cierre la sala»
**Síntoma del dueño:** el fallo de conexión «afecta de manera
indirecta o por operación a la sala ya creada… sigue cargando sin
recuperarse». **Causa clase:** cualquier `await` del transporte que
se cuelgue (plugin mudo, radio a medias) deja `_status == connecting`
para siempre — el estado vive en el provider y SOBREVIVE a salir y
volver a entrar de las pantallas.
**Fix (V3 — guardián del «conectando»):** `RoomController` arma
`_connectGuard` al pasar a connecting (`_dialTimeout() + 30 s`); si
vence y TODAVÍA se está conectando, corta con `leave()` + error
honesto («La conexión tardó demasiado y se canceló…»). El connecting
JAMÁS es eterno — anfitrión o invitado. Complementos: `_teardown`
acota el `disconnect()` a 3 s (un hang ya no congela el leave) y el
`disconnect` de Nearby lleva cada stop en SU try. **Tests:** el
enlace MUDO (dial que jamás responde) se corta solo y la sala vuelve
a estar disponible; el welcome a tiempo NO dispara al guardián.

### B-1 · P1 — El QR escaneado abría una HOJA extra y el flujo «entraba complicado»
**Síntoma del dueño:** «el escaneo de QR debería limitarse a
introducir el código en el campo correspondiente para facilitar el
proceso de forma sencilla, sin que entre automáticamente a la sala ni
complique el flujo». **Pre-fix:** `_UnirsePanel._scanQr` abría
`showJoinSheet` (una hoja con nombre+código duplicando el panel) y el
deep link externo hacia lo mismo desde `RoomScreen.initState`.
**Fix:** la pantalla de UNIRSE (nueva, del prototipo) consume el
QR/deep link y SOLO LLENA el contexto (`join-invite-context`:
«Sala «X» de Y · vía modo», con su X para quitarlo); el código de 8
se escribe a mano y «Unirme» conecta. **Test:** al llegar la
invitación el contexto se llena, el botón vive APAGADO sin código y
nadie entra solo.

## B · Lista: jerarquización, rebranding del total y etiquetas

### B-2 · P1 — «El cálculo de lista debería estar SOBRE la tarjeta del total» (tres prototipos, orden del dueño)
**Encargo:** dos variables explícitas (tarjeta total y selector
«unidos» vs «separados») + una tercera libre, «pasadas por la skin de
diseño y después por las reglas de accesibilidad». **Prototipos:**
V1 «unidos» (el cálculo ARRIBA del total DENTRO de la misma tarjeta),
V2 «separados» (dos tarjetas apiladas), V3 «cabecera fusionada»
(selectores en la fila del rótulo). **Decisión:** V1 — se lee
causa→efecto («en qué sumas · con qué tasa → total»), un solo
contenedor alineado con el resto y cero ruido nuevo; V2 duplicaba
contenedores en el tope (la «desocupación» que molestaba) y V3 a
390 px truncaba la frescura del sello de tasa. Accesibilidad:
lectura top→bottom (base antes que resultado), los selectores
conservan su Semantics de botón y golpe 44. **Test:** «La lista se
suma en» y «Dólar BCV» viven ENCIMA de «TOTAL DE LA COMPRA».

### B-3 · P1 — «No se entiende en qué moneda está la suma» + la tarjeta total NO era igual de ancha
**Evidencia (medida en píxeles sobre el golden):** la tarjeta del
total abarcaba x=30→359 contra x=16→373 del contenedor de captura —
el padding por defecto de `ReadWindow` (14 px por lado, v29) la
metía 28 px hacia adentro desde siempre. **Fix:** `padding:
EdgeInsets.zero` (mismo ancho que «Agregar producto») + la
denominación VIAJA con la cifra: marcador 17 w800 pegado al número
(«219,06 Bs»), el rótulo de arriba ya no repite la divisa (una sola
ancla) y la referencia USD es TEXTUAL («≈ 6,00 USD» — el banderín de
14 px era ruido, hallazgo del gate VLM). **Tests:** ancho héroe ==
ancho contenedor de captura; «Bs» junto a la cifra; USD textual.

### B-4 · P2 — Los inputs de «Agregar producto» quedaban MUDOS al teclear
**Encargo del dueño:** «después de tipear no existe una forma clara a
qué se refiere… incluir una forma de que se coloque sobre el texto».
**Fix:** `VeInput.label` — etiqueta Material FLOTANTE sobre el
subrayado: reposo hace de hint; al escribir SUBE a un rótulo 11 AA
(≥4.5:1) y NUNCA se va. La captura usa labels (Producto · Cant. ·
Precio · Tienda). **Hallazgos del gate durante el ajuste:** con
`isCollapsed` el rótulo se SUPERPONÍA al texto (medido: solapamiento
real); la corrección terminó en campo 56 px `isDense` alineado al
fondo (el subrayado al ras con la píldora de moneda de 44 — Center
lo flotaba 3 px). Sin label queda el 36 px histórico: ninguna pantalla
cambia. **Tests:** la etiqueta SOBREVIVE al teclear; 56 con label /
36 sin label.

## C · El prototipo visual del dueño sobre las pantallas de la sala

### C-1 · P1 — Replicación fiel (hub · unirse · crear · sala viva · overlay)
**Fuente:** `prototipo visual.html` del dueño (hub con modo+acciones+
cercanas; join con nombre+código+vía+QR; create con interruptores+PIN;
room con código grande+personas+lista compartida; overlay de pasos;
escáner). **Implementado:** `room_screen.dart` reescrito como HUB
(banner de sala activa · tarjeta MODO con `VeSegmented` 44 + URL del
servidor · dos PUERTAS → `join_screen.dart`/`create_screen.dart` ·
SALAS CERCANAS con radar pintado a mano, escucha EXPLÍCITA, orden
Nombre A–Z/Vistas primero y búsqueda sin tildes — v39 `_norm`
conservada) + `sala_viva.dart` rehecha con el héroe del anfitrión
(«CÓDIGO DE LA SALA», código GRANDE XXXX-XXXX, chips de meta, PIN a
la vista, QR desplegable con PNG) o del invitado (anfitrión+código),
PERSONAS con gobierno (rangos+expulsión intactos) y LISTA COMPARTIDA
(sello Sincronizado · progreso · renglones · alta rápida que sincroniza)
+ `connection_overlay.dart` (ícono con anillos · pasos espera/activo/
hecho/fallo · caja de error con Reintentar) + `code_cells.dart`
revestida (2 grupos de 4 FLEXIBLES — el 44 fijo desbordaba 17 px,
hallazgo del gate) + `mode_sheet.dart` integrado a join (picker con
retorno). **Decisión del dueño aplicada:** «escanear es para ver cuál
están abiertas en ese modo y no tener todo el tiempo buscando» — la
escucha es EXPLÍCITA (botón Escuchar/Parar; el radar no corre solo).
**Borrados:** `join_sheet.dart` (hoja de unirse), paneles ÚNETE/CREA
inline y «CÓMO SE CONECTAN» del lobby v39. **Router:** `/sala/unirse`
y `/sala/crear` (subrutas de `/sala`, misma transición vePage).

### C-2 · P2 — El banner de sala activa encabeza la Lista (como el prototipo)
`_SalaEntry` (al final, v29 H-37) se retira; el banner del prototipo
(punto que late + «Sala activa · nombre» + «XXXX-XXXX · N
dispositivos» + «Volver») vive ARRIBA de la Lista — el ancla del tour
`TourKeys.listaSala` se conserva. Sin sala: la puerta neutra con la
promesa P2P.

### C-3 · P2 — Higiene de la ronda (hallazgos del propio gate)
(1) El hint del modo se repetía en el hub (tarjeta MODO + cercanas) —
cercanas dice solo «Salas públicas por [modo] — toca “Escuchar”.»
(2) `TextEditingController` creado EN BUILD (URL del servidor en 3
pantallas) — cada rebuild perdía el cursor: ahora con controller
propio en StatefulWidget. (3) El `setPin` durante build de CreateScreen
(modificaba provider mientras el árbol construía — excepción de
riverpod): la generación del PIN vive en el handler. (4) La fila «Vía»
desbordaba 19 px con «WiFi o Hotspot»: los textos ceden con
Flexible+FittedBox. (5) Toda la fila del interruptor de CREAR enciende
el switch (SwitchTile del prototipo — golpe 44 real, no solo el
toggle).

## D · Verificado limpio (sin cambios)

- **Motor de tasas · persistencia · ingesta · contraste · 15 permisos
  · 45 deps con import · skills 67≡lock · drift §2-§14 · secretos 0 ·
  ramas:** revisados sobre el diff — intactos.
- **Gate visual VLM:** 15/15 capturas LIMPIAS (3 nuevas de sala +
  lista/lista_dark con el héroe V1 + sala_viva regenerada). Los tofu
  de emoji en goldens siguen siendo el artefacto documentado (v39:
  sin fuente emoji en el entorno; en Android renderiza la del
  sistema).
- **Regresión v19-v51:** 498/498 (la red de seguridad completa + 18
  nuevos de v52).

## E · Escalados que siguen en pie

- ESC-4/ESC-5 y csv 7/8 (decisión del dueño, ver HALLAZGOS
  anteriores).
