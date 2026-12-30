/// ─── ValoraVE · Monedas, fuentes de tasa y motor de conversión ─────────────
/// Capa de DOMINIO. USD es el puente de todas las conversiones indirectas;
/// EUR resuelve con la mejor arista viva de su familia (oficial ↔ oficial,
/// mercado ↔ mercado). Puerto fiel de currencies.ts (web v15) con la
/// corrección §12.1 del spec actualizada (v50): el promedio `ves-avg`
/// SIEMPRE se deriva localmente del promedio de los PUNTOS que el usuario
/// elige (`avgPoints`), nunca llega de red.
library;

import 'models.dart' show RateStatus;

/// Divisas del foco de producto (v5 + v23.2 cripto): VES · USD · EUR · COP ·
/// BRL · MXN · USDT. La referencia cripto entra por orden del dueño (v23.2)
/// con su iconografía propia: USDT como referencia P2P del mercado
/// venezolano. No existe ninguna otra moneda en la app.
enum Currency { usd, ves, cop, eur, brl, mxn, usdt }

/// Categoría de fuente de tasa — el SELLO dice QUÉ es la tasa (v19.0:
/// icono + palabra, no rayita de color): official 🏛 · mixed ⚖ ·
/// parallel 🛒 (mercado) · manual ✎ · usdt ₮ (P2P cripto, v2.0: la
/// referencia del mercado venezolano es USDT y NO se disfraza de
/// «Mercado» — aclara QUÉ es) · referential ⇄ (cruce sintético por
/// puente USD con fuentes oficiales bancarias, Regla 2).
enum SourceCategory {
  official,
  mixed,
  parallel,
  manual,
  usdt,
  referential,
}

/// Etiqueta corta de categoría de fuente (web CATEGORY_LABEL). v19.0: la
/// categoría paralela se lee «Mercado» (la palabra del dueño). v50: con
/// las tasas «Paralelo» retiradas por orden del dueño, la categoría
/// «Mercado» queda representada por la referencia P2P USDT y el mercado
/// COP — el sello de categoría no cambia. v2.0: USDT tiene sello PROPIO
/// (no es el paralelo tradicional: es el mercado P2P cripto) y el cruce
/// por puente USD se llama «Referencial» (NUNCA «Oficial» a secas).
extension SourceCategoryX on SourceCategory {
  String get label => switch (this) {
    SourceCategory.official => 'Oficial',
    SourceCategory.mixed => 'Promedio',
    SourceCategory.parallel => 'Mercado',
    SourceCategory.manual => 'Manual',
    SourceCategory.usdt => 'USDT',
    SourceCategory.referential => 'Referencial',
  };
}

/// Código corto seguro (el `.name` del enum puede quedar tapado por
/// extensiones; `toString().split('.')` es inmune).
String enumCode(Object e) => e.toString().split('.').last;

extension CurrencyX on Currency {
  /// Código corto ('USD').
  String get code => enumCode(this).toUpperCase();
  String get symbol => switch (this) {
    Currency.usd => r'$',
    Currency.ves => 'Bs',
    Currency.eur => '€',
    Currency.brl => r'R$',
    // ₮ vive en Inter y JetBrainsMono (verificado cmap 21/11/2026);
    // los iconos de bandera van PINTADOS (no dependen de la fuente).
    Currency.usdt => '₮',
    _ => code,
  };
  String get label => switch (this) {
    Currency.usd => 'Dólar',
    Currency.ves => 'Bolívar',
    Currency.cop => 'Peso colombiano',
    Currency.eur => 'Euro',
    Currency.brl => 'Real',
    Currency.mxn => 'Peso mexicano',
    Currency.usdt => 'Tether',
  };

  /// Decimales por defecto al mostrar montos (COP 0, resto 2).
  int get decimals => this == Currency.cop ? 0 : 2;

  static final Map<String, Currency> _byCode = {
    for (final c in Currency.values) enumCode(c).toUpperCase(): c,
  };

  /// Parser tolerante: id desconocido/nulo → USD (nunca lanza).
  static Currency from(String? s) => _byCode[s?.toUpperCase()] ?? Currency.usd;

  /// Orden canónico del foco: VES · USD · EUR · COP · BRL · MXN · USDT.
  static List<Currency> get focus => [
    Currency.ves,
    Currency.usd,
    Currency.eur,
    Currency.cop,
    Currency.brl,
    Currency.mxn,
    Currency.usdt,
  ];

  /// Foco sin USD (para selects donde el dólar no compite).
  static List<Currency> get focusMain =>
      focus.where((c) => c != Currency.usd).toList();

  /// Orden respetando la preferencia del usuario (v13): las elegidas
  /// primero en su orden, las que falten al final en orden canónico.
  /// Devuelve SIEMPRE las 7 divisas y purga duplicados/extraños.
  static List<Currency> focusOrder(List<String>? userOrder) {
    if (userOrder == null || userOrder.isEmpty) return focus;
    final valid = userOrder
        .map((s) => _byCode[s.toUpperCase()])
        .whereType<Currency>()
        .toSet()
        .toList();
    final rest = focus.where((c) => !valid.contains(c)).toList();
    return [...valid, ...rest];
  }
}

/// Países con tablero propio (default VE).
enum Country { VE, CO, BR, MX, US }

extension CountryX on Country {
  String get code => enumCode(this);
  String get label => switch (this) {
    Country.VE => 'Venezuela',
    Country.CO => 'Colombia',
    Country.BR => 'Brasil',
    Country.MX => 'México',
    Country.US => 'Global / USD',
  };
  Currency get currency => switch (this) {
    Country.VE => Currency.ves,
    Country.CO => Currency.cop,
    Country.BR => Currency.brl,
    Country.MX => Currency.mxn,
    Country.US => Currency.usd,
  };

