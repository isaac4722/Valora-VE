package ve.valorave.app.core

import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter

// ─── ValoraVE nativo · Modelo de datos (port de lib/core/models.dart) ──────
// Tolerante: fromJson NUNCA lanza — datos corruptos o viejos se reparan con
// defaults sensatos. JSON canónico compatible con el respaldo del Flutter.

const val K_DATA_VERSION = 12
const val K_MAX_PER_LIST = 10000

// ─── Utilidades de parsing tolerante ───────────────────────────────────────

fun dOf(v: Any?, fallback: Double = 0.0): Double {
    if (v is Number && v.toDouble().isFinite()) return v.toDouble()
    if (v is String) {
        val parsed = v.replace(",", ".").toDoubleOrNull()
        if (parsed != null && parsed.isFinite()) return parsed
    }
    return fallback
}

fun iOf(v: Any?, fallback: Int = 0): Int {
    val d = dOf(v, fallback.toDouble())
    return Math.round(d).toInt()
}

fun sOf(v: Any?, fallback: String = ""): String = when (v) {
    is String -> v
    null -> fallback
    else -> v.toString()
}

fun sOfN(v: Any?): String? = v as? String

fun numOrNull(v: Any?): Double? {
    if (v is Number && v.toDouble().isFinite()) return v.toDouble()
    if (v is String) return v.replace(",", ".").toDoubleOrNull()?.takeIf { it.isFinite() }
    return null
}

private val ISO_FLEX = DateTimeFormatter.ofPattern("yyyy-MM-dd['T'HH:mm[:ss[.SSS[SSS][SS]]]]")

fun dtOf(v: Any?): LocalDateTime? {
    val s = v as? String ?: return null
    if (s.isEmpty()) return null
    return try {
        LocalDateTime.parse(s, ISO_FLEX)
    } catch (_: Exception) {
        try {
            val ld = LocalDate.parse(s.take(10))
            ld.atStartOfDay()
        } catch (_: Exception) {
            try {
                java.time.Instant.parse(s).let { LocalDateTime.ofInstant(it, java.time.ZoneId.systemDefault()) }
            } catch (_: Exception) { null }
        }
    }
}

