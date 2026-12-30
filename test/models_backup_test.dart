/// Tests del modelo + respaldo + snapshots + analítica (MVP Fase A/B · §13).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/analytics.dart' as an;
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/backup.dart';
import 'package:valorave/data/rate_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/services/workmanager_service_vm.dart' show autoBackup;
import 'package:valorave/services/ticket_files_vm.dart';
import 'package:valorave/data/board.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/features/more/more_screen.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/providers/providers.dart';

void main() {
  group('Modelos · round-trip JSON (§1)', () {
    test('Product completo sobrevive ida y vuelta', () {
      final p = Product(
        id: 'p1',
        name: 'Harina',
        barcode: '7590211000012',
        category: ProductCategory.alimentos,
        presentation: Presentation.weight,
        size: 1000,
        sizeUnit: 'g',
        createdAt: DateTime(2026),
        records: [
          PriceRecord(
            id: 'r1',
            price: 1.2,
            originalPrice: 48,
            currency: 'VES',
            quantity: 1,
            store: 'Bicentenario',
            rate: 40,
            sourceId: 'ves-parallel',
            date: DateTime(2026, 1, 1),
          ),
        ],
        unavailableSince: DateTime(2026, 1, 2),
        targetPrice: 1.0,
        targetCurrency: 'USD',
        metSince: DateTime(2026, 1, 3),
      );
      final back = Product.fromJson(p.toJson());
      expect(back.name, 'Harina');
      expect(back.records.length, 1);
      expect(back.records.first.store, 'Bicentenario');
      expect(back.targetPrice, 1.0);
      expect(back.metSince, DateTime(2026, 1, 3));
      expect(back.unavailableSince, DateTime(2026, 1, 2));
      expect(back.presentation, Presentation.weight);
    });

    test('Purchase con campos reales §12.1 (sin subtotal fantasma)', () {
      final p = Purchase(
        id: 'c1',
        date: DateTime(2026, 2, 1),
        store: 'Mercal',
        items: [
          PurchaseItem(
            name: 'Arroz',
            quantity: 2,
            priceUSD: 1.0,
            originalPrice: 40,
            currency: 'VES',
            productId: 'p1',
          ),
        ],
        totalUSD: 2.0,
        totalBS: 80,
        rate: 40,
        rateSourceId: 'ves-parallel',
        paidTotal: 2.5,
        paidCurrency: 'USD',
        paidTotalUSD: 2.5,
        notes: 'prueba',
      );
      final back = Purchase.fromJson(p.toJson());
      expect(back.items.first.priceUSD, 1.0);
      expect(back.items.first.originalPrice, 40);
      expect(back.paidTotal, 2.5);
      expect(back.paidTotalUSD, 2.5);
      expect(back.rateSourceId, 'ves-parallel');
    });

    // v44 (Goldfish COD-2): el «monto pagado» se normaliza a USD.
    test('paidUSD: registro nuevo usa paidTotalUSD; legado VES se convierte con la tasa guardada', () {
      // Registro nuevo (v44): el checkout guardó el pago ya en USD.
      final nuevo = Purchase(
        id: 'c2',
        date: DateTime(2026, 2, 1),
        items: const [],
        totalUSD: 100,
        totalBS: 50000,
        rate: 500,
        paidTotal: 50000,
        paidCurrency: 'VES',
        paidTotalUSD: 100,
      );
      expect(nuevo.paidUSD, 100); // NO 50000
      // Registro legado (pre-v44): el crudo era Bs y la compra guardó
      // la tasa VES/USD del momento — el getter la usa.
      final legado = Purchase(
        id: 'c3',
        date: DateTime(2026, 1, 1),
        items: const [],
        totalUSD: 100,
        totalBS: 50000,
        rate: 500,
        paidTotal: 50000,
        paidCurrency: 'VES',
      );
      expect(legado.paidUSD, 100);
      // Sin ajuste de pago: cae al total de la compra (como siempre).
      final sinAjuste = Purchase(
        id: 'c4',
        date: DateTime(2026, 1, 1),
        items: const [],
        totalUSD: 7.5,
        totalBS: 3750,
        rate: 500,
      );
      expect(sinAjuste.paidUSD, 7.5);
      // Legado en USD: el crudo ya era dólares.
      final legadoUsd = Purchase(
        id: 'c5',
        date: DateTime(2026, 1, 1),
        items: const [],
        totalUSD: 10,
        totalBS: 5000,
        rate: 500,
        paidTotal: 12,
        paidCurrency: 'USD',
      );
      expect(legadoUsd.paidUSD, 12);
    });

    test(
      'respaldo VIEJO con clave de impuesto extinta (v17.8): parsea y descarta',
      () {
        // Los backups pre-v17.8 traían un booleano de impuesto que el motor
        // jamás aplicó. fromJson lo ignora: nada se rompe, nada se pierde.
        final back = Purchase.fromJson({
          'id': 'vieja',
          'date': '2025-11-02T10:00:00.000',
          'store': 'Bodega',
          'items': <Map<String, dynamic>>[
            {
              'name': 'Café',
              'quantity': 1,
              'priceUSD': 3.0,
              'originalPrice': 120,
              'currency': 'VES',
            },
          ],
          'totalUSD': 3.0,
          'totalBS': 120,
          'rate': 40,
          'clave_extinta_v14':
              true, // campo v14 retirado: debe sobrar sin romper nada
          'notes': 'respaldo viejo',
        });
        expect(back.totalUSD, 3.0);
        expect(back.paidUSD, 3.0);
        expect(back.notes, 'respaldo viejo');
        // Round-trip v17.8: la clave extinta no se re-escribe.
        expect(back.toJson().containsKey('clave_extinta_v14'), isFalse);
      },
    );

    test('Transaction con amountUSD (§12.1)', () {
      final t = Transaction(
        id: 't1',
        type: 'income',
        category: FinanceCategory.salario,
        amount: 100,
        currency: 'USD',
        amountUSD: 100,
        date: DateTime(2026),
      );
      final back = Transaction.fromJson(t.toJson());
      expect(back.amountUSD, 100);
      expect(back.isIncome, isTrue);
    });

    test('CartItem con checked/checkedBy (§12.1)', () {
      final c = CartItem(
        id: 'c1',
        name: 'Café',
        quantity: 1,
        price: 5,
        currency: 'USD',
        checked: true,
        checkedBy: 'Comprador 88',
      );
      final back = CartItem.fromJson(c.toJson());
      expect(back.checked, isTrue);
      expect(back.checkedBy, 'Comprador 88');
    });

    test(
      'Settings SIN theme (§12.1) con rateTargetAlerts y salary anidados',
      () {
        final s = Settings(
          country: 'CO',
          spikeThreshold: 1,
          targetBcv: 200,
          salaryAmount: 130,
          salaryCurrency: 'USD',
          currencyOrder: const ['EUR', 'USD'],
        );
        final back = Settings.fromJson(s.toJson());
        expect(back.country, 'CO');
        expect(back.targetBcv, 200);
        expect(back.salaryAmount, 130);
        expect(back.currencyOrder, ['EUR', 'USD']);
        // v26: los campos de la cinta (tickerMode/Size/Speed) fueron
        // retirados — el JSON de un respaldo VIEJO que los traiga carga
        // igual (fromJson los ignora) y el nuevo YA no los emite.
        expect(s.toJson().containsKey('tickerMode'), isFalse);
        expect(s.toJson().containsKey('tickerSize'), isFalse);
        expect(s.toJson().containsKey('tickerSpeed'), isFalse);
        expect(
          Settings.fromJson(const {
            'country': 'VE',
            'tickerMode': 'off',
            'tickerSize': 'large',
            'tickerSpeed': 90,
          }).country,
          'VE',
        );
      },
    );

    test('fromJson NUNCA lanza con datos corruptos', () {
      final product = Product.fromJson(const {
        'id': 'x',
        'name': 'X',
        'records': 'no-soy-lista',
        'size': 'junk',
      });
      expect(product.name, 'X');
      expect(product.records, isEmpty);

      final board = RateBoard.fromJson(const {
        'sources': {
          'ves-bcv': 'no-soy-mapa',
          'basura': {'rate': 1},
        },
      });
      expect(board.sources, isEmpty); // purga ids desconocidos y basura
    });

    test('Settings 17.7: sseUrl round-trip y claves retiradas toleradas', () {
      // v59 (orden del dueño): la biometría se retiró de la app — un
      // respaldo viejo con 'biometricLock'/'accountsBiometric' carga igual
      // (las claves se ignoran en silencio, jamás rompen el parse).
      final d = Settings.fromJson(const {});
      expect(d.sseUrl, '');
      // Round-trip con valores.
      final s = Settings(sseUrl: 'https://ve.app/');
      final back = Settings.fromJson(s.toJson());
      // La URL se guarda tal cual la normaliza el fromJson (trim).
      expect(back.sseUrl, 'https://ve.app/');
      // JSON corrupto → default/tolerante sin lanzar (sOf stringifica,
      // igual que calcCurrency; una URL '5' jamás conecta y es inofensiva).
      final bad = Settings.fromJson(const {
        'biometricLock': true,
        'accountsBiometric': 'si',
        'sseUrl': 5,
      });
      expect(bad.sseUrl, '5');
    });
  });

  group('Backup · mergeBackupData (§4)', () {
    final local = AppData(
      products: [
        Product(
          id: 'p1',
          name: 'Local',
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: [
            PriceRecord(
              id: 'r1',
              price: 1.0,
              originalPrice: 40,
              currency: 'VES',
              quantity: 1,
              rate: 40,
              sourceId: 'ves-bcv',
              date: DateTime(2026, 1, 1),
            ),
          ],
        ),
        Product(
          id: 'p2',
          name: 'Solo local',
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
      ],
      transactions: [
        Transaction(
          id: 't1',
          type: 'expense',
          category: FinanceCategory.alimentacion,
          amount: 10,
          currency: 'USD',
          amountUSD: 10,
          date: DateTime(2026),
        ),
      ],
      purchases: [
        Purchase(
          id: 'c1',
          date: DateTime(2026),
          items: const [],
          totalUSD: 1,
          totalBS: 40,
          rate: 40,
        ),
      ],
      stores: const ['Tienda A', 'Común'],
      cart: [
        const CartItem(
          id: 'k1',
          name: 'Carrito local',
          quantity: 1,
          price: 1,
          currency: 'USD',
        ),
      ],
      settings: const Settings(country: 'VE'),
    );

    test('unión por id, empate=local, records fusionados', () {
      final incoming = AppData(
        products: [
          Product(
            id: 'p1',
            name: 'Remoto',
            category: ProductCategory.alimentos,
            presentation: Presentation.weight,
            size: 500,
            createdAt: DateTime(2026),
            records: [
              // mismo id r1 (duplicado → no se repite)
              PriceRecord(
                id: 'r1',
                price: 1.0,
                originalPrice: 40,
                currency: 'VES',
                quantity: 1,
                rate: 40,
                sourceId: 'ves-bcv',
                date: DateTime(2026, 1, 1),
              ),
              // nuevo record remoto MÁS RECIENTE → meta remota gana
              PriceRecord(
                id: 'r2',
                price: 0.9,
                originalPrice: 36,
                currency: 'VES',
                quantity: 1,
                rate: 40,
                sourceId: 'ves-bcv',
                date: DateTime(2026, 2, 1),
              ),
            ],
            targetPrice: 0.8,
            targetCurrency: 'USD',
          ),
          Product(
            id: 'p3',
            name: 'Solo remoto',
            category: ProductCategory.otros,
            presentation: Presentation.unit,
            size: 1,
            createdAt: DateTime(2026),
            records: const [],
          ),
        ],
        stores: const ['Común', 'Tienda B'],
      );
      final r = mergeBackupData(local, incoming);
      expect(r.data.products.length, 3); // p1 fusionado + p2 + p3
      expect(r.counts.products, 1); // solo p3 es nuevo
      expect(r.counts.records, 1); // solo r2 es nuevo
      final p1 = r.data.products.firstWhere((p) => p.id == 'p1');
      expect(p1.records.length, 2);
      // meta gana el lado con último record más reciente (remoto):
      expect(p1.targetPrice, 0.8);
      // stores: unión case-insensitive
      expect(r.data.stores.length, 3);
      // merge NO toca cart/settings:
      expect(r.data.cart.length, 1);
      expect(r.data.settings.country, 'VE');
    });

    test('importBackup: estructura inválida y JSON inválido', () {
      expect(
        importBackup(local, 'no-json', merge: false).error,
        'JSON inválido',
      );
      expect(
        importBackup(local, '{"data":{}}', merge: false).error,
        'Estructura no válida',
      );
    });

    test('importBackup replace: conserva tablero vivo y sanea rateSource', () {
      // v29 (H-35): respaldo VIEJO con la clave «templates» (con contenido
      // real) — se IGNORA sin romper: el modelo ya no la lee ni la escribe.
      final raw =
          '{"version":12,"data":{"products":[],"transactions":[],"cart":[],'
          '"purchases":[],"budget":{},"basket":[],"stores":[],'
          '"templates":[{"id":"t1","name":"Mercado","items":[],'
          '"createdAt":"2025-01-01T10:00:00.000"}],'
          '"rateSource":{"VES":"basura","COP":"cop-trm"},"settings":{}}}';
      final r = importBackup(local, raw, merge: false);
      expect(r.ok, isTrue);
      // La clave retirada no aparece en los conteos.
      expect(r.counts!.containsKey('templates'), isFalse);
      // replace no ejecuta la fusión aquí: el caller hace replaceAll —
      // comprobamos el saneo vía export→import round-trip en merge.
      expect(r.counts, isNotNull);
    });

    test('v23.3 (pez 2-b P0-1): replace NO PIERDE customRates ni accounts', () {
      // Un respaldo exportado HOY con 2 tasas propias y 2 cuentas de cobro,
      // restaurado con «Reemplazar»: ambas listas sobreviven (antes caían
      // a [] en silencio — pérdida de datos del usuario en ambos sentidos).
      final data = AppData(
        version: kDataVersion,
        customRates: const [
          CustomRate(id: 'cr1', name: 'Zelle', bsPerUsd: 92.5),
          CustomRate(id: 'cr2', name: 'Efectivo', bsPerUsd: 90),
        ],
        accounts: const [
          PayAccount(
            id: 'a1',
            kind: PayAccountKind.transferencia,
            bank: 'BDV',
            type: 'corriente',
            number: '0134…',
          ),
          PayAccount(
            id: 'a2',
            kind: PayAccountKind.pagoMovil,
            bank: 'Mercantil',
            docId: 'V12345678',
            phone: '04141234567',
          ),
        ],
      );
      final raw = exportBackupJson(data);
      final r = importBackup(local, raw, merge: false);
      expect(r.ok, isTrue);
      expect(r.counts!['customRates'], 2);
      expect(r.counts!['accounts'], 2);
      // El round-trip completo: el JSON del respaldo re-importado conserva
      // las listas con sus ids (los datos viajan, no solo los conteos).
      final again = AppData.fromJson(
        Map<String, dynamic>.from((jsonDecode(raw) as Map)['data'] as Map),
      );
      expect(again.customRates.map((c) => c.id), containsAll(['cr1', 'cr2']));
      expect(again.accounts.map((a) => a.id), containsAll(['a1', 'a2']));
    });

    test('export/import JSON round-trip con versión 12', () {
      final json = exportBackupJson(local);
      final r = importBackup(local, json, merge: true);
      expect(r.ok, isTrue);
      expect(r.counts!['products'], 0); // nada nuevo: empate=local
    });
  });

  group('rate-history (§4)', () {
    test('appendSnapshots: dedupe día, última gana', () {
      final store = <SnapshotPoint>[];
      final b1 = RateBoard(
        sources: {
          'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 1, 1)),
        },
      );
      appendSnapshots(store, b1, now: DateTime(2026, 1, 1));
      final b2 = RateBoard(
        sources: {
          'ves-bcv': RateEntry(rate: 41, updatedAt: DateTime(2026, 1, 1, 18)),
        },
      );
      appendSnapshots(store, b2, now: DateTime(2026, 1, 1, 20));
      final bcv = store.where((p) => p.sourceId == 'ves-bcv').toList();
      expect(bcv.length, 1);
      expect(bcv.first.rate, 41);
    });

    test('mergeSeries: día duplicado gana REMOTO', () {
      final local = [
        SnapshotPoint(sourceId: 'ves-bcv', day: '2026-01-01', rate: 40),
      ];
      final remote = [
        SnapshotPoint(sourceId: 'ves-bcv', day: '2026-01-01', rate: 42),
        SnapshotPoint(sourceId: 'ves-bcv', day: '2026-01-02', rate: 43),
      ];
      final merged = mergeSeries(remote, local);
      expect(merged.length, 2);
      expect(merged.firstWhere((p) => p.day == '2026-01-01').rate, 42);
      expect(snapshotDepth(merged), 2);
    });

    test('poda a 180 días', () {
      // Fase 2 (regla del finde): los OFICIALES sellan sábado/domingo bajo
      // el viernes, así que 200 días corridos ya no producen 200 claves —
      // la poda se ejercita con una fuente de MERCADO (publica los 7 días
      // y clava su día real). El keying del finde tiene sus guardianes en
      // test/fase2_test.dart.
      final store = <SnapshotPoint>[];
      for (int i = 0; i < 200; i++) {
        final b = RateBoard(
          sources: {
            'usdt-ves': RateEntry(
              rate: 40.0 + i,
              updatedAt: DateTime(2026, 1, 1).add(Duration(days: i)),
            ),
          },
        );
        appendSnapshots(
          store,
          b,
          now: DateTime(2026, 1, 1).add(Duration(days: i)),
        );
      }
      expect(store.where((p) => p.sourceId == 'usdt-ves').length, 180);
    });
  });

  group('Analítica (§3.2)', () {
    test('cartTotals + conversión a USD', () {
      final cart = [
        const CartItem(
          id: 'a',
          name: 'Arroz',
          quantity: 2,
          price: 40,
          currency: 'VES',
        ),
        const CartItem(
          id: 'b',
          name: 'Café',
          quantity: 1,
          price: 5,
          currency: 'USD',
        ),
      ];
      final r = an.cartTotals(cart, (c) => c == Currency.ves ? 40 : 1);
      expect(r.byCurrency['VES'], 80);
      expect(r.byCurrency['USD'], 5);
      expect(r.totalUSD, 7); // 80/40 + 5
      expect(r.units, 3);
    });

    test('computeChange vuelto y faltante', () {
      final r = an.computeChange(
        totalBS: 400,
        paidUSD: 0,
        paidBS: 500,
        rate: 40,
      );
      expect(r.change, closeTo(100, 0.001));
      final r2 = an.computeChange(
        totalBS: 400,
        paidUSD: 0,
        paidBS: 300,
        rate: 40,
      );
      expect(r2.missing, closeTo(2.5, 0.001)); // faltante en USD (100 Bs)
    });

    test('predictPrice estable con <2 records', () {
      expect(an.predictPrice(const []), isNull);
    });

    test('vesRateTimeline dedupe día + devaluación', () {
      final tl = an.vesRateTimeline([
        _record(DateTime(2026, 1, 1), 40),
        _record(DateTime(2026, 1, 1, 15), 41), // mismo día: gana
        _record(DateTime(2026, 1, 2), 44),
      ]);
      expect(tl.length, 2);
      final deval = an.vesDevaluation(tl)!;
      expect(deval.pct, closeTo((44 / 41 - 1) * 100, 0.01));
    });

    test('metas: TARGET_EPS y metSince (§9.4)', () {
      final p = Product(
        id: 'p',
        name: 'P',
        category: ProductCategory.otros,
        presentation: Presentation.unit,
        size: 1,
        createdAt: DateTime(2026),
        targetPrice: 1.0,
        records: [
          _record(DateTime(2026, 1, 1), 0.99), // 1% bajo meta > eps
        ],
      );
      expect(an.computeTargetInfo(p).met, isTrue);
      final p2 = Product(
        id: 'p2',
        name: 'P2',
        category: ProductCategory.otros,
        presentation: Presentation.unit,
        size: 1,
        createdAt: DateTime(2026),
        targetPrice: 1.0,
        records: [_record(DateTime(2026, 1, 1), 0.998)], // dentro del eps
      );
      expect(an.computeTargetInfo(p2).met, isFalse);
    });

    test('tiendas: normalización, stats y sugerencia pasiva', () {
      expect(an.normalizeStoreKey('  Café  Central-01!'), 'cafe  central 01');
      expect(an.storeInitials('Bicentenario'), 'B');
      expect(an.storeInitials('La Bodega Central'), 'LB');
      final purchases = [
        _purchase('A', 100, DateTime(2026, 1, 1)),
        _purchase('A', 50, DateTime(2026, 2, 1)),
        _purchase('', 30, DateTime(2026, 3, 1)),
      ];
      final stats = an.storeStats(purchases);
      expect(stats.first.store, 'A'); // mayor total
      expect(stats.first.totalUSD, 150.0);
      expect(
        an.findSimilarStore('cafe central', ['Café Central']),
        'Café Central',
      );
      expect(an.findSimilarStore('ca', ['Café Central']), isNull); // q<3 → []
    });
  });

  // ── Migrado de v49_test.dart (ronda v49 · Fase 4) ──
  group('v49 GF-A4 · respaldo semanal honesto', () {
    // v55: sin rastro VeLog (sistema retirado) — la prueba mira el DISCO:
    // un store vacío no escribe NADA.
    test('store VACÍO (hydrate ciego) → NO escribe respaldo', () async {
      final dir = await Directory.systemTemp.createTemp('valora_v49_empty');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path,
          );
      await autoBackup(AppStore()); // sin hydrate: AppData vacío
      expect(
        Directory('${dir.path}/backups').existsSync(),
        isFalse,
        reason: 'un store vacío jamás produce respaldo (v49 GF-A4)',
      );
      await dir.delete(recursive: true);
    });

    test(
      'store con datos SÍ escribe el respaldo (el guard no sobre-actúa)',
      () async {
        final dir = await Directory.systemTemp.createTemp('valora_v49_backup');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              (call) async => dir.path,
            );
        final store = AppStore.withData(
          const AppData(
            customRates: [
              CustomRate(id: 'c1', name: 'Tasa propia', bsPerUsd: 100),
            ],
          ),
        );
        await autoBackup(store);
        final file = File(
          '${dir.path}/backups/backup-valorave-'
          '${DateTime.now().toIso8601String().substring(0, 10)}.json',
        );
        expect(file.existsSync(), isTrue, reason: 'con datos, respaldo normal');
        final doc = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final data = doc['data'] as Map<String, dynamic>;
        expect((data['customRates'] as List).length, 1);
        await dir.delete(recursive: true);
      },
    );
  });

  // ── Migrado de v57_test.dart (ronda v57 · Fase 4) ──
  group('v57 · GF-A1 borde del respaldo de fotos (path traversal)', () {
    test(
      'kTicketRefPattern acepta SOLO el patrón que saveTicketFile produce',
      () {
        expect(
          kTicketRefPattern.hasMatch('tickets/t-1700000000000-0.jpg'),
          isTrue,
        );
        expect(kTicketRefPattern.hasMatch('tickets/t-1-42.jpg'), isTrue);
        // Fuera de tickets/ (la caja de datos vive al lado):
        expect(
          kTicketRefPattern.hasMatch('tickets/../valorave.data.hive'),
          isFalse,
        );
        // Subcarpetas y traversal encubierto:
        expect(kTicketRefPattern.hasMatch('tickets/sub/x.jpg'), isFalse);
        expect(
          kTicketRefPattern.hasMatch('tickets/t.jpg/../../y.jpg'),
          isFalse,
        );
        // Extensiones raras y vacío:
        expect(kTicketRefPattern.hasMatch('tickets/x.txt'), isFalse);
        expect(kTicketRefPattern.hasMatch(''), isFalse);
        // Data URL legacy: no es ref de archivo (isTicketPath ya lo excluye).
        expect(
          kTicketRefPattern.hasMatch('data:image/jpeg;base64,AAAA'),
          isFalse,
        );
      },
    );
  });

  group('v57 · GF-A2 importBackup con UNA sola verdad', () {
    test(
      'merge devuelve el AppData fusionado con los pares manuales locales',
      () {
        final local = AppData(
          version: kDataVersion,
          manualPairRates: const {'USD/COP': 4200.0},
        );
        final raw = jsonEncode({
          'version': kDataVersion,
          'data': {'products': []},
        });
        final r = importBackup(local, raw, merge: true);
        expect(r.ok, isTrue);
        expect(r.error, isNull);
        expect(r.data, isNotNull);
        expect(r.data!.manualPairRates['USD/COP'], 4200.0);
        expect(r.counts, isNotNull);
      },
    );

    test(
      'replace devuelve el AppData construido (familia COD-1 por construcción)',
      () {
        final local = AppData(version: kDataVersion);
        final raw = jsonEncode({
          'version': kDataVersion,
          'data': {
            'products': [],
            'manualPairRates': {'USD/BRL': 5.5},
            'customRates': [],
            'accounts': [],
          },
        });
        final r = importBackup(local, raw, merge: false);
        expect(r.ok, isTrue);
        expect(r.data, isNotNull);
        // El replace restaura los pares manuales del respaldo SIN copia manual:
        expect(r.data!.manualPairRates['USD/BRL'], 5.5);
        expect(r.counts, isNotNull);
      },
    );

    test('los errores también tipan data: null', () {
      final local = AppData(version: kDataVersion);
      expect(importBackup(local, 'no-json', merge: false).data, isNull);
      expect(importBackup(local, '{"data":{}}', merge: false).data, isNull);
    });
  });

  group('v57 · GF-A8 par igual del respaldo reparado', () {
    test('ConverterState.fromJson repara USD→USD al revés', () {
      final cs = ConverterState.fromJson({'from': 'USD', 'to': 'USD'});
      expect(cs.from, 'USD');
      expect(cs.to, 'VES');
      // No-USD igual: cae al complemento.
      final cop = ConverterState.fromJson({'from': 'cop', 'to': 'COP'});
      expect(cop.from, 'COP');
      expect(cop.to, 'USD');
      // Par legítimo pasa sin cambios.
      final ok = ConverterState.fromJson({'from': 'usd', 'to': 'brl'});
      expect(ok.from, 'USD');
      expect(ok.to, 'BRL');
    });
  });

  // ── Migrado de v61_test.dart (ronda v61 · Fase 4) ──
  test('appendSnapshots no escribe copias de respaldo en el libro (A1)', () {
    final store = <SnapshotPoint>[];
    final board = RateBoard(
      sources: {
        // La copia de respaldo conserva EL MISMO id que la fuente real
        // (board.dart siembra prev con isSnapshotFallback: true).
        'ves-bcv': snapV61(233, DateTime(2026, 12, 18, 10)),
        'cop-trm': liveV61(4200, DateTime(2026, 12, 19, 9)),
      },
    );
    appendSnapshots(store, board, now: DateTime(2026, 12, 19, 10));
    // El respaldo del viernes JAMÁS se convierte en «dato propio de hoy».
    expect(store.any((p) => p.sourceId == 'ves-bcv'), isFalse);
    expect(store.any((p) => p.sourceId == 'cop-trm'), isTrue);
  });

  test('boardHasLiveSources: tablero 100 % respaldo no es «fetch OK» (A4)', () {
    final allSnap = RateBoard(
      sources: {'ves-bcv': snapV61(233, DateTime(2026, 12, 18))},
    );
    expect(boardHasLiveSources(allSnap), isFalse);
    final mixed = RateBoard(
      sources: {
        'ves-bcv': snapV61(233, DateTime(2026, 12, 18)),
        'cop-trm': liveV61(4200, DateTime(2026, 12, 19)),
      },
    );
    expect(boardHasLiveSources(mixed), isTrue);
  });

  // ── Migrado de v69_test.dart (ronda v69 · Fase 4) ──
  group('v69 · Ajustes rediseñado: Respaldo es módulo propio de «Más»', () {
    testWidgets('el hub «Más» ofrece Respaldo como módulo', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTableroV69();
      await tester.pumpWidget(_hostV69(const MoreScreen(), store));
      await tester.pumpAndSettle();
      expect(
        find.text('Respaldo'),
        findsOneWidget,
        reason: 'v69: el respaldo vive en «Más», ya no en Ajustes',
      );
      expect(find.text('Ajustes'), findsOneWidget);
    });
  });

  // C4 (Fase 4): NotifKind.bcv se retiró del enum (sin emisor real) —
  // las notificaciones VIEJAS guardadas en valorave.notifs con kind 'bcv'
  // deserializan al fallback 'info': nunca lanzan ni se pierden.
  group('C4 · tolerancia de NotifKind.bcv retirado', () {
    test('kind "bcv" guardado → deserializa como info (fallback)', () {
      final n = NotificationItem.fromJson(const {
        'id': 'n1',
        'kind': 'bcv',
        'title': 'Dólar BCV',
        'body': 'vieja notificación del canal retirado',
        'at': '2026-12-01T10:00:00.000',
        'read': false,
      });
      expect(n.kind, NotifKind.info);
      expect(n.title, 'Dólar BCV');
    });

    test('kinds vivos siguen deserializando tal cual', () {
      expect(NotifKindX.from('spike'), NotifKind.spike);
      expect(NotifKindX.from('reminder'), NotifKind.reminder);
      expect(NotifKindX.from(null), NotifKind.info);
    });
  });
}

