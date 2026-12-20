package ve.valorave.app.room

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import io.socket.client.IO
import io.socket.client.Socket as IOSocket
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.BufferedWriter
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.Inet4Address
import java.net.InetAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import ve.valorave.app.data.AppStore
import ve.valorave.app.data.SettingsStore
import ve.valorave.app.core.CartItem
import ve.valorave.app.core.keysList
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.services.NotificationsService

// ─── Transportes de la Sala Viva (4 modos) ─────────────────────────────────

interface RoomTransport {
    val mode: RoomMode

    /** Inicia el listener de salas cercanas (invitado). */
    fun startScan(onAd: (RoomAd) -> Unit)

    fun stopScan()

    /** Anfitrión: abre la sala y el canal de eventos. */
    fun host(config: HostConfig, onEvent: (fromId: String, event: JSONObject) -> Unit, onPeer: (String, Boolean) -> Unit)

    /** Invitado: conecta a la sala (addr = "ip:puerto" | endpoint | vacío con roomId). */
    fun join(config: JoinConfig, onEvent: (fromId: String, event: JSONObject) -> Unit, onClosed: (String?) -> Unit)

    /** Envía a todos (anfitrión) o al anfitrión (invitado). */
    fun send(event: JSONObject)

    /** Anfitrión: envía a un par concreto. */
    fun sendTo(peerId: String, event: JSONObject)

    fun disconnect()
}

data class HostConfig(
    val roomId: String,
    val code: String,
    val roomName: String,
    val hostName: String,
    val isPublic: Boolean,
    val pin: String?, // emojis concatenados o null
    val liveAddr: String = "",
    val liveToken: String = "",
)

data class JoinConfig(
    val roomId: String,
    val code: String,
    val pin: String?,
    val name: String,
    val addr: String = "",
    val liveAddr: String = "",
    val liveToken: String = "",
)

// ═══ MODO SERVIDOR (socket.io) ═══

class ServerTransport(override val mode: RoomMode = RoomMode.SERVIDOR) : RoomTransport {

    private var socket: IOSocket? = null
    private var onEvent: ((String, JSONObject) -> Unit)? = null
    private var isHost = false
    private var peers = ConcurrentHashMap<String, String>() // peerId → nombre

    override fun startScan(onAd: (RoomAd) -> Unit) {
        // El servidor no descubre salas: solo códigos.
    }

    override fun stopScan() {}

    private fun urlOf(addr: String): String {
        val a = addr.trim().trimEnd('/')
        return if (a.startsWith("http")) a else "http://$a"
    }

    override fun host(config: HostConfig, onEvent: (String, JSONObject) -> Unit, onPeer: (String, Boolean) -> Unit) {
        this.onEvent = onEvent
        this.isHost = true
        val opts = IO.Options().apply {
            transports = arrayOf(io.socket.engineio.client.transports.WebSocket.NAME)
            forceNew = true
            reconnection = false
        }
        val sock: IOSocket = IO.socket(urlOf(config.liveAddr), opts)
        socket = sock
        sock.on(IOSocket.EVENT_CONNECT) {
            sock.emit("create_room", JSONObject().apply {
                put("name", config.roomName)
                put("room", config.roomId)
                put("codeHash", RoomProtocol.sha256Hex(config.code))
                config.liveToken.takeIf { it.isNotEmpty() }?.let { put("token", it) }
            })
        }
        sock.on("room_event") { args ->
            val obj = args.firstOrNull() as? JSONObject ?: return@on
            val from = obj.optString("from", "")
            onEvent(from, obj)
        }
        sock.connect()
    }

    override fun join(config: JoinConfig, onEvent: (String, JSONObject) -> Unit, onClosed: (String?) -> Unit) {
        this.onEvent = onEvent
        this.isHost = false
        val opts = IO.Options().apply {
            transports = arrayOf(io.socket.engineio.client.transports.WebSocket.NAME)
            forceNew = true
            reconnection = false
        }
        val sock: IOSocket = IO.socket(urlOf(config.liveAddr), opts)
        socket = sock
        sock.on(IOSocket.EVENT_CONNECT) {
            sock.emit("join_room", JSONObject().apply {
                put("name", config.name)
                if (config.roomId.isNotEmpty()) put("room", config.roomId)
                else put("codeHash", RoomProtocol.sha256Hex(config.code))
                config.liveToken.takeIf { it.isNotEmpty() }?.let { put("token", it) }
            })
        }
        sock.on("room_event") { args ->
            val obj = args.firstOrNull() as? JSONObject ?: return@on
            val from = obj.optString("from", "host")
            onEvent(from, obj)
        }
        sock.on(IOSocket.EVENT_DISCONNECT) { onClosed("host_lost") }
        sock.connect()
    }

