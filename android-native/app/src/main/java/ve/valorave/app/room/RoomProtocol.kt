package ve.valorave.app.room

import org.json.JSONArray
import org.json.JSONObject
import java.security.SecureRandom
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec
import ve.valorave.app.core.CartItem

// ─── Protocolo de la Sala Viva (port de room_transport.dart/room_controller) ──

object RoomProtocol {
    const val CODE_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    const val MAX_ITEMS = 120
    const val MAX_GUESTS = 10
    const val MAX_MSG_BYTES = 16 * 1024
    const val RECEIVE_BUFFER = 256 * 1024
    const val CODE_LEN = 8
    const val PING_GUEST_MS = 8000L
    const val SWEEP_HOST_MS = 5000L
    const val SILENCE_DEATH_MS = 30000L
    const val SERVER_COOWNER_MS = 60000L
    val PIN_EMOJIS = listOf("🍎", "🍌", "🌵", "🐝", "⚡", "🔥", "🌙", "⭐", "🍕", "🎧", "🚀", "🦋")

    fun newCode(): String {
        val rng = SecureRandom()
        return buildString { repeat(CODE_LEN) { append(CODE_ALPHABET[rng.nextInt(CODE_ALPHABET.length)]) } }
    }

    fun newRoomId(): String = java.util.UUID.randomUUID().toString().replace("-", "").take(12)

    fun cleanName(raw: String): String {
        val t = raw.trim()
        return if (t.isEmpty()) "Comprador" else t.take(24)
    }

    /** proof = HMAC-SHA256(key=CODE|pin, data=roomId) en hex (código en mayúsculas). */
    fun proof(roomId: String, code: String, pin: String): String {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec("$code|$pin".toByteArray(Charsets.UTF_8), "HmacSHA256"))
        return mac.doFinal(roomId.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
    }

    fun sha256Hex(s: String): String {
        val d = java.security.MessageDigest.getInstance("SHA-256").digest(s.toByteArray(Charsets.UTF_8))
        return d.joinToString("") { "%02x".format(it) }
    }

    fun errorMessage(reason: String?): String = when (reason) {
        "not_found" -> "No existe esa sala"
        "bad_pin" -> "PIN de emojis incorrecto: pídele al anfitrión los emojis en orden"
        "room_full" -> "La sala está llena ($MAX_GUESTS invitados y el anfitrión)"
        "list_full" -> "La sala llegó a $MAX_ITEMS ítems"
        "too_large" -> "El mensaje pesa más de 16 KB"
        "host_lost" -> "Se perdió al anfitrión"
        "permissions" -> "Sin permiso para esa acción"
        "unavailable" -> "Este teléfono no tiene Bluetooth"
        "off" -> "Enciende el Bluetooth para usar este modo"
        "bt_timeout" -> "El Bluetooth tardó demasiado"
        "bt_connect" -> "No se pudo conectar por Bluetooth"
        "kicked" -> "Te sacaron de la sala"
        else -> reason ?: "Error de sala"
    }
}

/** Datos de una invitación (QR / Nearby / deep link). */
data class RoomInviteData(
    val roomId: String,
    val name: String,
    val host: String,
    val mode: String,
    val addr: String,
    val pin: Boolean,
)

/** Anuncio de sala cercana (WiFi/BT/Nearby). */
data class RoomAd(
    val roomId: String,
    val name: String,
    val host: String,
    val addr: String,
    val isPublic: Boolean,
    val via: String,
    val pin: Boolean = false,
)

enum class RoomRole(val label: String) {
    HOST("Anfitrión"), COPROP("Co-propietario"), EDITOR("Editor"), VIEWER("Visualizador");
    val canEdit: Boolean get() = this == HOST || this == COPROP || this == EDITOR
}

data class RoomMember(
    val id: String,
    val name: String,
    val role: RoomRole,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("name", name); put("role", role.name.lowercase())
    }
}

/** Modos de conexión. */
enum class RoomMode(val id: String, val label: String, val hint: String) {
    CERCA("cerca", "Cerca", "P2P por Google Nearby — WiFi-Direct, Bluetooth o BLE, sin internet"),
    WIFI("wifi", "WiFi o Hotspot", "Wi-Fi local: tu teléfono y el del anfitrión en la misma red"),
    BT("bt", "Bluetooth", "Bluetooth clásico — empareja y listo, sin internet"),
    SERVIDOR("servidor", "Servidor", "Relay socket.io tuyo (o de alguien de confianza) por internet");

    companion object {
        fun byId(id: String?): RoomMode = entries.firstOrNull { it.id == id } ?: CERCA
        fun timeoutFor(m: RoomMode): Long = when (m) {
            BT -> 50000L; CERCA -> 25000L; SERVIDOR -> 12000L; WIFI -> 15000L
        }
    }
}

