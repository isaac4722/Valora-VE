/// ─── ValoraVE · Modelo de datos (verdad = MVP-CRUD.md §1 + §12.1) ──────────
/// Modelos tolerantes: `fromJson` NUNCA lanza — datos corruptos o viejos se
/// reparaman con defaults sensatos. `toJson` produce JSON canónico compatible
/// con el backup del web (version: 12).
library;

import 'banks_ve.dart';
import 'currencies.dart';

const int kDataVersion = 12;

/// Límite duro de listas importadas (mergeBackupData del web §4).
const int kMaxPerList = 10000;

// ─── Utilidades de parsing tolerante ───────────────────────────────────────

double dOf(dynamic v, [double fallback = 0]) {
  if (v is num) return v.isFinite ? v.toDouble() : fallback;
  if (v is String) {
    final parsed = double.tryParse(v.replaceAll(',', '.'));
    if (parsed != null && parsed.isFinite) return parsed;
  }
  return fallback;
}

int iOf(dynamic v, [int fallback = 0]) => dOf(v, fallback.toDouble()).round();

String sOf(dynamic v, [String fallback = '']) =>
    v is String ? v : (v == null ? fallback : '$v');

/// String OPCIONAL tolerante (v45 · Goldfish): null si no es String —
/// un `"store": 123` en un respaldo lanzaba TypeError fuera del
/// contrato «fromJson NUNCA lanza» (los casts crudos `as String?`).
String? sOfN(dynamic v) => v is String ? v : null;

/// num opcional tolerante (null si no es número finito).
double? numOrNull(dynamic v) {
  if (v is num) return v.isFinite ? v.toDouble() : null;
  if (v is String) return double.tryParse(v.replaceAll(',', '.'));
  return null;
}

DateTime? dtOf(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  return DateTime.tryParse(v);
}

List<String> sListOf(dynamic v) => v is List
    ? v.map((e) => sOf(e)).where((s) => s.isNotEmpty).toList()
    : const [];

// ─── 1.1 RateEntry / RateBoard ─────────────────────────────────────────────

/// Estatus operativo de una tasa o divisa (v2.0 · §5.1): `ok` (capa nativa
/// en vivo, verificaciones superadas) · `degraded` (capa de respaldo, fecha
/// poco fresca o promedio con un único operando) · `staleSnapshot`
/// (ninguna API respondió en vivo: se sirve el último valor guardado) ·
/// `unavailable` (sin datos en vivo ni guardados; el conversor devuelve 0,
/// nunca inventa cifras).
enum RateStatus {
  ok,
  degraded,
  staleSnapshot,
  unavailable;

  /// Código canónico persistido en JSON (§6: `status` como String).
  String get code => switch (this) {
        RateStatus.ok => 'ok',
        RateStatus.degraded => 'degraded',
        RateStatus.staleSnapshot => 'stale_snapshot',
        RateStatus.unavailable => 'unavailable',
      };

  /// Etiqueta corta para la UI (diagnóstico y sellos).
  String get label => switch (this) {
        RateStatus.ok => 'OK',
        RateStatus.degraded => 'Respaldo',
        RateStatus.staleSnapshot => 'Snapshot',
        RateStatus.unavailable => 'Sin datos',
      };

  /// Severidad para propagar el PEOR estado (Regla 2.4:
  /// unavailable > stale_snapshot > degraded > ok).
  int get severity => switch (this) {
        RateStatus.ok => 0,
        RateStatus.degraded => 1,
        RateStatus.staleSnapshot => 2,
        RateStatus.unavailable => 3,
      };

  /// Parser tolerante (nunca lanza): valor viejo/desconocido → degraded.
  static RateStatus parse(String? s) => switch (s) {
        'ok' => RateStatus.ok,
        'degraded' => RateStatus.degraded,
        'stale_snapshot' => RateStatus.staleSnapshot,
        'unavailable' => RateStatus.unavailable,
        _ => RateStatus.degraded,
      };

  /// El peor estado de una lista (vacía → ok).
  static RateStatus worst(Iterable<RateStatus> xs) => xs.isEmpty
      ? RateStatus.ok
      : xs.reduce((a, b) => a.severity >= b.severity ? a : b);
}

/// Resultado de la verificación de una tasa (§5.2 · §6: serializa a
/// `{positiveFinite, withinBounds, jumpCheckPassed, freshDate, warnings[]}`).
/// `valid` = las tres verificaciones duras (la frescura solo degrada).
class VerificationResult {
  final bool positiveFinite;
  final bool withinBounds;
  final bool jumpCheckPassed;
  final bool freshDate;
  final List<String> warnings;

  const VerificationResult({
    this.positiveFinite = true,
    this.withinBounds = true,
    this.jumpCheckPassed = true,
    this.freshDate = true,
    this.warnings = const [],
  });

  /// ¿La tasa pasó las verificaciones DURAS? (las alertas solo evalúan
  /// tasas válidas — §9 fila alerts.dart).
  bool get valid => positiveFinite && withinBounds && jumpCheckPassed;

  Map<String, dynamic> toJson() => {
        'positiveFinite': positiveFinite,
        'withinBounds': withinBounds,
        'jumpCheckPassed': jumpCheckPassed,
        'freshDate': freshDate,
        'warnings': warnings,
      };

  /// Tolerante (nunca lanza): nada útil → null (no había verificación).
  static VerificationResult? tryParse(dynamic v) {
    if (v is! Map) return null;
    List<String> w(dynamic raw) => raw is List
        ? raw.map((e) => '$e').where((s) => s.isNotEmpty).toList()
        : const [];
    return VerificationResult(
      positiveFinite: v['positiveFinite'] is! bool || v['positiveFinite'] as bool,
      withinBounds: v['withinBounds'] is! bool || v['withinBounds'] as bool,
      jumpCheckPassed:
          v['jumpCheckPassed'] is! bool || v['jumpCheckPassed'] as bool,
      freshDate: v['freshDate'] is! bool || v['freshDate'] as bool,
      warnings: w(v['warnings']),
    );
  }
}

/// Estatus consolidado por divisa (§6: `currencyStatus` del `RateBoard`).
/// Código de divisa + peor estado de sus fuentes + quién la sirvió
class CurrencyStatus {
  final String code;
  final String status;
  final List<String> sources;
  final String? provider;
  final int? tierUsed;
  final DateTime? updatedAt;
  final String? notice;

  const CurrencyStatus({
    required this.code,
    required this.status,
    this.sources = const [],
    this.provider,
    this.tierUsed,
    this.updatedAt,
    this.notice,
  });

  RateStatus get parsed => RateStatus.parse(status);

  Map<String, dynamic> toJson() => {
        'code': code,
        'status': status,
        'sources': sources,
        if (provider != null) 'provider': provider,
        if (tierUsed != null) 'tierUsed': tierUsed,
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
        if (notice != null) 'notice': notice,
      };

  /// Tolerante (nunca lanza).
  static CurrencyStatus tryParse(dynamic v) {
    if (v is! Map) {
      return const CurrencyStatus(code: 'USD', status: 'ok');
    }
    return CurrencyStatus(
      code: sOf(v['code'], 'USD').toUpperCase(),
      status: sOf(v['status'], 'degraded'),
      sources: sListOf(v['sources']),
      provider: sOfN(v['provider']),
      tierUsed: v['tierUsed'] is num ? (v['tierUsed'] as num).round() : null,
      updatedAt: dtOf(v['updatedAt']),
      notice: sOfN(v['notice']),
    );
  }
}

class RateEntry {
  final double rate;
  final DateTime updatedAt;

  // ── v2.0 (§6): trazabilidad y estatus por tasa. Todos opcionales con
  // defaults sensatos — los respaldos JSON viejos rehidratan sin lanzar.

  /// Tasa expresada siempre como 1 USD = X quote (Regla 1); null cuando no
  /// hay insumos para derivarla (p. ej. arista EUR sin su gemela USD).
  final double? usdDerivedRate;

  /// Capa que la sirvió: 1 Oficial · 2 Rate-limited/P2P · 3 Último recurso
  /// · 0 calculada localmente o sin declarar.
  final int tierUsed;

  /// Estatus canónico (RateStatus.code como String).
  final String status;

  /// Nombre legible del proveedor EFECTIVO ('bcv.org.ve', 'awesomeapi.com.br').
  final String provider;

  /// URL fuente, 'computed:average(...)' o 'snapshot:last-known'.
  final String origin;

  /// true cuando ninguna API respondió y se reutiliza el último valor
  /// guardado (respaldo de emergencia honesto).
  final bool isSnapshotFallback;

  /// Flags de la verificación (§5.2); null = no se verificó (dato viejo).
  final VerificationResult? verification;

  /// Mensaje legible para banners o diagnóstico.
  final String? notice;

  const RateEntry({
    required this.rate,
    required this.updatedAt,
    this.usdDerivedRate,
    this.tierUsed = 0,
    this.status = 'ok',
    this.provider = '',
    this.origin = '',
    this.isSnapshotFallback = false,
    this.verification,
    this.notice,
  });

  RateStatus get statusParsed => RateStatus.parse(status);

  RateEntry copyWith({
    double? rate,
    DateTime? updatedAt,
    double? usdDerivedRate,
    int? tierUsed,
    String? status,
    String? provider,
    String? origin,
    bool? isSnapshotFallback,
    VerificationResult? verification,
    String? notice,
  }) => RateEntry(
    rate: rate ?? this.rate,
    updatedAt: updatedAt ?? this.updatedAt,
    usdDerivedRate: usdDerivedRate ?? this.usdDerivedRate,
    tierUsed: tierUsed ?? this.tierUsed,
    status: status ?? this.status,
    provider: provider ?? this.provider,
    origin: origin ?? this.origin,
    isSnapshotFallback: isSnapshotFallback ?? this.isSnapshotFallback,
    verification: verification ?? this.verification,
    notice: notice ?? this.notice,
  );

  Map<String, dynamic> toJson() => {
    'rate': rate,
    'updatedAt': updatedAt.toIso8601String(),
    if (usdDerivedRate != null) 'usdDerivedRate': usdDerivedRate,
    if (tierUsed != 0) 'tierUsed': tierUsed,
    if (status != 'ok') 'status': status,
    if (provider.isNotEmpty) 'provider': provider,
    if (origin.isNotEmpty) 'origin': origin,
    if (isSnapshotFallback) 'isSnapshotFallback': true,
    if (verification != null) 'verification': verification!.toJson(),
    if (notice != null) 'notice': notice,
  };

  static RateEntry? tryParse(Map<String, dynamic> j) {
    final r = dOf(j['rate']);
    if (r <= 0 || !r.isFinite) return null;
    return RateEntry(
      rate: r,
      updatedAt: dtOf(j['updatedAt']) ?? DateTime.now(),
      usdDerivedRate: numOrNull(j['usdDerivedRate']),
      tierUsed: iOf(j['tierUsed']),
      status: sOf(j['status'], 'ok'),
      provider: sOf(j['provider']),
      origin: sOf(j['origin']),
      isSnapshotFallback: j['isSnapshotFallback'] == true,
      verification: VerificationResult.tryParse(j['verification']),
      notice: sOfN(j['notice']),
    );
  }
}

