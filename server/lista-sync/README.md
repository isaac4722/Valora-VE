# lista-sync · relay de la Sala en vivo (ValoraVE)

Mini servicio **Socket.io** del transporte «Servidor» de la Sala en vivo
(docs/DOCUMENTACION.md §4.10/§6). **v40: RELAY PURO sin estado** — el protocolo
(lista, roles, presencia, continuidad) lo corre el ANFITRIÓN en su
teléfono, igual que en los otros tres transportes; este proceso solo
agrupa sockets por sala y reenvía eventos. Sin persistencia, sin
cuentas: sala vacía → GC inmediato.

## Ejecutar

```bash
bun install && bun run start        # Bun (recomendado)
npm install && npm run start:node   # Node ≥ 23.6 (ejecuta TS nativo)
npm run smoke                       # smoke del contrato (handshake, estrella,
                                    # suplantación, relevo — cifra libre de
                                    # versiones para que no quede vieja)
PORT=3030 bun run index.ts          # puerto fijo 3030 por defecto
```

## Contrato (v40 · espejo de `lib/room/room_transport.dart`)

- `path: '/'` — NO cambiar (lo usa el proxy/gateway).
- Sala: claveada por su **identidad pública** (`roomId`, la del QR) e
  indexada además por la **huella del código** (`codeHash` = SHA-256 del
  código de 8). El código y el PIN **nunca** viajan al relay: dentro del
  protocolo viajan como HMAC, extremo a extremo.
- Código de sala: 8 caracteres alfanuméricos `A-Z` · `0-9` (v39). La
  única verdad del formato es `RoomProtocol.isValidCode`, EN EL
  TELÉFONO — este relay es sin estado y JAMÁS ve el código: solo su
  huella `codeHash` (SHA-256 en mayúsculas) llega por el cable (v62:
  el doc ya no declara una validación de alfabeto que el relay no
  tiene ni puede tener).
- Límites: 11 sockets por sala (anfitrión + 10 invitados, red de
  seguridad — la autoridad del cupo es el anfitrión) · 16 KB por payload.
- Cliente → servidor:
  - anfitrión: `create_room {name, room: roomId, codeHash}` →
    ack `{ok, id}` (o `{ok: false, reason: 'exists'}` si esa sala ya
    está viva: nunca se pisa);
  - invitado: `join_room {name, room: roomId}` (QR/deep link) o
    `join_room {name, codeHash}` (código a mano) → ack `{ok, id}` o
    `{ok: false, reason}` con `not_found` · `room_full` · `too_large` ·
    `bad_room`;
  - cualquiera: `room_event {type, ...payload}` → el relay lo reenvía a
    LOS DEMÁS de la sala añadiendo `from: socketId` (sin eco al emisor);
  - cualquiera: `room_event_to {to, type, ...payload}` → 1:1 al socket
    `to`, solo si ambos viven en la misma sala;
  - `leave_room` → sale de la sala.
- Servidor → cliente: `room_event {type, ...payload, from}` — el resto
  del protocolo (hello/welcome, items, miembros, roles, pulsos,
  traspaso/relevo) viaja DENTRO de estos eventos y es asunto de los
  teléfonos.

La app Flutter se conecta con `socket_io_client` usando la URL que el
usuario configura en el hub de Sala — tarjeta MODO DE CONEXIÓN, transporte
«Servidor» (v72 GF-C21: la ruta decía «Ajustes», el campo vive en el hub
desde v52). El protocolo es
idéntico en los **dos** transportes de la app (Servidor · Cerca — Fase 4:
WiFi local y Bluetooth se retiraron): solo cambia cómo viajan los bytes.

> Historial: hasta v39 este servidor era stateful (ítems y presencia
> vivían aquí, diseño v13.3). La app de relay (v19+) y el servidor
> hablaban dialectos distintos: el join moría en el `hello`. v40 unifica
> — un solo protocolo, el del teléfono del anfitrión.