  /// Fuentes protagonistas del país (héroe + cinta «Mi país»). v50: sin
  /// «Paralelo» (retirada por orden del dueño) — el mercado vive en la
  /// referencia P2P USDT y el promedio del usuario.
  List<String> get featured => switch (this) {
    Country.VE => ['ves-bcv', 'ves-avg', 'usdt-ves'],
    Country.CO => ['cop-trm', 'cop-market'],
    Country.BR => ['brl-br'],
    Country.MX => ['mxn-banxico'],
    Country.US => ['ves-bcv', 'cop-trm', 'brl-br', 'mxn-banxico'],
  };

  /// Fuente EUR preferida del país (setCountry del web §2.1).
  String get eurSource => switch (this) {
    Country.VE => 'eur-ves-oficial',
    Country.CO => 'eur-cop',
    Country.BR => 'eur-brl',
    _ => 'eur-ves-oficial',
  };

  /// Extras regionales de la calculadora de sueldo (Inicio).
  List<Currency> get extras => switch (this) {
    Country.VE => const [Currency.cop, Currency.brl],
    Country.CO => const [Currency.usd],
    _ => const [],
  };

  static final Map<String, Country> _byCode = {
    for (final c in Country.values) enumCode(c): c,
  };

  /// Parser tolerante: id inválido/nulo → VE (nunca lanza).
  static Country from(String? s) => _byCode[s?.toUpperCase()] ?? Country.VE;
}

/// Fase 2 · Regla país — punto ÚNICO de utilidades por país. Las divisas,
/// el conversor y el catálogo de tasas son GLOBALES (todos los países ven
/// lo mismo); esto declara lo que DEPENDE del país. Nada de condicionales
/// de país dispersos por la UI: se pregunta aquí.
enum CountryUtility {
  /// Cashea (lib/core/cachea.dart): BNPL con red propia — solo Venezuela.
  cashea,

  /// Arista EUR oficial del ticker del shell («Bs/EUR») — solo Venezuela
  /// (el euro oficial del BCV es la publicación VE).
  eurOficialTicker,
}

/// Qué países tienen cada utilidad. Añadir un país a una utilidad es
/// editar ESTE mapa — ningún otro sitio.
const Map<CountryUtility, Set<Country>> kCountryUtilities = {
  CountryUtility.cashea: {Country.VE},
  CountryUtility.eurOficialTicker: {Country.VE},
};

/// ¿El país tiene la utilidad? (la única puerta de la regla país).
bool countryHas(Country country, CountryUtility utility) =>
    kCountryUtilities[utility]?.contains(country) ?? false;

/// v60 (orden del dueño · criterios del selector): ¿el MERCADO de esta
/// divisa promedia sus tasas? No es una exclusión rígida — el contexto de
/// cada mercado define el uso del promedio:
/// · Venezuela SÍ: el promedio BCV+USDT responde a una necesidad del
///   mercado local (sigue siendo una fuente elegible de VES).
/// · Colombia NO: no se suele promediar la tasa oficial (TRM) con la del
///   mercado — así que el promedio COP nunca alimenta los cruces de par.
bool marketAverages(Currency c) => c == Currency.ves;

/// Fase 2 · Tabla ÚNICA del puente EUR→USD (Regla 1 del tablero y Regla 2
/// del referencial): cada arista VIVA de la familia EUR se empareja con su
/// gemela OFICIAL en USD de la misma familia (euro oficial con Dólar BCV ·
/// TRM · PTAX — nunca se mezcla con mercado) para derivar cuánto USD vale
/// 1 EUR: usdDerived = par / r. Antes la tabla vivía TRES veces (usdDerived,
/// resolveEur y el tablero de board.dart) y podía derivar entre copias.
const Map<String, String> kEurUsdPairs = {
  'eur-ves-oficial': 'ves-bcv',
  'eur-cop': 'cop-trm',
  'eur-brl': 'brl-br',
};

/// Fuente de tasa: 1 {base} = rate {quote}.
class RateSource {
  final String id;
  final Currency currency;
  final String label;
  final String detail;
  final Currency base, quote;

  /// live (de red) · derived (ves-avg) · manual (del usuario).
  final bool live;
  final SourceCategory category;

  const RateSource(
    this.id,
    this.currency,
    this.label,
    this.detail,
    this.base,
    this.quote, {
    this.live = true,
    this.category = SourceCategory.official,
  });


  /// Nombre corto sin la dirección ambigua («Oficial a Bs» → «Oficial»,
  /// «a COP» → «COP»). v36 (F6): la dirección se escribe aparte con los
  /// códigos ISO 4217 (`USD → VES`), no dentro del nombre de la fuente.
  String get shortLabel {
    if (currency != Currency.eur) return label;
    return label
        .replaceAll(RegExp(r'^a\s+'), '')
        .replaceAll(RegExp(r'\s+a\s+Bs$'), '');
  }

  /// Dirección explícita de la arista con códigos ISO 4217: `USD → VES`.
  String get pairCode => '${base.code} → ${quote.code}';

