/// ─── Estado de la app: store + tema + ciclo de tasas ────────────────────────
/// Fase 1e (orden del dueño · consolidación): este archivo vive AHORA en
/// lib/providers/ — la capa de estado es UNA sola (controladores
/// ChangeNotifier + Riverpod como DI, patrón CalculaYa).
/// Capas: core/models.dart (dominio puro) ← data/store.dart (AppStore, 3
/// cajas JSON en Hive: data · snapshots · notifs) ← ESTE archivo y sus
/// hermanos de providers/ (controladores + DI) ← pantallas.
/// AppStore hidrata Hive al arrancar; RatesPoller consulta
/// las 4 regiones cada 60 s (autoRefresh) con apagado idle tras 10 min en
/// background, y alimenta snapshots 180 días.
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';
import '../data/board.dart';
import '../data/history_sync.dart';
import '../data/rate_history.dart';
import '../data/sse_stream.dart';
import '../data/store.dart';
import '../services/alerts.dart';
import '../services/connectivity.dart';
import '../services/widget_service.dart';
import '../services/notifications.dart';

/// Controlador de tema (light/dark/system — vive FUERA de Settings, igual
/// que next-themes en la web: el modelo §1.8 no tiene theme).
class ThemeController extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  /// Material You (dp6 · mejora 2): opt-in. Con true, Android 12+ tiñe
  /// botones/selección con la paleta del sistema armonizada; superficies y
  /// semántica de dinero siguen siendo tokens de marca (ver AppTheme).
  bool _dynamicColor = false;
  bool get dynamicColor => _dynamicColor;

  Future<void> load(SharedPreferences prefs) async {
    final s = prefs.getString('valorave.themeMode') ?? 'system';
    _mode = switch (s) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _dynamicColor = prefs.getBool('valorave.dynamicColor') ?? false;
    notifyListeners();
  }

  Future<void> setMode(ThemeMode m, SharedPreferences prefs) async {
    _mode = m;
    await prefs.setString('valorave.themeMode', switch (m) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      _ => 'system',
    });
    notifyListeners();
  }

  Future<void> setDynamicColor(bool v, SharedPreferences prefs) async {
    _dynamicColor = v;
    await prefs.setBool('valorave.dynamicColor', v);
    notifyListeners();
  }
}

/// Ciclo de tasas: poll 60 s (respetando ahorro de datos), apagado idle 10
/// min, primero al arrancar. Emite flashes de cambios al AlertEngine.
/// OFFLINE REAL (v17.8): con [ConnectivityService] la señal de red manda —
/// sin red NO se consulta (cero timeouts de 7 s fingiendo carga), NO se
/// reintenta en bucle (se detiene el martilleo) y al volver la red se
/// refresca solo. SSE EN VIVO opcional (17.7): si settings.sseUrl apunta a
/// un despliegue web ValoraVE, el tablero también se empuja por
/// `/api/rates/stream` (push del servidor); el polling SIGUE como latido y
/// respaldo — si el stream muere, la app no se entera de nada malo.
class RatesPoller extends ChangeNotifier {
  RatesPoller(
    this._store,
    this._notifs,
    this._alerts, {
    ConnectivityService? connectivity,
    this.gapFiller = fillRecentGaps,
  }) {
    _store.addListener(_onStoreChanged);
    _connectivity = connectivity;
    // Estado INICIAL de red (v17.8): si la app arranca SIN red no habrá
    // transición que escuchar — el flag nace con la verdad del día uno.
    _offlineNet = !(connectivity?.isOnline ?? true);
    _netSub = connectivity?.onLineChanged.listen(_onNetChanged);
    // v65 (GF-A3): el «visto» del ciclo nace con la verdad del día uno —
    // el arranque arma el ciclo por fuera (main llama startAuto()); sin
    // esta siembra, un flip de config SIN mutación previa del store no
    // re-armaba nada.
    _pollSeenKey = _pollKeyOf(_store.settings);
  }

  final AppStore _store;
  final NotificationsService _notifs;
  final AlertEngine _alerts;

  /// UNIDAD 2 · seam de tests: el relleno del hueco reciente que dispara el
  /// ciclo rápido tras cada ingesta (default [fillRecentGaps] de
  /// history_sync). Los tests del ciclo lo sustituyen sin red.
  final Future<Map<String, int>> Function(
    List<SnapshotPoint>, {
    DateTime? now,
  })
  gapFiller;
  ConnectivityService? _connectivity;
  StreamSubscription<bool>? _netSub;

  Timer? _timer;
  Timer? _idleTimer;
  bool _loading = false;
  bool _stale = false;
  bool _networkBlocked = false;
  bool _disposed = false;

