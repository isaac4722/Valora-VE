package ve.valorave.app.data

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.channels.BufferOverflow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import ve.valorave.app.core.dOf
import ve.valorave.app.core.iOf
import ve.valorave.app.core.moduleRateKey
import ve.valorave.app.core.parseAvgPoints
import ve.valorave.app.core.parseSpikeWatch
import ve.valorave.app.core.sOf
import java.io.File
import java.time.LocalDateTime
import java.util.UUID
import java.util.concurrent.Executors
import ve.valorave.app.core.AppData
import ve.valorave.app.core.Budget
import ve.valorave.app.core.CartItem
import ve.valorave.app.core.ConverterState
import ve.valorave.app.core.Country
import ve.valorave.app.core.Currency
import ve.valorave.app.core.BasketItem
import ve.valorave.app.core.CustomRate
import ve.valorave.app.core.K_DATA_VERSION
import ve.valorave.app.core.K_TARGET_EPS
import ve.valorave.app.core.NotifKind
import ve.valorave.app.core.NotificationItem
import ve.valorave.app.core.PayAccount
import ve.valorave.app.core.Presentation
import ve.valorave.app.core.PriceRecord
import ve.valorave.app.core.Product
import ve.valorave.app.core.ProductCategory
import ve.valorave.app.core.Purchase
import ve.valorave.app.core.PurchaseItem
import ve.valorave.app.core.RateBoard
import ve.valorave.app.core.RateContext
import ve.valorave.app.core.RateModule
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.Transaction
import ve.valorave.app.core.RecentConversion
import ve.valorave.app.core.Settings
import ve.valorave.app.core.SnapshotPoint

// ─── Port de lib/data/store.dart — Store central (offline-first) ────────────
// Hive → archivos JSON con la MISMA forma (claves 'store'/'ring'/'points'
// dentro de cajas separadas, igual que Flutter: valorave.data.json …).

data class StoreState(
    val data: AppData = AppData(),
    val notifs: List<NotificationItem> = emptyList(),
    val snapshots: List<SnapshotPoint> = emptyList(),
)

class AppStore private constructor(context: Context) {

    companion object {
        @Volatile private var instance: AppStore? = null

        fun get(context: Context): AppStore =
            instance ?: synchronized(this) {
                instance ?: AppStore(context.applicationContext).also { instance = it }
            }

        const val K_MAX_CUSTOM_RATES = 8
        const val K_MAX_ACCOUNTS = 4
    }

    private val appContext = context.applicationContext
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    private val _state = MutableStateFlow(StoreState())
    val state: StateFlow<StoreState> = _state.asStateFlow()

    /** Evento por mutación (para haptics/toasts). */
    private val _events = MutableSharedFlow<String>(extraBufferCapacity = 64,
        onBufferOverflow = BufferOverflow.DROP_OLDEST)
    val events: SharedFlow<String> = _events

    val data: AppData get() = _state.value.data
    val products: List<Product> get() = _state.value.data.products
    val purchases: List<Purchase> get() = _state.value.data.purchases
    val cart: List<CartItem> get() = _state.value.data.cart
    val transactions: List<Transaction> get() = _state.value.data.transactions
    val stores: List<String> get() = _state.value.data.stores
    val basket: List<BasketItem> get() = _state.value.data.basket
    val board: RateBoard get() = data.board
    val settings: Settings get() = data.settings
    val notifs: List<NotificationItem> get() = _state.value.notifs
    val snapshots: List<SnapshotPoint> get() = _state.value.snapshots

    val hydrated = MutableStateFlow(false)

    lateinit var prefs: SharedPreferences

    fun newId(): String = UUID.randomUUID().toString()

    // ─── Archivos (cajas) ────────────────────────────────────────────────

    private fun boxData(): File = File(appContext.filesDir, "valorave.data.json")
    private fun boxNotifs(): File = File(appContext.filesDir, "valorave.notifs.json")
    private fun boxSnapshots(): File = File(appContext.filesDir, "valorave.snapshots.json")

