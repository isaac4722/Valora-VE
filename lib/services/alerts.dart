/// ─── AlertEngine · picos, metas, brecha, cambio diario (§7) ─────────────────
/// Reglas del web: spikes con cooldown 30 min/fuente y umbral
/// max(setting, 0.5 %); metas del Dólar BCV con histéresis (avisa 1 vez al
/// cruzar ≥target, rearma al bajar); brecha del mercado (USDT) vs el Dólar
/// BCV > umbral; cambio diario >5 %; recordatorio diario. Umbrales en
/// prefs (valorave.alert-thresholds) y disparadas en valorave.alert-fired
/// (~60 s dedupe). v50: la meta «Paralelo» se retiró con su fuente.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics.dart' as an;
import '../core/currencies.dart';
import '../core/fmt.dart';
import '../core/models.dart';
import '../data/store.dart';
import 'notifications.dart';

/// Callback opcional para escribir cada aviso al centro de notificaciones
/// del store (AppStore.pushNotification). Se inyecta como función desde
/// app_state para no crear imports cíclicos y para que los caminos sin
/// store (workmanager en background) sigan funcionando igual que antes.
typedef AlertPersist = void Function(NotifKind kind, String title, String body);

/// v2.0 (§9 fila alerts): picos y metas solo evalúan tasas VIVAS y
/// verificadas — un snapshot reutilizado (isSnapshotFallback) o un dato que
/// falló la verificación de rango/salto jamás dispara falsas alarmas.
bool _liveVerified(RateEntry? e) =>
    e != null && !e.isSnapshotFallback && (e.verification?.valid ?? true);

class AlertEngine {
  AlertEngine(this._prefs) {
    _loadFired();
  }

  final SharedPreferences _prefs;
  final Map<String, DateTime> _fired = {};

  /// Avisos del sistema en vuelo (los `show()` lanzados por _notify).
  /// En el camino in-app nadie los espera (comportamiento original intacto);
  /// en 2º plano (workmanager) el worker DEBE esperarlos con drain() antes
  /// de retornar: si retorna antes, el engine muere y la notificación nunca
  /// sale — el síntoma «solo avisa cuando abro la app» (fix TASK-32).
  final List<Future<void>> _pending = [];

  static const _kFired = 'valorave.alert-fired';
  static const _kThresholds = 'valorave.alert-thresholds';

  // Recordatorio diario (prefs, no modelo — patrón del onboarding retirado en v55).
  static const _kReminderEnabled = 'valorave.reminder.enabled';
  static const _kReminderHour = 'valorave.reminder.hour';

  bool get reminderEnabled => _prefs.getBool(_kReminderEnabled) ?? false;
  int get reminderHour => _prefs.getInt(_kReminderHour) ?? 9;

  void setReminderEnabled(bool v) => _prefs.setBool(_kReminderEnabled, v);
  void setReminderHour(int h) => _prefs.setInt(_kReminderHour, h);

  /// Dispara el recordatorio diario: se llama desde evaluate() (app abierta,
  /// evaluado en cada ciclo del tablero) y desde la tarea horaria de
  /// workmanager (app cerrada — precisión ±1 h, honesta para un aviso de
  /// rutina). El claim por día evita duplicados entre ambos caminos.
  void reminderCheck(
    NotificationsService notifs, {
    DateTime? now,
    AlertPersist? persist,
  }) {
    if (!reminderEnabled) return;
    final t = now ?? DateTime.now();
    if (t.hour != reminderHour) return;
    if (!_claim('reminder.${SnapshotPoint.dayKey(t)}')) return;
    _notify(
      notifs,
      kind: NotifKind.reminder,
      channelId: 'reminders',
      title: '¿Ya registraste los precios de hoy?',
      body:
          'Un minuto en Productos mantiene tu libro al día '
          '(y tus metas de precio útiles).',
      persist: persist,
    );
  }

  double get gapThreshold => _prefs.getDouble('$_kThresholds.gap') ?? 15;
  double get dailyThreshold => _prefs.getDouble('$_kThresholds.daily') ?? 5;