class RateBoard {
  final Map<String, RateEntry> sources; // por sourceId (solo ids vivos)
  final List<String> providers; // respondieron
  final List<String> degraded; // fallaron (UI degradada)
  final DateTime? lastUpdate; // reloj de la consulta (cliente nativo)
  final DateTime? fetchedAt; // reloj al recibir (para «hace X min»)

  // ── v2.0 (§6): estatus del tablero. Opcionales con defaults para que los
  // respaldos JSON viejos rehidraten sin lanzar (parsers tolerantes).

  /// Peor estado relevante del tablero (RateStatus.code).
  final String overallStatus;

  /// true si NINGUNA fuente respondió en vivo en el ciclo actual y el
  /// tablero se sirve del último valor guardado.
  final bool allFromSnapshot;

  /// Estatus consolidado por divisa (VES · USD · EUR · COP · BRL · MXN ·
  /// USDT), clave por código ISO.
  final Map<String, CurrencyStatus> currencyStatus;

  /// Conteo de fuentes servidas por capa: '1' · '2' · '3' · '0' (local) y
  /// 'snapshot'.
  final Map<String, int> tierSummary;

  const RateBoard({
    required this.sources,
    this.providers = const [],
    this.degraded = const [],
    this.lastUpdate,
    this.fetchedAt,
    this.overallStatus = 'ok',
    this.allFromSnapshot = false,
    this.currencyStatus = const {},
    this.tierSummary = const {},
  });

  const RateBoard.empty()
    : sources = const {},
      providers = const [],
      degraded = const [],
      lastUpdate = null,
      fetchedAt = null,
      overallStatus = 'unavailable',
      allFromSnapshot = false,
      currencyStatus = const {},
      tierSummary = const {};

  bool get isEmpty => sources.isEmpty;

  RateStatus get overallParsed => RateStatus.parse(overallStatus);

  RateBoard copyWith({
    Map<String, RateEntry>? sources,
    List<String>? providers,
    List<String>? degraded,
    DateTime? lastUpdate,
    DateTime? fetchedAt,
    String? overallStatus,
    bool? allFromSnapshot,
    Map<String, CurrencyStatus>? currencyStatus,
    Map<String, int>? tierSummary,
  }) => RateBoard(
    sources: sources ?? this.sources,
    providers: providers ?? this.providers,
    degraded: degraded ?? this.degraded,
    lastUpdate: lastUpdate ?? this.lastUpdate,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    overallStatus: overallStatus ?? this.overallStatus,
    allFromSnapshot: allFromSnapshot ?? this.allFromSnapshot,
    currencyStatus: currencyStatus ?? this.currencyStatus,
    tierSummary: tierSummary ?? this.tierSummary,
  );

  Map<String, dynamic> toJson() => {
    'sources': sources.map((k, v) => MapEntry(k, v.toJson())),
    'providers': providers,
    'degraded': degraded,
    'lastUpdate': lastUpdate?.toIso8601String(),
    'fetchedAt': fetchedAt?.toIso8601String(),
    'overallStatus': overallStatus,
    'allFromSnapshot': allFromSnapshot,
    'currencyStatus': currencyStatus.map((k, v) => MapEntry(k, v.toJson())),
    'tierSummary': tierSummary,
  };

  static RateBoard fromJson(Map<String, dynamic> j) {
    final raw = (j['sources'] as Map?) ?? const {};
    final sources = <String, RateEntry>{};
    raw.forEach((k, v) {
      if (v is Map) {
        final e = RateEntry.tryParse(Map<String, dynamic>.from(v));
        if (e != null && RateSource.of(k as String) != null) {
          sources[k] = e; // purga ids desconocidos (web §2.1)
        }
      }
    });
    final csRaw = (j['currencyStatus'] as Map?) ?? const {};
    final currencyStatus = <String, CurrencyStatus>{};
    csRaw.forEach((k, v) {
      if (k is String && k.isNotEmpty) {
        currencyStatus[k] = CurrencyStatus.tryParse(v);
      }
    });
    final tsRaw = (j['tierSummary'] as Map?) ?? const {};
    final tierSummary = <String, int>{};
    tsRaw.forEach((k, v) {
      if (k is String && k.isNotEmpty && v is num) tierSummary[k] = v.round();
    });
    return RateBoard(
      sources: sources,
      providers: sListOf(j['providers']),
      degraded: sListOf(j['degraded']),
      lastUpdate: dtOf(j['lastUpdate']),
      fetchedAt: dtOf(j['fetchedAt']),
      overallStatus: sOf(j['overallStatus'], 'ok'),
      allFromSnapshot: j['allFromSnapshot'] == true,
      currencyStatus: currencyStatus,
      tierSummary: tierSummary,
    );
  }
}

// ─── 1.2 PriceRecord (9 campos) ────────────────────────────────────────────

class PriceRecord {
  final String id;
  final double price; // USD normalizado
  final double originalPrice; // tal cual
  final String currency; // CurrencyCode
  final int quantity;
  final String? store;
  final String? notes;
  final double rate; // tasa usada
  final String sourceId; // ej. 'ves-bcv'
  final DateTime date;

  const PriceRecord({
    required this.id,
    required this.price,
    required this.originalPrice,
    required this.currency,
    required this.quantity,
    this.store,
    this.notes,
    required this.rate,
    required this.sourceId,
    required this.date,
  });

  PriceRecord copyWith({
    double? price,
    double? originalPrice,
    String? currency,
    int? quantity,
    String? store,
    String? notes,
    double? rate,
    String? sourceId,
    DateTime? date,
  }) => PriceRecord(
    id: id,
    price: price ?? this.price,
    originalPrice: originalPrice ?? this.originalPrice,
    currency: currency ?? this.currency,
    quantity: quantity ?? this.quantity,
    store: store ?? this.store,
    notes: notes ?? this.notes,
    rate: rate ?? this.rate,
    sourceId: sourceId ?? this.sourceId,
    date: date ?? this.date,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'price': price,
    'originalPrice': originalPrice,
    'currency': currency,
    'quantity': quantity,
    'store': store,
    'notes': notes,
    'rate': rate,
    'sourceId': sourceId,
    'date': date.toIso8601String(),
  };

  factory PriceRecord.fromJson(Map<String, dynamic> j) => PriceRecord(
    id: sOf(j['id']),
    price: dOf(j['price']),
    originalPrice: dOf(j['originalPrice']),
    currency: sOf(j['currency'], 'USD'),
    quantity: iOf(j['quantity'], 1),
    store: sOfN(j['store']),
    notes: sOfN(j['notes']),
    rate: dOf(j['rate']),
    sourceId: sOf(j['sourceId'], 'ves-bcv'),
    date: dtOf(j['date']) ?? DateTime.now(),
  );
}

// ─── 1.3 Product (13 campos) ───────────────────────────────────────────────

enum Presentation { unit, weight, volume, pack }

extension PresentationX on Presentation {
  String get label => switch (this) {
    Presentation.unit => 'Unidad',
    Presentation.weight => 'Peso',
    Presentation.volume => 'Volumen',
    Presentation.pack => 'Paquete',
  };
  String get code => enumCode(this);
  static Presentation from(String? s) => switch (s) {
    'weight' => Presentation.weight,
    'volume' => Presentation.volume,
    'pack' => Presentation.pack,
    _ => Presentation.unit,
  };
}

/// Categorías de producto (§1.10 PRODUCT_CATEGORIES, 7).
enum ProductCategory {
  alimentos,
  bebidas,
  limpieza,
  higiene,
  farmacia,
  tecnologia,
  otros,
}

extension ProductCategoryX on ProductCategory {
  String get label => switch (this) {
    ProductCategory.alimentos => 'Alimentos',
    ProductCategory.bebidas => 'Bebidas',
    ProductCategory.limpieza => 'Limpieza',
    ProductCategory.higiene => 'Higiene',
    ProductCategory.farmacia => 'Farmacia',
    ProductCategory.tecnologia => 'Tecnología',
    ProductCategory.otros => 'Otros',
  };
  String get code => enumCode(this);
  static ProductCategory from(String? s) {
    for (final c in ProductCategory.values) {
      if (enumCode(c) == s) return c;
    }
    return ProductCategory.otros;
  }
}

class Product {
  final String id;
  final String name;
  final String? barcode;
  final ProductCategory category;
  final Presentation presentation;
  final double size; // g / ml / pzas
  final String? sizeUnit; // mg|g|kg|ml|l
  final DateTime createdAt;
  final List<PriceRecord> records; // asc por fecha; último = vigente
  final DateTime? unavailableSince; // no disponible desde (null = disponible)
  final double? targetPrice; // meta (en targetCurrency)
  final String targetCurrency; // default 'USD'
  final DateTime? metSince; // ISO cuando quedó BAJO meta

  const Product({
    required this.id,
    required this.name,
    this.barcode,
    required this.category,
    required this.presentation,
    required this.size,
    this.sizeUnit,
    required this.createdAt,
    required this.records,
    this.unavailableSince,
    this.targetPrice,
    this.targetCurrency = 'USD',
    this.metSince,
  });

  PriceRecord? get latestRecord => records.isEmpty
      ? null
      : records.reduce((a, b) => a.date.isAfter(b.date) ? a : b);

  bool get isUnavailable => unavailableSince != null;

  Product copyWith({
    String? name,
    String? barcode,
    ProductCategory? category,
    Presentation? presentation,
    double? size,
    String? sizeUnit,
    List<PriceRecord>? records,
    DateTime? unavailableSince,
    bool clearUnavailable = false,
    double? targetPrice,
    bool clearTarget = false,
    String? targetCurrency,
    DateTime? metSince,
    bool clearMetSince = false,
  }) => Product(
    id: id,
    name: name ?? this.name,
    barcode: barcode ?? this.barcode,
    category: category ?? this.category,
    presentation: presentation ?? this.presentation,
    size: size ?? this.size,
    sizeUnit: sizeUnit ?? this.sizeUnit,
    createdAt: createdAt,
    records: records ?? this.records,
    unavailableSince: clearUnavailable
        ? null
        : (unavailableSince ?? this.unavailableSince),
    targetPrice: clearTarget ? null : (targetPrice ?? this.targetPrice),
    targetCurrency: targetCurrency ?? this.targetCurrency,
    metSince: clearMetSince ? null : (metSince ?? this.metSince),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'barcode': barcode,
    'category': category.code,
    'presentation': presentation.code,
    'size': size,
    'sizeUnit': sizeUnit,
    'createdAt': createdAt.toIso8601String(),
    'records': records.map((r) => r.toJson()).toList(),
    'unavailableSince': unavailableSince?.toIso8601String(),
    'targetPrice': targetPrice,
    'targetCurrency': targetCurrency,
    'metSince': metSince?.toIso8601String(),
  };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: sOf(j['id']),
    name: sOf(j['name']),
    barcode: sOfN(j['barcode']),
    category: ProductCategoryX.from(sOf(j['category'], 'otros')),
    presentation: PresentationX.from(sOf(j['presentation'], 'unit')),
    size: dOf(j['size'], 1),
    sizeUnit: sOfN(j['sizeUnit']),
    createdAt: dtOf(j['createdAt']) ?? DateTime.now(),
    records: () {
      final list = j['records'] is List
          ? (j['records'] as List)
                .whereType<Map>()
                .map((r) => PriceRecord.fromJson(Map<String, dynamic>.from(r)))
                .toList()
          : <PriceRecord>[];
      list.sort((a, b) => a.date.compareTo(b.date));
      return list;
    }(),
    unavailableSince: dtOf(j['unavailableSince']),
    targetPrice: numOrNull(j['targetPrice']),
    targetCurrency: sOf(j['targetCurrency'], 'USD'),
    metSince: dtOf(j['metSince']),
  );
}

