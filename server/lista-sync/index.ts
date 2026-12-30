/**
 * lista-sync · relay de la «Sala en vivo» de ValoraVE (v40 · RELAY puro)
 * ─────────────────────────────────────────────────────────────────────────
 * Socket.io PURO sobre http, listo para desplegar (Bun o Node).
 *   · Puerto 3030 FIJO (configurable por env PORT para pruebas).
 *   · path '/' — NO cambiar: lo usan el gateway/proxy para forwardear.
 *   · CORS abierto + pingTimeout 60s (sesiones de supermercado con red floja).
 *
 * DISEÑO (v40): RELAY SIN ESTADO. El MISMO protocolo lista-sync que corre
 * en los teléfonos (§4.10: el anfitrión ES la autoridad — valida, asigna
 * roles, retransmite) viaja INTACTO por este servidor: solo agrupa sockets
 * por sala y reenvía `room_event`/`room_event_to`. La versión stateful
 * (ítems y presencia viviendo en el servidor, diseño v13.3) se RETIRÓ:
 * dos protocolos distintos en el mismo repo rompían el contrato de
 * «cuatro transportes, un solo protocolo» y el join moría en el hello.
 *
 * Contrato (espejo exacto de lib/room/room_transport.dart · ServerLink):
 *   · anfitrión → `create_room` {name, room: roomId, codeHash}
 *     → ack {ok, id} · crea la sala socket.io `roomId`.
 *     · roomId: identidad PÚBLICA de la sala (la del QR/anuncio).
 *     · codeHash: SHA-256 del código de 8 — indexa la sala para quien se
 *       une A MANO por código. El código NUNCA viaja al relay (ni el PIN:
 *       viajan como HMAC dentro del protocolo, extremo a extremo).
 *   · invitado → `join_room` {name, room: roomId} (QR/deep link) o
 *     {name, codeHash} (código a mano) → ack {ok, id} · entra al room.
 *   · cualquiera → `room_event` {type, ...payload} → SOLO el ANFITRIÓN de
 *     la sala difunde a los demás (con `from: socketId`); un invitado que
 *     difunde habla ÚNICAMENTE al anfitrión (v41/COD-1: la estrella del
 *     protocolo §4.10 se reconstruye sobre el relay — nadie suplanta al
 *     anfitrión con un mensaje fraguado).
 *   · cualquiera → `room_event_to` {to, type, ...payload} → 1:1 al socket
 *     `to`, SOLO si ambos están en la misma sala; de invitado a invitado
 *     únicamente `host_transfer` (el relevo legítimo — que además entrega
 *     la titularidad del relay al `newHost`).
 *   · `leave_room` → sale (GC inmediato si la sala queda vacía).
 *
 * Todo vive EN MEMORIA: sala vacía → GC inmediato. Sin persistencia, sin
 * cuentas. La credencial dentro de la app es el HMAC código|PIN que el
 * anfitrión recalcula en su teléfono (el relay jamás la ve). C1-b: con
 * la env RELAY_TOKEN configurada, create_room exige además esa API key
 * del PROPIETARIO del servidor (timingSafeEqual); sin la env, el relay
 * queda abierto como siempre — join_room jamás pide la API key (los
 * invitados siguen entrando por roomId/codeHash + HMAC código|PIN).
 */
import { createServer } from 'http'
import { createHash, timingSafeEqual } from 'crypto'
import { Server, type Socket } from 'socket.io'

const PORT = Number(process.env.PORT ?? 3030)

const httpServer = createServer()
const io = new Server(httpServer, {
  // DO NOT change the path, it is used by the proxy/gateway to forward.
  path: '/',
  cors: {
    origin: '*',
    methods: ['GET', 'POST'],
  },
  pingTimeout: 60000,
  pingInterval: 25000,
  // v41 (DEPS-1): la app habla socket.io 2.x (engine.io v3); sin esta
  // bandera el server 4.x rechaza el handshake («Unsupported protocol
  // version») y el modo Servidor jamás conecta. Acepta 2.x y 3/4.x a la vez.
  allowEIO3: true,
})

