package ve.valorave.app.core

import java.time.LocalDateTime

// ─── Port de lib/core/analytics.dart + cachea.dart + version.dart ──────────

const val K_TARGET_EPS = 0.005

/** Dinero exacto simple: toUSD del web (rate<=0 → 0). */
fun toUSD(amount: Double, rate: Double): Double =
    if (rate <= 0) 0.0 else amount / rate

class CartTotals(
    val totalUSD: Double,
    val byCurrency: Map<String, Double>,
    val units: Int,
)

/** cartTotals del web (§3.2): la suma con dinero exacto redondeada a 1e-6. */
fun cartTotals(cart: List<CartItem>, usdOf: (Currency) -> Double): CartTotals {
    val byCurrency = HashMap<String, Double>()
    var totalUSD = 0.0
    var units = 0
    for (item in cart) {
        val line = item.quantity.toDouble() * item.price
        byCurrency[item.currency] = (byCurrency[item.currency] ?: 0.0) + line
        val u = usdOf(Currency.from(item.currency))
        if (u > 0) {
            totalUSD += line / u
        }
        units += item.quantity
    }
    return CartTotals(
        totalUSD = Math.round(totalUSD * 1e6) / 1e6,
        byCurrency = byCurrency.mapValues { Math.round(it.value * 1e6) / 1e6 },
        units = units,
    )
}

class ChangeResult(val paid: Double, val diff: Double, val missing: Double, val change: Double)

/** Vuelto (§3.2 computeChange). */
fun computeChange(totalBS: Double, paidUSD: Double, paidBS: Double, rate: Double): ChangeResult {
    if (rate <= 0) return ChangeResult(paidUSD + paidBS, 0.0, 0.0, 0.0)
    val totalUsd = totalBS / rate
    val paidTotal = paidUSD + paidBS / rate
    val diff = paidTotal - totalUsd
    if (diff < 0) return ChangeResult(paidTotal, diff, -diff, 0.0)
    return ChangeResult(paidTotal, diff, 0.0, diff * rate)
}

// ─── Precios: variación y proyección ───────────────────────────────────────

fun priceVariation(from: Double, to: Double): Double =
    if (from <= 0) 0.0 else (to / from - 1) * 100

fun totalVariation(records: List<PriceRecord>): Double {
    if (records.size < 2) return 0.0
    return priceVariation(records.first().price, records.last().price)
}

const val DAMP_PHI = 0.85

fun predictPrice(records: List<PriceRecord>, days: Int = 7): Double? {
    if (records.size < 2) return null
    val last = records.last().date
    val first = records.first().date
    if (java.time.Duration.between(first, last).toDays() < 4) return null
    var sumDaily = 0.0
    var daysCount = 0
    for (i in 1 until records.size) {
        val gap = java.time.Duration.between(records[i - 1].date, records[i].date).toDays()
        if (gap <= 0) continue
        val pct = priceVariation(records[i - 1].price, records[i].price) / 100
        sumDaily += pct * DAMP_PHI
        daysCount++
    }
    if (daysCount == 0) return null
    val daily = sumDaily / daysCount
    return records.last().price * (1 + daily * days)
}

class PersonalInflation(val usd: Double, val bs: Double?)

fun personalInflation(products: List<Product>, rateUSD: Double?): PersonalInflation {
    var usd = 0.0
    var count = 0
    for (p in products) {
        if (p.records.size < 2) continue
        usd += totalVariation(p.records)
        count++
    }
    val usdAvg = if (count > 0) usd / count else 0.0
    val bs = if (rateUSD != null && rateUSD > 0) usdAvg * rateUSD else null
    return PersonalInflation(usdAvg, bs)
}

/** Timeline de VES por día (dedupe día — la última gana). */
fun vesRateTimeline(records: List<PriceRecord>): List<PriceRecord> {
    val byDay = LinkedHashMap<String, PriceRecord>()
    for (r in records) byDay[SnapshotPoint.dayKey(r.date.toLocalDate())] = r
    return byDay.values.sortedBy { it.date }
}

class VesDevaluation(val pct: Double, val from: Double, val to: Double,
                     val fromAt: LocalDateTime, val toAt: LocalDateTime)

fun vesDevaluation(timeline: List<PriceRecord>): VesDevaluation? {
    if (timeline.size < 2) return null
    val first = timeline.first(); val last = timeline.last()
    if (first.price <= 0) return null
    return VesDevaluation((last.price / first.price - 1) * 100,
        first.price, last.price, first.date, last.date)
}

/** Precio en Bs del record con la tasa que usó al registrarse. */
fun recordPriceBS(r: PriceRecord): Double =
    if (r.currency == "VES") r.originalPrice
    else if (r.rate > 0) r.price * r.rate else 0.0

// ─── Metas de precio (§9.4) ────────────────────────────────────────────────

class TargetInfo(val met: Boolean, val pct: Double?)

