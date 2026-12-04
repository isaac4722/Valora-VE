# Protocolo y modelo de amenaza de la Sala en vivo

Versión del protocolo: v36 (F12). Tres modos P2P sin internet (Cerca, WiFi
local, Bluetooth) y un cuarto modo con el servidor socket.io del propio
usuario. La seguridad del **código** es la misma en todos.

## 1. Tres piezas distintas

| Pieza | Qué es | Dónde viaja |
|---|---|---|
| `roomId` | Identidad **pública** de la sala (6 caracteres). Sirve para elegirla en el escaneo y para el QR. | QR, anuncio P2P, lista de salas cercanas. |
| `roomCode` | Credencial **secreta** de la sala (6 caracteres). La escribe el invitado a mano. | Solo en el handshake `hello`, en memoria. Nunca en QR, anuncio, outbox, `welcome`, UI ni logs. |
| PIN | Segundo factor opcional (4 emojis). Lo fija el anfitrión. | Solo en `hello`; el anfitrión lo valida. |

`roomId` y `roomCode` se generan por separado. Un atacante que vea el QR o
el anuncio obtiene la identidad de la sala, **no** la credencial.

## 2. QR

```
valorave://sala?r=ROOMID&n=NOMBRE&h=ANFITRION&m=MODO&p=0|1
```

`r` = roomId, `n` = nombre, `h` = anfitrión, `m` = modo, `p` = 1 si pide
PIN. El QR **no** lleva el código. Al escanearlo se abre la hoja de unirse
con el campo de código **vacío**. El formato anterior `?c=CODE` se reconoce
como `legacy` y el código se ignora.

## 3. Anuncio P2P

```
VALORAVE2|{"r":"ROOMID","n":"NOMBRE","h":"ANFITRION","pub":1,"port":48130}
```

El anuncio solo lleva identidad y metadatos. El código nunca se difunde por
broadcast, UDP, BLE ni Nearby. El descubrimiento lista `roomId`, nombre y
anfitrión; al tocar una sala se abre la hoja con el código vacío.

## 4. Handshake

1. El invitado escribe `roomCode` (y el PIN si la sala lo pide).
2. Envía `hello {proof, name}`, donde `proof = HMAC-SHA256(code|pin, roomId)`.
   Si no conoce el `roomId` (unión manual por código), usa el fallback
   `hello {code, name, pin}`.
3. El anfitrión recalcula la prueba con sus secretos y valida cupo/estado.
4. Si falla, responde `room_error {reason: not_found | bad_pin | full}`.
5. Si pasa, responde `welcome {roomName, you, yourRole, members, items}`.
   El `welcome` **no** devuelve el código.
6. En el modo Servidor, el `join` usa `roomId` como clave de sala; el relay
   ve la identidad pública y la prueba HMAC, no el código ni el PIN.

## 5. Qué NO hace la app

- No autocompleta el código desde el QR, el anuncio ni una sala avistada.
- No muestra el código en la lista de salas cercanas.
- No guarda el código en el outbox, en `welcome`, en prefs ni en logs.
- No usa el código como identidad pública ni como clave de difusión.
- No envía el código por el relay del servidor: el `join` usa `roomId` y el
  `hello` lleva solo la prueba HMAC. El fallback con `code` queda únicamente
  para uniones manuales sin `roomId` (el relay sigue viendo el código en ese
  caso).

## 6. Modelo de amenaza mínimo

| Amenaza | Mitigación | Residual |
|---|---|---|
| QR sustituido | El QR solo da identidad; el invitado debe escribir el código. | Quien conozca el código puede entrar. |
| Shoulder surfing | El código se escribe a mano; no se muestra en la lista ni en el QR. | El anfitrión ve su propio código en la pantalla de la sala. |
| Captura del anuncio | El anuncio no lleva el código. | El `roomId` es público por diseño. |
| Relay malicioso (Servidor) | El `join` usa `roomId` y el `hello` viaja como HMAC-SHA256(code|pin, roomId); el relay no ve el código ni el PIN. | Las uniones manuales por código (sin roomId) siguen exponiendo el código al relay. Para máxima confidencialidad usa Cerca/WiFi/Bluetooth. |
| BT emparejado | El emparejamiento es del sistema; la app no automatiza la conexión. | El usuario confirma el emparejamiento. |

## 7. Pruebas de aceptación

1. Crear sala con código y PIN; escanear el QR con otra cámara: el campo de
   código abre **vacío**.
2. Código incorrecto: `room_error bad_code`; no entra.
3. Código correcto sin PIN: `bad_pin`; con PIN: `welcome`.
4. El QR no contiene el código (solo `r`, `n`, `h`, `m`, `p`).
5. QR antiguo `?c=...`: se marca legacy y el código se pide a mano.
6. La lista de salas cercanas muestra nombre y anfitrión, nunca el código.
7. El outbox y el `welcome` no contienen el código.
8. Un `hello` con prueba HMAC incorrecta recibe `not_found`; con la prueba
   correcta recibe `welcome` aunque el código nunca haya viajado.
