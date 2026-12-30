/// ─── ValoraVE · Store central (§2 · todas las acciones) ────────────────────
/// Offline-first con Hive: 3 cajas de JSON (data · snapshots · notifs).
/// Persistencia atómica por clave y migraciones por DATA_VERSION. SIN
/// semilla de tasas: primer arranque → `const AppData()` vacío — las tasas
/// llegan de la red en la primera consulta (prohibido inventar cifras).
///
/// v55 (orden del dueño): el OUTBOX de sala se retiró — la cola offline no
/// hacía nada en la práctica (los cambios se difieren, no se encolan: sin
/// enlace el evento simplemente no sale).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:path_provider/path_provider.dart'
    show getApplicationDocumentsDirectory;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/analytics.dart' as an;
import '../core/currencies.dart';
import '../core/models.dart';
import 'board.dart' show summarizeBoard;
import 'ins_server.dart';

/// Nombre de cajas Hive.
const kBoxData = 'valorave.data';
const kBoxSnapshots = 'valorave.snapshots';
const kBoxNotifs = 'valorave.notifs';

/// Clave del snapshot único de estado (spec web: preciove-store).
const _kDataKey = 'store';

/// ─── UNIDAD 1 · snapshots indexados por `sourceId|day` ─────────────────────
/// La caja `valorave.snapshots` pasó de UNA clave legado `'points'` (array con
/// todo el libro) a una clave por punto con valor JSON compacto: la clave
/// ya lleva fuente y día, así que el valor solo lleva la tasa (`{"r":…}`).
/// La migración del legado es de una sola vez, en hydrate, sin perder
/// historial (ver abajo). Sin TypeAdapter rígido: String + jsonEncode como
/// las demás cajas.
const _kLegacySnapshotsKey = 'points';

/// UNIDAD 2 · metadata del histórico en la misma caja: la clave no es
/// `sourceId|day` (hydrate la ignora como punto — el valor no es JSON con
/// 'r') y persistSnapshots no la toca: solo la leen/escriben los accesores
/// de abajo y resetAll la borra con el libro.
const kSnapMetaLastBackfill = 'meta|lastBackfillAt';

/// Clave de almacenamiento de un punto: `sourceId|day`.
String _snapshotKey(String sourceId, String day) => '$sourceId|$day';

/// Valor compacto por punto (ej. `{"r":39.5}`).
String _encodeSnapshotValue(SnapshotPoint p) => jsonEncode({'r': p.rate});

/// Decodifica la pareja clave `sourceId|day` + valor compacto. Tolerante:
/// sin tubería, JSON inválido o sin `r` numérica → null (la clave se ignora,
/// nunca lanza — mismo blindaje del legado corrupto).
SnapshotPoint? _decodeSnapshotEntry(String key, String raw) {
  final i = key.lastIndexOf('|');
  if (i <= 0 || i >= key.length - 1) return null;
  try {
    final v = jsonDecode(raw);
    if (v is! Map) return null;
    final r = v['r'];
    if (r is! num) return null;
    return SnapshotPoint(
      sourceId: key.substring(0, i),
      day: key.substring(i + 1),
      rate: r.toDouble(),
    );
  } catch (_) {
    return null;
  }
}

/// Store observable con todas las acciones del web §2.
class AppStore extends ChangeNotifier {
  AppData _data = const AppData();
  final List<NotificationItem> notifs = [];
  final List<SnapshotPoint> snapshots = [];

  bool _hydrated = false;
  bool get hydrated => _hydrated;

  /// Constructor por defecto: estado vacío hasta hydrate().
  AppStore({bool backgroundWorker = false})
    : this.withData(const AppData(), backgroundWorker: backgroundWorker);

  /// v61 (Goldfish): [backgroundWorker] marca la copia del workmanager — su
  /// memoria es un SNAPSHOT al arrancar la tarea y un `_persist()` completo
  /// desde ahí pisaba en disco las escrituras vivas de la app (lost-update:
  /// compra hecha mientras el worker evaluaba metas se restauraba al JSON
  /// viejo). En modo worker los mutadores DIFIEREN la escritura y
  /// [persistBackgroundPatches] aplica SOLO los parches sobre el JSON
  /// fresco de la caja (read-modify-write de una clave).
  final bool backgroundWorker;

  /// v61: ids de producto con metSince cambiado en modo worker.
  final Set<String> _metSinceTouched = {};

  /// v61: ids de avisos NUEVOS del worker (los hidratados no viajan).
  final Set<String> _notifsAdded = {};

  /// Constructor ligero para WIDGET TESTS: estado inyectado, sin Hive ni
  /// plugins (los unit tests de Hive usan hydrate(testDir:) con test() plano).
  AppStore.withData(this._data, {this.backgroundWorker = false}) {
    _hydrated = true;
  }

  AppData get data => _data;
  RateBoard get board => _data.board;
  Settings get settings => _data.settings;
  List<Product> get products => _data.products;
  List<Transaction> get transactions => _data.transactions;
  List<CartItem> get cart => _data.cart;
  List<Purchase> get purchases => _data.purchases;
  List<String> get stores => _data.stores;
  List<BasketItem> get basket => _data.basket;

  /// IDs únicos GLOBALES (v20.4 · uuid v4): antes `v<microseg><contador>`
  /// colisionaba si dos teléfonos creaban compras/ítems en el mismo
  /// microsegundo y fusionaban la Sala Viva sin internet. v4 es aleatorio
  /// 122 bits: la colisión es irrisoria incluso fusionando miles de listas.
  static const Uuid _uuid = Uuid();
  String newId() => _uuid.v4();

  // ─── Motor activo ───────────────────────────────────────────────────────

  /// Contexto de tasas del módulo [module]: global + override por módulo.
  RateContext contextOf({RateModule? module}) {
    final selected = <Currency, String>{
      for (final e in _data.rateSource.entries)
        CurrencyX.from(e.key): RateSource.validSourceId(
          CurrencyX.from(e.key),
          e.value,
        ),
    };
    if (module != null) {
      // Overrides 'modulo:DIVISA' (validados contra sourcesFor).
      _data.settings.rateSourcesByModule.forEach((key, sourceId) {
        final parts = key.split(':');
        if (parts.length != 2) return;
        if (RateModuleX.from(parts[0]) == module) {
          final c = CurrencyX.from(parts[1]);
          final valid = RateSource.validSourceId(c, sourceId);
          // v57 (Goldfish): un id muerto o desconocido NO se aplica — el
          // módulo cae a la fuente GLOBAL. El setter ya defendía esta
          // convención («inválido borra»); la lectura ahora también (un
          // respaldo viejo con 'converter:VES': 'ves-parallel' ya no clava
          // Dólar BCV en silencio contra la fuente global del usuario).
          if (valid != sourceId) return;
          selected[c] = valid;
        }
      });
    }
    // Tasas vivas + derivadas + manuales.
    final rates = <String, double>{
      for (final e in _data.board.sources.entries) e.key: e.value.rate,
      ..._data.manualRates,
    };
    // ves-avg SIEMPRE derivado local (§3.1 kind derived). v50: el promedio
    // de los PUNTOS que el usuario eligió (Dólar BCV · USDT · Manual…) —
    // nunca de red, nunca (BCV+paralelo)/2. Solo cuentan los puntos con
    // valor > 0: sin puntos vivos no hay promedio.
    // D2 (Fase 3): la regla de «operandos vivos» vive en
    // avgOfLiveOperands (currencies.dart) — la misma pieza de RateContext.
    final avgVesSiembra = avgOfLiveOperands([
      for (final id in _data.settings.avgPoints)
        if (id != 'ves-avg') rates[id] ?? 0,
    ]);
    if (avgVesSiembra > 0) rates['ves-avg'] = avgVesSiembra;
    // v2.0 (Regla 4): cop-avg derivado LOCALMENTE (TRM + mercado) —
    // jamás de red aunque un proveedor publique un campo «promedio»
    // (§12.1 reforzada). Solo cuentan los operandos con valor > 0.
    // v62 (GF-A3): la regla cuenta operandos, NO exige ambos — era la
    // misma regla que ves-avg pero con la condición contraria: con TRM
    // viva y mercado caído el «Promedio» de COP moría en «sin tasa».
    // D2 (Fase 3): mismo helper único de operandos vivos.
    final avgCopSiembra = avgOfLiveOperands([
      rates['cop-trm'] ?? 0,
      rates['cop-market'] ?? 0,
    ]);
    if (avgCopSiembra > 0) rates['cop-avg'] = avgCopSiembra;
    // v2.0: estatus por fuente para los cruces oficial-referenciales
    // (Regla 2.4 — el cruce hereda el PEOR estado de sus operandos).
    final entryStatus = <String, String>{
      for (final e in _data.board.sources.entries) e.key: e.value.status,
    };
    return RateContext(
      rates: rates,
      selected: selected,
      avgPoints: _data.settings.avgPoints,
      manualPairs: _data.manualPairRates,
      entryStatus: entryStatus,
    );
  }