    override fun send(event: JSONObject) {
        val sock = socket ?: return
        val payload = JSONObject(event.toString())
        if (isHost) payload.put("from", "host")
        sock.emit("room_event", payload)
    }

    override fun sendTo(peerId: String, event: JSONObject) {
        val sock = socket ?: return
        val payload = JSONObject(event.toString()).apply { put("to", peerId) }
        sock.emit("room_event_to", payload)
    }

    override fun disconnect() {
        try { socket?.disconnect() } catch (_: Exception) { }
        socket = null
    }
}

// ═══ MODO WIFI / LAN (TCP 48130 + UDP 48131) ═══

class LanTransport(private val context: Context) : RoomTransport {

    override val mode: RoomMode = RoomMode.WIFI

    companion object {
        const val TCP_PORT = 48130
        const val UDP_PORT = 48131
    }

    private var serverSocket: ServerSocket? = null
    private var udpSocket: DatagramSocket? = null
    private val clientThreads = CopyOnWriteArrayList<Thread>()
    private val clients = ConcurrentHashMap<String, Socket>()
    private var hostSocket: Socket? = null
    private var onEvent: ((String, JSONObject) -> Unit)? = null
    private var scanJob: Job? = null
    private var announceJob: Job? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var currentAd: String? = null

    override fun startScan(onAd: (RoomAd) -> Unit) {
        stopScan()
        scanJob = scope.launch {
            try {
                val sock = DatagramSocket(UDP_PORT)
                udpSocket = sock
                sock.broadcast = true
                val buf = ByteArray(4096)
                while (isActive) {
                    val packet = DatagramPacket(buf, buf.size)
                    sock.receive(packet)
                    val msg = String(packet.data, 0, packet.length, Charsets.UTF_8)
                    if (!msg.startsWith("VALORAVE2|")) continue
                    val json = JSONObject(msg.removePrefix("VALORAVE2|"))
                    // WHO → responde si es pública
                    if (json.optString("r") == "WHO") {
                        val ad = currentAd ?: continue
                        val reply = ("VALORAVE2|$ad").toByteArray(Charsets.UTF_8)
                        sock.send(DatagramPacket(reply, reply.size,
                            packet.address, packet.port))
                        continue
                    }
                    val ad = RoomAd(
                        roomId = json.optString("r"),
                        name = json.optString("name"),
                        host = json.optString("host"),
                        addr = "${packet.address.hostAddress}:${json.optInt("port", TCP_PORT)}",
                        isPublic = json.optInt("pub", 1) == 1,
                        via = "wifi",
                        pin = json.optBoolean("pin"),
                    )
                    withContext(Dispatchers.Main) { onAd(ad) }
                }
            } catch (_: Exception) { }
        }
    }

    override fun stopScan() {
        scanJob?.cancel()
        scanJob = null
        udpSocket?.close()
        udpSocket = null
    }

    override fun host(config: HostConfig, onEvent: (String, JSONObject) -> Unit, onPeer: (String, Boolean) -> Unit) {
        this.onEvent = onEvent
        scope.launch {
            try {
                val srv = ServerSocket(TCP_PORT)
                serverSocket = srv
                // Anuncio UDP cada 2 s
                val ad = JSONObject().apply {
                    put("r", config.roomId)
                    put("port", TCP_PORT)
                    put("name", config.roomName)
                    put("host", config.hostName)
                    put("pub", if (config.isPublic) 1 else 0)
                    put("pin", config.pin != null)
                }
                currentAd = ad.toString()
                val dg = DatagramSocket()
                dg.broadcast = true
                announceJob = scope.launch {
                    while (isActive) {
                        try {
                            val data = ("VALORAVE2|$currentAd").toByteArray(Charsets.UTF_8)
                            dg.send(DatagramPacket(data, data.size,
                                InetAddress.getByName("255.255.255.255"), UDP_PORT))
                            for (iface in broadcastAddresses()) {
                                dg.send(DatagramPacket(data, data.size, iface, UDP_PORT))
                            }
                        } catch (_: Exception) { }
                        delay(2000)
                    }
                }
                while (isActive) {
                    val client = srv.accept()
                    val id = "${client.inetAddress.hostAddress}:${client.port}"
                    clients[id] = client
                    withContext(Dispatchers.Main) { onPeer(id, true) }
                    Thread {
                        try {
                            val reader = BufferedReader(InputStreamReader(client.getInputStream(), Charsets.UTF_8))
                            val writer = BufferedWriter(OutputStreamWriter(client.getOutputStream(), Charsets.UTF_8))
                            writers[id] = writer
                            var line: String?
                            while (reader.readLine().also { l -> line = l } != null) {
                                val ev = line ?: continue
                                try {
                                    android.os.Handler(context.mainLooper).post { onEvent(id, JSONObject(ev)) }
                                } catch (_: Exception) { }
                            }
                        } catch (_: Exception) { }
                        clients.remove(id)
                        writers.remove(id)
                        android.os.Handler(context.mainLooper).post { onPeer(id, false) }
                    }.also { clientThreads.add(it) }.start()
                }
            } catch (_: Exception) { }
        }
    }

