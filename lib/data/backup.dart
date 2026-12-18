/// ─── Respaldo · export/import + fusión por id (§4 backup-merge.ts) ──────────
/// mergeBackupData: unión por id (empate=local); products fusionan records +
/// meta (target/unavailable) gana el lado con el último record más reciente;
/// stores unión case-insensitive; NO toca cart/budget/board/rateSource/
/// manualRates/converter/settings. MAX_PER_LIST=10000.
library;

import 'dart:convert';

import '../core/currencies.dart';
import '../core/models.dart';
import 'store.dart' show AppStore;

class MergeCounts {
  final int products;
  final int records;
  final int transactions;
  final int purchases;
  final int stores;

  /// v23.3 (pez 2-b P2-9): las listas v23 también se cuentan — el toast de
  /// fusión debe decir cuántas tasas propias y cuentas entraron.
  final int customRates;
  final int accounts;

  const MergeCounts({
    this.products = 0,
    this.records = 0,
    this.transactions = 0,
    this.purchases = 0,
    this.stores = 0,
    this.customRates = 0,
    this.accounts = 0,
  });

  Map<String, int> toMap() => {
    'products': products,
    'records': records,
    'transactions': transactions,
    'purchases': purchases,
    'stores': stores,
    'customRates': customRates,
    'accounts': accounts,
  };
}

class BackupMergeResult {
  final AppData data;
  final MergeCounts counts;
  const BackupMergeResult(this.data, this.counts);
}

/// Export: {version:12, data:{16 claves}, savedAt} (web §2.5).
/// v20.4: si el dueño pasa [ticketFiles] (fotos-archivo como base64, ver
/// ticket_files.dart) el bloque viaja aparte — sin fotos el formato queda
/// IDÉNTICO al de siempre (respaldos viejos importan igual).
String exportBackupJson(
  AppData data, {
  Map<String, String> ticketFiles = const {},
}) => const JsonEncoder.withIndent('  ').convert({
  'version': kDataVersion,
  'data': data.toJson(),
  if (ticketFiles.isNotEmpty) 'ticketFiles': ticketFiles,
  'savedAt': DateTime.now().toIso8601String(),
});

