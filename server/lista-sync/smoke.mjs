// ─── Smoke del relay (v41 · DEPS-1 + COD-1) ────────────────────────────────
// Arranca el servidor en un puerto de prueba y ejercita el contrato con el
// MISMO cliente que la app (socket.io 2.x · engine.io v3 — sin allowEIO3
// el handshake muere en «Unsupported protocol version») + la estrella
// sobre el relay: solo el titular difunde, un invitado habla al titular y
// el relevo entrega la titularidad al newHost.
//
// Uso:  npm install && node smoke.mjs
import { spawn } from 'node:child_process'
import socketIoClient from 'socket.io-client'
// CJS 2.x: module.exports ES la función io (el default de interop puede
// envolverla).
const io = socketIoClient.default || socketIoClient

const PORT = 3999
const URL = `http://127.0.0.1:${PORT}/`
const opts = { transports: ['websocket'], path: '/', forceNew: true, reconnection: false }

const log = (...a) => console.log('[smoke]', ...a)
let fallos = 0
function check(ok, texto) {
  console.log(`${ok ? 'OK' : 'FALLO'} · ${texto}`)
  if (!ok) fallos++
}

const server = spawn('node', ['index.ts'], {
  env: { ...process.env, PORT: String(PORT) },
  stdio: ['ignore', 'pipe', 'pipe'],
})
server.stderr.on('data', (d) => process.stderr.write(`[server] ${d}`))
await new Promise((resolve) => {
  server.stdout.on('data', (d) => {
    if (String(d).includes('socket.io')) resolve()
  })
  setTimeout(resolve, 4000) // red de seguridad
})
await new Promise((r) => setTimeout(r, 300))
log(`relay arriba en :${PORT}`)

const A = io(URL, opts) // anfitrión
const B = io(URL, opts) // invitado 1
const C = io(URL, opts) // invitado 2

const ack = (socket, evento, payload) =>
  new Promise((resolve, reject) => {
    socket.emit(evento, payload, (res) => resolve(res))
    setTimeout(() => reject(new Error(`ack ${evento} sin respuesta`)), 4000)
  })
const espera = (socket, tipo, ms = 2500) =>
  new Promise((resolve) => {
    const t = setTimeout(() => {
      socket.off('room_event', fn)
      resolve(null)
    }, ms)
    const fn = (data) => {
      if (data && data.type === tipo) {
        clearTimeout(t)
        socket.off('room_event', fn)
        resolve(data)
      }
    }
    socket.on('room_event', fn)
  })
const silencio = (socket, ms = 1200) => {
  const p = espera(socket, '__nada_que_llegara__', ms)
  return p.then(() => true)
}
const conectado = (s) =>
  new Promise((r) => (s.connected ? r() : s.once('connect', r)))

