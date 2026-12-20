package ve.valorave.app.data

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.SharedPreferencesMigration
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.core.stringSetPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking

// ─── shared_preferences → Jetpack DataStore (plan de migración) ─────────────
// Mismo archivo conceptual «valorave.prefs» pero sobre Preferences DataStore:
// escrituras atómicas off-main, sin bloqueos de UI y con migración automática
// de los SharedPreferences legados (mismas claves → mismos valores).
// Las claves se conservan 1:1 para que la migración sea transparente.

private val Context.settingsStore: DataStore<Preferences> by preferencesDataStore(
    name = "valorave.settings",
    produceMigrations = { ctx -> listOf(SharedPreferencesMigration(ctx, "valorave.prefs")) }
)

object SettingsStore {

    // ── Claves (idénticas a las del legacy valorave.prefs) ───────────────
    private val K_THEME = stringPreferencesKey("valorave.themeMode")
    private val K_DYNAMIC = booleanPreferencesKey("valorave.dynamicColor")
    private val K_RECENTS = stringPreferencesKey("valorave.recents")
    private val K_NOTES = stringPreferencesKey("valorave.conv-notes")
    private val K_REM_ENABLED = booleanPreferencesKey("valorave.reminder.enabled")
    private val K_REM_HOUR = intPreferencesKey("valorave.reminder.hour")
    private val K_FIRED = stringSetPreferencesKey("valorave.alert-fired")
    private val K_TH_GAP = stringPreferencesKey("valorave.alert-thresholds.gap")
    private val K_TH_DAILY = stringPreferencesKey("valorave.alert-thresholds.daily")
    private val K_TH_PRODUCT = stringPreferencesKey("valorave.alert-thresholds.product")
    private val K_W_RATE = stringPreferencesKey("widgetBcvRate")
    private val K_W_USDT = stringPreferencesKey("widgetUsdtRate")
    private val K_W_UPDATED = stringPreferencesKey("widgetBcvUpdated")
    private val K_LIVE_ADDR = stringPreferencesKey("valorave.liveServerAddr")
    private val K_LIVE_TOKEN = stringPreferencesKey("valorave.liveServerToken")

    private val ioScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** Lectura síncrona: barata — DataStore retiene el estado en memoria tras la primera carga. */
    private fun <T> read(ctx: Context, block: (Preferences) -> T): T =
        runBlocking { block(ctx.settingsStore.data.first()) }

    /** Escritura síncrona (receptores/workers: se necesita el valor YA persistido). */
    private fun write(ctx: Context, block: (MutablePreferences) -> Unit) {
        runBlocking { ctx.settingsStore.edit(block) }
    }

    /** Escritura asíncrona (UI: nunca bloquea main). */
    private fun writeAsync(ctx: Context, block: (MutablePreferences) -> Unit) {
        ioScope.launch { ctx.settingsStore.edit(block) }
    }

    // ── Tema (ThemeController) ───────────────────────────────────────────

    fun themeMode(ctx: Context): String = read(ctx) { it[K_THEME] ?: "system" }
    fun dynamicColor(ctx: Context): Boolean = read(ctx) { it[K_DYNAMIC] ?: false }
    fun setThemeMode(ctx: Context, mode: String) = writeAsync(ctx) { it[K_THEME] = mode }
    fun setDynamicColor(ctx: Context, v: Boolean) = writeAsync(ctx) { it[K_DYNAMIC] = v }

    // ─── Recientes y notas del conversor (quick-tools) ────────────────────

    fun recents(ctx: Context): String = read(ctx) { it[K_RECENTS] ?: "" }
    fun conversionNotes(ctx: Context): String = read(ctx) { it[K_NOTES] ?: "" }

    /** updateRecents hace lectura-modificación-escritura atómica sobre la clave. */
    fun updateRecents(ctx: Context, transform: (String) -> String) {
        ioScope.launch {
            ctx.settingsStore.edit { p -> p[K_RECENTS] = transform(p[K_RECENTS] ?: "") }
        }
    }