    /** Hidrata las 3 cajas ANTES del primer frame. */
    fun hydrate() {
        prefs = appContext.getSharedPreferences("valorave.prefs", Context.MODE_PRIVATE)
        val raw = boxData().takeIf { it.exists() }?.readText()
        val parsed = if (!raw.isNullOrEmpty()) {
            try {
                AppData.fromJson(JSONObject(raw))
            } catch (_: Exception) { AppData() }
        } else AppData()
        val notifs = ArrayList<NotificationItem>()
        val ringRaw = boxNotifs().takeIf { it.exists() }?.readText()
        if (!ringRaw.isNullOrEmpty()) {
            try {
                val arr = JSONArray(ringRaw)
                for (i in 0 until arr.length()) {
                    (arr.opt(i) as? JSONObject)?.let { notifs.add(NotificationItem.fromJson(it)) }
                }
            } catch (_: Exception) { notifs.clear() }
        }
        val snaps = ArrayList<SnapshotPoint>()
        val snapRaw = boxSnapshots().takeIf { it.exists() }?.readText()
        if (!snapRaw.isNullOrEmpty()) {
            try {
                val arr = JSONArray(snapRaw)
                for (i in 0 until arr.length()) {
                    (arr.opt(i) as? JSONObject)?.let { snaps.add(SnapshotPoint.fromJson(it)) }
                }
            } catch (_: Exception) { }
        }
        _state.value = StoreState(parsed, notifs, snaps)
        hydrated.value = true
    }

    private fun persist() {
        val raw = _state.value.data.toJson().toString()
        ioExecutor.execute {
            try {
                atomicWrite(boxData(), raw)
            } catch (_: Exception) { }
        }
    }

    private fun persistNotifs() {
        val raw = JSONArray(_state.value.notifs.map { it.toJson() }).toString()
        ioExecutor.execute {
            try {
                atomicWrite(boxNotifs(), raw)
            } catch (_: Exception) { }
        }
    }

    fun persistSnapshots() {
        val raw = JSONArray(_state.value.snapshots.map { it.toJson() }).toString()
        ioExecutor.execute {
            try {
                atomicWrite(boxSnapshots(), raw)
            } catch (_: Exception) { }
        }
    }

    private fun atomicWrite(file: File, content: String) {
        val tmp = File(file.parentFile, file.name + ".tmp")
        tmp.writeText(content)
        if (!tmp.renameTo(file)) {
            file.delete()
            tmp.renameTo(file)
        }
    }

    fun flushAll() {
        ioExecutor.execute {
            try {
                atomicWrite(boxData(), _state.value.data.toJson().toString())
                atomicWrite(boxNotifs(), JSONArray(_state.value.notifs.map { it.toJson() }).toString())
                atomicWrite(boxSnapshots(), JSONArray(_state.value.snapshots.map { it.toJson() }).toString())
            } catch (_: Exception) { }
        }
    }

    // ─── Motor activo ────────────────────────────────────────────────────

    fun contextOf(module: RateModule? = null): RateContext {
        val selected = HashMap<Currency, String>()
        for ((k, v) in data.rateSource) {
            val c = Currency.from(k)
            selected[c] = RateSource.validSourceId(c, v)
        }
        if (module != null) {
            for ((key, sourceId) in data.settings.rateSourcesByModule) {
                val parts = key.split(":")
                if (parts.size != 2) continue
                if (RateModule.from(parts[0]) == module) {
                    val c = Currency.from(parts[1])
                    val valid = RateSource.validSourceId(c, sourceId)
                    if (valid != sourceId) continue
                    selected[c] = valid
                }
            }
        }
        val rates = HashMap<String, Double>()
        for ((k, v) in data.board.sources) rates[k] = v.rate
        rates.putAll(data.manualRates)
        // ves-avg SIEMPRE derivado local de los PUNTOS del usuario.
        val vivos = data.settings.avgPoints.filter { it != "ves-avg" }
            .mapNotNull { rates[it]?.takeIf { r -> r > 0 } }
        if (vivos.isNotEmpty()) rates["ves-avg"] = vivos.average()
        // cop-avg derivado local.
        val trm = rates["cop-trm"] ?: 0.0
        val mkt = rates["cop-market"] ?: 0.0
        if (trm > 0 && mkt > 0) rates["cop-avg"] = (trm + mkt) / 2
        val entryStatus = HashMap<String, String>()
        for ((k, v) in data.board.sources) entryStatus[k] = v.status
        return RateContext(
            rates = rates,
            selected = selected,
            avgPoints = data.settings.avgPoints,
            manualPairs = data.manualPairRates,
            entryStatus = entryStatus,
        )
    }

    fun sourceFor(c: Currency, module: RateModule? = null): String = contextOf(module).sel(c)

    // ─── 2.1 Tasas / país / conversor ─────────────────────────────────────

    fun setRateBoard(b: RateBoard) {
        val clean = RateBoard(
            sources = b.sources.filterKeys { RateSource.of(it) != null },
            providers = b.providers,
            degraded = b.degraded,
            lastUpdate = b.lastUpdate ?: LocalDateTime.now(),
            fetchedAt = LocalDateTime.now(),
        )
        _state.value = _state.value.copy(data = data.copy(board = Board.summarizeBoard(clean)))
        persist()
    }