// ─── Mensajes del protocolo ─────────────────────────────────────────────────

object RoomEvent {
    fun hello(name: String, proof: String? = null, code: String? = null, pin: String? = null): JSONObject =
        JSONObject().apply {
            put("type", "hello")
            put("name", name)
            proof?.let { put("proof", it) }
            code?.let { put("code", it) }
            pin?.let { put("pin", it) }
        }

    fun welcome(roomName: String, roomId: String, isPublic: Boolean,
                you: String, yourRole: RoomRole, members: List<RoomMember>, items: List<CartItem>): JSONObject =
        JSONObject().apply {
            put("type", "welcome")
            put("roomName", roomName)
            put("roomId", roomId)
            put("isPublic", isPublic)
            put("you", you)
            put("yourRole", yourRole.name.lowercase())
            put("members", JSONArray(members.map { it.toJson() }))
            put("items", JSONArray(items.map { sanitizeItem(it).toJson() }))
        }

    fun members(members: List<RoomMember>): JSONObject = JSONObject().apply {
        put("type", "members")
        put("members", JSONArray(members.map { it.toJson() }))
    }

    fun roomPulse(): JSONObject = JSONObject().apply { put("type", "room_pulse"); put("t", System.currentTimeMillis()) }

    fun typing(ids: List<String>): JSONObject = JSONObject().apply {
        put("type", "typing"); put("ids", JSONArray(ids))
    }

    fun itemAdd(item: CartItem, byId: String): JSONObject = JSONObject().apply {
        put("type", "item_add")
        put("item", sanitizeItem(item).toJson())
        put("byId", byId)
    }

    fun itemUpdate(id: String, patch: JSONObject, byId: String): JSONObject = JSONObject().apply {
        put("type", "item_update")
        put("id", id)
        put("patch", patch)
        put("ts", System.currentTimeMillis())
        put("byId", byId)
    }

    fun itemRemove(id: String, byId: String): JSONObject = JSONObject().apply {
        put("type", "item_remove"); put("id", id); put("byId", byId)
    }

    fun listReplace(items: List<CartItem>, byId: String): JSONObject = JSONObject().apply {
        put("type", "list_replace")
        put("items", JSONArray(items.map { sanitizeItem(it).toJson() }))
        put("byId", byId)
    }

    fun listClear(byId: String): JSONObject = JSONObject().apply {
        put("type", "list_clear"); put("byId", byId)
    }

    fun roleChange(id: String, role: RoomRole): JSONObject = JSONObject().apply {
        put("type", "role_change"); put("id", id); put("role", role.name.lowercase())
    }

    fun yourRole(role: RoomRole): JSONObject = JSONObject().apply {
        put("type", "your_role"); put("role", role.name.lowercase())
    }

    fun kicked(): JSONObject = JSONObject().apply { put("type", "kicked") }

    fun hostTransfer(newHost: String, newHostName: String, members: List<RoomMember>,
                     items: List<CartItem>, pin: String): JSONObject = JSONObject().apply {
        put("type", "host_transfer")
        put("newHost", newHost)
        put("newHostName", newHostName)
        put("members", JSONArray(members.map { it.toJson() }))
        put("items", JSONArray(items.map { sanitizeItem(it).toJson() }))
        put("pin", pin)
    }

    fun roomRenamed(name: String): JSONObject = JSONObject().apply {
        put("type", "room_renamed"); put("name", name)
    }

    fun roomClosed(reason: String): JSONObject = JSONObject().apply {
        put("type", "room_closed"); put("reason", reason)
    }

    fun memberLeft(id: String): JSONObject = JSONObject().apply {
        put("type", "member_left"); put("id", id)
    }

    fun roomError(reason: String): JSONObject = JSONObject().apply {
        put("type", "room_error"); put("reason", reason)
    }

    /** Ítem saneado al viajar (validaciones §6). */
    fun sanitizeItem(item: CartItem): CartItem = item.copy(
        id = item.id.take(64),
        name = item.name.take(200),
        quantity = item.quantity.coerceIn(1, 999),
        price = if (item.price >= 0) item.price else 0.0,
        checkedBy = item.checkedBy?.take(24),
    )
}

// ─── LWW por (itemId, campo) §6 ─────────────────────────────────────────────

class LwwGuard {
    private val stamps = HashMap<String, Long>() // "itemId|campo" → ts

    /** true si el parche pasa (ts más nuevo o compatibilidad ts<=0). */
    fun accept(itemId: String, field: String, ts: Long): Boolean {
        if (ts <= 0) return true
        val key = "$itemId|$field"
        val last = stamps[key] ?: 0L
        if (ts <= last) return false
        stamps[key] = ts
        return true
    }

    fun clearItem(itemId: String) {
        stamps.keys.filter { it.startsWith("$itemId|") }.forEach { stamps.remove(it) }
    }
}
