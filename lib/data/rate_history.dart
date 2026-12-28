/// ─── Snapshots diarios de tasas (§4 rate-history.ts) ────────────────────────
/// Máx 180 días por fuente. appendSnapshots tras cada fetch OK (dedupe día:
/// la última gana), snapshotSeries(sourceId, days), mergeSeries (día gana
/// remoto), snapshotDepth (len bcv ?? parallel).
library;

import '../core/models.dart';
import 'provider_rules.dart'
    show isOfficialSource, kSnapshotEmergencyDays, referenceRateDay;

const int kMaxDays = 180;

/// Añade snapshots del board. Regla sin-duplicados (v17.2, pedido del dueño):
/// · mismo (fuente, día) con el MISMO valor → no se toca (nada nuevo);
/// · mismo (fuente, día) con valor distinto → última gana (un punto por día);
/// · (fuente, día) nuevo → se añade. Así el libro es una hoja de ruta
///   compacta: nunca hay dos filas idénticas para la misma fecha/fuente.
void appendSnapshots(
  List<SnapshotPoint> store,
  RateBoard board, {
  DateTime? now,
}) {
  now ??= DateTime.now();
  // Fase 2 · regla del finde (provider_rules.referenceRateDay): los
  // OFICIALES no publican sábado/domingo — su punto del finde se sella
  // bajo el VIERNES (la tasa del finde ES la del viernes), nunca como un
  // «dato del sábado» fabricado. Mercado/cripto publican los 7 días y
  // conservan su día real.
  final day = SnapshotPoint.dayKey(now);
  final dayOficial = SnapshotPoint.dayKey(referenceRateDay(now));
  for (final e in board.sources.entries) {
    // v61 (Goldfish): una copia de respaldo (isSnapshotFallback) NO es dato
    // del día — se escribía al libro y el calendario histórico marcaba el
    // día como «con tasa propia» y el sello del conversor mentía («dato del
    // sábado» siendo del viernes): el finde honesto de v59 quedaba roto.
    if (e.value.isSnapshotFallback) continue;
    final clave = isOfficialSource(e.key) ? dayOficial : day;
    final idx = store.indexWhere(
      (p) => p.sourceId == e.key && p.day == clave,
    );
    final point = SnapshotPoint(
      sourceId: e.key,
      day: clave,
      rate: e.value.rate,
    );
    if (idx >= 0) {
      if (store[idx].rate != point.rate) store[idx] = point; // última gana
    } else {
      store.add(point);
    }
  }
  _prune(store, now);
}

/// Poda a MAX_DAYS por fuente.
void _prune(List<SnapshotPoint> store, DateTime now) {
  final bySource = <String, List<SnapshotPoint>>{};
  for (final p in store) {
    (bySource[p.sourceId] ??= []).add(p);
  }
  final kept = <SnapshotPoint>[];
  for (final e in bySource.entries) {
    final days = e.value.toList()..sort((a, b) => a.day.compareTo(b.day));
    if (days.length > kMaxDays) {
      days.removeRange(0, days.length - kMaxDays);
    }
    kept.addAll(days);
  }
  store
    ..clear()
    ..addAll(kept);
}

/// Serie de una fuente a [days] días (asc por día). Recorta a los últimos
/// [days] días desde hoy: puntos con día < cutoff se descartan (§4).
List<SnapshotPoint> snapshotSeries(
  List<SnapshotPoint> store,
  String sourceId,
  int days,
) {
  final cutoff = SnapshotPoint.dayKey(
    DateTime.now().subtract(Duration(days: days)),
  );
  return store
      .where((p) => p.sourceId == sourceId && p.day.compareTo(cutoff) >= 0)
      .toList()
    ..sort((a, b) => a.day.compareTo(b.day))
    ..removeWhere((p) => p.day.isEmpty);
}

/// mergeSeries: si el mismo día existe en remoto y local, GANA REMOTO.
List<SnapshotPoint> mergeSeries(
  List<SnapshotPoint> remote,
  List<SnapshotPoint> local,
) {
  final byKey = <String, SnapshotPoint>{};
  for (final p in local) {
    byKey['${p.sourceId}|${p.day}'] = p;
  }
  for (final p in remote) {
    byKey['${p.sourceId}|${p.day}'] = p; // remoto gana
  }
  return byKey.values.toList()..sort((a, b) => a.day.compareTo(b.day));
}

/// Profundidad de historial disponible (len bcv ?? usdt, §4 · v50: la
/// segunda serie es la referencia USDT — la «Paralelo» se retiró).
int snapshotDepth(List<SnapshotPoint> store) {
  final bcv = store.where((p) => p.sourceId == 'ves-bcv').length;
  if (bcv > 0) return bcv;
  return store.where((p) => p.sourceId == 'usdt-ves').length;
}

/// Respaldo de EMERGENCIA (v2.0 · §5.2): la última tasa guardada de una
/// fuente en el libro local, como `RateEntry` sellada `stale_snapshot`
/// (proveedor 'hive:snapshots', origen del libro). Elegible hasta
/// [kSnapshotEmergencyDays] días (7); más viejo o sin puntos → null
/// (la app muestra «Sin datos disponibles» en vez de inventar cifras).
/// PURA (seam de tests — la usa board.dart al final de la cascada).
RateEntry? snapshotEntryFor(
  List<SnapshotPoint> store,
  String sourceId, {
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  SnapshotPoint? last;
  for (final p in store) {
    if (p.sourceId != sourceId || p.rate <= 0 || !p.rate.isFinite) continue;
    if (last == null || p.day.compareTo(last.day) > 0) last = p;
  }
  if (last == null) return null;
  final at = DateTime.tryParse('${last.day}T12:00:00');
  if (at == null) return null;
  if (t.difference(at).inDays >= kSnapshotEmergencyDays) return null;
  return RateEntry(
    rate: last.rate,
    updatedAt: at,
    tierUsed: 0,
    status: 'stale_snapshot',
    provider: 'hive:snapshots',
    origin: 'snapshot:valorave.snapshots',
    isSnapshotFallback: true,
    notice: 'último valor guardado (${last.day})',
  );
}