    private val writers = ConcurrentHashMap<String, BufferedWriter>()

    private fun broadcastAddresses(): List<InetAddress> {
        val out = ArrayList<InetAddress>()
        try {
            val en = NetworkInterface.getNetworkInterfaces()
            while (en.hasMoreElements()) {
                val ni = en.nextElement()
                if (!ni.isUp || ni.isLoopback) continue
                for (addr in ni.interfaceAddresses) {
                    val bc = addr.broadcast ?: continue
                    out.add(bc)
                }
            }
        } catch (_: Exception) { }
        return out
    }

    override fun join(config: JoinConfig, onEvent: (String, JSONObject) -> Unit, onClosed: (String?) -> Unit) {
        this.onEvent = null
        scope.launch {
            try {
                val parts = config.addr.split(":")
                val host = parts[0]
                val port = parts.getOrNull(1)?.toIntOrNull() ?: TCP_PORT
                val sock = Socket()
                sock.connect(java.net.InetSocketAddress(host, port), 6000)
                hostSocket = sock
                val writer = BufferedWriter(OutputStreamWriter(sock.getOutputStream(), Charsets.UTF_8))
                writers["host"] = writer
                val reader = BufferedReader(InputStreamReader(sock.getInputStream(), Charsets.UTF_8))
                withContext(Dispatchers.Main) { onEvent("host", JSONObject()) } // señal de abierto
                var line: String?
                while (reader.readLine().also { line = it } != null) {
                    val ev = line ?: continue
                    try {
                        val obj = JSONObject(ev)
                        withContext(Dispatchers.Main) { onEvent("host", obj) }
                    } catch (_: Exception) { }
                }
                withContext(Dispatchers.Main) { onClosed("host_lost") }
            } catch (e: Exception) {
                withContext(Dispatchers.Main) { onClosed("bt_connect") }
            }
        }
    }

    override fun send(event: JSONObject) {
        val raw = event.toString()
        try {
            if (hostSocket != null) {
                writers["host"]?.let {
                    it.write(raw); it.newLine(); it.flush()
                }
            } else {
                for (w in writers.values) {
                    w.write(raw); w.newLine(); w.flush()
                }
            }
        } catch (_: Exception) { }
    }

    override fun sendTo(peerId: String, event: JSONObject) {
        val raw = event.toString()
        try {
            writers[peerId]?.let { it.write(raw); it.newLine(); it.flush() }
        } catch (_: Exception) { }
    }

    override fun disconnect() {
        stopScan()
        announceJob?.cancel()
        try { serverSocket?.close() } catch (_: Exception) { }
        serverSocket = null
        try { hostSocket?.close() } catch (_: Exception) { }
        hostSocket = null
        writers.clear()
        clients.clear()
        currentAd = null
    }
}

// ═══ MODO BLUETOOTH (RFCOMM/SPP) ═══

class BtTransport(private val context: Context) : RoomTransport {

    override val mode: RoomMode = RoomMode.BT
    private val svcUuid = java.util.UUID.fromString("8e0c4a52-7c11-4d9a-8f3b-2a5e6c1d0b94")

