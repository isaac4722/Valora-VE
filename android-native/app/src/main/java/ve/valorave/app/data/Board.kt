package ve.valorave.app.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import ve.valorave.app.core.dOf
import ve.valorave.app.core.keysList
import ve.valorave.app.core.dtOf
import ve.valorave.app.core.numOrNull
import ve.valorave.app.core.sOf
import ve.valorave.app.core.sOfN
import java.time.Duration
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.concurrent.TimeUnit
import kotlin.math.abs
import ve.valorave.app.core.Currency
import ve.valorave.app.core.CurrencyStatus
import ve.valorave.app.core.RateBoard
import ve.valorave.app.core.RateEntry
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.RateStatus
import ve.valorave.app.core.SnapshotPoint
import ve.valorave.app.core.VerificationResult

// ─── Port de lib/data/board.dart + provider_rules.dart — motor de tasas ────

class ProviderRule(val providerId: String, val tier: Int, val enabled: Boolean, val timeoutMs: Long)

val K_PROVIDER_RULES = mapOf(
    // Capa 1 · Oficiales
    "bcv.org.ve" to ProviderRule("bcv.org.ve", 1, true, 6500),
    "datos.gov.co" to ProviderRule("datos.gov.co", 1, true, 6500),
    "bcb.gov.br" to ProviderRule("bcb.gov.br", 1, true, 6500),
    "banxico.org.mx" to ProviderRule("banxico.org.mx", 1, true, 6500),
    "frankfurter.dev" to ProviderRule("frankfurter.dev", 1, true, 7000),
    // Capa 2 · Rate-limited / P2P
    "binance-p2p" to ProviderRule("binance-p2p", 2, true, 7000),
    "criptoya.com" to ProviderRule("criptoya.com", 2, true, 7000),
    "awesomeapi.com.br" to ProviderRule("awesomeapi.com.br", 2, true, 7000),
    "open.er-api.com" to ProviderRule("open.er-api.com", 2, true, 7000),
    "calculaya.workers.dev" to ProviderRule("calculaya.workers.dev", 2, true, 4000),
    "dolarvzla.com" to ProviderRule("dolarvzla.com", 2, true, 4000),
    "coingecko.com" to ProviderRule("coingecko.com", 2, true, 7000),
    // Capa 3 · Último recurso
    "dolarapi.com" to ProviderRule("dolarapi.com", 3, true, 7000),
)

val K_SOURCE_NATIVE_TIER = mapOf(
    "ves-bcv" to 1, "eur-ves-oficial" to 1, "cop-trm" to 1, "brl-br" to 1,
    "mxn-banxico" to 1, "eur-usd" to 1,
    "usdt-ves" to 2, "usdt-usd" to 2,
    "cop-market" to 3, "eur-cop" to 3,
)

class VerificationRule(val min: Double, val max: Double, val maxJumpPct: Double, val maxFreshHours: Int?)

val K_VERIFICATION_RULES = mapOf(
    "usd" to VerificationRule(1.0, 1.0, 0.0, null),
    "ves-bcv" to VerificationRule(10.0, 5000.0, 35.0, 96),
    "usdt-ves" to VerificationRule(10.0, 5000.0, 35.0, 96),
    "cop-trm" to VerificationRule(1500.0, 10000.0, 20.0, 96),
    "cop-market" to VerificationRule(1500.0, 10000.0, 20.0, 96),
    "brl-br" to VerificationRule(2.0, 15.0, 20.0, 96),
    "mxn-banxico" to VerificationRule(10.0, 40.0, 20.0, 96),
    "eur-usd" to VerificationRule(0.4, 5000.0, 35.0, 96),
    "eur-ves-oficial" to VerificationRule(0.4, 5000.0, 35.0, 96),
    "eur-cop" to VerificationRule(0.4, 5000.0, 35.0, 96),
    "eur-brl" to VerificationRule(0.4, 5000.0, 35.0, 96),
    "eur-manual" to VerificationRule(0.4, 5000.0, 35.0, 96),
    "usdt-usd" to VerificationRule(0.5, 2.0, 20.0, 96),
)

private val K_CURRENCY_VERIFICATION = mapOf(
    "USD" to VerificationRule(1.0, 1.0, 0.0, null),
    "VES" to VerificationRule(10.0, 5000.0, 35.0, 96),
    "COP" to VerificationRule(1500.0, 10000.0, 20.0, 96),
    "BRL" to VerificationRule(2.0, 15.0, 20.0, 96),
    "MXN" to VerificationRule(10.0, 40.0, 20.0, 96),
    "EUR" to VerificationRule(0.4, 5000.0, 35.0, 96),
    "USDT" to VerificationRule(0.5, 2.0, 20.0, 96),
)

fun verificationRuleFor(sourceId: String): VerificationRule =
    K_VERIFICATION_RULES[sourceId]
        ?: K_CURRENCY_VERIFICATION[sourceId.uppercase()]
        ?: VerificationRule(0.000001, Double.MAX_VALUE, 100.0, null)

const val K_JUMP_BASELINE_MAX_AGE_HOURS = 24
const val K_SNAPSHOT_EMERGENCY_DAYS = 7

// ─── Verificación (§5.2) ────────────────────────────────────────────────────

class RateVerification(val accepted: Boolean, val result: VerificationResult, val reason: String?)

fun verifyRate(
    sourceId: String,
    rate: Double,
    updatedAt: LocalDateTime,
    previous: RateEntry?,
    now: LocalDateTime = LocalDateTime.now(),
): RateVerification {
    val rule = verificationRuleFor(sourceId)
    val warnings = ArrayList<String>()
    val positive = rate.isFinite() && rate > 0
    val within = positive && rate >= rule.min && rate <= rule.max
    var jump = true
    if (positive && previous != null && previous.rate > 0 && rule.maxJumpPct > 0) {
        val baseAge = Duration.between(previous.updatedAt, now)
        if (baseAge.toHours() < K_JUMP_BASELINE_MAX_AGE_HOURS) {
            val pct = abs(rate / previous.rate - 1) * 100
            if (pct > rule.maxJumpPct) {
                jump = false
                warnings.add("salto ${"%.1f".format(pct)} % > ${"%.0f".format(rule.maxJumpPct)} %")
            }
        }
    }
    var fresh = true
    if (positive && rule.maxFreshHours != null) {
        val age = Duration.between(updatedAt, now)
        if (age.toHours() > rule.maxFreshHours!!) {
            fresh = false
            warnings.add("publicación con más de ${rule.maxFreshHours} h")
        }
    }
    val result = VerificationResult(positive, within, jump, fresh, warnings)
    val reason = when {
        !positive -> "tasa no positiva ni finita"
        !within -> "fuera de rango ${rule.min}–${rule.max}"
        !jump -> "salto mayor a ${"%.0f".format(rule.maxJumpPct)} %"
        else -> null
    }
    return RateVerification(positive && within && jump, result, reason)
}