  /// UNIDAD 2: ¿el relleno del hueco reciente está en vuelo? (el ciclo y un
  /// resume pueden solapar; el guard evita descargas duplicadas).
  bool _gapFillBusy = false;

  /// v23.3 (pez 2-b P1-2): stopAuto() disparó — nada re-arma el ciclo (ni
  /// el callback en vuelo, ni un flap de red en background) hasta que
  /// startAuto() lo levante de nuevo (markActive al volver a la app).
  bool _autoPaused = false;
  bool get loading => _loading;
  bool get stale => _stale;
  bool get networkBlocked => _networkBlocked;

  /// SIN red según connectivity_plus (v17.8). La app sigue funcionando con
  /// los datos guardados — esto solo calma las consultas y los estados.
  bool _offlineNet = false;
  bool get offlineNet => _offlineNet;

  /// Cambio de red (v17.8): sin red → se detiene el ciclo (nada de
  /// martillar 60 s contra un muro); con red → refresco inmediato si el
  /// usuario permite las consultas.
  void _onNetChanged(bool online) {
    if (_disposed) return;
    final changed = _offlineNet == online;
    _offlineNet = !online;
    if (online) {
      // Volvió la red: solo si el ciclo está permitido (modo offline ELEGIDO
      // y autoRefresh respetados — el dueño manda, no la red). v23.3: si
      // stopAuto() ya pausó (app en background >10 min), un flap de red
      // NO revive el polling en background.
      if (!_autoPaused &&
          !_store.settings.offlineMode &&
          _store.settings.autoRefresh) {
        unawaited(refreshNow());
        startAuto();
      }
    } else {
      // Sin red: se cancela el latido (el stream SSE también se apaga —
      // _syncSse lo respeta).
      _timer?.cancel();
      _timer = null;
      _stopSse();
    }
    if (changed) notifyListeners();
  }

  // ── SSE en vivo (opcional) ──
  RatesStream? _sse;
  StreamSubscription<Map<String, dynamic>>? _sseSub;
  Timer? _sseRetry;
  String? _sseLiveUrl; // URL con la que el stream actual se abrió
  String? _sseSeenUrl; // última configuración vista (detecta cambios)
  bool _offlineSeen = false; // último toggle Modo offline visto (v47 COD-3)
  bool _sseConnected = false;

  /// ¿El stream SSE está recibiendo tableros? (punto de estado en Ajustes)
  bool get sseConnected => _sseConnected;

  /// Reacciona a cambios de settings relevantes (sseUrl/offlineMode y el
  /// ciclo de polling) sin reaccionar a cada mutación de
  /// productos/compras (comparación barata).
  void _onStoreChanged() {
    if (_disposed) return;
    final s = _store.settings;
    // v47 COD-3: el flip del Modo offline también re-sincroniza el stream —
    // «la app NO consulta ninguna API» (contrato v17.2 del propio archivo)
    // vale también con el SSE ya conectado, y al desactivar el modo el
    // stream vuelve sin esperar un resume/flap.
    if (s.sseUrl != _sseSeenUrl || s.offlineMode != _offlineSeen) {
      _sseSeenUrl = s.sseUrl;
      _syncSse();
    }
    // v65 (GF-A3): el ciclo de POLLING también obedece a la config. Antes
    // solo lo armaba startAuto() (arranque/resume): apagar el Modo offline
    // tras una caída de red dejaba el latido MUETO hasta un flap (con
    // sseUrl vacío las tasas no refrescaban jamás) y cambiar pollMinutes
    // no aplicaba hasta el disparo del Timer viejo (hasta 60 min).
    final pollKey = _pollKeyOf(s);
    if (pollKey != _pollSeenKey) {
      _pollSeenKey = pollKey;
      if (!s.offlineMode && s.autoRefresh) {
        // v23.3 intacto: pausado por idle/background NO revive con un
        // cambio de settings (markActive/startAuto manda).
        if (!_autoPaused) startAuto();
      } else {
        _timer?.cancel();
        _timer = null;
      }
    }
  }

  /// v65 (GF-A3): estado «visto» de la config que arma el ciclo — el flip
  /// de offlineMode/autoRefresh o el cambio de pollMinutes re-agendan.
  String _pollSeenKey = '';

  String _pollKeyOf(Settings s) =>
      '${s.offlineMode}|${s.autoRefresh}|${s.pollMinutes}';

  /// v65 (GF-A3): seam de tests — ¿el latido está ARMADO? (un Timer
  /// cancelado deja de ser activo: stopAuto() cancela sin anular).
  @visibleForTesting
  bool get debugPollTimerActive => _timer?.isActive ?? false;

