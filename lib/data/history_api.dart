/// ─── Histórico remoto de tasas (capa de DATOS, con dio) ────────────────────
/// Jerarquía por CAPAS igual que el tablero (v2.0 §7): la capa oficial
/// (BCE vía Frankfurter para BRL/MXN/EUR · datos.gov.co para la TRM)
/// consulta PRIMERO; AwesomeAPI (Capa 2, máx 180 días) respalda; VE/EUR-VES
/// solo existen en DolarAPI histórico (Capa 3). Caché en memoria de 10 min
/// por endpoint (como la web). Si todo falla, la UI cae a los snapshots
/// locales (RateHistory) — el gráfico nunca queda vacío, solo degradado.
library;

import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../core/models.dart' show SnapshotPoint;
import '../core/version.dart' show kValoraUserAgent;
import 'provider_rules.dart'
    show isOfficialSource, providerTimeout, referenceRateDay;
import 'rate_history.dart' show kMaxDays;

// (independiente del store: solo dio)

final Dio _dio = Dio(
  BaseOptions(
    // Fase 2 (núcleo de tasas): mismo UA único del tablero (antes viajaba
    // con «ValoraVE/17» cuando el tablero ya iba por /18) y los timeouts
    // de las REGLAS declarativas por endpoint (antes 9 s fijos).
    connectTimeout: const Duration(seconds: 7),
    receiveTimeout: const Duration(seconds: 7),
    headers: {'Accept': 'application/json', 'User-Agent': kValoraUserAgent},
    validateStatus: (s) => s != null && s < 500,
  ),
);

/// Seam de tests (contrato AGENTS.md §5: los fakes viven en test/, detrás
/// de seams — patrón InstaladorApk(dio:)): expone el transporte real del
/// histórico para que los tests sustituyan el adaptador y prueben la
/// cancelación del timeout (E5) sin red. La app nunca lo toca.
@visibleForTesting
Dio get historyDio => _dio;

Future<dynamic> _fetch(
  Uri uri, {
  Duration timeout = const Duration(seconds: 7),
}) async {
  // E5 (patrón board.dart · v23.3 P2-1 / v72 GF-A13): al vencer el
  // timeout se CANCELA la petición subyacente (CancelToken) — antes el
  // `.timeout` pelado la dejaba viva en segundo plano y la consulta de 180
  // días seguía corriendo tras la degradación a «sin dato».
  final ct = CancelToken();
  try {
    final res = await _dio
        .getUri<dynamic>(uri, cancelToken: ct)
        .timeout(
          timeout,
          onTimeout: () {
            ct.cancel('timeout');
            throw Exception('timeout ${uri.host}');
          },
        );
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return res.data;
  } on DioException {
    if (ct.isCancelled) throw Exception('timeout ${uri.host}');
    rethrow;
  }
}

bool _ok(num? r) => r != null && r.isFinite && r > 0;
bool _isIsoDate(String s) => RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s);

/// Punto de serie histórica (fecha ISO día + tasa).
class HistPoint {
  final String date; // YYYY-MM-DD
  final double rate;
  const HistPoint({required this.date, required this.rate});
}

class HistoryResult {
  final List<HistPoint> points;
  final String provider;
  const HistoryResult(this.points, this.provider);
}

/// Caché en memoria (10 min) por endpoint — el array crudo sirve a todas
/// las consultas de histórico (Conversor con fecha) sin repetir red.
final _cache = <String, (DateTime, HistoryResult)>{};

HistoryResult? _cached(String key) {
  final hit = _cache[key];
  if (hit == null) return null;
  if (DateTime.now().difference(hit.$1) > const Duration(minutes: 10)) {
    return null;
  }
  return hit.$2;
}

void _store(String key, HistoryResult r) => _cache[key] = (DateTime.now(), r);

/// Seam de tests (UNIDAD 2): vacía la caché en memoria — los tests del
/// histórico re-fakean el transporte por prueba y la caché de 10 min
/// envenenaría la siguiente.
@visibleForTesting
void clearHistoryCache() => _cache.clear();

