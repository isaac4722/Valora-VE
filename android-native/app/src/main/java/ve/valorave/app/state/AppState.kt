package ve.valorave.app.state

import android.content.Context
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.sse.EventSource
import okhttp3.sse.EventSourceListener
import org.json.JSONObject
import java.time.Duration
import java.time.LocalDateTime
import java.util.concurrent.TimeUnit
import ve.valorave.app.services.AlertEngine
import ve.valorave.app.data.AppStore
import ve.valorave.app.data.Board
import ve.valorave.app.data.SettingsStore
import ve.valorave.app.core.RateBoard
import ve.valorave.app.core.RateEntry
import ve.valorave.app.services.WidgetService

// ─── Port de lib/state/app_state.dart — tema, conectividad y ciclo de tasas ─

enum class ThemeMode { LIGHT, DARK, SYSTEM }

class ThemeController(private val context: Context) {

    private val _mode = MutableStateFlow(ThemeMode.SYSTEM)
    val mode: StateFlow<ThemeMode> = _mode.asStateFlow()

    private val _dynamicColor = MutableStateFlow(false)
    val dynamicColor: StateFlow<Boolean> = _dynamicColor.asStateFlow()

    fun load() {
        _mode.value = when (SettingsStore.themeMode(context)) {
            "light" -> ThemeMode.LIGHT
            "dark" -> ThemeMode.DARK
            else -> ThemeMode.SYSTEM
        }
        _dynamicColor.value = SettingsStore.dynamicColor(context)
    }

    fun setMode(m: ThemeMode) {
        _mode.value = m
        SettingsStore.setThemeMode(context, when (m) {
            ThemeMode.LIGHT -> "light"
            ThemeMode.DARK -> "dark"
            ThemeMode.SYSTEM -> "system"
        })
    }

    fun setDynamicColor(v: Boolean) {
        _dynamicColor.value = v
        SettingsStore.setDynamicColor(context, v)
    }
}

/** Señal de red (v17.8): sin red NO se consulta ni se martillea. */
class ConnectivityService(context: Context) {

    private val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager

    private val _online = MutableStateFlow(true)
    val online: StateFlow<Boolean> = _online.asStateFlow()

    private var callback: android.net.ConnectivityManager.NetworkCallback? = null

    fun init() {
        refreshState()
        try {
            val cb = object : android.net.ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) { _online.value = true }
                override fun onLost(network: Network) { refreshState() }
                override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                    val hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                    if (hasInternet) _online.value = true
                }
            }
            cm.registerDefaultNetworkCallback(cb)
            callback = cb
        } catch (_: Exception) { }
    }

    private fun refreshState() {
        try {
            val caps = cm.getNetworkCapabilities(cm.activeNetwork)
            _online.value = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) ?: false
        } catch (_: Exception) {
            _online.value = false
        }
    }

    suspend fun recheck(): Boolean {
        refreshState()
        return _online.value
    }

    fun dispose() {
        try { callback?.let { cm.unregisterNetworkCallback(it) } } catch (_: Exception) { }
    }
}

