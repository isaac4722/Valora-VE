/// ─── ValoraVE · Analítica pura (§3.2 + §4) ─────────────────────────────────
/// Proyección de precios, inflación personal, timeline de tasas, devaluación,
/// totales de carrito, vuelto y estadísticas de tiendas.
/// Todo puro: sin IO, testeable sin red ni Hive.
library;

import 'package:decimal/decimal.dart';

import 'currencies.dart';
import 'fmt.dart'; // fold()
import 'models.dart';

const double kTargetEps = 0.005; // tolerancia de meta (§9.4 TARGET_EPS)

/// v66 (orden del dueño · «el módulo de Lista no carga»): el motor Decimal
/// parsea doubles con Decimal.parse(…) — un double NO FINITO (inf/NaN)
/// lanzaba FormatException DENTRO del build y mataba la pantalla entera
/// (reproducido: precio o tasa no finita → Lista muere, «no carga»). La
/// filosofía de la app es «nunca lanza» en cada parser (parseLocaleNum,
/// CurrencyX.from, fmtNum ya degradan) — el dinero exacto hace lo mismo:
/// no finito → 0, la línea/tasa corrupta queda sin medir y el RESTO del
/// carrito sigue sumando. La puerta de entrada real: divisiones double
/// (x / 0 → inf) de tasas derivadas o datos viejos de Hive/relay.
Decimal _decOf(double v) =>
    v.isFinite ? Decimal.parse(v.toString()) : Decimal.zero;

/// Dinero exacto simple: toUSD del web (rate<=0 → 0).
double toUSD(double amount, double rate) {
  if (rate <= 0) return 0;
  return amount / rate;
}

/// cartTotals del web (§3.2): total == subtotal siempre en
/// compras nuevas. [usdOf] normaliza cada moneda a USD (motor activo).
/// Dinero exacto (§3.2 decimal.js): la suma se hace con Decimal y se
/// redondea a 6 decimales solo al salir (los USD normalizados pueden
/// necesitar 4+ decimales para el precio por unidad).
({double totalUSD, Map<String, double> byCurrency, int units}) cartTotals(
  List<CartItem> cart,
  double Function(Currency c) usdOf,
) {
  final byCurrency = <String, Decimal>{};
  var totalUSD = Decimal.zero;
  var units = 0;
  for (final item in cart) {
    // v66: precio no finito → línea 0 (el ítem se pinta «—» con fmtNum,
    // jamás tumba el build).
    final line = Decimal.fromInt(item.quantity) * _decOf(item.price);
    byCurrency[item.currency] =
        (byCurrency[item.currency] ?? Decimal.zero) + line;
    final c = CurrencyX.from(item.currency);
    final u = usdOf(c);
    // v66: tasa no finita (inf de una derivada x/0) → sin medir en USD,
    // mismo bacheo que u <= 0 (el ítem sigue contando en su divisa).
    if (u.isFinite && u > 0) {
      totalUSD += (line / Decimal.parse(u.toString())).toDecimal();
    }
    units += item.quantity;
  }
  return (
    totalUSD: (totalUSD.toDouble() * 1e6).roundToDouble() / 1e6,
    byCurrency: byCurrency.map(
      (k, v) => MapEntry(k, (v.toDouble() * 1e6).roundToDouble() / 1e6),
    ),
    units: units,
  );
}

/// Vuelto (§3.2 computeChange): {paid, diff, missing, change}.
/// Pagó en USD y/o Bs; la cuenta en Bs con la tasa activa.
/// División/multiplicación con Decimal para no arrastrar el error binario.
({double paid, double diff, double missing, double change}) computeChange({
  required double totalBS,
  required double paidUSD,
  required double paidBS,
  required double rate,
}) {
  // v66: tasa no finita → mismo bacheo que rate <= 0 (sin tasa viva no se
  // mide el vuelto; jamás lanza).
  if (!rate.isFinite || rate <= 0) {
    return (paid: paidUSD + paidBS, diff: 0, missing: 0, change: 0);
  }
  final r = Decimal.parse(rate.toString());
  // v66: montos no finitos → 0 (misma degradación honesta del carrito).
  final totalUsd = (_decOf(totalBS) / r).toDecimal();
  final paidTotal =
      _decOf(paidUSD) + (_decOf(paidBS) / r).toDecimal();
  final diff = paidTotal - totalUsd;
  if (diff < Decimal.zero) {
    return (
      paid: paidTotal.toDouble(),
      diff: diff.toDouble(),
      missing: -diff.toDouble(),
      change: 0,
    );
  }
  return (
    paid: paidTotal.toDouble(),
    diff: diff.toDouble(),
    missing: 0,
    change: (diff * r).toDouble(),
  );
}