// ─── UNIDAD 3 · consulta PUNTUAL por fecha (> 365 días) ─────────────────────
// Caché LRU aparte y acotada (máx 30 fechas puntuales por fuente|fecha):
// VIVE SEPARADA del libro de snapshots — la poda de la ventana de 365 días
// NUNCA la toca (los puntos puntuales no entran al libro).

/// Máx fechas puntuales en la LRU de la consulta por fecha.
const _kPointCacheMax = 30;

final LinkedHashMap<String, HistPoint> _pointCache = LinkedHashMap();

HistPoint? _pointCacheGet(String key) {
  final hit = _pointCache.remove(key);
  if (hit != null) _pointCache[key] = hit; // LRU: el uso re-vive la clave
  return hit;
}

void _pointCachePut(String key, HistPoint p) {
  _pointCache
    ..remove(key)
    ..[key] = p;
  while (_pointCache.length > _kPointCacheMax) {
    _pointCache.remove(_pointCache.keys.first); // desaloja la más vieja
  }
}

/// Seam de tests (UNIDAD 3): vacía la LRU puntual entre pruebas.
@visibleForTesting
void clearPointCache() => _pointCache.clear();

/// ¿La fecha cayó ANTES de la ventana local (365 días)? La consulta de esa
/// fecha no puede salir del libro (podado) ni de la serie de los últimos
/// días: es puntual o es «sin dato».
bool _isBeyondWindow(String date) {
  final cutoff = SnapshotPoint.dayKey(
    DateTime.now().subtract(const Duration(days: kMaxDays)),
  );
  return date.compareTo(cutoff) < 0;
}

/// La fecha [back] días atrás (o null si no se puede parsear).
String? _dayMinus(String date, int back) {
  final d = DateTime.tryParse('${date}T00:00:00');
  if (d == null) return null;
  return SnapshotPoint.dayKey(d.subtract(Duration(days: back)));
}

/// Consulta PUNTUAL de una fecha (UNIDAD 3): SOLO esa fecha — o una
/// ventana MÍNIMA de hasta 5 días hacia atrás por finde/feriado (los pares
/// del BCE publican hábiles; los oficiales ya llegan sellados a su día de
/// referencia por [_referenceDay] en [rateOn]) — en los proveedores con
/// endpoint de fecha:
/// · Frankfurter (BCE): `GET /v1/{yyyy-MM-dd}?base=USD&symbols=PAR` para
///   brl-br · mxn-banxico · eur-usd.
/// · Superfinanciera (datos.gov.co · TRM): vigencia [vigenciadesde,
///   vigenciahasta] que CUBRE el día pedido (la del viernes cubre el finde).
/// Todo lo demás (DolarAPI histórico, AwesomeAPI — también COP mercado —,
/// Binance P2P, CoinGecko, CalculaYa) NO tiene soporte puntual → null
/// honesto: la pantalla dice «sin dato», no inventa. El resultado entra a
/// la LRU puntual (máx 30) — nunca al libro de 365.
Future<HistPoint?> _pointQuery(String sourceId, String date) async {
  final key = '$sourceId|$date';
  final cached = _pointCacheGet(key);
  if (cached != null) return cached;
  final HistPoint? p = switch (sourceId) {
    'brl-br' => await _frankfurterPoint('BRL', date),
    'mxn-banxico' => await _frankfurterPoint('MXN', date),
    'eur-usd' => await _frankfurterPoint('EUR', date),
    'cop-trm' => await _trmPoint(date),
    _ => null, // sin soporte puntual — «sin dato» honesto
  };
  if (p != null) _pointCachePut(key, p);
  return p;
}

/// Punto del BCE por fecha (Frankfurter): ventana mínima de hasta 5 días
/// atrás — el BCE no publica finde/feriado y la tasa se sella con SU
/// fecha real (la del día hábil), nunca como «dato del sábado».
Future<HistPoint?> _frankfurterPoint(String pair, String date) async {
  for (var back = 0; back <= 5; back++) {
    final d = _dayMinus(date, back);
    if (d == null) break;
    try {
      final data = await _fetch(
        Uri.parse('https://api.frankfurter.dev/v1/$d?base=USD&symbols=$pair'),
        timeout: providerTimeout('frankfurter.dev'),
      );
      if (data is! Map) continue;
      final rates = data['rates'];
      final raw = rates is Map ? rates[pair] : null;
      final rate = raw is num
          ? raw.toDouble()
          : double.tryParse('${raw ?? ''}');
      final fecha = '${data['date'] ?? ''}';
      if (_ok(rate) && _isIsoDate(fecha)) {
        return HistPoint(date: fecha, rate: rate!);
      }
    } catch (_) {
      // Ese día no contestó (o no existe): sigue la ventana mínima atrás.
    }
  }
  return null;
}