/** Sella una entrada viva con su proveedor y capa. */
fun annotateLive(e: RateEntry, sourceId: String, provider: String, origin: String? = null): RateEntry {
    val tier = K_PROVIDER_RULES[provider]?.tier ?: 0
    val native = K_SOURCE_NATIVE_TIER[sourceId]
    val ok = native == null || tier == native
    return e.copy(
        provider = provider,
        tierUsed = tier,
        status = if (ok) "ok" else "degraded",
        origin = origin ?: "https://$provider",
        isSnapshotFallback = false,
    )
}

// ─── Parsers puros ─────────────────────────────────────────────────────────

object Parsers {
    fun entry(rate: Double?, updatedAt: String?): RateEntry? {
        if (rate == null || !rate.isFinite() || rate <= 0) return null
        return RateEntry(rate = rate, updatedAt = dtOf(updatedAt) ?: LocalDateTime.now())
    }

    /** Punto medio compra/venta (o fix/valor/promedio). */
    fun mid(q: JSONObject?): Double {
        if (q == null) return 0.0
        fun n(k: String): Double = numOrNull(q.opt(k)) ?: 0.0
        val compra = if (n("compra") > 0) n("compra") else n("compraDolar")
        val venta = if (n("venta") > 0) n("venta") else n("ventaDolar")
        if (compra > 0 && venta > 0) return (compra + venta) / 2
        if (venta > 0) return venta
        if (compra > 0) return compra
        return if (n("fix") > 0) n("fix")
        else if (n("valor") > 0) n("valor") else n("promedio")
    }

    fun asList(v: Any?): List<JSONObject> {
        val out = ArrayList<JSONObject>()
        when (v) {
            is JSONArray -> for (i in 0 until v.length()) {
                (v.opt(i) as? JSONObject)?.let { out.add(it) }
            }
            is JSONObject -> out.add(v)
        }
        return out
    }

    /** BCV HTML oficial: `id="dolar"`/`id="euro"` → <strong>940,77040000</strong>. */
    fun parseBcvHtml(html: String): Map<String, RateEntry> {
        val out = HashMap<String, RateEntry>()
        if (html.isEmpty()) return out
        val anchors = mapOf("dolar" to "ves-bcv", "euro" to "eur-ves-oficial")
        for ((anchor, id) in anchors) {
            val m = Regex("id=\"$anchor\"[\\s\\S]{0,4000}?<strong[^>]*>\\s*([0-9][0-9.,]*)\\s*</strong>")
                .find(html) ?: continue
            val raw = m.groupValues[1].replace(".", "").replace(",", ".")
            val rate = raw.toDoubleOrNull() ?: continue
            if (!rate.isFinite() || rate <= 0) continue
            out[id] = RateEntry(rate = rate, updatedAt = LocalDateTime.now())
        }
        return out
    }

    /** DolarVZLA CDN: {current:{date,usd,eur}}. */
    fun parseDolarVzlaBcv(v: Any?, euro: Boolean): RateEntry? {
        if (v !is JSONObject) return null
        val current = v.optJSONObject("current") ?: return null
        val rate = numOrNull(current.opt(if (euro) "eur" else "usd")) ?: return null
        if (!rate.isFinite() || rate <= 0) return null
        return RateEntry(rate = rate, updatedAt = dtOf(sOf(current.opt("date"))) ?: LocalDateTime.now())
    }

    /** CalculaYa /tasas: usd, eur, usdt, remesas.COP. */
    fun parseCalculayaTasas(v: Any?): Map<String, RateEntry> {
        val out = HashMap<String, RateEntry>()
        if (v !is JSONObject) return out
        val date = dtOf(sOf(v.opt("rate_date")))
        fun e(n: Any?): RateEntry? = entry(numOrNull(n), date?.toString())
        e(v.opt("usd"))?.let { out["ves-bcv"] = it }
        e(v.opt("eur"))?.let { out["eur-ves-oficial"] = it }
        e(v.opt("usdt"))?.let { out["usdt-ves"] = it }
        val cop = v.optJSONObject("remesas")?.optJSONObject("COP")
        if (cop != null) e(cop.opt("rate_per_usd"))?.let { out["cop-market"] = it }
        return out
    }

    fun parseCoinGeckoUsd(v: Any?, coinId: String): RateEntry? {
        if (v !is JSONObject) return null
        val coin = v.optJSONObject(coinId) ?: return null
        val r = numOrNull(coin.opt("usd")) ?: return null
        if (!r.isFinite() || r <= 0) return null
        return RateEntry(rate = r, updatedAt = LocalDateTime.now())
    }

    /** AwesomeAPI json/last/USD-XXX: {"USDXXX":{"bid":"5.14",...}}. */
    fun parseAwesomePair(v: Any?, pairKey: String): RateEntry? {
        if (v !is JSONObject) return null
        val m = v.optJSONObject(pairKey) ?: return null
        val bid = m.opt("bid")?.toString()?.toDoubleOrNull() ?: return null
        if (bid <= 0) return null
        val created = dtOf(sOf(m.opt("create_date")))
        val at = created ?: m.opt("timestamp")?.toString()?.toLongOrNull()?.let {
            LocalDateTime.ofInstant(Instant.ofEpochMilli(it * 1000), ZoneId.systemDefault())
        } ?: LocalDateTime.now()
        return RateEntry(rate = bid, updatedAt = at)
    }