  static const all = <RateSource>[
    // VES — v50 (orden del dueño): sin «Paralelo» (VES y EUR). La única
    // tasa oficial del bolívar es el Dólar BCV; el mercado vive en la
    // referencia P2P USDT y el promedio que el usuario arma con sus puntos.
    RateSource(
      'ves-bcv',
      Currency.ves,
      // v50 (rebranding del dueño): «Dólar BCV», no «BCV» a secas — dice
      // QUÉ es la tasa (el dólar publicado por el Banco Central).
      'Dólar BCV',
      'Oficial · Banco Central de Venezuela',
      Currency.usd,
      Currency.ves,
    ),
    RateSource(
      'ves-avg',
      Currency.ves,
      'Promedio',
      // v50: el promedio ya NO es (BCV+paralelo)/2 — el usuario elige los
      // puntos a promediar (editor en la hoja de fuentes / Ajustes).
      'Promedia las tasas que elijas',
      Currency.usd,
      Currency.ves,
      live: false,
      category: SourceCategory.mixed,
    ),
    RateSource(
      'ves-manual',
      Currency.ves,
      'Manual',
      'Tu propia tasa en VES por USD',
      Currency.usd,
      Currency.ves,
      live: false,
      category: SourceCategory.manual,
    ),
    // COP
    RateSource(
      'cop-trm',
      Currency.cop,
      'TRM',
      'Superfinanciera',
      Currency.usd,
      Currency.cop,
    ),
    RateSource(
      'cop-market',
      Currency.cop,
      'Mercado',
      'DolarAPI Colombia',
      Currency.usd,
      Currency.cop,
      category: SourceCategory.parallel,
    ),
    // v2.0 (Regla 4): promedio COP derivado LOCALMENTE (TRM + mercado)/2 —
    // jamás llega de red aunque un proveedor publique un campo «promedio»
    // (§12.1 reforzada). Solo cuentan los operandos con valor > 0.
    RateSource(
      'cop-avg',
      Currency.cop,
      'Promedio',
      'Promedia TRM y Mercado',
      Currency.usd,
      Currency.cop,
      live: false,
      category: SourceCategory.mixed,
    ),
    RateSource(
      'cop-manual',
      Currency.cop,
      'Manual',
      'Tu propia tasa en COP por USD',
      Currency.usd,
      Currency.cop,
      live: false,
      category: SourceCategory.manual,
    ),
    // BRL
    RateSource(
      'brl-br',
      Currency.brl,
      'Brasil',
      'Cotización oficial de Brasil',
      Currency.usd,
      Currency.brl,
    ),
    RateSource(
      'brl-manual',
      Currency.brl,
      'Manual',
      'Tu propia tasa en BRL por USD',
      Currency.usd,
      Currency.brl,
      live: false,
      category: SourceCategory.manual,
    ),
    // MXN
    RateSource(
      'mxn-banxico',
      Currency.mxn,
      'Banxico',
      'Banco de México',
      Currency.usd,
      Currency.mxn,
    ),
    RateSource(
      'mxn-manual',
      Currency.mxn,
      'Manual',
      'Tu propia tasa en MXN por USD',
      Currency.usd,
      Currency.mxn,
      live: false,
      category: SourceCategory.manual,
    ),
    // EUR: aristas emparejadas (familia misma fuente). v50: sin «Paralelo
    // a Bs» — la arista oficial es la única EUR→VES.
    RateSource(
      'eur-ves-oficial',
      Currency.eur,
      'Oficial a Bs',
      'EUR Oficial a Bs · Dólar BCV',
      Currency.eur,
      Currency.ves,
    ),
    RateSource(
      'eur-cop',
      Currency.eur,
      'a COP',
      'EUR a COP · DolarAPI Colombia',
      Currency.eur,
      Currency.cop,
    ),
    RateSource(
      'eur-brl',
      Currency.eur,
      'a BRL',
      'EUR a BRL · Brasil',
      Currency.eur,
      Currency.brl,
    ),
    // v2.0 (Regla 1): arista EUR↔USD del Banco Central Europeo (vía
    // Frankfurter, 1 USD = X EUR). Da al euro un puente DIRECTO oficial
    // que no depende de la familia VES/COP/BRL — y alimenta los cruces
    // oficial-referenciales del puente USD (Regla 2).
    RateSource(
      'eur-usd',
      Currency.eur,
      'Euro BCE',
      'Banco Central Europeo',
      Currency.usd,
      Currency.eur,
    ),
    // USDT (v23.2): la referencia P2P del mercado venezolano es la arista
    // DIRECTA usdt→Bs; el precio global del tether es la arista usdt→USD.
    // v2.0: categoría propia «usdt» — NO es el paralelo tradicional
    // retirado (v50); es el mercado P2P cripto y se nombra como tal.
    RateSource(
      'usdt-ves',
      Currency.usdt,
      'USDT',
      'Referencia P2P · mercado local',
      Currency.usdt,
      Currency.ves,
      category: SourceCategory.usdt,
    ),
    RateSource(
      'usdt-usd',
      Currency.usdt,
      'Global',
      'Precio global del tether',
      Currency.usdt,
      Currency.usd,
      category: SourceCategory.usdt,
    ),
    RateSource(
      'usdt-manual',
      Currency.usdt,
      'Manual',
      'Tu propia tasa en Bs por USDT',
      Currency.usdt,
      Currency.ves,
      live: false,
      category: SourceCategory.manual,
    ),
    // v42: EUR también tiene su arista manual. Antes el euro dependía de
    // una arista VIVA emparejada (oficial/paralelo) y, sin red ni datos
    // guardados, los 12 pares con EUR quedaban sin tasa. Con «1 EUR = X USD»
    // el usuario completa el puente a mano y toda la matriz vuelve a rondar.
    RateSource(
      'eur-manual',
      Currency.eur,
      'Manual',
      'Tu propia tasa en USD por EUR',
      Currency.eur,
      Currency.usd,
      live: false,
      category: SourceCategory.manual,
    ),
  ];

  static final Map<String, RateSource> byId = {for (final s in all) s.id: s};