fun LocalDateTime.iso(): String =
    format(DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss.SSSSSS"))

fun LocalDate.isoDay(): String = format(DateTimeFormatter.ISO_LOCAL_DATE)

fun sListOf(v: Any?): List<String> {
    if (v !is JSONArray) return emptyList()
    val out = ArrayList<String>()
    for (i in 0 until v.length()) {
        val s = sOf(v.opt(i))
        if (s.isNotEmpty()) out.add(s)
    }
    return out
}

fun JSONObject?.optStr(key: String, fallback: String = ""): String = sOf(this?.opt(key), fallback)

/** keys() de android.jar es un Iterator CRUDO: lo materializamos en List<String>. */
fun JSONObject.keysList(): List<String> {
    val out = ArrayList<String>()
    val it = keys()
    while (it.hasNext()) out.add(it.next().toString())
    return out
}

// ─── RateStatus ─────────────────────────────────────────────────────────────

enum class RateStatus(val code: String, val label: String, val severity: Int) {
    OK("ok", "OK", 0),
    DEGRADED("degraded", "Respaldo", 1),
    STALE_SNAPSHOT("stale_snapshot", "Snapshot", 2),
    UNAVAILABLE("unavailable", "Sin datos", 3);

    override fun toString() = code

    companion object {
        fun parse(s: String?): RateStatus = when (s) {
            "ok" -> OK
            "stale_snapshot" -> STALE_SNAPSHOT
            "unavailable" -> UNAVAILABLE
            else -> DEGRADED
        }
        fun worst(xs: List<RateStatus>): RateStatus =
            if (xs.isEmpty()) OK else xs.maxByOrNull { it.severity }!!
    }
}

// ─── VerificationResult (§5.2) ──────────────────────────────────────────────

class VerificationResult(
    val positiveFinite: Boolean = true,
    val withinBounds: Boolean = true,
    val jumpCheckPassed: Boolean = true,
    val freshDate: Boolean = true,
    val warnings: List<String> = emptyList(),
) {
    val valid: Boolean get() = positiveFinite && withinBounds && jumpCheckPassed

    fun toJson(): JSONObject = JSONObject().apply {
        put("positiveFinite", positiveFinite)
        put("withinBounds", withinBounds)
        put("jumpCheckPassed", jumpCheckPassed)
        put("freshDate", freshDate)
        put("warnings", JSONArray(warnings))
    }

    companion object {
        fun tryParse(v: Any?): VerificationResult? {
            if (v !is JSONObject) return null
            val w = ArrayList<String>()
            val raw = v.opt("warnings")
            if (raw is JSONArray) {
                for (i in 0 until raw.length()) {
                    val s = raw.opt(i)?.toString() ?: ""
                    if (s.isNotEmpty()) w.add(s)
                }
            }
            return VerificationResult(
                positiveFinite = v.opt("positiveFinite") !is Boolean || v.optBoolean("positiveFinite"),
                withinBounds = v.opt("withinBounds") !is Boolean || v.optBoolean("withinBounds"),
                jumpCheckPassed = v.opt("jumpCheckPassed") !is Boolean || v.optBoolean("jumpCheckPassed"),
                freshDate = v.opt("freshDate") !is Boolean || v.optBoolean("freshDate"),
                warnings = w,
            )
        }
    }
}

// ─── CurrencyStatus (§6) ────────────────────────────────────────────────────

class CurrencyStatus(
    val code: String,
    val status: String,
    val sources: List<String> = emptyList(),
    val provider: String? = null,
    val tierUsed: Int? = null,
    val updatedAt: LocalDateTime? = null,
    val notice: String? = null,
) {
    val parsed: RateStatus get() = RateStatus.parse(status)

    fun toJson(): JSONObject = JSONObject().apply {
        put("code", code)
        put("status", status)
        put("sources", JSONArray(sources))
        provider?.let { put("provider", it) }
        tierUsed?.let { put("tierUsed", it) }
        updatedAt?.let { put("updatedAt", it.iso()) }
        notice?.let { put("notice", it) }
    }

    companion object {
        fun tryParse(v: Any?): CurrencyStatus {
            if (v !is JSONObject) return CurrencyStatus("USD", "ok")
            return CurrencyStatus(
                code = sOf(v.opt("code"), "USD").uppercase(),
                status = sOf(v.opt("status"), "degraded"),
                sources = sListOf(v.opt("sources")),
                provider = sOfN(v.opt("provider")),
                tierUsed = (v.opt("tierUsed") as? Number)?.let { Math.round(it.toDouble()).toInt() },
                updatedAt = dtOf(v.opt("updatedAt")),
                notice = sOfN(v.opt("notice")),
            )
        }
    }
}

// ─── RateEntry ───────────────────────────────────────────────────────────────

class RateEntry(
    val rate: Double,
    val updatedAt: LocalDateTime,
    val usdDerivedRate: Double? = null,
    val tierUsed: Int = 0,
    val status: String = "ok",
    val provider: String = "",
    val origin: String = "",
    val isSnapshotFallback: Boolean = false,
    val verification: VerificationResult? = null,
    val notice: String? = null,
) {
    val statusParsed: RateStatus get() = RateStatus.parse(status)

    fun copy(
        rate: Double = this.rate,
        updatedAt: LocalDateTime = this.updatedAt,
        usdDerivedRate: Double? = this.usdDerivedRate,
        tierUsed: Int = this.tierUsed,
        status: String = this.status,
        provider: String = this.provider,
        origin: String = this.origin,
        isSnapshotFallback: Boolean = this.isSnapshotFallback,
        verification: VerificationResult? = this.verification,
        notice: String? = this.notice,
    ) = RateEntry(rate, updatedAt, usdDerivedRate, tierUsed, status, provider, origin, isSnapshotFallback, verification, notice)

    fun toJson(): JSONObject = JSONObject().apply {
        put("rate", rate)
        put("updatedAt", updatedAt.iso())
        usdDerivedRate?.let { put("usdDerivedRate", it) }
        if (tierUsed != 0) put("tierUsed", tierUsed)
        if (status != "ok") put("status", status)
        if (provider.isNotEmpty()) put("provider", provider)
        if (origin.isNotEmpty()) put("origin", origin)
        if (isSnapshotFallback) put("isSnapshotFallback", true)
        verification?.let { put("verification", it.toJson()) }
        notice?.let { put("notice", it) }
    }

    companion object {
        fun tryParse(j: JSONObject): RateEntry? {
            val r = dOf(j.opt("rate"))
            if (r <= 0 || !r.isFinite()) return null
            return RateEntry(
                rate = r,
                updatedAt = dtOf(j.opt("updatedAt")) ?: LocalDateTime.now(),
                usdDerivedRate = numOrNull(j.opt("usdDerivedRate")),
                tierUsed = iOf(j.opt("tierUsed")),
                status = sOf(j.opt("status"), "ok"),
                provider = sOf(j.opt("provider")),
                origin = sOf(j.opt("origin")),
                isSnapshotFallback = j.opt("isSnapshotFallback") == true,
                verification = VerificationResult.tryParse(j.opt("verification")),
                notice = sOfN(j.opt("notice")),
            )
        }
    }
}

// ─── RateBoard ───────────────────────────────────────────────────────────────

class RateBoard(
    val sources: Map<String, RateEntry> = emptyMap(),
    val providers: List<String> = emptyList(),
    val degraded: List<String> = emptyList(),
    val lastUpdate: LocalDateTime? = null,
    val fetchedAt: LocalDateTime? = null,
    val overallStatus: String = "ok",
    val allFromSnapshot: Boolean = false,
    val currencyStatus: Map<String, CurrencyStatus> = emptyMap(),
    val tierSummary: Map<String, Int> = emptyMap(),
) {
    val isEmpty: Boolean get() = sources.isEmpty()
    val overallParsed: RateStatus get() = RateStatus.parse(overallStatus)

    fun copy(
        sources: Map<String, RateEntry> = this.sources,
        providers: List<String> = this.providers,
        degraded: List<String> = this.degraded,
        lastUpdate: LocalDateTime? = this.lastUpdate,
        fetchedAt: LocalDateTime? = this.fetchedAt,
        overallStatus: String = this.overallStatus,
        allFromSnapshot: Boolean = this.allFromSnapshot,
        currencyStatus: Map<String, CurrencyStatus> = this.currencyStatus,
        tierSummary: Map<String, Int> = this.tierSummary,
    ) = RateBoard(sources, providers, degraded, lastUpdate, fetchedAt, overallStatus, allFromSnapshot, currencyStatus, tierSummary)

    fun toJson(): JSONObject = JSONObject().apply {
        put("sources", JSONObject().apply { sources.forEach { (k, v) -> put(k, v.toJson()) } })
        put("providers", JSONArray(providers))
        put("degraded", JSONArray(degraded))
        lastUpdate?.let { put("lastUpdate", it.iso()) }
        fetchedAt?.let { put("fetchedAt", it.iso()) }
        put("overallStatus", overallStatus)
        put("allFromSnapshot", allFromSnapshot)
        put("currencyStatus", JSONObject().apply { currencyStatus.forEach { (k, v) -> put(k, v.toJson()) } })
        put("tierSummary", JSONObject().apply { tierSummary.forEach { (k, v) -> put(k, v) } })
    }

    companion object {
        val EMPTY = RateBoard(overallStatus = "unavailable")

        fun fromJson(j: JSONObject): RateBoard {
            val raw = j.optJSONObject("sources") ?: JSONObject()
            val sources = HashMap<String, RateEntry>()
            for (k in raw.keysList()) {
                val v = raw.optJSONObject(k)
                if (v != null) {
                    val e = RateEntry.tryParse(v)
                    if (e != null && RateSource.of(k) != null) sources[k] = e
                }
            }
            val csRaw = j.optJSONObject("currencyStatus")
            val currencyStatus = HashMap<String, CurrencyStatus>()
            if (csRaw != null) for (k in csRaw.keysList()) {
                if (k.isNotEmpty()) currencyStatus[k] = CurrencyStatus.tryParse(csRaw.opt(k))
            }
            val tsRaw = j.optJSONObject("tierSummary")
            val tierSummary = HashMap<String, Int>()
            if (tsRaw != null) for (k in tsRaw.keysList()) {
                val v = tsRaw.opt(k)
                if (k.isNotEmpty() && v is Number) tierSummary[k] = Math.round(v.toDouble()).toInt()
            }
            return RateBoard(
                sources = sources,
                providers = sListOf(j.opt("providers")),
                degraded = sListOf(j.opt("degraded")),
                lastUpdate = dtOf(j.opt("lastUpdate")),
                fetchedAt = dtOf(j.opt("fetchedAt")),
                overallStatus = sOf(j.opt("overallStatus"), "ok"),
                allFromSnapshot = j.opt("allFromSnapshot") == true,
                currencyStatus = currencyStatus,
                tierSummary = tierSummary,
            )
        }
    }
}

// ─── PriceRecord ────────────────────────────────────────────────────────────

class PriceRecord(
    val id: String,
    val price: Double,
    val originalPrice: Double,
    val currency: String,
    val quantity: Int,
    val store: String? = null,
    val notes: String? = null,
    val rate: Double,
    val sourceId: String,
    val date: LocalDateTime,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("price", price); put("originalPrice", originalPrice)
        put("currency", currency); put("quantity", quantity)
        store?.let { put("store", it) }; notes?.let { put("notes", it) }
        put("rate", rate); put("sourceId", sourceId); put("date", date.iso())
    }

    companion object {
        fun fromJson(j: JSONObject) = PriceRecord(
            id = sOf(j.opt("id")),
            price = dOf(j.opt("price")),
            originalPrice = dOf(j.opt("originalPrice")),
            currency = sOf(j.opt("currency"), "USD"),
            quantity = iOf(j.opt("quantity"), 1),
            store = sOfN(j.opt("store")),
            notes = sOfN(j.opt("notes")),
            rate = dOf(j.opt("rate")),
            sourceId = sOf(j.opt("sourceId"), "ves-bcv"),
            date = dtOf(j.opt("date")) ?: LocalDateTime.now(),
        )
    }
}