  /// Último fetch OK (§5 rate-health): null = jamás se vio el tablero vivo.
  DateTime? _lastBoardOk;
  DateTime? get lastBoardOk => _lastBoardOk;

  /// v61 (Goldfish): última ingesta COMPLETA del ciclo (poll o SSE), viva o
  /// de respaldo — la evidencia honesta de «el ciclo corrió». El reloj de
  /// frescura (lastBoardOk) solo avanza con fuentes vivas: son dos relojes
  /// distintos con dos verdades distintas.
  DateTime? _lastIngestAt;
  DateTime? get lastIngestAt => _lastIngestAt;

  /// ¿Tasas viejas? SOLO si se vieron antes y llevan >15 min sin refrescar
  /// (regla §5: la caída se declara cuando hubo frescura y desapareció;
  /// sin primera vista no hay «caída», hay «sin datos» → networkBlocked).
  bool get rateStale =>
      _lastBoardOk != null &&
      DateTime.now().difference(_lastBoardOk!).inMinutes > 15;

  /// Última lista de fuentes cambiadas (para flashes del tablero).
  List<String> lastChanged = [];

  bool get offlineActive => _store.settings.offlineMode;

  /// Ingesta común de un tablero nuevo (poll o SSE): store + snapshots +
  /// alertas + widget BCV + reloj de frescura. Un solo camino, una sola
  /// verdad — el SSE nunca escribe por detrás del motor.
  void _ingestBoard(RateBoard board, List<String> changed) {
    _store.setRateBoard(board);
    lastChanged = changed;
    // v61 (Goldfish): evidencia de «el ciclo corrió» — viva o de respaldo.
    _lastIngestAt = DateTime.now();
    // Rate-health: fetch OK → reloj de frescura al día (§5). v61 (Goldfish):
    // SOLO si la ingesta trae al menos una fuente viva — el tablero 100 %
    // servido del libro (stale_snapshot) refrescaba el reloj «vivo» y el
    // banner «>15 min sin refrescar» era inalcanzable en degradación parcial
    // (VES muerto 3 h con COP vivo no mostraba nada).
    if (boardHasLiveSources(board)) _lastBoardOk = DateTime.now();
    // Snapshots 180 días.
    appendSnapshots(_store.snapshots, board);
    _store.persistSnapshots();
    // Motor de alertas (spikes, metas, brecha, daily). El callback
    // persist escribe cada aviso al centro de notificaciones del store
    // (sin import ciclos: el engine solo recibe la función).
    _alerts.evaluate(
      store: _store,
      changed: changed,
      notifs: _notifs,
      persist: (kind, title, body) =>
          _store.pushNotification(kind: kind, title: title, body: body),
    );
    // Widget Dólar BCV 4×1 (home_widget) — v50: la secundaria es la
    // referencia P2P USDT (antes el paralelo, retirado con su fuente).
    // v62 (GF-A2): la entrada viaja al widget — si es copia de respaldo
    // el servicio se salta el refresco y el sello usa la fecha real.
    unawaited(
      WidgetService.updateBcv(
        bcv: board.sources['ves-bcv']?.rate,
        usdt: board.sources['usdt-ves']?.rate,
        bcvEntry: board.sources['ves-bcv'],
      ),
    );
    _networkBlocked = false;
  }

  /// Cambios vs el tablero vigente — la MISMA regla changeEps del poll
  /// (diffChangedSources de board.dart; Fase 2: antes era una copia local
  /// del mismo cálculo y podía derivar de la del fetch).
  List<String> _changedVs(Map<String, RateEntry> next) =>
      diffChangedSources(_store.board.sources, next);