  /// Fuente seleccionada de una divisa (validada con fallback default).
  String sourceFor(Currency c, {RateModule? module}) =>
      contextOf(module: module).sel(c);

  // ─── 2.1 Tasas / país / conversor ───────────────────────────────────────

  /// setRateBoard: purga sources a ids conocidos; fetchedAt = ahora SIEMPRE.
  /// v2.0: conserva la trazabilidad de cada entrada (provider · capa ·
  /// estatus · verificación) y RESUME el tablero (§6: estatus por divisa,
  /// overall y conteo por capas) en un solo punto de verdad — también los
  /// tableros del SSE y los restaurados de respaldo quedan resumidos.
  void setRateBoard(RateBoard b) {
    final clean = RateBoard(
      sources: {
        for (final e in b.sources.entries)
          if (RateSource.of(e.key) != null) e.key: e.value,
      },
      providers: b.providers,
      degraded: b.degraded,
      lastUpdate: b.lastUpdate ?? DateTime.now(),
      fetchedAt: DateTime.now(),
    );
    _data = _data.copyWith(board: summarizeBoard(clean));
    _persist();
  }

  /// setRateSource: fuente global por moneda (validada).
  void setRateSource(Currency currency, String sourceId) {
    final valid = RateSource.validSourceId(currency, sourceId);
    final rs = {..._data.rateSource, currency.code: valid};
    _data = _data.copyWith(rateSource: rs);
    _persist();
  }

  /// setModuleRateSource: valida vs sourcesFor; null/inválido borra → global.
  void setModuleRateSource(
    RateModule module,
    Currency currency,
    String? sourceId,
  ) {
    final map = {..._data.settings.rateSourcesByModule};
    final key = moduleRateKey(module.code, currency.code);
    if (sourceId == null) {
      map.remove(key);
    } else {
      final valid = RateSource.validSourceId(currency, sourceId);
      if (valid != sourceId) {
        map.remove(key); // inválido → global
      } else {
        map[key] = sourceId;
      }
    }
    _patchSettings(rateSourcesByModule: map);
  }

  /// setManualRate: >0 guarda, <=0 borra.
  void setManualRate(String sourceId, double value) {
    final map = {..._data.manualRates};
    if (value > 0) {
      map[sourceId] = value;
    } else {
      map.remove(sourceId);
    }
    _data = _data.copyWith(manualRates: map);
    _persist();
  }

  /// v50: fija los PUNTOS del promedio `ves-avg` (ids de fuentes VES).
  /// Pasa por [parseAvgPoints]: solo fuentes VES reales, sin duplicados y
  /// con default honesto si la lista queda vacía.
  void setAvgPoints(List<String> ids) {
    _patchSettings(avgPoints: ids);
  }

  /// v42: fija una tasa manual de PAR (1 [base] = [value] [quote]).
  /// La clave se guarda en orden canónico `BASE/QUOTE`; value <= 0 borra.
  void setManualPairRate(Currency base, Currency quote, double value) {
    if (base == quote) return;
    final key = manualPairKey(base, quote);
    final inverse = manualPairKey(quote, base);
    final map = {..._data.manualPairRates};
    // v42 (Goldfish R-2): el par es UNO solo en dos direcciones — al
    // guardar o borrar se retira también la clave inversa, si existiera.
    map.remove(inverse);
    if (value > 0) {
      map[key] = value;
    } else {
      map.remove(key);
    }
    _data = _data.copyWith(manualPairRates: map);
    _persist();
  }

  /// Clave canónica del par manual («COP/VES»).
  static String manualPairKey(Currency base, Currency quote) =>
      '${base.code}/${quote.code}';

  // ─── 2.1b Tasas personalizadas con nombre (v23 · comparativa CalculaYa) ──

  /// Máximo de tasas propias (la fila de Cotización respira: 8 basta).
  static const int kMaxCustomRates = 8;

  /// Agrega una tasa propia. Rechaza nombre vacío/repetido (case-insensitive,
  /// como «A rate with this name already exists» de CalculaYa), valor inválido
  /// y el tope de 8.
  bool addCustomRate(String name, double bsPerUsd) {
    final n = name.trim();
    if (n.isEmpty || n.length > 18 || bsPerUsd <= 0 || !bsPerUsd.isFinite) {
      return false;
    }
    if (_data.customRates.length >= kMaxCustomRates) return false;
    final exists = _data.customRates.any(
      (r) => r.name.toLowerCase() == n.toLowerCase(),
    );
    if (exists) return false;
    _data = _data.copyWith(
      customRates: [
        ..._data.customRates,
        CustomRate(id: newId(), name: n, bsPerUsd: bsPerUsd),
      ],
    );
    _persist();
    return true;
  }

  /// Retira una tasa propia por id.
  void removeCustomRate(String id) {
    _data = _data.copyWith(
      customRates: _data.customRates.where((r) => r.id != id).toList(),
    );
    _persist();
  }

  /// Aplica una tasa propia COMO FUENTE MANUAL de VES (REGLA DE ORO v23:
  /// cero cambios en el core §3 — reusa el mecanismo manual existente y
  /// la activa, como hace el editor manual de siempre).
  void applyCustomRate(CustomRate r) {
    setManualRate('ves-manual', r.bsPerUsd);
    setRateSource(Currency.ves, 'ves-manual');
  }

  /// setConverterPair: par directo del conversor. v19 (orden del dueño): el
  /// par SIEMPRE tiene divisas distintas — nunca «VES → VES». Si llega un
  /// par igual (respaldo viejo o caller descuidado), el otro lado cae al
  /// complemento canónico (USD, o VES si la divisa ES USD).
  void setConverterPair(String from, String to) {
    var f = from.toUpperCase();
    var t = to.toUpperCase();
    if (f == t) {
      t = f == Currency.usd.code ? Currency.ves.code : Currency.usd.code;
    }
    _data = _data.copyWith(
      converter: ConverterState(from: f, to: t),
    );
    _persist();
  }

  /// setCountry: no-op si inválido; set país + fuente EUR del país +
  /// converter USD→moneda del país (§2.1). Si la moneda del país ES USD
  /// (Global/US), el par cae a USD→VES para que el conversor siga útil.
  void setCountry(Country code) {
    _patchSettings(country: code.code);
    final String to = code.currency == Currency.usd
        ? Currency.ves.code
        : code.currency.code;
    _data = _data.copyWith(
      rateSource: {..._data.rateSource, 'EUR': code.eurSource},
      converter: ConverterState(from: Currency.usd.code, to: to),
    );
    _persist();
  }

