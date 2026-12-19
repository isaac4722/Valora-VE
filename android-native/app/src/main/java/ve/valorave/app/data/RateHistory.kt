package ve.valorave.app.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.time.Duration
import java.time.LocalDate
import java.time.LocalDateTime
import ve.valorave.app.core.RateBoard
import ve.valorave.app.core.keysList
import ve.valorave.app.core.RateEntry
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.SnapshotPoint

// ─── Port de lib/data/rate_history.dart — snapshots diarios (180 días) ─────

const val K_MAX_DAYS = 180

fun appendSnapshots(store: MutableList<SnapshotPoint>, board: RateBoard, now: LocalDateTime = LocalDateTime.now()) {
    val day = SnapshotPoint.dayKey(now.toLocalDate())
    for ((id, e) in board.sources) {
        if (e.isSnapshotFallback) continue
        val idx = store.indexOfFirst { it.sourceId == id && it.day == day }
        val point = SnapshotPoint(id, day, e.rate)
        if (idx >= 0) {
            if (store[idx].rate != point.rate) store[idx] = point
        } else {
            store.add(point)
        }
    }
    prune(store, now)
}

private fun prune(store: MutableList<SnapshotPoint>, now: LocalDateTime) {
    val bySource = HashMap<String, MutableList<SnapshotPoint>>()
    for (p in store) bySource.getOrPut(p.sourceId) { ArrayList() }.add(p)
    val kept = ArrayList<SnapshotPoint>()
    for ((_, days) in bySource) {
        days.sortBy { it.day }
        val start = if (days.size > K_MAX_DAYS) days.size - K_MAX_DAYS else 0
        kept.addAll(days.subList(start, days.size))
    }
    store.clear()
    store.addAll(kept)
}

/** Serie de una fuente a [days] días (asc por día). */
fun snapshotSeries(store: List<SnapshotPoint>, sourceId: String, days: Int): List<SnapshotPoint> {
    val cutoff = SnapshotPoint.dayKey(LocalDate.now().minusDays(days.toLong()))
    return store.filter { it.sourceId == sourceId && it.day >= cutoff && it.day.isNotEmpty() }
        .sortedBy { it.day }
}

/** mergeSeries: si el mismo día existe en remoto y local, GANA REMOTO. */
fun mergeSeries(remote: List<SnapshotPoint>, local: List<SnapshotPoint>): List<SnapshotPoint> {
    val byKey = LinkedHashMap<String, SnapshotPoint>()
    for (p in local) byKey["${p.sourceId}|${p.day}"] = p
    for (p in remote) byKey["${p.sourceId}|${p.day}"] = p
    return byKey.values.sortedBy { it.day }
}

/** Profundidad de historial disponible (len bcv ?? usdt). */
fun snapshotDepth(store: List<SnapshotPoint>): Int {
    val bcv = store.count { it.sourceId == "ves-bcv" }
    if (bcv > 0) return bcv
    return store.count { it.sourceId == "usdt-ves" }
}

/** Respaldo de EMERGENCIA (≤ 7 días) del libro local. */
fun snapshotEntryFor(store: List<SnapshotPoint>, sourceId: String, now: LocalDateTime = LocalDateTime.now()): RateEntry? {
    var last: SnapshotPoint? = null
    for (p in store) {
        if (p.sourceId != sourceId || p.rate <= 0 || !p.rate.isFinite()) continue
        if (last == null || p.day > last.day) last = p
    }
    last ?: return null
    val at = try { LocalDate.parse(last.day).atTime(12, 0) } catch (_: Exception) { return null }
    if (Duration.between(at, now).toDays() >= K_SNAPSHOT_EMERGENCY_DAYS) return null
    return RateEntry(
        rate = last.rate,
        updatedAt = at,
        tierUsed = 0,
        status = "stale_snapshot",
        provider = "hive:snapshots",
        origin = "snapshot:valorave.snapshots",
        isSnapshotFallback = true,
        notice = "último valor guardado (${last.day})",
    )
}

// ─── Port de lib/data/history_api.dart — histórico remoto de tasas ─────────

class HistPoint(val date: String, val rate: Double)
class HistoryResult(val points: List<HistPoint>, val provider: String)

object HistoryApi {

    private val cache = HashMap<String, Pair<LocalDateTime, HistoryResult>>()

    private fun cached(key: String): HistoryResult? {
        val hit = cache[key] ?: return null
        if (Duration.between(hit.first, LocalDateTime.now()) > Duration.ofMinutes(10)) return null
        return hit.second
    }

    private fun store(key: String, r: HistoryResult) {
        cache[key] = LocalDateTime.now() to r
    }

    private fun ok(r: Double?): Boolean = r != null && r.isFinite() && r > 0
    private fun isIsoDate(s: String): Boolean = Regex("^\\d{4}-\\d{2}-\\d{2}$").matches(s)

    /** Venezuela: USD oficial o EUR oficial. */
    fun veHistory(eur: Boolean, days: Int = 90): HistoryResult {
        val kind = if (eur) "euros" else "dolares"
        val key = "ve-$kind-of-$days"
        cached(key)?.let { return it }
        val rows = Http.getJson("https://ve.dolarapi.com/v1/historicos/$kind") as? JSONArray
            ?: throw java.io.IOException("formato inesperado")
        val points = ArrayList<HistPoint>()
        for (i in 0 until rows.length()) {
            val row = rows.opt(i) as? JSONObject ?: continue
            if (row.optString("fuente") != "oficial") continue
            val fecha = row.optString("fecha")
            if (!isIsoDate(fecha)) continue
            val rawRate = row.opt("promedio")
            val rate = (rawRate as? Number)?.toDouble()
                ?: rawRate?.toString()?.toDoubleOrNull() ?: 0.0
            if (ok(rate)) points.add(HistPoint(fecha, rate))
        }
        if (points.isEmpty()) throw java.io.IOException("serie vacía")
        val start = if (points.size > days) points.size - days else 0
        val res = HistoryResult(points.subList(start, points.size), "ve.dolarapi.com")
        store(key, res)
        return res
    }