/// Fusión pura (testeable sin IO): local + incoming → fusionado + conteos.
BackupMergeResult mergeBackupData(AppData local, AppData incoming) {
  // ── Products: unión por id (empate=local), records unidos, meta gana el
  // lado con último record más reciente.
  final products = <String, Product>{};
  for (final p in local.products) {
    products[p.id] = p;
  }
  int addedProducts = 0, addedRecords = 0;
  for (final incomingP in incoming.products) {
    if (incomingP.id.isEmpty) continue;
    final localP = products[incomingP.id];
    if (localP == null) {
      if (products.length < kMaxPerList) {
        products[incomingP.id] = incomingP;
        addedProducts++;
        addedRecords += incomingP.records.length;
      }
      continue;
    }
    // Fusión de records: por id, sino por fecha+precio (dedupe).
    final byId = {for (final r in localP.records) r.id: r};
    final mergedRecords = [...localP.records];
    for (final r in incomingP.records) {
      if (byId.containsKey(r.id)) continue;
      final dup = mergedRecords.any(
        (x) =>
            SnapshotPoint.dayKey(x.date) == SnapshotPoint.dayKey(r.date) &&
            x.price == r.price &&
            x.originalPrice == r.originalPrice,
      );
      if (dup) continue;
      mergedRecords.add(r);
      addedRecords++;
    }
    mergedRecords.sort((a, b) => a.date.compareTo(b.date));
    // Meta (target/unavailable) gana el lado con último record más reciente.
    final localLast = localP.latestRecord?.date ?? DateTime(0);
    final incomingLast = incomingP.latestRecord?.date ?? DateTime(0);
    Product merged = Product(
      id: localP.id,
      name: incomingP.name.isNotEmpty ? incomingP.name : localP.name,
      barcode: incomingP.barcode ?? localP.barcode,
      category: incomingLast.isAfter(localLast)
          ? incomingP.category
          : localP.category,
      presentation: incomingLast.isAfter(localLast)
          ? incomingP.presentation
          : localP.presentation,
      size: incomingLast.isAfter(localLast) ? incomingP.size : localP.size,
      sizeUnit: incomingLast.isAfter(localLast)
          ? incomingP.sizeUnit
          : localP.sizeUnit,
      createdAt: localP.createdAt,
      records: mergedRecords,
      unavailableSince: incomingLast.isAfter(localLast)
          ? incomingP.unavailableSince
          : localP.unavailableSince,
      targetPrice: incomingLast.isAfter(localLast)
          ? incomingP.targetPrice
          : localP.targetPrice,
      targetCurrency: incomingLast.isAfter(localLast)
          ? incomingP.targetCurrency
          : localP.targetCurrency,
      metSince: incomingLast.isAfter(localLast)
          ? incomingP.metSince
          : localP.metSince,
    );
    products[merged.id] = merged;
  }

  // ── Transactions: unión por id.
  final transactions = <String, Transaction>{};
  for (final t in local.transactions) {
    transactions[t.id] = t;
  }
  int addedTransactions = 0;
  for (final t in incoming.transactions) {
    if (!transactions.containsKey(t.id) && t.id.isNotEmpty) {
      if (transactions.length < kMaxPerList) {
        transactions[t.id] = t;
        addedTransactions++;
      }
    }
  }

  // ── Purchases: unión por id.
  final purchases = <String, Purchase>{};
  for (final p in local.purchases) {
    purchases[p.id] = p;
  }
  int addedPurchases = 0;
  for (final p in incoming.purchases) {
    if (!purchases.containsKey(p.id) && p.id.isNotEmpty) {
      if (purchases.length < kMaxPerList) {
        purchases[p.id] = p;
        addedPurchases++;
      }
    }
  }

  // ── Templates: v29 (H-35) ELIMINADAS — la clave «templates» de respaldos
  // viejos se IGNORA sin romper (AppData.fromJson ya no la lee).

  // ── Stores: unión case-insensitive.
  final seen = <String>{};
  final stores = <String>[];
  for (final s in [...local.stores, ...incoming.stores]) {
    final key = s.toLowerCase();
    if (seen.add(key)) stores.add(s);
  }
  final addedStores = (stores.length - local.stores.length).clamp(
    0,
    stores.length,
  );

  // ── CustomRates (v23): unión por id (empate=local) — distinto del
  // criterio local-only de manualRates: las tasas propias CON NOMBRE viajan
  // entre respaldos, como los productos (hallazgo goldfish: una tasa
  // «Zelle» definida en el respaldo debe sobrevivir a restaurar).
  final customRates = <String, CustomRate>{};
  for (final r in local.customRates) {
    customRates[r.id] = r;
  }
  for (final r in incoming.customRates) {
    if (!customRates.containsKey(r.id) && r.id.isNotEmpty) {
      customRates[r.id] = r;
    }
  }

  // ── Accounts (v23): unión por id (empate=local), mismo criterio que
  // customRates — las cuentas de cobro del respaldo sobreviven (instalación
  // limpia + restaurar merge conserva lo del respaldo).
  final accounts = <String, PayAccount>{};
  for (final a in local.accounts) {
    accounts[a.id] = a;
  }
  for (final a in incoming.accounts) {
    if (!accounts.containsKey(a.id) && a.id.isNotEmpty) {
      accounts[a.id] = a;
    }
  }

  final merged = AppData(
    version: kDataVersion,
    // merge NO toca board/rateSource/manualRates/converter/settings.
    board: local.board,
    rateSource: local.rateSource,
    manualRates: local.manualRates,
    // v43 (Goldfish P1): los pares manuales son locales como manualRates —
    // sin esta línea el merge los borraba en silencio.
    manualPairRates: local.manualPairRates,
    converter: local.converter,
    settings: local.settings,
    products: products.values.toList(),
    transactions: transactions.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date)),
    purchases: purchases.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date)),
    stores: stores,
    customRates: customRates.values.take(AppStore.kMaxCustomRates).toList(),
    accounts: accounts.values.take(AppStore.kMaxAccounts).toList(),
    // cart/budget: locales (merge no los toca).
    cart: local.cart,
    budget: local.budget,
    basket: local.basket,
  );

  // v56 (Goldfish): el conteo vive en la lista FINAL — el tope de 8 tasas /
  // 4 cuentas descarta entrantes que antes se contaban como agregadas en el
  // toast (la honestidad de conteos v23.3 también vale en el borde del tope).
  final addedCustomRates = (merged.customRates.length - local.customRates.length)
      .clamp(0, merged.customRates.length);
  final addedAccounts = (merged.accounts.length - local.accounts.length).clamp(
    0,
    merged.accounts.length,
  );

  return BackupMergeResult(
    merged,
    MergeCounts(
      products: addedProducts,
      records: addedRecords,
      transactions: addedTransactions,
      purchases: addedPurchases,
      stores: addedStores,
      customRates: addedCustomRates,
      accounts: addedAccounts,
    ),
  );
}