// ─── Product ────────────────────────────────────────────────────────────────

enum class Presentation(val label: String, val code: String) {
    UNIT("Unidad", "unit"), WEIGHT("Peso", "weight"), VOLUME("Volumen", "volume"), PACK("Paquete", "pack");
    companion object {
        fun from(s: String?): Presentation = when (s) {
            "weight" -> WEIGHT; "volume" -> VOLUME; "pack" -> PACK; else -> UNIT
        }
    }
}

enum class ProductCategory(val label: String, val code: String) {
    ALIMENTOS("Alimentos", "alimentos"),
    BEBIDAS("Bebidas", "bebidas"),
    LIMPIEZA("Limpieza", "limpieza"),
    HIGIENE("Higiene", "higiene"),
    FARMACIA("Farmacia", "farmacia"),
    TECNOLOGIA("Tecnología", "tecnologia"),
    OTROS("Otros", "otros");
    companion object {
        fun from(s: String?): ProductCategory =
            entries.firstOrNull { it.code == s } ?: OTROS
    }
}

data class Product(
    val id: String,
    val name: String,
    val barcode: String?,
    val category: ProductCategory,
    val presentation: Presentation,
    val size: Double,
    val sizeUnit: String?,
    val createdAt: LocalDateTime,
    val records: List<PriceRecord>,
    val unavailableSince: LocalDateTime? = null,
    val targetPrice: Double? = null,
    val targetCurrency: String = "USD",
    val metSince: LocalDateTime? = null,
) {
    val latestRecord: PriceRecord?
        get() = records.maxByOrNull { it.date }
    val isUnavailable: Boolean get() = unavailableSince != null

    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("name", name)
        barcode?.let { put("barcode", it) }
        put("category", category.code); put("presentation", presentation.code)
        put("size", size)
        sizeUnit?.let { put("sizeUnit", it) }
        put("createdAt", createdAt.iso())
        put("records", JSONArray(records.map { it.toJson() }))
        unavailableSince?.let { put("unavailableSince", it.iso()) }
        targetPrice?.let { put("targetPrice", it) }
        put("targetCurrency", targetCurrency)
        metSince?.let { put("metSince", it.iso()) }
    }

    companion object {
        fun fromJson(j: JSONObject): Product {
            val list = ArrayList<PriceRecord>()
            val raw = j.opt("records")
            if (raw is JSONArray) for (i in 0 until raw.length()) {
                (raw.opt(i) as? JSONObject)?.let { list.add(PriceRecord.fromJson(it)) }
            }
            list.sortBy { it.date }
            return Product(
                id = sOf(j.opt("id")),
                name = sOf(j.opt("name")),
                barcode = sOfN(j.opt("barcode")),
                category = ProductCategory.from(sOf(j.opt("category"), "otros")),
                presentation = Presentation.from(sOf(j.opt("presentation"), "unit")),
                size = dOf(j.opt("size"), 1.0),
                sizeUnit = sOfN(j.opt("sizeUnit")),
                createdAt = dtOf(j.opt("createdAt")) ?: LocalDateTime.now(),
                records = list,
                unavailableSince = dtOf(j.opt("unavailableSince")),
                targetPrice = numOrNull(j.opt("targetPrice")),
                targetCurrency = sOf(j.opt("targetCurrency"), "USD"),
                metSince = dtOf(j.opt("metSince")),
            )
        }
    }
}

// ─── Transaction (respaldo histórico, sin UI) ────────────────────────────────

enum class FinanceCategory(val label: String, val code: String, val isIncome: Boolean) {
    SALARIO("Salario", "salario", true),
    OTROS_INGRESOS("Otros ingresos", "otrosIngresos", true),
    ALIMENTACION("Alimentación", "alimentacion", false),
    TRANSPORTE("Transporte", "transporte", false),
    SERVICIOS("Servicios", "servicios", false),
    ENTRETENIMIENTO("Entretenimiento", "entretenimiento", false),
    SALUD("Salud", "salud", false),
    EDUCACION("Educación", "educacion", false),
    OTROS_GASTOS("Otros gastos", "otrosGastos", false);
    companion object {
        fun from(s: String?): FinanceCategory = entries.firstOrNull { it.code == s } ?: OTROS_GASTOS
    }
}

class Transaction(
    val id: String,
    val type: String,
    val category: FinanceCategory,
    val amount: Double,
    val currency: String,
    val amountUSD: Double,
    val date: LocalDateTime,
    val description: String?,
) {
    val isIncome: Boolean get() = type == "income"
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("type", type); put("category", category.code)
        put("amount", amount); put("currency", currency); put("amountUSD", amountUSD)
        put("date", date.iso()); description?.let { put("description", it) }
    }

    companion object {
        fun fromJson(j: JSONObject) = Transaction(
            id = sOf(j.opt("id")),
            type = if (sOf(j.opt("type"), "expense") == "income") "income" else "expense",
            category = FinanceCategory.from(sOf(j.opt("category"), "otrosGastos")),
            amount = dOf(j.opt("amount")),
            currency = sOf(j.opt("currency"), "USD"),
            amountUSD = dOf(j.opt("amountUSD")),
            date = dtOf(j.opt("date")) ?: LocalDateTime.now(),
            description = sOfN(j.opt("description")),
        )
    }
}

// ─── CartItem ───────────────────────────────────────────────────────────────