  /// El store RECHAZA ids desconocidos (setRateBoard del web §2.1): una
  /// respuesta vieja con fuentes retiradas nunca entra al estado.
  static RateSource? of(String? id) =>
      id == null ? null : byId[id] ?? (id == 'usd' ? _usd : null);

  static const RateSource _usd = RateSource(
    'usd',
    Currency.usd,
    'Dólar',
    'Referencia',
    Currency.usd,
    Currency.usd,
  );

  static List<RateSource> sourcesFor(Currency c) =>
      all.where((s) => s.currency == c).toList();

  /// v15 oficiales por defecto (§1.10 DEFAULT_RATE_SOURCE).
  static const Map<Currency, String> defaultSource = {
    Currency.usd: 'usd',
    Currency.ves: 'ves-bcv',
    Currency.cop: 'cop-trm',
    Currency.eur: 'eur-ves-oficial',
    Currency.brl: 'brl-br',
    Currency.mxn: 'mxn-banxico',
    Currency.usdt: 'usdt-ves',
  };

  /// ¿El id es válido para esta divisa (con fallback al default)?
  static String validSourceId(Currency c, String? id) {
    if (id == null) return defaultSource[c]!;
    final s = of(id);
    return (s != null && s.currency == c) ? s.id : defaultSource[c]!;
  }
}

/// Nombres cortos del grupo de fuentes en el Conversor (v15, sin repetir
/// palabras). v50: «Dólar BCV» (rebranding del dueño — nunca «BCV» solo) y
/// sin las fuentes Paralelo retiradas. v19.0: sin la pseudo-fuente «usd» —
/// 1 USD = 1 USD es obvio y no compite (orden del dueño): el dólar es el
/// puente de la app, no una fuente elegible.
const Map<String, String> convSourceNames = {
  'ves-bcv': 'Dólar BCV',
  'ves-avg': 'Promedio',
  'ves-manual': 'Manual',
  'cop-trm': 'TRM',
  'cop-market': 'Mercado',
  'cop-avg': 'Promedio',
  'cop-manual': 'Manual',
  'brl-br': 'Real',
  'brl-manual': 'Manual',
  'mxn-banxico': 'Banxico',
  'mxn-manual': 'Manual',
  'eur-ves-oficial': 'EUR Oficial',
  'eur-cop': 'EUR a COP',
  'eur-brl': 'EUR a BRL',
  'eur-usd': 'Euro BCE',
  'usdt-ves': 'USDT',
  'usdt-usd': 'Tether global',
  'usdt-manual': 'Manual',
  'eur-manual': 'Manual',
};

/// Plan de conversión (ConversionPlan del web v15): la tasa efectiva, la
/// ruta legible (`path` = divisas para las banderas), las fuentes usadas y
/// [direct] — true SOLO cuando el par tiene arista directa definida (la
/// «Tasa directa» del conversor); puente EUR y vía dólar son puentes.
class ConversionPlan {
  final double rate;
  final List<Currency> path;
  final List<String> sourceIds;
  final bool direct;

  const ConversionPlan({
    required this.rate,
    required this.path,
    required this.sourceIds,
    this.direct = false,
  });
}

/// Cruce OFICIAL-REFERENCIAL (Regla 2 v2.0): conversión sintética entre dos
/// divisas no-USD usando el dólar como PUENTE y SOLO fuentes oficiales
/// bancarias. Denominación estricta: JAMÁS se llama «Oficial» a secas —
/// es «Oficial Referencial · puente USD». El estatus del cruce es el PEOR
/// de sus dos operandos (Regla 2.4).
class ReferentialCross {
  /// 1 [from] = rate [to].
  final double rate;

  /// Peor estatus de los dos operandos oficiales.
  final RateStatus status;

  /// Fuente oficial del lado origen ("usd" si es USD).
  final String fromSource;

  /// Fuente oficial del lado destino.
  final String toSource;

  const ReferentialCross({
    required this.rate,
    required this.status,
    required this.fromSource,
    required this.toSource,
  });

  /// Etiqueta honesta de la UI (Regla 2.1: nunca «Oficial» solo).
  String get label => 'Oficial Referencial · puente USD';
}

/// Opción de tasa REFERENCIAL DE PAR (v59 · Regla 2 bis): para pares SIN
/// conversión directa por API, un TIPO de tasa cruzado por el puente USD —
/// la tasa del par tal cual, sin desglosar las patas del dólar. Solo
/// existen los tipos que AMBAS divisas pueden alimentar.
class PairRateOption {
  /// Tinta de la fila: oficial verde · mercado rojo · promedio ámbar.
  final SourceCategory category;

  /// 1 [from] = rate [to] — la tasa del PAR (puente USD ya resuelto).
  final double rate;

  /// Fuente del lado origen (lo que se selecciona al elegirla).
  final String fromSourceId;

  /// Fuente del lado destino.
  final String toSourceId;

  /// Nombre corto del tipo: «Oficial Referencial» · «Mercado
  /// Referencial» · «Promedio Referencial» (nunca «Oficial» a secas).
  final String label;

  const PairRateOption({
    required this.category,
    required this.rate,
    required this.fromSourceId,
    required this.toSourceId,
    required this.label,
  });
}

/// D2 (Fase 3 · Informe 2): promedio de operandos VIVOS — la regla que
/// comparten `ves-avg` (v50: los PUNTOS que el usuario eligió) y `cop-avg`
/// (v2.0 Regla 4: TRM + mercado): cuentan SOLO los operandos con valor
/// > 0; sin operandos vivos devuelve 0 — el promedio no inventa cifras
/// (v60/GF-A3: la regla cuenta operandos, NO exige ambos).
double avgOfLiveOperands(List<double> operands) {
  final vivos = [for (final v in operands) if (v > 0) v];
  if (vivos.isEmpty) return 0;
  return vivos.reduce((a, b) => a + b) / vivos.length;
}