    /** Frankfurter latest?base=USD&symbols=X. */
    fun parseFrankfurterUsd(v: Any?, symbol: String): RateEntry? {
        if (v !is JSONObject) return null
        val rates = v.optJSONObject("rates") ?: return null
        val r = numOrNull(rates.opt(symbol)) ?: return null
        if (r <= 0) return null
        return RateEntry(rate = r, updatedAt = dtOf(sOf(v.opt("date"))) ?: LocalDateTime.now())
    }

    /** datos.gov.co TRM. */
    fun parseTrmGob(v: Any?): RateEntry? {
        val row = asList(v).firstOrNull() ?: return null
        val valor = row.opt("valor")?.toString()?.toDoubleOrNull() ?: return null
        if (valor <= 0) return null
        return RateEntry(rate = valor, updatedAt = dtOf(sOf(row.opt("vigenciadesde"))) ?: LocalDateTime.now())
    }

    /** PTAX Olinda. */
    fun parsePtaxUsd(v: Any?): RateEntry? {
        if (v !is JSONObject) return null
        val rows = v.optJSONArray("value") ?: return null
        val row = (0 until rows.length()).mapNotNull { rows.opt(it) as? JSONObject }.firstOrNull() ?: return null
        val compra = numOrNull(row.opt("cotacaoCompra")) ?: 0.0
        val venta = numOrNull(row.opt("cotacaoVenda")) ?: 0.0
        val rate = if (compra > 0 && venta > 0) (compra + venta) / 2
        else if (venta > 0) venta else compra
        if (rate <= 0 || !rate.isFinite()) return null
        return RateEntry(rate = rate, updatedAt = dtOf(sOf(row.opt("dataHoraCotacao"))) ?: LocalDateTime.now())
    }

    fun parsePtaxMoeda(v: Any?): RateEntry? = parsePtaxUsd(v)

    /** Binance P2P: mediana de anuncios. */
    fun parseBinanceP2P(v: Any?): RateEntry? {
        if (v !is JSONObject) return null
        val rows = v.optJSONArray("data") ?: return null
        val prices = ArrayList<Double>()
        for (i in 0 until rows.length()) {
            val row = rows.opt(i) as? JSONObject ?: continue
            val adv = row.optJSONObject("adv") ?: continue
            val p = numOrNull(adv.opt("price")) ?: continue
            if (p.isFinite() && p > 0) prices.add(p)
        }
        if (prices.isEmpty()) return null
        prices.sort()
        val n = prices.size
        val median = if (n % 2 == 1) prices[n / 2] else (prices[n / 2 - 1] + prices[n / 2]) / 2
        return RateEntry(rate = median, updatedAt = LocalDateTime.now())
    }

    /** CriptoYa binancep2p: ask → totalAsk → bid. */
    fun parseCriptoYa(v: Any?): RateEntry? {
        if (v !is JSONObject) return null
        val ask = numOrNull(v.opt("ask"))
        val totalAsk = numOrNull(v.opt("totalAsk"))
        val bid = numOrNull(v.opt("bid"))
        val rate = when {
            ask != null && ask > 0 -> ask
            totalAsk != null && totalAsk > 0 -> totalAsk
            bid != null && bid > 0 -> bid
            else -> return null
        }
        if (!rate.isFinite() || rate <= 0) return null
        val ts = numOrNull(v.opt("time"))
        val at = if (ts != null && ts > 0)
            LocalDateTime.ofInstant(Instant.ofEpochMilli((ts * 1000).toLong()), ZoneId.systemDefault())
        else LocalDateTime.now()
        return RateEntry(rate = rate, updatedAt = at)
    }

    /** Banxico SIE. */
    fun parseBanxicoSie(v: Any?): RateEntry? {
        if (v !is JSONObject) return null
        val series = v.optJSONObject("bmx")?.optJSONArray("series") ?: return null
        val row = (0 until series.length()).mapNotNull { series.opt(it) as? JSONObject }.firstOrNull() ?: return null
        val datos = row.optJSONArray("datos") ?: return null
        val point = (0 until datos.length()).mapNotNull { datos.opt(it) as? JSONObject }.lastOrNull() ?: return null
        val rate = numOrNull(point.opt("dato")) ?: return null
        if (!rate.isFinite() || rate <= 0) return null
        val fecha = sOf(point.opt("fecha"))
        var at: LocalDateTime? = null
        if (Regex("^\\d{4}-\\d{2}-\\d{2}").matches(fecha)) {
            at = dtOf(fecha)
        } else {
            val br = Regex("^(\\d{2})/(\\d{2})/(\\d{4})$").find(fecha)
            if (br != null) at = dtOf("${br.groupValues[3]}-${br.groupValues[2]}-${br.groupValues[1]}")
        }
        return RateEntry(rate = rate, updatedAt = at ?: LocalDateTime.now())
    }

    /** open.er-api.com v6/latest/USD. */
    fun parseErApi(v: Any?, code: String): RateEntry? {
        if (v !is JSONObject) return null
        if (sOf(v.opt("result"), "success") != "success") return null
        val r = numOrNull(v.optJSONObject("rates")?.opt(code)) ?: return null
        if (!r.isFinite() || r <= 0) return null
        val ts = numOrNull(v.opt("time_last_update_unix"))
        val at = if (ts != null && ts > 0)
            LocalDateTime.ofInstant(Instant.ofEpochMilli((ts * 1000).toLong()), ZoneId.systemDefault())
        else LocalDateTime.now()
        return RateEntry(rate = r, updatedAt = at)
    }
}

// ─── HTTP (OkHttp) con memo educado ────────────────────────────────────────

object Http {
    val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(7, TimeUnit.SECONDS)
        .readTimeout(7, TimeUnit.SECONDS)
        .writeTimeout(7, TimeUnit.SECONDS)
        .build()

    private val JSON_MEDIA = "application/json; charset=utf-8".toMediaType()

    private fun requestBuilder(url: String, timeoutMs: Long): Request.Builder {
        val b = Request.Builder().url(url)
            .header("Accept", "application/json")
            .header("User-Agent", "ValoraVE/18 (Android)")
        return b
    }