    private var adapter: BluetoothAdapter? = null
    private var serverThread: Thread? = null
    private var clientSocket: android.bluetooth.BluetoothSocket? = null
    private val hostSockets = ConcurrentHashMap<String, android.bluetooth.BluetoothSocket>()
    private val writers = ConcurrentHashMap<String, BufferedWriter>()
    private var onEvent: ((String, JSONObject) -> Unit)? = null
    private var scanJob: Job? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    fun hasPermissions(): Boolean {
        if (Build.VERSION.SDK_INT >= 31) {
            return ContextCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_CONNECT) ==
                PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    fun isAvailable(): Boolean = adapter()?.isEnabled == true

    fun adapter(): BluetoothAdapter? {
        if (adapter == null) {
            val bm = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
            adapter = bm?.adapter
        }
        return adapter
    }

    fun bondedDevices(): List<android.bluetooth.BluetoothDevice> = try {
        if (hasPermissions()) adapter()?.bondedDevices?.toList() ?: emptyList() else emptyList()
    } catch (_: Exception) { emptyList() }

    override fun startScan(onAd: (RoomAd) -> Unit) {
        // Dispositivos emparejados (el discovery activo se hace por emparejamiento).
    }

    override fun stopScan() {}

    override fun host(config: HostConfig, onEvent: (String, JSONObject) -> Unit, onPeer: (String, Boolean) -> Unit) {
        this.onEvent = onEvent
        val a = adapter() ?: return
        serverThread = Thread {
            try {
                val server = a.listenUsingRfcommWithServiceRecord("ValoraVE", svcUuid)
                while (!Thread.currentThread().isInterrupted) {
                    val sock = server.accept()
                    val id = "bt:${sock.remoteDevice.address.takeLast(4)}"
                    hostSockets[id] = sock
                    val w = BufferedWriter(OutputStreamWriter(sock.outputStream, Charsets.UTF_8))
                    writers[id] = w
                    android.os.Handler(context.mainLooper).post { onPeer(id, true) }
                    Thread {
                        try {
                            val r = BufferedReader(InputStreamReader(sock.inputStream, Charsets.UTF_8))
                            var line: String?
                            while (r.readLine().also { line = it } != null) {
                                val ev = line ?: continue
                                android.os.Handler(context.mainLooper).post {
                                    onEvent(id, JSONObject(ev))
                                }
                            }
                        } catch (_: Exception) { }
                        hostSockets.remove(id)
                        writers.remove(id)
                        android.os.Handler(context.mainLooper).post { onPeer(id, false) }
                    }.start()
                }
            } catch (_: Exception) { }
        }.also { it.start() }
    }

    override fun join(config: JoinConfig, onEvent: (String, JSONObject) -> Unit, onClosed: (String?) -> Unit) {
        this.onEvent = null
        scope.launch {
            try {
                val a = adapter()
                if (a == null) { withContext(Dispatchers.Main) { onClosed("unavailable") }; return@launch }
                val mac = config.addr.removePrefix("bt:")
                val device = a.getRemoteDevice(mac)
                val sock = device.createRfcommSocketToServiceRecord(svcUuid)
                a.cancelDiscovery()
                sock.connect()
                clientSocket = sock
                val w = BufferedWriter(OutputStreamWriter(sock.outputStream, Charsets.UTF_8))
                writers["host"] = w
                withContext(Dispatchers.Main) { onEvent("host", JSONObject()) }
                val r = BufferedReader(InputStreamReader(sock.inputStream, Charsets.UTF_8))
                var line: String?
                while (r.readLine().also { line = it } != null) {
                    val ev = line ?: continue
                    withContext(Dispatchers.Main) { onEvent("host", JSONObject(ev)) }
                }
                withContext(Dispatchers.Main) { onClosed("host_lost") }
            } catch (_: Exception) {
                withContext(Dispatchers.Main) { onClosed("bt_connect") }
            }
        }
    }

    override fun send(event: JSONObject) {
        val raw = event.toString()
        try {
            if (clientSocket != null) {
                writers["host"]?.let { it.write(raw); it.newLine(); it.flush() }
            } else {
                for (w in writers.values) { w.write(raw); w.newLine(); w.flush() }
            }
        } catch (_: Exception) { }
    }

    override fun sendTo(peerId: String, event: JSONObject) {
        val raw = event.toString()
        try {
            writers[peerId]?.let { it.write(raw); it.newLine(); it.flush() }
        } catch (_: Exception) { }
    }

    override fun disconnect() {
        try { serverThread?.interrupt() } catch (_: Exception) { }
        serverThread = null
        try { clientSocket?.close() } catch (_: Exception) { }
        clientSocket = null
        for (s in hostSockets.values) try { s.close() } catch (_: Exception) { }
        hostSockets.clear()
        writers.clear()
    }
}

// ═══ MODO CERCA (Google Nearby Connections) ═══

class NearbyTransport(private val context: Context) : RoomTransport {

    override val mode: RoomMode = RoomMode.CERCA
    private val serviceId = "ve.valorave.listasync"
    private var client: com.google.android.gms.nearby.connection.ConnectionsClient? = null
    private val endpoints = ConcurrentHashMap<String, String>() // endpointId → name
    private var onEvent: ((String, JSONObject) -> Unit)? = null
    private var hostEndpoint: String? = null

    private fun conns(): com.google.android.gms.nearby.connection.ConnectionsClient =
        client ?: com.google.android.gms.nearby.Nearby.getConnectionsClient(context)
            .also { client = it }

    private fun adName(ad: JSONObject): String =
        "VALORAVE|" + ad.toString().replace("\n", "")

    private fun parseAdName(name: String): JSONObject? {
        if (!name.startsWith("VALORAVE|")) return null
        return try { JSONObject(name.removePrefix("VALORAVE|")) } catch (_: Exception) { null }
    }