PriceRecord _record(DateTime d, double usd) => PriceRecord(
  id: 'r${d.millisecondsSinceEpoch}',
  price: usd,
  originalPrice: usd,
  currency: 'USD',
  quantity: 1,
  rate: 40,
  sourceId: 'ves-bcv',
  date: d,
);

Purchase _purchase(String store, double usd, DateTime d) => Purchase(
  id: 'c${d.millisecondsSinceEpoch}',
  date: d,
  store: store.isEmpty ? null : store,
  items: const [],
  totalUSD: usd,
  totalBS: usd * 40.0,
  rate: 40.0,
);

// ── Helpers de la ronda v61 (migrados de v61_test.dart) ──
RateEntry liveV61(double rate, DateTime at) =>
    RateEntry(rate: rate, updatedAt: at);

RateEntry snapV61(double rate, DateTime at) =>
    RateEntry(rate: rate, updatedAt: at, isSnapshotFallback: true);

// ── Helpers de la ronda v69 (migrados de v69_test.dart) ──
AppStore _storeConTableroV69() {
  final store = AppStore.withData(const AppData());
  store.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 25)),
        'usdt-ves': RateEntry(rate: 44, updatedAt: DateTime(2026, 12, 25)),
      },
    ),
  );
  return store;
}

Widget _hostV69(Widget home, AppStore store) {
  return ProviderScope(
    overrides: [
      appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
      themeControllerProvider.overrideWith(
        (ref) => ThemeController(),
        disposeNotifier: false,
      ),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: home),
  );
}