    fun setRateSource(currency: Currency, sourceId: String) {
        val valid = RateSource.validSourceId(currency, sourceId)
        val rs = data.rateSource.toMutableMap()
        rs[currency.code] = valid
        _state.value = _state.value.copy(data = data.copy(rateSource = rs))
        persist()
    }

    fun setModuleRateSource(module: RateModule, currency: Currency, sourceId: String?) {
        val map = data.settings.rateSourcesByModule.toMutableMap()
        val key = moduleRateKey(module.code, currency.code)
        if (sourceId == null) {
            map.remove(key)
        } else {
            val valid = RateSource.validSourceId(currency, sourceId)
            if (valid != sourceId) map.remove(key) else map[key] = sourceId
        }
        patchSettings(rateSourcesByModule = map)
    }

    fun setManualRate(sourceId: String, value: Double) {
        val map = data.manualRates.toMutableMap()
        if (value > 0) map[sourceId] = value else map.remove(sourceId)
        _state.value = _state.value.copy(data = data.copy(manualRates = map))
        persist()
    }

    fun setAvgPoints(ids: List<String>) {
        patchSettings(avgPoints = parseAvgPoints(JSONArray(ids)))
    }

    fun setManualPairRate(base: Currency, quote: Currency, value: Double) {
        if (base == quote) return
        val key = manualPairKey(base, quote)
        val inverse = manualPairKey(quote, base)
        val map = data.manualPairRates.toMutableMap()
        map.remove(inverse)
        if (value > 0) map[key] = value else map.remove(key)
        _state.value = _state.value.copy(data = data.copy(manualPairRates = map))
        persist()
    }

    fun manualPairKey(base: Currency, quote: Currency): String = "${base.code}/${quote.code}"

    // ─── 2.1b Tasas personalizadas con nombre ──────────────────────────────

    fun addCustomRate(name: String, bsPerUsd: Double): Boolean {
        val n = name.trim()
        if (n.isEmpty() || n.length > 18 || bsPerUsd <= 0 || !bsPerUsd.isFinite()) return false
        if (data.customRates.size >= K_MAX_CUSTOM_RATES) return false
        if (data.customRates.any { it.name.lowercase() == n.lowercase() }) return false
        _state.value = _state.value.copy(data = data.copy(customRates =
            data.customRates + CustomRate(newId(), n, bsPerUsd)))
        persist()
        return true
    }

    fun removeCustomRate(id: String) {
        _state.value = _state.value.copy(data = data.copy(customRates =
            data.customRates.filter { it.id != id }))
        persist()
    }

    fun applyCustomRate(r: CustomRate) {
        setManualRate("ves-manual", r.bsPerUsd)
        setRateSource(Currency.VES, "ves-manual")
    }

    fun setConverterPair(from: String, to: String) {
        var f = from.uppercase()
        var t = to.uppercase()
        if (f == t) {
            t = if (f == Currency.USD.code) Currency.VES.code else Currency.USD.code
        }
        _state.value = _state.value.copy(data = data.copy(
            converter = ConverterState(from = f, to = t, precision = data.converter.precision)))
        persist()
    }

    fun setCountry(code: Country) {
        patchSettings(country = code.code)
        val to = if (code.currency == Currency.USD) Currency.VES.code else code.currency.code
        val rs = data.rateSource.toMutableMap()
        rs["EUR"] = code.eurSource
        _state.value = _state.value.copy(data = data.copy(
            rateSource = rs,
            converter = ConverterState(from = Currency.USD.code, to = to,
                precision = data.converter.precision)))
        persist()
    }