    /** Colombia: TRM diaria (datos.gov.co). */
    fun copHistory(days: Int): HistoryResult {
        val key = "cop-$days"
        cached(key)?.let { return it }
        val limit = if (days + 2 < 120) days + 2 else 120
        val data = Http.getJson(
            "https://www.datos.gov.co/resource/32sa-8pi3.json?\$limit=$limit&\$order=vigenciadesde%20DESC",
            9000) as? JSONArray ?: throw java.io.IOException("sin datos")
        val points = ArrayList<HistPoint>()
        for (i in 0 until data.length()) {
            val row = data.opt(i) as? JSONObject ?: continue
            val rate = row.optString("valor").toDoubleOrNull()
            val fecha = row.optString("vigenciadesde")
            if (!ok(rate) || fecha.length < 10) continue
            points.add(HistPoint(fecha.substring(0, 10), rate!!))
        }
        if (points.isEmpty()) throw java.io.IOException("TRM sin puntos")
        val res = HistoryResult(points.reversed(), "datos.gov.co · TRM")
        store(key, res)
        return res
    }

    /** BRL/MXN/EUR/COP: BCE (Frankfurter) → AwesomeAPI. */
    fun dailyHistory(pair: String, days: Int): HistoryResult {
        val key = "daily-$pair-$days"
        cached(key)?.let { return it }
        val start = LocalDate.now().minusDays((days + 12).toLong()).toString()
        try {
            val data = Http.getJson(
                "https://api.frankfurter.dev/v1/$start..?base=USD&symbols=$pair", 9000)
            val byDate = (data as? JSONObject)?.optJSONObject("rates")
            if (byDate != null) {
                val points = ArrayList<HistPoint>()
                for (date in byDate.keysList()) {
                    val rate = (byDate.opt(date) as? JSONObject)?.opt(pair)?.let {
                        (it as? Number)?.toDouble() ?: it.toString().toDoubleOrNull()
                    }
                    if (isIsoDate(date) && ok(rate)) points.add(HistPoint(date, rate!!))
                }
                if (points.isNotEmpty()) {
                    points.sortBy { it.date }
                    val s = if (points.size > days) points.size - days else 0
                    val res = HistoryResult(points.subList(s, points.size), "Frankfurter (BCE) · $pair")
                    store(key, res)
                    return res
                }
            }
        } catch (_: Exception) { /* sigue a AwesomeAPI */ }
        val capped = if (days < 180) days else 180
        val data = Http.getJson("https://economia.awesomeapi.com.br/json/daily/USD-$pair/$capped", 9000)
            as? JSONArray ?: throw java.io.IOException("sin datos")
        val points = ArrayList<HistPoint>()
        for (i in 0 until data.length()) {
            val row = data.opt(i) as? JSONObject ?: continue
            val rate = row.optString("bid").toDoubleOrNull()
            val ts = row.optString("timestamp").toDoubleOrNull()
            if (!ok(rate) || ts == null || ts <= 0) continue
            val date = java.time.Instant.ofEpochMilli((ts * 1000).toLong())
                .atZone(java.time.ZoneId.systemDefault()).toLocalDate().toString()
            points.add(HistPoint(date, rate!!))
        }
        if (points.isEmpty()) throw java.io.IOException("serie vacía")
        val res = HistoryResult(points.reversed(), "AwesomeAPI · USD-$pair")
        store(key, res)
        return res
    }

    /** Serie de una divisa según su fuente seleccionada. */
    fun seriesForSource(sourceId: String, days: Int): HistoryResult = when (sourceId) {
        "ves-bcv" -> veHistory(eur = false, days = days)
        "eur-ves-oficial" -> veHistory(eur = true, days = days)
        "cop-trm" -> copHistory(days)
        "cop-market" -> dailyHistory("COP", days)
        "brl-br" -> dailyHistory("BRL", days)
        "mxn-banxico" -> dailyHistory("MXN", days)
        "eur-usd" -> dailyHistory("EUR", days)
        else -> throw java.io.IOException("sin serie para $sourceId")
    }

    /** Tasa de una fecha exacta (o del último día hábil anterior). */
    suspend fun rateOn(
        sourceId: String,
        date: String,
        localFallback: ((String, String) -> HistPoint?)? = null,
        preferLocal: Boolean = false,
    ): HistPoint? = withContext(Dispatchers.IO) {
        if (preferLocal && localFallback != null) {
            localFallback(sourceId, date)?.let { return@withContext it }
        }
        val points = try {
            seriesForSource(sourceId, 180).points
        } catch (_: Exception) { emptyList() }
        for (i in points.indices.reversed()) {
            if (points[i].date <= date) return@withContext points[i]
        }
        localFallback?.invoke(sourceId, date)
    }

    /** Punto local de respaldo: último snapshot ≤ fecha. */
    fun localPointFor(store: List<SnapshotPoint>): (String, String) -> HistPoint? = { sourceId, date ->
        store.filter { it.sourceId == sourceId && it.day <= date && it.day.isNotEmpty() }
            .maxByOrNull { it.day }?.let { HistPoint(it.day, it.rate) }
    }
}