    /** GET con reintento único (650 ms) solo para 5xx/conexión. */
    fun getRaw(url: String, timeoutMs: Long = 7000): String {
        val first = try {
            val call = client.newBuilder()
                .callTimeout(timeoutMs, TimeUnit.MILLISECONDS)
                .readTimeout(timeoutMs, TimeUnit.MILLISECONDS)
                .build()
                .newCall(requestBuilder(url, timeoutMs).build()).execute()
            if (first(call)) return bodyOf(call)
            null
        } catch (_: Exception) { null }
        if (first == null) {
            Thread.sleep(650)
            val call = client.newBuilder()
                .callTimeout(timeoutMs, TimeUnit.MILLISECONDS)
                .readTimeout(timeoutMs, TimeUnit.MILLISECONDS)
                .build()
                .newCall(requestBuilder(url, timeoutMs).build()).execute()
            if (first(call)) return bodyOf(call)
            throw java.io.IOException("HTTP ${code(call)}")
        }
        throw java.io.IOException("sin respuesta")
    }

    private fun first(call: okhttp3.Response): Boolean =
        (call.code in 200..499)

    private fun code(call: okhttp3.Response): Int = call.code

    private fun bodyOf(call: okhttp3.Response): String {
        call.use { return it.body?.string() ?: "" }
    }

    fun getJson(url: String, timeoutMs: Long = 7000): Any? {
        val raw = getRaw(url, timeoutMs)
        return parseJsonLenient(raw)
    }

    fun postJson(url: String, body: JSONObject, timeoutMs: Long = 7000): Any? {
        val call = client.newBuilder()
            .callTimeout(timeoutMs, TimeUnit.MILLISECONDS)
            .readTimeout(timeoutMs, TimeUnit.MILLISECONDS)
            .build()
            .newCall(
                requestBuilder(url, timeoutMs)
                    .post(body.toString().toRequestBody(JSON_MEDIA))
                    .build()
            ).execute()
        call.use {
            val raw = it.body?.string() ?: ""
            if (raw.isEmpty()) return null
            return parseJsonLenient(raw)
        }
    }

    fun parseJsonLenient(raw: String): Any? {
        if (raw.isEmpty()) return null
        val t = raw.trim()
        return if (t.startsWith("{")) JSONObject(t)
        else if (t.startsWith("[")) JSONArray(t)
        else null
    }
}

/** Memo educado con TTL por endpoint. */
class MemoFetch {
    private data class Entry(val at: LocalDateTime, val data: Any?, val ok: Boolean)
    private val memo = HashMap<String, Entry>()
    private val ttl: java.time.Duration

    constructor(ttl: java.time.Duration = java.time.Duration.ofMinutes(10)) { this.ttl = ttl }

    @Synchronized
    fun fetch(key: String, ttlOverride: java.time.Duration? = null, run: () -> Any?): Any? {
        val e = memo[key]
        if (e != null && java.time.Duration.between(e.at, LocalDateTime.now()) < (ttlOverride ?: ttl)) {
            if (!e.ok) throw java.io.IOException("memo fallo")
            return e.data
        }
        return try {
            val data = run()
            memo[key] = Entry(LocalDateTime.now(), data, true)
            data
        } catch (t: Throwable) {
            memo[key] = Entry(LocalDateTime.now(), null, false)
            throw t
        }
    }
}

class RegionBlock(
    val sources: Map<String, RateEntry>,
    val errors: List<String>,
    val providers: List<String>,
)

/** Fusión + verificación + resumen del tablero. */
object Board {

    const val CHANGE_EPS = 0.0005

    private val memoFetch = MemoFetch()

    // ── Memos compartidos ──
    private var calculayaMemo: Map<String, RateEntry>? = null
    private var calculayaMemoAt: LocalDateTime = LocalDateTime.MIN
    private var calculayaFetching = false

    @Synchronized
    private fun calculayaTasas(): Map<String, RateEntry> {
        if (Duration.between(calculayaMemoAt, LocalDateTime.now()).seconds < 30) {
            return calculayaMemo ?: emptyMap()
        }
        return try {
            val v = Http.getJson("https://calculaya-api.jalvarezgw19.workers.dev/tasas", 4000)
            calculayaMemo = Parsers.parseCalculayaTasas(v)
            calculayaMemo ?: emptyMap()
        } catch (_: Exception) {
            calculayaMemo = emptyMap()
            emptyMap()
        } finally {
            calculayaMemoAt = LocalDateTime.now()
        }
    }

    private fun frankfurterCombined(): Map<String, RateEntry>? {
        val v = try {
            memoFetch.fetch("frankfurter-latest") {
                Http.getJson("https://api.frankfurter.dev/v1/latest?base=USD&symbols=EUR,BRL,MXN", 7000)
            }
        } catch (_: Exception) { null }
        if (v !is JSONObject) return null
        val rates = v.optJSONObject("rates") ?: return null
        val date = dtOf(sOf(v.opt("date"))) ?: LocalDateTime.now()
        val out = HashMap<String, RateEntry>()
        for (k in rates.keysList()) {
            val d = numOrNull(rates.opt(k)) ?: continue
            if (d > 0) out[k] = RateEntry(rate = d, updatedAt = date)
        }
        return if (out.isEmpty()) null else out
    }

    private fun erApiLatest(): Any? =
        memoFetch.fetch("erapi-latest", java.time.Duration.ofMinutes(30)) {
            Http.getJson("https://open.er-api.com/v6/latest/USD", 7000)
        }