/// Contexto de tasas resuelto (vivas + derivadas + manuales) y el motor de
/// conversión: arista directa · puente USD · EUR VISIBLE con resolveEur.
class RateContext {
  final Map<String, double> rates; // por id de fuente
  final Map<Currency, String> selected;

  /// v50: PUNTOS del promedio del usuario (`ves-avg`) — ids de fuentes VES
  /// a promediar (Dólar BCV · USDT · Manual). Si viene vacío usa el
  /// default ['ves-bcv', 'usdt-ves'] (calibrado en Settings.fromJson).
  final List<String> avgPoints;

  /// v42: tasas manuales de PAR («COP/VES» = 1 COP en VES). Se consultan
  /// ANTES que las aristas vivas: si el usuario fijó un cruce, ese manda
  /// para ese par (y su inverso se deriva).
  final Map<String, double> manualPairs;

  /// v2.0: estatus por fuente (id → RateStatus.code) para propagar el PEOR
  /// estado en los cruces oficial-referenciales (Regla 2.4). Vacío = sin
  /// estatus declarado (todo se asume ok — compatibilidad con tests).
  final Map<String, String> entryStatus;

  const RateContext({
    required this.rates,
    required this.selected,
    this.avgPoints = const ['ves-bcv', 'usdt-ves'],
    this.manualPairs = const {},
    this.entryStatus = const {},
  });

  /// Tasa manual del par [from]→[to], o su inversa si el usuario guardó
  /// el cruce al revés. null = no hay manual para ese cruce.
  double? manualPair(Currency from, Currency to) {
    if (from == to) return null;
    final d = manualPairs['${from.code}/${to.code}'];
    if (d != null && d > 0) return d;
    final i = manualPairs['${to.code}/${from.code}'];
    if (i != null && i > 0) return 1 / i;
    return null;
  }

  double rate(String sourceId) => rates[sourceId] ?? 0;
  String sel(Currency c) => selected[c] ?? RateSource.defaultSource[c] ?? '';

  /// Tasa activa de la divisa (fuente seleccionada; live/derived/manual).
  double activeRate(Currency c) {
    if (c == Currency.usd) return 1;
    final id = sel(c);
    final def = RateSource.of(id);
    if (def?.category == SourceCategory.manual) return rate(id);
    if (id == 'ves-avg') return avgVes(); // SIEMPRE derivado, nunca de red
    // v63 (GF-A3): mismo trato para el promedio COP — el contexto
    // histórico (Ayer/Fecha) no siembra la clave y sin esto el «Promedio»
    // de COP moría en «sin tasa» aunque TRM/Mercado tuvieran dato.
    if (id == 'cop-avg') return avgCop(); // SIEMPRE derivado, nunca de red
    return rate(id);
  }

  /// `ves-avg` derivado local (v50): el PROMEDIO de los puntos que el
  /// usuario eligió (`avgPoints` — p. ej. Dólar BCV + USDT), contando SOLO
  /// los que tienen valor > 0. Si ningún punto tiene valor, devuelve 0
  /// (el promedio no inventa cifras: sin puntos vivos no hay promedio).
  /// D2 (Fase 3): la regla de «operandos vivos» vive en
  /// [avgOfLiveOperands] — la misma pieza del promedio de COP.
  double avgVes() => avgOfLiveOperands([
    for (final id in avgPoints)
      if (id != 'ves-avg') rate(id),
  ]);

  /// `cop-avg` derivado local (v2.0 · Regla 4): (TRM + Mercado) / 2,
  /// contando SOLO los operandos con valor > 0. Si ninguno tiene valor,
  /// devuelve 0 — jamás llega de red (§12.1 reforzada).
  /// D2 (Fase 3): la regla de «operandos vivos» vive en
  /// [avgOfLiveOperands] — la misma pieza del promedio de VES.
  double avgCop() => avgOfLiveOperands([rate('cop-trm'), rate('cop-market')]);

  /// Estatus declarado de una fuente (v2.0): el del tablero vivo o `ok`
  /// cuando el contexto no declara (tests, SSE viejo).
  RateStatus statusOf(String sourceId) =>
      entryStatus.containsKey(sourceId)
      ? RateStatus.parse(entryStatus[sourceId])
      : RateStatus.ok;

  /// Tasa DERIVADA DEL DÓLAR (v2.0 · Regla 1): cuánto de la moneda objetivo
  /// equivale 1 USD, para cualquier fuente del catálogo.
  /// · Aristas `USD → X` (incl. `eur-usd` del BCE): la tasa directa.
  /// · Aristas `EUR → X`: se empareja con su gemela USD de la MISMA familia
  /// (oficial↔oficial — nunca se mezcla un euro oficial con un mercado
  /// no-USD): usdDerived = unitsPerUSD(par) / rate.
  /// · null = no hay insumos para derivarla (familia incompleta).
  double? usdDerived(String sourceId) {
    final def = RateSource.of(sourceId);
    if (def == null) return null;
    final r = rate(sourceId);
    if (r <= 0 || !r.isFinite) return null;
    if (def.base == Currency.usd) return r;
    // La referencia P2P USDT se deriva como USD-equivalente del mercado
    // (catálogo v2.0: «Directa (P2P USDT/VES)»). El tether global no.
    if (sourceId == 'usdt-ves') return r;
    // Fase 2: tabla única del puente EUR→USD (kEurUsdPairs) — la misma que
    // resolveEur y el tablero (antes un switch local duplicado).
    final pair = kEurUsdPairs[sourceId];
    if (pair != null) {
      final q = rate(pair);
      return (q > 0 && q.isFinite) ? q / r : null;
    }
    // La manual EUR→USD ES el puente: 1 USD = 1/r EUR.
    if (sourceId == 'eur-manual') return 1 / r;
    return null;
  }

