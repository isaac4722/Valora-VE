package ve.valorave.app.data

import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDateTime
import ve.valorave.app.core.AppData
import ve.valorave.app.core.CustomRate
import ve.valorave.app.core.K_DATA_VERSION
import ve.valorave.app.core.K_MAX_PER_LIST
import ve.valorave.app.core.PayAccount
import ve.valorave.app.core.Product
import ve.valorave.app.core.Purchase
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.SnapshotPoint
import ve.valorave.app.core.Transaction

// ─── Port de lib/data/backup.dart + github_releases.dart ───────────────────

class MergeCounts(
    val products: Int = 0, val records: Int = 0, val transactions: Int = 0,
    val purchases: Int = 0, val stores: Int = 0, val customRates: Int = 0,
    val accounts: Int = 0,
) {
    fun toMap() = mapOf(
        "products" to products, "records" to records,
        "transactions" to transactions, "purchases" to purchases,
        "stores" to stores, "customRates" to customRates, "accounts" to accounts)
}

class BackupMergeResult(val data: AppData, val counts: MergeCounts)

object Backup {

    /** Export: {version:12, data:{16 claves}, savedAt} (+ ticketFiles). */
    fun exportBackupJson(data: AppData, ticketFiles: Map<String, String> = emptyMap()): String {
        val root = JSONObject()
        root.put("version", K_DATA_VERSION)
        root.put("data", data.toJson())
        if (ticketFiles.isNotEmpty()) {
            val tf = JSONObject()
            ticketFiles.forEach { (k, v) -> tf.put(k, v) }
            root.put("ticketFiles", tf)
        }
        root.put("savedAt", LocalDateTime.now().toString())
        return root.toString(2)
    }

    /** Fusión pura (§4 backup-merge.ts). */
    fun mergeBackupData(local: AppData, incoming: AppData): BackupMergeResult {
        val products = LinkedHashMap<String, Product>()
        for (p in local.products) products[p.id] = p
        var addedProducts = 0
        var addedRecords = 0
        for (iP in incoming.products) {
            if (iP.id.isEmpty()) continue
            val lP = products[iP.id]
            if (lP == null) {
                if (products.size < K_MAX_PER_LIST) {
                    products[iP.id] = iP
                    addedProducts++
                    addedRecords += iP.records.size
                }
                continue
            }
            val byId = lP.records.associateBy { it.id }
            val mergedRecords = lP.records.toMutableList()
            for (r in iP.records) {
                if (byId.containsKey(r.id)) continue
                val dup = mergedRecords.any {
                    SnapshotPoint.dayKey(it.date.toLocalDate()) == SnapshotPoint.dayKey(r.date.toLocalDate()) &&
                        it.price == r.price && it.originalPrice == r.originalPrice
                }
                if (dup) continue
                mergedRecords.add(r)
                addedRecords++
            }
            mergedRecords.sortBy { it.date }
            val localLast = lP.latestRecord?.date ?: LocalDateTime.MIN
            val incomingLast = iP.latestRecord?.date ?: LocalDateTime.MIN
            val incWins = incomingLast.isAfter(localLast)
            val merged = Product(
                id = lP.id,
                name = if (iP.name.isNotEmpty()) iP.name else lP.name,
                barcode = iP.barcode ?: lP.barcode,
                category = if (incWins) iP.category else lP.category,
                presentation = if (incWins) iP.presentation else lP.presentation,
                size = if (incWins) iP.size else lP.size,
                sizeUnit = if (incWins) iP.sizeUnit else lP.sizeUnit,
                createdAt = lP.createdAt,
                records = mergedRecords,
                unavailableSince = if (incWins) iP.unavailableSince else lP.unavailableSince,
                targetPrice = if (incWins) iP.targetPrice else lP.targetPrice,
                targetCurrency = if (incWins) iP.targetCurrency else lP.targetCurrency,
                metSince = if (incWins) iP.metSince else lP.metSince,
            )
            products[merged.id] = merged
        }

        val transactions = LinkedHashMap<String, Transaction>()
        for (t in local.transactions) transactions[t.id] = t
        var addedTransactions = 0
        for (t in incoming.transactions) {
            if (!transactions.containsKey(t.id) && t.id.isNotEmpty() && transactions.size < K_MAX_PER_LIST) {
                transactions[t.id] = t
                addedTransactions++
            }
        }

        val purchases = LinkedHashMap<String, Purchase>()
        for (p in local.purchases) purchases[p.id] = p
        var addedPurchases = 0
        for (p in incoming.purchases) {
            if (!purchases.containsKey(p.id) && p.id.isNotEmpty() && purchases.size < K_MAX_PER_LIST) {
                purchases[p.id] = p
                addedPurchases++
            }
        }

        val seen = HashSet<String>()
        val stores = ArrayList<String>()
        for (s in local.stores + incoming.stores) {
            if (seen.add(s.lowercase())) stores.add(s)
        }
        val addedStores = (stores.size - local.stores.size).coerceIn(0, stores.size)

        val customRates = LinkedHashMap<String, CustomRate>()
        for (r in local.customRates) customRates[r.id] = r
        for (r in incoming.customRates) if (!customRates.containsKey(r.id) && r.id.isNotEmpty()) customRates[r.id] = r

        val accounts = LinkedHashMap<String, PayAccount>()
        for (a in local.accounts) accounts[a.id] = a
        for (a in incoming.accounts) if (!accounts.containsKey(a.id) && a.id.isNotEmpty()) accounts[a.id] = a

        val merged = AppData(
            version = K_DATA_VERSION,
            board = local.board, rateSource = local.rateSource,
            manualRates = local.manualRates, manualPairRates = local.manualPairRates,
            converter = local.converter, settings = local.settings,
            products = products.values.toList(),
            transactions = transactions.values.toList().sortedByDescending { it.date },
            purchases = purchases.values.toList().sortedByDescending { it.date },
            stores = stores,
            customRates = customRates.values.take(AppStore.K_MAX_CUSTOM_RATES),
            accounts = accounts.values.take(AppStore.K_MAX_ACCOUNTS),
            cart = local.cart, budget = local.budget, basket = local.basket,
        )
        val addedCustomRates = (merged.customRates.size - local.customRates.size).coerceIn(0, merged.customRates.size)
        val addedAccounts = (merged.accounts.size - local.accounts.size).coerceIn(0, merged.accounts.size)
        return BackupMergeResult(merged, MergeCounts(
            addedProducts, addedRecords, addedTransactions, addedPurchases,
            addedStores, addedCustomRates, addedAccounts))
    }

