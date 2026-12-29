# Protocolo y modelo de amenaza de la Sala en vivo

Versión del protocolo: Fase 4 (sobre v41/F12). DOS modos: el P2P sin
internet de **Cerca** (Google Nearby Connections) y el relay socket.io del
propio usuario (`server/lista-sync`, **Servidor**). La seguridad del
**código** es la misma en ambos. (Los transportes WiFi local —UDP+TCP— y
Bluetooth clásico —RFCOMM/SPP— se retiraron en la Fase 4 por orden del
dueño para recortar la superficie de mantenimiento; sus hubs
`lan_hub*.dart` y `bt_hub.dart` dejaron de existir.)

## 1. Tres piezas distintas

| Pieza | Qué es | Dónde viaja |
|---|---|---|
| `roomId` | Identidad **pública** de la sala (8 caracteres A-Z 0-9). Sirve para elegirla en el escaneo y para el QR. | QR, anuncio P2P, lista de salas cercanas. |
| `roomCode` | Credencial **secreta** de la sala (8 caracteres A-Z 0-9, generada con RNG seguro desde v40). La escribe el invitado a mano. | Solo en el handshake `hello` (como HMAC) o, en uniones manuales por Servidor, como su SHA-256 (`codeHash`). Nunca en claro en QR, anuncio, `welcome`, UI ni logs. |
| PIN | Segundo factor opcional (3 o 4 emojis de una paleta fija). Lo fija el anfitrión. | Solo en `hello`; el anfitrión lo valida. |

`roomId` y `roomCode` se generan por separado y NUNCA coinciden (invariant
blindado en `create()` desde v40). Un atacante que vea el QR o el anuncio
obtiene la identidad de la sala, **no** la credencial.

## 2. QR

```
valorave://sala?r=ROOMID&n=NOMBRE&h=ANFITRION&m=MODO&p=0|1
```

`r` = roomId, `n` = nombre, `h` = anfitrión, `m` = modo (`cerca` |
`servidor`), `p` = 1 si pide PIN. El QR **no** lleva el código. Al
escanearlo se abre la hoja de unirse con el campo de código **vacío**. El
formato anterior `?c=CODE` se reconoce como `legacy` y el código se
ignora. QRs antiguos con `m=wifi`/`m=bt` (modos retirados) o con el
parámetro de dirección directa `a=IP:puerto` del WiFi local parsean sin
modo y sin dirección: la pantalla cae al modo ACTIVO (Cerca por defecto) y
el `a=` se ignora sin romper el enlace.

## 3. Anuncio P2P

Cerca (Nearby) anuncia con SU prefijo y SUS claves:

```
Cerca (Nearby):  VALORAVE|{"r":"ROOMID","n":"NOMBRE","p":0|1,"h":"ANFITRION"}
```

El anuncio solo lleva identidad y metadatos. El código nunca se difunde
por broadcast ni BLE. El descubrimiento lista `roomId`, nombre y
anfitrión; al tocar una sala se abre la hoja con el código vacío. En el
modo Servidor no hay anuncio: el relay no lista salas — se entra con el
código de 8 o el QR del anfitrión.

## 4. Handshake

1. El invitado escribe `roomCode` (y el PIN si la sala lo pide).
2. Envía `hello {proof, name}`, donde `proof = HMAC-SHA256(code|pin, roomId)`.
   Si no conoce el `roomId` (unión manual por código) usa el fallback
   `hello {code, name, pin}` — que en el modo Servidor ya no hace falta:
   la sala se resuelve por `codeHash` (§6) y el hello viaja con prueba.
3. El anfitrión recalcula la prueba con sus secretos y valida cupo/estado.
4. Si falla, responde `room_error {reason: not_found | bad_pin | full}`.
5. Si pasa, responde `welcome {roomName, roomId, isPublic, you, yourRole,
   members, items}` (v42/Goldfish M-6: el invitado necesita `roomId` e
   `isPublic` para volver a compartir el QR). El `welcome` **no** devuelve
   el código.
6. En el modo Servidor, `create_room`/`join_room` usan `roomId` como clave
   de sala (el anfitrión registra además el `codeHash` para uniones
   manuales); el relay ve la identidad pública y la prueba HMAC, no el
   código ni el PIN.

## 4bis. Fusión por ítem (LWW por campo)

Los cambios de lista viajan como eventos granulares (`item_add` ·
`item_update` · `item_remove` · `list_replace`) y cada parche de
`item_update` lleva su sello `ts` (ms del autor). La fusión es **por
ítem y por campo** (v61, extendida al salto invitado en v72):

- Cada cliente guarda el máximo `ts` aplicado por `(itemId, campo)`.
- Un parche ajeno con `ts` menor o igual al último aplicado **se descarta**
  — un mensaje retrasado ya no pisa la última escritura, ni en el
  anfitrión ni en el invitado que recibe la retransmisión.
- El autor estampa su escritura propia ANTES de emitirla: su parche viaja
  con `ts` y queda registrado para descartar los atrasados que lleguen
  después.
- `ts <= 0` (clientes sin sello) pasa tal cual: compatibilidad hacia atrás.
- `item_remove` limpia los sellos del ítem: el ítem que nace de nuevo
  empieza con memoria limpia.

