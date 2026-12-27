/// ─── Tablero de tasas en cliente · cascada v2.0 por capas ────────────────────
/// SISTEMA DE 3 CAPAS (spec v2.0 §2), integrado DIRECTAMENTE en la app (sin
/// backend intermedio): cada fuente oficial recorre Capa 1 (bancos centrales)
/// → Capa 2 (APIs gratuitas rate-limited + P2P) → Capa 3 (DolarAPI) → último
/// valor guardado (snapshot). Las fuentes de mercado informal (USDT P2P,
/// mercado COP) no existen en bancos centrales y empiezan en su capa nativa.
///
/// · Capa 1 · BCV (HTML #dolar/#euro) · Superfinanciera (datos.gov.co) ·
///   PTAX Olinda (BCB) · Banxico SIE (token opcional) · BCE vía Frankfurter.
/// · Capa 2 · Binance P2P (mediana robusta) · CriptoYa · AwesomeAPI ·
///   open.er-api.com · Worker de CalculaYa · DolarVZLA (espejo CDN del BCV,
///   v21.3 — pydolarve.org caducó 07/2025 y vive deshabilitado en las reglas)
///   · CoinGecko (tether global).
/// · Capa 3 · DolarAPI (4 regiones) — último recurso, jamás pisa Capa 1/2
///   (§2.1: lo obtenido y validado en Capa 1 NO se sobrescribe).
///
/// Cada entrada se sella con `provider` (el origen REAL — trazabilidad §1),
/// `tierUsed`, `origin` y estatus (§5.1): `ok` en su capa nativa,
/// `degraded` en capa de respaldo. Antes de entrar al tablero pasa la
/// VERIFICACIÓN de rango/salto/frescura (§5.2) — un dato absurdo jamás
/// contamina el tablero ni los snapshots. Las consultas a oficiales de
/// publicación diaria van MEMOIZADAS (10 min) para respetar cuotas (§2.2);
/// los 4xx (incluido 429) NO se reintentan (§5.3).
library;

import 'dart:async';

import 'package:dio/dio.dart';

import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';

import 'provider_rules.dart';
import 'rate_history.dart';

final Dio _dio = () {
  final d = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 7),
      receiveTimeout: const Duration(seconds: 7),
      sendTimeout: const Duration(seconds: 7),
      headers: {
        'Accept': 'application/json',
        'User-Agent': 'ValoraVE/18 (Android)',
      },
      validateStatus: (s) => s != null && s < 500, // 4xx se maneja como dato
    ),
  );
  d.interceptors.add(
    InterceptorsWrapper(
      onError: (e, handler) async {
        // Reintento único con backoff para 429/5xx/timeout (anti-ráfaga).
        // v23.3 (pez 2-b): las CANCELACIONES no se reintentan — el timeout
        // de _fetchJsonResponse cancela el token y un retry sería una
        // segunda petición fantasma sobre la misma URL.
        // v2.0 (§5.3): los 4xx (rate limit incluido) son dato controlado y
        // TAMPOCO se reintentan — se salta a la siguiente capa.
        final retriable =
            e.type != DioExceptionType.cancel &&
            (e.response == null ||
                (e.response?.statusCode ?? 0) >= 500 ||
                e.type == DioExceptionType.connectionTimeout);
        final tried = (e.requestOptions.extra['retried'] as bool?) ?? false;
        if (retriable && !tried) {
          await Future.delayed(const Duration(milliseconds: 650));
          try {
            final res = await _fetchRaw(e.requestOptions.uri, attempt: 2);
            return handler.resolve(res);
          } catch (_) {
            /* cae al error original */
          }
        }
        return handler.next(e);
      },
    ),
  );
  return d;
}();

Future<Response<dynamic>> _fetchRaw(Uri uri, {int attempt = 1}) async {
  final opts = Options()..extra = {'attempt': attempt, 'retried': attempt > 1};
  return _dio.getUri<dynamic>(uri, options: opts);
}

Future<dynamic> _fetchJson(
  Uri uri, {
  Duration timeout = const Duration(seconds: 7),
}) async {
  final res = await _fetchJsonResponse(uri, timeout: timeout);
  return res.data;
}

Future<Response<dynamic>> _fetchJsonResponse(
  Uri uri, {
  Duration timeout = const Duration(seconds: 7),
  Map<String, String>? headers,
}) async {
  // v23.3 (pez 2-b P2-1): al vencer el timeout se CANCELA la petición
  // subyacente (CancelToken) — antes seguía viva en segundo plano y el
  // reintento podía apilar una consulta fantasma sobre la misma URL.
  // v72 (GF-A13): cabeceras opcionales — Banxico (Bmx-Token) quedó fuera
  // de este patrón con su `.timeout` pelado: un SIE colgado seguía vivo
  // en el fondo tras el timeout, la única consulta del tablero sin
  // cancelación.
  final ct = CancelToken();
  try {
    final res = await _dio
        .getUri<dynamic>(
          uri,
          options: headers == null ? null : Options(headers: headers),
          cancelToken: ct,
        )
        .timeout(
          timeout,
          onTimeout: () {
            ct.cancel('timeout');
            throw Exception('timeout ${uri.host}');
          },
        );
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return res;
  } on DioException {
    if (ct.isCancelled) throw Exception('timeout ${uri.host}');
    rethrow;
  }
}

/// GET de texto plano (HTML del BCV) con cancelación por timeout.
Future<String> _fetchText(
  Uri uri, {
  Duration timeout = const Duration(seconds: 7),
}) async {
  final ct = CancelToken();
  try {
    final res = await _dio
        .getUri<String>(
          uri,
          options: Options(responseType: ResponseType.plain),
          cancelToken: ct,
        )
        .timeout(
          timeout,
          onTimeout: () {
            ct.cancel('timeout');
            throw Exception('timeout ${uri.host}');
          },
        );
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return res.data ?? '';
  } on DioException {
    if (ct.isCancelled) throw Exception('timeout ${uri.host}');
    rethrow;
  }
}