    override fun startScan(onAd: (RoomAd) -> Unit) {
        try {
            val disc = com.google.android.gms.nearby.connection.DiscoveryOptions.Builder()
                .setStrategy(com.google.android.gms.nearby.connection.Strategy.P2P_STAR).build()
            conns().startDiscovery(serviceId, object : com.google.android.gms.nearby.connection.EndpointDiscoveryCallback() {
                override fun onEndpointFound(endpointId: String, info: com.google.android.gms.nearby.connection.DiscoveredEndpointInfo) {
                    val ad = parseAdName(info.endpointName) ?: return
                    onAd(RoomAd(
                        roomId = ad.optString("r"),
                        name = ad.optString("n"),
                        host = ad.optString("h"),
                        addr = endpointId,
                        isPublic = ad.optInt("p", 1) == 1,
                        via = "nearby",
                        pin = ad.optBoolean("pin"),
                    ))
                }

                override fun onEndpointLost(endpointId: String) {}
            }, disc)
        } catch (_: Exception) { }
    }

    override fun stopScan() {
        try { conns().stopDiscovery() } catch (_: Exception) { }
    }

    override fun host(config: HostConfig, onEvent: (String, JSONObject) -> Unit, onPeer: (String, Boolean) -> Unit) {
        this.onEvent = onEvent
        val ad = JSONObject().apply {
            put("r", config.roomId)
            put("n", config.roomName)
            put("h", config.hostName)
            put("p", if (config.isPublic) 1 else 0)
        }
        try {
            val adv = com.google.android.gms.nearby.connection.AdvertisingOptions.Builder()
                .setStrategy(com.google.android.gms.nearby.connection.Strategy.P2P_STAR).build()
            conns().startAdvertising(
                adName(ad), serviceId,
                object : com.google.android.gms.nearby.connection.ConnectionLifecycleCallback() {
                    override fun onConnectionInitiated(endpointId: String, info: com.google.android.gms.nearby.connection.ConnectionInfo) {
                        conns().acceptConnection(endpointId, payloadCallback())
                    }

                    override fun onConnectionResult(endpointId: String, result: com.google.android.gms.nearby.connection.ConnectionResolution) {
                        if (result.status.isSuccess) {
                            endpoints[endpointId] = endpointId
                            onPeer(endpointId, true)
                        }
                    }

                    override fun onDisconnected(endpointId: String) {
                        endpoints.remove(endpointId)
                        onPeer(endpointId, false)
                    }
                }, adv)
        } catch (_: Exception) { }
    }

    private fun payloadCallback(): com.google.android.gms.nearby.connection.PayloadCallback =
        object : com.google.android.gms.nearby.connection.PayloadCallback() {
            override fun onPayloadReceived(endpointId: String, payload: com.google.android.gms.nearby.connection.Payload) {
                try {
                    val bytes = payload.asBytes() ?: return
                    val ev = JSONObject(String(bytes, Charsets.UTF_8))
                    onEvent?.invoke(endpointId, ev)
                } catch (_: Exception) { }
            }

            override fun onPayloadTransferUpdate(endpointId: String, update: com.google.android.gms.nearby.connection.PayloadTransferUpdate) {}
        }

    override fun join(config: JoinConfig, onEvent: (String, JSONObject) -> Unit, onClosed: (String?) -> Unit) {
        this.onEvent = onEvent
        try {
            conns().requestConnection(
                config.name, config.addr,
                object : com.google.android.gms.nearby.connection.ConnectionLifecycleCallback() {
                    override fun onConnectionInitiated(endpointId: String, info: com.google.android.gms.nearby.connection.ConnectionInfo) {
                        conns().acceptConnection(endpointId, payloadCallback())
                    }

                    override fun onConnectionResult(endpointId: String, result: com.google.android.gms.nearby.connection.ConnectionResolution) {
                        if (result.status.isSuccess) {
                            hostEndpoint = endpointId
                            onEvent(endpointId, JSONObject()) // señal de canal abierto
                        } else onClosed("bt_connect")
                    }

                    override fun onDisconnected(endpointId: String) {
                        onClosed("host_lost")
                    }
                })
        } catch (_: Exception) { }
    }

    override fun send(event: JSONObject) {
        try {
            val bytes = event.toString().toByteArray(Charsets.UTF_8)
            if (hostEndpoint != null) {
                conns().sendPayload(hostEndpoint!!, com.google.android.gms.nearby.connection.Payload.fromBytes(bytes))
            } else {
                for (id in endpoints.keys) {
                    conns().sendPayload(id, com.google.android.gms.nearby.connection.Payload.fromBytes(bytes))
                }
            }
        } catch (_: Exception) { }
    }

    override fun sendTo(peerId: String, event: JSONObject) {
        try {
            conns().sendPayload(peerId,
                com.google.android.gms.nearby.connection.Payload.fromBytes(event.toString().toByteArray(Charsets.UTF_8)))
        } catch (_: Exception) { }
    }