  /// Abre/cierra el stream SSE según settings (idempotente).
  void _syncSse() {
    if (_disposed) return;
    final base = _store.settings.sseUrl;
    final url = base.isEmpty
        ? ''
        : '${base.replaceAll(RegExp(r'/+$'), '')}/api/rates/stream';
    final offline = _store.settings.offlineMode;
    // El estado efectivo del stream es el par (url, offline): si ambos
    // siguen iguales, no hay nada que re-sincronizar (idempotencia).
    if (url == _sseLiveUrl && offline == _offlineSeen) return;
    _offlineSeen = offline;
    _stopSse();
    // v47 (GF final M-1): el corte deja el punto de estado honesto — el
    // indicador de Ajustes no puede seguir en «conexión activa» con el
    // stream ya cerrado (al reabrir, el primer tablero lo vuelve a true).
    if (_sseConnected) {
      _sseConnected = false;
      notifyListeners();
    }
    // v17.8: sin red no se abre el stream (reintenta al volver la red).
    if (url.isEmpty || offline || _offlineNet) return;
    _sseLiveUrl = url;
    _sse = RatesStream(dio: Dio(), url: url);
    _sseSub = _sse!.boards.listen(
      (board) {
        if (_disposed) return;
        // Payload del servidor web: {sources, providers, degraded}. Se
        // normaliza con el parser puro `normalizeSsePayload` (ids no String
        // fuera, tasas ≤ 0 fuera — v38 corrigió la clave `'$e.key'` que
        // nunca producía el id real) y entra por la ingesta común.
        final raw = board['sources'];
        final sources = raw is Map
            ? normalizeSsePayload(raw)
            : const <String, RateEntry>{};
        if (sources.isEmpty) return; // payload vacío: nada que ingerir
        // v61 (Goldfish): la vía SSE pasa por la MISMA verificación §5.2 que
        // el poll — antes el push entraba sin contrastar y contaba como
        // «vivo y verificado» para las alertas. Rechazado = no entra (lo
        // ausente sobrevive del tablero vigente en el merge de abajo).
        final verified = verifySseSources(sources, _store.board.sources);
        if (verified.isEmpty) {
          return; // solo rechazados: nada honesto que ingerir
        }
        // v23.3 (pez 2-b P1-1): el payload SSE puede llegar PARCIAL (un
        // despliegue web sin las fuentes cripto/CO de v23.2) — el stream
        // FUSIONA por id contra el tablero vigente, jamás lo reemplaza
        // (mergeSseSources es pura y vive testeada en board.dart): lo
        // ausente sobrevive y un push viejo no pisa un dato fresco.
        final merged = mergeSseSources(_store.board.sources, verified);
        final changed = _changedVs(merged);
        final now = DateTime.now();
        _ingestBoard(
          RateBoard(
            sources: merged,
            providers: const ['sse'],
            degraded: const [],
            lastUpdate: now,
            fetchedAt: now,
          ),
          changed,
        );
        if (!_sseConnected) {
          _sseConnected = true;
          notifyListeners();
        }
      },
      onDone: _sseDown,
      onError: (_) {
        _sseDown();
      },
    );
    _sse!.start();
  }

  /// El stream cayó: se apaga limpio y se reintenta más tarde mientras la
  /// URL siga configurada (el polling nunca dejó de correr). Reintento a
  /// 60 s si llegó a conectar; a 5 min si nunca conectó (no martilla un
  /// endpoint roto).
  void _sseDown() {
    if (_disposed) return;
    final wasConnected = _sseConnected;
    _stopSse();
    _sseConnected = false;
    if (wasConnected) notifyListeners();
    if (_store.settings.sseUrl.isEmpty || _store.settings.offlineMode) return;
    _sseRetry?.cancel();
    _sseRetry = Timer(
      wasConnected ? const Duration(seconds: 60) : const Duration(minutes: 5),
      () {
        _sseLiveUrl = null; // fuerza reapertura en _syncSse
        _syncSse();
      },
    );
  }

  void _stopSse() {
    _sseSub?.cancel();
    _sseSub = null;
    _sse?.stop();
    _sse = null;
    _sseRetry?.cancel();
    _sseRetry = null;
    _sseLiveUrl = null;
  }

  /// Reintento MANUAL (v17.8): el botón «Reintentar» nunca queda mudo —
  /// re-consulta la red AHORA y solo consulta las APIs si de verdad hay
  /// señal. Si la red volvió, la transición ya disparó el refresco solo.
  Future<void> retryNow() async {
    final c = _connectivity;
    if (c == null) return refreshNow(); // sin señal: ciclo clásico
    final wasOffline = _offlineNet;
    final online = await c.recheck();
    if (!online) {
      _offlineNet = true;
      notifyListeners(); // reconfirmado sin red: estado honesto al día
      return;
    }
    if (wasOffline) {
      // v61 (Goldfish): la transición de red solo dispara el refresco con
      // autoRefresh activo y el ciclo no pausado (_onNetChanged) — sin este
      // guard, el toque de «Reintentar» quedaba MUDO justo cuando más hace
      // falta (red recién vuelta con autoRefresh apagado).
      if (!_store.settings.autoRefresh || _autoPaused) return refreshNow();
      return; // la señal de transición ya refrescó
    }
    return refreshNow();
  }