/// TRM de la Superfinanciera por fecha (datos.gov.co): la vigencia de la
/// TRM CUBRE el día pedido — la del viernes cubre el finde (mismo criterio
/// del día de referencia para oficiales). El punto se sella con el día de
/// vigencia real, no con el pedido.
Future<HistPoint?> _trmPoint(String date) async {
  final t = '${date}T00:00:00.000';
  final data = await _fetch(
    Uri.https('www.datos.gov.co', '/resource/32sa-8pi3.json', {
      '\$where': "vigenciadesde<='$t' AND vigenciahasta>='$t'",
      '\$limit': '1',
    }),
    timeout: providerTimeout('datos.gov.co'),
  );
  if (data is! List || data.isEmpty) return null;
  final row = data.first;
  if (row is! Map) return null;
  final rate = num.tryParse('${row['valor']}');
  final vigente = '${row['vigenciadesde'] ?? ''}';
  if (!_ok(rate) || vigente.length < 10) return null;
  return HistPoint(date: vigente.substring(0, 10), rate: rate!.toDouble());
}

/// Venezuela: USD oficial o EUR oficial (v50: las series «paralelo» se
/// retiraron junto a sus fuentes — nadie las pide ya; C5 (Fase 4): el
/// parámetro `paralelo:` también se retira — SIEMPRE se filtra por la
/// fuente «oficial» del endpoint de DolarAPI).
Future<HistoryResult> veHistory({
  required bool eur,
  int days = 90,
}) async {
  final kind = eur ? 'euros' : 'dolares';
  final key = 've-$kind-of-$days';
  final cached = _cached(key);
  if (cached != null) return cached;
  final rows = await _fetch(
    Uri.parse('https://ve.dolarapi.com/v1/historicos/$kind'),
    timeout: providerTimeout('dolarapi.com'),
  );
  if (rows is! List) throw Exception('formato inesperado');
  const fuente = 'oficial';
  final points = <HistPoint>[];
  for (final row in rows.whereType<Map>()) {
    final f = '${row['fuente'] ?? ''}';
    final fecha = '${row['fecha'] ?? ''}';
    if (f != fuente || !_isIsoDate(fecha)) continue;
    // v46 (COD-A2): parseo tolerante — un 'promedio' como String ya no
    // aborta la serie entera (el punto mal tipado simplemente no entra).
    final rawRate = row['promedio'];
    final rate =
        (rawRate is num
                ? rawRate.toDouble()
                : (num.tryParse('${rawRate ?? ''}') ?? 0))
            .toDouble();
    if (_ok(rate)) points.add(HistPoint(date: fecha, rate: rate));
  }
  if (points.isEmpty) throw Exception('serie vacía');
  final res = HistoryResult(
    points.sublist(points.length > days ? points.length - days : 0),
    've.dolarapi.com',
  );
  _store(key, res);
  return res;
}

/// Colombia: TRM diaria (datos.gov.co · Socrata, público y sin clave).
Future<HistoryResult> copHistory(int days) async {
  final key = 'cop-$days';
  final cached = _cached(key);
  if (cached != null) return cached;
  final limit = days + 2 < 120 ? days + 2 : 120;
  final data = await _fetch(
    Uri.parse(
      'https://www.datos.gov.co/resource/32sa-8pi3.json?\$limit=$limit&\$order=vigenciadesde%20DESC',
    ),
    timeout: providerTimeout('datos.gov.co'),
  );
  if (data is! List) throw Exception('sin datos');
  final points = <HistPoint>[];
  for (final row in data.whereType<Map>()) {
    final rate = num.tryParse('${row['valor']}');
    final fecha = '${row['vigenciadesde'] ?? ''}';
    if (!_ok(rate) || fecha.length < 10) continue;
    points.add(HistPoint(date: fecha.substring(0, 10), rate: rate!.toDouble()));
  }
  if (points.isEmpty) throw Exception('TRM sin puntos');
  final res = HistoryResult(points.reversed.toList(), 'datos.gov.co · TRM');
  _store(key, res);
  return res;
}