    override fun disconnect() {
        try { conns().stopAllEndpoints() } catch (_: Exception) { }
        hostEndpoint = null
        endpoints.clear()
    }
}

// ═══ CONTROLADOR DE SALA ═══

enum class RoomStatus { DISCONNECTED, CONNECTING, CONNECTED, ERROR }

data class RoomState(
    val status: RoomStatus = RoomStatus.DISCONNECTED,
    val isHost: Boolean = false,
    val mode: RoomMode = RoomMode.CERCA,
    val roomName: String = "",
    val roomId: String = "",
    val code: String = "",
    val pin: String? = null,
    val me: String = "",
    val myRole: RoomRole = RoomRole.VIEWER,
    val members: List<RoomMember> = emptyList(),
    val error: String? = null,
    val ads: List<RoomAd> = emptyList(),
    val hostIp: String = "",
    val connectStep: String = "",
)

/** Invitación entrante (deep link / QR). */
object RoomInvite {
    var current: RoomInviteData? = null
}

object RoomController {

    private val _state = MutableStateFlow(RoomState())
    val state: StateFlow<RoomState> = _state.asStateFlow()

    private var transport: RoomTransport? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val lww = LwwGuard()
    private var pulseJob: Job? = null

    private fun store(): AppStore = Graph.instance.store

    fun liveServerAddr(context: Context): String =
        SettingsStore.liveServerAddr(context.applicationContext)

    fun liveServerToken(context: Context): String =
        SettingsStore.liveServerToken(context.applicationContext)

    fun makeTransport(mode: RoomMode, context: Context): RoomTransport = when (mode) {
        RoomMode.SERVIDOR -> ServerTransport()
        RoomMode.WIFI -> LanTransport(context)
        RoomMode.BT -> BtTransport(context)
        RoomMode.CERCA -> NearbyTransport(context)
    }

    // ── Anfitrión ──

    fun create(
        context: Context,
        roomName: String,
        hostName: String,
        isPublic: Boolean,
        pin: String?,
        mode: RoomMode,
    ) {
        disconnect()
        val code = RoomProtocol.newCode()
        val roomId = RoomProtocol.newRoomId().let { if (it != code) it else RoomProtocol.newRoomId() }
        val t = makeTransport(mode, context)
        transport = t
        val me = RoomMember(roomId + ":host", RoomProtocol.cleanName(hostName), RoomRole.HOST)
        _state.value = RoomState(
            status = RoomStatus.CONNECTED, isHost = true, mode = mode,
            roomName = roomName.ifEmpty { "Compra del sábado" },
            roomId = roomId, code = code, pin = pin,
            me = me.id, myRole = RoomRole.HOST,
            members = listOf(me),
            hostIp = if (mode == RoomMode.WIFI) myLanIp() else "",
            connectStep = "Esperando invitados",
        )
        t.host(HostConfig(
            roomId = roomId, code = code,
            roomName = _state.value.roomName, hostName = me.name,
            isPublic = isPublic, pin = pin,
            liveAddr = liveServerAddr(context), liveToken = liveServerToken(context),
        ), onEvent = { fromId, ev -> hostHandle(fromId, ev) },
           onPeer = { _, _ -> })
        startHostPulse()
        // Notificación de sala activa
        NotificationsService.show(
            context, NotificationsService.CH_ROOM_ACTIVITY,
            "Sala activa · ${_state.value.roomName}",
            "${code.take(4)}-${code.takeLast(4)} · Lista compartida",
            "valorave-info")
    }

    private fun myLanIp(): String {
        return try {
            val en = NetworkInterface.getNetworkInterfaces()
            while (en.hasMoreElements()) {
                val ni = en.nextElement()
                if (!ni.isUp || ni.isLoopback) continue
                for (addr in ni.inetAddresses) {
                    if (addr is Inet4Address && !addr.isLoopbackAddress) {
                        return "${addr.hostAddress}:${LanTransport.TCP_PORT}"
                    }
                }
            }
            ""
        } catch (_: Exception) { "" }
    }

    private fun startHostPulse() {
        pulseJob?.cancel()
        pulseJob = scope.launch {
            while (true) {
                delay(RoomProtocol.PING_GUEST_MS)
                transport?.send(RoomEvent.roomPulse())
            }
        }
    }