    private fun patchSettings(
        country: String? = null,
        onboarded: Boolean? = null,
        rateSourcesByModule: Map<String, String>? = null,
        offlineMode: Boolean? = null,
        pollMinutes: Int? = null,
        sseUrl: String? = null,
        numMode: String? = null,
        precision: Int? = null,
        precisionGlobal: Boolean? = null,
        topeAlertPct: Int? = null,
        avgPoints: List<String>? = null,
        calcCurrency: String? = null,
        autoRefresh: Boolean? = null,
        spikeAlerts: Boolean? = null,
        spikeThreshold: Double? = null,
        spikeWatch: List<String>? = null,
        targetBcv: Double? = null,
        clearTargetBcv: Boolean = false,
        currencyOrder: List<String>? = null,
        homeCard: String? = null,
        salary: JSONObject? = null,
        salaryClear: Boolean = false,
    ) {
        val s = data.settings
        val patched = s.copy(
            country = country?.let { Country.from(it).code } ?: s.country,
            onboarded = onboarded ?: s.onboarded,
            rateSourcesByModule = rateSourcesByModule ?: s.rateSourcesByModule,
            offlineMode = offlineMode ?: s.offlineMode,
            pollMinutes = pollMinutes?.coerceIn(1, 60) ?: s.pollMinutes,
            sseUrl = sseUrl ?: s.sseUrl,
            numMode = if (numMode == "redondeo") "redondeo"
                else if (numMode == null) s.numMode else "decimales",
            precision = precision?.coerceIn(2, 6) ?: s.precision,
            precisionGlobal = precisionGlobal ?: s.precisionGlobal,
            topeAlertPct = topeAlertPct?.coerceIn(50, 99) ?: s.topeAlertPct,
            avgPoints = avgPoints?.let { parseAvgPoints(JSONArray(it)) } ?: s.avgPoints,
            calcCurrency = calcCurrency?.uppercase() ?: s.calcCurrency,
            autoRefresh = autoRefresh ?: s.autoRefresh,
            spikeAlerts = spikeAlerts ?: s.spikeAlerts,
            spikeThreshold = spikeThreshold ?: s.spikeThreshold,
            spikeWatch = spikeWatch?.let { parseSpikeWatch(JSONArray(it)) } ?: s.spikeWatch,
            targetBcv = if (clearTargetBcv) null else (targetBcv ?: s.targetBcv),
            currencyOrder = currencyOrder ?: s.currencyOrder,
            homeCard = homeCard ?: s.homeCard,
            salaryAmount = if (salaryClear) null else (salary?.let { if (it.has("amount") && !it.isNull("amount")) dOf(it.opt("amount")) else null } ?: s.salaryAmount),
            salaryCurrency = salary?.optString("currency")?.takeIf { it.isNotEmpty() }?.uppercase() ?: s.salaryCurrency,
            salaryMode = salary?.optString("mode")?.takeIf { it in setOf("fijo", "base", "rango") } ?: s.salaryMode,
            salaryBase = if (salaryClear) null else (salary?.let { if (it.has("base") && !it.isNull("base")) dOf(it.opt("base")) else null } ?: s.salaryBase),
            salaryVariable = if (salaryClear) null else (salary?.let { if (it.has("variable") && !it.isNull("variable")) dOf(it.opt("variable")) else null } ?: s.salaryVariable),
            salaryMin = if (salaryClear) null else (salary?.let { if (it.has("min") && !it.isNull("min")) dOf(it.opt("min")) else null } ?: s.salaryMin),
            salaryMax = if (salaryClear) null else (salary?.let { if (it.has("max") && !it.isNull("max")) dOf(it.opt("max")) else null } ?: s.salaryMax),
        )
        _state.value = _state.value.copy(data = data.copy(settings = patched))
        persist()
    }

    fun setOfflineMode(v: Boolean) = patchSettings(offlineMode = v)
    fun setPollMinutes(m: Int) = patchSettings(pollMinutes = m.coerceIn(1, 60))
    fun setNumMode(v: String) = patchSettings(numMode = v)
    fun setPrecision(v: Int) = patchSettings(precision = v.coerceIn(2, 6))
    fun setPrecisionGlobal(v: Boolean) = patchSettings(precisionGlobal = v)
    fun setTopeAlertPct(v: Int) = patchSettings(topeAlertPct = v.coerceIn(50, 99))
    fun setHomeCard(v: String) = patchSettings(homeCard = v)
    fun setAutoRefresh(v: Boolean) = patchSettings(autoRefresh = v)
    fun setSseUrl(v: String) = patchSettings(sseUrl = v.trim())
    fun setSpikeAlerts(v: Boolean) = patchSettings(spikeAlerts = v)
    fun setSpikeThreshold(v: Double) = patchSettings(spikeThreshold = v)
    fun setSpikeWatch(v: List<String>) = patchSettings(spikeWatch = v)
    fun setTargetBcv(v: Double?) = patchSettings(targetBcv = v, clearTargetBcv = v == null)
    fun setCurrencyOrder(v: List<String>) = patchSettings(currencyOrder = v)
    fun setSalary(m: JSONObject?) = patchSettings(salary = m, salaryClear = m == null)
    fun setCalcCurrency(v: String) = patchSettings(calcCurrency = v.uppercase())

    fun setConverterPrecision(v: Int) {
        _state.value = _state.value.copy(data = data.copy(
            converter = data.converter.copy(precision = v.coerceIn(2, 6))))
        persist()
    }