// ─── 1.4 Transaction (8 campos, con amountUSD §12.1) ───────────────────────
// v17.8: el módulo Finanzas se retiró de la UI (orden del dueño — antes los
// gastos vivían en Análisis, alimentados por las compras de Lista; el
// módulo Análisis a su vez se retiró en v55).
// El modelo SE CONSERVA: respaldos viejos con movimientos siguen
// restaurando y haciendo round-trip SIN pérdida de datos (Regla honesta).

/// Categorías de finanzas (§1.10 FINANCE_CATEGORIES, 9).
/// v17.8: solo para parsear respaldos históricos — sin UI activa.
enum FinanceCategory {
  salario,
  otrosIngresos, // income
  alimentacion,
  transporte,
  servicios,
  entretenimiento,
  salud,
  educacion,
  otrosGastos,
}

extension FinanceCategoryX on FinanceCategory {
  bool get isIncome =>
      this == FinanceCategory.salario || this == FinanceCategory.otrosIngresos;
  String get label => switch (this) {
    FinanceCategory.salario => 'Salario',
    FinanceCategory.otrosIngresos => 'Otros ingresos',
    FinanceCategory.alimentacion => 'Alimentación',
    FinanceCategory.transporte => 'Transporte',
    FinanceCategory.servicios => 'Servicios',
    FinanceCategory.entretenimiento => 'Entretenimiento',
    FinanceCategory.salud => 'Salud',
    FinanceCategory.educacion => 'Educación',
    FinanceCategory.otrosGastos => 'Otros gastos',
  };
  String get code => enumCode(this);
  static FinanceCategory from(String? s) {
    for (final c in FinanceCategory.values) {
      if (enumCode(c) == s) return c;
    }
    return FinanceCategory.otrosGastos;
  }
}

class Transaction {
  final String id;
  final String type; // 'income' | 'expense'
  final FinanceCategory category;
  final double amount;
  final String currency;
  final double amountUSD; // normalizado al momento (§12.1)
  final DateTime date;
  final String? description;

  const Transaction({
    required this.id,
    required this.type,
    required this.category,
    required this.amount,
    required this.currency,
    required this.amountUSD,
    required this.date,
    this.description,
  });

  bool get isIncome => type == 'income';

  Transaction copyWith({
    String? type,
    FinanceCategory? category,
    double? amount,
    String? currency,
    double? amountUSD,
    DateTime? date,
    String? description,
  }) => Transaction(
    id: id,
    type: type ?? this.type,
    category: category ?? this.category,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    amountUSD: amountUSD ?? this.amountUSD,
    date: date ?? this.date,
    description: description ?? this.description,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'category': category.code,
    'amount': amount,
    'currency': currency,
    'amountUSD': amountUSD,
    'date': date.toIso8601String(),
    'description': description,
  };

  factory Transaction.fromJson(Map<String, dynamic> j) => Transaction(
    id: sOf(j['id']),
    type: sOf(j['type'], 'expense') == 'income' ? 'income' : 'expense',
    category: FinanceCategoryX.from(sOf(j['category'], 'otrosGastos')),
    amount: dOf(j['amount']),
    currency: sOf(j['currency'], 'USD'),
    amountUSD: dOf(j['amountUSD']),
    date: dtOf(j['date']) ?? DateTime.now(),
    description: sOfN(j['description']),
  );
}

// ─── 1.5 CartItem (9 campos, con checked/checkedBy §12.1) ──────────────────

class CartItem {
  final String id;
  final String? productId;
  final String name;
  final int quantity;
  final double price; // unitario tal cual
  final String currency;
  final String? barcode;
  final bool checked; // comprado (local o sala, v13.4)
  final String? checkedBy; // «Comprador 88»
  final String?
  store; // tienda del ítem (multitienda v17.2; null = única de la compra)
  final double? size; // tamaño de la presentación (p.ej. 600)
  final String? sizeUnit; // g | kg | ml | l | pzas

  const CartItem({
    required this.id,
    this.productId,
    required this.name,
    required this.quantity,
    required this.price,
    required this.currency,
    this.barcode,
    this.checked = false,
    this.checkedBy,
    this.store,
    this.size,
    this.sizeUnit,
  });

  CartItem copyWith({
    String? id,
    String? productId,
    String? name,
    int? quantity,
    double? price,
    String? currency,
    String? barcode,
    bool? checked,
    String? checkedBy,
    bool clearCheckedBy = false,
    bool clearProduct = false,
    String? store,
    bool clearStore = false,
    double? size,
    bool clearSize = false,
    String? sizeUnit,
    bool clearSizeUnit = false,
  }) => CartItem(
    id: id ?? this.id,
    productId: clearProduct ? null : (productId ?? this.productId),
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    price: price ?? this.price,
    currency: currency ?? this.currency,
    barcode: barcode ?? this.barcode,
    checked: checked ?? this.checked,
    checkedBy: clearCheckedBy ? null : (checkedBy ?? this.checkedBy),
    store: clearStore ? null : (store ?? this.store),
    size: clearSize ? null : (size ?? this.size),
    sizeUnit: clearSizeUnit ? null : (sizeUnit ?? this.sizeUnit),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'name': name,
    'quantity': quantity,
    'price': price,
    'currency': currency,
    'barcode': barcode,
    'checked': checked,
    'checkedBy': checkedBy,
    'store': store,
    'size': size,
    'sizeUnit': sizeUnit,
  };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
    id: sOf(j['id']),
    productId: sOfN(j['productId']),
    name: sOf(j['name']),
    quantity: iOf(j['quantity'], 1).clamp(1, 999),
    price: dOf(j['price']),
    currency: sOf(j['currency'], 'USD'),
    barcode: sOfN(j['barcode']),
    checked: j['checked'] == true,
    checkedBy: sOfN(j['checkedBy']),
    store: sOfN(j['store']),
    size: j['size'] == null ? null : dOf(j['size']),
    sizeUnit: sOfN(j['sizeUnit']),
  );
}

// ─── 1.6 PurchaseItem / Purchase (campos reales, sin subtotal fantasma) ────

class PurchaseItem {
  final String name;
  final int quantity;
  final double priceUSD; // normalizado al comprar
  final double originalPrice; // unitario tal cual
  final String currency;
  final String? productId; // vínculo catálogo
  final String? store; // tienda de ESTE ítem (multitienda v17.2)
  final double? size; // tamaño capturado en la lista (peso/volumen)
  final String? sizeUnit; // g | kg | ml | l | pzas

  const PurchaseItem({
    required this.name,
    required this.quantity,
    required this.priceUSD,
    required this.originalPrice,
    required this.currency,
    this.productId,
    this.store,
    this.size,
    this.sizeUnit,
  });

  PurchaseItem copyWith({
    String? name,
    int? quantity,
    double? priceUSD,
    double? originalPrice,
    String? currency,
    String? productId,
    String? store,
    double? size,
    String? sizeUnit,
  }) => PurchaseItem(
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    priceUSD: priceUSD ?? this.priceUSD,
    originalPrice: originalPrice ?? this.originalPrice,
    currency: currency ?? this.currency,
    productId: productId ?? this.productId,
    store: store ?? this.store,
    size: size ?? this.size,
    sizeUnit: sizeUnit ?? this.sizeUnit,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    'priceUSD': priceUSD,
    'originalPrice': originalPrice,
    'currency': currency,
    'productId': productId,
    'store': store,
    'size': size,
    'sizeUnit': sizeUnit,
  };

  factory PurchaseItem.fromJson(Map<String, dynamic> j) => PurchaseItem(
    name: sOf(j['name']),
    quantity: iOf(j['quantity'], 1).clamp(1, 999),
    priceUSD: dOf(j['priceUSD']),
    originalPrice: dOf(j['originalPrice']),
    currency: sOf(j['currency'], 'USD'),
    productId: sOfN(j['productId']),
    store: sOfN(j['store']),
    size: j['size'] == null ? null : dOf(j['size']),
    sizeUnit: sOfN(j['sizeUnit']),
  );
}

class Purchase {
  final String id;
  final DateTime date;
  final String? store;
  final List<PurchaseItem> items;
  final double totalUSD;
  final double totalBS; // VES con tasa del momento
  final double rate; // VES/USD usada
  final String? rateSourceId;
  // v17.8: el campo booleano histórico de impuesto (v14, solo display —
  // el motor nunca lo aplicó) se retiró por orden del dueño. Los respaldos
  // viejos que lo traen simplemente lo ignoran al parsear: nada se pierde.
  final double? paidTotal; // si ajustó total (CRUDO, en paidCurrency)
  final String? paidCurrency; // default 1ª moneda del carrito
  // v44 (Goldfish COD-2): el monto pagado NORMALIZADO a USD en el momento
  // del checkout. Antes `paidUSD` devolvía el crudo (p. ej. «50.000» Bs) y
  // Tu mes/Análisis/Tickets lo sumaban como si fueran dólares.
  final double? paidTotalUSD;
  final String? ticketPhoto; // data URL comprimida ~200KB
  final String? notes;

  const Purchase({
    required this.id,
    required this.date,
    this.store,
    required this.items,
    required this.totalUSD,
    required this.totalBS,
    required this.rate,
    this.rateSourceId,
    this.paidTotal,
    this.paidCurrency,
    this.paidTotalUSD,
    this.ticketPhoto,
    this.notes,
  });

  /// Total pagado efectivo (ajustado o total), SIEMPRE en USD.
  /// v44: usa la normalización del checkout; para registros LEGADOS
  /// (pre-v44, sin paidTotalUSD) el pago en Bs se convierte con la tasa
  /// guardada de la propia compra. Otras monedas de legado quedan tal
  /// cual (ventana mínima: COP/MXN llegó en v42).
  double get paidUSD {
    final usd = paidTotalUSD;
    if (usd != null) return usd;
    final raw = paidTotal;
    if (raw == null) return totalUSD;
    if (paidCurrency == 'VES' && rate > 0) return raw / rate;
    return raw;
  }