    // ── Bloque Venezuela ──
    fun veBlock(): RegionBlock {
        val sources = HashMap<String, RateEntry>()
        val errors = ArrayList<String>()
        val providers = LinkedHashSet<String>()

        fun place(id: String, e: RateEntry?, provider: String) {
            if (e == null || sources.containsKey(id)) return
            sources[id] = annotateLive(e, id, provider)
            providers.add(provider)
        }

        // Capa 1 · BCV HTML
        try {
            val html = memoFetch.fetch("bcv-html") {
                Http.getRaw("https://www.bcv.org.ve/", 6500)
            }
            val parsed = Parsers.parseBcvHtml(html as? String ?: "")
            if (parsed.isEmpty()) errors.add("bcv.org.ve: sin respuesta o sin valores")
            parsed.forEach { (id, e) -> place(id, e, "bcv.org.ve") }
        } catch (e: Exception) { errors.add("bcv.org.ve: ${e.message}") }
        // Capa 2 · DolarVZLA
        if (!sources.containsKey("ves-bcv") || !sources.containsKey("eur-ves-oficial")) {
            try {
                val data = memoFetch.fetch("dolarvzla-current") {
                    Http.getJson("https://rates.dolarvzla.com/bcv/current.json", 4000)
                }
                val b = Parsers.parseDolarVzlaBcv(data, euro = false)
                val eur = Parsers.parseDolarVzlaBcv(data, euro = true)
                if (b == null && eur == null) errors.add("dolarvzla.com: sin respuesta")
                place("ves-bcv", b, "dolarvzla.com")
                place("eur-ves-oficial", eur, "dolarvzla.com")
            } catch (e: Exception) { errors.add("dolarvzla.com: ${e.message}") }
        }
        // Capa 2 · CalculaYa
        if (!sources.containsKey("ves-bcv") || !sources.containsKey("eur-ves-oficial")) {
            val calc = calculayaTasas()
            place("ves-bcv", calc["ves-bcv"], "calculaya.workers.dev")
            place("eur-ves-oficial", calc["eur-ves-oficial"], "calculaya.workers.dev")
            if (!sources.containsKey("ves-bcv")) errors.add("calculaya.workers.dev: sin oficiales VE")
        }
        // Capa 2 · er-api
        if (!sources.containsKey("ves-bcv")) {
            try {
                val e = Parsers.parseErApi(erApiLatest(), "VES")
                if (e == null) errors.add("open.er-api.com: sin respuesta")
                place("ves-bcv", e, "open.er-api.com")
            } catch (e2: Exception) { errors.add("open.er-api.com: ${e2.message}") }
        }
        // Capa 3 · DolarAPI VE
        if (!sources.containsKey("ves-bcv")) {
            try {
                val dolares = Http.getJson("https://ve.dolarapi.com/v1/dolares")
                for (row in Parsers.asList(dolares)) {
                    if (sOf(row.opt("fuente")) != "oficial") continue
                    place("ves-bcv", Parsers.entry(numOrNull(row.opt("promedio")),
                        sOfN(row.opt("fechaActualizacion"))), "dolarapi.com")
                }
            } catch (e: Exception) { errors.add("ve.dolarapi/dolares: ${e.message}") }
        }
        if (!sources.containsKey("eur-ves-oficial")) {
            try {
                val euros = Http.getJson("https://ve.dolarapi.com/v1/euros")
                for (row in Parsers.asList(euros)) {
                    if (sOf(row.opt("fuente")) != "oficial") continue
                    place("eur-ves-oficial", Parsers.entry(numOrNull(row.opt("promedio")),
                        sOfN(row.opt("fechaActualizacion"))), "dolarapi.com")
                }
            } catch (e: Exception) { errors.add("ve.dolarapi/euros: ${e.message}") }
        }
        return RegionBlock(sources, errors, providers.toList())
    }

    // ── Bloque Colombia ──
    fun coBlock(): RegionBlock {
        val sources = HashMap<String, RateEntry>()
        val errors = ArrayList<String>()
        val providers = LinkedHashSet<String>()

        fun place(id: String, e: RateEntry?, provider: String) {
            if (e == null || sources.containsKey(id)) return
            sources[id] = annotateLive(e, id, provider)
            providers.add(provider)
        }

        try {
            val v = memoFetch.fetch("datosgob-trm") {
                Http.getJson("https://www.datos.gov.co/resource/32sa-8pi3.json?\$limit=1&\$order=vigenciadesde%20DESC", 6500)
            }
            val e = Parsers.parseTrmGob(v)
            if (e == null) errors.add("datos.gov.co: sin respuesta")
            place("cop-trm", e, "datos.gov.co")
        } catch (e: Exception) { errors.add("datos.gov.co: ${e.message}") }
        if (!sources.containsKey("cop-trm")) {
            try {
                val e = Parsers.parseErApi(erApiLatest(), "COP")
                if (e == null) errors.add("open.er-api.com: sin respuesta")
                place("cop-trm", e, "open.er-api.com")
            } catch (e: Exception) { errors.add("open.er-api.com: ${e.message}") }
        }
        // DolarAPI cotizaciones (mercado + eur-cop)
        try {
            val rows = Parsers.asList(Http.getJson("https://co.dolarapi.com/v1/cotizaciones"))
            for (q in rows) {
                val code = sOf(q.opt("moneda"))
                val e = Parsers.entry(Parsers.mid(q), sOfN(q.opt("fechaActualizacion"))) ?: continue
                if (code == "USD") place("cop-market", e, "dolarapi.com")
                if (code == "EUR") place("eur-cop", e, "dolarapi.com")
            }
        } catch (err: Exception) { errors.add("cotizaciones CO: ${err.message}") }
        if (!sources.containsKey("cop-trm")) {
            try {
                val v = Http.getJson("https://co.dolarapi.com/v1/trm")
                if (v is JSONObject) {
                    place("cop-trm", Parsers.entry(numOrNull(v.opt("valor")),
                        sOfN(v.opt("fechaActualizacion"))), "dolarapi.com")
                }
            } catch (err: Exception) { errors.add("cop-trm dolarapi: ${err.message}") }
        }
        if (!sources.containsKey("cop-market")) {
            try {
                place("cop-market", Parsers.parseAwesomePair(
                    Http.getJson("https://economia.awesomeapi.com.br/json/last/USD-COP"), "USDCOP"),
                    "awesomeapi.com.br")
            } catch (err: Exception) { errors.add("cop-market respaldo awesome: ${err.message}") }
        }
        if (!sources.containsKey("eur-cop")) {
            try {
                place("eur-cop", Parsers.parseAwesomePair(
                    Http.getJson("https://economia.awesomeapi.com.br/json/last/EUR-COP"), "EURCOP"),
                    "awesomeapi.com.br")
            } catch (err: Exception) { errors.add("eur-cop respaldo awesome: ${err.message}") }
        }
        if (!sources.containsKey("cop-market")) {
            val e = calculayaTasas()["cop-market"]
            place("cop-market", e, "calculaya.workers.dev")
        }
        return RegionBlock(sources, errors, providers.toList())
    }