try {
  await Promise.all([conectado(A), conectado(B), conectado(C)])
  check(true, 'handshake socket.io 2.x (engine.io v3) contra server 4.x — allowEIO3 funciona')

  // C1-b: relay ABIERTO (sin RELAY_TOKEN) — create sin token pasa (la
  // compatibilidad de los despliegues existentes sigue intacta).
  const crea = await ack(A, 'create_room', { name: 'Isa', room: 'SMOKETEST', codeHash: 'abc' })
  check(crea && crea.ok, `create_room ok (id ${crea && crea.id})`)

  const jb = await ack(B, 'join_room', { name: 'Ana', room: 'SMOKETEST' })
  const jc = await ack(C, 'join_room', { name: 'Beto', room: 'SMOKETEST' })
  check(jb && jb.ok && jc && jc.ok, 'join_room por roomId ok')

  // 1 · Invitado difunde → SOLO el anfitrión lo recibe (estrella).
  const ecoAnfitrion = espera(A, 'hello')
  const ecoC = espera(C, 'hello')
  B.emit('room_event', { type: 'hello', name: 'Ana' })
  const aAnfitrion = await ecoAnfitrion
  const aC = await ecoC
  check(aAnfitrion != null, 'room_event de un invitado llega al anfitrión (from presente)')
  check(aC === null, 'room_event de un invitado NO llega a otro invitado (sin difusión lateral)')

  // 2 · El anfitrión difunde → todos los invitados lo reciben.
  const ecoB = espera(B, 'members')
  const ecoC2 = espera(C, 'members')
  A.emit('room_event', { type: 'members', members: [] })
  check((await ecoB) != null && (await ecoC2) != null, 'room_event del anfitrión difunde a los invitados')

  // 3 · Invitado → invitado con un evento de gobierno fraguado → bloqueado.
  const ecoC3 = espera(C, 'kicked')
  B.emit('room_event_to', { to: jc.id, type: 'kicked' })
  check((await ecoC3) === null, '«kicked» fraguado de invitado a invitado se descarta')

  // 4 · Con el titular VIVO: un «relevo» fraguado NO se entrega ni destrona
  //    (revisión de diff de la ronda v41 — reclamo en espera).
  const ecoC4 = espera(C, 'host_transfer')
  B.emit('room_event_to', { to: jc.id, type: 'host_transfer', newHost: B.id })
  check((await ecoC4) === null, '«host_transfer» fraguado con el titular VIVO no se entrega (queda en espera)')
  const todaviaA = espera(C, 'room_pulse')
  A.emit('room_event', { type: 'room_pulse', t: 1 })
  check((await todaviaA) != null, 'el titular VIVO sigue difundiendo (nadie lo destronó)')

  // 5 · El titular cae: el reclamo en espera se ejecuta, difunde el
  //    traspaso y el nuevo titular difunde.
  A.disconnect()
  const relevo = espera(C, 'host_transfer', 3500)
  check((await relevo) != null, 'al caer el titular, el reclamo en espera se ejecuta y difunde el traspaso')
  const pulso = espera(C, 'room_pulse')
  B.emit('room_event', { type: 'room_pulse', t: 2 })
  check((await pulso) != null, 'el nuevo titular difunde (room_pulse del relevo llega)')

  log(fallos === 0 ? 'SMOKE VERDE — contrato del relay cumplido' : `SMOKE con ${fallos} fallo(s)`)
} catch (e) {
  check(false, `excepción: ${e.message}`)
} finally {
  A.close(); B.close(); C.close()
  server.kill('SIGTERM')
  await new Promise((r) => setTimeout(r, 200))
  // ── C1-b (Fase 4): relay CON RELAY_TOKEN — la API key solo en create ──
  // Segundo relay en otro puerto con la env configurada: create sin token
  // falla (unauthorized) · create con token válido pasa · join SIN token
  // pasa (los invitados jamás necesitan la API key).
  const PORT_T = 3998
  const URL_T = `http://127.0.0.1:${PORT_T}/`
  const API_KEY = 'smoke-clave-secreta'
  const serverT = spawn('node', ['index.ts'], {
    env: { ...process.env, PORT: String(PORT_T), RELAY_TOKEN: API_KEY },
    stdio: ['ignore', 'pipe', 'pipe'],
  })
  serverT.stderr.on('data', (d) => process.stderr.write(`[serverT] ${d}`))
  await new Promise((resolve) => {
    serverT.stdout.on('data', (d) => {
      if (String(d).includes('socket.io')) resolve()
    })
    setTimeout(resolve, 4000) // red de seguridad
  })
  await new Promise((r) => setTimeout(r, 300))
  const X = io(URL_T, opts) // dueño del relay (anfitrión)
  const Y = io(URL_T, opts) // invitado
  try {
    await Promise.all([conectado(X), conectado(Y)])

    const sinKey = await ack(X, 'create_room', { name: 'Dueño', room: 'TOKENTEST' })
    check(sinKey && sinKey.ok === false && sinKey.reason === 'unauthorized',
      'C1-b: create SIN token → unauthorized (relay con RELAY_TOKEN)')

    const claveMala = await ack(X, 'create_room', { name: 'Dueño', room: 'TOKENTEST', token: 'incorrecta' })
    check(claveMala && claveMala.ok === false && claveMala.reason === 'unauthorized',
      'C1-b: create con token INCORRECTO → unauthorized')

    const conKey = await ack(X, 'create_room', { name: 'Dueño', room: 'TOKENTEST', token: API_KEY })
    check(conKey && conKey.ok, 'C1-b: create con token VÁLIDO pasa')

    const joinY = await ack(Y, 'join_room', { name: 'Invitado', room: 'TOKENTEST' })
    check(joinY && joinY.ok, 'C1-b: join SIN token pasa (el invitado no necesita la API key)')
  } catch (e) {
    check(false, `excepción C1-b: ${e.message}`)
  } finally {
    X.close(); Y.close()
    serverT.kill('SIGTERM')
  }
  process.exit(fallos === 0 ? 0 : 1)
}