  Purchase copyWith({
    String? id, // respaldado: addPurchase genera id para compras sin él
    DateTime? date,
    String? store,
    List<PurchaseItem>? items,
    double? totalUSD,
    double? totalBS,
    double? rate,
    String? rateSourceId,
    double? paidTotal,
    String? paidCurrency,
    double? paidTotalUSD,
    String? ticketPhoto,
    bool clearTicket = false,
    String? notes,
  }) => Purchase(
    id: id ?? this.id,
    date: date ?? this.date,
    store: store ?? this.store,
    items: items ?? this.items,
    totalUSD: totalUSD ?? this.totalUSD,
    totalBS: totalBS ?? this.totalBS,
    rate: rate ?? this.rate,
    rateSourceId: rateSourceId ?? this.rateSourceId,
    paidTotal: paidTotal ?? this.paidTotal,
    paidCurrency: paidCurrency ?? this.paidCurrency,
    paidTotalUSD: paidTotalUSD ?? this.paidTotalUSD,
    ticketPhoto: clearTicket ? null : (ticketPhoto ?? this.ticketPhoto),
    notes: notes ?? this.notes,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'store': store,
    'items': items.map((e) => e.toJson()).toList(),
    'totalUSD': totalUSD,
    'totalBS': totalBS,
    'rate': rate,
    'rateSourceId': rateSourceId,
    'paidTotal': paidTotal,
    'paidCurrency': paidCurrency,
    'paidTotalUSD': paidTotalUSD,
    'ticketPhoto': ticketPhoto,
    'notes': notes,
  };

  factory Purchase.fromJson(Map<String, dynamic> j) => Purchase(
    id: sOf(j['id']),
    date: dtOf(j['date']) ?? DateTime.now(),
    store: sOfN(j['store']),
    items: (j['items'] is List
        ? (j['items'] as List)
              .whereType<Map>()
              .map((e) => PurchaseItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <PurchaseItem>[]),
    totalUSD: dOf(j['totalUSD']),
    totalBS: dOf(j['totalBS']),
    rate: dOf(j['rate']),
    rateSourceId: sOfN(j['rateSourceId']),
    paidTotal: numOrNull(j['paidTotal']),
    paidCurrency: sOfN(j['paidCurrency']),
    paidTotalUSD: numOrNull(j['paidTotalUSD']),
    ticketPhoto: sOfN(j['ticketPhoto']),
    notes: sOfN(j['notes']),
  );
}

// ─── 1.7 BasketItem ───────────────────────────────────────────────────────
// v29 (H-35): ShoppingTemplate/ShoppingTemplateItem se ELIMINARON por
// completo (chip, widget, store, respaldo y tests). Los respaldos viejos
// con la clave «templates» cargan sin romper: fromJson la ignora.

class BasketItem {
  final String productId;
  final int quantity;

  const BasketItem({required this.productId, required this.quantity});

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'quantity': quantity,
  };

  factory BasketItem.fromJson(Map<String, dynamic> j) => BasketItem(
    productId: sOf(j['productId']),
    quantity: iOf(j['quantity'], 1),
  );
}

// ─── 1.8 Settings (14 campos, SIN theme — §12.1) ───────────────────────────

/// Módulos con fuente de tasa propia (v11).
enum RateModule { converter, calculator, finance }

extension RateModuleX on RateModule {
  String get code => enumCode(this);
  static RateModule from(String? s) => switch (s) {
    'converter' => RateModule.converter,
    'finance' => RateModule.finance,
    _ => RateModule.calculator,
  };
}

String moduleRateKey(String module, String currency) => '$module:$currency';

/// Sensibilidades de picos (v9): high 1% · medium 2% · low 3%.
const Map<String, double> spikeSensitivities = {
  'high': 1,
  'medium': 2,
  'low': 3,
};

/// Puntos válidos del promedio `ves-avg` (v50): fuentes que expresan
/// bolívares por unidad (quote VES con base USD o USDT — Dólar BCV ·
/// USDT · Manual), jamás el propio promedio, sin duplicados y en el orden
/// del usuario. Vacío/nulo → default Dólar BCV + USDT (el mercado).
List<String> parseAvgPoints(dynamic raw) {
  final ids = raw is List
      ? raw.map((e) => sOf(e)).toList()
      : const <String>[];
  final out = <String>[];
  for (final id in ids) {
    final s = RateSource.of(id);
    final cotizableEnBs = s != null &&
        s.quote == Currency.ves &&
        (s.base == Currency.usd || s.base == Currency.usdt);
    if (!cotizableEnBs || id == 'ves-avg') continue;
    if (!out.contains(id)) out.add(id);
  }
  return out.isEmpty ? const ['ves-bcv', 'usdt-ves'] : out;
}

/// Lista vigilada de picos (v9). v51 (GF-A4): un respaldo cuya lista
/// quedó PURGADA completa de ids retirados (p. ej. solo `ves-parallel`
/// de antes de v50) cae al default honesto — igual que parseAvgPoints.
/// Sin el fallback, `fromJson` dejaba `spikeWatch: []` y «Picos de
/// tasa» moría en silencio con `spikeAlerts` ON.
List<String> parseSpikeWatch(dynamic raw) {
  final out = ((raw as List?) ?? const ['ves-bcv'])
      .map((e) => sOf(e))
      .where((s) => RateSource.of(s) != null)
      .toList();
  return out.isEmpty ? const ['ves-bcv'] : out;
}

class Settings {
  final String country; // VE · CO · BR · MX · US (default VE)
  final bool autoRefresh;
  // v26: tickerMode/tickerSize/tickerSpeed retirados con la cinta del
  // Inicio (orden del dueño). Los respaldos viejos que aún traigan esas
  // claves cargan igual — fromJson ignora lo que no conoce.
  final bool onboarded; // onboarding retirado en v55 — la clave sobrevive por round-trip de respaldos viejos
  final String calcCurrency; // v10 moneda totales Lista (default VES)
  final bool spikeAlerts;
  final double spikeThreshold; // default 2 (%)
  final List<String> spikeWatch; // v9 sourceIds
  final Map<String, String> rateSourcesByModule; // 'modulo:DIVISA' → fuente
  final double? targetBcv; // v12 rateTargetAlerts.bcv (null = off)
  // v50: targetParallel retirado con la tasa «Paralelo» — la meta del
  // mercado ahora es la del Dólar BCV. Los respaldos viejos que traigan la
  // clave simplemente se ignoran (fromJson nunca lanza).
  /// v50: PUNTOS del promedio del usuario (`ves-avg`) — fuentes VES a
  /// promediar. Default Dólar BCV + USDT (la referencia de mercado).
  final List<String> avgPoints;
  final double? salaryAmount; // v12.2 sueldo mensual pactado (modo fijo)
  final String salaryCurrency;
  final String salaryMode; // v15 D1: 'fijo' | 'base' | 'rango' (máx 2 opciones)
  final double? salaryBase; // modo base: pago fijo
  final double? salaryVariable; // modo base: parte variable
  final double? salaryMin; // modo rango: mínimo
  final double? salaryMax; // modo rango: máximo
  final List<String> currencyOrder; // v13 (vacío = canónico, se purga)
  final bool offlineMode; // v17.2: sin NINGUNA consulta a APIs (solo guardadas)
  final int pollMinutes; // v17.2: cada cuánto consulta la app las APIs (1..60)
  final bool biometricLock; // 17.7: pedir huella/rostro al abrir la app
  final String
  sseUrl; // 17.7: SSE en vivo opcional de un despliegue web ('' = off)
  final String numMode; // v23 'decimales' | 'redondeo' (vista del resultado)
  // v27 · precisión decimal; v29 (H-26): escala única 2..6 — «Completo» = 6
  // (todos los decimales reales, sin ceros de relleno).
  final int precision;
  final bool accountsBiometric; // v23: huella para ver Cuentas y Pago Móvil
  /// v42: tarjeta principal del Inicio («tasa» · «mes» · «actividad»). El
  /// dueño pidió poder decidir qué ve primero al abrir la app.
  final String homeCard;

  const Settings({
    this.country = 'VE',
    this.autoRefresh = true,
    this.offlineMode = false,
    this.pollMinutes = 1,
    this.biometricLock = false,
    this.sseUrl = '',
    this.onboarded = false,
    this.calcCurrency = 'VES',
    this.spikeAlerts = false,
    this.spikeThreshold = 2,
    // v50: sin «Paralelo» — los picos vigilan el Dólar BCV (la fuente
    // que sí existe). v51 (GF-A4): la lista del respaldo se sanea con
    // parseSpikeWatch — purgada completa de ids retirados → default.
    this.spikeWatch = const ['ves-bcv'],
    this.rateSourcesByModule = const {},
    this.targetBcv,
    this.avgPoints = const ['ves-bcv', 'usdt-ves'],
    this.salaryAmount,
    this.salaryCurrency = 'USD',
    this.salaryMode = 'fijo',
    this.salaryBase,
    this.salaryVariable,
    this.salaryMin,
    this.salaryMax,
    this.currencyOrder = const [],
    this.numMode = 'decimales',
    this.precision = 4,
    this.accountsBiometric = false,
    this.homeCard = 'tasa',
  });

  const Settings.defaults() : this._defaultC();

  const Settings._defaultC()
    : country = 'VE',
      autoRefresh = true,
      offlineMode = false,
      pollMinutes = 1,
      biometricLock = false,
      sseUrl = '',
      onboarded = false,
      calcCurrency = 'VES',
      spikeAlerts = false,
      spikeThreshold = 2,
      spikeWatch = const ['ves-bcv'],
      rateSourcesByModule = const {},
      targetBcv = null,
      avgPoints = const ['ves-bcv', 'usdt-ves'],
      salaryAmount = null,
      salaryCurrency = 'USD',
      salaryMode = 'fijo',
      salaryBase = null,
      salaryVariable = null,
      salaryMin = null,
      salaryMax = null,
      currencyOrder = const [],
      numMode = 'decimales',
      precision = 4,
      accountsBiometric = false,
      homeCard = 'tasa';