/// BRL/MXN/EUR (v2.0 §7): Capa 1 BCE vía Frankfurter (margen de días +12
/// para fines de semana) → Capa 2 AwesomeAPI (máx 180 días). COP no existe
/// en el BCE: solo AwesomeAPI (y de ahí a los snapshots locales).
Future<HistoryResult> dailyHistory(String pair, int days) async {
  final key = 'daily-$pair-$days';
  final cached = _cached(key);
  if (cached != null) return cached;
  // 1) Capa 1 · Frankfurter (BCE — referencia oficial del banco central
  //    europeo; el margen de +12 días cubre fines de semana y feriados).
  final start = DateTime.now()
      .subtract(Duration(days: days + 12))
      .toIso8601String()
      .substring(0, 10);
  try {
    final data = await _fetch(
      Uri.parse('https://api.frankfurter.dev/v1/$start..?base=USD&symbols=$pair'),
      timeout: providerTimeout('frankfurter.dev'),
    );
    final byDate = data is Map ? data['rates'] : null;
    if (byDate is Map) {
      final points = <HistPoint>[];
      byDate.forEach((date, rates) {
        // v46 (COD-2): parseo tolerante — el par de Frankfurter ya no aborta
        // la serie entera si un día llega mal tipado (el punto no entra).
        final raw = rates is Map ? rates[pair] : null;
        final rate = raw is num ? raw.toDouble() : double.tryParse('${raw ?? ''}');
        if (_isIsoDate('$date') && _ok(rate)) {
          points.add(HistPoint(date: '$date', rate: rate!.toDouble()));
        }
      });
      if (points.isNotEmpty) {
        points.sort((a, b) => a.date.compareTo(b.date));
        final res = HistoryResult(
          points.sublist(points.length > days ? points.length - days : 0),
          'Frankfurter (BCE) · $pair',
        );
        _store(key, res);
        return res;
      }
    }
  } catch (_) {
    /* sigue a AwesomeAPI (COP, por ejemplo, no existe en el BCE) */
  }
  // 2) Capa 2 · AwesomeAPI.
  final capped = days < 180 ? days : 180;
  final data = await _fetch(
    Uri.parse('https://economia.awesomeapi.com.br/json/daily/USD-$pair/$capped'),
    timeout: providerTimeout('awesomeapi.com.br'),
  );
  if (data is! List) throw Exception('sin datos');
  final points = <HistPoint>[];
  for (final row in data.whereType<Map>()) {
    final rate = num.tryParse('${row['bid']}');
    final ts = num.tryParse('${row['timestamp']}')?.toDouble();
    if (!_ok(rate) || ts == null || ts <= 0) continue;
    final date = DateTime.fromMillisecondsSinceEpoch((ts * 1000).round())
        .toIso8601String()
        .substring(0, 10);
    points.add(HistPoint(date: date, rate: rate!.toDouble()));
  }
  if (points.isEmpty) throw Exception('serie vacía');
  final res = HistoryResult(
    points.reversed.toList(),
    'AwesomeAPI · USD-$pair',
  );
  _store(key, res);
  return res;
}

/// Serie de una divisa según su fuente seleccionada (la fecha histórica del
/// Conversor; el módulo Análisis que también la leía se retiró en v55). v50:
/// sin las fuentes «Paralelo» retiradas (VES/EUR) — sus ids ya no existen y
/// caen al default honesto del switch. v2.0: el mercado COP y el Euro BCE
/// tienen serie propia; los promedios (ves-avg · cop-avg) NO tienen serie
/// remota — su verdad es el libro local de snapshots (Regla 4).
Future<HistoryResult> seriesForSource(String sourceId, int days) async {
  return switch (sourceId) {
    'ves-bcv' => veHistory(eur: false, days: days),
    'eur-ves-oficial' => veHistory(eur: true, days: days),
    'cop-trm' => copHistory(days),
    'cop-market' => dailyHistory('COP', days),
    'brl-br' => dailyHistory('BRL', days),
    'mxn-banxico' => dailyHistory('MXN', days),
    'eur-usd' => dailyHistory('EUR', days),
    _ => throw Exception('sin serie para $sourceId'),
  };
}