  void _patchSettings({
    String? country,
    bool? onboarded,
    Map<String, String>? rateSourcesByModule,
    bool? offlineMode,
    int? pollMinutes,
    String? sseUrl,
    String? numMode,
    int? precision,
    bool? precisionGlobal,
    int? topeAlertPct,
    List<String>? avgPoints,
  }) {
    final s = _data.settings;
    final patched = s.copyWith(
      country: country != null ? CountryX.from(country).code : null,
      onboarded: onboarded,
      rateSourcesByModule: rateSourcesByModule,
      offlineMode: offlineMode,
      pollMinutes: pollMinutes,
      sseUrl: sseUrl,
      numMode: numMode == 'redondeo'
          ? 'redondeo'
          : (numMode == null ? null : 'decimales'),
      // v29 (H-26 · R-29a): la escala única viaja clamp 2..6 («Completo» = 6).
      precision: precision?.clamp(2, 6),
      precisionGlobal: precisionGlobal,
      topeAlertPct: topeAlertPct?.clamp(50, 99),
      // v50: los puntos del promedio se validan ANTES de tocar el store
      // (solo fuentes VES reales, default honesto si queda vacío).
      avgPoints: avgPoints == null ? null : parseAvgPoints(avgPoints),
    );
    _data = _data.copyWith(settings: patched);
    _persist();
  }

  /// Modo offline total (v17.2): la app NO consulta ninguna API; todo lo que
  /// se ve sale del libro local (board/snapshots) + tasas manuales.
  void setOfflineMode(bool v) => _patchSettings(offlineMode: v);

  /// Cada cuánto consulta la app las APIs de tasas, en minutos (1..60).
  void setPollMinutes(int m) => _patchSettings(pollMinutes: m.clamp(1, 60));

  /// Precisión decimal visible (v27 · REA CalculaYa; v29 · H-26 escala
  /// única): 2, 3, 4 o 6 («Completo», sin ceros de relleno). v59: este
  /// valor solo se aplica a TODA la app cuando el usuario enciende el
  /// toggle global en Ajustes — el conversor tiene su precisión propia.
  void setPrecision(int v) => _patchSettings(precision: v.clamp(2, 6));

  /// v59: ¿la precisión elegida se aplica a toda la app?
  void setPrecisionGlobal(bool v) => _patchSettings(precisionGlobal: v);

  /// v59 (presupuesto como guía): umbral (%) de aviso del tope de gasto.
  void setTopeAlertPct(int v) => _patchSettings(topeAlertPct: v.clamp(50, 99));

  /// v59 (orden del dueño · precisión local del conversor): la píldora
  /// Redondeo/Preciso del Conversor escribe AQUÍ, no en la precisión
  /// global — afecta únicamente al módulo conversor.
  void setConverterPrecision(int v) {
    _data = _data.copyWith(
      converter: _data.converter.copyWith(precision: v.clamp(2, 6)),
    );
    _persist();
  }

  // ─── 2.1c Cuentas y Pago Móvil (v23 · comparativa CalculaYa) ───────────

  /// Máximo de cuentas propias (CalculaYa no limita; 4 basta y respira).
  static const int kMaxAccounts = 4;

  /// Agrega una cuenta de cobro. Validación DURA por tipo (v30 · H-43):
  /// [PayAccount.missingFields] decide — pago móvil exige banco AND cédula
  /// AND teléfono (R-30d); transferencia, banco + número + cédula; Zelle,
  /// titular + contacto. La UI avisa QUÉ falta por tipo (R-30c); aquí es
  /// el guard final (bool).
  bool addAccount(PayAccount a) {
    if (a.missingFields.isNotEmpty) return false;
    if (_data.accounts.length >= kMaxAccounts) return false;
    final first = _data.accounts.isEmpty;
    final makeDefault = first || a.isDefault;
    final accounts = [
      for (final x in _data.accounts)
        x.copyWith(isDefault: makeDefault ? false : x.isDefault),
      a.copyWith(isDefault: makeDefault),
    ];
    _data = _data.copyWith(accounts: accounts);
    _persist();
    return true;
  }

  /// Retira una cuenta por id. Si era la predeterminada, la primera que
  /// queda toma el relevo (v27 · sistema de cuentas de CalculaYa).
  void removeAccount(String id) {
    final wasDefault = _data.accounts.any((a) => a.id == id && a.isDefault);
    final rest = _data.accounts.where((a) => a.id != id).toList();
    if (wasDefault && rest.isNotEmpty) {
      rest[0] = rest[0].copyWith(isDefault: true);
    }
    _data = _data.copyWith(accounts: rest);
    _persist();
  }

  /// Marca una cuenta como la predeterminada para el cobro (v27).
  void setDefaultAccount(String id) {
    _data = _data.copyWith(
      accounts: [
        for (final a in _data.accounts) a.copyWith(isDefault: a.id == id),
      ],
    );
    _persist();
  }

  /// Cuenta marcada como principal (v27): la estrella, o la primera si
  /// nadie la lleva. Null sin cuentas. La hoja de Pago Móvil del Conversor
  /// parte de esta y filtra además por `cobraEnBs` (v30: el Zelle, en
  /// dólares, no arma cobros en Bs).
  PayAccount? get defaultAccount {
    for (final a in _data.accounts) {
      if (a.isDefault) return a;
    }
    return _data.accounts.isEmpty ? null : _data.accounts.first;
  }

  /// URL del despliegue web con SSE en vivo (17.7): '' apaga el stream.
  void setSseUrl(String v) => _patchSettings(sseUrl: v.trim());

  /// setSetting genérico (§2.5) — camelCase de los campos v12/v13.
  void setSetting(String key, Object? value) {
    final s = _data.settings;
    Settings patched;
    switch (key) {
      case 'country':
        patched = s.copyWith(country: CountryX.from('$value').code);
      case 'autoRefresh':
        patched = s.copyWith(autoRefresh: value == true);
      case 'offlineMode':
        patched = s.copyWith(offlineMode: value == true);
      case 'pollMinutes':
        patched = s.copyWith(
          pollMinutes:
              (value is num ? value.toInt() : int.tryParse('$value') ?? 1)
                  .clamp(1, 60),
        );
      case 'homeCard':
        // v42: tarjeta principal del Inicio (tasa · mes · actividad).
        final v = '$value';
        patched = s.copyWith(
          homeCard: v == 'mes' || v == 'actividad' ? v : 'tasa',
        );
      case 'sseUrl':
        patched = s.copyWith(sseUrl: '$value'.trim());
      case 'calcCurrency':
        patched = s.copyWith(calcCurrency: '$value');
      case 'spikeAlerts':
        patched = s.copyWith(spikeAlerts: value == true);
      case 'spikeThreshold':
        patched = s.copyWith(spikeThreshold: (value as num).toDouble());
      case 'spikeWatch':
        patched = s.copyWith(spikeWatch: (value as List).cast<String>());
      case 'rateTargetAlerts.bcv':
        patched = s.copyWith(
          targetBcv: (value as num?)?.toDouble(),
          clearTargetBcv: value == null,
        );
      // v50: los PUNTOS del promedio del usuario (ves-avg) se fijan desde
      // la hoja de fuentes y Ajustes — misma vía setSetting del resto.
      case 'avgPoints':
        patched = s.copyWith(avgPoints: parseAvgPoints(value as List?));
      case 'salary':
        final m = value as Map?;
        if (m == null) {
          patched = s.copyWith(
            clearSalary: true,
            clearSalaryBase: true,
            clearSalaryVariable: true,
            clearSalaryMin: true,
            clearSalaryMax: true,
          );
        } else if (m['mode'] is String &&
            (m['amount'] ?? m['base'] ?? m['min']) == null) {
          // Solo cambia de modo (chips Fijo/Base/Rango del Home).
          patched = s.copyWith(salaryMode: m['mode'] as String);
        } else {
          patched = s.copyWith(
            salaryAmount: (m['amount'] as num?)?.toDouble(),
            clearSalary: m['amount'] == null && s.salaryMode == 'fijo',
            salaryCurrency: m['currency'] != null ? '${m['currency']}' : null,
            salaryMode: m['mode'] is String ? m['mode'] as String : null,
            salaryBase: (m['base'] as num?)?.toDouble(),
            clearSalaryBase: m['base'] == null,
            salaryVariable: (m['variable'] as num?)?.toDouble(),
            clearSalaryVariable: m['variable'] == null,
            salaryMin: (m['min'] as num?)?.toDouble(),
            clearSalaryMin: m['min'] == null,
            salaryMax: (m['max'] as num?)?.toDouble(),
            clearSalaryMax: m['max'] == null,
          );
        }
      case 'currencyOrder':
        patched = s.copyWith(currencyOrder: (value as List).cast<String>());
      default:
        return;
    }
    _data = _data.copyWith(settings: patched);
    _persist();
  }

