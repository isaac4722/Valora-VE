/// ─── Sincronización del histórico (UNIDAD 2 · doble ritmo) ──────────────────
/// (1) syncLive RÁPIDO: tras cada ingesta del tablero, si una fuente con
/// serie remota quedó atrás (lastLocalDay < hoy-1), consulta SOLO ese hueco
/// reciente (lastLocalDay+1..hoy) e inserta únicamente claves que falten.
/// (2) syncHistoryBackfill MASIVO: semanal por WorkManager (respetando
/// lastBackfillAt persistido en Hive) + botón manual de Ajustes; recorre
/// todas las fuentes con serie remota hasta 365 días (los topes por
/// proveedor los respeta cada serie: AwesomeAPI ≤180, datos.gov ≤120),
/// inserta SOLO claves que falten y poda la ventana.
/// Los avisos/notificaciones son del dato VIVO del tablero — el histórico
/// NUNCA dispara alertas. Las fuentes SIN histórico remoto (Binance P2P,
/// CoinGecko, CalculaYa, promedios, manuales) se saltan siempre.
library;

import '../core/models.dart';
import 'history_api.dart' show HistPoint, seriesForSource;
import 'rate_history.dart'
    show addMissingDays, kMaxDays, lastLocalDay, pruneSnapshots;
import 'store.dart' show AppStore;

/// Fuentes con serie remota consultable (las 7 del switch de
/// [seriesForSource]). Toda otra fuente NO tiene histórico remoto: su
/// verdad es el libro local de snapshots — se salta SIEMPRE.
const List<String> kRemoteHistorySources = <String>[
  'ves-bcv', // DolarAPI · oficial VE (USD)
  'eur-ves-oficial', // DolarAPI · oficial VE (EUR)
  'cop-trm', // datos.gov.co · TRM
  'cop-market', // Frankfurter (BCE) / AwesomeAPI · COP mercado
  'brl-br', // Frankfurter (BCE) / AwesomeAPI · BRL
  'mxn-banxico', // Frankfurter (BCE) / AwesomeAPI · MXN
  'eur-usd', // Frankfurter (BCE) / AwesomeAPI · EUR
];

/// Convierte la serie remota de una fuente en puntos del libro.
List<SnapshotPoint> _asPoints(String sourceId, List<HistPoint> serie) => [
  for (final h in serie)
    SnapshotPoint(sourceId: sourceId, day: h.date, rate: h.rate),
];

/// syncLive · relleno del hueco reciente: por cada fuente con serie remota
/// cuyo libro quedó atrás (lastLocalDay < ayer), consulta SOLO ese hueco —
/// la serie de los últimos (hueco+1) días, que cubre lastLocalDay+1..hoy —
/// e inserta únicamente claves que falten. Sin libro local NO descarga (el
/// histórico completo es del backfill masivo o del calendario del
/// Conversor). Fuente caída → se salta (el ciclo la reintenta). Devuelve
/// fuente → días añadidos.
Future<Map<String, int>> fillRecentGaps(
  List<SnapshotPoint> store, {
  DateTime? now,
}) async {
  final t = now ?? DateTime.now();
  final ayer = SnapshotPoint.dayKey(t.subtract(const Duration(days: 1)));
  final out = <String, int>{};
  for (final id in kRemoteHistorySources) {
    final last = lastLocalDay(store, id);
    if (last == null) continue; // sin libro local: es del masivo
    if (last.compareTo(ayer) >= 0) continue; // al día (hoy o ayer)
    // Hueco inclusivo lastLocalDay..hoy en días de calendario: la serie
    // remota se pide por `days` y trae los últimos N publicados (los
    // oficiales solo hábiles — el finde no se fabrica, referenceRateDay
    // queda a cargo de cada proveedor con sus fechas reales).
    final gap =
        t.difference(DateTime.parse('${last}T00:00:00')).inDays + 1;
    try {
      final serie = await seriesForSource(id, gap);
      final agregados = addMissingDays(store, _asPoints(id, serie.points));
      if (agregados.isNotEmpty) out[id] = agregados.length;
    } catch (_) {
      // Fuente caída o red cortada: el ciclo lo reintenta en la próxima
      // vuelta — el hueco no se pierde, el backfill semanal lo cierra.
    }
  }
  if (out.isNotEmpty) pruneSnapshots(store, now: t);
  return out;
}

/// Backfill MASIVO: recorre TODAS las fuentes con serie remota hasta
/// [kMaxDays] (365) — cada serie respeta su propio tope de proveedor —
/// inserta SOLO claves que falten (sin duplicar ni sobreescribir; la clave
/// existente manda) y poda la ventana de 365. Fuente caída → se salta (el
/// cron semanal lo reintenta). Devuelve fuente → días añadidos.
Future<Map<String, int>> backfillHistory(
  List<SnapshotPoint> store, {
  DateTime? now,
}) async {
  final out = <String, int>{};
  for (final id in kRemoteHistorySources) {
    try {
      final serie = await seriesForSource(id, kMaxDays);
      final agregados = addMissingDays(store, _asPoints(id, serie.points));
      if (agregados.isNotEmpty) out[id] = agregados.length;
    } catch (_) {
      // Fuente caída: el resto del recorrido sigue igual.
    }
  }
  pruneSnapshots(store, now: now);
  return out;
}

/// ¿Corre el cron semanal? Puro: sin metadata (nunca corrió) o si desde la
/// última corrida pasaron ≥7 días. [lastBackfillAtIso] es el valor tal como
/// vive en Hive ('meta|lastBackfillAt', ISO 8601).
bool shouldRunWeeklyBackfill(String? lastBackfillAtIso, DateTime now) {
  final last =
      lastBackfillAtIso == null ? null : DateTime.tryParse(lastBackfillAtIso);
  if (last == null) return true;
  return now.difference(last).inDays >= 7;
}

/// Backfill masivo sobre el [store] (lo usan el cron del worker y el botón
/// manual de Ajustes): inserta solo claves que falten hasta 365 días, poda
/// la ventana, persiste el libro y sella lastBackfillAt en Hive. Respeta el
/// modo offline ELEGIDO (cero consultas). SIN notificaciones — el histórico
/// nunca dispara avisos. Devuelve fuente → días añadidos.
Future<Map<String, int>> completeHistoryBackfill(
  AppStore store, {
  DateTime? now,
}) async {
  if (store.settings.offlineMode) return const <String, int>{};
  final t = now ?? DateTime.now();
  final agregados = await backfillHistory(store.snapshots, now: t);
  store.persistSnapshots();
  await store.setLastBackfillAt(t);
  return agregados;
}