    // ─── 2.1c Cuentas y Pago Móvil ────────────────────────────────────────

    fun addAccount(a: PayAccount): Boolean {
        if (a.missingFields.isNotEmpty()) return false
        if (data.accounts.size >= K_MAX_ACCOUNTS) return false
        val first = data.accounts.isEmpty()
        val makeDefault = first || a.isDefault
        val accounts = data.accounts.map { it.copy(isDefault = if (makeDefault) false else it.isDefault) } +
            a.copy(isDefault = makeDefault)
        _state.value = _state.value.copy(data = data.copy(accounts = accounts))
        persist()
        return true
    }

    fun removeAccount(id: String) {
        val wasDefault = data.accounts.any { it.id == id && it.isDefault }
        var rest = data.accounts.filter { it.id != id }.toMutableList()
        if (wasDefault && rest.isNotEmpty()) {
            rest[0] = rest[0].copy(isDefault = true)
        }
        _state.value = _state.value.copy(data = data.copy(accounts = rest))
        persist()
    }

    fun setDefaultAccount(id: String) {
        _state.value = _state.value.copy(data = data.copy(accounts =
            data.accounts.map { it.copy(isDefault = it.id == id) }))
        persist()
    }

    val defaultAccount: PayAccount?
        get() = data.accounts.firstOrNull { it.isDefault } ?: data.accounts.firstOrNull()

    // ─── 2.2 Productos ────────────────────────────────────────────────────

    fun addProduct(p: Product, firstRecord: PriceRecord?): Product {
        val product = Product(
            id = if (p.id.isEmpty()) newId() else p.id,
            name = p.name,
            barcode = p.barcode,
            category = p.category,
            presentation = p.presentation,
            size = p.size,
            sizeUnit = p.sizeUnit,
            createdAt = LocalDateTime.now(),
            records = firstRecord?.let { listOf(it) } ?: emptyList(),
        )
        _state.value = _state.value.copy(data = data.copy(products = listOf(product) + data.products))
        val storeName = firstRecord?.store
        if (!storeName.isNullOrBlank() && storeName.trim().isNotEmpty()) addStore(storeName)
        persist()
        return product
    }

    fun updateProduct(id: String, patch: Product) {
        val list = data.products.map { p ->
            if (p.id != id) p
            else Product(
                id = p.id,
                name = patch.name,
                barcode = patch.barcode,
                category = patch.category,
                presentation = patch.presentation,
                size = patch.size,
                sizeUnit = patch.sizeUnit,
                createdAt = p.createdAt,
                records = p.records,
                unavailableSince = patch.unavailableSince,
                targetPrice = patch.targetPrice,
                targetCurrency = patch.targetCurrency,
                metSince = patch.metSince,
            )
        }
        _state.value = _state.value.copy(data = data.copy(products = list))
        persist()
    }

    fun deleteProduct(id: String) {
        _state.value = _state.value.copy(data = data.copy(
            products = data.products.filter { it.id != id },
            basket = data.basket.filter { it.productId != id }))
        persist()
    }

    fun addRecord(productId: String, record: PriceRecord) {
        var nuevaTienda: String? = null
        val list = data.products.map { p ->
            if (p.id != productId) p
            else {
                val r = PriceRecord(
                    id = if (record.id.isEmpty()) newId() else record.id,
                    price = record.price, originalPrice = record.originalPrice,
                    currency = record.currency, quantity = record.quantity,
                    store = record.store, notes = record.notes,
                    rate = record.rate, sourceId = record.sourceId, date = record.date,
                )
                if (!r.store.isNullOrBlank()) nuevaTienda = r.store
                var metSince = p.metSince
                val target = p.targetPrice
                if (target != null && target > 0 && r.price < target * (1 - K_TARGET_EPS)) {
                    if (metSince == null) metSince = r.date
                } else metSince = null
                p.copyFrom(records = p.records + r, metSince = metSince)
            }
        }
        var next = data.copy(products = list)
        val clean = nuevaTienda?.trim()
        if (!clean.isNullOrEmpty() && !next.stores.any { it.lowercase() == clean.lowercase() }) {
            next = next.copy(stores = listOf(clean) + next.stores)
        }
        _state.value = _state.value.copy(data = next)
        persist()
    }

    fun updateRecord(productId: String, recordId: String, newUSD: Double?, newOriginal: Double?, store: String?, notes: String?) {
        val list = data.products.map { p ->
            if (p.id != productId) p
            else {
                val records = p.records.map { r ->
                    if (r.id != recordId) r
                    else PriceRecord(r.id, newUSD ?: r.price, newOriginal ?: r.originalPrice,
                        r.currency, r.quantity, store ?: r.store, notes ?: r.notes, r.rate, r.sourceId, r.date)
                }.sortedBy { it.date }
                p.copyFrom(records = records)
            }
        }
        _state.value = _state.value.copy(data = data.copy(products = list))
        persist()
    }