data class CartItem(
    val id: String,
    val productId: String? = null,
    val name: String,
    val quantity: Int,
    val price: Double,
    val currency: String,
    val barcode: String? = null,
    val checked: Boolean = false,
    val checkedBy: String? = null,
    val store: String? = null,
    val size: Double? = null,
    val sizeUnit: String? = null,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        productId?.let { put("productId", it) }
        put("name", name); put("quantity", quantity); put("price", price)
        put("currency", currency)
        barcode?.let { put("barcode", it) }
        put("checked", checked)
        checkedBy?.let { put("checkedBy", it) }
        store?.let { put("store", it) }
        size?.let { put("size", it) }
        sizeUnit?.let { put("sizeUnit", it) }
    }

    companion object {
        fun fromJson(j: JSONObject) = CartItem(
            id = sOf(j.opt("id")),
            productId = sOfN(j.opt("productId")),
            name = sOf(j.opt("name")),
            quantity = iOf(j.opt("quantity"), 1).coerceIn(1, 999),
            price = dOf(j.opt("price")),
            currency = sOf(j.opt("currency"), "USD"),
            barcode = sOfN(j.opt("barcode")),
            checked = j.opt("checked") == true,
            checkedBy = sOfN(j.opt("checkedBy")),
            store = sOfN(j.opt("store")),
            size = if (j.has("size") && j.opt("size") != null) dOf(j.opt("size")) else null,
            sizeUnit = sOfN(j.opt("sizeUnit")),
        )
    }
}

// ─── PurchaseItem / Purchase ─────────────────────────────────────────────────

class PurchaseItem(
    val name: String,
    val quantity: Int,
    val priceUSD: Double,
    val originalPrice: Double,
    val currency: String,
    val productId: String? = null,
    val store: String? = null,
    val size: Double? = null,
    val sizeUnit: String? = null,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("name", name); put("quantity", quantity); put("priceUSD", priceUSD)
        put("originalPrice", originalPrice); put("currency", currency)
        productId?.let { put("productId", it) }
        store?.let { put("store", it) }
        size?.let { put("size", it) }
        sizeUnit?.let { put("sizeUnit", it) }
    }

    companion object {
        fun fromJson(j: JSONObject) = PurchaseItem(
            name = sOf(j.opt("name")),
            quantity = iOf(j.opt("quantity"), 1).coerceIn(1, 999),
            priceUSD = dOf(j.opt("priceUSD")),
            originalPrice = dOf(j.opt("originalPrice")),
            currency = sOf(j.opt("currency"), "USD"),
            productId = sOfN(j.opt("productId")),
            store = sOfN(j.opt("store")),
            size = if (j.has("size") && j.opt("size") != null) dOf(j.opt("size")) else null,
            sizeUnit = sOfN(j.opt("sizeUnit")),
        )
    }
}

data class Purchase(
    val id: String,
    val date: LocalDateTime,
    val store: String?,
    val items: List<PurchaseItem>,
    val totalUSD: Double,
    val totalBS: Double,
    val rate: Double,
    val rateSourceId: String? = null,
    val paidTotal: Double? = null,
    val paidCurrency: String? = null,
    val paidTotalUSD: Double? = null,
    val ticketPhoto: String? = null,
    val notes: String? = null,
) {
    val paidUSD: Double
        get() {
            paidTotalUSD?.let { return it }
            val raw = paidTotal ?: return totalUSD
            if (paidCurrency == "VES" && rate > 0) return raw / rate
            return raw
        }

    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("date", date.iso())
        store?.let { put("store", it) }
        put("items", JSONArray(items.map { it.toJson() }))
        put("totalUSD", totalUSD); put("totalBS", totalBS); put("rate", rate)
        rateSourceId?.let { put("rateSourceId", it) }
        paidTotal?.let { put("paidTotal", it) }
        paidCurrency?.let { put("paidCurrency", it) }
        paidTotalUSD?.let { put("paidTotalUSD", it) }
        ticketPhoto?.let { put("ticketPhoto", it) }
        notes?.let { put("notes", it) }
    }

    companion object {
        fun fromJson(j: JSONObject): Purchase {
            val items = ArrayList<PurchaseItem>()
            val raw = j.opt("items")
            if (raw is JSONArray) for (i in 0 until raw.length()) {
                (raw.opt(i) as? JSONObject)?.let { items.add(PurchaseItem.fromJson(it)) }
            }
            return Purchase(
                id = sOf(j.opt("id")),
                date = dtOf(j.opt("date")) ?: LocalDateTime.now(),
                store = sOfN(j.opt("store")),
                items = items,
                totalUSD = dOf(j.opt("totalUSD")),
                totalBS = dOf(j.opt("totalBS")),
                rate = dOf(j.opt("rate")),
                rateSourceId = sOfN(j.opt("rateSourceId")),
                paidTotal = numOrNull(j.opt("paidTotal")),
                paidCurrency = sOfN(j.opt("paidCurrency")),
                paidTotalUSD = numOrNull(j.opt("paidTotalUSD")),
                ticketPhoto = sOfN(j.opt("ticketPhoto")),
                notes = sOfN(j.opt("notes")),
            )
        }
    }
}

class BasketItem(val productId: String, val quantity: Int) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("productId", productId); put("quantity", quantity)
    }

    companion object {
        fun fromJson(j: JSONObject) = BasketItem(sOf(j.opt("productId")), iOf(j.opt("quantity"), 1))
    }
}

// ─── RateModule / Settings ──────────────────────────────────────────────────

enum class RateModule(val code: String) {
    CONVERTER("converter"), CALCULATOR("calculator"), FINANCE("finance");
    companion object {
        fun from(s: String?): RateModule = when (s) {
            "converter" -> CONVERTER; "finance" -> FINANCE; else -> CALCULATOR
        }
    }
}

fun moduleRateKey(module: String, currency: String) = "$module:$currency"

val spikeSensitivities = mapOf("high" to 1.0, "medium" to 2.0, "low" to 3.0)

fun parseAvgPoints(raw: Any?): List<String> {
    val ids = if (raw is JSONArray) {
        (0 until raw.length()).map { sOf(raw.opt(it)) }
    } else emptyList()
    val out = ArrayList<String>()
    for (id in ids) {
        val s = RateSource.of(id) ?: continue
        val cotizableEnBs = s.quote == Currency.VES &&
            (s.base == Currency.USD || s.base == Currency.USDT)
        if (!cotizableEnBs || id == "ves-avg") continue
        if (id !in out) out.add(id)
    }
    return if (out.isEmpty()) listOf("ves-bcv", "usdt-ves") else out
}