    class Result(val ok: Boolean, val error: String?, val counts: Map<String, Int>?, val data: AppData?)

    fun importBackup(local: AppData, raw: String, merge: Boolean): Result {
        val decoded = try { JSONObject(raw) } catch (_: Exception) {
            return Result(false, "JSON inválido", null, null)
        }
        val dataRaw = decoded.optJSONObject("data")
            ?: return Result(false, "Estructura no válida", null, null)
        val incoming = try { AppData.fromJson(dataRaw) } catch (_: Exception) {
            return Result(false, "Estructura no válida", null, null)
        }
        if (!dataRaw.has("products")) return Result(false, "Estructura no válida", null, null)

        if (merge) {
            val r = mergeBackupData(local, incoming)
            return Result(true, null, r.counts.toMap(), r.data)
        }
        // replace: conserva board vivo + sanea rateSource.
        val rateSource = HashMap<String, String>()
        for ((k, v) in incoming.rateSource) {
            if (RateSource.of(v) != null) rateSource[k] = v
        }
        val replaced = incoming.copy(
            version = K_DATA_VERSION,
            board = local.board,
            rateSource = rateSource,
        )
        return Result(true, null, mapOf(
            "products" to incoming.products.size,
            "records" to incoming.products.sumOf { it.records.size },
            "transactions" to incoming.transactions.size,
            "purchases" to incoming.purchases.size,
            "stores" to incoming.stores.size,
            "customRates" to incoming.customRates.size,
            "accounts" to incoming.accounts.size), replaced)
    }
}

// ─── GitHub Releases del canal dev ──────────────────────────────────────────