  /// Cruce OFICIAL-REFERENCIAL (v2.0 · Regla 2): 1 [from] = rate [to]
  /// usando el dólar como PUENTE y SOLO fuentes oficiales bancarias
  /// (BCV · TRM · PTAX · Banxico/BCE · BCE). USD usa la identidad; USDT no
  /// tiene fuente bancaria y devuelve null (no se inventa un cruce cripto).
  /// Fórmula: rate = unitsPerUSD(to) / unitsPerUSD(from). El estatus es el
  /// PEOR de sus dos operandos (Regla 2.4).
  ReferentialCross? referentialCross(Currency from, Currency to) {
    if (from == to) return null;
    final fromU = _officialUnitsPerUsd(from);
    final toU = _officialUnitsPerUsd(to);
    if (fromU == null || fromU.$2 <= 0 || toU == null || toU.$2 <= 0) {
      return null;
    }
    return ReferentialCross(
      rate: toU.$2 / fromU.$2,
      status: RateStatus.worst([fromU.$1, toU.$1]),
      fromSource: fromU.$3,
      toSource: toU.$3,
    );
  }

  /// Opciones de tasa referencial del PAR (v59 · Regla 2 bis): los tipos de
  /// tasa que la API permite cruzar por el puente USD entre dos divisas SIN
  /// conversión directa — oficial × oficial y mercado × mercado. Cada
  /// opción trae las fuentes por pata (lo que se selecciona al elegirla)
  /// y la tasa del PAR ya resuelta. La manual de par (v42) va aparte: ya
  /// es directa.
  ///
  /// v60 (orden del dueño · criterios del selector):
  /// 1. Sin promedios forzados cuando existe tasa directa de API — si el
  ///    par tiene arista DIRECTA viva, la tasa directa manda y aquí no se
  ///    arma nada encima (la hoja de fuentes del par la sirve).
  /// 2. La evaluación contextual no es obligatoria: no se decide por país
  ///    automáticamente — cada mercado declara si promedia
  ///    ([marketAverages]) y la opción nace (o no) de ese dato.
  /// 3. Exclusión del promedio para COP a VES: Colombia no promedia
  ///    TRM+Mercado, así que el «Promedio Referencial» no existe para ese
  ///    cruce (ni para ningún cruce con pata COP).
  /// 4. El promedio BCV-USDT sigue VÁLIDO para Venezuela como fuente
  ///    elegible de VES (Dólar BCV · Promedio · USDT).
  List<PairRateOption> referentialOptions(Currency from, Currency to) {
    if (from == to) return const [];
    // Criterio 1: existe tasa directa de API para el par → nada forzado
    // encima; se devuelve vacío (nada se inventa, nada se promedia).
    final bool tieneDirectaDeApi = RateSource.all.any(
      (s) =>
          s.live &&
          ((s.base == from && s.quote == to) ||
              (s.base == to && s.quote == from)),
    );
    if (tieneDirectaDeApi) return const [];
    final out = <PairRateOption>[];

    // 1 · Oficial Referencial: bancos centrales de ambas patas (Regla 2).
    final off = referentialCross(from, to);
    if (off != null && off.rate > 0) {
      out.add(
        PairRateOption(
          category: SourceCategory.official,
          rate: off.rate,
          fromSourceId: off.fromSource,
          toSourceId: off.toSource,
          label: 'Oficial Referencial',
        ),
      );
    }

    // 2 · Mercado Referencial: el dólar informal/market de cada pata —
    // el P2P USDT (VES), el mercado DolarAPI (CO) o el tether global
    // (USDT). Sin pata de mercado, no hay fila (nada se inventa).
    final fm = _marketUnitsPerUsd(from);
    final tm = _marketUnitsPerUsd(to);
    if (fm != null && fm.$2 > 0 && tm != null && tm.$2 > 0) {
      out.add(
        PairRateOption(
          category: SourceCategory.parallel,
          rate: tm.$2 / fm.$2,
          fromSourceId: fm.$1,
          toSourceId: tm.$1,
          label: 'Mercado Referencial',
        ),
      );
    }

    // 3 · Promedio Referencial (v60): SOLO cuando AMBOS mercados promedian
    // sus tasas ([marketAverages]) — Colombia no promedia (criterio del
    // dueño), así que el cruce COP↔VES queda sin esta fila; el promedio
    // BCV-USDT de Venezuela sigue vivo como fuente de VES.
    final fa = marketAverages(from) ? _avgUnitsPerUsd(from) : null;
    final ta = marketAverages(to) ? _avgUnitsPerUsd(to) : null;
    if (fa != null && fa.$2 > 0 && ta != null && ta.$2 > 0) {
      out.add(
        PairRateOption(
          category: SourceCategory.mixed,
          rate: ta.$2 / fa.$2,
          fromSourceId: fa.$1,
          toSourceId: ta.$1,
          label: 'Promedio Referencial',
        ),
      );
    }

    return out;
  }

  /// Dólar de MERCADO de una divisa (unidades informales por USD + su
  /// fuente). VES vive en la referencia P2P USDT (v50: sin «Paralelo»),
  /// COP en el mercado DolarAPI y USDT en su precio global.
  (String, double)? _marketUnitsPerUsd(Currency c) => switch (c) {
    Currency.ves => _nonZero('usdt-ves'),
    Currency.cop => _nonZero('cop-market'),
    Currency.usdt => _nonZero('usdt-usd'),
    _ => null,
  };

