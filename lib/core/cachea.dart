/// ─── Cálculo Cashea (v44: niveles reales + calendario) ─────────────────
/// Utilidad que depende del PAÍS: Cashea es un BNPL con red propia en
/// Venezuela y SOLO se ofrece ahí. La disponibilidad NO se decide aquí ni
/// en condicionales dispersos por la UI — vive en el punto único de la
/// regla país (kCountryUtilities en core/currencies.dart: quien pregunta
/// es `countryHas(país, CountryUtility.cashea)`).
library;

class CacheaLevel {
  const CacheaLevel({required this.name, required this.initialPct, required this.maxQuotas});
  final String name;
  final int initialPct;
  final int maxQuotas;
}

const List<CacheaLevel> kCacheaLevels = <CacheaLevel>[
  CacheaLevel(name: 'Nivel 1', initialPct: 60, maxQuotas: 3),
  CacheaLevel(name: 'Nivel 2', initialPct: 50, maxQuotas: 3),
  CacheaLevel(name: 'Nivel 3', initialPct: 40, maxQuotas: 3),
  CacheaLevel(name: 'Nivel 4', initialPct: 40, maxQuotas: 6),
  CacheaLevel(name: 'Nivel 5', initialPct: 40, maxQuotas: 9),
  CacheaLevel(name: 'Nivel 6', initialPct: 40, maxQuotas: 12),
];

const List<int> kCacheaQuotas = <int>[3, 6, 9, 12];

class CacheaQuote {
  const CacheaQuote({required this.total, required this.initialPct, required this.quotas});
  final double total;
  final int initialPct;
  final int quotas;

  double get initial => total * initialPct / 100;
  double get remaining => total - initial;
  double get quota => remaining / quotas;
  double get totalWithInterest => total;
  int get payments => quotas + 1;

  List<({String label, double amount, int daysFromNow})> get schedule => [
    (label: 'Pago inicial', amount: initial, daysFromNow: 0),
    for (var i = 1; i <= quotas; i++)
      (label: 'Cuota $i', amount: quota, daysFromNow: i * 14),
  ];
}

CacheaQuote? cacheaQuote({required double total, required int initialPct, required int quotas}) {
  if (!total.isFinite || total <= 0) return null;
  if (initialPct < 0 || initialPct > 100) return null;
  if (quotas < 1) return null;
  return CacheaQuote(total: total, initialPct: initialPct, quotas: quotas);
}