  Future<void> refreshNow() async {
    if (_loading) return;
    if (_store.settings.offlineMode) {
      // Modo offline total: ninguna consulta a APIs. Lo visible sale del
      // libro local + tasas manuales (v17.2, decisión del dueño).
      return;
    }
    if (_offlineNet) {
      // SIN red (v17.8): no se finge una carga de 7 s que va a fallar.
      // La UI muestra el estado offline honesto; la reconexión dispara
      // el refresco sola (_onNetChanged).
      return;
    }
    _loading = true;
    _stale = false;
    notifyListeners();
    try {
      // v2.0: la cascada recibe TAMBIÉN el libro de snapshots — el último
      // respaldo (§5.2) para las fuentes que ni llegaron vivas ni
      // sobreviven del tablero anterior.
      final result = await fetchBoard(_store.board, _store.snapshots);
      _ingestBoard(result.board, result.changed);
      // UNIDAD 2 · syncLive: tras la ingesta, relleno del hueco reciente
      // (lastLocalDay+1..hoy) de las fuentes con serie remota cuyo libro
      // quedó ≥2 días atrás — SOLO claves que falten, sin notificaciones
      // (los avisos son del dato VIVO, no del histórico).
      unawaited(_fillRecentHistoryGaps());
    } catch (_) {
      // Sin red o fuente caída: la UI cae al tablero vivo + manuales,
      // y el banner de salud (rateStale) aparece cuando la última vista
      // OK envejece >15 min — NUNCA antes de haber visto el tablero.
      if (_store.board.isEmpty) _networkBlocked = true;
      _stale = true;
      // Reintento rápido SOLO si hay red (si la red se fue, la señal de
      // conectividad reposiciona el ciclo — no martillamos a ciegas).
      if (!_offlineNet) _scheduleNext(fast: true);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// UNIDAD 2 · syncLive: relleno del hueco reciente (una sola vez en vuelo
  /// — el timer y un resume pueden solaparse). Guard del propio
  /// [fillRecentGaps]: sin libro local no descarga; fuente al día no
  /// consulta; caída se reintenta en la próxima vuelta del ciclo.
  Future<void> _fillRecentHistoryGaps() async {
    if (_gapFillBusy) return;
    _gapFillBusy = true;
    try {
      final agregados = await gapFiller(_store.snapshots);
      if (agregados.isNotEmpty) _store.persistSnapshots();
    } finally {
      _gapFillBusy = false;
    }
  }

  /// Temporizador AUTO-reprogramado: lee el intervalo real de settings en
  /// cada ciclo (v17.2 «consultas esporádicas» configurables por el dueño).
  /// En fallo de red reintenta a los 60 s como máximo (no espera 30 min) y
  /// en éxito espera el intervalo elegido.
  void _scheduleNext({bool fast = false}) {
    _timer?.cancel();
    if (_autoPaused) return; // v23.3: pausado por stopAuto — no re-armar
    if (!_store.settings.autoRefresh || _store.settings.offlineMode) return;
    final mins = _store.settings.pollMinutes.clamp(1, 60);
    final delay = fast || mins == 1
        ? const Duration(seconds: 60)
        : Duration(minutes: mins);
    _timer = Timer(delay, () async {
      // v44 (Goldfish final H-1): el timer que disparó este callback ya
      // no vive — sin anularlo, `_timer == null` era SIEMPRE falso y el
      // ciclo normal moría tras el primer fetch (el rápido quedaba vivo
      // solo hasta su primer éxito).
      _timer = null;
      await refreshNow();
      // v23.3: si stopAuto() llegó mientras el fetch estaba en vuelo,
      // la cancelación de arriba fue no-op — este guard cierra la fuga.
      // v44 (Goldfish COD-6): si el fallo ya armó el reintento rápido de
      // 60 s, NO se pisa con el intervalo largo — el callback solo rearma
      // el ciclo normal cuando refreshNow no dejó temporizador vivo.
      if (!_disposed && !_autoPaused && _timer == null) _scheduleNext();
    });
  }

  void startAuto() {
    if (_store.settings.offlineMode) return;
    _autoPaused = false;
    _scheduleNext();
    _syncSse(); // SSE en vivo cuando hay URL configurada (17.7)
  }

  void stopAuto() {
    _autoPaused = true; // v23.3: nada re-arma hasta startAuto()
    _timer?.cancel();
    _idleTimer?.cancel();
    _stopSse(); // idle/background: ni poll ni stream gastan batería
  }

  /// App en background: 10 min sin tocar → pausa (§5 pipeline).
  void markIdle() {
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(minutes: 10), stopAuto);
  }

  void markActive() {
    _idleTimer?.cancel();
    startAuto();
  }

  @override
  void dispose() {
    _disposed = true;
    _store.removeListener(_onStoreChanged);
    _netSub?.cancel();
    _timer?.cancel();
    _idleTimer?.cancel();
    _stopSse();
    super.dispose();
  }
}
