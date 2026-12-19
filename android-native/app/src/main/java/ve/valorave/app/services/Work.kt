package ve.valorave.app.services

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.time.Duration
import java.time.LocalDateTime
import java.util.concurrent.TimeUnit
import ve.valorave.app.core.AppData
import ve.valorave.app.data.AppStore
import ve.valorave.app.data.Backup
import ve.valorave.app.data.Board
import ve.valorave.app.data.Http
import ve.valorave.app.core.K_DATA_VERSION
import ve.valorave.app.core.RateBoard
import ve.valorave.app.core.RateEntry
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.dtOf

// ─── Port de lib/services/workmanager_service_vm.dart ───────────────────────

object WorkService {

    const val RATES_SYNC = "ve.valorave.rates-sync"
    const val BACKUP_WEEKLY = "ve.valorave.backup-weekly"

    fun init(context: Context) {
        val wm = WorkManager.getInstance(context)
        wm.enqueueUniquePeriodicWork(
            RATES_SYNC,
            ExistingPeriodicWorkPolicy.KEEP,
            PeriodicWorkRequestBuilder<RatesWorker>(1, TimeUnit.HOURS)
                .setConstraints(
                    Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build())
        wm.enqueueUniquePeriodicWork(
            BACKUP_WEEKLY,
            ExistingPeriodicWorkPolicy.KEEP,
            PeriodicWorkRequestBuilder<BackupWorker>(7, TimeUnit.DAYS).build())
        scheduleDailyReminder(context)
    }

    private fun reminderPendingIntent(context: Context, flags: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context, 1001,
            Intent(context, ReminderReceiver::class.java),
            flags)

    /** Recordatorio diario exacto (id 1001). */
    fun scheduleDailyReminder(context: Context) {
        val prefs = context.getSharedPreferences("valorave.prefs", Context.MODE_PRIVATE)
        if (!prefs.getBoolean("valorave.reminder.enabled", false)) return
        val hour = prefs.getInt("valorave.reminder.hour", 9)
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val at = java.time.LocalDate.now().atTime(hour, 0)
        var next = at
        if (!next.isAfter(LocalDateTime.now())) next = next.plusDays(1)
        val pi = reminderPendingIntent(context,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        try {
            val millis = java.time.ZonedDateTime.of(next, java.time.ZoneId.systemDefault())
                .toInstant().toEpochMilli()
            if (Build.VERSION.SDK_INT >= 31) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, millis, pi)
            }
        } catch (_: SecurityException) { }
    }

    fun cancelDailyReminder(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(reminderPendingIntent(context, PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE))
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences("valorave.prefs", Context.MODE_PRIVATE)
        if (!prefs.getBoolean("valorave.reminder.enabled", false)) return
        NotificationsService.showReminder(context)
        WorkService.scheduleDailyReminder(context)
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            WorkService.scheduleDailyReminder(context)
        }
    }
}

/** Refresco horario en 2º plano (solo parches: metSince + anillo fusionado). */
class RatesWorker(appContext: Context, params: WorkerParameters) :
    Worker(appContext, params) {

    override fun doWork(): Result {
        val context = applicationContext
        val store = AppStore.get(context)
        return try {
            val fetched = fetchBoardSimple()
            if (fetched.isNotEmpty()) {
                val clean = RateBoard(
                    sources = fetched.filterKeys { RateSource.of(it) != null },
                    providers = listOf("workmanager"),
                    degraded = emptyList(),
                    lastUpdate = LocalDateTime.now(),
                    fetchedAt = LocalDateTime.now(),
                )
                val summarized = Board.summarizeBoard(clean)
                store.setRateBoard(summarized)
                store.appendSnapshotsFrom(summarized)
                WidgetService.updateBcv(context,
                    summarized.sources["ves-bcv"]?.rate,
                    summarized.sources["usdt-ves"]?.rate)
            }
            val alerts = AlertEngine(store.prefs, context)
            alerts.reminderCheck(store)
            alerts.checkProductTargets(store)
            Result.success()
        } catch (_: Exception) {
            Result.retry()
        }
    }

    /** HttpClient simple: DolarAPI VE oficial → DolarVZLA → CalculaYa usdt. */
    private fun fetchBoardSimple(): Map<String, RateEntry> {
        val out = HashMap<String, RateEntry>()
        fun put(id: String, rate: Double?, at: String?) {
            if (rate != null && rate > 0 && rate.isFinite()) {
                out[id] = RateEntry(rate = rate, updatedAt = dtOf(at) ?: LocalDateTime.now())
            }
        }
        // 1) DolarAPI VE oficial
        try {
            val v = Http.getJson("https://ve.dolarapi.com/v1/dolares", 8000)
            if (v is JSONArray) {
                for (i in 0 until v.length()) {
                    val row = v.opt(i) as? JSONObject ?: continue
                    if (row.optString("fuente") != "oficial") continue
                    put("ves-bcv", row.opt("promedio")?.toString()?.toDoubleOrNull(),
                        row.optString("fechaActualizacion"))
                }
            }
        } catch (_: Exception) { }
        // 2) DolarVZLA
        if (!out.containsKey("ves-bcv")) {
            try {
                val v = Http.getJson("https://rates.dolarvzla.com/bcv/current.json", 8000)
                if (v is JSONObject) {
                    val cur = v.optJSONObject("current")
                    if (cur != null) {
                        val r = cur.opt("usd")?.toString()?.toDoubleOrNull()
                        put("ves-bcv", r, cur.optString("date"))
                    }
                }
            } catch (_: Exception) { }
        }
        // 3) CalculaYa (usdt)
        try {
            val v = Http.getJson(
                "https://calculaya-api.jalvarezgw19.workers.dev/tasas", 8000)
            if (v is JSONObject) {
                val usd = v.opt("usd")?.toString()?.toDoubleOrNull()
                if (usd != null && !out.containsKey("ves-bcv")) put("ves-bcv", usd, v.optString("rate_date"))
                val usdt = v.opt("usdt")?.toString()?.toDoubleOrNull()
                if (usdt != null && !out.containsKey("usdt-ves")) put("usdt-ves", usdt, v.optString("rate_date"))
            }
        } catch (_: Exception) { }
        return out
    }
}

/** Respaldo automático semanal: <docs>/backups/backup-valorave-YYYY-MM-DD.json (retención 4). */
class BackupWorker(appContext: Context, params: WorkerParameters) :
    Worker(appContext, params) {

    override fun doWork(): Result {
        val context = applicationContext
        val store = AppStore.get(context)
        if (!store.hydrated.value) store.hydrate()
        if (store.data.products.isEmpty() && store.data.purchases.isEmpty()) return Result.success()
        return try {
            val dir = File(context.filesDir, "backups")
            dir.mkdirs()
            val name = "backup-valorave-${java.time.LocalDate.now()}.json"
            val raw = Backup.exportBackupJson(store.data)
            File(dir, name).writeText(raw)
            // Retención 4
            val all = dir.listFiles()?.filter { it.name.startsWith("backup-valorave-") }
                ?.sortedByDescending { it.name } ?: emptyList()
            all.drop(4).forEach { it.delete() }
            Result.success()
        } catch (_: Exception) {
            Result.retry()
        }
    }
}