  /// Umbral de subida de precio por PRODUCTO (v17.5): % mínimo de alza
  /// vs el último registro anterior para avisar. Default 10 %.
  double get productRiseThreshold =>
      _prefs.getDouble('$_kThresholds.product') ?? 10;

  void setThreshold(String key, double value) =>
      _prefs.setDouble('$_kThresholds.$key', value);

  void _loadFired() {
    final raw = _prefs.getStringList(_kFired) ?? const [];
    for (final item in raw) {
      final parts = item.split('|');
      if (parts.length == 2) {
        final at = DateTime.tryParse(parts[1]);
        if (at != null) _fired[parts[0]] = at;
      }
    }
  }

  void _saveFired() {
    _prefs.setStringList(
      _kFired,
      _fired.entries
          .map((e) => '${e.key}|${e.value.toIso8601String()}')
          .toList(),
    );
  }

  /// Dedupe ~60 s por clave (antiduplicado del web §7).
  bool _claim(String key) {
    final now = DateTime.now();
    final last = _fired[key];
    if (last != null && now.difference(last).inSeconds < 60) return false;
    _fired[key] = now;
    // Poda: disparadas de más de 1 día.
    _fired.removeWhere((_, at) => now.difference(at).inMinutes > 1440);
    _saveFired();
    return true;
  }

  final Map<String, DateTime> _spikeCooldown = {};
  final Map<String, double> _baseline = {}; // fuente → última tasa vista

  /// Evaluación tras cada board (spikes solo con fuentes cambiadas).
  /// [persist] (opcional) escribe cada aviso también en el centro de
  /// notificaciones del store — mapeo 1:1 de kinds del §7: pico→spike,
  /// meta→target, brecha→gap, daily→daily, recordatorio→reminder.
  void evaluate({
    required AppStore store,
    required List<String> changed,
    required NotificationsService notifs,
    AlertPersist? persist,
  }) {
    final s = store.settings;
    final ctx = store.contextOf();
    final now = DateTime.now();

    // ── Picos (spikes) ──
    if (s.spikeAlerts) {
      final threshold = s.spikeThreshold < 0.5 ? 0.5 : s.spikeThreshold;
      for (final id in s.spikeWatch) {
        // v2.0: solo tasas vivas y verificadas (snapshot jamás dispara).
        final entry = store.board.sources[id];
        if (!_liveVerified(entry)) continue;
        final rate = entry!.rate;
        final base = _baseline[id] ?? rate;
        _baseline[id] = rate;
        if (base <= 0) continue;
        final pct = (rate / base - 1) * 100;
        if (pct.abs() < threshold) continue;
        final lastSpike = _spikeCooldown[id];
        if (lastSpike != null && now.difference(lastSpike).inMinutes < 30) {
          continue;
        }
        _spikeCooldown[id] = now;
        if (!_claim('spike.$id')) continue;
        final label = RateSource.of(id)?.label ?? id;
        _notify(
          notifs,
          kind: NotifKind.spike,
          channelId: 'rate_alerts',
          title: 'Pico en $label',
          body:
              'La tasa de $label se movió ${fmtPct(pct)} '
              '(de ${fmtRate(base)} a ${fmtRate(rate)}).',
          persist: persist,
        );
      }
    } else {
      // La baseline SIEMPRE avanza (§7) — pero solo con datos vivos.
      for (final id in s.spikeWatch) {
        final entry = store.board.sources[id];
        if (_liveVerified(entry)) _baseline[id] = entry!.rate;
      }
    }

    // ── Metas de tasa (histéresis) ──
    _targetRate(
      notifs,
      'bcv',
      'ves-bcv',
      s.targetBcv,
      store,
      // v50 (rebranding): el nombre completo — «Dólar BCV», nunca solo BCV.
      'Dólar BCV',
      persist,
    );

    // ── Brecha del mercado (USDT) vs el Dólar BCV — v50: la referencia de
    // mercado del bolívar es la P2P USDT (la tasa «Paralelo» se retiró).
    // v2.0: solo con ambos lados vivos y verificados. ──
    final gap = (_liveVerified(store.board.sources['ves-bcv']) &&
            _liveVerified(store.board.sources['usdt-ves']))
        ? ctx.gapPct()
        : null;
    if (gap != null && gap.abs() >= gapThreshold) {
      if (_claim('gap')) {
        _notify(
          notifs,
          kind: NotifKind.gap,
          channelId: 'rate_alerts',
          title: 'Brecha Dólar BCV ↔ USDT',
          body:
              'La referencia del mercado (USDT) está en ${fmtPct(gap)} '
              'sobre el Dólar BCV (umbral '
              '${fmtNum(gapThreshold, decimals: 0)} %).',
          persist: persist,
        );
      }
    }

    // ── Cambio del día (BCV vs snapshot de ayer) ──
    final today = SnapshotPoint.dayKey(now);
    final yesterday = SnapshotPoint.dayKey(
      now.subtract(const Duration(days: 1)),
    );
    final t = store.snapshots.where((p) => p.sourceId == 'ves-bcv').toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    final todayP = t.where((p) => p.day == today).firstOrNull;
    final yestP = t.where((p) => p.day == yesterday).firstOrNull;
    // v2.0: el punto de HOY solo es confiable si el BCV llegó vivo este
    // ciclo (un tablero servido por snapshot no dispara el cambio del día).
    if (_liveVerified(store.board.sources['ves-bcv']) &&
        todayP != null &&
        yestP != null &&
        yestP.rate > 0) {
      final pct = (todayP.rate / yestP.rate - 1) * 100;
      if (pct.abs() >= dailyThreshold && _claim('daily.$today')) {
        _notify(
          notifs,
          kind: NotifKind.daily,
          channelId: 'rate_alerts',
          title: 'Cambio del día en el Dólar BCV',
          body: 'La tasa oficial se movió ${fmtPct(pct)} hoy.',
          persist: persist,
        );
      }
    }

    // ── Recordatorio diario (app abierta) ──
    reminderCheck(notifs, now: now, persist: persist);
  }