    fun deleteRecord(productId: String, recordId: String) {
        val list = data.products.map { p ->
            if (p.id != productId) p
            else p.copyFrom(records = p.records.filter { it.id != recordId })
        }
        _state.value = _state.value.copy(data = data.copy(products = list))
        persist()
    }

    fun setUnavailable(productId: String, unavailable: Boolean) {
        val list = data.products.map { p ->
            if (p.id != productId) p
            else p.copyFrom(unavailableSince = if (unavailable) LocalDateTime.now() else null)
        }
        _state.value = _state.value.copy(data = data.copy(products = list))
        persist()
    }

    fun setTarget(productId: String, target: Double?, targetCurrency: String = "USD") {
        val list = data.products.map { p ->
            if (p.id != productId) p
            else p.copyFrom(targetPrice = target?.takeIf { it > 0 }, targetCurrency = targetCurrency, metSince = null)
        }
        _state.value = _state.value.copy(data = data.copy(products = list))
        persist()
    }

    fun setMetSince(productId: String, at: LocalDateTime?) {
        val list = data.products.map { p ->
            if (p.id != productId) p else p.copyFrom(metSince = at)
        }
        _state.value = _state.value.copy(data = data.copy(products = list))
        persist()
    }

    fun importProducts(rows: List<Triple<String, String?, LocalDateTime?>>): Int {
        var added = 0
        val list = data.products.toMutableList()
        for ((name, barcode, date) in rows) {
            val n = name.trim()
            if (n.isEmpty()) continue
            val bar = barcode?.trim() ?: ""
            val dup = if (bar.isNotEmpty()) list.any { (it.barcode ?: "") == bar }
                else list.any { it.name.lowercase() == n.lowercase() }
            if (dup) continue
            list.add(0, Product(
                id = newId(), name = n,
                barcode = if (bar.isEmpty()) null else bar,
                category = ProductCategory.OTROS, presentation = Presentation.UNIT,
                size = 1.0, sizeUnit = null, createdAt = date ?: LocalDateTime.now(),
                records = emptyList()))
            added++
        }
        _state.value = _state.value.copy(data = data.copy(products = list))
        persist()
        return added
    }

    // ─── 2.3 Carrito / presupuesto / compras ──────────────────────────────

    fun addToCart(item: CartItem) {
        val list = data.cart.toMutableList()
        val idx = list.indexOfFirst {
            it.name.lowercase() == item.name.lowercase() && it.price == item.price && it.currency == item.currency
        }
        if (idx >= 0) {
            list[idx] = list[idx].copy(quantity = list[idx].quantity + item.quantity)
        } else {
            list.add(if (item.id.isEmpty()) item.copy(id = newId()) else item)
        }
        _state.value = _state.value.copy(data = data.copy(cart = list))
        persist()
    }

    fun updateCartItem(id: String, patch: CartItem, clearCheckedBy: Boolean = false) {
        val list = data.cart.map { c ->
            if (c.id != id) c
            else c.copy(
                productId = patch.productId,
                name = patch.name, quantity = patch.quantity,
                price = patch.price, currency = patch.currency,
                barcode = patch.barcode, checked = patch.checked,
                checkedBy = if (clearCheckedBy || patch.checkedBy == null) null else patch.checkedBy,
                store = patch.store, size = patch.size, sizeUnit = patch.sizeUnit,
            )
        }
        _state.value = _state.value.copy(data = data.copy(cart = list))
        persist()
    }

    fun removeFromCart(id: String) {
        _state.value = _state.value.copy(data = data.copy(cart = data.cart.filter { it.id != id }))
        persist()
    }

    fun clearCart() {
        _state.value = _state.value.copy(data = data.copy(cart = emptyList()))
        persist()
    }

    fun setBudget(amount: Double, currency: String) {
        _state.value = _state.value.copy(data = data.copy(budget =
            Budget(if (amount > 0) amount else 0.0, Currency.from(currency).code)))
        persist()
    }

    fun addPurchase(p: Purchase) {
        val purchase = if (p.id.isEmpty()) p.copy(id = newId()) else p
        _state.value = _state.value.copy(data = data.copy(purchases = listOf(purchase) + data.purchases))
        if (!p.store.isNullOrBlank() && p.store.trim().isNotEmpty()) addStore(p.store!!)
        persist()
    }