/// POST JSON con cancelación por timeout (Binance P2P, §2.2).
Future<dynamic> _postJson(
  Uri uri,
  Map<String, dynamic> body, {
  Duration timeout = const Duration(seconds: 7),
}) async {
  final ct = CancelToken();
  try {
    final res = await _dio
        .postUri<dynamic>(
          uri,
          data: body,
          options: Options(contentType: Headers.jsonContentType),
          cancelToken: ct,
        )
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

// ─── Memo educado para oficiales de publicación diaria (§2.2) ──────────────
// BCV/TRM/PTAX/BCE/er-api publican UNA vez al día (er-api actualiza a
// diario): consultarlos en cada ciclo de 60 s es martillar. Ventana de 10
// min por endpoint (30 min para er-api); el FALLO se cachea 45 s para no
// aporarrear un origen caído en cada latido.

typedef _MemoHit = (DateTime, dynamic, bool);

final _memo = <String, _MemoHit>{};
final _memoFetching = <String, Future<dynamic>>{};

Future<dynamic> _memoFetch(
  String key,
  Future<dynamic> Function() run, {
  required Duration ttl,
}) {
  final hit = _memo[key];
  if (hit != null) {
    final (at, data, ok) = hit;
    final age = DateTime.now().difference(at);
    if (ok && age < ttl) return Future.value(data);
    if (!ok && age < const Duration(seconds: 45)) {
      // Fallo fresco: la ventana ya lo sabe, no se martilla.
      return Future.value(null);
    }
  }
  return _memoFetching[key] ??=
      () async {
        dynamic data;
        var ok = true;
        try {
          data = await run();
        } catch (_) {
          data = null;
          ok = false;
        }
        _memo[key] = (DateTime.now(), data, ok);
        return data;
      }().whenComplete(() {
        // CUERPO DE BLOQUE a propósito (v2.0 · hallazgo del debug): una flecha
        // `() => _memoFetching.remove(key)` DEVUELVE el future removido y
        // `whenComplete` ESPERA el future que devuelve el callback — el future
        // removido es el propio wrapper → auto-interbloqueo. Devolver null.
        _memoFetching.remove(key);
      });
}

// ─── Sello de capa por entrada (§6 trazabilidad) ────────────────────────────

/// Sella una entrada viva con su proveedor y capa: `ok` si la sirvió su
/// capa NATIVA (`kSourceNativeTier`), `degraded` si vino de respaldo.
/// PURA (seam de tests).
RateEntry annotateLive(
  RateEntry e, {
  required String sourceId,
  required String provider,
  String? origin,
}) {
  final tier = kProviderRules[provider]?.tier ?? 0;
  final native = kSourceNativeTier[sourceId];
  final ok = native == null || tier == native;
  return e.copyWith(
    provider: provider,
    tierUsed: tier,
    status: ok ? 'ok' : 'degraded',
    origin: origin ?? 'https://$provider',
    isSnapshotFallback: false,
  );
}

// ─── Verificación (§5.2) — PURA, testeable ──────────────────────────────────

/// Resultado de verificar una tasa viva: si se acepta, sus flags y el motivo
/// del rechazo (para `degraded[]`).
class RateVerification {
  final bool accepted;
  final VerificationResult result;
  final String? reason;
  const RateVerification(this.accepted, this.result, this.reason);
}

/// Verifica una tasa ANTES de entrar al tablero (§5.2):
/// · `positiveFinite` y `withinBounds` (rango plausible) → rechazo duro.
/// · `jumpCheckPassed` (salto vs el valor del ciclo anterior, si la base es
///   reciente) → rechazo duro: una cifra absurda jamás contamina el tablero.
/// · `freshDate` (publicación ≤ maxFreshHours) → suave: se ACEPTA pero
///   degrada con advertencia.
/// La línea base del salto solo vale <24 h: un snapshot viejo no puede
/// juzgar el salto acumulado de un fin de semana (kJumpBaselineMaxAgeHours).
RateVerification verifyRate({
  required String sourceId,
  required double rate,
  required DateTime updatedAt,
  RateEntry? previous,
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  final rule = verificationRuleFor(sourceId);
  final warnings = <String>[];
  final positive = rate.isFinite && rate > 0;
  final within = positive && rate >= rule.min && rate <= rule.max;
  var jump = true;
  if (positive &&
      previous != null &&
      previous.rate > 0 &&
      rule.maxJumpPct > 0) {
    final baseAge = t.difference(previous.updatedAt);
    if (baseAge.inHours < kJumpBaselineMaxAgeHours) {
      final pct = (rate / previous.rate - 1).abs() * 100;
      if (pct > rule.maxJumpPct) {
        jump = false;
        warnings.add(
          'salto ${pct.toStringAsFixed(1)} % > '
          '${rule.maxJumpPct.toStringAsFixed(0)} %',
        );
      }
    }
  }
  var fresh = true;
  if (positive && rule.maxFreshHours != null) {
    final age = t.difference(updatedAt);
    if (age.inHours > rule.maxFreshHours!) {
      fresh = false;
      warnings.add('publicación con más de ${rule.maxFreshHours} h');
    }
  }
  final result = VerificationResult(
    positiveFinite: positive,
    withinBounds: within,
    jumpCheckPassed: jump,
    freshDate: fresh,
    warnings: warnings,
  );
  final reason = !positive
      ? 'tasa no positiva ni finita'
      : !within
      ? 'fuera de rango ${rule.min}–${rule.max}'
      : !jump
      ? 'salto mayor a ${rule.maxJumpPct.toStringAsFixed(0)} %'
      : null;
  return RateVerification(positive && within && jump, result, reason);
}

class SourceEntryX {
  static RateEntry? entry(num? rate, [String? updatedAt]) {
    final r = (rate ?? 0).toDouble();
    if (!r.isFinite || r <= 0) return null;
    return RateEntry(
      rate: r,
      updatedAt: DateTime.tryParse(updatedAt ?? '') ?? DateTime.now(),
    );
  }
}

/// Punto medio compra/venta (o fix/valor/promedio).
double _mid(dynamic q) {
  if (q is! Map) return 0;
  // v46 (COD-A2): parseo tolerante del borde de red — un proveedor que mande
  // el valor como String ya no aborta el bloque entero (ves-bcv y
  // eur-ves-oficial se perdían JUNTAS por un cast crudo `as num?`).
  double n(String k) => (numOrNull(q[k]) ?? 0).toDouble();
  final compra = n('compra') > 0 ? n('compra') : n('compraDolar');
  final venta = n('venta') > 0 ? n('venta') : n('ventaDolar');
  if (compra > 0 && venta > 0) return (compra + venta) / 2;
  if (venta > 0) return venta;
  if (compra > 0) return compra;
  return n('fix') > 0
      ? n('fix')
      : (n('valor') > 0 ? n('valor') : n('promedio'));
}

List<Map<String, dynamic>> _asList(dynamic v) => v is List
    ? v.whereType<Map<String, dynamic>>().toList()
    : (v is Map ? [Map<String, dynamic>.from(v)] : []);

// ─── Parsers de RESPALDO (puros, testeables sin red) ───────────────────────

/// AwesomeAPI `json/last/USD-BRL`: {"USDBRL":{"bid":"5.14","create_date":…}}
/// (mismo servicio que ya usa el histórico diario — solo cae aquí si DolarAPI
/// murió). Acepta cuota agotada (429 llega como objeto sin `bid` → null).
RateEntry? parseAwesomePair(dynamic v, String pairKey) {
  if (v is! Map) return null;
  final m = v[pairKey];
  if (m is! Map) return null;
  final bid = num.tryParse('${m['bid'] ?? ''}');
  if (bid == null || bid <= 0) return null;
  final created = DateTime.tryParse('${m['create_date'] ?? ''}');
  return RateEntry(
    rate: bid.toDouble(),
    updatedAt:
        created ??
        DateTime.fromMillisecondsSinceEpoch(
          (int.tryParse('${m['timestamp'] ?? ''}') ?? 0) * 1000,
          isUtc: true,
        ),
  );
}

/// Frankfurter `v1/latest?base=USD&symbols=MXN`: {"date":…,"rates":{"MXN":17.1}}
RateEntry? parseFrankfurterUsd(dynamic v, String symbol) {
  if (v is! Map || v['rates'] is! Map) return null;
  final r = (v['rates'] as Map)[symbol];
  if (r is! num || r <= 0) return null;
  return RateEntry(
    rate: r.toDouble(),
    updatedAt: DateTime.tryParse('${v['date'] ?? ''}') ?? DateTime.now(),
  );
}

/// Superfinanciera (datos.gov.co 32sa-8pi3): [{"valor":"3109.3",
/// "vigenciadesde":"2026-09-15T00:00:00.000"}] — la TRM oficial colombiana.
RateEntry? parseTrmGob(dynamic v) {
  final row = _asList(v).firstOrNull;
  if (row == null) return null;
  final valor = num.tryParse('${row['valor'] ?? ''}');
  if (valor == null || valor <= 0) return null;
  return RateEntry(
    rate: valor.toDouble(),
    updatedAt:
        DateTime.tryParse('${row['vigenciadesde'] ?? ''}') ?? DateTime.now(),
  );
}

/// DolarVZLA CDN `bcv/current.json` (v21.3, respaldo VE — pydolarve.org
/// caducó): {"current":{"date":"2026-10-05","usd":871.3689,"eur":981.17},
/// "previous":…,"changePercentage":…}. JSON estático de CDN, sin auth, CORS
/// abierto (verificado 05/10/2026). Publica SOLO el oficial BCV.
RateEntry? parseDolarVzlaBcv(dynamic v, {required bool euro}) {
  if (v is! Map) return null;
  final current = v['current'];
  if (current is! Map) return null;
  // v46 (COD-2): numOrNull tolerante — el CDN que mande String no mata el
  // respaldo del BCV (el cast crudo `as num?` lanzaba TypeError).
  final rate = numOrNull(current[euro ? 'eur' : 'usd']);
  if (rate == null || !rate.isFinite || rate <= 0) return null;
  return RateEntry(
    rate: rate,
    // `date` es la fecha de publicación (sin hora) — basta para el sello.
    updatedAt: DateTime.tryParse('${current['date'] ?? ''}') ?? DateTime.now(),
  );
}

/// Worker público de CalculaYa `/tasas` (v23.2 — REA del APK 1.1.0, endpoint
/// hallado en libapp-strings y VERIFICADO con curl 21/11/2026):
/// {"usd":918.7662,"eur":1009.07,"usdt":1075.67,"rate_date":"2026-11-20",
///  "remesas":{"COP":{…,"rate_per_usd":3345.3929,…},…}}
/// Atribución verificada EN VIVO: `usd` = BCV oficial (idéntico a DolarAPI
/// ese mismo minuto) y `usdt` = referencia P2P del mercado (~+0,5 % sobre el
/// referencia de mercado) — NO se disfraza de otra tasa: tiene fuente
/// propia. El mapa devuelve TODAS las claves posibles; el bloque decide
/// cuáles faltaban (el respaldo nunca pisa dato fresco).
Map<String, RateEntry> parseCalculayaTasas(dynamic v) {
  final out = <String, RateEntry>{};
  if (v is! Map) return out;
  final date = DateTime.tryParse('${v['rate_date'] ?? ''}');
  RateEntry? e(dynamic n) => SourceEntryX.entry(
    n is num ? n : (n == null ? null : num.tryParse('$n')),
    date?.toIso8601String(),
  );
  final usd = e(v['usd']);
  if (usd != null) out['ves-bcv'] = usd;
  final eur = e(v['eur']);
  if (eur != null) out['eur-ves-oficial'] = eur;
  final usdt = e(v['usdt']);
  if (usdt != null) out['usdt-ves'] = usdt;
  final remesas = v['remesas'];
  if (remesas is Map) {
    final cop = remesas['COP'];
    if (cop is Map) {
      final ce = e(cop['rate_per_usd']);
      if (ce != null) out['cop-market'] = ce;
    }
  }
  return out;
}

/// CoinGecko `simple/price` (v23.2 — cripto global, sin clave):
/// {"tether":{"usd":0.9986},"ethereum":{"usd":1611.41}} — USD por unidad.
RateEntry? parseCoinGeckoUsd(dynamic v, String coinId) {
  if (v is! Map) return null;
  final coin = v[coinId];
  if (coin is! Map) return null;
  // Tolerante (nunca cast que lance): la red puede mandar strings o basura.
  final raw = coin['usd'];
  final double? r = raw is num ? raw.toDouble() : double.tryParse('$raw');
  if (r == null || !r.isFinite || r <= 0) return null;
  return RateEntry(rate: r, updatedAt: DateTime.now());
}

/// ─── Parsers CAPA 1 y P2P (v2.0 · puros, verificados en vivo 18/12/2026) ──

/// BCV `www.bcv.org.ve` (HTML oficial): las secciones `#dolar` y `#euro`
/// publican el valor en un `<strong class="strong-tb">940,77040000</strong>`
/// — coma decimal y punto de miles («1.006,78425896»). Una sola página trae
/// USD y EUR oficiales. Tolerante: ancla ausente, strong sin número o valor
/// no positivo → esa moneda no entra (nunca lanza).
Map<String, RateEntry> parseBcvHtml(String html) {
  final out = <String, RateEntry>{};
  if (html.isEmpty) return out;
  const anchors = {'dolar': 'ves-bcv', 'euro': 'eur-ves-oficial'};
  anchors.forEach((anchor, id) {
    final m = RegExp(
      'id="$anchor"[\\s\\S]{0,4000}?'
      '<strong[^>]*>\\s*([0-9][0-9.,]*)\\s*</strong>',
    ).firstMatch(html);
    if (m == null) return;
    // Normaliza es-VE: quita el punto de miles y cambia la coma por punto.
    final raw = m.group(1)!.replaceAll('.', '').replaceAll(',', '.');
    final rate = double.tryParse(raw);
    if (rate == null || !rate.isFinite || rate <= 0) return;
    out[id] = RateEntry(rate: rate, updatedAt: DateTime.now());
  });
  return out;
}

/// PTAX (Banco Central do Brasil · Olinda) `CotacaoDolarPeriodo`:
/// {"value":[{"cotacaoCompra":6.19,"cotacaoVenda":6.20,
/// "dataHoraCotacao":"2026-12-18 10:10:00.427",…}]} — punto medio
/// compra/venta. El bloque consulta ventana de 7 días (MM-dd-aaaa) para
/// cubrir fines de semana y feriados (§2.1 fila Brasil).
RateEntry? parsePtaxUsd(dynamic v) {
  if (v is! Map) return null;
  final rows = v['value'];
  if (rows is! List || rows.isEmpty) return null;
  final row = rows.whereType<Map>().firstOrNull;
  if (row == null) return null;
  final compra = numOrNull(row['cotacaoCompra']) ?? 0;
  final venta = numOrNull(row['cotacaoVenda']) ?? 0;
  final rate = (compra > 0 && venta > 0)
      ? (compra + venta) / 2
      : (venta > 0 ? venta : compra);
  if (rate <= 0 || !rate.isFinite) return null;
  return RateEntry(
    rate: rate,
    updatedAt: DateTime.tryParse(sOf(row['dataHoraCotacao'])) ?? DateTime.now(),
  );
}

/// PTAX `CotacaoMoedaPeriodo(moeda='EUR', …)`: misma forma con el par EUR→BRL
/// (punto medio compra/venta del euro en reales).
RateEntry? parsePtaxMoeda(dynamic v) => parsePtaxUsd(v);

/// Binance P2P `friendly/c2c/adv/search` (POST, USDT/VES, tradeType BUY —
/// verificado en vivo 18/12/2026):
/// {"code":"000000","data":[{"adv":{"price":"1078.000",…},…},…]}.
/// MEDIANA robusta de los precios de los anuncios (§2.2): un solo anuncio
/// descarriado —o un precio falsificado— no mueve la referencia.
RateEntry? parseBinanceP2P(dynamic v) {
  if (v is! Map) return null;
  final rows = v['data'];
  if (rows is! List) return null;
  final prices = <double>[];
  for (final row in rows.whereType<Map>()) {
    final adv = row['adv'];
    if (adv is! Map) continue;
    final p = numOrNull(adv['price']);
    if (p != null && p.isFinite && p > 0) prices.add(p);
  }
  if (prices.isEmpty) return null;
  prices.sort();
  final n = prices.length;
  final median = n.isOdd
      ? prices[n ~/ 2]
      : (prices[n ~/ 2 - 1] + prices[n ~/ 2]) / 2;
  return RateEntry(rate: median, updatedAt: DateTime.now());
}

/// CriptoYa `criptoya.com/api/binancep2p/usdt/ves` (respaldo gratuito
/// rate-limited — verificado en vivo 18/12/2026):
/// {"ask":1078,"totalAsk":1078,"bid":1077.21,"totalBid":1077.21,
///  "time":1797602566}. La referencia P2P es el lado `ask` (lo que cuesta
/// COMPRAR USDT en Bs); cae a `totalAsk` y al punto medio ask/bid.
RateEntry? parseCriptoYa(dynamic v) {
  if (v is! Map) return null;
  final ask = numOrNull(v['ask']);
  final totalAsk = numOrNull(v['totalAsk']);
  final bid = numOrNull(v['bid']);
  double? rate;
  if (ask != null && ask > 0) {
    rate = ask;
  } else if (totalAsk != null && totalAsk > 0) {
    rate = totalAsk;
  } else if (bid != null && bid > 0) {
    rate = bid;
  }
  if (rate == null || !rate.isFinite || rate <= 0) return null;
  final ts = numOrNull(v['time']);
  final at = (ts != null && ts > 0)
      ? DateTime.fromMillisecondsSinceEpoch((ts * 1000).round(), isUtc: true)
      : DateTime.now();
  return RateEntry(rate: rate, updatedAt: at);
}

/// Banxico SIE `series/SF43718/datos/oportuno` (Capa 1 MXN con `Bmx-Token`
/// gratuito — §2.1 fila México): {"bmx":{"series":[{"datos":
/// [{"fecha":"18/12/2026","dato":"20.55"}]}]}}. Fechas dd/MM/aaaa o ISO.
RateEntry? parseBanxicoSie(dynamic v) {
  if (v is! Map) return null;
  final bmx = v['bmx'];
  if (bmx is! Map) return null;
  final series = bmx['series'];
  if (series is! List || series.isEmpty) return null;
  final row = series.whereType<Map>().firstOrNull;
  if (row == null) return null;
  final datos = row['datos'];
  if (datos is! List || datos.isEmpty) return null;
  final point = datos.whereType<Map>().lastOrNull;
  if (point == null) return null;
  final rate = numOrNull(point['dato']);
  if (rate == null || !rate.isFinite || rate <= 0) return null;
  final fecha = sOf(point['fecha']);
  DateTime? at;
  if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(fecha)) {
    at = DateTime.tryParse(fecha);
  } else {
    final br = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(fecha);
    if (br != null) {
      at = DateTime.tryParse('${br.group(3)}-${br.group(2)}-${br.group(1)}');
    }
  }
  return RateEntry(rate: rate, updatedAt: at ?? DateTime.now());
}

/// open.er-api.com `v6/latest/USD` (Capa 2, actualización diaria, límite por
/// IP — verificado en vivo 18/12/2026): {"result":"success",
/// "time_last_update_unix":1797552151,"rates":{"VES":940.77,…}}.
RateEntry? parseErApi(dynamic v, String code) {
  if (v is! Map || v['rates'] is! Map) return null;
  if (sOf(v['result'], 'success') != 'success') return null;
  final r = numOrNull((v['rates'] as Map)[code]);
  if (r == null || !r.isFinite || r <= 0) return null;
  final ts = numOrNull(v['time_last_update_unix']);
  final at = (ts != null && ts > 0)
      ? DateTime.fromMillisecondsSinceEpoch((ts * 1000).round(), isUtc: true)
      : DateTime.now();
  return RateEntry(rate: r, updatedAt: at);
}

/// Memo del Worker de CalculaYa (v23.3, pez 2-b P2-3): VE, CO y cripto
/// pueden pedir /tasas en la MISMA ronda (y corren en paralelo) — UNA
/// consulta por ventana de 30 s compartida por todos: la primera llamada
/// dispara el fetch, el resto espera el mismo futuro, y un Worker caído
/// no se martilla 3 veces por ronda (se cachea el vacío hasta la próxima
/// ventana — degradación honesta).
Map<String, RateEntry>? _calculayaMemo;
DateTime _calculayaMemoAt = DateTime(0);
Future<Map<String, RateEntry>>? _calculayaFetching;

Future<Map<String, RateEntry>> _calculayaTasas() {
  if (DateTime.now().difference(_calculayaMemoAt) <
      const Duration(seconds: 30)) {
    return Future.value(_calculayaMemo ?? const {});
  }
  return _calculayaFetching ??= () async {
    try {
      final v = await _fetchJson(
        Uri.parse('https://calculaya-api.jalvarezgw19.workers.dev/tasas'),
        timeout: const Duration(seconds: 4),
      );
      _calculayaMemo = parseCalculayaTasas(v);
    } catch (_) {
      _calculayaMemo = const {}; // caído en esta ventana: nada que aportar
    }
    _calculayaMemoAt = DateTime.now();
    return _calculayaMemo!;
  }().whenComplete(() => _calculayaFetching = null);
}

/// BCE vía Frankfurter, COMBINADO en una sola consulta memoizada (10 min):
/// sirve Capa 1 de `eur-usd` (USD→EUR) y respaldo oficial BCE de BRL/MXN si
/// sus bancos locales fallan (§2.1 fila Euro). Devuelve símbolo → entrada o
/// null (ventana de fallo).
Future<Map<String, RateEntry>?> _frankfurterCombined() async {
  final v = await _memoFetch('frankfurter-latest', () async {
    final r = await _fetchJson(
      Uri.parse(
        'https://api.frankfurter.dev/v1/latest?base=USD&symbols=EUR,BRL,MXN',
      ),
      timeout: kProviderRules['frankfurter.dev']!.timeout,
    );
    if (r is! Map || r['rates'] is! Map) throw Exception('sin rates');
    return r;
  }, ttl: const Duration(minutes: 10));
  if (v is! Map || v['rates'] is! Map) return null;
  final date = DateTime.tryParse(sOf(v['date'])) ?? DateTime.now();
  final out = <String, RateEntry>{};
  (v['rates'] as Map).forEach((k, val) {
    final d = numOrNull(val);
    if (k is String && d != null && d > 0) {
      out[k] = RateEntry(rate: d, updatedAt: date);
    }
  });
  return out.isEmpty ? null : out;
}

/// Consulta memoizada genérica de open.er-api (una por 30 min sirve a TODAS
/// las divisas del foco — VE, CO, MX, BR y EUR comparten la misma respuesta).
Future<dynamic> _erApiLatest() => _memoFetch(
  'erapi-latest',
  () => _fetchJson(
    Uri.parse('https://open.er-api.com/v6/latest/USD'),
    timeout: kProviderRules['open.er-api.com']!.timeout,
  ),
  ttl: const Duration(minutes: 30),
);

/// Resultado de un bloque regional: fuentes, errores y proveedores usados
/// (v19.0: los respaldos cuentan su origen real en el tablero).
typedef RegionBlock = (Map<String, RateEntry>, List<String>, List<String>);

/// Venezuela: cascada oficial v2.0 · ves-bcv + eur-ves-oficial.
/// Capa 1 BCV (HTML #dolar/#euro) → Capa 2 DolarVZLA (espejo CDN del BCV) +
/// CalculaYa + open.er-api → Capa 3 DolarAPI VE. v50 (orden del dueño): las
/// tasas «Paralelo» se retiraron — la referencia de mercado del bolívar
/// vive en USDT (_cryptoBlock), y esta es la cascada de los OFICIALES.
Future<RegionBlock> _veBlock() async {
  final sources = <String, RateEntry>{};
  final errors = <String>[];
  final providers = <String>{};

  void place(String id, RateEntry? e, String provider) {
    // §2.1: lo obtenido en una capa superior NO se pisa con inferiores.
    if (e == null || sources.containsKey(id)) return;
    sources[id] = annotateLive(e, sourceId: id, provider: provider);
    providers.add(provider);
  }

  // ── Capa 1 · BCV (banco central, HTML oficial) ──
  // Nota de despliegue: bcv.org.ve sirve su cadena SSL incompleta (sin
  // intermedio, verificado 18/12/2026) — si el certificado falla en el
  // dispositivo, la cascada baja al espejo DolarVZLA (mismo dato oficial
  // con certificado válido). NUNCA se relaja la validación de certificados.
  try {
    final html = await _memoFetch(
      'bcv-html',
      () => _fetchText(
        Uri.parse('https://www.bcv.org.ve/'),
        timeout: kProviderRules['bcv.org.ve']!.timeout,
      ),
      ttl: const Duration(minutes: 10),
    );
    final parsed = parseBcvHtml(html is String ? html : '');
    if (parsed.isEmpty) errors.add('bcv.org.ve: sin respuesta o sin valores');
    parsed.forEach((id, e) => place(id, e, 'bcv.org.ve'));
  } catch (e) {
    errors.add('bcv.org.ve: $e');
  }
  // ── Capa 2 · DolarVZLA (espejo CDN del BCV: USD y EUR en una llamada) ──
  if (!sources.containsKey('ves-bcv') ||
      !sources.containsKey('eur-ves-oficial')) {
    try {
      final data = await _memoFetch(
        'dolarvzla-current',
        () => _fetchJson(
          Uri.parse('https://rates.dolarvzla.com/bcv/current.json'),
          timeout: kProviderRules['dolarvzla.com']!.timeout,
        ),
        ttl: const Duration(minutes: 10),
      );
      final b = parseDolarVzlaBcv(data, euro: false);
      final eur = parseDolarVzlaBcv(data, euro: true);
      if (b == null && eur == null) errors.add('dolarvzla.com: sin respuesta');
      place('ves-bcv', b, 'dolarvzla.com');
      place('eur-ves-oficial', eur, 'dolarvzla.com');
    } catch (e) {
      errors.add('dolarvzla.com: $e');
    }
  }
  // ── Capa 2 · Worker de CalculaYa (mismo valor oficial, verificado) ──
  if (!sources.containsKey('ves-bcv') ||
      !sources.containsKey('eur-ves-oficial')) {
    final calc = await _calculayaTasas();
    place('ves-bcv', calc['ves-bcv'], 'calculaya.workers.dev');
    place('eur-ves-oficial', calc['eur-ves-oficial'], 'calculaya.workers.dev');
    if (!sources.containsKey('ves-bcv')) {
      errors.add('calculaya.workers.dev: sin oficiales VE');
    }
  }
  // ── Capa 2 · open.er-api.com (VES por USD, actualización diaria) ──
  if (!sources.containsKey('ves-bcv')) {
    try {
      final e = parseErApi(await _erApiLatest(), 'VES');
      if (e == null) errors.add('open.er-api.com: sin respuesta');
      place('ves-bcv', e, 'open.er-api.com');
    } catch (e) {
      errors.add('open.er-api.com: $e');
    }
  }
  // ── Capa 3 · DolarAPI VE (último recurso) ──
  if (!sources.containsKey('ves-bcv')) {
    try {
      final dolares = await _fetchJson(
        Uri.parse('https://ve.dolarapi.com/v1/dolares'),
      );
      if (dolares is List) {
        for (final row in dolares.whereType<Map>()) {
          final fuente = '${row['fuente'] ?? ''}';
          // v50: la fuente «paralelo» ya NO se ingiere (retirada).
          if (fuente != 'oficial') continue;
          place(
            'ves-bcv',
            SourceEntryX.entry(
              numOrNull(row['promedio']),
              sOfN(row['fechaActualizacion']),
            ),
            'dolarapi.com',
          );
        }
      }
    } catch (e) {
      errors.add('ve.dolarapi/dolares: $e');
    }
  }
  if (!sources.containsKey('eur-ves-oficial')) {
    try {
      final euros = await _fetchJson(
        Uri.parse('https://ve.dolarapi.com/v1/euros'),
      );
      if (euros is List) {
        for (final row in euros.whereType<Map>()) {
          final fuente = '${row['fuente'] ?? ''}';
          // v50: solo la arista OFICIAL del euro — la paralela se retiró.
          if (fuente != 'oficial') continue;
          place(
            'eur-ves-oficial',
            SourceEntryX.entry(
              numOrNull(row['promedio']),
              sOfN(row['fechaActualizacion']),
            ),
            'dolarapi.com',
          );
        }
      }
    } catch (e) {
      errors.add('ve.dolarapi/euros: $e');
    }
  }
  return (sources, errors, providers.toList());
}

/// Colombia: cop-trm (oficial) + cop-market (informal) + eur-cop.
/// Capa 1 datos.gov.co → Capa 2 er-api → Capa 3 DolarAPI TRM. El mercado
/// vive de DolarAPI cotizaciones (su vía principal, §2.3) con respaldo
/// AwesomeAPI → CalculaYa. eur-cop llega con el mismo DolarAPI (respeta el
/// estado actual v1.18) y respalda AwesomeAPI EUR-COP (§2.2).
Future<RegionBlock> _coBlock() async {
  final sources = <String, RateEntry>{};
  final errors = <String>[];
  final providers = <String>{};

  void place(String id, RateEntry? e, String provider) {
    if (e == null || sources.containsKey(id)) return;
    sources[id] = annotateLive(e, sourceId: id, provider: provider);
    providers.add(provider);
  }

  // ── Capa 1 · Superfinanciera (datos.gov.co, Socrata sin clave) ──
  try {
    final v = await _memoFetch(
      'datosgob-trm',
      () => _fetchJson(
        Uri.parse(
          'https://www.datos.gov.co/resource/32sa-8pi3.json'
          '?\$limit=1&\$order=vigenciadesde%20DESC',
        ),
        timeout: kProviderRules['datos.gov.co']!.timeout,
      ),
      ttl: const Duration(minutes: 10),
    );
    final e = parseTrmGob(v);
    if (e == null) errors.add('datos.gov.co: sin respuesta');
    place('cop-trm', e, 'datos.gov.co');
  } catch (e) {
    errors.add('datos.gov.co: $e');
  }
  // ── Capa 2 · open.er-api.com (COP por USD, diario) ──
  if (!sources.containsKey('cop-trm')) {
    try {
      final e = parseErApi(await _erApiLatest(), 'COP');
      if (e == null) errors.add('open.er-api.com: sin respuesta');
      place('cop-trm', e, 'open.er-api.com');
    } catch (e) {
      errors.add('open.er-api.com: $e');
    }
  }
  // ── Capa 3 · DolarAPI cotizaciones (vía principal del MERCADO, §2.3;
  //    una sola consulta trae USD y EUR) ──
  try {
    final rows = _asList(
      await _fetchJson(Uri.parse('https://co.dolarapi.com/v1/cotizaciones')),
    );
    for (final q in rows) {
      final code = '${q['moneda'] ?? ''}';
      final e = SourceEntryX.entry(_mid(q), sOfN(q['fechaActualizacion']));
      if (e == null) continue;
      if (code == 'USD') {
        place('cop-market', e, 'dolarapi.com');
      }
      if (code == 'EUR') {
        place('eur-cop', e, 'dolarapi.com');
      }
    }
  } catch (err) {
    errors.add('cotizaciones CO: $err');
  }
  // ── Capa 3 · DolarAPI TRM (último recurso del oficial) ──
  if (!sources.containsKey('cop-trm')) {
    try {
      final v = await _fetchJson(Uri.parse('https://co.dolarapi.com/v1/trm'));
      final e = SourceEntryX.entry(
        v is Map ? numOrNull(v['valor']) : null,
        v is Map ? sOfN(v['fechaActualizacion']) : null,
      );
      place('cop-trm', e, 'dolarapi.com');
    } catch (err) {
      errors.add('cop-trm dolarapi: $err');
    }
  }
  // ── Capa 2 · AwesomeAPI (respaldo del mercado COP) ──
  if (!sources.containsKey('cop-market')) {
    try {
      final v = await _fetchJson(
        Uri.parse('https://economia.awesomeapi.com.br/json/last/USD-COP'),
      );
      place('cop-market', parseAwesomePair(v, 'USDCOP'), 'awesomeapi.com.br');
    } catch (err) {
      errors.add('cop-market respaldo awesome: $err');
    }
  }
  // ── Capa 2 · AwesomeAPI (respaldo de eur-cop, §2.2) ──
  if (!sources.containsKey('eur-cop')) {
    try {
      final v = await _fetchJson(
        Uri.parse('https://economia.awesomeapi.com.br/json/last/EUR-COP'),
      );
      place('eur-cop', parseAwesomePair(v, 'EURCOP'), 'awesomeapi.com.br');
    } catch (err) {
      errors.add('eur-cop respaldo awesome: $err');
    }
  }
  // ── Capa 2 · remesas COP del Worker de CalculaYa (por el memo) ──
  if (!sources.containsKey('cop-market')) {
    try {
      final e = (await _calculayaTasas())['cop-market'];
      place('cop-market', e, 'calculaya.workers.dev');
    } catch (err) {
      errors.add('cop-market respaldo calculaya: $err');
    }
  }
  return (sources, errors, providers.toList());
}

/// México: Capa 1 Banxico SIE (token opcional, §2.1) → Capa 1 BCE vía
/// Frankfurter (respaldo oficial) → Capa 2 er-api/AwesomeAPI → Capa 3
/// DolarAPI MX.
Future<RegionBlock> _mxBlock() async {
  final sources = <String, RateEntry>{};
  final errors = <String>[];
  final providers = <String>{};

  void place(String id, RateEntry? e, String provider) {
    if (e == null || sources.containsKey(id)) return;
    sources[id] = annotateLive(e, sourceId: id, provider: provider);
    providers.add(provider);
  }

  // ── Capa 1 · Banxico (SIE SF43718 FIX — solo con Bmx-Token; sin token
  //    salta a Capa 2/3 SIN error fatal, §2.1 fila México) ──
  if (banxicoEnabled) {
    try {
      // v72 (GF-A13): por [_fetchJsonResponse] — CancelToken al vencer el
      // timeout, como el resto del motor (P2-1).
      final res = await _fetchJsonResponse(
        Uri.parse(
          'https://www.banxico.org.mx/SieAPIRest/service/v1/series/'
          'SF43718/datos/oportuno',
        ),
        timeout: kProviderRules['banxico.org.mx']!.timeout,
        headers: {'Bmx-Token': kBanxicoToken},
      );
      final e = parseBanxicoSie(res.data);
      if (e == null) errors.add('banxico.org.mx: sin respuesta');
      place('mxn-banxico', e, 'banxico.org.mx');
    } catch (e) {
      errors.add('banxico.org.mx: $e');
    }
  }
  // ── Capa 1 · BCE vía Frankfurter (respaldo oficial de MXN, §2.1) ──
  if (!sources.containsKey('mxn-banxico')) {
    final rates = await _frankfurterCombined();
    place('mxn-banxico', rates?['MXN'], 'frankfurter.dev');
    if (!sources.containsKey('mxn-banxico')) {
      errors.add('frankfurter.dev: sin MXN');
    }
  }
  // ── Capa 2 · open.er-api.com ──
  if (!sources.containsKey('mxn-banxico')) {
    try {
      final e = parseErApi(await _erApiLatest(), 'MXN');
      if (e == null) errors.add('open.er-api.com: sin respuesta');
      place('mxn-banxico', e, 'open.er-api.com');
    } catch (e) {
      errors.add('open.er-api.com: $e');
    }
  }
  // ── Capa 2 · AwesomeAPI USD-MXN ──
  if (!sources.containsKey('mxn-banxico')) {
    try {
      final v = await _fetchJson(
        Uri.parse('https://economia.awesomeapi.com.br/json/last/USD-MXN'),
      );
      place('mxn-banxico', parseAwesomePair(v, 'USDMXN'), 'awesomeapi.com.br');
    } catch (e) {
      errors.add('mxn-banxico respaldo awesome: $e');
    }
  }
  // ── Capa 3 · DolarAPI MX (punto medio compra/venta) ──
  if (!sources.containsKey('mxn-banxico')) {
    try {
      final v = await _fetchJson(
        Uri.parse('https://mx.dolarapi.com/v1/cotizaciones/usd'),
      );
      final q = _asList(v).firstOrNull;
      place(
        'mxn-banxico',
        SourceEntryX.entry(_mid(q), sOfN(q?['fechaActualizacion'])),
        'dolarapi.com',
      );
    } catch (err) {
      errors.add('mxn-banxico dolarapi: $err');
    }
  }
  return (sources, errors, providers.toList());
}

/// Brasil: Capa 1 PTAX Olinda (USD y EUR en dos consultas con ventana de
/// 7 días) + BCE respaldo → Capa 2 AwesomeAPI/er-api → Capa 3 DolarAPI BR.
Future<RegionBlock> _brBlock() async {
  final sources = <String, RateEntry>{};
  final errors = <String>[];
  final providers = <String>{};

  void place(String id, RateEntry? e, String provider) {
    if (e == null || sources.containsKey(id)) return;
    sources[id] = annotateLive(e, sourceId: id, provider: provider);
    providers.add(provider);
  }

  // MM-dd-aaaa (formato Olinda de fechas de periodo).
  String mmdd(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}-${d.year}';
  final t = DateTime.now();
  final d1 = mmdd(t.subtract(const Duration(days: 7)));
  final d2 = mmdd(t);

  // ── Capa 1 · PTAX USD (ventana de 7 días, §2.1 fila Brasil) ──
  try {
    final v = await _memoFetch(
      'ptax-usd',
      () => _fetchJson(
        Uri.parse(
          'https://olinda.bcb.gov.br/olinda/servico/PTAX/versao/v1/odata/'
          "CotacaoDolarPeriodo(dataInicial=@dataInicial,"
          "dataFinalCotacao=@dataFinalCotacao)"
          "?@dataInicial='$d1'&@dataFinalCotacao='$d2'"
          '&\$top=1&\$orderby=dataHoraCotacao%20desc&\$format=json',
        ),
        timeout: kProviderRules['bcb.gov.br']!.timeout,
      ),
      ttl: const Duration(minutes: 10),
    );
    final e = parsePtaxUsd(v);
    if (e == null) errors.add('bcb.gov.br: PTAX USD sin respuesta');
    place('brl-br', e, 'bcb.gov.br');
  } catch (e) {
    errors.add('bcb.gov.br: $e');
  }
  // ── Capa 1 · PTAX EUR (EUR→BRL) ──
  if (!sources.containsKey('eur-brl')) {
    try {
      final v = await _memoFetch(
        'ptax-eur',
        () => _fetchJson(
          Uri.parse(
            'https://olinda.bcb.gov.br/olinda/servico/PTAX/versao/v1/odata/'
            "CotacaoMoedaPeriodo(moeda=@moeda,dataInicial=@dataInicial,"
            "dataFinalCotacao=@dataFinalCotacao)"
            "?@moeda='EUR'&@dataInicial='$d1'&@dataFinalCotacao='$d2'"
            '&\$top=1&\$orderby=dataHoraCotacao%20desc&\$format=json',
          ),
          timeout: kProviderRules['bcb.gov.br']!.timeout,
        ),
        ttl: const Duration(minutes: 10),
      );
      place('eur-brl', parsePtaxMoeda(v), 'bcb.gov.br');
    } catch (e) {
      errors.add('bcb.gov.br EUR: $e');
    }
  }
  // ── Capa 1 · BCE vía Frankfurter (respaldo oficial de BRL, §2.1) ──
  if (!sources.containsKey('brl-br')) {
    final rates = await _frankfurterCombined();
    place('brl-br', rates?['BRL'], 'frankfurter.dev');
    if (!sources.containsKey('brl-br')) errors.add('frankfurter.dev: sin BRL');
  }
  // ── Capa 2 · AwesomeAPI (bid USD-BRL y EUR-BRL) ──
  final pairs = [
    ('brl-br', 'USD-BRL', 'USDBRL'),
    ('eur-brl', 'EUR-BRL', 'EURBRL'),
  ];
  for (final (id, pair, key) in pairs) {
    if (sources.containsKey(id)) continue;
    try {
      final v = await _fetchJson(
        Uri.parse('https://economia.awesomeapi.com.br/json/last/$pair'),
      );
      place(id, parseAwesomePair(v, key), 'awesomeapi.com.br');
    } catch (err) {
      errors.add('$id respaldo awesome: $err');
    }
  }
  // ── Capa 2 · open.er-api.com (BRL por USD) ──
  if (!sources.containsKey('brl-br')) {
    try {
      final e = parseErApi(await _erApiLatest(), 'BRL');
      if (e == null) errors.add('open.er-api.com: sin respuesta');
      place('brl-br', e, 'open.er-api.com');
    } catch (e) {
      errors.add('open.er-api.com: $e');
    }
  }
  // ── Capa 3 · DolarAPI BR (punto medio compra/venta) ──
  if (!sources.containsKey('brl-br') || !sources.containsKey('eur-brl')) {
    try {
      final rows = _asList(
        await _fetchJson(Uri.parse('https://br.dolarapi.com/v1/cotacoes')),
      );
      for (final q in rows) {
        final code = '${q['moeda'] ?? q['moneda'] ?? ''}';
        final e = SourceEntryX.entry(
          _mid(q),
          sOfN(q['dataAtualizacao'] ?? q['fechaActualizacion']),
        );
        if (e == null) continue;
        if (code == 'USD') {
          place('brl-br', e, 'dolarapi.com');
        }
        if (code == 'EUR') {
          place('eur-brl', e, 'dolarapi.com');
        }
      }
    } catch (err) {
      errors.add('cotacoes BR: $err');
    }
  }
  return (sources, errors, providers.toList());
}

/// Euro base USD (v2.0): Capa 1 BCE vía Frankfurter (USD→EUR) → Capa 2
/// AwesomeAPI USD-EUR → Capa 2 open.er-api.
Future<RegionBlock> _eurBlock() async {
  final sources = <String, RateEntry>{};
  final errors = <String>[];
  final providers = <String>{};

  void place(String id, RateEntry? e, String provider) {
    if (e == null || sources.containsKey(id)) return;
    sources[id] = annotateLive(e, sourceId: id, provider: provider);
    providers.add(provider);
  }

  // ── Capa 1 · BCE vía Frankfurter (USD→EUR directo, §2.1 fila Euro) ──
  final rates = await _frankfurterCombined();
  place('eur-usd', rates?['EUR'], 'frankfurter.dev');
  if (!sources.containsKey('eur-usd')) errors.add('frankfurter.dev: sin EUR');
  // ── Capa 2 · AwesomeAPI USD-EUR ──
  if (!sources.containsKey('eur-usd')) {
    try {
      final v = await _fetchJson(
        Uri.parse('https://economia.awesomeapi.com.br/json/last/USD-EUR'),
      );
      place('eur-usd', parseAwesomePair(v, 'USDEUR'), 'awesomeapi.com.br');
    } catch (e) {
      errors.add('eur-usd respaldo awesome: $e');
    }
  }
  // ── Capa 2 · open.er-api.com (EUR por USD) ──
  if (!sources.containsKey('eur-usd')) {
    try {
      final e = parseErApi(await _erApiLatest(), 'EUR');
      if (e == null) errors.add('open.er-api.com: sin respuesta');
      place('eur-usd', e, 'open.er-api.com');
    } catch (e) {
      errors.add('open.er-api.com: $e');
    }
  }
  return (sources, errors, providers.toList());
}

/// Cripto (v23.2 + v2.0): la referencia P2P USDT/VES es la MEDIANA robusta
/// de los anuncios de Binance (§2.2) con respaldo CriptoYa → CalculaYa; el
/// tether global llega de CoinGecko. v50: sin derivación — con la tasa
/// «Paralelo» retirada no hay insumo para derivar «Bs por USDT».
Future<RegionBlock> _cryptoBlock() async {
  final sources = <String, RateEntry>{};
  final errors = <String>[];
  final providers = <String>{};

  void place(String id, RateEntry? e, String provider) {
    if (e == null || sources.containsKey(id)) return;
    sources[id] = annotateLive(e, sourceId: id, provider: provider);
    providers.add(provider);
  }

  // ── Capa 2 · Binance P2P (mediana de anuncios verificados, §2.2) ──
  try {
    final v = await _postJson(
      Uri.parse('https://p2p.binance.com/bapi/c2c/v2/friendly/c2c/adv/search'),
      {
        'page': 1,
        'rows': 12,
        'asset': 'USDT',
        'fiat': 'VES',
        'tradeType': 'BUY',
        'payTypes': <String>[],
      },
      timeout: kProviderRules['binance-p2p']!.timeout,
    );
    final e = parseBinanceP2P(v);
    if (e == null) errors.add('binance-p2p: sin anuncios');
    place('usdt-ves', e, 'binance-p2p');
  } catch (e) {
    errors.add('binance-p2p: $e');
  }
  // ── Capa 2 · CriptoYa (respaldo gratuito rate-limited) ──
  if (!sources.containsKey('usdt-ves')) {
    try {
      final v = await _fetchJson(
        Uri.parse('https://criptoya.com/api/binancep2p/usdt/ves'),
        timeout: kProviderRules['criptoya.com']!.timeout,
      );
      final e = parseCriptoYa(v);
      if (e == null) errors.add('criptoya.com: sin respuesta');
      place('usdt-ves', e, 'criptoya.com');
    } catch (e) {
      errors.add('criptoya.com: $e');
    }
  }
  // ── Capa 2 · Worker de CalculaYa (referencia P2P histórica, por el memo) ──
  if (!sources.containsKey('usdt-ves')) {
    final calc = await _calculayaTasas();
    place('usdt-ves', calc['usdt-ves'], 'calculaya.workers.dev');
    if (!sources.containsKey('usdt-ves')) {
      errors.add('usdt-ves: sin referencia P2P');
    }
  }
  // ── Tether global (CoinGecko) ──
  try {
    final v = await _fetchJson(
      Uri.parse(
        'https://api.coingecko.com/api/v3/simple/price'
        '?ids=tether&vs_currencies=usd',
      ),
    );
    place('usdt-usd', parseCoinGeckoUsd(v, 'tether'), 'coingecko.com');
  } catch (err) {
    errors.add('cripto coingecko: $err');
  }
  return (sources, errors, providers.toList());
}

class BoardResult {
  final RateBoard board;
  final List<String> changed;
  const BoardResult(this.board, this.changed);
}

const changeEps = 0.0005;

/// v23.3 (pez 2-b P1-1): fusión PURA del payload SSE contra el tablero
/// vigente (seam de test). El stream puede llegar PARCIAL (un despliegue
/// web sin las fuentes cripto/CO) — lo ausente SOBREVIVE y por clave
/// presente gana el `updatedAt` más reciente: un push viejo jamás pisa
/// un dato fresco del poll.
Map<String, RateEntry> mergeSseSources(
  Map<String, RateEntry> current,
  Map<String, RateEntry> incoming,
) {
  final merged = <String, RateEntry>{...current};
  incoming.forEach((id, entry) {
    final cur = merged[id];
    if (cur == null || !entry.updatedAt.isBefore(cur.updatedAt)) {
      merged[id] = entry;
    }
  });
  return merged;
}

/// v38 (hallazgo Goldfish): normalización PURA del payload SSE del servidor
/// web (`{sources: {id: {rate, updatedAt}}}`, seam de test). La ingesta
/// anterior armaba la clave con `'$e.key'` — en Dart eso interpola el
/// `MapEntry` COMPLETO y le pega el literal «.key», así que ninguna fuente
/// entraba con su id real: `mergeSseSources` la fusionaba bajo una clave
/// basura, `setRateBoard` la purgaba (`RateSource.of(id) == null`) y el SSE
/// nunca actualizó una tasa. Aquí la clave viaja tal cual; ids no String,
/// payloads no Map y tasas ≤ 0 (decisión de `RateEntry.tryParse`) quedan
/// fuera, igual que en el resto de la ingesta.
Map<String, RateEntry> normalizeSsePayload(Map<dynamic, dynamic> raw) {
  final sources = <String, RateEntry>{};
  raw.forEach((id, v) {
    if (id is String && v is Map) {
      final entry = RateEntry.tryParse(Map<String, dynamic>.from(v));
      if (entry != null) sources[id] = entry;
    }
  });
  return sources;
}

/// v61 (Goldfish): la vía SSE pasa por la MISMA verificación §5.2 que el
/// poll — un push sin verificación contaba como «vivo y verificado» en
/// `_liveVerified` (`verification?.valid ?? true`) y podía disparar picos,
/// brecha y daily con un dato que jamás se contrastó. Rechazado = el push
/// no entra (lo ausente sobrevive desde [previous], mismo criterio del
/// poll); aceptado viaja con su verificación (degradado si la fecha es
/// vieja, como en mergeRegionBlocks).
Map<String, RateEntry> verifySseSources(
  Map<String, RateEntry> incoming,
  Map<String, RateEntry> previous, {
  DateTime? now,
}) {
  final out = <String, RateEntry>{};
  incoming.forEach((id, e) {
    final v = verifyRate(
      sourceId: id,
      rate: e.rate,
      updatedAt: e.updatedAt,
      previous: previous[id],
      now: now,
    );
    if (!v.result.valid) return; // rechazo duro: el push no contamina
    out[id] = v.result.freshDate
        ? e.copyWith(verification: v.result)
        : e.copyWith(
            verification: v.result,
            status: 'degraded',
            notice: 'fecha poco fresca',
          );
  });
  return out;
}

/// v61 (Goldfish): ¿el tablero trae AL MENOS una fuente viva (no copia de
/// respaldo)? El reloj de frescura §5 solo avanza con datos de red — un
/// tablero 100 % servido del libro (`stale_snapshot`) no es «fetch OK».
bool boardHasLiveSources(RateBoard board) =>
    board.sources.values.any((e) => !e.isSnapshotFallback);

/// Consulta las 6 regiones (VE · CO · MX · BR · EU · Cripto) en paralelo y
/// compara contra [previous]. [snapshots] (libro local `valorave.snapshots`)
/// sirve de ÚLTIMO respaldo para las fuentes oficiales que ni llegaron vivas
/// ni sobreviven del tablero anterior (§2 cascada completa).
Future<BoardResult> fetchBoard([
  RateBoard? previous,
  List<SnapshotPoint>? snapshots,
]) async {
  final results = await Future.wait([
    _veBlock(),
    _coBlock(),
    _mxBlock(),
    _brBlock(),
    _eurBlock(),
    _cryptoBlock(),
  ]);
  return mergeRegionBlocks(results, previous, snapshots: snapshots);
}

/// Fusión pura de bloques (pública: seam de tests, sin red). Los proveedores
/// son los ORÍGENES reales que llenaron cada fuente (dolarapi.com + respaldos).
/// v2.0: aplica la VERIFICACIÓN (§5.2) a lo vivo (rechaza rango/salto,
/// degrada por frescura), marca lo que sobrevive del ciclo anterior como
/// `stale_snapshot` (respaldo honesto), respalda del libro de snapshots lo
/// que no llegó por ningún lado (≤ 7 días), deriva `usdDerivedRate`
/// (Regla 1) y resume el estatus del tablero (§6).
BoardResult mergeRegionBlocks(
  List<RegionBlock> results,
  RateBoard? previous, {
  List<SnapshotPoint>? snapshots,
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  // 1) Lo vivo: dentro de los bloques cada fuente se llenó UNA vez (la
  //    capa superior no se pisa); entre bloques, el último gana.
  final live = <String, RateEntry>{};
  final providers = <String>{};
  final degraded = <String>[];
  for (final (s, e, p) in results) {
    live.addAll(s);
    degraded.addAll(e);
    providers.addAll(p);
  }
  // v23.3 (pez 2-b): las claves internas de puente (`__tetherDerive__`) NO
  // son fuentes — el filtro vive AQUÍ para que el contrato no dependa del
  // caller (antes solo fetchBoard lo respetaba).
  live.removeWhere((k, _) => k.startsWith('__'));

  // 2) Verificación de lo vivo contra el ciclo anterior (§5.2).
  final prev = previous?.sources ?? const {};
  final verified = <String, RateEntry>{};
  for (final id in live.keys.toList()) {
    final e = live[id]!;
    final v = verifyRate(
      sourceId: id,
      rate: e.rate,
      updatedAt: e.updatedAt,
      previous: prev[id],
      now: t,
    );
    if (!v.accepted) {
      // Se descarta y se registra con el motivo (§5.2): nunca contamina el
      // tablero ni los snapshots; el flujo sigue con el valor previo.
      degraded.add('$id: rechazada por verificación (${v.reason})');
      continue;
    }
    // Frescura suave: se acepta pero degrada con la advertencia a la vista.
    verified[id] = v.result.freshDate
        ? e.copyWith(verification: v.result)
        : e.copyWith(
            verification: v.result,
            status: 'degraded',
            notice: 'fecha poco fresca',
          );
  }

  // 3) Semilla offline (v19.5): lo que no llegó vivo sobrevive del ciclo
  //    anterior, marcado honesto como `stale_snapshot` (§5.1) — la región
  //    caída no borra sus tasas y nada se inventa.
  final sources = <String, RateEntry>{};
  prev.forEach((id, e) {
    if (!verified.containsKey(id)) {
      sources[id] = e.copyWith(
        isSnapshotFallback: true,
        status: 'stale_snapshot',
        origin: 'snapshot:last-known',
      );
    }
  });
  verified.forEach((id, e) => sources[id] = e);

  // 4) Último respaldo: el libro de snapshots (§5.2 — elegibles ≤ 7 días).
  //    Las fuentes retiradas del catálogo (v50 «Paralelo») jamás resucitan.
  if (snapshots != null && snapshots.isNotEmpty) {
    for (final id in snapshots.map((p) => p.sourceId).toSet()) {
      if (sources.containsKey(id) || RateSource.of(id) == null) continue;
      final e = snapshotEntryFor(snapshots, id, now: t);
      if (e == null) continue;
      sources[id] = e;
      degraded.add(
        '$id: sin respuesta en vivo · snapshot del '
        '${e.updatedAt.toIso8601String().substring(0, 10)}',
      );
    }
  }

  // 5) Regla 1 (usdDerivedRate): USD→X directo · usdt-ves directo (P2P
  //    USD-equivalente) · familia EUR emparejada con su gemela oficial USD.
  final ratesMap = <String, double>{
    for (final e in sources.entries) e.key: e.value.rate,
  };
  String? usdPair(String id) => switch (id) {
    'eur-ves-oficial' => 'ves-bcv',
    'eur-cop' => 'cop-trm',
    'eur-brl' => 'brl-br',
    _ => null,
  };
  sources.updateAll((id, e) {
    final def = RateSource.of(id);
    if (def == null) return e; // ids desconocidos (SSE viejo): sin derivada
    if (def.base == Currency.usd || id == 'usdt-ves') {
      return e.copyWith(usdDerivedRate: e.rate);
    }
    final pair = usdPair(id);
    if (pair != null) {
      final q = ratesMap[pair] ?? 0;
      // v63 (GF-A5): la pata MUERTA limpia la derivada en vez de arrastrar
      // la del ciclo anterior (copyWith con null no limpiaba).
      // v66 («el módulo de Lista no carga»): la pata muerta también es la
      // PROPIA fuente — e.rate en 0 o no finito fabricaba una derivada
      // infinita (q / 0) que llegaba VIVA al motor Decimal del carrito y
      // mataba el build de la Lista en el dispositivo (los tests corren
      // con tableros sanos y jamás la vieron). Se deriva solo con las dos
      // patas vivas y finitas.
      final derivable = q.isFinite && q > 0 && e.rate.isFinite && e.rate > 0;
      return derivable
          ? e.copyWith(usdDerivedRate: q / e.rate)
          : e.copyWith(clearUsdDerivedRate: true);
    }
    return e;
  });

  // 6) Diff de cambios (misma regla changeEps del fetch, tasas vivas).
  final changed = <String>[];
  if (prev.isEmpty) {
    changed.addAll(sources.keys);
  } else {
    for (final e in sources.entries) {
      final before = prev[e.key];
      if (before == null) {
        changed.add(e.key);
      } else if (before.rate > 0 &&
          (e.value.rate - before.rate).abs() / before.rate > changeEps) {
        changed.add(e.key);
      }
    }
    for (final id in prev.keys) {
      if (!sources.containsKey(id)) changed.add(id);
    }
  }

  final board = summarizeBoard(
    RateBoard(
      sources: sources,
      providers: providers.toList(),
      degraded: degraded,
      lastUpdate: t,
      fetchedAt: t,
    ),
    now: t,
  );
  return BoardResult(board, changed);
}

/// Resume el estatus del tablero (§6): `currencyStatus` por divisa (peor
/// estado de sus fuentes), `overallStatus` (peor del tablero),
/// `allFromSnapshot` (ninguna fuente respondió en vivo) y `tierSummary`
/// (conteo por capa + snapshots). PURA — también resume los tableros del
/// SSE y los restaurados de respaldo.
RateBoard summarizeBoard(RateBoard b, {DateTime? now}) {
  now ??= DateTime.now();
  final currencyStatus = <String, CurrencyStatus>{};
  for (final c in Currency.values) {
    // USD es la identidad del puente: siempre ok.
    if (c == Currency.usd) {
      currencyStatus[c.code] = const CurrencyStatus(
        code: 'USD',
        status: 'ok',
        provider: 'usd',
        tierUsed: 1,
      );
      continue;
    }
    final entries = <MapEntry<String, RateEntry>>[];
    for (final s in RateSource.all) {
      if (s.currency != c || !s.live) continue;
      final e = b.sources[s.id];
      if (e != null) entries.add(MapEntry(s.id, e));
    }
    if (entries.isEmpty) {
      currencyStatus[c.code] = CurrencyStatus(
        code: c.code,
        status: 'unavailable',
      );
      continue;
    }
    final worst = RateStatus.worst(entries.map((m) => m.value.statusParsed));
    // Fuente principal para el display: el default de la divisa si vive;
    // si no, la más recientemente actualizada.
    final def = RateSource.defaultSource[c]!;
    var main = entries.first;
    for (final m in entries) {
      if (m.key == def) {
        main = m;
        break;
      }
      if (m.value.updatedAt.isAfter(main.value.updatedAt)) main = m;
    }
    currencyStatus[c.code] = CurrencyStatus(
      code: c.code,
      status: worst.code,
      sources: entries.map((m) => m.key).toList(),
      provider: main.value.provider.isNotEmpty ? main.value.provider : null,
      tierUsed: main.value.tierUsed,
      updatedAt: entries
          .map((m) => m.value.updatedAt)
          .reduce((a, x) => x.isAfter(a) ? x : a),
    );
  }
  final allFromSnapshot =
      b.sources.isNotEmpty &&
      b.sources.values.every((e) => e.isSnapshotFallback);
  // El «peor estado RELEVANTE» (§6): el peor entre las divisas que TIENEN
  // datos — un tablero parcial (sin EUR, sin cripto) no es «unavailable»:
  // sus divisas vivas están ok y las vacías lo dicen en su propio estatus.
  // Sin NINGUNA entrada → unavailable (frío sin red ni snapshot, §8): la
  // identidad USD no enmascara un tablero vacío.
  final withData = currencyStatus.values
      .where((c) => c.status != 'unavailable')
      .toList();
  final overall = b.sources.isEmpty
      ? RateStatus.unavailable
      : RateStatus.worst(withData.map((c) => c.parsed));
  final tierSummary = <String, int>{};
  for (final e in b.sources.values) {
    final key = e.isSnapshotFallback ? 'snapshot' : '${e.tierUsed}';
    tierSummary[key] = (tierSummary[key] ?? 0) + 1;
  }
  return b.copyWith(
    overallStatus: overall.code,
    allFromSnapshot: allFromSnapshot,
    currencyStatus: currencyStatus,
    tierSummary: tierSummary,
  );
}

/// ─── Diagnóstico de fuentes (mejora 8 + v2.0 §9) ───────────────────────────
/// Ping por región con latencia, fuentes obtenidas, PROVEEDORES que llenaron
/// y CAPAS usadas: Ajustes → «Diagnóstico de fuentes» muestra qué está vivo,
/// con qué latencia y desde qué capa.
Future<List<RegionHealth>> diagnoseRegions() async {
  const blocks = [
    ('VE', 'Venezuela'),
    ('CO', 'Colombia'),
    ('MX', 'México'),
    ('BR', 'Brasil'),
    ('EU', 'Euro BCE'),
    ('CR', 'Cripto'),
  ];
  final out = <RegionHealth>[];
  await Future.wait(
    blocks.map((b) async {
      final sw = Stopwatch()..start();
      int count = 0;
      String? error;
      final providers = <String>{};
      final tiers = <String, int>{};
      try {
        final (sources, errs, provs) = switch (b.$1) {
          'VE' => await _veBlock(),
          'CO' => await _coBlock(),
          'MX' => await _mxBlock(),
          'BR' => await _brBlock(),
          'EU' => await _eurBlock(),
          _ => await _cryptoBlock(),
        };
        // Las claves internas (puente de derivación) no son fuentes reales.
        sources.removeWhere((k, _) => k.startsWith('__'));
        count = sources.length;
        providers.addAll(provs);
        for (final e in sources.values) {
          tiers['${e.tierUsed}'] = (tiers['${e.tierUsed}'] ?? 0) + 1;
        }
        if (count == 0 && errs.isNotEmpty) error = errs.first;
      } catch (e) {
        error = '$e';
      }
      sw.stop();
      out.add(
        RegionHealth(
          code: b.$1,
          label: b.$2,
          ok: count > 0,
          sources: count,
          latencyMs: sw.elapsedMilliseconds,
          error: error,
          providers: providers.toList(),
          tierSummary: tiers,
        ),
      );
    }),
  );
  out.sort((a, b) => a.code.compareTo(b.code));
  return out;
}

class RegionHealth {
  final String code;
  final String label;
  final bool ok;
  final int sources;
  final int latencyMs;
  final String? error;

  /// v2.0 (§9 Diagnóstico): proveedores que llenaron la región y conteo de
  /// fuentes por capa usada.
  final List<String> providers;
  final Map<String, int> tierSummary;
  const RegionHealth({
    required this.code,
    required this.label,
    required this.ok,
    required this.sources,
    required this.latencyMs,
    this.error,
    this.providers = const [],
    this.tierSummary = const {},
  });
}