  // ─── 2.2 Productos ──────────────────────────────────────────────────────

  Product addProduct(Product p, PriceRecord? firstRecord) {
    final product = Product(
      id: p.id.isEmpty ? newId() : p.id,
      name: p.name,
      barcode: p.barcode,
      category: p.category,
      presentation: p.presentation,
      size: p.size,
      sizeUnit: p.sizeUnit,
      createdAt: DateTime.now(),
      records: firstRecord != null
          ? [
              PriceRecord(
                id: firstRecord.id.isEmpty ? newId() : firstRecord.id,
                price: firstRecord.price,
                originalPrice: firstRecord.originalPrice,
                currency: firstRecord.currency,
                quantity: firstRecord.quantity,
                store: firstRecord.store,
                notes: firstRecord.notes,
                rate: firstRecord.rate,
                sourceId: firstRecord.sourceId,
                date: firstRecord.date,
              ),
            ]
          : [],
    );
    final list = [product, ..._data.products];
    _data = _data.copyWith(products: list);
    final storeName = firstRecord?.store;
    if (storeName != null && storeName.trim().isNotEmpty) addStore(storeName);
    _persist();
    return product;
  }

  void updateProduct(String id, Product patch) {
    final list = _data.products
        .map(
          (p) => p.id == id
              ? p.copyWith(
                  name: patch.name,
                  barcode: patch.barcode,
                  category: patch.category,
                  presentation: patch.presentation,
                  size: patch.size,
                  sizeUnit: patch.sizeUnit,
                  targetPrice: patch.targetPrice,
                  clearTarget: patch.targetPrice == null,
                  targetCurrency: patch.targetCurrency,
                  metSince: patch.metSince,
                  clearMetSince: patch.metSince == null,
                  unavailableSince: patch.unavailableSince,
                  clearUnavailable: patch.unavailableSince == null,
                )
              : p,
        )
        .toList();
    _data = _data.copyWith(products: list);
    _persist();
  }

  /// deleteProduct con cascada de canasta (§2.2).
  void deleteProduct(String id) {
    final list = _data.products.where((p) => p.id != id).toList();
    final basket = _data.basket.where((b) => b.productId != id).toList();
    _data = _data.copyWith(products: list, basket: basket);
    _persist();
  }

  /// addRecord con la tasa activa del módulo.
  void addRecord(String productId, PriceRecord record) {
    // v57 (Goldfish): el alta de tienda sale del map perezoso — antes
    // reasignaba _data, persistía (jsonEncode COMPLETO) y notificaba DENTRO
    // del .map(): doble serialización por alta con tienda nueva + un
    // notifyListeners con el estado intermedio (sin el récord).
    String? nuevaTienda;
    final list = _data.products.map((p) {
      if (p.id != productId) return p;
      final r = PriceRecord(
        id: record.id.isEmpty ? newId() : record.id,
        price: record.price,
        originalPrice: record.originalPrice,
        currency: record.currency,
        quantity: record.quantity,
        store: record.store,
        notes: record.notes,
        rate: record.rate,
        sourceId: record.sourceId,
        date: record.date,
      );
      if ((r.store ?? '').trim().isNotEmpty) nuevaTienda = r.store!;
      // Meta alcanzada: estampa metSince (v13.2) si quedó BAJO meta.
      // v65 (GF-A1 · Goldfish): un récord en 0 (ítem sin tasa que colaba
      // el checkout viejo) NUNCA es «bajo meta» — era una cifra
      // decorativa estampando metSince de mentira.
      var metSince = p.metSince;
      final target = p.targetPrice;
      if (target != null &&
          target > 0 &&
          r.price > 0 &&
          r.price < target * (1 - an.kTargetEps)) {
        metSince ??= r.date;
      } else {
        metSince = null; // vuelve sobre ella → limpia
      }
      return p.copyWith(
        records: [...p.records, r],
        metSince: metSince,
        clearMetSince: metSince == null,
      );
    }).toList();
    var next = _data.copyWith(products: list);
    // La tienda nueva entra UNA vez, con el mismo criterio de addStore:
    // trim + sin duplicados case-insensitive.
    if (nuevaTienda != null) {
      final clean = nuevaTienda!.trim();
      if (clean.isNotEmpty &&
          !next.stores.any((s) => s.toLowerCase() == clean.toLowerCase())) {
        next = next.copyWith(stores: [clean, ...next.stores]);
      }
    }
    _data = next;
    _persist();
  }

  void updateRecord(
    String productId,
    String recordId, {
    double? newUSD,
    double? newOriginal,
    String? store,
    String? notes,
  }) {
    final list = _data.products.map((p) {
      if (p.id != productId) return p;
      final records = p.records.map((r) {
        if (r.id != recordId) return r;
        final newPrice = newUSD ?? r.price;
        return r.copyWith(
          price: newPrice,
          originalPrice: newOriginal ?? r.originalPrice,
          store: store,
          notes: notes,
        );
      }).toList()..sort((a, b) => a.date.compareTo(b.date));
      return p.copyWith(records: records);
    }).toList();
    _data = _data.copyWith(products: list);
    _persist();
  }

  void deleteRecord(String productId, String recordId) {
    final list = _data.products.map((p) {
      if (p.id != productId) return p;
      return p.copyWith(
        records: p.records.where((r) => r.id != recordId).toList(),
      );
    }).toList();
    _data = _data.copyWith(products: list);
    _persist();
  }

  /// setUnavailable: true estampa ahora, false limpia (§2.2).
  void setUnavailable(String productId, bool unavailable) {
    final list = _data.products.map((p) {
      if (p.id != productId) return p;
      return p.copyWith(
        unavailableSince: unavailable ? DateTime.now() : null,
        clearUnavailable: !unavailable,
      );
    }).toList();
    _data = _data.copyWith(products: list);
    _persist();
  }

  /// setTarget: >0 guarda, <=0 quita; al fijar se limpia metSince.
  void setTarget(
    String productId,
    double? target, {
    String targetCurrency = 'USD',
  }) {
    final list = _data.products.map((p) {
      if (p.id != productId) return p;
      final valid = target != null && target > 0;
      return p.copyWith(
        targetPrice: valid ? target : null,
        clearTarget: !valid,
        targetCurrency: targetCurrency,
        metSince: null,
        clearMetSince: true,
      );
    }).toList();
    _data = _data.copyWith(products: list);
    _persist();
  }

  /// Marca que el producto quedó bajo su meta en [at] (§9.4 metSince auto —
  /// lo fija AlertEngine.checkProductTargets al anunciar).
  void setMetSince(String productId, DateTime at) {
    final list = _data.products.map((p) {
      if (p.id != productId) return p;
      return p.copyWith(metSince: at);
    }).toList();
    _data = _data.copyWith(products: list);
    if (backgroundWorker) {
      _metSinceTouched.add(productId); // v61: parche diferido, sin _persist()
      return;
    }
    _persist();
  }

  /// Rearma el aviso de meta (el precio volvió a subir por encima).
  void clearMetSince(String productId) {
    final list = _data.products.map((p) {
      if (p.id != productId) return p;
      return p.copyWith(clearMetSince: true);
    }).toList();
    _data = _data.copyWith(products: list);
    if (backgroundWorker) {
      _metSinceTouched.add(productId); // v61: parche diferido, sin _persist()
      return;
    }
    _persist();
  }