// ─── Modelo (en memoria): roomId → sockets · codeHash → roomId ────────────

/** Sala = conjunto de socketIds + el índice por huella del código. */
const rooms = new Map<string, Set<string>>()
const byCodeHash = new Map<string, string>()

/** v41 (COD-1): socket ANFITRIÓN de cada sala (quien la creó, o quien la
 * heredó por `host_transfer`). Sobre el relay se reconstruye la estrella
 * del protocolo: solo el titular difunde a todos; los invitados le
 * hablan a él (que valida y reenvía 1:1). */
const creators = new Map<string, string>()

/** Revisión de diff de la ronda v41: reclamo de relevo EN ESPERA — un
 * `host_transfer` de un invitado con el titular VIVO jamás se entrega ni
 * migra (nadie destrona a un anfitrión vivo). Se guarda y se ejecuta
 * cuando el titular cae: la titularidad pasa al newHost y el traspaso se
 * re-difunde a TODA la sala (así el anfitrión «congelado» — socket vivo,
 * app muda — también entrega su sala al morir el socket). */
const pendingClaims = new Map<string, { data: Record<string, unknown>; from: string }>()

function ejecutarRelevoPendiente(roomId: string): void {
  const claim = pendingClaims.get(roomId)
  if (!claim) return
  pendingClaims.delete(roomId)
  const members = rooms.get(roomId)
  const newHost = claim.data.newHost
  if (!members || typeof newHost !== 'string' || !newHost || !members.has(newHost)) {
    return
  }
  creators.set(roomId, newHost)
  log(`relevo en espera ejecutado en ${tag(roomId)} — titularidad → newHost`)
  io.to(roomId).emit('room_event', { ...claim.data, from: claim.from })
}

/** Titular VIVO de la sala, o undefined si murió sin relevo. */
function creatorOf(roomId: string): string | undefined {
  const creator = creators.get(roomId)
  if (!creator) return undefined
  return io.sockets.sockets.has(creator) ? creator : undefined
}

/** Anfitrión + 10 invitados (RoomProtocol.maxMembers): red de seguridad
 * del relay — la autoridad real del cupo es el anfitrión en su teléfono. */
const MAX_MEMBERS = 11

/** Tope de payload 16 KB (§6): el cliente ya lo valida; esto es red de
 * seguridad contra un cliente bugueado o malintencionado. */
const MAX_PAYLOAD = 16 * 1024

/**
 * C1-b (Fase 4): API key opcional ENTRE EL PROPIETARIO Y EL RELAY.
 * Si la variable de entorno RELAY_TOKEN está definida, create_room la
 * EXIGE (comparación en tiempo constante — nada de timing oracles) y
 * rechaza con `unauthorized` si falta o no coincide. Sin la variable el
 * relay queda ABIERTO como siempre (compatibilidad con despliegues
 * existentes). Los INVITADOS no la necesitan jamás: entran por
 * roomId/codeHash y su credencial es el HMAC código|PIN que el anfitrión
 * recalcula en su teléfono — el relay jamás la ve.
 */
const RELAY_TOKEN = process.env.RELAY_TOKEN

/** timingSafeEqual exige buffers de la misma longitud: se comparan los
 * SHA-256 de ambos lados (longitud fija 32 bytes) — sin fuga de longitud
 * ni de tiempo. */
function tokenValido(recibido: unknown): boolean {
  if (!RELAY_TOKEN) return true // relay abierto (sin la env)
  if (typeof recibido !== 'string' || !recibido) return false
  const a = createHash('sha256').update(String(recibido), 'utf8').digest()
  const b = createHash('sha256').update(RELAY_TOKEN, 'utf8').digest()
  return createTimingSafeEqualSafe(a, b)
}