  Settings copyWith({
    String? country,
    bool? autoRefresh,
    bool? offlineMode,
    int? pollMinutes,
    bool? onboarded,
    String? calcCurrency,
    bool? spikeAlerts,
    double? spikeThreshold,
    List<String>? spikeWatch,
    Map<String, String>? rateSourcesByModule,
    double? targetBcv,
    bool clearTargetBcv = false,
    List<String>? avgPoints,
    double? salaryAmount,
    bool clearSalary = false,
    String? salaryCurrency,
    String? salaryMode,
    double? salaryBase,
    bool clearSalaryBase = false,
    double? salaryVariable,
    bool clearSalaryVariable = false,
    double? salaryMin,
    bool clearSalaryMin = false,
    double? salaryMax,
    bool clearSalaryMax = false,
    List<String>? currencyOrder,
    bool? biometricLock,
    String? sseUrl,
    String? numMode,
    int? precision,
    bool? accountsBiometric,
    String? homeCard,
  }) => Settings(
    country: country ?? this.country,
    autoRefresh: autoRefresh ?? this.autoRefresh,
    offlineMode: offlineMode ?? this.offlineMode,
    pollMinutes: pollMinutes ?? this.pollMinutes,
    onboarded: onboarded ?? this.onboarded,
    calcCurrency: calcCurrency ?? this.calcCurrency,
    spikeAlerts: spikeAlerts ?? this.spikeAlerts,
    spikeThreshold: spikeThreshold ?? this.spikeThreshold,
    spikeWatch: spikeWatch ?? this.spikeWatch,
    rateSourcesByModule: rateSourcesByModule ?? this.rateSourcesByModule,
    targetBcv: clearTargetBcv ? null : (targetBcv ?? this.targetBcv),
    avgPoints: avgPoints ?? this.avgPoints,
    salaryAmount: clearSalary ? null : (salaryAmount ?? this.salaryAmount),
    salaryCurrency: salaryCurrency ?? this.salaryCurrency,
    salaryMode: salaryMode ?? this.salaryMode,
    salaryBase: clearSalaryBase ? null : (salaryBase ?? this.salaryBase),
    salaryVariable: clearSalaryVariable
        ? null
        : (salaryVariable ?? this.salaryVariable),
    salaryMin: clearSalaryMin ? null : (salaryMin ?? this.salaryMin),
    salaryMax: clearSalaryMax ? null : (salaryMax ?? this.salaryMax),
    currencyOrder: currencyOrder ?? this.currencyOrder,
    biometricLock: biometricLock ?? this.biometricLock,
    sseUrl: sseUrl ?? this.sseUrl,
    numMode: numMode ?? this.numMode,
    precision: precision ?? this.precision,
    accountsBiometric: accountsBiometric ?? this.accountsBiometric,
    homeCard: homeCard ?? this.homeCard,
  );

  Map<String, dynamic> toJson() => {
    'country': country,
    'autoRefresh': autoRefresh,
    'offlineMode': offlineMode,
    'pollMinutes': pollMinutes,
    'onboarded': onboarded,
    'calcCurrency': calcCurrency,
    'spikeAlerts': spikeAlerts,
    'spikeThreshold': spikeThreshold,
    'spikeWatch': spikeWatch,
    'rateSourcesByModule': rateSourcesByModule,
    'rateTargetAlerts': {'bcv': targetBcv},
    'avgPoints': avgPoints,
    'salary': _salaryToJson(
      salaryAmount,
      salaryCurrency,
      salaryMode,
      salaryBase,
      salaryVariable,
      salaryMin,
      salaryMax,
    ),
    'currencyOrder': currencyOrder,
    'biometricLock': biometricLock,
    'sseUrl': sseUrl,
    'numMode': numMode,
    'precision': precision,
    'accountsBiometric': accountsBiometric,
    'homeCard': homeCard,
  };

  /// Mapa de sueldo tolerante: el modo fijo usa amount; los modos variables
  /// (base+rango del web v12) arrastran sus campos. Null si no hay nada.
  static Map<String, dynamic>? _salaryToJson(
    double? amount,
    String currency,
    String mode,
    double? base,
    double? variable,
    double? min,
    double? max,
  ) {
    final hasAny =
        amount != null ||
        base != null ||
        variable != null ||
        min != null ||
        max != null;
    if (!hasAny) return null;
    return {
      'amount': amount,
      'currency': currency,
      'mode': mode,
      'base': base,
      'variable': variable,
      'min': min,
      'max': max,
    };
  }

  /// Sueldo mensual efectivo según el modo (fijo | base+variable | rango).
  /// Null honesto cuando el modo activo no tiene datos completos.
  double? effectiveSalary() {
    switch (salaryMode) {
      case 'base':
        final b = salaryBase ?? salaryAmount;
        final v = salaryVariable ?? 0;
        if (b == null || b <= 0) return null;
        return b + v;
      case 'rango':
        final lo = salaryMin, hi = salaryMax;
        if (lo == null || hi == null || lo <= 0 || hi < lo) return null;
        return (lo + hi) / 2;
      default:
        return (salaryAmount != null && salaryAmount! > 0)
            ? salaryAmount
            : null;
    }
  }

  /// Merge tolerante de settings incompletos (repara HMR del web §2).
  static Settings fromJson(Map<String, dynamic> j) {
    final targets = (j['rateTargetAlerts'] as Map?) ?? const {};
    final salary = (j['salary'] as Map?) ?? const {};
    return Settings(
      country: CountryX.from(sOf(j['country'], 'VE')).code,
      autoRefresh: j['autoRefresh'] != false,
      offlineMode: j['offlineMode'] == true,
      pollMinutes: (iOf(j['pollMinutes'], 1)).clamp(1, 60),
      biometricLock: j['biometricLock'] == true,
      sseUrl: sOf(j['sseUrl'], '').trim(),
      onboarded: j['onboarded'] == true,
      calcCurrency: sOf(j['calcCurrency'], 'VES').toUpperCase(),
      spikeAlerts: j['spikeAlerts'] == true,
      spikeThreshold: dOf(j['spikeThreshold'], 2).clamp(0.5, 5),
      spikeWatch: parseSpikeWatch(j['spikeWatch']),
      rateSourcesByModule: ((j['rateSourcesByModule'] as Map?) ?? const {}).map(
        (k, v) => MapEntry(sOf(k), sOf(v)),
      ),
      targetBcv: numOrNull(targets['bcv'] ?? j['targetBcv']),
      // v50: los puntos del promedio se validan contra fuentes VES reales
      // (vivas o manuales); un respaldo viejo con ids retirados se purga y
      // el default calza solo si quedó vacío.
      avgPoints: parseAvgPoints(j['avgPoints']),
      salaryAmount: salary['amount'] != null ? dOf(salary['amount']) : null,
      salaryCurrency: sOf(salary['currency'], 'USD').toUpperCase(),
      salaryMode: switch (sOf(salary['mode'], 'fijo')) {
        'base' => 'base',
        'rango' => 'rango',
        _ => 'fijo',
      },
      salaryBase: salary['base'] != null ? dOf(salary['base']) : null,
      salaryVariable: salary['variable'] != null
          ? dOf(salary['variable'])
          : null,
      salaryMin: salary['min'] != null ? dOf(salary['min']) : null,
      salaryMax: salary['max'] != null ? dOf(salary['max']) : null,
      currencyOrder: sListOf(j['currencyOrder']),
      numMode: sOf(j['numMode'], 'decimales') == 'redondeo'
          ? 'redondeo'
          : 'decimales',
      // v29 (H-26 · R-29a): clamp 2..6 también en fromJson — el tercer sitio
      // del clamp (con setPrecision y _patchSettings): «Completo» jamás rebota.
      precision: (iOf(j['precision'], 4)).clamp(2, 6),
      accountsBiometric: j['accountsBiometric'] == true,
      homeCard: const {'tasa', 'mes', 'actividad'}.contains(sOf(j['homeCard']))
          ? sOf(j['homeCard'])
          : 'tasa',
    );
  }
}

// ─── 1.9 AppData (16 claves: 13 originales + customRates/accounts v23 +
// manualPairRates v42) ───────────────────────────────────────────────

class Budget {
  final double amount;
  final String currency;
  const Budget({this.amount = 0, this.currency = 'VES'});

  Map<String, dynamic> toJson() => {'amount': amount, 'currency': currency};

  static Budget fromJson(Map<String, dynamic> j) =>
      Budget(amount: dOf(j['amount']), currency: sOf(j['currency'], 'VES'));
}

class ConverterState {
  final String from;
  final String to;
  const ConverterState({this.from = 'USD', this.to = 'VES'});

  Map<String, dynamic> toJson() => {'from': from, 'to': to};

  static ConverterState fromJson(Map<String, dynamic> j) {
    final from = sOf(j['from'], 'USD').toUpperCase();
    var to = sOf(j['to'], 'VES').toUpperCase();
    // v57 (Goldfish): el par IGUAL (respaldo viejo/corrupto) se repara al
    // revés — espejo del guard de setConverterPair (§2.1: jamás X→X). Antes
    // el invariante solo se defendía en escritura y el parse revivía el par
    // que el modelo prohíbe (el Conversor caía a «sin tasa» con selects
    // iguales).
    if (to == from) to = from == 'USD' ? 'VES' : 'USD';
    return ConverterState(from: from, to: to);
  }
}

/// Notificación del centro (ring 50, 9 kinds §7/§9.9).
enum NotifKind {
  spike,
  target,
  threshold,
  gap,
  daily,
  reminder,
  bcv,
  test,
  info,
}

extension NotifKindX on NotifKind {
  String get code => enumCode(this);
  static NotifKind from(String? s) {
    for (final k in NotifKind.values) {
      if (enumCode(k) == s) return k;
    }
    return NotifKind.info;
  }
}

class NotificationItem {
  final String id;
  final NotifKind kind;
  final String title;
  final String body;
  final DateTime at;
  final bool read;

  const NotificationItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.read = false,
  });

  NotificationItem copyWith({bool? read}) => NotificationItem(
    id: id,
    kind: kind,
    title: title,
    body: body,
    at: at,
    read: read ?? this.read,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.code,
    'title': title,
    'body': body,
    'at': at.toIso8601String(),
    'read': read,
  };

  static NotificationItem fromJson(Map<String, dynamic> j) => NotificationItem(
    id: sOf(j['id']),
    kind: NotifKindX.from(sOf(j['kind'], 'info')),
    title: sOf(j['title']),
    body: sOf(j['body']),
    at: dtOf(j['at']) ?? DateTime.now(),
    read: j['read'] == true,
  );
}

/// Conversión reciente del conversor (quick-tools, máx 10).
class RecentConversion {
  final double amount;
  final String from;
  final String to;
  final DateTime at;

  const RecentConversion({
    required this.amount,
    required this.from,
    required this.to,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
    'amount': amount,
    'from': from,
    'to': to,
    'at': at.toIso8601String(),
  };

  static RecentConversion fromJson(Map<String, dynamic> j) => RecentConversion(
    amount: dOf(j['amount']),
    from: sOf(j['from'], 'USD'),
    to: sOf(j['to'], 'VES'),
    at: dtOf(j['at']) ?? DateTime.now(),
  );
}

/// Snapshot diario de una fuente (rate-history, 180 días).
class SnapshotPoint {
  final String sourceId;
  final String day; // YYYY-MM-DD
  final double rate;

  const SnapshotPoint({
    required this.sourceId,
    required this.day,
    required this.rate,
  });

  Map<String, dynamic> toJson() => {
    'sourceId': sourceId,
    'day': day,
    'rate': rate,
  };