  /// importProducts CSV: dedupe por barcode PRIMERO (si la fila lo trae);
  /// solo filas SIN barcode dedupean por nombre case-insensitive (§2.2).
  /// Crea {category:'otros', presentation:'unit', size:1, records:[]}.
  int importProducts(
    List<({String name, String? barcode, DateTime? date})> rows,
  ) {
    var added = 0;
    final list = [..._data.products];
    for (final row in rows) {
      final name = row.name.trim();
      if (name.isEmpty) continue;
      final bar = row.barcode?.trim() ?? '';
      // Barcode manda: con barcode la comparación es EXCLUSIVAMENTE por
      // barcode (dos productos distintos pueden compartir nombre); sin
      // barcode, nombre lower como única señal de duplicado.
      final dup = bar.isNotEmpty
          ? list.any((p) => (p.barcode ?? '') == bar)
          : list.any((p) => p.name.toLowerCase() == name.toLowerCase());
      if (dup) continue;
      list.insert(
        0,
        Product(
          id: newId(),
          name: name,
          barcode: bar.isEmpty ? null : bar,
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: row.date ?? DateTime.now(),
          records: const [],
        ),
      );
      added++;
    }
    _data = _data.copyWith(products: list);
    _persist();
    return added;
  }

  // ─── 2.3 Carrito / presupuesto / compras / finanzas / canasta ───────────

  /// addToCart: mismo name.lower+price+currency suma quantity, sino push.
  void addToCart(CartItem item) {
    final list = [..._data.cart];
    final idx = list.indexWhere(
      (c) =>
          c.name.toLowerCase() == item.name.toLowerCase() &&
          c.price == item.price &&
          c.currency == item.currency,
    );
    if (idx >= 0) {
      list[idx] = list[idx].copyWith(
        quantity: list[idx].quantity + item.quantity,
      );
    } else {
      list.add(item.id.isEmpty ? item.copyWith(id: newId()) : item);
    }
    _data = _data.copyWith(cart: list);
    _persist();
  }

  void updateCartItem(
    String id,
    CartItem patch, {
    bool clearCheckedBy = false,
  }) {
    final list = _data.cart.map((c) {
      if (c.id != id) return c;
      return c.copyWith(
        productId: patch.productId,
        name: patch.name,
        quantity: patch.quantity,
        price: patch.price,
        currency: patch.currency,
        barcode: patch.barcode,
        checked: patch.checked,
        checkedBy: patch.checkedBy,
        clearProduct: patch.productId == null,
        clearCheckedBy: clearCheckedBy || patch.checkedBy == null,
        store: patch.store,
        clearStore: patch.store == null,
        size: patch.size,
        clearSize: patch.size == null,
        sizeUnit: patch.sizeUnit,
        clearSizeUnit: patch.sizeUnit == null,
      );
    }).toList();
    _data = _data.copyWith(cart: list);
    _persist();
  }

  void removeFromCart(String id) {
    final list = _data.cart.where((c) => c.id != id).toList();
    _data = _data.copyWith(cart: list);
    _persist();
  }

  void clearCart() {
    _data = _data.copyWith(cart: const <CartItem>[]);
    _persist();
  }

  /// setBudget (v19): 0 limpia el MONTO pero conserva la MONEDA elegida —
  /// el bug del dueño («no deja seleccionar la moneda») nacía de que al no
  /// haber monto la divisa se reseteaba a VES y el selector parecía no
  /// responder. La moneda del presupuesto vive siempre en el modelo.
  void setBudget(double amount, String currency) {
    final b = Budget(
      amount: amount > 0 ? amount : 0,
      currency: CurrencyX.from(currency).code,
    );
    _data = _data.copyWith(budget: b);
    _persist();
  }

  void addPurchase(Purchase p) {
    // Toda compra nueva DEBE tener id único: sin él, deletePurchase y los
    // backups merge (dedupe por id) corrompían el historial. Si el caller
    // no lo trae, se genera aquí (newId) vía copyWith(id: …).
    final purchase = p.id.isEmpty ? p.copyWith(id: newId()) : p;
    final list = [purchase, ..._data.purchases]; // unshift
    _data = _data.copyWith(purchases: list);
    if ((p.store ?? '').trim().isNotEmpty) addStore(p.store!);
    _persist();
  }

  void updatePurchase(String id, Purchase patch) {
    final list = _data.purchases.map((p) {
      if (p.id != id) return p;
      return p.copyWith(
        date: patch.date,
        store: patch.store,
        items: patch.items,
        totalUSD: patch.totalUSD,
        totalBS: patch.totalBS,
        rate: patch.rate,
        rateSourceId: patch.rateSourceId,
        paidTotal: patch.paidTotal,
        paidCurrency: patch.paidCurrency,
        // v45 (Goldfish): el campo v44 NO puede perderse en una edición
        // — sin esta línea, el primer patch futuro del monto pagado
        // devolvía paidUSD al fallback de legado (el bug COD-2 v44 en
        // nueva forma).
        paidTotalUSD: patch.paidTotalUSD,
        ticketPhoto: patch.ticketPhoto,
        clearTicket: patch.ticketPhoto == null,
        notes: patch.notes,
      );
    }).toList();
    _data = _data.copyWith(purchases: list);
    _persist();
  }

  void deletePurchase(String id) {
    final list = _data.purchases.where((p) => p.id != id).toList();
    _data = _data.copyWith(purchases: list);
    _persist();
  }

  /// findSimilarProduct (v17.2): detecta un producto YA registrado que
  /// coincida por (a) mismo código de barras, o (b) mismo nombre en la
  /// MISMA tienda. Criterios de identidad SOLO nombre/código/tienda —
  /// nunca peso ni precio. Null = sin parecido razonable.
  Product? findSimilarProduct({
    required String name,
    String? barcode,
    String? store,
  }) {
    final b = (barcode ?? '').trim();
    final n = name.trim().toLowerCase();
    final s = (store ?? '').trim().toLowerCase();
    for (final p in _data.products) {
      final sameBarcode = b.isNotEmpty && (p.barcode ?? '').trim() == b;
      final sameStoreName =
          n.isNotEmpty &&
          p.name.trim().toLowerCase() == n &&
          s.isNotEmpty &&
          p.records.any((r) => (r.store ?? '').trim().toLowerCase() == s);
      if (sameBarcode || sameStoreName) return p;
    }
    return null;
  }

  /// recordPurchaseItemOnProduct (v17.2): añade el precio del ítem comprado
  /// como nuevo PriceRecord del producto (USD normalizado, patrón del
  /// editor de Productos) y devuelve el producto actualizado. La UI llama
  /// esto tras el «ya existe → vincular» o tras crear el producto nuevo.
  void recordPurchaseItemOnProduct(
    String productId,
    PurchaseItem item, {
    String? store,
  }) {
    final p = _data.products.where((e) => e.id == productId).firstOrNull;
    if (p == null) return;
    final sCtx = contextOf(module: RateModule.finance);
    // v61 (Goldfish): la tasa del registro es la de VES (Bs por USD) —
    // unitsPerUSD(Currency.usd) era la IDENTIDAD (devolvía SIEMPRE 1), el
    // mismo bug que v44 arregló en la vía UI del checkout (checkout_modal);
    // aquí sobrevivía en el camino de «vincular» y mentía en el CSV y en
    // recordPriceBS (price(USD) × rate = Bs).
    final vesRate = sCtx.unitsPerUSD(Currency.ves) ?? 0;
    addRecord(
      productId,
      PriceRecord(
        id: '',
        price: item.priceUSD,
        originalPrice: item.originalPrice,
        currency: 'USD',
        quantity: item.quantity,
        store: (store ?? item.store)?.trim().isEmpty == false
            ? (store ?? item.store)!.trim()
            : null,
        rate: vesRate,
        sourceId: sCtx.sel(Currency.ves),
        date: DateTime.now(),
      ),
    );
  }

  // v17.8: addTransaction/updateTransaction/deleteTransaction se retiraron
  // con el módulo Finanzas (ya no hay UI que registre movimientos manuales).
  // El getter [transactions] y el modelo Transaction SE CONSERVAN: los
  // respaldos viejos siguen restaurando/round-trip sin perder datos.