  /// Subida de precio por producto (v17.5 · hueco real del consultor:
  /// «alertas de subida de precio»). Se llama tras registrar un precio
  /// nuevo (ficha de producto o checkout con producto vinculado): si el
  /// precio USD sube ≥ [productRiseThreshold] % vs el registro anterior,
  /// avisa por canal del sistema + centro de notificaciones. Dedupe por
  /// producto+day (claim 60 s del engine) para no molestar dos veces.
  void checkProductRise({
    required NotificationsService notifs,
    AlertPersist? persist,
    required String productId,
    required String productName,
    required double oldPrice,
    required double newPrice,
    String? storeName,
  }) {
    if (oldPrice <= 0 || newPrice <= 0) return;
    final pct = (newPrice / oldPrice - 1) * 100;
    if (pct < productRiseThreshold) return;
    if (!_claim(
      'product-rise.$productId.${SnapshotPoint.dayKey(DateTime.now())}',
    )) {
      return;
    }
    final donde = (storeName == null || storeName.isEmpty)
        ? ''
        : ' en $storeName';
    _notify(
      notifs,
      kind: NotifKind.threshold,
      channelId: 'rate_alerts',
      title: 'Subió $productName',
      body:
          'Nuevo precio ${fmtUSD(newPrice)}$donde · '
          '${fmtPct(pct)} vs el anterior (${fmtUSD(oldPrice)}).',
      persist: persist,
    );
  }