fun parseSpikeWatch(raw: Any?): List<String> {
    val base = raw as? JSONArray
    val out = (base?.let { (0 until it.length()).mapNotNull { i -> sOf(it.opt(i)).takeIf(String::isNotEmpty) } }
        ?: listOf("ves-bcv")).filter { RateSource.of(it) != null }
    return if (out.isEmpty()) listOf("ves-bcv") else out
}

data class Settings(
    val country: String = "VE",
    val autoRefresh: Boolean = true,
    val offlineMode: Boolean = false,
    val pollMinutes: Int = 1,
    val sseUrl: String = "",
    val onboarded: Boolean = false,
    val calcCurrency: String = "VES",
    val spikeAlerts: Boolean = false,
    val spikeThreshold: Double = 2.0,
    val spikeWatch: List<String> = listOf("ves-bcv"),
    val rateSourcesByModule: Map<String, String> = emptyMap(),
    val targetBcv: Double? = null,
    val avgPoints: List<String> = listOf("ves-bcv", "usdt-ves"),
    val salaryAmount: Double? = null,
    val salaryCurrency: String = "USD",
    val salaryMode: String = "fijo",
    val salaryBase: Double? = null,
    val salaryVariable: Double? = null,
    val salaryMin: Double? = null,
    val salaryMax: Double? = null,
    val currencyOrder: List<String> = emptyList(),
    val numMode: String = "decimales",
    val precision: Int = 4,
    val homeCard: String = "tasa",
    val precisionGlobal: Boolean = false,
    val topeAlertPct: Int = 90,
) {
    val effectivePrecision: Int get() = if (precisionGlobal) precision else 2

    fun effectiveSalary(): Double? = when (salaryMode) {
        "base" -> {
            val b = salaryBase ?: salaryAmount
            if (b == null || b <= 0) null else b + (salaryVariable ?: 0.0)
        }
        "rango" -> {
            val lo = salaryMin; val hi = salaryMax
            if (lo == null || hi == null || lo <= 0 || hi < lo) null else (lo + hi) / 2
        }
        else -> salaryAmount?.takeIf { it > 0 }
    }

    fun toJson(): JSONObject = JSONObject().apply {
        put("country", country); put("autoRefresh", autoRefresh)
        put("offlineMode", offlineMode); put("pollMinutes", pollMinutes)
        put("onboarded", onboarded); put("calcCurrency", calcCurrency)
        put("spikeAlerts", spikeAlerts); put("spikeThreshold", spikeThreshold)
        put("spikeWatch", JSONArray(spikeWatch))
        put("rateSourcesByModule", JSONObject(rateSourcesByModule))
        put("rateTargetAlerts", JSONObject().put("bcv", targetBcv ?: JSONObject.NULL))
        put("avgPoints", JSONArray(avgPoints))
        salaryAmount?.let {
            put("salary", JSONObject().apply {
                put("amount", it); put("currency", salaryCurrency); put("mode", salaryMode)
                salaryBase?.let { b -> put("base", b) }
                salaryVariable?.let { v -> put("variable", v) }
                salaryMin?.let { m -> put("min", m) }
                salaryMax?.let { m -> put("max", m) }
            })
        }
        put("currencyOrder", JSONArray(currencyOrder))
        put("sseUrl", sseUrl); put("numMode", numMode)
        put("precision", precision); put("homeCard", homeCard)
        put("precisionGlobal", precisionGlobal); put("topeAlertPct", topeAlertPct)
    }

    companion object {
        fun fromJson(j: JSONObject): Settings {
            val targets = j.optJSONObject("rateTargetAlerts") ?: JSONObject()
            val salary = j.optJSONObject("salary") ?: JSONObject()
            return Settings(
                country = Country.from(sOf(j.opt("country"), "VE")).code,
                autoRefresh = j.opt("autoRefresh") != false,
                offlineMode = j.opt("offlineMode") == true,
                pollMinutes = iOf(j.opt("pollMinutes"), 1).coerceIn(1, 60),
                sseUrl = sOf(j.opt("sseUrl"), "").trim(),
                onboarded = j.opt("onboarded") == true,
                calcCurrency = sOf(j.opt("calcCurrency"), "VES").uppercase(),
                spikeAlerts = j.opt("spikeAlerts") == true,
                spikeThreshold = dOf(j.opt("spikeThreshold"), 2.0).coerceIn(0.5, 5.0),
                spikeWatch = parseSpikeWatch(j.opt("spikeWatch")),
                rateSourcesByModule = j.optJSONObject("rateSourcesByModule")?.let { o ->
                    val m = HashMap<String, String>()
                    for (k in o.keysList()) m[k] = sOf(o.opt(k))
                    m
                } ?: emptyMap(),
                targetBcv = numOrNull(if (targets.has("bcv") && !targets.isNull("bcv")) targets.opt("bcv") else j.opt("targetBcv")),
                avgPoints = parseAvgPoints(j.opt("avgPoints")),
                salaryAmount = if (salary.has("amount") && !salary.isNull("amount")) dOf(salary.opt("amount")) else null,
                salaryCurrency = sOf(salary.opt("currency"), "USD").uppercase(),
                salaryMode = when (sOf(salary.opt("mode"), "fijo")) {
                    "base" -> "base"; "rango" -> "rango"; else -> "fijo"
                },
                salaryBase = if (salary.has("base") && !salary.isNull("base")) dOf(salary.opt("base")) else null,
                salaryVariable = if (salary.has("variable") && !salary.isNull("variable")) dOf(salary.opt("variable")) else null,
                salaryMin = if (salary.has("min") && !salary.isNull("min")) dOf(salary.opt("min")) else null,
                salaryMax = if (salary.has("max") && !salary.isNull("max")) dOf(salary.opt("max")) else null,
                currencyOrder = sListOf(j.opt("currencyOrder")),
                numMode = if (sOf(j.opt("numMode"), "decimales") == "redondeo") "redondeo" else "decimales",
                precision = iOf(j.opt("precision"), 4).coerceIn(2, 6),
                homeCard = if (sOf(j.opt("homeCard")) in setOf("tasa", "mes", "actividad")) sOf(j.opt("homeCard")) else "tasa",
                precisionGlobal = j.opt("precisionGlobal") == true,
                topeAlertPct = iOf(j.opt("topeAlertPct"), 90).coerceIn(50, 99),
            )
        }
    }
}

class Budget(val amount: Double = 0.0, val currency: String = "VES") {
    fun toJson(): JSONObject = JSONObject().apply {
        put("amount", amount); put("currency", currency)
    }