fun computeTargetInfo(p: Product): TargetInfo {
    val last = p.latestRecord
    val target = p.targetPrice
    if (target == null || last == null || target <= 0) return TargetInfo(false, null)
    val pct = priceVariation(target, last.price)
    return TargetInfo(last.price < target * (1 - K_TARGET_EPS), pct)
}

// ─── Tiendas (§4) ───────────────────────────────────────────────────────────

fun normalizeStoreKey(s: String): String =
    fold(s.trim().lowercase()).replace(Regex("[^a-z0-9]"), " ").trim()

fun storeInitials(name: String): String {
    val words = name.trim().split(Regex("\\s+"))
        .filter { it.isNotEmpty() }.take(2)
        .map { it[0].uppercaseChar() }.joinToString("")
    return if (words.isEmpty()) "TI" else words
}

class StoreStat(val store: String, val totalUSD: Double, val count: Int, val last: LocalDateTime?)

fun storeStats(purchases: List<Purchase>): List<StoreStat> {
    val map = HashMap<String, Triple<Double, Int, LocalDateTime?>>()
    for (p in purchases) {
        val key = p.store ?: ""
        val cur = map[key]
        map[key] = Triple(
            (cur?.first ?: 0.0) + p.totalUSD,
            (cur?.second ?: 0) + 1,
            if (cur?.third == null || p.date.isAfter(cur.third)) p.date else cur!!.third,
        )
    }
    return map.entries.map { StoreStat(it.key, it.value.first, it.value.second, it.value.third) }
        .sortedWith(compareByDescending<StoreStat> { it.totalUSD }.thenByDescending { it.count }
            .thenByDescending { it.last ?: LocalDateTime.MIN })
}

fun storeDetail(purchases: List<Purchase>, store: String): List<Purchase> =
    purchases.filter { (it.store ?: "").trim() == store.trim() }
        .sortedByDescending { it.date }

class ProductStorePrice(val store: String, val priceUSD: Double, val date: LocalDateTime)

/** Último precio del producto por tienda (descarta quantity>1, barato primero). */
fun productStorePrices(p: Product): List<ProductStorePrice> {
    val byStore = HashMap<String, PriceRecord>()
    for (r in p.records) {
        if (r.quantity > 1) continue
        val s = r.store ?: ""
        val cur = byStore[s]
        if (cur == null || r.date.isAfter(cur.date)) byStore[s] = r
    }
    return byStore.entries.map {
        ProductStorePrice(if (it.key.isEmpty()) "Sin tienda" else it.key, it.value.price, it.value.date)
    }.sortedBy { it.priceUSD }
}

/** Sugerencia pasiva de tienda similar (q<3 → null, nunca bloquea). */
fun findSimilarStore(query: String, stores: List<String>): String? {
    val q = normalizeStoreKey(query)
    if (q.length < 3) return null
    for (s in stores) if (normalizeStoreKey(s) == q) return s
    return null
}

/** Tiendas presentes en catálogo + compras (para chips y sheet). */
fun storesInUse(products: List<Product>, purchases: List<Purchase>): List<String> {
    val set = LinkedHashSet<String>()
    for (p in products) for (r in p.records) {
        if ((r.store ?: "").trim().isNotEmpty()) set.add(r.store!!.trim())
    }
    for (p in purchases) {
        if ((p.store ?: "").trim().isNotEmpty()) set.add(p.store!!.trim())
    }
    return set.sorted()
}

// ─── Cálculo Cashea (v44) ───────────────────────────────────────────────────

class CacheaLevel(val name: String, val initialPct: Int, val maxQuotas: Int)

val K_CACHEA_LEVELS = listOf(
    CacheaLevel("Nivel 1", 60, 3), CacheaLevel("Nivel 2", 50, 3),
    CacheaLevel("Nivel 3", 40, 3), CacheaLevel("Nivel 4", 40, 6),
    CacheaLevel("Nivel 5", 40, 9), CacheaLevel("Nivel 6", 40, 12))

val K_CACHEA_QUOTAS = listOf(3, 6, 9, 12)

class CacheaQuote(val total: Double, val initialPct: Int, val quotas: Int) {
    val initial: Double get() = total * initialPct / 100
    val remaining: Double get() = total - initial
    val quota: Double get() = remaining / quotas
    val totalWithInterest: Double get() = total
    val payments: Int get() = quotas + 1

    class Payment(val label: String, val amount: Double, val daysFromNow: Int)

    val schedule: List<Payment>
        get() = buildList {
            add(Payment("Pago inicial", initial, 0))
            for (i in 1..quotas) add(Payment("Cuota $i", quota, i * 14))
        }
}

fun cacheaQuote(total: Double, initialPct: Int, quotas: Int): CacheaQuote? {
    if (!total.isFinite() || total <= 0) return null
    if (initialPct < 0 || initialPct > 100) return null
    if (quotas < 1) return null
    return CacheaQuote(total, initialPct, quotas)
}

// ─── Versión visible ────────────────────────────────────────────────────────

const val K_APP_VERSION = "1.19.0-beta+85"
const val K_APP_VERSION_VISIBLE = "62"