/// Tasa de una fecha exacta (o del último día hábil anterior) — motor de la
/// «fecha histórica» del Conversor. Fuente: serie remota, respaldo snapshots.
/// v19 [preferLocal]: sin red se pregunta PRIMERO al libro local — cero
/// esperas de 9 s fingiendo búsqueda (la tasa manual/personalizada no se
/// trata como «offline»).
/// UNIDAD 3: fecha MÁS VIEJA que la ventana local de 365 → consulta PUNTUAL
/// por fecha (Frankfurter · datos.gov.co) sin expandir ventana ni descargar
/// días intermedios; caché LRU aparte (máx 30) que la poda nunca toca; sin
/// soporte puntual → «sin dato» honesto.
Future<HistPoint?> rateOn(
  String sourceId,
  String date, {
  HistPoint? Function(String, String)? localFallback,
  bool preferLocal = false,
  // v63 (GF-A2): local-ÚNICO — el Modo offline ELEGIDO (v17.2: «la app NO
  // consulta ninguna API») jamás dispara la serie remota; sin punto local
  // devuelve null (la pantalla dice «sin tasa», honesta).
  bool localOnly = false,
}) async {
  // Fase 2 · regla del finde (provider_rules.referenceRateDay): los
  // OFICIALES no publican sábado/domingo — la tasa del finde es la del
  // VIERNES. Se consulta y se respalda con el día de referencia: un punto
  // fechado en finde (espejo que «actualiza» sin publicar) jamás gana
  // sobre el viernes real. Mercado/cripto consultan su fecha tal cual.
  final ref = isOfficialSource(sourceId) ? _referenceDay(date) : date;
  if (preferLocal && localFallback != null) {
    final local = localFallback(sourceId, ref);
    if (local != null) return local;
  }
  if (localOnly) return localFallback?.call(sourceId, ref);
  // UNIDAD 3 · fecha FUERA de la ventana local (> 365 días): el libro ya
  // no la tiene (poda) y bajar la serie de los últimos días sería expandir
  // la ventana para descargar días intermedios que nada tienen que ver —
  // se consulta PUNTUAL solo esa fecha (ventana mínima ≤5 días atrás por
  // finde/feriado, ya sellada a su día de referencia arriba) en los
  // proveedores que la soportan, y el resultado vive en la LRU puntual
  // aparte (nunca en el libro de 365). Sin soporte puntual o sin conexión
  // → null honesto («sin dato», no cifras inventadas).
  if (_isBeyondWindow(ref)) {
    try {
      final point = await _pointQuery(sourceId, ref);
      if (point != null) return point;
    } catch (_) {
      // Sin conexión/proveedor caído: cae al libro — que tampoco la
      // tiene — y responde null honesto.
    }
    return localFallback?.call(sourceId, ref);
  }
  // v51 (GF-A1): la serie remota puede NO existir para la fuente
  // (usdt-ves no tiene serie — su verdad es el libro local) o fallar la
  // red; la excepción no puede saltarse el respaldo de snapshots: se
  // captura y se cae al libro local igual que una serie vacía.
  List<HistPoint> points = const [];
  try {
    points = (await seriesForSource(sourceId, 180)).points;
  } catch (_) {
    points = const [];
  }
  for (var i = points.length - 1; i >= 0; i--) {
    if (points[i].date.compareTo(ref) <= 0) return points[i];
  }

  return localFallback?.call(sourceId, ref);
}

/// Día de referencia de una fecha ISO 'YYYY-MM-DD' para oficiales: el
/// VIERNES anterior si cae sábado/domingo; la misma fecha si no se puede
/// parsear (nunca lanza).
String _referenceDay(String date) {
  final d = DateTime.tryParse(date);
  if (d == null) return date;
  return referenceRateDay(d).toIso8601String().substring(0, 10);
}