  /// addToBasket: suma cantidad si ya está.
  void addToBasket(String productId, int qty) {
    final list = [..._data.basket];
    final idx = list.indexWhere((b) => b.productId == productId);
    if (idx >= 0) {
      list[idx] = BasketItem(
        productId: productId,
        quantity: list[idx].quantity + qty,
      );
    } else {
      list.add(BasketItem(productId: productId, quantity: qty));
    }
    _data = _data.copyWith(basket: list);
    _persist();
  }

  /// updateBasketItem: <=0 elimina.
  void updateBasketItem(String productId, int qty) {
    var list = [..._data.basket];
    if (qty <= 0) {
      list = list.where((b) => b.productId != productId).toList();
    } else {
      final idx = list.indexWhere((b) => b.productId == productId);
      if (idx >= 0) {
        list[idx] = BasketItem(productId: productId, quantity: qty);
      } else {
        list.add(BasketItem(productId: productId, quantity: qty));
      }
    }
    _data = _data.copyWith(basket: list);
    _persist();
  }

  // ─── 2.4 Tiendas / backup / reset ────────────────────────────────────────
  // v29 (H-35): las plantillas (save/apply/delete) se ELIMINARON del store.

  /// addStore: trim, no duplicados case-insensitive.
  void addStore(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (_data.stores.any((s) => s.toLowerCase() == clean.toLowerCase())) return;
    final list = [clean, ..._data.stores];
    _data = _data.copyWith(stores: list);
    _persist();
  }

  // ─── Centro de notificaciones (ring 50, 9 kinds) ─────────────────────────

  void pushNotification({
    required NotifKind kind,
    required String title,
    required String body,
  }) {
    // dedupe título 10 min (web §7).
    final now = DateTime.now();
    final dup = notifs.any(
      (n) => n.title == title && now.difference(n.at).inMinutes < 10,
    );
    if (dup) return;
    final item = NotificationItem(
      id: newId(),
      kind: kind,
      title: title,
      body: body,
      at: now,
    );
    notifs.insert(0, item);
    if (notifs.length > 50) notifs.removeRange(50, notifs.length);
    if (backgroundWorker) {
      // v61: el anillo completo se fusiona al cierre (persistBackgroundPatches)
      // — escribirlo aquí pisaba los avisos que la app escribió mientras el
      // worker vivía.
      _notifsAdded.add(item.id);
    } else {
      _persistNotifs();
    }
    notifyListeners();
  }

  void markRead(String id) {
    for (var i = 0; i < notifs.length; i++) {
      if (notifs[i].id == id) notifs[i] = notifs[i].copyWith(read: true);
    }
    _persistNotifs();
    notifyListeners();
  }

  void markAllRead() {
    for (var i = 0; i < notifs.length; i++) {
      if (!notifs[i].read) notifs[i] = notifs[i].copyWith(read: true);
    }
    _persistNotifs();
    notifyListeners();
  }

  /// v36 (F10): vuelve a marcar TODOS los avisos como no leídos — para
  /// revisar lo que ya se había descartado/leído. No recupera los que se
  /// borraron con `clearNotifications` (esos ya no existen en el anillo).
  void markAllUnread() {
    for (var i = 0; i < notifs.length; i++) {
      if (notifs[i].read) notifs[i] = notifs[i].copyWith(read: false);
    }
    _persistNotifs();
    notifyListeners();
  }

  void clearNotifications() {
    notifs.clear();
    _persistNotifs();
    notifyListeners();
  }

  // B1+A9+A10 (Fase 5): los quick-tools de recientes/notas del conversor
  // se retiraron — sin consumidor de UI (prefs 'valorave.recents' y
  // 'valorave.conv-notes' quedan como claves huérfanas toleradas por el
  // propio SharedPreferences; store.prefs NO se toca: Sala sí lo usa).

  /// replaceAll: sustituye el estado completo (import replace/merge de
  /// respaldos) — usado por settings tras importBackup.
  void replaceAll(AppData next) {
    _data = next;
    _persist();
  }

  // ─── resetAll (§2.5): limpia TODO salvo el tablero vivo ──────────────────

  /// Comportamiento documentado: se conserva ÚNICAMENTE el tablero vivo
  /// (board). Todo lo demás vuelve a defaults de fábrica:
  /// · settings → Settings por defecto (país VE, onboarding de nuevo).
  /// · rateSource → defaults oficiales del modelo (AppData.rateSource).
  /// · rateHistory (snapshots) → BORRADA (no se conserva).
  /// · centro de notificaciones → vaciado.
  /// · cajas de prefs (quick-tools): colas de operación, no datos del
  ///   usuario — no se tocan.
  void resetAll() {
    final liveBoard = _data.board;
    _data = AppData(board: liveBoard);
    snapshots.clear();
    persistSnapshots();
    // UNIDAD 2: la metadata del backfill también es del histórico —
    // el libro vuelve a fábrica y la marca de cadencia con él.
    final snapBox = _boxSnapshots;
    if (snapBox != null) {
      unawaited(
        snapBox.delete(kSnapMetaLastBackfill).catchError((_) {}),
      );
    }
    notifs.clear();
    _persist();
    _persistNotifs();
  }

  // ─── Hidratación / persistencia ─────────────────────────────────────────

  SharedPreferences? prefs;
  _BoxRef? _boxData;
  _BoxRef? _boxSnapshots;
  _BoxRef? _boxNotifs;

  /// UNIDAD 1 · sombra de la caja de snapshots: clave `sourceId|day` → valor
  /// compacto tal como quedó en disco (se llena en hydrate y alimenta el
  /// diff de persistSnapshots).
  final Map<String, String> _snapInBox = {};