    companion object {
        fun fromJson(j: JSONObject) = Budget(dOf(j.opt("amount")), sOf(j.opt("currency"), "VES"))
    }
}

data class ConverterState(
    val from: String = "USD",
    val to: String = "VES",
    val precision: Int = 2,
) {
    companion object {
        fun fromJson(j: JSONObject): ConverterState {
            val from = sOf(j.opt("from"), "USD").uppercase()
            var to = sOf(j.opt("to"), "VES").uppercase()
            if (to == from) to = if (from == "USD") "VES" else "USD"
            return ConverterState(from, to, iOf(j.opt("precision"), 2).coerceIn(2, 6))
        }
    }
    fun toJson(): JSONObject = JSONObject().apply {
        put("from", from); put("to", to); put("precision", precision)
    }
}

// ─── Notificaciones del centro ──────────────────────────────────────────────

enum class NotifKind(val code: String) {
    SPIKE("spike"), TARGET("target"), THRESHOLD("threshold"), GAP("gap"),
    DAILY("daily"), REMINDER("reminder"), BCV("bcv"), TEST("test"), INFO("info");
    companion object {
        fun from(s: String?): NotifKind = entries.firstOrNull { it.code == s } ?: INFO
    }
}

class NotificationItem(
    val id: String,
    val kind: NotifKind,
    val title: String,
    val body: String,
    val at: LocalDateTime,
    val read: Boolean = false,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("kind", kind.code); put("title", title)
        put("body", body); put("at", at.iso()); put("read", read)
    }

    companion object {
        fun fromJson(j: JSONObject) = NotificationItem(
            id = sOf(j.opt("id")),
            kind = NotifKind.from(sOf(j.opt("kind"), "info")),
            title = sOf(j.opt("title")),
            body = sOf(j.opt("body")),
            at = dtOf(j.opt("at")) ?: LocalDateTime.now(),
            read = j.opt("read") == true,
        )
    }
}

class RecentConversion(
    val amount: Double,
    val from: String,
    val to: String,
    val at: LocalDateTime,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("amount", amount); put("from", from); put("to", to); put("at", at.iso())
    }

    companion object {
        fun fromJson(j: JSONObject) = RecentConversion(
            dOf(j.opt("amount")), sOf(j.opt("from"), "USD"),
            sOf(j.opt("to"), "VES"), dtOf(j.opt("at")) ?: LocalDateTime.now(),
        )
    }
}

class SnapshotPoint(val sourceId: String, val day: String, val rate: Double) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("sourceId", sourceId); put("day", day); put("rate", rate)
    }

    companion object {
        fun fromJson(j: JSONObject) = SnapshotPoint(
            sOf(j.opt("sourceId")), sOf(j.opt("day")), dOf(j.opt("rate")))
        fun dayKey(d: LocalDate): String = d.isoDay()
    }
}

class CustomRate(val id: String, val name: String, val bsPerUsd: Double) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("name", name); put("bsPerUsd", bsPerUsd)
    }

    companion object {
        fun tryParse(j: JSONObject): CustomRate? {
            val id = sOf(j.opt("id"))
            val name = sOf(j.opt("name")).trim()
            val v = dOf(j.opt("bsPerUsd"))
            if (id.isEmpty() || name.isEmpty() || v <= 0 || !v.isFinite()) return null
            return CustomRate(id, name, v)
        }
    }
}

// ─── Datos de cobro (v50) ───────────────────────────────────────────────────

fun soloDigitos(s: String): String = s.replace(Regex("[^0-9]"), "")

fun fmtDocVe(s: String): String {
    val raw = s.trim().uppercase()
    if (raw.isEmpty()) return ""
    val tipo = raw[0]
    val tieneTipo = "VEJGP".contains(tipo) && raw.length > 1
    val digitos = soloDigitos(if (tieneTipo) raw.substring(1) else raw)
    if (digitos.isEmpty()) return if (tieneTipo) "$tipo-" else ""
    val sb = StringBuilder()
    for (i in digitos.indices) {
        if (i > 0 && (digitos.length - i) % 3 == 0) sb.append('.')
        sb.append(digitos[i])
    }
    return if (tieneTipo) "$tipo-$sb" else sb.toString()
}

fun fmtPhoneVe(s: String): String {
    val d = soloDigitos(s)
    if (d.isEmpty()) return ""
    if (d.length == 11 && d.startsWith("0"))
        return "${d.substring(0, 4)}-${d.substring(4, 7)} ${d.substring(7)}"
    if (d.length == 10)
        return "${d.substring(0, 3)}-${d.substring(3, 6)}-${d.substring(6)}"
    return d
}

fun fmtDigits4(s: String): String {
    val d = soloDigitos(s)
    if (d.length < 12) return s.trim()
    val sb = StringBuilder()
    for (i in d.indices) {
        if (i > 0 && i % 4 == 0) sb.append(' ')
        sb.append(d[i])
    }
    return sb.toString()
}

fun fmtAccountNumber(s: String, country: String): String =
    if (country == "MX" || country == "VE" || country == "US" || country == "CO")
        fmtDigits4(s) else s.trim()

val K_DOC_TYPES_BY_COUNTRY = mapOf(
    "VE" to listOf("V", "E", "J", "G", "P"),
    "CO" to listOf("CC", "CE", "NIT", "TI", "PA"),
    "BR" to listOf("CPF", "CNPJ"),
)

private fun groupThousands(digits: String): String {
    val sb = StringBuilder()
    for (i in digits.indices) {
        if (i > 0 && (digits.length - i) % 3 == 0) sb.append('.')
        sb.append(digits[i])
    }
    return sb.toString()
}

fun docDisplay(country: String, docType: String, docId: String): String {
    if (country == "VE" && docType == "P") {
        val alnum = docId.trim().uppercase().replace(Regex("[^A-Z0-9]"), "")
        return if (alnum.isEmpty()) "" else "P-$alnum"
    }
    val digits = soloDigitos(docId)
    if (country == "VE") {
        if (docType.isNotEmpty() && "VEJGP".contains(docType)) return fmtDocVe(docType + digits)
        return fmtDocVe(docId)
    }
    if (country == "CO") {
        val dots = if (digits.isEmpty()) docId.trim() else groupThousands(digits)
        return if (docType.isEmpty()) dots else "$docType $dots"
    }
    if (country == "BR") {
        if (docType == "CPF" && digits.length == 11)
            return "CPF ${digits.substring(0, 3)}.${digits.substring(3, 6)}.${digits.substring(6, 9)}-${digits.substring(9)}"
        if (docType == "CNPJ" && digits.length == 14)
            return "CNPJ ${digits.substring(0, 2)}.${digits.substring(2, 5)}.${digits.substring(5, 8)}/${digits.substring(8, 12)}-${digits.substring(12)}"
        val grouped = if (digits.isEmpty()) docId.trim() else groupThousands(digits)
        return if (docType.isEmpty()) grouped else "$docType $grouped"
    }
    return docId.trim()
}