    // ── Bloque México ──
    fun mxBlock(): RegionBlock {
        val sources = HashMap<String, RateEntry>()
        val errors = ArrayList<String>()
        val providers = LinkedHashSet<String>()

        fun place(id: String, e: RateEntry?, provider: String) {
            if (e == null || sources.containsKey(id)) return
            sources[id] = annotateLive(e, id, provider)
            providers.add(provider)
        }

        // Capa 1 · Banxico: requiere token, sin token → BCE
        val rates = frankfurterCombined()
        if (!sources.containsKey("mxn-banxico")) {
            place("mxn-banxico", rates?.get("MXN"), "frankfurter.dev")
            if (!sources.containsKey("mxn-banxico")) errors.add("frankfurter.dev: sin MXN")
        }
        if (!sources.containsKey("mxn-banxico")) {
            try {
                val e = Parsers.parseErApi(erApiLatest(), "MXN")
                if (e == null) errors.add("open.er-api.com: sin respuesta")
                place("mxn-banxico", e, "open.er-api.com")
            } catch (e: Exception) { errors.add("open.er-api.com: ${e.message}") }
        }
        if (!sources.containsKey("mxn-banxico")) {
            try {
                place("mxn-banxico", Parsers.parseAwesomePair(
                    Http.getJson("https://economia.awesomeapi.com.br/json/last/USD-MXN"), "USDMXN"),
                    "awesomeapi.com.br")
            } catch (e: Exception) { errors.add("mxn-banxico respaldo awesome: ${e.message}") }
        }
        if (!sources.containsKey("mxn-banxico")) {
            try {
                val q = Parsers.asList(Http.getJson("https://mx.dolarapi.com/v1/cotizaciones/usd")).firstOrNull()
                place("mxn-banxico", Parsers.entry(Parsers.mid(q), sOfN(q?.opt("fechaActualizacion"))), "dolarapi.com")
            } catch (err: Exception) { errors.add("mxn-banxico dolarapi: ${err.message}") }
        }
        return RegionBlock(sources, errors, providers.toList())
    }

    // ── Bloque Brasil ──
    fun brBlock(): RegionBlock {
        val sources = HashMap<String, RateEntry>()
        val errors = ArrayList<String>()
        val providers = LinkedHashSet<String>()

        fun place(id: String, e: RateEntry?, provider: String) {
            if (e == null || sources.containsKey(id)) return
            sources[id] = annotateLive(e, id, provider)
            providers.add(provider)
        }

        fun mmdd(d: LocalDate2): String =
            String.format(java.util.Locale.ROOT, "%02d-%02d-%d", d.monthValue, d.dayOfMonth, d.year)
        val t = java.time.LocalDate.now()
        val d1 = mmdd(t.minusDays(7))
        val d2 = mmdd(t)

        try {
            val v = memoFetch.fetch("ptax-usd") {
                Http.getJson(
                    "https://olinda.bcb.gov.br/olinda/servico/PTAX/versao/v1/odata/" +
                        "CotacaoDolarPeriodo(dataInicial=@dataInicial,dataFinalCotacao=@dataFinalCotacao)" +
                        "?@dataInicial='$d1'&@dataFinalCotacao='$d2'" +
                        "&\$top=1&\$orderby=dataHoraCotacao%20desc&\$format=json", 6500)
            }
            val e = Parsers.parsePtaxUsd(v)
            if (e == null) errors.add("bcb.gov.br: PTAX USD sin respuesta")
            place("brl-br", e, "bcb.gov.br")
        } catch (e: Exception) { errors.add("bcb.gov.br: ${e.message}") }
        if (!sources.containsKey("eur-brl")) {
            try {
                val v = memoFetch.fetch("ptax-eur") {
                    Http.getJson(
                        "https://olinda.bcb.gov.br/olinda/servico/PTAX/versao/v1/odata/" +
                            "CotacaoMoedaPeriodo(moeda=@moeda,dataInicial=@dataInicial,dataFinalCotacao=@dataFinalCotacao)" +
                            "?@moeda='EUR'&@dataInicial='$d1'&@dataFinalCotacao='$d2'" +
                            "&\$top=1&\$orderby=dataHoraCotacao%20desc&\$format=json", 6500)
                }
                place("eur-brl", Parsers.parsePtaxMoeda(v), "bcb.gov.br")
            } catch (e: Exception) { errors.add("bcb.gov.br EUR: ${e.message}") }
        }
        if (!sources.containsKey("brl-br")) {
            val rates = frankfurterCombined()
            place("brl-br", rates?.get("BRL"), "frankfurter.dev")
            if (!sources.containsKey("brl-br")) errors.add("frankfurter.dev: sin BRL")
        }
        val pairs = listOf(Triple("brl-br", "USD-BRL", "USDBRL"), Triple("eur-brl", "EUR-BRL", "EURBRL"))
        for ((id, pair, key) in pairs) {
            if (sources.containsKey(id)) continue
            try {
                place(id, Parsers.parseAwesomePair(
                    Http.getJson("https://economia.awesomeapi.com.br/json/last/$pair"), key),
                    "awesomeapi.com.br")
            } catch (err: Exception) { errors.add("$id respaldo awesome: ${err.message}") }
        }
        if (!sources.containsKey("brl-br")) {
            try {
                val e = Parsers.parseErApi(erApiLatest(), "BRL")
                if (e == null) errors.add("open.er-api.com: sin respuesta")
                place("brl-br", e, "open.er-api.com")
            } catch (e: Exception) { errors.add("open.er-api.com: ${e.message}") }
        }
        if (!sources.containsKey("brl-br") || !sources.containsKey("eur-brl")) {
            try {
                val rows = Parsers.asList(Http.getJson("https://br.dolarapi.com/v1/cotacoes"))
                for (q in rows) {
                    val code = sOf(q.opt("moeda"))
                    val e = Parsers.entry(Parsers.mid(q),
                        sOfN(q.opt("dataAtualizacao") ?: q.opt("fechaActualizacion"))) ?: continue
                    if (code == "USD") place("brl-br", e, "dolarapi.com")
                    if (code == "EUR") place("eur-brl", e, "dolarapi.com")
                }
            } catch (err: Exception) { errors.add("cotacoes BR: ${err.message}") }
        }
        return RegionBlock(sources, errors, providers.toList())
    }