    fun updatePurchase(id: String, patch: Purchase) {
        val list = data.purchases.map { p ->
            if (p.id != id) p
            else Purchase(
                id = p.id, date = patch.date, store = patch.store, items = patch.items,
                totalUSD = patch.totalUSD, totalBS = patch.totalBS, rate = patch.rate,
                rateSourceId = patch.rateSourceId, paidTotal = patch.paidTotal,
                paidCurrency = patch.paidCurrency, paidTotalUSD = patch.paidTotalUSD,
                ticketPhoto = patch.ticketPhoto, notes = patch.notes)
        }
        _state.value = _state.value.copy(data = data.copy(purchases = list))
        persist()
    }

    fun deletePurchase(id: String) {
        _state.value = _state.value.copy(data = data.copy(purchases = data.purchases.filter { it.id != id }))
        persist()
    }

    fun findSimilarProduct(name: String, barcode: String?, store: String?): Product? {
        val b = (barcode ?: "").trim()
        val n = name.trim().lowercase()
        val s = (store ?: "").trim().lowercase()
        for (p in data.products) {
            val sameBarcode = b.isNotEmpty() && (p.barcode ?: "").trim() == b
            val sameStoreName = n.isNotEmpty() && p.name.trim().lowercase() == n &&
                s.isNotEmpty() && p.records.any { (it.store ?: "").trim().lowercase() == s }
            if (sameBarcode || sameStoreName) return p
        }
        return null
    }

    fun recordPurchaseItemOnProduct(productId: String, item: PurchaseItem, store: String?) {
        val p = data.products.firstOrNull { it.id == productId } ?: return
        val sCtx = contextOf(RateModule.FINANCE)
        val vesRate = sCtx.unitsPerUSD(Currency.VES) ?: 0.0
        addRecord(productId, PriceRecord(
            id = "", price = item.priceUSD, originalPrice = item.originalPrice,
            currency = "USD", quantity = item.quantity,
            store = (store ?: item.store)?.trim()?.takeIf { it.isNotEmpty() },
            notes = null, rate = vesRate, sourceId = sCtx.sel(Currency.VES),
            date = LocalDateTime.now()))
    }

    // ─── 2.4 Tiendas / canasta ────────────────────────────────────────────

    fun addStore(name: String) {
        val clean = name.trim()
        if (clean.isEmpty()) return
        if (data.stores.any { it.lowercase() == clean.lowercase() }) return
        _state.value = _state.value.copy(data = data.copy(stores = listOf(clean) + data.stores))
        persist()
    }

    // ─── Centro de notificaciones ────────────────────────────────────────

    fun pushNotification(kind: NotifKind, title: String, body: String) {
        val now = LocalDateTime.now()
        val st = _state.value
        if (st.notifs.any { it.title == title && java.time.Duration.between(it.at, now).toMinutes() < 10 }) return
        val item = NotificationItem(newId(), kind, title, body, now)
        val notifs = (listOf(item) + st.notifs).take(50)
        _state.value = st.copy(notifs = notifs)
        persistNotifs()
        scope.launch { _events.emit("notif") }
    }

    fun markRead(id: String) {
        _state.value = _state.value.copy(notifs = _state.value.notifs.map {
            if (it.id == id) NotificationItem(it.id, it.kind, it.title, it.body, it.at, true) else it
        })
        persistNotifs()
    }

    fun markAllRead() {
        _state.value = _state.value.copy(notifs = _state.value.notifs.map {
            NotificationItem(it.id, it.kind, it.title, it.body, it.at, true)
        })
        persistNotifs()
    }

    fun markAllUnread() {
        _state.value = _state.value.copy(notifs = _state.value.notifs.map {
            NotificationItem(it.id, it.kind, it.title, it.body, it.at, false)
        })
        persistNotifs()
    }

    fun clearNotifications() {
        _state.value = _state.value.copy(notifs = emptyList())
        persistNotifs()
    }

    // ─── quick-tools: recientes y notas del conversor ────────────────────

    fun pushRecentConversion(amount: Double, from: Currency, to: Currency) {
        val now = LocalDateTime.now()
        val raw = prefs.getString("valorave.recents", null) ?: return
        val list = raw.split("\u0000").filter { it.isNotEmpty() }.mapNotNull {
            try { RecentConversion.fromJson(JSONObject(it)) } catch (_: Exception) { null }
        }.toMutableList()
        val dup = list.any {
            it.from == from.code && it.to == to.code && it.amount == amount &&
                it.at.year == now.year && it.at.monthValue == now.monthValue && it.at.dayOfMonth == now.dayOfMonth
        }
        if (dup) return
        list.add(0, RecentConversion(amount, from.code, to.code, now))
        prefs.edit().putString("valorave.recents",
            list.take(10).joinToString("\u0000") { it.toJson().toString() }).apply()
    }