enum class PayAccountKind(val label: String) {
    PAGO_MOVIL("Pago Móvil"), TRANSFERENCIA("Transferencia"), ZELLE("Zelle");
    val wire: String get() = name.lowercase()

    companion object {
        fun tryParseKind(raw: String?): PayAccountKind? = when (raw?.trim()) {
            "pagoMovil" -> PAGO_MOVIL
            "transferencia" -> TRANSFERENCIA
            "zelle" -> ZELLE
            else -> null
        }
    }
}

data class PayAccount(
    val id: String,
    val kind: PayAccountKind,
    val bank: String = "",
    val type: String = "corriente",
    val number: String = "",
    val docId: String = "",
    val docType: String = "",
    val phone: String = "",
    val concept: String = "",
    val label: String = "",
    val holderName: String = "",
    val country: String = "VE",
    val routing: String = "",
    val isDefault: Boolean = false,
) {
    val isSavings: Boolean get() = type == "ahorro"
    val typeLabel: String get() = if (isSavings) "Ahorro" else "Corriente"
    val cobraEnBs: Boolean get() = country == "VE" && kind != PayAccountKind.ZELLE

    val countryLabel: String
        get() = when (country) {
            "CO" -> "Colombia"; "MX" -> "México"; "US" -> "Estados Unidos"
            "BR" -> "Brasil"; else -> "Venezuela"
        }

    val displayLabel: String
        get() {
            val alias = label.trim()
            if (alias.isNotEmpty()) return alias
            return when (kind) {
                PayAccountKind.PAGO_MOVIL -> "$bank · ${PayAccountKind.PAGO_MOVIL.label}"
                PayAccountKind.TRANSFERENCIA -> "$bank · $typeLabel"
                PayAccountKind.ZELLE ->
                    if (holderName.trim().isEmpty()) PayAccountKind.ZELLE.label
                    else "${PayAccountKind.ZELLE.label} · ${holderName.trim()}"
            }
        }

    private val docLabelVe: String
        get() = when (docType) {
            "J", "G" -> "RIF"
            "P" -> "Doc."
            else -> "C.I"
        }

    val dataLines: List<Pair<String, String>>
        get() {
            val raw: List<Pair<String, String>> = when (kind) {
                PayAccountKind.PAGO_MOVIL -> buildList {
                    add("Banco" to (if (country == "VE") bankWithCode(bank) else bank))
                    add(docLabelVe to docDisplay("VE", docType, docId))
                    add("Teléfono" to fmtPhoneVe(phone))
                    if (concept.trim().isNotEmpty()) add("Concepto" to concept.trim())
                }
                PayAccountKind.TRANSFERENCIA -> when (country) {
                    "US" -> listOf(
                        "Banco" to bank, "Routing" to routing,
                        "Cuenta" to fmtAccountNumber(number, "US"))
                    "MX" -> listOf(
                        "Banco" to bank,
                        "CLABE" to fmtAccountNumber(number, "MX"),
                        "RFC" to docId)
                    "CO" -> listOf(
                        "Banco" to bank,
                        "Cuenta ${typeLabel.lowercase()}" to fmtAccountNumber(number, "CO"),
                        "Cédula" to docDisplay("CO", docType, docId))
                    "BR" -> listOf(
                        "Banco" to bank, "Agência" to routing, "Cuenta" to number,
                        (if (docType.isEmpty()) "Documento" else docType) to docDisplay("BR", docType, docId))
                    else -> listOf(
                        "Banco" to bankWithCode(bank),
                        "Cuenta ${typeLabel.lowercase()}" to fmtAccountNumber(number, "VE"),
                        docLabelVe to docDisplay("VE", docType, docId))
                }
                PayAccountKind.ZELLE -> listOf(
                    "Titular" to holderName.trim(), "Zelle" to phone)
            }
            return raw.filter { it.second.trim().isNotEmpty() }
        }

    val missingFields: List<String>
        get() = when (kind) {
            PayAccountKind.PAGO_MOVIL -> buildList {
                if (bank.trim().isEmpty()) add("el banco")
                if (docId.trim().isEmpty()) add("el tipo y número de documento")
                if (phone.trim().isEmpty()) add("el teléfono")
            }
            PayAccountKind.TRANSFERENCIA -> buildList {
                if (bank.trim().isEmpty()) add("el banco")
                if (country == "US" && routing.trim().isEmpty()) add("el routing (9 dígitos)")
                if (country == "BR" && routing.trim().isEmpty()) add("la agência (4 o 5 dígitos)")
                if (number.trim().isEmpty())
                    add(if (country == "MX") "la CLABE (18 dígitos)" else "el número de cuenta")
                if (country != "US" && country != "MX" && docId.trim().isEmpty())
                    add("el tipo y número de documento")
            }
            PayAccountKind.ZELLE -> buildList {
                if (holderName.trim().isEmpty()) add("el titular")
                if (phone.trim().isEmpty()) add("el correo o teléfono de EE. UU.")
            }
        }

    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id); put("kind", kind.wire); put("bank", bank); put("type", type)
        put("number", number); put("docId", docId); put("docType", docType)
        put("phone", phone); put("concept", concept); put("label", label)
        put("holderName", holderName); put("country", country)
        put("routing", routing); put("isDefault", isDefault)
    }

    companion object {
        fun tryParse(j: JSONObject): PayAccount? {
            val id = sOf(j.opt("id"))
            if (id.isEmpty()) return null
            val bank = sOf(j.opt("bank")).trim()
            val number = sOf(j.opt("number")).trim()
            val phone = sOf(j.opt("phone")).trim()
            val kind = PayAccountKind.tryParseKind(sOf(j.opt("kind")))
                ?: (if (number.isNotEmpty()) PayAccountKind.TRANSFERENCIA
                    else if (phone.isNotEmpty()) PayAccountKind.PAGO_MOVIL else null)
                ?: return null
            when (kind) {
                PayAccountKind.PAGO_MOVIL -> if (bank.isEmpty() && phone.isEmpty()) return null
                PayAccountKind.TRANSFERENCIA -> if (bank.isEmpty() || number.isEmpty()) return null
                PayAccountKind.ZELLE ->
                    if (phone.isEmpty() && sOf(j.opt("holderName")).trim().isEmpty()) return null
            }
            val country = sOf(j.opt("country"), "VE").uppercase().let {
                if (it in setOf("VE", "CO", "MX", "US", "BR")) it else "VE"
            }
            val docId = sOf(j.opt("docId")).trim()
            return PayAccount(
                id = id,
                kind = kind,
                bank = bank,
                type = if (sOf(j.opt("type"), "corriente") == "ahorro") "ahorro" else "corriente",
                number = number,
                docId = docId,
                docType = migrateDocType(sOf(j.opt("docType")).trim().uppercase(), docId, country),
                phone = phone,
                concept = sOf(j.opt("concept")).trim(),
                label = sOf(j.opt("label")).trim(),
                holderName = sOf(j.opt("holderName")).trim(),
                country = country,
                routing = sOf(j.opt("routing")).trim(),
                isDefault = j.opt("isDefault") == true,
            )
        }

        private fun migrateDocType(raw: String, docId: String, country: String): String {
            val tipos = K_DOC_TYPES_BY_COUNTRY[country] ?: emptyList()
            if (raw.isNotEmpty() && tipos.contains(raw)) return raw
            val prefix = docId.trim().uppercase()
            if (prefix.isNotEmpty()) for (t in tipos) if (prefix.startsWith(t)) return t
            return when (country) {
                "VE" -> "V"; "CO" -> "CC"; else -> ""
            }
        }
    }
}

