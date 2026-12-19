package ve.valorave.app.services

import android.content.Context
import android.content.SharedPreferences
import ve.valorave.app.core.getDoubleOr
import ve.valorave.app.core.putDoubleOr
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtPct
import ve.valorave.app.core.fmtRate
import ve.valorave.app.core.fmtUSD
import java.time.Duration
import java.time.LocalDateTime
import ve.valorave.app.data.AppStore
import ve.valorave.app.core.K_TARGET_EPS
import ve.valorave.app.core.keysList
import ve.valorave.app.core.NotifKind
import ve.valorave.app.core.RateEntry
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.SnapshotPoint

// ─── Port de lib/services/alerts.dart — AlertEngine ─────────────────────────

typealias AlertPersist = (NotifKind, String, String) -> Unit

private fun liveVerified(e: RateEntry?): Boolean =
    e != null && !e.isSnapshotFallback && (e.verification?.valid ?: true)

class AlertEngine(private val prefs: SharedPreferences, private val context: Context) {

    private val fired = HashMap<String, LocalDateTime>()

    companion object {
        const val K_FIRED = "valorave.alert-fired"
        const val K_THRESHOLDS = "valorave.alert-thresholds"
        const val K_REMINDER_ENABLED = "valorave.reminder.enabled"
        const val K_REMINDER_HOUR = "valorave.reminder.hour"
    }

    init { loadFired() }

    var reminderEnabled: Boolean
        get() = prefs.getBoolean(K_REMINDER_ENABLED, false)
        set(v) { prefs.edit().putBoolean(K_REMINDER_ENABLED, v).apply() }

    var reminderHour: Int
        get() = prefs.getInt(K_REMINDER_HOUR, 9)
        set(h) { prefs.edit().putInt(K_REMINDER_HOUR, h).apply() }

    val gapThreshold: Double get() = prefs.getDoubleOr("${K_THRESHOLDS}.gap", 15.0)
    val dailyThreshold: Double get() = prefs.getDoubleOr("${K_THRESHOLDS}.daily", 5.0)
    val productRiseThreshold: Double get() = prefs.getDoubleOr("${K_THRESHOLDS}.product", 10.0)

    fun setThreshold(key: String, value: Double) {
        prefs.edit().putDoubleOr("${K_THRESHOLDS}.$key", value).apply()
    }

    private fun loadFired() {
        val raw = prefs.getStringSet(K_FIRED, null) ?: return
        // Guardado como lista en la app Flutter — aquí usamos StringSet serializado.
        for (item in raw) {
            val parts = item.split("|")
            if (parts.size == 2) {
                try {
                    fired[parts[0]] = LocalDateTime.parse(parts[1])
                } catch (_: Exception) { }
            }
        }
    }

    private fun saveFired() {
        prefs.edit().putStringSet(K_FIRED,
            fired.entries.map { "${it.key}|${it.value}" }.toSet()).apply()
    }

    /** Dedupe ~60 s por clave. */
    private fun claim(key: String): Boolean {
        val now = LocalDateTime.now()
        val last = fired[key]
        if (last != null && Duration.between(last, now).seconds < 60) return false
        fired[key] = now
        val it = fired.entries.iterator()
        while (it.hasNext()) {
            if (Duration.between(it.next().value, now).toMinutes() > 1440) it.remove()
        }
        saveFired()
        return true
    }

    private val spikeCooldown = HashMap<String, LocalDateTime>()
    private val baseline = HashMap<String, Double>()

    /** Evaluación tras cada board (picos solo con fuentes cambiadas). */
    fun evaluate(store: AppStore, changed: List<String>) {
        val s = store.settings
        val ctx = store.contextOf()
        val now = LocalDateTime.now()

        // ── Picos ──
        if (s.spikeAlerts) {
            val threshold = if (s.spikeThreshold < 0.5) 0.5 else s.spikeThreshold
            for (id in s.spikeWatch) {
                val entry = store.board.sources[id]
                if (!liveVerified(entry)) continue
                val rate = entry!!.rate
                val base = baseline[id] ?: rate
                baseline[id] = rate
                if (base <= 0) continue
                val pct = (rate / base - 1) * 100
                if (Math.abs(pct) < threshold) continue
                val lastSpike = spikeCooldown[id]
                if (lastSpike != null && Duration.between(lastSpike, now).toMinutes() < 30) continue
                spikeCooldown[id] = now
                if (!claim("spike.$id")) continue
                val label = RateSource.of(id)?.label ?: id
                notify(NotifKind.SPIKE, NotificationsService.CH_RATE_ALERTS,
                    "Pico en $label",
                    "La tasa de $label se movió ${fmtPct(pct)} (de ${fmtRate(base)} a ${fmtRate(rate)}).",
                    store)
            }
        } else {
            for (id in s.spikeWatch) {
                val entry = store.board.sources[id]
                if (liveVerified(entry)) baseline[id] = entry!!.rate
            }
        }

        // ── Metas de tasa (histéresis) ──
        targetRate(store, "bcv", "ves-bcv", s.targetBcv, "Dólar BCV")

        // ── Brecha del mercado (USDT) vs el Dólar BCV ──
        val gap = if (liveVerified(store.board.sources["ves-bcv"]) &&
            liveVerified(store.board.sources["usdt-ves"])) ctx.gapPct() else null
        if (gap != null && Math.abs(gap) >= gapThreshold) {
            if (claim("gap")) {
                notify(NotifKind.GAP, NotificationsService.CH_RATE_ALERTS,
                    "Brecha Dólar BCV ↔ USDT",
                    "La referencia del mercado (USDT) está en ${fmtPct(gap)} sobre el Dólar BCV (umbral ${fmtNum(gapThreshold, 0)} %).",
                    store)
            }
        }

        // ── Cambio del día (BCV vs snapshot de ayer) ──
        val today = SnapshotPoint.dayKey(now.toLocalDate())
        val yesterday = SnapshotPoint.dayKey(now.toLocalDate().minusDays(1))
        val t = store.snapshots.filter { it.sourceId == "ves-bcv" }.sortedBy { it.day }
        val todayP = t.firstOrNull { it.day == today }
        val yestP = t.firstOrNull { it.day == yesterday }
        if (liveVerified(store.board.sources["ves-bcv"]) &&
            todayP != null && yestP != null && yestP.rate > 0) {
            val pct = (todayP.rate / yestP.rate - 1) * 100
            if (Math.abs(pct) >= dailyThreshold && claim("daily.$today")) {
                notify(NotifKind.DAILY, NotificationsService.CH_RATE_ALERTS,
                    "Cambio del día en el Dólar BCV",
                    "La tasa oficial se movió ${fmtPct(pct)} hoy.", store)
            }
        }

        // ── Recordatorio diario (app abierta) ──
        reminderCheck(store)
    }

