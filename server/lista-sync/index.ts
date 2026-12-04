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
 *   · cualquiera → `room_event` {type, ...payload} → reenvío a LOS DEMÁS
 *     del room añadiendo `from: socketId` (el emisor no recibe su eco).
 *   · cualquiera → `room_event_to` {to, type, ...payload} → 1:1 al socket
 *     `to`, SOLO si ambos están en la misma sala.
 *   · `leave_room` → sale (GC inmediato si la sala queda vacía).
 *
 * Todo vive EN MEMORIA: sala vacía → GC inmediato. Sin persistencia, sin
 * cuentas, sin auth (el `token` del cliente se acepta y se ignora: la
 * credencial real es el HMAC código|PIN que el anfitrión recalcula en su
 * teléfono — el relay jamás la ve).
 */
import { createServer } from 'http'
import { createHash } from 'crypto'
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
})

// ─── Modelo (en memoria): roomId → sockets · codeHash → roomId ────────────

/** Sala = conjunto de socketIds + el índice por huella del código. */
const rooms = new Map<string, Set<string>>()
const byCodeHash = new Map<string, string>()

/** Anfitrión + 10 invitados (RoomProtocol.maxMembers): red de seguridad
 * del relay — la autoridad real del cupo es el anfitrión en su teléfono. */
const MAX_MEMBERS = 11

/** Tope de payload 16 KB (§6): el cliente ya lo valida; esto es red de
 * seguridad contra un cliente bugueado o malintencionado. */
const MAX_PAYLOAD = 16 * 1024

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
  members.delete(socket.id)
  socket.leave(roomId)
  if (members.size === 0) {
    rooms.delete(roomId)
    for (const [hash, rid] of byCodeHash) {
      if (rid === roomId) byCodeHash.delete(hash)
    }
    log(`GC sala ${tag(roomId)} (vacía)`)
  }
}

/** ack de error normalizado: {ok: false, reason} — el cliente mapea el
 * reason a mensaje humano (RoomProtocol.errorMessage). */
function ackError(ack: unknown, reason: string): void {
  if (typeof ack === 'function') (ack as (r: unknown) => void)({ ok: false, reason })
}

// ─── Ciclo de vida del socket ──────────────────────────────────────────────

io.on('connection', (socket) => {
  log(`connect ${socket.id}`)

  // ── Anfitrión: crea la sala (identidad pública + huella del código) ──
  socket.on('create_room', (data, ack) => {
    if (tooLarge(data)) return ackError(ack, 'too_large')
    const d = (data ?? {}) as { name?: unknown; room?: unknown; codeHash?: unknown }
    const roomId =
      typeof d.room === 'string' && d.room.trim() ? d.room.trim().toUpperCase() : ''
    if (!roomId) return ackError(ack, 'bad_room')
    // v40: una sala viva JAMÁS se pisa en silencio (el create con roomId
    // colidente reemplazaba miembros/ítems de otra sala activa).
    if (rooms.has(roomId)) return ackError(ack, 'exists')
    const codeHash =
      typeof d.codeHash === 'string' && d.codeHash.trim() ? d.codeHash.trim() : ''
    rooms.set(roomId, new Set([socket.id]))
    if (codeHash) byCodeHash.set(codeHash, roomId)
    socket.data.room = roomId
    socket.join(roomId)
    if (typeof ack === 'function') ack({ ok: true, id: socket.id, room: roomId })
    log(`create_room ${tag(roomId)}`, `«${typeof d.name === 'string' ? d.name : ''}»`)
  })

  // ── Invitado: entra por identidad pública (QR) o por huella del código ──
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

  // ── Relay: difusión a los demás de la sala (sin eco al emisor) ──
  socket.on('room_event', (data) => {
    const roomId = roomOf(socket)
    if (!roomId || tooLarge(data)) return
    socket.to(roomId).emit('room_event', { ...(data as object), from: socket.id })
  })

  // ── Relay 1:1: solo dentro de la MISMA sala ──
  socket.on('room_event_to', (data) => {
    const roomId = roomOf(socket)
    if (!roomId || tooLarge(data)) return
    const d = (data ?? {}) as { to?: unknown }
    if (typeof d.to !== 'string' || !d.to) return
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