  /// Promedio de la divisa (unidades por USD + su fuente), si existe.
  (String, double)? _avgUnitsPerUsd(Currency c) => switch (c) {
    Currency.ves => _avgNonZero('ves-avg', avgVes()),
    Currency.cop => _avgNonZero('cop-avg', avgCop()),
    _ => null,
  };

  (String, double)? _nonZero(String id) {
    final r = rate(id);
    return (r > 0 && r.isFinite) ? (id, r) : null;
  }

  (String, double)? _avgNonZero(String id, double v) =>
      (v > 0 && v.isFinite) ? (id, v) : null;

  /// Unidades oficiales por USD de una divisa + estatus + fuente bancaria
  /// (mapa estricto de la Regla 2.2). EUR prefiere la arista DIRECTA del BCE
  /// (`eur-usd`); si no, cae a la mejor familia oficial viva vía resolveEur
  /// (todas sus aristas emparejadas son oficiales: BCV/TRM/PTAX).
  (RateStatus, double, String)? _officialUnitsPerUsd(Currency c) {
    double? r;
    String src;
    switch (c) {
      case Currency.usd:
        return (RateStatus.ok, 1.0, 'usd');
      case Currency.ves:
        r = rate('ves-bcv');
        src = 'ves-bcv';
      case Currency.cop:
        r = rate('cop-trm');
        src = 'cop-trm';
      case Currency.brl:
        r = rate('brl-br');
        src = 'brl-br';
      case Currency.mxn:
        r = rate('mxn-banxico');
        src = 'mxn-banxico';
      case Currency.eur:
        final direct = rate('eur-usd');
        if (direct > 0) return (statusOf('eur-usd'), direct, 'eur-usd');
        // Sin arista BCE: la mejor familia oficial viva vía resolveEur
        // (sus aristas emparejadas son oficiales: BCV/TRM/PTAX).
        final eur = resolveEur();
        if (eur == null || eur.eurPerUSD <= 0) return null;
        return (statusOf(eur.edge.id), eur.eurPerUSD, eur.edge.id);
      case Currency.usdt:
        return null; // no bancario: sin cruce referencial
    }
    // Rutas VES/COP/BRL/MXN: r quedó asignado no nulo en su rama.
    if (r <= 0 || !r.isFinite) return null;
    return (statusOf(src), r, src);
  }

  /// Resuelve EUR → mejores aristas (familia emparejada EUR↔USD de la misma
  /// fuente: oficial↔BCV, cop↔TRM, brl↔oficial). v50: sin la arista
  /// «Paralelo» retirada. v2.0: la arista DIRECTA del BCE (`eur-usd`,
  /// 1 USD = X EUR) es el puente oficial sin pareja — entra en el fallback
  /// antes que la manual.
  /// Devuelve además `pairId`: la fuente USD del puente (para pintar la ruta
  /// de 4 tramos completa: EUR → local → USD → destino).
  ({double eurPerUSD, RateSource edge, String pairId})? resolveEur() {
    const fallbackOrder = [
      'eur-ves-oficial',
      'eur-brl',
      'eur-cop',
      // v2.0: la arista oficial DIRECTA del BCE.
      'eur-usd',
      // v43 (Goldfish P3): la manual del euro entra al fallback — sin
      // selección explícita, sin red, la matriz EUR vuelve a rondar.
      'eur-manual',
    ];
    // Fase 2: tabla única del puente EUR→USD (kEurUsdPairs) — la misma que
    // usdDerived y el tablero (antes un mapa local duplicado).
    for (final id in [sel(Currency.eur), ...fallbackOrder]) {
      final def = RateSource.of(id);
      if (def == null) continue;
      final r = rate(def.id);
      if (r <= 0) continue;
      // v2.0: arista DIRECTA USD→EUR del BCE — el puente oficial sin
      // pareja (1 USD = r EUR → eurPerUSD = r).
      if (def.base == Currency.usd && def.quote == Currency.eur) {
        return (eurPerUSD: r, edge: def, pairId: 'usd');
      }
      if (def.base != Currency.eur) continue;
      // v42: la manual EUR→USD no necesita pareja: ella ES el puente.
      if (def.quote == Currency.usd) {
        return (eurPerUSD: r, edge: def, pairId: 'usd');
      }
      final pairId = kEurUsdPairs[def.id] ?? sel(def.quote);
      final pairDef = RateSource.of(pairId);
      if (pairDef == null ||
          pairDef.base != Currency.usd ||
          pairDef.quote != def.quote) {
        continue;
      }
      final q = rate(pairDef.id);
      if (q <= 0) continue;
      return (eurPerUSD: q / r, edge: def, pairId: pairDef.id);
    }
    return null;
  }

  /// Unidades de [c] por 1 USD (recursivo con guard anti-ciclo).
  double? unitsPerUSD(Currency c, [Set<Currency>? visited]) {
    if (c == Currency.usd) return 1;
    visited ??= {};
    if (visited.contains(c)) return null;
    visited.add(c);
    // v42 (Goldfish R-3): un par manual con USD manda también en la
    // normalización — antes el Conversor usaba la manual y la Lista seguía
    // normalizando por la fuente viva (dos cifras distintas del mismo par).
    final mpDirect = manualPair(Currency.usd, c);
    if (mpDirect != null && mpDirect > 0) return mpDirect;
    final mpInverse = manualPair(c, Currency.usd);
    if (mpInverse != null && mpInverse > 0) return 1 / mpInverse;
    if (c == Currency.eur) return resolveEur()?.eurPerUSD;
    final def = RateSource.of(sel(c));
    if (def == null) return null;
    // v63 (GF-A3): los promedios DERIVAN de sus operandos — no dependen de
    // su propia clave en el mapa (el contexto histórico puede no sembrar
    // la clave), así que van ANTES del early-exit r <= 0 que los mataba.
    if (def.id == 'ves-avg') {
      final a = avgVes();
      return a > 0 ? a : null;
    }
    if (def.id == 'cop-avg') {
      final a = avgCop();
      return a > 0 ? a : null;
    }
    final r = rate(def.id);
    if (r <= 0) return null;
    // v42: la fuente manual ya NO retorna `r` a ciegas — la dirección real
    // la resuelven las ramas de abajo: base USD → r; otra base →
    // unitsPerUSD(quote)/r.
    if (def.base == Currency.usd && def.quote == c) return r;
    final quoteU = unitsPerUSD(def.quote, visited);
    if (quoteU == null) return null;
    return quoteU / r;
  }