    fun readRecentConversions(): List<RecentConversion> {
        val raw = prefs.getString("valorave.recents", null) ?: return emptyList()
        return raw.split("\u0000").filter { it.isNotEmpty() }.mapNotNull {
            try { RecentConversion.fromJson(JSONObject(it)) } catch (_: Exception) { null }
        }
    }

    fun clearRecentConversions() {
        prefs.edit().remove("valorave.recents").apply()
    }

    fun readConversionNotes(): String = prefs.getString("valorave.conv-notes", "") ?: ""

    fun writeConversionNotes(text: String) {
        prefs.edit().putString("valorave.conv-notes", if (text.length > 5000) text.substring(0, 5000) else text).apply()
    }

    fun replaceAll(next: AppData) {
        _state.value = _state.value.copy(data = next)
        persist()
    }

    /** Limpia TODO salvo el tablero vivo. */
    fun resetAll() {
        _state.value = _state.value.copy(data = AppData(board = data.board), snapshots = emptyList(), notifs = emptyList())
        persistSnapshots()
        persistNotifs()
        persist()
    }

    // ─── Eventos remotos de sala (sin re-emitir) ──────────────────────────

    fun applyRemoteRoomEvent(type: String, payload: JSONObject) {
        when (type) {
            "item_add" -> {
                val item = payload.optJSONObject("item")
                if (item != null) {
                    val existing = data.cart.indexOfFirst { it.id == item.optString("id") }
                    val parsed = CartItem.fromJson(item)
                    val list = data.cart.toMutableList()
                    if (existing >= 0) {
                        list[existing] = parsed
                    } else {
                        list.add(if (parsed.id.isEmpty()) parsed.copy(id = newId()) else parsed)
                    }
                    _state.value = _state.value.copy(data = data.copy(cart = list))
                }
            }
            "item_update" -> {
                val id = payload.optString("id")
                val patch = payload.optJSONObject("patch")
                if (patch != null) {
                    val list = data.cart.map { c ->
                        if (c.id != id) c
                        else {
                            var next = c
                            patch.optString("name").takeIf { patch.has("name") }?.let { next = next.copy(name = it) }
                            if (patch.has("quantity")) next = next.copy(quantity = iOf(patch.opt("quantity"), 1).coerceIn(1, 999))
                            if (patch.has("price")) next = next.copy(price = dOf(patch.opt("price")))
                            patch.optString("currency").takeIf { patch.has("currency") }?.let { next = next.copy(currency = it) }
                            if (patch.has("checked")) next = next.copy(checked = patch.opt("checked") == true)
                            if (patch.has("checkedBy")) {
                                val cb = patch.optString("checkedBy", "")
                                next = next.copy(checkedBy = cb.ifEmpty { null })
                            }
                            next
                        }
                    }
                    _state.value = _state.value.copy(data = data.copy(cart = list))
                }
            }
            "item_remove" -> removeFromCart(payload.optString("id"))
            "list_clear" -> clearCart()
            "list_replace" -> {
                val items = payload.optJSONArray("items")
                if (items != null) {
                    val list = ArrayList<CartItem>()
                    for (i in 0 until items.length()) {
                        (items.opt(i) as? JSONObject)?.let { list.add(CartItem.fromJson(it)) }
                    }
                    _state.value = _state.value.copy(data = data.copy(cart = list))
                }
            }
        }
        persist()
    }

    /** Snapshots del ciclo (append + prune + persist). */
    fun appendSnapshotsFrom(board: RateBoard) {
        val list = _state.value.snapshots.toMutableList()
        appendSnapshots(list, board)
        _state.value = _state.value.copy(snapshots = list)
        persistSnapshots()
    }
}

/** copyFrom con campos nulos explícitos (semántica clear del copyWith Dart). */
private fun Product.copyFrom(
    records: List<PriceRecord>? = null,
    unavailableSince: LocalDateTime? = null,
    targetPrice: Double? = null,
    targetCurrency: String? = null,
    metSince: LocalDateTime? = null,
): Product = Product(
    id = id, name = name, barcode = barcode, category = category,
    presentation = presentation, size = size, sizeUnit = sizeUnit,
    createdAt = createdAt, records = records ?: this.records,
    unavailableSince = unavailableSince,
    targetPrice = targetPrice, targetCurrency = targetCurrency ?: this.targetCurrency,
    metSince = metSince,
)