    // ── Bloque Euro base USD ──
    fun eurBlock(): RegionBlock {
        val sources = HashMap<String, RateEntry>()
        val errors = ArrayList<String>()
        val providers = LinkedHashSet<String>()

        fun place(id: String, e: RateEntry?, provider: String) {
            if (e == null || sources.containsKey(id)) return
            sources[id] = annotateLive(e, id, provider)
            providers.add(provider)
        }

        val rates = frankfurterCombined()
        place("eur-usd", rates?.get("EUR"), "frankfurter.dev")
        if (!sources.containsKey("eur-usd")) errors.add("frankfurter.dev: sin EUR")
        if (!sources.containsKey("eur-usd")) {
            try {
                place("eur-usd", Parsers.parseAwesomePair(
                    Http.getJson("https://economia.awesomeapi.com.br/json/last/USD-EUR"), "USDEUR"),
                    "awesomeapi.com.br")
            } catch (e: Exception) { errors.add("eur-usd respaldo awesome: ${e.message}") }
        }
        if (!sources.containsKey("eur-usd")) {
            try {
                val e = Parsers.parseErApi(erApiLatest(), "EUR")
                if (e == null) errors.add("open.er-api.com: sin respuesta")
                place("eur-usd", e, "open.er-api.com")
            } catch (e: Exception) { errors.add("open.er-api.com: ${e.message}") }
        }
        return RegionBlock(sources, errors, providers.toList())
    }

    // ── Bloque Cripto ──
    fun cryptoBlock(): RegionBlock {
        val sources = HashMap<String, RateEntry>()
        val errors = ArrayList<String>()
        val providers = LinkedHashSet<String>()

        fun place(id: String, e: RateEntry?, provider: String) {
            if (e == null || sources.containsKey(id)) return
            sources[id] = annotateLive(e, id, provider)
            providers.add(provider)
        }

        try {
            val body = JSONObject().apply {
                put("page", 1); put("rows", 12); put("asset", "USDT")
                put("fiat", "VES"); put("tradeType", "BUY"); put("payTypes", JSONArray())
            }
            val v = Http.postJson("https://p2p.binance.com/bapi/c2c/v2/friendly/c2c/adv/search", body, 7000)
            val e = Parsers.parseBinanceP2P(v)
            if (e == null) errors.add("binance-p2p: sin anuncios")
            place("usdt-ves", e, "binance-p2p")
        } catch (e: Exception) { errors.add("binance-p2p: ${e.message}") }
        if (!sources.containsKey("usdt-ves")) {
            try {
                val e = Parsers.parseCriptoYa(Http.getJson("https://criptoya.com/api/binancep2p/usdt/ves", 7000))
                if (e == null) errors.add("criptoya.com: sin respuesta")
                place("usdt-ves", e, "criptoya.com")
            } catch (e: Exception) { errors.add("criptoya.com: ${e.message}") }
        }
        if (!sources.containsKey("usdt-ves")) {
            val calc = calculayaTasas()
            place("usdt-ves", calc["usdt-ves"], "calculaya.workers.dev")
            if (!sources.containsKey("usdt-ves")) errors.add("usdt-ves: sin referencia P2P")
        }
        try {
            val v = Http.getJson("https://api.coingecko.com/api/v3/simple/price?ids=tether&vs_currencies=usd")
            place("usdt-usd", Parsers.parseCoinGeckoUsd(v, "tether"), "coingecko.com")
        } catch (err: Exception) { errors.add("cripto coingecko: ${err.message}") }
        return RegionBlock(sources, errors, providers.toList())
    }

    // ── Fetch completo (6 regiones en paralelo) ──
    suspend fun fetchBoard(previous: RateBoard?, snapshots: List<SnapshotPoint2>?): BoardResult =
        withContext(Dispatchers.IO) {
            coroutineScope {
                val ve = async { veBlock() }
                val co = async { coBlock() }
                val mx = async { mxBlock() }
                val br = async { brBlock() }
                val eu = async { eurBlock() }
                val cr = async { cryptoBlock() }
                mergeRegionBlocks(listOf(ve.await(), co.await(), mx.await(), br.await(), eu.await(), cr.await()),
                    previous, snapshots)
            }
        }