    /** Recordatorio diario (claim por día). */
    fun reminderCheck(store: AppStore) {
        if (!reminderEnabled) return
        val t = LocalDateTime.now()
        if (t.hour != reminderHour) return
        if (!claim("reminder.${SnapshotPoint.dayKey(t.toLocalDate())}")) return
        notify(NotifKind.REMINDER, NotificationsService.CH_REMINDERS,
            "¿Ya registraste los precios de hoy?",
            "Un minuto en Productos mantiene tu libro al día (y tus metas de precio útiles).",
            store)
    }

    /** Subida de precio por producto (v17.5). */
    fun checkProductRise(store: AppStore, productId: String, productName: String,
                         oldPrice: Double, newPrice: Double, storeName: String?) {
        if (oldPrice <= 0 || newPrice <= 0) return
        val pct = (newPrice / oldPrice - 1) * 100
        if (pct < productRiseThreshold) return
        if (!claim("product-rise.$productId.${SnapshotPoint.dayKey(java.time.LocalDate.now())}")) return
        val donde = if (storeName.isNullOrEmpty()) "" else " en $storeName"
        notify(NotifKind.THRESHOLD, NotificationsService.CH_RATE_ALERTS,
            "Subió $productName",
            "Nuevo precio ${fmtUSD(newPrice)}$donde · ${fmtPct(pct)} vs el anterior (${fmtUSD(oldPrice)}).",
            store)
    }

    /** Metas de precio por PRODUCTO (in-app y workmanager). */
    fun checkProductTargets(store: AppStore) {
        val today = SnapshotPoint.dayKey(java.time.LocalDate.now())
        for (p in store.products) {
            val t = p.targetPrice ?: continue
            if (t <= 0) continue
            val last = p.latestRecord ?: continue
            if (last.price <= 0) continue
            val met = last.price <= t * (1 - K_TARGET_EPS)
            if (met) {
                val fresh = p.metSince == null ||
                    SnapshotPoint.dayKey(p.metSince!!.toLocalDate()) == today
                if (fresh && claim("price-target.${p.id}.$today")) {
                    notify(NotifKind.THRESHOLD, NotificationsService.CH_PRICE_TARGETS,
                        "¡${p.name} bajo tu meta!",
                        "Último precio ${fmtUSD(last.price)} · meta ${fmtUSD(t)}. Momento de comprar si lo tenías vigilado.",
                        store)
                }
                if (p.metSince == null) store.setMetSince(p.id, LocalDateTime.now())
            } else if (p.metSince != null) {
                store.setMetSince(p.id, null)
            }
        }
    }

    /** Histéresis de metas: avisa una vez al cruzar, rearma al bajar. */
    private fun targetRate(store: AppStore, key: String, sourceId: String,
                           target: Double?, label: String) {
        if (target == null || target <= 0) return
        val entry = store.board.sources[sourceId] ?: return
        if (!liveVerified(entry)) return
        val rate = entry.rate
        if (rate <= 0) return
        val armed = prefs.getBoolean("valorave.target-armed.$key", true)
        if (rate >= target) {
            if (armed && claim("target.$key")) {
                prefs.edit().putBoolean("valorave.target-armed.$key", false).apply()
                notify(NotifKind.TARGET, NotificationsService.CH_RATE_ALERTS,
                    "$label alcanzó tu meta",
                    "La tasa de $label llegó a ${fmtRate(rate)} (meta ${fmtRate(target)}).",
                    store)
            }
        } else {
            if (!armed) prefs.edit().putBoolean("valorave.target-armed.$key", true).apply()
        }
    }

    private fun notify(kind: NotifKind, channelId: String, title: String, body: String, store: AppStore) {
        NotificationsService.show(context, channelId, title, body, "valorave-${kind.code}")
        store.pushNotification(kind, title, body)
    }
}