  /// Metas de precio por PRODUCTO en 2º plano (§9.4/§12.2 price_targets):
  /// recorre los productos con meta; si el último precio quedó por debajo
  /// (target×(1−EPS)) y el cruce es FRESCO (metSince de HOY — lo estampa
  /// addRecord v13.2 — o null, meta recién fijada sobre precios viejos),
  /// avisa por el canal `price_targets` una vez al día (claim). Si volvió
  /// a subir, rearma (metSince a null). Se llama al registrar un precio
  /// (in-app) y desde la tarea horaria de workmanager (app cerrada).
  void checkProductTargets({
    required AppStore store,
    required NotificationsService notifs,
    AlertPersist? persist,
  }) {
    final today = SnapshotPoint.dayKey(DateTime.now());
    for (final p in store.products) {
      final t = p.targetPrice;
      if (t == null || t <= 0) continue;
      final last = p.latestRecord;
      if (last == null || last.price <= 0) continue;
      final met = last.price <= t * (1 - an.kTargetEps);
      if (met) {
        final fresh =
            p.metSince == null || SnapshotPoint.dayKey(p.metSince!) == today;
        if (fresh && _claim('price-target.${p.id}.$today')) {
          _notify(
            notifs,
            kind: NotifKind.threshold,
            channelId: 'price_targets',
            title: '¡${p.name} bajo tu meta!',
            body:
                'Último precio ${fmtUSD(last.price)} · meta ${fmtUSD(t)}. '
                'Momento de comprar si lo tenías vigilado.',
            persist: persist,
          );
        }
        // addRecord ya estampa metSince al registrar; aquí solo cubre el
        // caso «meta fijada sobre precios ya existentes» (setTarget limpia).
        if (p.metSince == null) store.setMetSince(p.id, DateTime.now());
      } else if (p.metSince != null) {
        // Volvió a subir por encima de la meta: rearma el aviso.
        store.clearMetSince(p.id);
      }
    }
  }

  /// Histéresis de metas: avisa una vez al cruzar, rearma al bajar.
  /// v2.0: solo evalúa tasas vivas y verificadas (§9).
  void _targetRate(
    NotificationsService notifs,
    String key,
    String sourceId,
    double? target,
    AppStore store,
    String label, [
    AlertPersist? persist,
  ]) {
    if (target == null || target <= 0) return;
    final entry = store.board.sources[sourceId];
    if (!_liveVerified(entry)) return;
    final rate = entry!.rate;
    if (rate <= 0) return;
    final armed = _prefs.getBool('valorave.target-armed.$key') ?? true;
    if (rate >= target) {
      if (armed && _claim('target.$key')) {
        _prefs.setBool(
          'valorave.target-armed.$key',
          false,
        ); // dispara y desarma
        _notify(
          notifs,
          kind: NotifKind.target,
          channelId: 'rate_alerts',
          title: '$label alcanzó tu meta',
          body:
              'La tasa de $label llegó a ${fmtRate(rate)} '
              '(meta ${fmtRate(target)}).',
          persist: persist,
        );
      }
    } else {
      // Bajó de la meta: rearma para el próximo cruce.
      if (!armed) _prefs.setBool('valorave.target-armed.$key', true);
    }
  }

  /// Emite el aviso por el canal del sistema SIEMPRE, y además lo escribe
  /// al centro de notificaciones del store cuando hay callback [persist]
  /// (mismo kind/title/body — ver contrato AlertPersist).
  void _notify(
    NotificationsService notifs, {
    required NotifKind kind,
    required String channelId,
    required String title,
    required String body,
    AlertPersist? persist,
  }) {
    final job = notifs.show(
      channelId: channelId,
      title: title,
      body: body,
      tag: 'valorave-$kind',
    );
    _pending.add(job);
    // v57 (Goldfish): autolimpieza al completarse — en la app viva nadie
    // llama drain() y el acumulador crecía monótonamente con futuros ya
    // completados (singleton de sesión). El drain del worker sigue intacto
    // (copia la lista antes de limpiar).
    job.whenComplete(() => _pending.remove(job));
    persist?.call(kind, title, body);
    debugPrint('[alertas] $title · $body');
  }

  /// Espera los avisos del sistema en vuelo y vacía la cola. Idempotente:
  /// drenar con la cola vacía completa al instante. `show()` nunca lanza
  /// (se protege adentro), así que el drain no puede romper el worker.
  Future<void> drain() async {
    final jobs = List<Future<void>>.of(_pending);
    _pending.clear();
    for (final job in jobs) {
      try {
        await job;
      } catch (_) {
        // El worker sigue: un aviso fallido no tumba la tarea horaria.
      }
    }
  }
}