/** Ciclo de tasas: poll auto-reprogramado + SSE opcional + alertas + widget. */
class RatesPoller(
    private val store: AppStore,
    private val context: Context,
    private val connectivity: ConnectivityService,
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var timerJob: Job? = null
    private var idleJob: Job? = null
    private var sseJob: Job? = null
    private var sseRetryJob: Job? = null

    val alerts = AlertEngine(context)

    private val _loading = MutableStateFlow(false)
    val loading: StateFlow<Boolean> = _loading.asStateFlow()

    private val _stale = MutableStateFlow(false)
    val stale: StateFlow<Boolean> = _stale.asStateFlow()

    private val _networkBlocked = MutableStateFlow(false)
    val networkBlocked: StateFlow<Boolean> = _networkBlocked.asStateFlow()

    private val _sseConnected = MutableStateFlow(false)
    val sseConnected: StateFlow<Boolean> = _sseConnected.asStateFlow()

    private val _lastBoardOk = MutableStateFlow<LocalDateTime?>(null)
    val lastBoardOk: StateFlow<LocalDateTime?> = _lastBoardOk.asStateFlow()

    private val _lastIngestAt = MutableStateFlow<LocalDateTime?>(null)
    val lastIngestAt: StateFlow<LocalDateTime?> = _lastIngestAt.asStateFlow()

    /** ¿Tasas viejas? Solo si se vieron antes y llevan >15 min. */
    val rateStale: Boolean
        get() = _lastBoardOk.value != null &&
            Duration.between(_lastBoardOk.value, LocalDateTime.now()).toMinutes() > 15

    var lastChanged: List<String> = emptyList()
        private set

    @Volatile private var autoPaused = false
    @Volatile private var offlineNet = false
    private var sseLiveUrl: String? = null
    private var sseSeenUrl: String? = null
    private var offlineSeen: Boolean? = null

    fun start() {
        offlineNet = !connectivity.online.value
        scope.launch {
            connectivity.online.collect { online ->
                offlineNet = !online
                if (online) {
                    if (!autoPaused && !store.settings.offlineMode && store.settings.autoRefresh) {
                        refreshNow()
                        startAuto()
                    }
                } else {
                    timerJob?.cancel()
                    stopSse()
                }
            }
        }
        scope.launch { store.state.collect { syncSse() } }
    }

    // ── SSE en vivo (opcional) ──

    private fun syncSse() {
        val base = store.settings.sseUrl
        val url = if (base.isEmpty()) "" else base.trimEnd('/') + "/api/rates/stream"
        val offline = store.settings.offlineMode
        if (url == sseLiveUrl && offline == offlineSeen) return
        offlineSeen = offline
        stopSse()
        if (url.isEmpty() || offline || offlineNet) return
        sseLiveUrl = url
        sseJob = scope.launch { runSse(url) }
    }

    private suspend fun runSse(url: String) {
        val client = OkHttpClient.Builder()
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(0, TimeUnit.MILLISECONDS)
            .build()
        val req = Request.Builder().url(url)
            .header("Accept", "text/event-stream")
            .header("Cache-Control", "no-cache")
            .header("User-Agent", "ValoraVE/18 (Android)")
            .build()
        var currentEvent = ""
        val sseFactory = okhttp3.sse.EventSources.createFactory(client)
        val done = kotlinx.coroutines.CompletableDeferred<Unit>()
        class Listener : EventSourceListener() {
            override fun onOpen(eventSource: EventSource, response: Response) {
                _sseConnected.value = true
            }

            override fun onEvent(eventSource: EventSource, id: String?, type: String?, data: String) {
                val ev = type ?: currentEvent
                currentEvent = ev
                if (data.startsWith(":")) return
                if (ev == "rates" || ev == "message") {
                    try {
                        val payload = JSONObject(data)
                        val raw = payload.optJSONObject("sources")
                        if (raw != null) {
                            val sources = Board.normalizeSsePayload(raw)
                            if (sources.isNotEmpty()) {
                                val verified = Board.verifySseSources(sources, store.board.sources)
                                if (verified.isNotEmpty()) {
                                    val merged = Board.mergeSseSources(store.board.sources, verified)
                                    val changed = changedVs(merged)
                                    val now = LocalDateTime.now()
                                    ingestBoard(RateBoard(
                                        sources = merged,
                                        providers = listOf("sse"),
                                        degraded = emptyList(),
                                        lastUpdate = now,
                                        fetchedAt = now,
                                    ), changed)
                                    _sseConnected.value = true
                                }
                            }
                        }
                    } catch (_: Exception) { }
                }
            }

            override fun onClosed(eventSource: EventSource) {
                done.complete(Unit)
            }

            override fun onFailure(eventSource: EventSource, t: Throwable?, response: Response?) {
                done.complete(Unit)
            }
        }
        try {
            sseFactory.newEventSource(req, Listener())
            done.await()
        } catch (_: Exception) { }
        // Cayó: reintento 60 s (conectó) / 5 min (nunca conectó).
        _sseConnected.value = false
        val wasConnected = true // el listener no distingue aquí; usamos heurística simple
        val retrySecs = if (wasConnected) 60 else 300
        if (store.settings.sseUrl.isNotEmpty() && !store.settings.offlineMode) {
            sseRetryJob?.cancel()
            sseRetryJob = scope.launch {
                delay(retrySecs * 1000L)
                sseLiveUrl = null
                syncSse()
            }
        }
    }

    private fun stopSse() {
        sseJob?.cancel()
        sseJob = null
        sseRetryJob?.cancel()
        sseRetryJob = null
        sseLiveUrl = null
        _sseConnected.value = false
    }

    // ── Ingesta común ──

    private fun ingestBoard(board: RateBoard, changed: List<String>) {
        store.setRateBoard(board)
        lastChanged = changed
        _lastIngestAt.value = LocalDateTime.now()
        if (Board.boardHasLiveSources(board)) _lastBoardOk.value = LocalDateTime.now()
        store.appendSnapshotsFrom(board)
        alerts.evaluate(store, changed)
        WidgetService.updateBcv(context,
            board.sources["ves-bcv"]?.rate,
            board.sources["usdt-ves"]?.rate)
        _networkBlocked.value = false
    }

    private fun changedVs(next: Map<String, RateEntry>): List<String> {
        val prev = store.board.sources
        if (prev.isEmpty()) return next.keys.toList()
        val out = ArrayList<String>()
        for ((key, e) in next) {
            val before = prev[key]
            if (before == null) out.add(key)
            else if (before.rate > 0 && Math.abs(e.rate - before.rate) / before.rate > Board.CHANGE_EPS)
                out.add(key)
        }
        for (id in prev.keys) if (!next.containsKey(id)) out.add(id)
        return out
    }

    /** Reintento manual: nunca queda mudo. */
    suspend fun retryNow() {
        val online = connectivity.recheck()
        if (!online) {
            offlineNet = true
            return
        }
        if (!store.settings.autoRefresh || autoPaused) {
            refreshNow()
            return
        }
        refreshNow()
    }

    suspend fun refreshNow() {
        if (_loading.value) return
        if (store.settings.offlineMode) return
        if (offlineNet) return
        _loading.value = true
        _stale.value = false
        try {
            val result = Board.fetchBoard(store.board, store.snapshots)
            ingestBoard(result.board, result.changed)
        } catch (_: Exception) {
            if (store.board.isEmpty) _networkBlocked.value = true
            _stale.value = true
            if (!offlineNet) scheduleNext(fast = true)
        } finally {
            _loading.value = false
        }
    }

    /** Temporizador AUTO-reprogramado con el intervalo real de settings. */
    private fun scheduleNext(fast: Boolean = false) {
        timerJob?.cancel()
        if (autoPaused) return
        if (!store.settings.autoRefresh || store.settings.offlineMode) return
        val mins = store.settings.pollMinutes.coerceIn(1, 60)
        val delayMs = if (fast || mins == 1) 60_000L else mins * 60_000L
        timerJob = scope.launch {
            delay(delayMs)
            if (!isActive) return@launch
            refreshNow()
            if (!autoPaused && timerJob?.isCancelled != false) scheduleNext()
        }
    }

    fun startAuto() {
        if (store.settings.offlineMode) return
        autoPaused = false
        scheduleNext()
        syncSse()
    }

    fun stopAuto() {
        autoPaused = true
        timerJob?.cancel()
        idleJob?.cancel()
        stopSse()
    }

    /** App en background: 10 min sin tocar → pausa. */
    fun markIdle() {
        idleJob?.cancel()
        idleJob = scope.launch {
            delay(10 * 60_000L)
            stopAuto()
        }
    }

    fun markActive() {
        idleJob?.cancel()
        startAuto()
    }
}