    fun setConversionNotes(ctx: Context, text: String) = writeAsync(ctx) {
        it[K_NOTES] = if (text.length > 5000) text.substring(0, 5000) else text
    }

    // ─── Recordatorio diario ─────────────────────────────────────────────

    fun reminderEnabled(ctx: Context): Boolean = read(ctx) { it[K_REM_ENABLED] ?: false }
    fun reminderHour(ctx: Context): Int = read(ctx) { it[K_REM_HOUR] ?: 9 }
    fun setReminder(ctx: Context, enabled: Boolean, hour: Int) = writeAsync(ctx) {
        it[K_REM_ENABLED] = enabled
        it[K_REM_HOUR] = hour
    }

    // ─── AlertEngine: dedupe y umbrales ───────────────────────────────────

    fun firedSet(ctx: Context): Set<String> = read(ctx) { it[K_FIRED] ?: emptySet() }
    fun saveFired(ctx: Context, fired: Map<String, String>) = writeAsync(ctx) {
        it[K_FIRED] = fired.entries.map { (k, v) -> "$k|$v" }.toSet()
    }

    /** Umbrales como doubles (se guardan en string, igual que el legacy). */
    fun thresholds(ctx: Context): Triple<Double, Double, Double> = read(ctx) { p ->
        Triple(
            p[K_TH_GAP]?.toDoubleOrNull() ?: 15.0,
            p[K_TH_DAILY]?.toDoubleOrNull() ?: 5.0,
            p[K_TH_PRODUCT]?.toDoubleOrNull() ?: 10.0
        )
    }

    fun threshold(ctx: Context, key: String): Double = read(ctx) { p ->
        when (key) {
            "gap" -> p[K_TH_GAP]
            "daily" -> p[K_TH_DAILY]
            else -> p[K_TH_PRODUCT]
        }?.toDoubleOrNull() ?: if (key == "gap") 15.0 else if (key == "daily") 5.0 else 10.0
    }

    fun setThreshold(ctx: Context, key: String, value: Double) = writeAsync(ctx) {
        val s = value.toString()
        when (key) {
            "gap" -> it[K_TH_GAP] = s
            "daily" -> it[K_TH_DAILY] = s
            else -> it[K_TH_PRODUCT] = s
        }
    }

    // ─── Histéresis de metas (avisa una vez al cruzar, rearma al bajar) ─────

    fun targetArmed(ctx: Context, key: String): Boolean = read(ctx) { p ->
        p[booleanPreferencesKey("valorave.target-armed.$key")] ?: true
    }

    fun setTargetArmed(ctx: Context, key: String, armed: Boolean) = writeAsync(ctx) {
        it[booleanPreferencesKey("valorave.target-armed.$key")] = armed
    }

    // ─── Widget Dólar BCV ─────────────────────────────────────────────────

    data class WidgetValues(val rate: String, val usdt: String, val updated: String)

    fun widgetValues(ctx: Context): WidgetValues = read(ctx) { p ->
        WidgetValues(
            rate = p[K_W_RATE] ?: "—",
            usdt = p[K_W_USDT] ?: "—",
            updated = p[K_W_UPDATED] ?: "—"
        )
    }

    /** Escritura síncrona: el widget debe reflejarse YA en esta pasada de onUpdate. */
    fun setWidgetValues(ctx: Context, rate: String, usdt: String, updated: String) =
        write(ctx) {
            it[K_W_RATE] = rate
            it[K_W_USDT] = usdt
            it[K_W_UPDATED] = updated
        }

    // ─── Sala modo Servidor (socket.io propio del usuario) ────────────────

    fun liveServerAddr(ctx: Context): String = read(ctx) { it[K_LIVE_ADDR] ?: "" }
    fun liveServerToken(ctx: Context): String = read(ctx) { it[K_LIVE_TOKEN] ?: "" }

    /** Vacío = sin servidor. Igual que Flutter: se guarda recortado. */
    fun setLiveServer(ctx: Context, addr: String, token: String) = writeAsync(ctx) {
        it[K_LIVE_ADDR] = addr.trim()
        it[K_LIVE_TOKEN] = token.trim()
    }
}