class VersionTriple(
    val mayor: Int, val menor: Int, val parche: Int,
    val pre: String? = null, val build: Int = 0,
) : Comparable<VersionTriple> {

    companion object {
        private val NUCLEO = Regex("^(\\d+)\\.(\\d+)\\.(\\d+)(?:-([0-9A-Za-z][0-9A-Za-z.\\-]*))?$")

        fun tryParse(cruda: String): VersionTriple? {
            var s = cruda.trim()
            if (s.isEmpty()) return null
            if (s[0].lowercaseChar() == 'v') s = s.substring(1)
            var build = 0
            val mas = s.indexOf('+')
            if (mas >= 0) {
                build = s.substring(mas + 1).toIntOrNull() ?: 0
                s = s.substring(0, mas)
            }
            val m = NUCLEO.find(s) ?: return null
            return VersionTriple(m.groupValues[1].toInt(), m.groupValues[2].toInt(),
                m.groupValues[3].toInt(), pre = m.groupValues[4].ifEmpty { null }, build = build)
        }
    }

    override fun compareTo(other: VersionTriple): Int {
        var d = mayor.compareTo(other.mayor); if (d != 0) return d
        d = menor.compareTo(other.menor); if (d != 0) return d
        d = parche.compareTo(other.parche); if (d != 0) return d
        if (pre == null && other.pre != null) return 1
        if (pre != null && other.pre == null) return -1
        if (pre != null && other.pre != null) {
            d = pre.compareTo(other.pre); if (d != 0) return d
        }
        return build.compareTo(other.build)
    }

    fun esPosteriorA(otra: VersionTriple): Boolean = compareTo(otra) > 0

    val bonito: String
        get() = "$mayor.$menor.$parche${if (pre == null) "" else "-$pre"}${if (build > 0) "+$build" else ""}"

    override fun toString() = bonito
}

class ReleaseAsset(val nombre: String, val bytes: Int, val url: String) {
    val esApk: Boolean get() = nombre.lowercase().endsWith(".apk")

    /** ABI del nombre (`arm64-v8a`, `universal`…) o null. */
    val abi: String?
        get() {
            for (a in listOf("arm64-v8a", "armeabi-v7a", "x86_64", "universal")) {
                if (nombre.contains(a)) return a
            }
            return null
        }

    /** Tamaño legible: «24,3 MB» / «812 KB». */
    val tamano: String
        get() {
            if (bytes <= 0) return "—"
            val mb = 1024 * 1024
            return if (bytes >= mb) "${"%.1f".format(bytes / mb.toDouble()).replace('.', ',')} MB"
            else "${bytes / 1024} KB"
        }

    companion object {
        fun fromJson(j: JSONObject): ReleaseAsset {
            val rawBytes = j.opt("size")
            val bytes = when (rawBytes) {
                is Int -> rawBytes
                is Long -> rawBytes.toInt()
                else -> rawBytes?.toString()?.toIntOrNull() ?: 0
            }
            return ReleaseAsset(j.optString("name", ""), if (bytes < 0) 0 else bytes,
                j.optString("browser_download_url", ""))
        }
    }
}

class ReleaseInfo(
    val tag: String,
    val titulo: String,
    val notas: String,
    val paginaUrl: String,
    val publicada: LocalDateTime?,
    val preLanzamiento: Boolean,
    val adjuntos: List<ReleaseAsset>,
    val version: VersionTriple?,
) {
    companion object {
        fun fromJson(j: JSONObject): ReleaseInfo {
            val adjuntos = ArrayList<ReleaseAsset>()
            val assets = j.optJSONArray("assets")
            if (assets != null) for (i in 0 until assets.length()) {
                (assets.opt(i) as? JSONObject)?.let { adjuntos.add(ReleaseAsset.fromJson(it)) }
            }
            val tag = j.optString("tag_name", "")
            return ReleaseInfo(
                tag = tag,
                titulo = j.optString("name", ""),
                notas = j.optString("body", ""),
                paginaUrl = j.optString("html_url", ""),
                publicada = try {
                    java.time.OffsetDateTime.parse(j.optString("published_at", ""))
                        .atZoneSameInstant(java.time.ZoneId.systemDefault()).toLocalDateTime()
                } catch (_: Exception) { null },
                preLanzamiento = j.optBoolean("prerelease"),
                adjuntos = adjuntos,
                version = VersionTriple.tryParse(tag),
            )
        }
    }
}

object GitHubReleases {

    private const val API = "https://api.github.com/repos/isaac4722/Valora-VE/releases?per_page=10"

    class ReleasesResult(val releases: List<ReleaseInfo>, val error: String?)

    fun fetchReleases(): ReleasesResult {
        return try {
            val raw = Http.getRaw(API, 10000)
            val arr = JSONArray(raw)
            val out = ArrayList<ReleaseInfo>()
            for (i in 0 until arr.length()) {
                (arr.opt(i) as? JSONObject)?.let { out.add(ReleaseInfo.fromJson(it)) }
            }
            ReleasesResult(out, null)
        } catch (e: Exception) {
            ReleasesResult(emptyList(), e.message ?: "sin respuesta")
        }
    }
}