// ─── Precios: variación y proyección ───────────────────────────────────────

/// % de variación entre dos precios (>0 subió).
double priceVariation(double from, double to) {
  if (from <= 0) return 0;
  return (to / from - 1) * 100;
}

/// Variación total del historial (primero vs último).
double totalVariation(List<PriceRecord> records) {
  if (records.length < 2) return 0;
  return priceVariation(records.first.price, records.last.price);
}

// B3 (Fase 5 · Informe 2): predictPrice (+dampPhi), vesRateTimeline,
// vesDevaluation, storeStats y findSimilarStore se retiraron — sin
// consumidor en lib/ (solo sus tests propios). priceVariation y
// totalVariación SIGUEN VIVOS (ficha de producto).

/// Precio en Bs del record con la tasa que usó al registrarse.
double recordPriceBS(PriceRecord r) =>
    r.currency == 'VES' ? r.originalPrice : (r.rate > 0 ? r.price * r.rate : 0);

// ─── Metas de precio (§9.4) ────────────────────────────────────────────────

/// Estado de la meta del producto vs su último record en USD.
/// TARGET_EPS=0.005: bajo meta si last < target*(1-eps).
({bool met, double? pct}) computeTargetInfo(Product p) {
  final last = p.latestRecord;
  if (p.targetPrice == null || last == null || p.targetPrice! <= 0) {
    return (met: false, pct: null);
  }
  final pct = priceVariation(p.targetPrice!, last.price);
  return (met: last.price < p.targetPrice! * (1 - kTargetEps), pct: pct);
}

// ─── Tiendas (§4 stores.ts, tienda derivada pura) ──────────────────────────

/// Clave de normalización: NFD→lower→[^a-z0-9]→espacio (fold incluido).
String normalizeStoreKey(String s) {
  final folded = fold(s.trim().toLowerCase());
  return folded.replaceAll(RegExp(r'[^a-z0-9]'), ' ').trim();
}

/// Iniciales para el avatar (máx 2 letras).
String storeInitials(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w[0].toUpperCase())
      .join();
  return words.isEmpty ? 'TI' : words;
}

/// Clave de tienda para agrupados y comparadores: recorte de espacios y
/// vacío → «Sin tienda» (D6 · Fase 3 — la métrica con la que ya agrupaban
/// el resumen mensual de Inicio y el comparador de precios de Productos).
String storeKeyOf(String? store) {
  final t = (store ?? '').trim();
  return t.isEmpty ? 'Sin tienda' : t;
}

/// Agrupado de compras por tienda — UNA pieza para los resúmenes y
/// reportes (Inicio mensual · Estado de cuenta · Constancia PDF; D6 ·
/// Fase 3 del Informe 2). [valueOf] conserva la MÉTRICA de cada vista
/// (paidUSD en Inicio · totalUSD en los documentos — decisión E9) y
/// [keyOf] su normalización de clave: por defecto la clave tal cual con
/// null → «Sin tienda» (documentos); Inicio pasa [storeKeyOf].
/// Devuelve las entradas ORDENADAS por gasto ↓, como todas las vistas.
List<MapEntry<String, double>> groupPurchasesByStore(
  Iterable<Purchase> purchases, {
  required double Function(Purchase p) valueOf,
  String Function(String? store)? keyOf,
}) {
  final byStore = <String, double>{};
  for (final p in purchases) {
    final k = keyOf?.call(p.store) ?? (p.store ?? 'Sin tienda');
    byStore[k] = (byStore[k] ?? 0) + valueOf(p);
  }
  return byStore.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
}