/// Import con 2 modos:
/// · replace: conserva el `board` vivo y sanea rateSource/settings.
/// · merge: fusiona por id y no toca cart/budget/board/settings.
/// v57 (Goldfish): el resultado lleva el [AppData] FINAL (fusionado o
/// reemplazado) — UNA sola verdad (§1.4): la UI importa `data` directo y ya
/// NO recomputa el merge ni reconstruye el replace a mano (familia COD-1:
/// el fix v44 vivía solo en esta función y la rama gemela de la UI quedaba
/// atrás; el merge corría DOS veces por import).
typedef BackupResult = ({
  bool ok,
  String? error,
  Map<String, int>? counts,
  AppData? data,
});

BackupResult importBackup(AppData local, String raw, {required bool merge}) {
  dynamic decoded;
  try {
    decoded = const JsonDecoder().convert(raw);
  } catch (_) {
    return (ok: false, error: 'JSON inválido', counts: null, data: null);
  }
  if (decoded is! Map) {
    return (ok: false, error: 'Estructura no válida', counts: null, data: null);
  }
  final map = Map<String, dynamic>.from(decoded);
  final dataRaw = map['data'];
  if (dataRaw is! Map) {
    return (ok: false, error: 'Estructura no válida', counts: null, data: null);
  }
  // v45 (Goldfish): la construcción del AppData también bajo guard — un
  // respaldo mal tipado moría sin mensaje (el try solo cubría el decode).
  final AppData incoming;
  try {
    incoming = AppData.fromJson(Map<String, dynamic>.from(dataRaw));
  } catch (_) {
    return (ok: false, error: 'Estructura no válida', counts: null, data: null);
  }
  // Guard duro del web: si no trae products[] no es un backup.
  if ((dataRaw['products'] as List?) == null) {
    return (ok: false, error: 'Estructura no válida', counts: null, data: null);
  }

  if (merge) {
    final r = mergeBackupData(local, incoming);
    return (ok: true, error: null, counts: r.counts.toMap(), data: r.data);
  }

  // replace: conserva board vivo + sanea rateSource (solo ids vivos).
  final rateSource = <String, String>{
    for (final e in incoming.rateSource.entries)
      if (RateSource.of(e.value) != null) e.key: e.value,
  };
  final replaced = AppData(
    version: kDataVersion,
    board: local.board, // tablero vivo NUNCA del backup
    rateSource: rateSource,
    manualRates: incoming.manualRates,
    // v43 (Goldfish P1): el replace restaura los pares manuales del
    // respaldo (patrón v23.3 P0-1: sustitución COMPLETA del estado).
    manualPairRates: incoming.manualPairRates,
    converter: incoming.converter,
    products: incoming.products,
    transactions: incoming.transactions,
    cart: incoming.cart,
    purchases: incoming.purchases,
    budget: incoming.budget,
    basket: incoming.basket,
    stores: incoming.stores,
    settings: incoming.settings,
    // v23.3 (pez 2-b P0-1): el replace sustituye el estado COMPLETO —
    // las tasas propias y cuentas Pago Móvil viajan con el respaldo
    // (antes caían a [] y se perdían en silencio en ambos sentidos).
    customRates: incoming.customRates,
    accounts: incoming.accounts,
  );
  assert(replaced.version == kDataVersion);
  return (
    ok: true,
    error: null,
    data: replaced,
    counts: {
      'products': incoming.products.length,
      'records': incoming.products.fold<int>(
        0,
        (acc, p) => acc + p.records.length,
      ),
      'transactions': incoming.transactions.length,
      'purchases': incoming.purchases.length,
      'stores': incoming.stores.length,
      'customRates': incoming.customRates.length,
      'accounts': incoming.accounts.length,
    },
  );
}