  /// [testDir] habilita hidratación en tests (Hive.init plano, sin plugins).
  ///
  /// v20.4 · hive_ce: abrir la MISMA caja desde dos isolates corrompe las
  /// cajas (advertencia del paquete) y el worker de workmanager hydrataba
  /// aparte. Ahora en NATIVO la app y el worker pasan por IsolatedHive con
  /// el IsolateNameServer del proceso: quien llegue primero crea el isolate
  /// de Hive y el otro SE CONECTA a él — un solo dueño de los archivos, cero
  /// corrupción. En web no hay isolates ni worker (delega en Hive plano) y
  /// en tests se mantiene el camino plano para cajas sync.
  Future<void> hydrate({String? testDir}) async {
    // Nativo (app Y worker): IsolatedHive — todas las escrituras pasan por
    // el isolate de Hive registrado en el IsolateNameServer del proceso.
    // Web: sin isolates reales → IsolatedHiveImpl delega en Hive plano.
    // Tests: Hive plano con init(testDir) como siempre (cajas sync).
    final isolated = testDir == null && !kIsWeb;
    if (isolated) {
      final dir = await getApplicationDocumentsDirectory();
      await IsolatedHive.init(
        dir.path,
        isolateNameServer: const SystemIsolateNameServer(),
      );
      _boxData = _BoxRef.fromIsolated(
        await IsolatedHive.openBox<String>(kBoxData),
      );
      _boxSnapshots = _BoxRef.fromIsolated(
        await IsolatedHive.openBox<String>(kBoxSnapshots),
      );
      _boxNotifs = _BoxRef.fromIsolated(
        await IsolatedHive.openBox<String>(kBoxNotifs),
      );
    } else {
      if (testDir != null) {
        Hive.init(testDir);
      } else {
        await Hive.initFlutter();
      }
      _boxData = _BoxRef.fromBox(await Hive.openBox<String>(kBoxData));
      _boxSnapshots = _BoxRef.fromBox(
        await Hive.openBox<String>(kBoxSnapshots),
      );
      _boxNotifs = _BoxRef.fromBox(await Hive.openBox<String>(kBoxNotifs));
    }
    prefs = await SharedPreferences.getInstance();

    final raw = await _boxData!.get(_kDataKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _data = migrate(
          AppData.fromJson(Map<String, dynamic>.from(jsonDecode(raw))),
        );
      } catch (_) {
        _data = const AppData(); // nunca lanza: datos corruptos → fresh
      }
    } else {
      _data = const AppData();
    }
    // Notificaciones. v44 (Goldfish COD-5): mismo blindaje que snapshots —
    // un ring corrupto lanzaba FormatException dentro de hydrate y la app
    // quedaba en blanco tras el splash (contrato: nunca lanza).
    final ringRaw = await _boxNotifs!.get('ring');
    if (ringRaw != null && ringRaw.toString().isNotEmpty) {
      try {
        notifs
          ..clear()
          ..addAll(
            ((jsonDecode(ringRaw) as List?) ?? const [])
                .whereType<Map>()
                .map(
                  (e) =>
                      NotificationItem.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList(),
          );
      } catch (_) {
        notifs.clear();
      }
    }
    // Snapshots (UNIDAD 1): caja indexada por `sourceId|day` — una clave por
    // punto, valor compacto. Migración ÚNICA del legado: si sobrevive la
    // clave vieja `'points'` (todo el libro en un array), cada punto se
    // vuelca a su clave indexada y `'points` desaparece — sin perder
    // historial. Si el vuelco falla (disco), la clave legado queda y el
    // próximo arranque reintenta.
    final snapBox = _boxSnapshots!;
    final snapMap = await snapBox.toMap();
    final byKey = <String, SnapshotPoint>{};
    final legacyRaw = snapMap[_kLegacySnapshotsKey];
    if (legacyRaw is String && legacyRaw.isNotEmpty) {
      try {
        for (final e in ((jsonDecode(legacyRaw) as List?) ?? const [])
            .whereType<Map>()) {
          final p = SnapshotPoint.fromJson(Map<String, dynamic>.from(e));
          byKey[_snapshotKey(p.sourceId, p.day)] = p;
        }
      } catch (_) {
        // Libro legado corrupto → se cae a las claves indexadas sanas.
      }
    }
    for (final e in snapMap.entries) {
      if (e.key == _kLegacySnapshotsKey) continue;
      final p = _decodeSnapshotEntry('${e.key}', e.value);
      if (p != null) byKey[_snapshotKey(p.sourceId, p.day)] = p;
    }
    snapshots
      ..clear()
      ..addAll(
        byKey.values.toList()
          ..sort(
            (a, b) =>
                a.day.compareTo(b.day) != 0
                    ? a.day.compareTo(b.day)
                    : a.sourceId.compareTo(b.sourceId),
          ),
      );
    // Sombra de lo que quedó en caja (para el diff de persistSnapshots).
    _snapInBox
      ..clear()
      ..addAll({
        for (final p in snapshots)
          _snapshotKey(p.sourceId, p.day): _encodeSnapshotValue(p),
      });
    if (legacyRaw != null) {
      try {
        await snapBox.putAll(_snapInBox);
        await snapBox.delete(_kLegacySnapshotsKey);
      } catch (_) {
        // Disco falló: 'points' sobrevive y el próximo hydrate reintenta.
      }
    }
    _hydrated = true;
    notifyListeners();
  }

  /// Cadena de migraciones DATA_VERSION (v12 vigente; el web migró v1→v12 —
  /// el store nativo nace en v12 pero repara settings incompletos).
  AppData migrate(AppData d) => d;

  void _persist() {
    final raw = jsonEncode(_data.toJson());
    final box = _boxData;
    if (box != null) {
      // Durabilidad (v19.5): put() queda en el búfer de Hive; el flush
      // fuerza la escritura a disco antes del próximo ciclo de eventos.
      // Fire-and-forget con captura: si el disco falla, el dato sigue en
      // memoria y el próximo _persist reintenta — un corte de luz ya no
      // borra la última compra.
      unawaited(
        box.put(_kDataKey, raw).then((_) => box.flush()).catchError((_) {}),
      );
    }
    notifyListeners();
  }

  void _persistNotifs() {
    final box = _boxNotifs;
    if (box != null) {
      unawaited(
        box
            .put('ring', jsonEncode(notifs.map((e) => e.toJson()).toList()))
            .catchError((_) {}),
      );
    }
  }

  /// Fuerza la escritura en disco del anillo de notificaciones. En 2º plano
  /// (workmanager) el Hive.put queda en cola: si el worker termina sin
  /// esperar, el aviso se pierde del centro aunque la notificación del
  /// sistema sí saliera (fix TASK-32). Idempotente y sin efecto en app viva.
  Future<void> flushNotifications() async {
    try {
      await _boxNotifs?.flush();
    } catch (_) {
      // Sin caja abierta (host de pruebas, isolate en cierre): no bloquea.
    }
  }