  static SnapshotPoint fromJson(Map<String, dynamic> j) => SnapshotPoint(
    sourceId: sOf(j['sourceId']),
    day: sOf(j['day']),
    rate: dOf(j['rate']),
  );

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Tasa personalizada con nombre (v23 · comparativa CalculaYa 1.1.0):
/// «Zelle», «Efectivo», «Binance»… vive junto al BCV/paralelo con su
/// brecha porcentual; al tocarla se aplica por el mecanismo manual
/// EXISTENTE del motor ('ves-manual'), sin tocar el core (§3).
class CustomRate {
  const CustomRate({
    required this.id,
    required this.name,
    required this.bsPerUsd,
  });

  final String id;
  final String name;

  /// Bs por USD (positiva, finita).
  final double bsPerUsd;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'bsPerUsd': bsPerUsd,
  };

  static CustomRate? tryParse(Map j) {
    final id = sOf(j['id']);
    final name = sOf(j['name']).trim();
    final v = dOf(j['bsPerUsd']);
    if (id.isEmpty || name.isEmpty || v <= 0 || !v.isFinite) return null;
    return CustomRate(id: id, name: name, bsPerUsd: v);
  }
}

// ─── Lectura de datos de cobro (v50 · orden del dueño) ─────────────────────
// Facilitar la LECTURA de los datos que el usuario comparte: teléfono,
// cédula y números de cuenta largos se muestran con su formato propio —
// «0414-1234567» · «V-12.345.678» · «0102 0345 6789 0123 4567» — igual
// que los pinta cualquier app bancaria al confirmar una operación.

/// Solo dígitos de [s] (espacios, puntos y guiones fuera).
String soloDigitos(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

/// Documento venezolano legible: «V12345678» → «V-12.345.678». Acepta el
/// tipo pegado o separado («V-12345678», «v 12345678», «12345678»); sin
/// tipo conocido devuelve los dígitos tal cual. J (jurídico) se respeta
/// con su prefijo de RIF si viene completo («J123456789»).
String fmtDocVe(String s) {
  final raw = s.trim().toUpperCase();
  if (raw.isEmpty) return '';
  final tipo = raw[0];
  final tieneTipo = 'VEJGP'.contains(tipo) && raw.length > 1;
  final digitos = soloDigitos(tieneTipo ? raw.substring(1) : raw);
  if (digitos.isEmpty) return tieneTipo ? '$tipo-' : '';
  final millares = StringBuffer();
  for (var i = 0; i < digitos.length; i++) {
    if (i > 0 && (digitos.length - i) % 3 == 0) millares.write('.');
    millares.write(digitos[i]);
  }
  return tieneTipo ? '$tipo-$millares' : '$millares';
}

/// Teléfono móvil venezolano legible: «04141234567» → «0414-123 4567»
/// (v53: prefijo + guion + 3 + espacio + 4 — como lo pinta cualquier app
/// bancaria al confirmar; antes los 7 restantes viajaban pegados). Otras
/// longitudes se devuelven con su agrupación natural por pares desde el
/// final (fijos 0212…).
String fmtPhoneVe(String s) {
  final d = soloDigitos(s);
  if (d.isEmpty) return '';
  if (d.length == 11 && d.startsWith('0')) {
    return '${d.substring(0, 4)}-${d.substring(4, 7)} ${d.substring(7)}';
  }
  if (d.length == 10) return '${d.substring(0, 3)}-${d.substring(3, 6)}-${d.substring(6)}';
  return d;
}

/// Números de cuenta largos legibles: agrupa los dígitos de 4 en 4 desde
/// la izquierda («01020345678901234567» → «0102 0345 6789 0123 4567»).
/// Cadena corta (< 12 dígitos) se devuelve tal cual (routing de 9, no se
/// fragmenta un número que ya se lee entero).
String fmtDigits4(String s) {
  final d = soloDigitos(s);
  if (d.length < 12) return s.trim();
  final sb = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i > 0 && i % 4 == 0) sb.write(' ');
    sb.write(d[i]);
  }
  return sb.toString();
}

/// Número de cuenta por país: VE agrupa de 4 en 4 (20 dígitos), MX agrupa
/// la CLABE de 4 en 4 (18), US agrupa de 4 en 4 cuando es largo y el
/// routing de 9 queda entero, CO agrupa las cuentas largas (v53: se
/// quedaba pegado — la «lectura facilitada» v50 era para todos).
String fmtAccountNumber(String s, String country) =>
    country == 'MX' || country == 'VE' || country == 'US' || country == 'CO'
        ? fmtDigits4(s)
        : s.trim();

/// Tipos de documento de identidad por país (v50 · calibración del dueño:
/// «¿qué necesita una operación de verdad?»). Venezuela: V (venezolano) ·
/// E (extranjero) · J (jurídico) · G (gobierno) · P (pasaporte) — los cinco
/// que acepta el Pago Móvil. Colombia: CC · CE · NIT · TI · PA. Brasil:
/// CPF · CNPJ (v53).
const Map<String, List<String>> kDocTypesByCountry = {
  'VE': ['V', 'E', 'J', 'G', 'P'],
  'CO': ['CC', 'CE', 'NIT', 'TI', 'PA'],
  'BR': ['CPF', 'CNPJ'],
};

/// Documento legible del país: VE «V-12.345.678» (tipo elegido + dígitos)
/// · CO «CC 1.020.304.050» (con puntos de miles) · resto tal cual (RFC/US
/// no se fragmentan). Acepta el docId venga con o sin prefijo de tipo.
String docDisplay(String country, String docType, String docId) {
  // v53: el PASAPORTE es alfanumérico (p. ej. «VA123456») — soloDigitos lo
  // degollaba a «P-123.456». Se conserva tal cual, en mayúsculas.
  if (country == 'VE' && docType == 'P') {
    final alnum = docId
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return alnum.isEmpty ? '' : 'P-$alnum';
  }
  final digits = soloDigitos(docId);
  if (country == 'VE') {
    // Con tipo elegido: tipo + dígitos; sin tipo (respaldo viejo): el
    // prefijo que traiga el propio docId («V12345678» → «V-12.345.678»).
    if (docType.isNotEmpty && 'VEJGP'.contains(docType)) {
      return fmtDocVe('$docType$digits');
    }
    return fmtDocVe(docId);
  }
  if (country == 'CO') {
    final dots = digits.isEmpty ? docId.trim() : _groupThousands(digits);
    return docType.isEmpty ? dots : '$docType $dots';
  }
  if (country == 'BR') {
    // v53: CPF 123.456.789-01 · CNPJ 12.345.678/0001-90 — la presentación
    // estándar en la que un cajero brasileño confirma la cuenta.
    if (docType == 'CPF' && digits.length == 11) {
      return 'CPF ${digits.substring(0, 3)}.${digits.substring(3, 6)}.'
          '${digits.substring(6, 9)}-${digits.substring(9)}';
    }
    if (docType == 'CNPJ' && digits.length == 14) {
      return 'CNPJ ${digits.substring(0, 2)}.${digits.substring(2, 5)}.'
          '${digits.substring(5, 8)}/${digits.substring(8, 12)}-'
          '${digits.substring(12)}';
    }
    final grouped = digits.isEmpty ? docId.trim() : _groupThousands(digits);
    return docType.isEmpty ? grouped : '$docType $grouped';
  }
  return docId.trim();
}

String _groupThousands(String digits) {
  final sb = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) sb.write('.');
    sb.write(digits[i]);
  }
  return sb.toString();
}

/// Tipo de cuenta de cobro (v30 · H-43): el tipo DECIDE los datos —
/// Pago Móvil (banco + cédula + teléfono), Transferencia (banco + tipo +
/// número de 20 + cédula) o Zelle (titular + email/teléfono de EE. UU.).
enum PayAccountKind {
  pagoMovil('Pago Móvil'),
  transferencia('Transferencia'),
  zelle('Zelle');

  const PayAccountKind(this.label);

  /// Nombre corto para UI (picker del alta, fila de la cuenta).
  final String label;

  /// Valor estable del JSON (tryParse tolera además los respaldos viejos
  /// SIN kind: con número → transferencia; sin número y con teléfono →
  /// pago móvil — sin pérdida de datos).
  String get wire => name;

  static PayAccountKind? tryParseKind(String? raw) => switch (raw?.trim()) {
    'pagoMovil' => PayAccountKind.pagoMovil,
    'transferencia' => PayAccountKind.transferencia,
    'zelle' => PayAccountKind.zelle,
    _ => null,
  };
}

/// Cuenta propia de cobro (v23 · comparativa CalculaYa; v30 · H-43 el tipo
/// decide los datos): **Pago Móvil** (banco + cédula + teléfono — SIN tipo
/// ni número), **Transferencia** (banco + tipo + número de 20 + cédula) o
/// **Zelle** (titular + email/teléfono US). La fila, la copia, el mensaje
/// de cobro y la tarjeta 1080×1080 renderizan EXACTAMENTE las líneas del
/// tipo ([dataLines], única fuente de verdad). Dato SENSIBLE: vive SOLO en
/// el teléfono (allowBackup=false desde v20.4) y puede blindarse con huella.
class PayAccount {
  const PayAccount({
    required this.id,
    required this.kind,
    this.bank = '',
    this.type = 'corriente',
    this.number = '',
    this.docId = '',
    this.docType = '',
    this.phone = '',
    this.concept = '',
    this.label = '',
    this.holderName = '',
    this.country = 'VE',
    this.routing = '',
    this.isDefault = false,
  });

  final String id;

  /// El tipo de cobro — decide qué campos existen (v30 · H-43).
  final PayAccountKind kind;

  /// Alias corto que el usuario le pone a la cuenta (v27).
  final String label;

  /// Titular (Zelle: el nombre del dueño de la cuenta US).
  final String holderName;

  /// Nombre del banco tal como se muestra (kVkBanks) — pago móvil y
  /// transferencia; el Zelle no lleva banco.
  final String bank;

  /// 'corriente' | 'ahorro' — SOLO transferencia.
  final String type;

  /// Número de cuenta — SOLO transferencia (20 dígitos en la mayoría de
  /// los bancos).
  final String number;

  /// Cédula (V/E + dígitos) — pago móvil y transferencia.
  final String docId;

  /// v50 · TIPO del documento personal (calibración del dueño): VE exige
  /// elegirlo (V · E · J · G · P — los que acepta la red de Pago Móvil) y
  /// CO también (CC · CE · NIT · TI · PA). Vacío = respaldo viejo migrado
  /// (tryParse lo deriva del prefijo del docId o calza 'V').
  final String docType;

  /// Teléfono vinculado al pago móvil — o el email/teléfono US del Zelle.
  final String phone;

  /// v50 · Concepto del cobro (OPCIONAL, solo Pago Móvil VE): algunos
  /// bancos lo piden al pagar; el usuario lo escribe una vez y viaja con
  /// el cobro. Vacío = no se pinta línea ni se comparte.
  final String concept;

  /// País de la cuenta (v42): decide el catálogo de bancos y los campos
  /// de registro («VE» · «CO» · «MX» · «US»). Las cuentas viejas sin el
  /// campo migran como venezolanas.
  final String country;