Esto es lo que hace que dos teléfonos que editan el MISMO ítem por Cerca
converjan al mismo estado sin perder la escritura más reciente — la
fusión por ítem en Cerca.

## 5. Qué NO hace la app

- No autocompleta el código desde el QR, el anuncio ni una sala avistada.
- No muestra el código en la lista de salas cercanas.
- No guarda el código en `welcome`, en prefs ni en logs.
- No usa el código como identidad pública ni como clave de difusión.
- No envía el código en claro por el relay: el handshake viaja como HMAC y
  las uniones manuales del modo Servidor viajan como `codeHash`
  (SHA-256 del código). El fallback con `code` en claro quedó SOLO para
  uniones manuales P2P sin `roomId`.

## 6. Modelo de amenaza mínimo

| Amenaza | Mitigación | Residual |
|---|---|---|
| QR sustituido | El QR solo da identidad; el invitado debe escribir el código. | Quien conozca el código puede entrar. |
| Shoulder surfing | El código se escribe a mano; no se muestra en la lista ni en el QR. | El anfitrión ve su propio código en la pantalla de la sala. |
| Captura del anuncio | El anuncio no lleva el código. | El `roomId` es público por diseño. |
| Relay malicioso (Servidor) | El `join_room` usa `roomId` (o `codeHash`) y el `hello` viaja como HMAC-SHA256(code\|pin, roomId); el relay no ve el código ni el PIN. | El operador del relay podría atacar el `codeHash` por fuerza bruta (36⁸ claves). Para máxima confidencialidad usa Cerca. |
| Invitado malicioso en la sala (Servidor) | Estrella sobre el relay (v41 · COD-1 + revisión de diff pre-push): solo el TITULAR difunde a todos; un invitado solo le habla al titular, y con el titular VIVO ni siquiera el `host_transfer` se entrega — queda como reclamo EN ESPERA que solo se ejecuta cuando el titular cae (con re-difusión a toda la sala). El anfitrión ignora eventos de gobierno ajenos y no obedece mutaciones de no-miembros. | Quien tenga el `roomId` puede hablarle al anfitrión 1:1 (hello legítimo) y pre-registrar un reclamo que se ejecutará cuando el titular muera — primera llegada gana, el mismo nivel de confianza del relevo de la app. Firmar la identidad del anfitrión queda como evolución futura. |

## 6.5 Continuidad (v39 · blindada en v40)

- El anfitrión emite `room_pulse` cada 10 s; cada invitado vigila: silencio
  > 30 s y siendo el PRIMER co-propietario → **relevo** (la sala no cae con
  su dueño). Solo hay un reclamante: la fila de co-propietarios es
  determinista en todos los teléfonos.
- v41 (COD-2): el relevo por silencio es EXCLUSIVO del modo Servidor —
  donde el relay puede re-enrutar al nuevo anfitrión. Con el titular
  VIVO, el `host_transfer` de un invitado queda como reclamo EN ESPERA:
  se ejecuta cuando el titular cae y se difunde a TODA la sala (el
  anfitrión «congelado» — socket vivo, app muda — también entrega su
  sala al morir el socket). En Cerca la topología es estrella: sin
  anfitrión no hay sala, y el silencio > 30 s cierra con `host_lost`
  honesto — nunca un relevo en solitario que nadie recibiría (los
  `emitTo` de invitado degradan a `emit`).
- El traspaso voluntario (el dueño sale sin cerrar) entrega la sala
  COMPLETA: miembros + ítems + PIN. Desde v40 el relevo también conserva el
  PIN (el candado sobrevive a ambos caminos).
- Con ≥2 co-propietarios, el `host_transfer` reinicia el reloj del
  vigilante: la ventana de red jamás produce un segundo reclamo
  (split-brain) — v40.
- El relay es un transporte sordo: la caída del socket es error honesto
  (sin reconexión automática que dejara la sala zombi) — v40.
- v55 (orden del dueño): el outbox se retiró — sin enlace el evento no
  sale (no hay cola intermedia ni fuga entre salas: sin cola no hay nada
  que drenar ni sellar).

## 7. Pruebas de aceptación

1. Crear sala con código y PIN; escanear el QR con otra cámara: el campo de
   código abre **vacío**.
2. Código incorrecto: `room_error not_found`; no entra.
3. Código correcto sin PIN: `bad_pin`; con PIN: `welcome`.
4. El QR no contiene el código (solo `r`, `n`, `h`, `m`, `p`).
5. QR antiguo `?c=...`: se marca legacy y el código se pide a mano.
6. La lista de salas cercanas muestra nombre y anfitrión, nunca el código.
7. El `welcome` no contiene el código.
8. Un `hello` con prueba HMAC incorrecta recibe `not_found`; con la prueba
   correcta recibe `welcome` aunque el código nunca haya viajado.
9. v40: unión manual por Servidor con `codeHash` entra sin que el código
   viaje al relay; `create_room` sobre una sala viva recibe `exists`.
10. Fase 4: dos invitados que editan el MISMO ítem por Cerca convergen —
   el parche retrasado (ts viejo) se descarta y el nuevo se aplica (LWW
   por ítem y campo, §4bis).