  /// v61 (Goldfish): cierre de escritura del worker SIN pisar datos vivos.
  /// Entre el hydrate del worker y este cierre la app pudo escribir compras,
  /// carrito o el anillo: aquí solo viajan los PARCHES del worker —
  /// read-modify-write de la clave 'store' aplicando únicamente el metSince
  /// de los productos tocados, y fusión por id del anillo (lo que ya está
  /// en disco manda; se AÑADEN los avisos nuevos del worker).
  Future<void> persistBackgroundPatches() async {
    if (!backgroundWorker) return;
    if (_metSinceTouched.isNotEmpty && _boxData != null) {
      try {
        final raw = await _boxData!.get(_kDataKey);
        if (raw is String && raw.isNotEmpty) {
          final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          final products = [
            for (final e in (map['products'] as List? ?? const []))
              Map<String, dynamic>.from(e as Map),
          ];
          for (final p in products) {
            final id = '${p['id'] ?? ''}';
            if (!_metSinceTouched.contains(id)) continue;
            final cur = _data.products.where((x) => x.id == id).firstOrNull;
            // null = rearma (clearMetSince) — el JSON tolera la clave nula.
            p['metSince'] = cur?.metSince?.toIso8601String();
          }
          map['products'] = products;
          await _boxData!.put(_kDataKey, jsonEncode(map));
          await _boxData!.flush();
        }
      } catch (_) {
        // El parche no tumba el worker: el camino in-app repone metSince en
        // la próxima evaluación de metas (alerts.dart).
      }
      _metSinceTouched.clear();
    }
    if (_notifsAdded.isNotEmpty && _boxNotifs != null) {
      try {
        final raw = await _boxNotifs!.get('ring');
        final disk =
            ((raw is String && raw.isNotEmpty)
                    ? (jsonDecode(raw) as List? ?? const [])
                    : const [])
                .whereType<Map>()
                .map(
                  (e) =>
                      NotificationItem.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList();
        final byId = {for (final n in disk) n.id: n};
        final merged = [...disk];
        for (final n in notifs) {
          if (!_notifsAdded.contains(n.id) || byId.containsKey(n.id)) continue;
          merged.add(n);
        }
        merged.sort((a, b) => b.at.compareTo(a.at));
        await _boxNotifs!.put(
          'ring',
          jsonEncode(merged.take(50).map((e) => e.toJson()).toList()),
        );
        await _boxNotifs!.flush();
      } catch (_) {
        // Sin caja o disco lleno: la notificación del sistema ya salió; el
        // centro se repone con el camino in-app.
      }
      _notifsAdded.clear();
    }
  }

  /// v23.3 (pez 2-b P2-7): drenaje final — `detached` es la última ventana
  /// del proceso; `_persist` es fire-and-forget y este flush explícito
  /// empuja a disco lo que quede en el búfer de Hive antes de que el SO
  /// mate la app. Idempotente y sin efecto en app viva.
  Future<void> flushAll() async {
    try {
      await _boxData?.flush();
      await _boxNotifs?.flush();
      await _boxSnapshots?.flush();
    } catch (_) {
      // Sin caja abierta (host de pruebas, isolate en cierre): no bloquea.
    }
  }

  /// UNIDAD 1 · persist indexado: sincroniza el libro en memoria con la caja
  /// por claves `sourceId|day` — solo se escriben las claves nuevas o
  /// cambiadas y solo se borran las que salieron del libro (la poda de
  /// ventana borra las claves viejas de la CAJA, no solo de RAM). El diff va
  /// contra la sombra de lo que quedó en caja; si el disco falla, la sombra
  /// se restaura y el próximo persist reintenta (el dato sigue en memoria).
  void persistSnapshots() {
    final box = _boxSnapshots;
    if (box == null) return;
    final current = <String, String>{};
    for (final p in snapshots) {
      current[_snapshotKey(p.sourceId, p.day)] = _encodeSnapshotValue(p);
    }
    if (mapEquals(current, _snapInBox)) return; // nada nuevo que escribir
    final puts = <String, String>{};
    current.forEach((k, v) {
      if (_snapInBox[k] != v) puts[k] = v;
    });
    final stale = _snapInBox.keys
        .where((k) => !current.containsKey(k))
        .toList();
    final before = Map<String, String>.of(_snapInBox);
    _snapInBox
      ..clear()
      ..addAll(current);
    if (puts.isEmpty && stale.isEmpty) return;
    unawaited(
      _writeSnapshotKeys(box, puts, stale).catchError((_) {
        _snapInBox
          ..clear()
          ..addAll(before); // reintenta en el próximo persist
      }),
    );
  }

  Future<void> _writeSnapshotKeys(
    _BoxRef box,
    Map<String, String> puts,
    List<String> stale,
  ) async {
    if (puts.isNotEmpty) await box.putAll(puts);
    if (stale.isNotEmpty) await box.deleteAll(stale);
  }

  /// UNIDAD 2 · última vez que corrió el backfill masivo del histórico
  /// (ISO 8601 tal cual en caja; null: nunca corrió). La lee el cron
  /// semanal del worker para respetar la cadencia.
  Future<String?> lastBackfillAt() async {
    try {
      return await _boxSnapshots?.get(kSnapMetaLastBackfill);
    } catch (_) {
      return null; // sin caja (host de pruebas): nunca corrió
    }
  }

  /// UNIDAD 2 · sella la última corrida del backfill masivo.
  Future<void> setLastBackfillAt(DateTime t) async {
    final box = _boxSnapshots;
    if (box == null) return;
    try {
      await box.put(kSnapMetaLastBackfill, t.toIso8601String());
    } catch (_) {
      // Disco caído: el cron lo re-sella en la próxima corrida.
    }
  }

  // ─── Aplicación de eventos remotos de sala (guard baseline+suppress) ────

  /// Aplica item_add/item_update/item_remove/list_clear/list_replace remotos
  /// SIN re-emitirlos (el transporte llama esto tras el guard).
  void applyRemoteRoomEvent(String type, Map<String, dynamic> payload) {
    switch (type) {
      case 'item_add':
        final item = payload['item'];
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          final existing = _data.cart.indexWhere((c) => c.id == m['id']);
          final parsed = CartItem.fromJson(m);
          if (existing >= 0) {
            final list = [..._data.cart]..[existing] = parsed;
            _data = _data.copyWith(cart: list);
          } else {
            // v48 (COD-3): el ítem remoto entra CON SU ID — la fusión por
            // nombre+precio es semántica de captura LOCAL (addToCart);
            // absorber aquí el item_add perdía el id del autor y los
            // item_update/item_remove siguientes quedaban mudos para el
            // otro lado (§6: operaciones granulares por id).
            final list = [
              ..._data.cart,
              parsed.id.isEmpty ? parsed.copyWith(id: newId()) : parsed,
            ];
            _data = _data.copyWith(cart: list);
          }
        }
      case 'item_update':
        final id = payload['id'];
        final patch = payload['patch'];
        if (id is String && patch is Map) {
          final list = _data.cart.map((c) {
            if (c.id != id) return c;
            var next = c;
            final p = Map<String, dynamic>.from(patch);
            if (p['name'] is String) next = next.copyWith(name: p['name']);
            if (p['quantity'] is num) {
              next = next.copyWith(
                quantity: (p['quantity'] as num).toInt().clamp(1, 999),
              );
            }
            if (p['price'] is num) {
              next = next.copyWith(price: (p['price'] as num).toDouble());
            }
            if (p['currency'] is String) {
              next = next.copyWith(currency: p['currency']);
            }
            if (p['checked'] is bool) {
              next = next.copyWith(checked: p['checked']);
            }
            if (p.containsKey('checkedBy')) {
              final cb = p['checkedBy'];
              next = (cb is String && cb.isNotEmpty)
                  ? next.copyWith(checkedBy: cb)
                  : next.copyWith(checkedBy: null, clearCheckedBy: true);
            }
            return next;
          }).toList();
          _data = _data.copyWith(cart: list);
        }
      case 'item_remove':
        if (payload['id'] is String) removeFromCart(payload['id'] as String);
      case 'list_clear':
        clearCart();
      case 'list_replace':
        final items = payload['items'];
        if (items is List) {
          final list = items
              .whereType<Map>()
              .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          _data = _data.copyWith(cart: list);
        }
    }
    _persist();
  }
}

/// ─── _BoxRef · caja Hive unificada (v20.4) ──────────────────────────────────
///
/// La app en primer plano y el worker de workmanager comparten hoy el MISMO
/// isolate de Hive (IsolatedHive + IsolateNameServer del proceso), pero los
/// tests siguen con cajas planas sincrónicas. Esta referencia esconde la
/// diferencia: get/put/flush funcionan igual con Box (sync) e IsolatedBox
/// (async por canal de isolate) — el store no sabe ni le importa cuál vive.
class _BoxRef {
  _BoxRef.fromBox(Box<String> b) : _box = b, _iso = null;

  _BoxRef.fromIsolated(IsolatedBox<String> b) : _box = null, _iso = b;

  final Box<String>? _box;
  final IsolatedBox<String>? _iso;

  /// Lectura. En caja plana es sync disfrazado; en aislada viaja por el
  /// canal del isolate (solo se usa en hydrate: una vez por arranque).
  Future<String?> get(dynamic key) async =>
      _box?.get(key) ?? await _iso?.get(key);

  /// Escritura. Siempre await-able; el store decide si espera (worker) o
  /// dispara fire-and-forget con catchError (UI).
  Future<void> put(dynamic key, String value) async {
    final b = _box;
    if (b != null) {
      await b.put(key, value);
      return;
    }
    await _iso?.put(key, value);
  }

  /// Fuerza el volcado del búfer a disco (durabilidad v19.5 y flush del
  /// anillo de notificaciones del worker).
  Future<void> flush() async {
    final b = _box;
    if (b != null) {
      await b.flush();
      return;
    }
    await _iso?.flush();
  }

  /// UNIDAD 1 · volcado completo de la caja (hydrate de los snapshots
  /// indexados): en caja plana es sync disfrazado; en aislada viaja por el
  /// canal UNA sola vez.
  Future<Map<dynamic, String>> toMap() async {
    final b = _box;
    if (b != null) return b.toMap();
    return await _iso?.toMap() ?? const <dynamic, String>{};
  }

  /// UNIDAD 1 · escritura por lotes de claves (persist de snapshots).
  Future<void> putAll(Map<dynamic, String> entries) async {
    final b = _box;
    if (b != null) {
      await b.putAll(entries);
      return;
    }
    await _iso?.putAll(entries);
  }

  /// UNIDAD 1 · borrado por lotes (claves que salieron de la ventana).
  Future<void> deleteAll(Iterable<dynamic> keys) async {
    final b = _box;
    if (b != null) {
      await b.deleteAll(keys);
      return;
    }
    await _iso?.deleteAll(keys);
  }

  /// UNIDAD 1 · borrado de una clave (la legado `'points'` tras migrar).
  Future<void> delete(dynamic key) async {
    final b = _box;
    if (b != null) {
      await b.delete(key);
      return;
    }
    await _iso?.delete(key);
  }
}