    private fun hostHandle(fromId: String, ev: JSONObject) {
        val s = _state.value
        if (!s.isHost) return
        when (ev.optString("type")) {
            "hello" -> {
                val name = RoomProtocol.cleanName(ev.optString("name"))
                // Validación PIN
                if (s.pin != null) {
                    val proof = ev.optString("proof", "")
                    val expected = RoomProtocol.proof(s.roomId, s.code, s.pin)
                    if (proof != expected) {
                        transport?.sendTo(fromId, RoomEvent.roomError("bad_pin"))
                        return
                    }
                }
                if (s.members.size - 1 >= RoomProtocol.MAX_GUESTS) {
                    transport?.sendTo(fromId, RoomEvent.roomError("room_full"))
                    return
                }
                val id = "${roomId()}:$fromId"
                val member = RoomMember(id, name, RoomRole.EDITOR)
                val members = s.members.filter { it.id != id } + member
                _state.value = s.copy(members = members)
                // welcome con ítems saneados
                transport?.sendTo(fromId, RoomEvent.welcome(
                    s.roomName, s.roomId, true, id, RoomRole.EDITOR,
                    members, store().data.cart))
                broadcastMembers(members)
            }
            "item_add", "item_update", "item_remove", "list_clear", "list_replace" -> {
                // Autoridad: valida y retransmite
                if (!store().data.cart.isNotEmpty() && ev.optString("type") == "list_replace") return
                applyEvent(fromId, ev)
                transport?.send(ev)
            }
            "typing" -> { /* eco opcional */ }
        }
    }

    private fun roomId(): String = _state.value.roomId

    private fun broadcastMembers(members: List<RoomMember>) {
        transport?.send(RoomEvent.members(members))
    }

    // ── Invitado ──

    fun join(
        context: Context,
        code: String,
        pin: String?,
        name: String,
        mode: RoomMode,
        ad: RoomAd?,
    ) {
        disconnect()
        val t = makeTransport(mode, context)
        transport = t
        _state.value = RoomState(
            status = RoomStatus.CONNECTING, isHost = false, mode = mode,
            code = code.uppercase(), pin = pin, me = "", myRole = RoomRole.VIEWER,
            connectStep = "Buscando al anfitrión",
        )
        t.join(JoinConfig(
            roomId = ad?.roomId ?: "",
            code = code.uppercase(),
            pin = pin,
            name = RoomProtocol.cleanName(name),
            addr = ad?.addr ?: "",
            liveAddr = liveServerAddr(context), liveToken = liveServerToken(context),
        ), onEvent = { fromId, ev -> guestHandle(fromId, ev) },
           onClosed = { reason ->
               _state.value = _state.value.copy(
                   status = if (reason == null) RoomStatus.DISCONNECTED else RoomStatus.ERROR,
                   error = reason)
           })
        // hello tras abrir el canal
        scope.launch {
            delay(if (mode == RoomMode.SERVIDOR) 1500 else 800)
            val s = _state.value
            if (s.status == RoomStatus.CONNECTING) {
                sendHello()
                _state.value = s.copy(connectStep = "Sincronizando la lista")
            }
        }
    }

    private fun sendHello() {
        val s = _state.value
        val hello = if (s.mode == RoomMode.SERVIDOR || s.roomId.isEmpty()) {
            RoomEvent.hello(RoomProtocol.cleanName(store().let { "Invitado" }), code = s.code)
        } else {
            RoomEvent.hello(RoomProtocol.cleanName("Invitado"),
                proof = if (s.pin != null) RoomProtocol.proof(s.roomId, s.code, s.pin!!) else null,
                code = s.code)
        }
        transport?.send(hello)
    }

    private fun guestHandle(fromId: String, ev: JSONObject) {
        val s = _state.value
        if (s.isHost) return
        when (ev.optString("type")) {
            "welcome" -> {
                _state.value = s.copy(
                    status = RoomStatus.CONNECTED,
                    roomId = ev.optString("roomId"),
                    roomName = ev.optString("roomName"),
                    me = ev.optString("you"),
                    myRole = roleOf(ev.optString("yourRole")),
                    members = parseMembers(ev.optJSONArray("members")),
                    connectStep = "En la sala",
                )
                // ítems iniciales
                applyListFrom(ev.optJSONArray("items"))
            }
            "members" -> {
                _state.value = _state.value.copy(members = parseMembers(ev.optJSONArray("members")))
            }
            "item_add", "item_update", "item_remove", "list_clear", "list_replace" -> {
                applyEvent(fromId, ev)
            }
            "your_role" -> {
                _state.value = _state.value.copy(myRole = roleOf(ev.optString("role")))
            }
            "host_transfer" -> {
                val newHost = ev.optString("newHost")
                _state.value = _state.value.copy(isHost = newHost == _state.value.me,
                    myRole = if (newHost == _state.value.me) RoomRole.HOST else _state.value.myRole,
                    members = parseMembers(ev.optJSONArray("members")))
                if (newHost == _state.value.me) applyListFrom(ev.optJSONArray("items"))
            }
            "room_renamed" -> _state.value = _state.value.copy(roomName = ev.optString("name"))
            "room_closed" -> {
                _state.value = _state.value.copy(status = RoomStatus.DISCONNECTED,
                    connectStep = "")
            }
            "room_error" -> {
                _state.value = _state.value.copy(status = RoomStatus.ERROR,
                    error = ev.optString("reason"))
            }
            "kicked" -> {
                disconnect()
                _state.value = _state.value.copy(status = RoomStatus.ERROR, error = "kicked")
            }
            "room_pulse" -> { /* latido */ }
        }
    }