    // ── Fusión pura de bloques ──
    fun mergeRegionBlocks(
        results: List<RegionBlock>,
        previous: RateBoard?,
        snapshots: List<SnapshotPoint2>? = null,
        now: LocalDateTime = LocalDateTime.now(),
    ): BoardResult {
        val live = HashMap<String, RateEntry>()
        val providers = LinkedHashSet<String>()
        val degraded = ArrayList<String>()
        for ((s, e, p) in results.map { Triple(it.sources, it.errors, it.providers) }) {
            live.putAll(s)
            degraded.addAll(e)
            providers.addAll(p)
        }
        live.keys.filter { it.startsWith("__") }.forEach { live.remove(it) }

        // Verificación de lo vivo contra el ciclo anterior
        val prev = previous?.sources ?: emptyMap()
        val verified = HashMap<String, RateEntry>()
        for ((id, e) in live) {
            val v = verifyRate(id, e.rate, e.updatedAt, prev[id], now)
            if (!v.accepted) {
                degraded.add("$id: rechazada por verificación (${v.reason})")
                continue
            }
            verified[id] = if (v.result.freshDate) e.copy(verification = v.result)
            else e.copy(verification = v.result, status = "degraded", notice = "fecha poco fresca")
        }

        // Semilla offline: lo que no llegó vivo sobrevive del ciclo anterior
        val sources = HashMap<String, RateEntry>()
        for ((id, e) in prev) {
            if (!verified.containsKey(id)) {
                sources[id] = e.copy(isSnapshotFallback = true, status = "stale_snapshot",
                    origin = "snapshot:last-known")
            }
        }
        sources.putAll(verified)

        // Último respaldo: el libro de snapshots (≤ 7 días)
        if (!snapshots.isNullOrEmpty()) {
            for (id in snapshots.map { it.sourceId }.toSet()) {
                if (sources.containsKey(id) || RateSource.of(id) == null) continue
                val e = snapshotEntryFor(snapshots, id, now) ?: continue
                sources[id] = e
                degraded.add("$id: sin respuesta en vivo · snapshot del ${e.updatedAt.toLocalDate()}")
            }
        }

        // Regla 1 (usdDerivedRate)
        val ratesMap = sources.entries.associate { it.key to it.value.rate }
        fun usdPair(id: String): String? = when (id) {
            "eur-ves-oficial" -> "ves-bcv"
            "eur-cop" -> "cop-trm"
            "eur-brl" -> "brl-br"
            else -> null
        }
        for ((id, e) in sources.toList()) {
            val def = RateSource.of(id) ?: continue
            if (def.base == Currency.USD || id == "usdt-ves") {
                sources[id] = e.copy(usdDerivedRate = e.rate)
                continue
            }
            val pair = usdPair(id)
            if (pair != null) {
                val q = ratesMap[pair] ?: 0.0
                sources[id] = e.copy(usdDerivedRate = if (q > 0) q / e.rate else null)
            }
        }

        // Diff de cambios
        val changed = ArrayList<String>()
        if (prev.isEmpty()) {
            changed.addAll(sources.keys)
        } else {
            for ((key, e) in sources) {
                val before = prev[key]
                if (before == null) changed.add(key)
                else if (before.rate > 0 && abs(e.rate - before.rate) / before.rate > CHANGE_EPS)
                    changed.add(key)
            }
            for (id in prev.keys) if (!sources.containsKey(id)) changed.add(id)
        }

        val board = summarizeBoard(RateBoard(
            sources = sources,
            providers = providers.toList(),
            degraded = degraded,
            lastUpdate = now,
            fetchedAt = now,
        ), now)
        return BoardResult(board, changed)
    }

    /** Resume el estatus del tablero (§6). */
    fun summarizeBoard(b: RateBoard, now: LocalDateTime = LocalDateTime.now()): RateBoard {
        val currencyStatus = HashMap<String, CurrencyStatus>()
        for (c in Currency.entries) {
            if (c == Currency.USD) {
                currencyStatus[c.code] = CurrencyStatus("USD", "ok",
                    provider = "usd", tierUsed = 1)
                continue
            }
            val entries = ArrayList<Pair<String, RateEntry>>()
            for (s in RateSource.all) {
                if (s.currency != c || !s.live) continue
                b.sources[s.id]?.let { entries.add(s.id to it) }
            }
            if (entries.isEmpty()) {
                currencyStatus[c.code] = CurrencyStatus(c.code, "unavailable")
                continue
            }
            val worst = RateStatus.worst(entries.map { it.second.statusParsed })
            val def = RateSource.defaultSource[c]!!
            var main = entries.first()
            for (m in entries) {
                if (m.first == def) { main = m; break }
                if (m.second.updatedAt.isAfter(main.second.updatedAt)) main = m
            }
            currencyStatus[c.code] = CurrencyStatus(
                code = c.code,
                status = worst.code,
                sources = entries.map { it.first },
                provider = main.second.provider.ifEmpty { null },
                tierUsed = main.second.tierUsed,
                updatedAt = entries.maxOf { it.second.updatedAt },
            )
        }
        val allFromSnapshot = b.sources.isNotEmpty() && b.sources.values.all { it.isSnapshotFallback }
        val withData = currencyStatus.values.filter { it.status != "unavailable" }
        val overall = if (b.sources.isEmpty()) RateStatus.UNAVAILABLE
        else RateStatus.worst(withData.map { it.parsed })
        val tierSummary = HashMap<String, Int>()
        for (e in b.sources.values) {
            val key = if (e.isSnapshotFallback) "snapshot" else "${e.tierUsed}"
            tierSummary[key] = (tierSummary[key] ?: 0) + 1
        }
        return b.copy(overallStatus = overall.code, allFromSnapshot = allFromSnapshot,
            currencyStatus = currencyStatus, tierSummary = tierSummary)
    }

    // ── SSE puro ──
    fun mergeSseSources(current: Map<String, RateEntry>, incoming: Map<String, RateEntry>): Map<String, RateEntry> {
        val merged = HashMap(current)
        for ((id, entry) in incoming) {
            val cur = merged[id]
            if (cur == null || !entry.updatedAt.isBefore(cur.updatedAt)) merged[id] = entry
        }
        return merged
    }

    fun normalizeSsePayload(raw: JSONObject): Map<String, RateEntry> {
        val sources = HashMap<String, RateEntry>()
        for (id in raw.keysList()) {
            val v = raw.optJSONObject(id) ?: continue
            RateEntry.tryParse(v)?.let { sources[id] = it }
        }
        return sources
    }

    fun verifySseSources(
        incoming: Map<String, RateEntry>,
        previous: Map<String, RateEntry>,
        now: LocalDateTime = LocalDateTime.now(),
    ): Map<String, RateEntry> {
        val out = HashMap<String, RateEntry>()
        for ((id, e) in incoming) {
            val v = verifyRate(id, e.rate, e.updatedAt, previous[id], now)
            if (!v.result.valid) continue
            out[id] = if (v.result.freshDate) e.copy(verification = v.result)
            else e.copy(verification = v.result, status = "degraded", notice = "fecha poco fresca")
        }
        return out
    }

    fun boardHasLiveSources(board: RateBoard): Boolean =
        board.sources.values.any { !it.isSnapshotFallback }
}

class BoardResult(val board: RateBoard, val changed: List<String>)

// Alias de conveniencia (evita choque de nombres con core.SnapshotPoint).
typealias SnapshotPoint2 = SnapshotPoint
typealias LocalDate2 = java.time.LocalDate