  /// Routing ABA (9 dígitos) — SOLO transferencia en EE. UU.
  final String routing;

  /// Cuenta que el Conversor usa por defecto al armar un cobro (v27).
  final bool isDefault;

  bool get isSavings => type == 'ahorro';

  String get typeLabel => isSavings ? 'Ahorro' : 'Corriente';

  /// ¿Cobra en bolívares? (v30 · H-43): la hoja de Pago Móvil del
  /// Conversor solo arma cobros en Bs — el Zelle (USD) no entra.
  bool get cobraEnBs => country == 'VE' && kind != PayAccountKind.zelle;

  String get countryLabel => switch (country) {
    'CO' => 'Colombia',
    'MX' => 'México',
    'US' => 'Estados Unidos',
    'BR' => 'Brasil',
    _ => 'Venezuela',
  };

  String get countryFlagAsset => switch (country) {
    'CO' => 'assets/flags/co.png',
    'MX' => 'assets/flags/mx.png',
    'US' => 'assets/flags/us.png',
    'BR' => 'assets/flags/br.png',
    _ => 'assets/flags/ve.png',
  };

  /// Lo que se muestra como título: alias si existe; si no, la identidad
  /// natural del tipo.
  String get displayLabel {
    final alias = label.trim();
    if (alias.isNotEmpty) return alias;
    return switch (kind) {
      PayAccountKind.pagoMovil => '$bank · ${PayAccountKind.pagoMovil.label}',
      PayAccountKind.transferencia => '$bank · $typeLabel',
      PayAccountKind.zelle =>
        holderName.trim().isEmpty
            ? PayAccountKind.zelle.label
            : '${PayAccountKind.zelle.label} · ${holderName.trim()}',
    };
  }

  /// v53: el rótulo del documento venezolano dice lo que ES — RIF para
  /// J/G (lo que pide la operación), Doc. para pasaporte; «C.I» solo
  /// para cédulas V/E.
  String get _docLabelVe => switch (docType) {
    'J' || 'G' => 'RIF',
    'P' => 'Doc.',
    _ => 'C.I',
  };

  /// Las líneas EXACTAS del tipo (v30 · H-43 + v50): única fuente de verdad
  /// de la fila, la copia, el mensaje de cobro y la tarjeta. Ningún campo
  /// cruzado fuera (R-30b: la transferencia NO renderiza «Teléfono»); los
  /// campos vacíos (respaldos viejos migrados) no pintan línea.
  /// v50 · LECTURA FACILITADA (orden del dueño): cada dato viaja con su
  /// formato humano — «Banesco · 0134» (nombre + id de la red bancaria) ·
  /// «C.I: V-12.345.678» · «0414-123 4567» — y el tipo de documento se
  /// antepone porque la operación lo exige.
  List<(String, String)> get dataLines => [
    for (final (label, value) in switch (kind) {
      PayAccountKind.pagoMovil => [
        ('Banco', country == 'VE' ? bankWithCode(bank) : bank),
        (_docLabelVe, docDisplay('VE', docType, docId)),
        ('Teléfono', fmtPhoneVe(phone)),
        if (concept.trim().isNotEmpty) ('Concepto', concept.trim()),
      ],
      PayAccountKind.transferencia => switch (country) {
        'US' => [
            ('Banco', bank),
            ('Routing', routing),
            // v53: sin «Cuenta Corriente» — el tipo no existe en el alta
            // de EE. UU. (no se pregunta) y el default ve-cismo mentía.
            ('Cuenta', fmtAccountNumber(number, 'US')),
          ],
        'MX' => [
            ('Banco', bank),
            ('CLABE', fmtAccountNumber(number, 'MX')),
            ('RFC', docId),
          ],
        'CO' => [
            ('Banco', bank),
            ('Cuenta ${typeLabel.toLowerCase()}', fmtAccountNumber(number, 'CO')),
            ('Cédula', docDisplay('CO', docType, docId)),
          ],
        'BR' => [
            // v53: Brasil — agência + cuenta + documento (la operación
            // real de un banco brasileño; el «routing» guarda la agência).
            ('Banco', bank),
            ('Agência', routing),
            ('Cuenta', number),
            (docType.isEmpty ? 'Documento' : docType, docDisplay('BR', docType, docId)),
          ],
        _ => [
            ('Banco', bankWithCode(bank)),
            ('Cuenta ${typeLabel.toLowerCase()}', fmtAccountNumber(number, 'VE')),
            (_docLabelVe, docDisplay('VE', docType, docId)),
          ],
      },
      PayAccountKind.zelle => [
        ('Titular', holderName.trim()),
        ('Zelle', phone),
      ],
    })
      if (value.trim().isNotEmpty) (label, value),
  ];

  /// Validación dura POR TIPO (v30 · R-30c/R-30d): qué falta para que la
  /// cuenta exista. v50: el Pago Móvil exige lo que exige la operación
  /// real — banco, tipo + número de documento y teléfono; la transferencia,
  /// banco + número + documento; Zelle, titular + contacto. Vacía =
  /// cuenta válida.
  List<String> get missingFields => switch (kind) {
    PayAccountKind.pagoMovil => [
      if (bank.trim().isEmpty) 'el banco',
      if (docId.trim().isEmpty) 'el tipo y número de documento',
      if (phone.trim().isEmpty) 'el teléfono',
    ],
    PayAccountKind.transferencia => [
      if (bank.trim().isEmpty) 'el banco',
      if (country == 'US' && routing.trim().isEmpty) 'el routing (9 dígitos)',
      // v53: en Brasil la agência es parte de la operación (routing).
      if (country == 'BR' && routing.trim().isEmpty) 'la agência (4 o 5 dígitos)',
      if (number.trim().isEmpty)
        country == 'MX' ? 'la CLABE (18 dígitos)' : 'el número de cuenta',
      if (country != 'US' && country != 'MX' && docId.trim().isEmpty)
        'el tipo y número de documento',
    ],
    PayAccountKind.zelle => [
      if (holderName.trim().isEmpty) 'el titular',
      if (phone.trim().isEmpty) 'el correo o teléfono de EE. UU.',
    ],
  };

  PayAccount copyWith({
    PayAccountKind? kind,
    String? label,
    bool? isDefault,
    String? bank,
    String? type,
    String? number,
    String? docId,
    String? docType,
    String? phone,
    String? concept,
    String? holderName,
    String? country,
    String? routing,
  }) => PayAccount(
    id: id,
    kind: kind ?? this.kind,
    bank: bank ?? this.bank,
    type: type ?? this.type,
    number: number ?? this.number,
    docId: docId ?? this.docId,
    docType: docType ?? this.docType,
    phone: phone ?? this.phone,
    concept: concept ?? this.concept,
    label: label ?? this.label,
    holderName: holderName ?? this.holderName,
    country: country ?? this.country,
    routing: routing ?? this.routing,
    isDefault: isDefault ?? this.isDefault,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.wire,
    'bank': bank,
    'type': type,
    'number': number,
    'docId': docId,
    'docType': docType,
    'phone': phone,
    'concept': concept,
    'label': label,
    'holderName': holderName,
    'country': country,
    'routing': routing,
    'isDefault': isDefault,
  };

  /// Parsea el JSON de Hive/respaldo. Migración de respaldos VIEJOS sin
  /// `kind` (v30 · H-43, sin pérdida de datos — única vía en Hive y
  /// respaldo): con número → transferencia; sin número y con teléfono →
  /// pago móvil.
  static PayAccount? tryParse(Map j) {
    final id = sOf(j['id']);
    if (id.isEmpty) return null;
    final bank = sOf(j['bank']).trim();
    final number = sOf(j['number']).trim();
    final phone = sOf(j['phone']).trim();
    final kind =
        PayAccountKind.tryParseKind(sOf(j['kind'])) ??
        (number.isNotEmpty
            ? PayAccountKind.transferencia
            : (phone.isNotEmpty ? PayAccountKind.pagoMovil : null));
    if (kind == null) return null;
    // Lo esencial por tipo (el resto viaja tal cual — nada se pierde).
    switch (kind) {
      case PayAccountKind.pagoMovil:
        if (bank.isEmpty && phone.isEmpty) return null;
      case PayAccountKind.transferencia:
        if (bank.isEmpty || number.isEmpty) return null;
      case PayAccountKind.zelle:
        if (phone.isEmpty && sOf(j['holderName']).trim().isEmpty) {
          return null;
        }
    }
    return PayAccount(
      id: id,
      kind: kind,
      bank: bank,
      type: sOf(j['type'], 'corriente') == 'ahorro' ? 'ahorro' : 'corriente',
      number: number,
      docId: sOf(j['docId']).trim(),
      // v50: el tipo de documento viaja explícito; respaldos viejos lo
      // derivan del prefijo del docId («V123…» → V) o calzan el default
      // del país (VE 'V' · CO 'CC').
      docType: _migrateDocType(
        sOf(j['docType']).trim().toUpperCase(),
        sOf(j['docId']).trim(),
        sOf(j['country'], 'VE').toUpperCase(),
      ),
      phone: phone,
      concept: sOf(j['concept']).trim(),
      label: sOf(j['label']).trim(),
      holderName: sOf(j['holderName']).trim(),
      country:
          const {
            'VE',
            'CO',
            'MX',
            'US',
            'BR',
          }.contains(sOf(j['country'], 'VE').toUpperCase())
          ? sOf(j['country'], 'VE').toUpperCase()
          : 'VE',
      routing: sOf(j['routing']).trim(),
      isDefault: j['isDefault'] == true,
    );
  }

  /// v50: tipo de documento de un respaldo viejo — explícito si viene; si
  /// no, derivado del prefijo del docId («V123…», «E456…»); si tampoco,
  /// el default del país (VE 'V' · CO 'CC'; MX/US no llevan tipo).
  static String _migrateDocType(String raw, String docId, String country) {
    final tipos = kDocTypesByCountry[country] ?? const <String>[];
    if (raw.isNotEmpty && tipos.contains(raw)) return raw;
    final prefix = docId.trim().toUpperCase();
    if (prefix.isNotEmpty) {
      // VE pega el tipo al número («V12345678»); CO lo escribe aparte o con
      // espacios («CC 123…»). Un solo token que inicie con un tipo válido
      // cuenta como prefijo.
      for (final t in tipos) {
        if (prefix.startsWith(t)) return t;
      }
    }
    return country == 'VE' ? 'V' : (country == 'CO' ? 'CC' : '');
  }
}