/** Envoltura de crypto.timingSafeEqual que jamás lanza (mismas longitudes
 * garantizadas por el SHA-256 de ambos lados). */
function createTimingSafeEqualSafe(a: Buffer, b: Buffer): boolean {
  return timingSafeEqual(a, b)
}

function sha256Hex(s: string): string {
  return createHash('sha256').update(s.toUpperCase(), 'utf8').digest('hex')
}

function tooLarge(data: unknown): boolean {
  try {
    return Buffer.byteLength(JSON.stringify(data ?? {}), 'utf8') > MAX_PAYLOAD
  } catch {
    return true
  }
}

function log(event: string, extra = ''): void {
  console.log(`[lista-sync] ${event}${extra ? ` · ${extra}` : ''}`)
}

/** roomId corto para logs (la identidad pública no es secreta, pero los
 * logs no necesitan el identificador completo). */
const tag = (roomId: string) => `${roomId.slice(0, 4)}…`

function roomOf(socket: Socket): string | undefined {
  return socket.data.room as string | undefined
}

/** Sale del room (leave_room / disconnect) + GC inmediato si queda vacío. */
function leaveRoom(socket: Socket): void {
  const roomId = roomOf(socket)
  socket.data.room = undefined
  if (!roomId) return
  const members = rooms.get(roomId)
  if (!members) return
  const eraTitular = creators.get(roomId) === socket.id
  members.delete(socket.id)
  socket.leave(roomId)
  if (members.size === 0) {
    rooms.delete(roomId)
    creators.delete(roomId)
    pendingClaims.delete(roomId)
    for (const [hash, rid] of byCodeHash) {
      if (rid === roomId) byCodeHash.delete(hash)
    }
    log(`GC sala ${tag(roomId)} (vacía)`)
    return
  }
  // El titular cayó con sala viva: si hay un reclamo de relevo en
  // espera, SE EJECUTA (revisión de diff de la ronda v41).
  if (eraTitular) ejecutarRelevoPendiente(roomId)
}

/** ack de error normalizado: {ok: false, reason} — el cliente mapea el
 * reason a mensaje humano (RoomProtocol.errorMessage). */
function ackError(ack: unknown, reason: string): void {
  if (typeof ack === 'function') (ack as (r: unknown) => void)({ ok: false, reason })
}

// ─── Ciclo de vida del socket ──────────────────────────────────────────────

