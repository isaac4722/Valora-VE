/// ─── Parsers puros de proveedores (sin red, sin dio) ────────────────────────
/// Fase 2 (núcleo de tasas): el conocimiento de FORMATO de cada proveedor
/// vive UNA sola vez y sin dependencia de transporte. Los consume la
/// cascada (`board.dart`, con dio) Y el worker de background
/// (`workmanager_service_vm.dart`, con dart:io) — antes el worker traía su
/// propia copia mínima de los parses de DolarAPI/DolarVZLA/CalculaYa y el
/// formato podía derivar entre las dos vías.
///
/// PURAS por contrato: tolerantes al borde de red (nunca `as` que lance),
/// verificadas contra payloads reales en `test/board_test.dart` y
/// `test/v2_rates_test.dart`.
library;

import 'package:valorave/core/models.dart';

/// Sella un valor crudo como [RateEntry] (null si no es positivo/finito).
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

/// Punto medio compra/venta (o fix/valor/promedio) de una cotización
/// DolarAPI-like. Tolerante: un proveedor que mande el valor como String no
/// aborta el bloque (v46 COD-A2 — antes un cast crudo `as num?` perdía
/// ves-bcv y eur-ves-oficial JUNTAS).
double midQuote(dynamic q) {
  if (q is! Map) return 0;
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

/// Aplana una respuesta a filas Map (lista → sus Maps; objeto → una fila;
/// otra cosa → vacío).
List<Map<String, dynamic>> asRows(dynamic v) => v is List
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

/// Superfinanciera (datos.gov.co 32sa-8pi3): [{"valor":"3109.3",
/// "vigenciadesde":"2026-09-15T00:00:00.000"}] — la TRM oficial colombiana.
RateEntry? parseTrmGob(dynamic v) {
  final row = asRows(v).firstOrNull;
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

// ─── Parsers CAPA 1 y P2P (v2.0 · puros, verificados en vivo 18/12/2026) ──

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

/// DolarAPI VE `v1/dolares` / `v1/euros` (Capa 3): lista de cotizaciones con
/// `fuente` («oficial»/«paralelo») y `promedio`. Solo la arista OFICIAL
/// entra (v50: la fuente «paralelo» se retiró) y el parseo es tolerante al
/// borde de red. Fase 2: antes este formato vivía inline DOS veces — en la
/// cascada (`_veBlock`) y en el worker de background — con el mismo
/// conocimiento duplicado.
RateEntry? parseDolarApiOficial(dynamic v) {
  if (v is! List) return null;
  for (final row in v.whereType<Map>()) {
    if ('${row['fuente'] ?? ''}' != 'oficial') continue;
    final e = SourceEntryX.entry(
      numOrNull(row['promedio']),
      sOfN(row['fechaActualizacion']),
    );
    if (e != null) return e;
  }
  return null;
}