/// Estado completo persistido (§1.9 AppData, 16 claves: 13 originales +
/// customRates/accounts v23 + manualPairRates v42).
class AppData {
  final int version;
  final RateBoard board;
  final Map<String, String> rateSource; // CurrencyCode → sourceId
  final Map<String, double> manualRates; // sourceId → valor
  /// v42: tasas manuales de PAR («COP/VES» → 1 COP = X VES). El usuario
  /// define el cruce que usa, sin derivar por USD; la clave se normaliza
  /// siempre como `BASE/QUOTE` en orden canónico.
  final Map<String, double> manualPairRates;
  final ConverterState converter;
  final List<Product> products;
  final List<Transaction> transactions;
  final List<CartItem> cart;
  final List<Purchase> purchases;
  final Budget budget;
  final List<BasketItem> basket;
  final List<String> stores;
  final Settings settings;
  final List<CustomRate> customRates; // v23: tasas propias con nombre (máx 8)
  final List<PayAccount> accounts; // v23: cuentas y Pago Móvil (máx 4)

  const AppData({
    this.version = kDataVersion,
    this.board = const RateBoard.empty(),
    this.rateSource = const {
      'USD': 'usd',
      'VES': 'ves-bcv',
      'COP': 'cop-trm',
      'EUR': 'eur-ves-oficial',
      'BRL': 'brl-br',
      'MXN': 'mxn-banxico',
    },
    this.manualRates = const {},
    this.manualPairRates = const {},
    this.converter = const ConverterState(),
    this.products = const [],
    this.transactions = const [],
    this.cart = const [],
    this.purchases = const [],
    this.budget = const Budget(),
    this.basket = const [],
    this.stores = const [],
    this.settings = const Settings(),
    this.customRates = const [],
    this.accounts = const [],
  });

  /// Copia tipada (v22.0 · rendimiento): sustituye al round-trip
  /// `AppData.fromJson(toJson())` que serializaba TODO el estado (todos los
  /// productos con sus registros, compras, notificaciones…) en CADA
  /// mutación — cada tap del carrito y cada tecla del conversor pagaban
  /// serializar miles de objetos. Con copyWith la mutación es O(campo):
  /// solo cambia la lista/campo tocado y el resto viaja por referencia.
  /// Misma semántica: los argumentos ya llegan tipados y válidos, así que
  /// la normalización del fromJson no aportaba nada aquí.
  AppData copyWith({
    int? version,
    RateBoard? board,
    Map<String, String>? rateSource,
    Map<String, double>? manualRates,
    Map<String, double>? manualPairRates,
    ConverterState? converter,
    List<Product>? products,
    List<Transaction>? transactions,
    List<CartItem>? cart,
    List<Purchase>? purchases,
    Budget? budget,
    List<BasketItem>? basket,
    List<String>? stores,
    Settings? settings,
    List<CustomRate>? customRates,
    List<PayAccount>? accounts,
  }) => AppData(
    version: version ?? this.version,
    board: board ?? this.board,
    rateSource: rateSource ?? this.rateSource,
    manualRates: manualRates ?? this.manualRates,
    manualPairRates: manualPairRates ?? this.manualPairRates,
    converter: converter ?? this.converter,
    products: products ?? this.products,
    transactions: transactions ?? this.transactions,
    cart: cart ?? this.cart,
    purchases: purchases ?? this.purchases,
    budget: budget ?? this.budget,
    basket: basket ?? this.basket,
    stores: stores ?? this.stores,
    settings: settings ?? this.settings,
    customRates: customRates ?? this.customRates,
    accounts: accounts ?? this.accounts,
  );

  Map<String, dynamic> toJson() => {
    'version': version,
    'board': board.toJson(),
    'rateSource': rateSource,
    'manualRates': manualRates,
    'manualPairRates': manualPairRates,
    'converter': converter.toJson(),
    'products': products.map((e) => e.toJson()).toList(),
    'transactions': transactions.map((e) => e.toJson()).toList(),
    'cart': cart.map((e) => e.toJson()).toList(),
    'purchases': purchases.map((e) => e.toJson()).toList(),
    'budget': budget.toJson(),
    'basket': basket.map((e) => e.toJson()).toList(),
    'stores': stores,
    'settings': settings.toJson(),
    'customRates': customRates.map((e) => e.toJson()).toList(),
    'accounts': accounts.map((e) => e.toJson()).toList(),
  };

  static AppData fromJson(Map<String, dynamic> j) => AppData(
    version: iOf(j['version'], kDataVersion),
    board: j['board'] is Map
        ? RateBoard.fromJson(Map<String, dynamic>.from(j['board'] as Map))
        : const RateBoard.empty(),
    rateSource: ((j['rateSource'] as Map?) ?? const {}).map(
      (k, v) => MapEntry(sOf(k).toUpperCase(), sOf(v)),
    ),
    manualRates: ((j['manualRates'] as Map?) ?? const {}).map(
      (k, v) => MapEntry(sOf(k), dOf(v)),
    ),
    manualPairRates: ((j['manualPairRates'] as Map?) ?? const {}).map(
      (k, v) => MapEntry(sOf(k), dOf(v)),
    ),
    converter: j['converter'] is Map
        ? ConverterState.fromJson(
            Map<String, dynamic>.from(j['converter'] as Map),
          )
        : const ConverterState(),
    products: (j['products'] is List
        ? (j['products'] as List)
              .whereType<Map>()
              .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <Product>[]),
    transactions: (j['transactions'] is List
        ? (j['transactions'] as List)
              .whereType<Map>()
              .map((e) => Transaction.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <Transaction>[]),
    cart: (j['cart'] is List
        ? (j['cart'] as List)
              .whereType<Map>()
              .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <CartItem>[]),
    purchases: (j['purchases'] is List
        ? (j['purchases'] as List)
              .whereType<Map>()
              .map((e) => Purchase.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <Purchase>[]),
    budget: j['budget'] is Map
        ? Budget.fromJson(Map<String, dynamic>.from(j['budget'] as Map))
        : const Budget(),
    basket: (j['basket'] is List
        ? (j['basket'] as List)
              .whereType<Map>()
              .map((e) => BasketItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <BasketItem>[]),
    stores: sListOf(j['stores']),
    // v29 (H-35): la clave «templates» de respaldos viejos se IGNORA —
    // el modelo ya no la lee ni la escribe (carga sin romper).
    settings: j['settings'] is Map
        ? Settings.fromJson(Map<String, dynamic>.from(j['settings'] as Map))
        : const Settings(),
    customRates: (j['customRates'] is List
        ? (j['customRates'] as List)
              .whereType<Map>()
              .map((e) => CustomRate.tryParse(Map<String, dynamic>.from(e)))
              .whereType<CustomRate>()
              .take(8)
              .toList()
        : const <CustomRate>[]),
    accounts: (j['accounts'] is List
        ? (j['accounts'] as List)
              .whereType<Map>()
              .map((e) => PayAccount.tryParse(Map<String, dynamic>.from(e)))
              .whereType<PayAccount>()
              .take(4)
              .toList()
        : const <PayAccount>[]),
  );
}

// ─── 1.10 Semillas del catálogo VE (21 productos, CATALOG_VE del web) ──────

class CatalogSeed {
  final String name;
  final String? barcode;
  final ProductCategory category;
  final Presentation presentation;
  final double size;
  final String? sizeUnit;

  const CatalogSeed(
    this.name, {
    this.barcode,
    required this.category,
    required this.presentation,
    required this.size,
    this.sizeUnit,
  });
}

const List<CatalogSeed> kCatalogVE = [
  CatalogSeed(
    'Harina de maíz blanco',
    barcode: '7590211000012',
    category: ProductCategory.alimentos,
    presentation: Presentation.weight,
    size: 1000,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Arroz blanco',
    barcode: '7590211000029',
    category: ProductCategory.alimentos,
    presentation: Presentation.weight,
    size: 1000,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Pasta larga',
    barcode: '7590211000036',
    category: ProductCategory.alimentos,
    presentation: Presentation.weight,
    size: 1000,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Aceite de maíz',
    barcode: '7590211000043',
    category: ProductCategory.alimentos,
    presentation: Presentation.volume,
    size: 1000,
    sizeUnit: 'ml',
  ),
  CatalogSeed(
    'Azúcar refinada',
    barcode: '7590211000050',
    category: ProductCategory.alimentos,
    presentation: Presentation.weight,
    size: 1000,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Café molido',
    barcode: '7590211000067',
    category: ProductCategory.bebidas,
    presentation: Presentation.weight,
    size: 250,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Leche en polvo',
    barcode: '7590211000074',
    category: ProductCategory.alimentos,
    presentation: Presentation.weight,
    size: 900,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Margarina',
    barcode: '7590211000081',
    category: ProductCategory.alimentos,
    presentation: Presentation.weight,
    size: 500,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Atún en lata',
    barcode: '7590211000098',
    category: ProductCategory.alimentos,
    presentation: Presentation.weight,
    size: 140,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Refresco 2 litros',
    barcode: '7590211000104',
    category: ProductCategory.bebidas,
    presentation: Presentation.volume,
    size: 2000,
    sizeUnit: 'ml',
  ),
  CatalogSeed(
    'Agua mineral',
    barcode: '7590211000111',
    category: ProductCategory.bebidas,
    presentation: Presentation.volume,
    size: 1000,
    sizeUnit: 'ml',
  ),
  CatalogSeed(
    'Cerveza lata',
    barcode: '7590211000128',
    category: ProductCategory.bebidas,
    presentation: Presentation.unit,
    size: 355,
    sizeUnit: 'ml',
  ),
  CatalogSeed(
    'Detergente en polvo',
    barcode: '7590211000135',
    category: ProductCategory.limpieza,
    presentation: Presentation.weight,
    size: 900,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Jabón de baño',
    barcode: '7590211000142',
    category: ProductCategory.higiene,
    presentation: Presentation.unit,
    size: 110,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Papel higiénico 4 rollos',
    barcode: '7590211000159',
    category: ProductCategory.higiene,
    presentation: Presentation.pack,
    size: 4,
    sizeUnit: null,
  ),
  CatalogSeed(
    'Pasta dental',
    barcode: '7590211000166',
    category: ProductCategory.higiene,
    presentation: Presentation.weight,
    size: 90,
    sizeUnit: 'g',
  ),
  CatalogSeed(
    'Shampoo',
    barcode: '7590211000173',
    category: ProductCategory.higiene,
    presentation: Presentation.volume,
    size: 400,
    sizeUnit: 'ml',
  ),
  CatalogSeed(
    'Analgésico 500 mg',
    barcode: '7590211000180',
    category: ProductCategory.farmacia,
    presentation: Presentation.pack,
    size: 10,
    sizeUnit: null,
  ),
  CatalogSeed(
    'Antiácido en pastillas',
    barcode: '7590211000197',
    category: ProductCategory.farmacia,
    presentation: Presentation.pack,
    size: 20,
    sizeUnit: null,
  ),
  CatalogSeed(
    'Cable USB-C',
    barcode: '7590211000203',
    category: ProductCategory.tecnologia,
    presentation: Presentation.unit,
    size: 1,
    sizeUnit: null,
  ),
  CatalogSeed(
    'Audífonos básicos',
    barcode: '7590211000210',
    category: ProductCategory.tecnologia,
    presentation: Presentation.unit,
    size: 1,
    sizeUnit: null,
  ),
];