    private fun roleOf(r: String): RoomRole = when (r) {
        "host" -> RoomRole.HOST; "coprop" -> RoomRole.COPROP
        "editor" -> RoomRole.EDITOR; else -> RoomRole.VIEWER
    }

    private fun parseMembers(arr: JSONArray?): List<RoomMember> {
        if (arr == null) return emptyList()
        val out = ArrayList<RoomMember>()
        for (i in 0 until arr.length()) {
            val m = arr.optJSONObject(i) ?: continue
            out.add(RoomMember(m.optString("id"), m.optString("name"), roleOf(m.optString("role"))))
        }
        return out
    }

    private fun applyListFrom(items: JSONArray?) {
        if (items == null) return
        val list = ArrayList<CartItem>()
        for (i in 0 until items.length()) {
            (items.opt(i) as? JSONObject)?.let { list.add(CartItem.fromJson(it)) }
        }
        store().replaceAll(store().data.copy(cart = list))
    }

    /** Aplica un evento remoto al store (guard LWW). */
    private fun applyEvent(fromId: String, ev: JSONObject) {
        when (ev.optString("type")) {
            "item_add" -> {
                val item = ev.optJSONObject("item") ?: return
                if (store().data.cart.size >= RoomProtocol.MAX_ITEMS) return
                store().applyRemoteRoomEvent("item_add", ev)
            }
            "item_update" -> {
                val id = ev.optString("id")
                val patch = ev.optJSONObject("patch") ?: return
                val ts = ev.optLong("ts", 0)
                val filtered = JSONObject()
                for (k in patch.keysList()) {
                    if (lww.accept(id, k, ts)) filtered.put(k, patch.opt(k))
                }
                if (filtered.length() > 0) {
                    store().applyRemoteRoomEvent("item_update",
                        JSONObject().put("id", id).put("patch", filtered))
                }
            }
            "item_remove" -> {
                val id = ev.optString("id")
                lww.clearItem(id)
                store().applyRemoteRoomEvent("item_remove", ev)
            }
            "list_clear" -> store().applyRemoteRoomEvent("list_clear", ev)
            "list_replace" -> store().applyRemoteRoomEvent("list_replace", ev)
        }
    }

    // ── Mutaciones locales (viajan por el transporte) ──

    fun localItemAdd(item: CartItem) {
        val s = _state.value
        if (s.status != RoomStatus.CONNECTED) return
        if (!s.myRole.canEdit && s.isHost) return
        val ev = RoomEvent.itemAdd(item, s.me)
        store().addToCart(RoomEvent.sanitizeItem(item))
        if (s.isHost) transport?.send(ev)
    }

    fun localItemUpdate(id: String, patch: JSONObject) {
        val s = _state.value
        if (s.status != RoomStatus.CONNECTED) return
        val ev = RoomEvent.itemUpdate(id, patch, s.me)
        // aplica local (host) o envía al host (invitado)
        if (s.isHost) {
            applyEvent(s.me, ev)
            transport?.send(ev)
        } else {
            transport?.send(ev)
        }
    }

    fun localItemRemove(id: String) {
        val s = _state.value
        if (s.status != RoomStatus.CONNECTED) return
        val ev = RoomEvent.itemRemove(id, s.me)
        if (s.isHost) {
            applyEvent(s.me, ev)
            transport?.send(ev)
        } else {
            transport?.send(ev)
        }
    }

    fun localListClear() {
        val s = _state.value
        if (s.status != RoomStatus.CONNECTED) return
        val ev = RoomEvent.listClear(s.me)
        if (s.isHost) {
            store().clearCart()
            transport?.send(ev)
        } else {
            transport?.send(ev)
        }
    }

    /** Cierra la sala (anfitrión) — reason 'closed' | 'purchase'. */
    fun closeRoom(reason: String = "closed") {
        val s = _state.value
        if (s.isHost && s.status == RoomStatus.CONNECTED) {
            transport?.send(RoomEvent.roomClosed(reason))
        }
        disconnect()
    }

    fun disconnect() {
        pulseJob?.cancel()
        transport?.disconnect()
        transport = null
        _state.value = RoomState()
    }

    /** Escucha de salas cercanas (UI del hub). */
    fun startScan(context: Context, onAd: (RoomAd) -> Unit) {
        val t = transport ?: makeTransport(RoomMode.WIFI, context).also { transport = it }
        if (t is NearbyTransport || t is LanTransport) t.startScan(onAd)
    }

    fun stopScan() {
        try { transport?.stopScan() } catch (_: Exception) { }
    }
}