// ─── AppData ────────────────────────────────────────────────────────────────

class AppData(
    val version: Int = K_DATA_VERSION,
    val board: RateBoard = RateBoard.EMPTY,
    val rateSource: Map<String, String> = mapOf(
        "USD" to "usd", "VES" to "ves-bcv", "COP" to "cop-trm",
        "EUR" to "eur-ves-oficial", "BRL" to "brl-br", "MXN" to "mxn-banxico"),
    val manualRates: Map<String, Double> = emptyMap(),
    val manualPairRates: Map<String, Double> = emptyMap(),
    val converter: ConverterState = ConverterState(),
    val products: List<Product> = emptyList(),
    val transactions: List<Transaction> = emptyList(),
    val cart: List<CartItem> = emptyList(),
    val purchases: List<Purchase> = emptyList(),
    val budget: Budget = Budget(),
    val basket: List<BasketItem> = emptyList(),
    val stores: List<String> = emptyList(),
    val settings: Settings = Settings(),
    val customRates: List<CustomRate> = emptyList(),
    val accounts: List<PayAccount> = emptyList(),
) {
    fun copy(
        version: Int = this.version, board: RateBoard = this.board,
        rateSource: Map<String, String> = this.rateSource,
        manualRates: Map<String, Double> = this.manualRates,
        manualPairRates: Map<String, Double> = this.manualPairRates,
        converter: ConverterState = this.converter,
        products: List<Product> = this.products,
        transactions: List<Transaction> = this.transactions,
        cart: List<CartItem> = this.cart,
        purchases: List<Purchase> = this.purchases,
        budget: Budget = this.budget,
        basket: List<BasketItem> = this.basket,
        stores: List<String> = this.stores,
        settings: Settings = this.settings,
        customRates: List<CustomRate> = this.customRates,
        accounts: List<PayAccount> = this.accounts,
    ) = AppData(version, board, rateSource, manualRates, manualPairRates, converter,
        products, transactions, cart, purchases, budget, basket, stores, settings,
        customRates, accounts)

    fun toJson(): JSONObject = JSONObject().apply {
        put("version", version)
        put("board", board.toJson())
        put("rateSource", JSONObject(rateSource))
        put("manualRates", JSONObject(manualRates))
        put("manualPairRates", JSONObject(manualPairRates))
        put("converter", converter.toJson())
        put("products", JSONArray(products.map { it.toJson() }))
        put("transactions", JSONArray(transactions.map { it.toJson() }))
        put("cart", JSONArray(cart.map { it.toJson() }))
        put("purchases", JSONArray(purchases.map { it.toJson() }))
        put("budget", budget.toJson())
        put("basket", JSONArray(basket.map { it.toJson() }))
        put("stores", JSONArray(stores))
        put("settings", settings.toJson())
        put("customRates", JSONArray(customRates.map { it.toJson() }))
        put("accounts", JSONArray(accounts.map { it.toJson() }))
    }

    companion object {
        private fun <T> listFrom(raw: Any?, parse: (JSONObject) -> T): List<T> {
            if (raw !is JSONArray) return emptyList()
            val out = ArrayList<T>()
            for (i in 0 until raw.length()) {
                (raw.opt(i) as? JSONObject)?.let { out.add(parse(it)) }
            }
            return out
        }

        fun fromJson(j: JSONObject): AppData = AppData(
            version = iOf(j.opt("version"), K_DATA_VERSION),
            board = j.optJSONObject("board")?.let { RateBoard.fromJson(it) } ?: RateBoard.EMPTY,
            rateSource = j.optJSONObject("rateSource")?.let { o ->
                val m = HashMap<String, String>()
                for (k in o.keysList()) m[k.uppercase()] = sOf(o.opt(k))
                m
            } ?: emptyMap(),
            manualRates = j.optJSONObject("manualRates")?.let { o ->
                val m = HashMap<String, Double>()
                for (k in o.keysList()) m[k] = dOf(o.opt(k))
                m
            } ?: emptyMap(),
            manualPairRates = j.optJSONObject("manualPairRates")?.let { o ->
                val m = HashMap<String, Double>()
                for (k in o.keysList()) m[k] = dOf(o.opt(k))
                m
            } ?: emptyMap(),
            converter = j.optJSONObject("converter")?.let { ConverterState.fromJson(it) } ?: ConverterState(),
            products = listFrom(j.opt("products")) { Product.fromJson(it) },
            transactions = listFrom(j.opt("transactions")) { Transaction.fromJson(it) },
            cart = listFrom(j.opt("cart")) { CartItem.fromJson(it) },
            purchases = listFrom(j.opt("purchases")) { Purchase.fromJson(it) },
            budget = j.optJSONObject("budget")?.let { Budget.fromJson(it) } ?: Budget(),
            basket = listFrom(j.opt("basket")) { BasketItem.fromJson(it) },
            stores = sListOf(j.opt("stores")),
            settings = j.optJSONObject("settings")?.let { Settings.fromJson(it) } ?: Settings(),
            customRates = listFrom(j.opt("customRates")) { CustomRate.tryParse(it) }
                .filterNotNull().take(8),
            accounts = listFrom(j.opt("accounts")) { PayAccount.tryParse(it) }
                .filterNotNull().take(4),
        )
    }
}