  /// Plan de conversión from → to con ruta legible:
  /// arista directa («Tasa directa», [ConversionPlan.direct]) · puente EUR
  /// VISIBLE con su ruta COMPLETA de 4 tramos (EUR → local → USD → destino)
  /// · vía dólar (puente invisible para no-EUR).
  ConversionPlan? plan(Currency from, Currency to) {
    // v19 (orden del dueño): un par IGUAL no es una conversión — 100 Bs son
    // 100 Bs; la app jamás ofrece «VES → VES». Se devuelve null y la UI
    // garantiza pares distintos (setConverterPair + selects con swap).
    if (from == to) return null;
    // 0) Par manual del usuario (v42): manda sobre cualquier arista viva.
    final mp = manualPair(from, to);
    if (mp != null) {
      return ConversionPlan(
        rate: mp,
        path: [from, to],
        sourceIds: ['${from.code}/${to.code}'],
        direct: true,
      );
    }
    // 1) Arista directa definida por la fuente seleccionada de from/to.
    for (final c in [from, to]) {
      final def = RateSource.of(sel(c));
      if (def == null) continue;
      final r = rate(def.id);
      if (r <= 0) continue;
      if (def.base == from && def.quote == to) {
        return ConversionPlan(
          rate: r,
          path: [from, to],
          sourceIds: [def.id],
          direct: true,
        );
      }
      if (def.base == to && def.quote == from) {
        return ConversionPlan(
          rate: 1 / r,
          path: [from, to],
          sourceIds: [def.id],
          direct: true,
        );
      }
    }
    // 2) Puente EUR VISIBLE con ruta de 4 tramos: el cálculo real pasa
    //    EUR → local (arista EUR) → USD (fuente emparejada) → destino,
    //    y ahora se PINTA así (antes colapsaba a 2 banderas).
    if (from == Currency.eur && to != Currency.usd) {
      final eur = resolveEur();
      final tU = unitsPerUSD(to);
      if (eur != null && tU != null && tU > 0) {
        return ConversionPlan(
          rate: tU / eur.eurPerUSD,
          // v43 (Goldfish P3): si la arista EUR es la manual (EUR→USD), el
          // tramo local YA es el dólar — la ruta no repite la bandera USD.
          // v2.0: igual con la arista DIRECTA del BCE (USD→EUR) — no hay
          // tramo local que pintar.
          path:
              (eur.edge.quote == Currency.usd ||
                  eur.edge.quote == to ||
                  eur.edge.base == Currency.usd)
              ? [from, Currency.usd, to]
              : [from, eur.edge.quote, Currency.usd, to],
          sourceIds: [eur.edge.id, eur.pairId, sel(to)],
        );
      }
    }
    if (to == Currency.eur && from != Currency.usd) {
      final eur = resolveEur();
      final fU = unitsPerUSD(from);
      if (eur != null && fU != null && fU > 0) {
        return ConversionPlan(
          rate: eur.eurPerUSD / fU,
          path:
              (eur.edge.quote == Currency.usd ||
                  eur.edge.quote == from ||
                  eur.edge.base == Currency.usd)
              ? [from, Currency.usd, to]
              : [from, Currency.usd, eur.edge.quote, to],
          sourceIds: [sel(from), eur.pairId, eur.edge.id],
        );
      }
    }
    // 3) Vía dólar (puente invisible para no-EUR).
    final fU = unitsPerUSD(from), tU = unitsPerUSD(to);
    if (fU != null && fU > 0 && tU != null && tU > 0) {
      return ConversionPlan(
        rate: tU / fU,
        path: <Currency>[from, Currency.usd, to],
        sourceIds: [sel(from), sel(to)],
      );
    }
    return null;
  }

  /// Convierte amount en [from] → [to] con el plan activo (0 si no hay ruta).
  double convert(double amount, Currency from, Currency to) {
    if (amount <= 0 || from == to) return amount;
    final p = plan(from, to);
    return p == null ? 0 : amount * p.rate;
  }

  /// Normaliza cualquier monto a USD con la tasa activa (rate<=0 → 0).
  double toUSD(double amount, Currency currency) {
    if (currency == Currency.usd) return amount;
    final u = unitsPerUSD(currency);
    if (u == null || u <= 0) return 0;
    return amount / u;
  }

  /// Brecha del mercado vs el Dólar BCV (VES) en % — sello del héroe y
  /// análisis. v50: sin la tasa «Paralelo» (retirada por orden del dueño),
  /// la referencia de mercado del bolívar es la P2P USDT — la brecha
  /// honesta que queda es (USDT/BCV − 1).
  double? gapPct() {
    final b = rate('ves-bcv'), m = rate('usdt-ves');
    if (b <= 0 || m <= 0) return null;
    return (m / b - 1) * 100;
  }
}