io.on('connection', (socket) => {
  log(`connect ${socket.id}`)

  // v71 (GF-A7): red de seguridad contra inundación por socket — el
  // cliente legítimo jamás la dispara (su ritmo es órdenes humanas); el
  // abuso (16 KB × miles/s) ya no llega al anfitrión ni al log. Contador
  // simple por ventana de 1 s: encima de 30 eventos el resto de la
  // ventana se descarta y al 4º evento EXCEDENTE se desconecta el socket
  // (revisión del Goldfish FINAL: `segundosAbuso` cuenta EVENTOS
  // excedentes, no segundos — más conservador que «3 s de abuso» y
  // suficiente: la mitigación primaria es el descarte >30/s).
  let eventosVentana = 0
  let inicioVentana = Date.now()
  let segundosAbuso = 0
  const abuso = (): boolean => {
    const ahora = Date.now()
    if (ahora - inicioVentana > 1000) {
      inicioVentana = ahora
      eventosVentana = 0
      segundosAbuso = 0
    }
    eventosVentana += 1
    if (eventosVentana > 30) {
      segundosAbuso += 1
      if (segundosAbuso > 3) {
        log(`flood de ${socket.id} — desconectado`)
        socket.disconnect(true)
        return true
      }
      return true
    }
    return false
  }

  // ── Anfitrión: crea la sala (identidad pública + huella del código) ──
  // C1-b: con RELAY_TOKEN configurada, SOLO create_room exige la API key
  // (el propietario del servidor crea la sala); join_room nunca la pide.
  socket.on('create_room', (data, ack) => {
    if (tooLarge(data)) return ackError(ack, 'too_large')
    const d = (data ?? {}) as { name?: unknown; room?: unknown; codeHash?: unknown; token?: unknown }
    if (!tokenValido(d.token)) return ackError(ack, 'unauthorized')
    const roomId =
      typeof d.room === 'string' && d.room.trim() ? d.room.trim().toUpperCase() : ''
    if (!roomId) return ackError(ack, 'bad_room')
    // v40: una sala viva JAMÁS se pisa en silencio (el create con roomId
    // colidente reemplazaba miembros/ítems de otra sala activa).
    if (rooms.has(roomId)) return ackError(ack, 'exists')
    const codeHash =
      typeof d.codeHash === 'string' && d.codeHash.trim() ? d.codeHash.trim() : ''
    rooms.set(roomId, new Set([socket.id]))
    creators.set(roomId, socket.id)
    if (codeHash) byCodeHash.set(codeHash, roomId)
    // v71 (GF-A7): el socket que venía de OTRA sala sale BIEN — antes no
    // había leaveRoom en create_room (solo join_room lo tiene): quedaba
    // miembro de ambas y al desconectar el cleanup solo veía la ÚLTIMA
    // (sala huérfana + índice de hash zombi hasta reinicio del proceso).
    leaveRoom(socket)
    socket.data.room = roomId
    socket.join(roomId)
    if (typeof ack === 'function') ack({ ok: true, id: socket.id, room: roomId })
    log(`create_room ${tag(roomId)}`, `«${typeof d.name === 'string' ? d.name : ''}»`)
  })

  // ── Invitado: entra por identidad pública (QR) o por huella del código ──
  // C1-b: los invitados NO necesitan la API key del servidor — entran por
  // roomId/codeHash y su credencial es el HMAC código|PIN que el anfitrión
  // valida en su teléfono (el relay jamás la ve).
  socket.on('join_room', (data, ack) => {
    if (tooLarge(data)) return ackError(ack, 'too_large')
    const d = (data ?? {}) as { room?: unknown; codeHash?: unknown; name?: unknown }
    const byRoom =
      typeof d.room === 'string' && d.room.trim() ? d.room.trim().toUpperCase() : ''
    const byHash =
      typeof d.codeHash === 'string' && d.codeHash.trim()
        ? byCodeHash.get(d.codeHash.trim()) ?? ''
        : ''
    const roomId = byRoom || byHash
    const room = roomId ? rooms.get(roomId) : undefined
    if (!room) return ackError(ack, 'not_found')
    if (!room.has(socket.id) && room.size >= MAX_MEMBERS) {
      return ackError(ack, 'room_full')
    }
    leaveRoom(socket) // si venía de otra sala (no debería, pero cuesta nada)
    room.add(socket.id)
    socket.data.room = roomId
    socket.join(roomId)
    if (typeof ack === 'function') ack({ ok: true, id: socket.id, room: roomId })
    log(`join_room ${tag(roomId)}`, `${room.size} sockets`)
  })

  // ── Relay: SOLO el titular difunde; un invitado habla al titular ──
  // v41 (COD-1): antes cualquier miembro podía difundir a todos — un
  // `room_event` fraguado (`kicked`/`host_transfer`/`role_change`…)
  // vaciaba o secuestraba la sala sin conocer el código ni el PIN.
  socket.on('room_event', (data) => {
    if (abuso()) return // v71 (GF-A7): guardia de inundación
    const roomId = roomOf(socket)
    if (!roomId || tooLarge(data)) return
    const creator = creatorOf(roomId)
    if (creator === socket.id) {
      socket
        .to(roomId)
        .emit('room_event', { ...(data as object), from: socket.id })
    } else if (creator) {
      // Estrella: el evento de un invitado llega SOLO al anfitrión (que
      // valida con las reglas del protocolo y reenvía 1:1 a quien toca).
      io.sockets.sockets
        .get(creator)
        ?.emit('room_event', { ...(data as object), from: socket.id })
    } else {
      log(`room_event sin anfitrión vivo en ${tag(roomId)} — descartado`)
    }
  })

  // ── Relay 1:1: solo dentro de la MISMA sala ──
  // v41 (COD-1): del anfitrión a cualquiera ✓ (protocolo); de invitado a
  // invitado SOLO `host_transfer` (el relevo legítimo). Cualquier otra
  // cosa de invitado a invitado (`kicked`, `members`…) es suplantación:
  // se descarta. Revisión de diff: con el titular VIVO, ni siquiera el
  // `host_transfer` se entrega — queda como reclamo en espera (arriba):
  // sin ventana para destronar a un anfitrión vivo.
  socket.on('room_event_to', (data) => {
    if (abuso()) return // v71 (GF-A7): guardia de inundación
    const roomId = roomOf(socket)
    if (!roomId || tooLarge(data)) return
    const d = (data ?? {}) as { to?: unknown; type?: unknown; newHost?: unknown }
    if (typeof d.to !== 'string' || !d.to) return
    const creator = creatorOf(roomId)
    const senderIsHost = creator === socket.id
    const targetIsHost = creator === d.to
    if (!senderIsHost && !targetIsHost && d.type !== 'host_transfer') {
      log(`room_event_to de invitado a invitado (${String(d.type)}) — descartado`)
      return
    }
    const newHost = typeof d.newHost === 'string' ? d.newHost : ''
    const newHostValido = newHost !== '' && rooms.get(roomId)?.has(newHost) === true
    if (d.type === 'host_transfer' && !senderIsHost) {
      // Relevo de un invitado: solo con el titular MUERTO se entrega y
      // migra directo; con el titular vivo queda en espera (sin entrega).
      if (!newHostValido) return
      if (creator) {
        pendingClaims.set(roomId, { data: data as Record<string, unknown>, from: socket.id })
        log(`relevo en espera en ${tag(roomId)} — el titular sigue vivo`)
        return
      }
      if (creators.get(roomId) !== newHost) {
        creators.set(roomId, newHost)
        pendingClaims.delete(roomId)
        log(`relevo en ${tag(roomId)} — titularidad → newHost`)
      }
    } else if (d.type === 'host_transfer' && senderIsHost && newHostValido) {
      // Traspaso VOLUNTARIO del propio titular: migra directo (y anula
      // cualquier reclamo en espera de otra época).
      if (creators.get(roomId) !== newHost) {
        creators.set(roomId, newHost)
        pendingClaims.delete(roomId)
        log(`traspaso en ${tag(roomId)} — titularidad → newHost`)
      }
    }
    const target = io.sockets.sockets.get(d.to)
    if (!target || target.data.room !== roomId) return
    target.emit('room_event', { ...(data as object), from: socket.id })
  })

  // ── Salida explícita (la caída pasa por disconnect) ──
  socket.on('leave_room', (_data, ack) => {
    leaveRoom(socket)
    if (typeof ack === 'function') (ack as (r: unknown) => void)({ ok: true })
  })

  socket.on('disconnect', (reason) => {
    leaveRoom(socket)
    log(`disconnect ${socket.id} (${reason})`)
  })

  socket.on('error', (err) => {
    console.error(`[lista-sync] socket error ${socket.id}:`, err?.message ?? err)
  })
})

httpServer.listen(PORT, () => {
  console.log(`[lista-sync] relay de Sala en vivo · socket.io en :${PORT} (path '/')`)
})

// Cierre limpio (SIGTERM/SIGINT)
function shutdown(signal: string): void {
  console.log(`[lista-sync] ${signal} recibido — cerrando…`)
  httpServer.close(() => process.exit(0))
  setTimeout(() => process.exit(0), 1500).unref()
}
process.on('SIGTERM', () => shutdown('SIGTERM'))
process.on('SIGINT', () => shutdown('SIGINT'))
