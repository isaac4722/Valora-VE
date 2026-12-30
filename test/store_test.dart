/// Tests del AppStore (§2 · todas las acciones) con Hive en directorio temp.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:valorave/data/rate_history.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/features/lista/checkout_modal.dart'
    show cartTotals, showCheckoutSheet;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/providers/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/core/theme.dart' show AppTheme;
import 'package:valorave/features/settings/settings_screen.dart'
    show validarTasaPropia;
import 'package:valorave/features/shell/main_shell.dart' show tabEfectiva;
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/features/lista/checkout_modal.dart'
    show CheckoutModal, CheckoutModalState;
import 'package:valorave/data/board.dart';
import 'package:valorave/widgets/ui.dart';
import 'package:valorave/core/analytics.dart' as an;
import 'package:valorave/features/products/product_sheet.dart';
import 'package:flutter/services.dart' show rootBundle, FontLoader, ByteData;
import 'package:valorave/widgets/app_router.dart' show buildRouter, kNavBarKey;

Future<void> main() async {
  late Directory tmp;
  late AppStore store;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('valorave_test');
    store = AppStore();
    await store.hydrate(testDir: tmp.path);
  });

  tearDown(() async {
    await Hive.close(); // aísla cajas entre tests
    await tmp.delete(recursive: true);
  });

  group('Fuentes de tasa y motor', () {
    test('setRateBoard purga ids desconocidos y estampa fetchedAt', () {
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026)),
            'fuente-muerta': RateEntry(rate: 1, updatedAt: DateTime(2026)),
          },
        ),
      );
      expect(store.board.sources.containsKey('ves-bcv'), isTrue);
      expect(store.board.sources.containsKey('fuente-muerta'), isFalse);
      expect(store.board.fetchedAt, isNotNull);
    });

    test('setRateSource valida y hace fallback', () {
      store.setRateSource(Currency.ves, 'inventado');
      expect(store.sourceFor(Currency.ves), 'ves-bcv');
      // v50: «ves-parallel» es un id retirado → fallback al Dólar BCV.
      store.setRateSource(Currency.ves, 'ves-parallel');
      expect(store.sourceFor(Currency.ves), 'ves-bcv');
      store.setRateSource(Currency.ves, 'ves-manual');
      expect(store.sourceFor(Currency.ves), 'ves-manual');
    });

    test('setManualRate: >0 guarda, <=0 borra', () {
      store.setManualRate('ves-manual', 50);
      expect(store.contextOf().rate('ves-manual'), 50);
      store.setManualRate('ves-manual', -1);
      expect(store.contextOf().rate('ves-manual'), 0);
    });

    test('setModuleRateSource: inválido borra → global', () {
      store.setModuleRateSource(
        RateModule.converter,
        Currency.ves,
        'ves-manual',
      );
      expect(store.settings.rateSourcesByModule['converter:VES'], 'ves-manual');
      store.setModuleRateSource(
        RateModule.converter,
        Currency.ves,
        'inventado',
      );
      expect(
        store.settings.rateSourcesByModule.containsKey('converter:VES'),
        isFalse,
      );
    });

    test('setCountry ajusta fuente EUR y converter USD→moneda del país', () {
      store.setCountry(Country.CO);
      expect(store.settings.country, 'CO');
      expect(store.data.rateSource['EUR'], 'eur-cop');
      expect(store.data.converter.from, 'USD');
      expect(store.data.converter.to, 'COP');
      // País con moneda USD (Global/US): el par cae a USD→VES (§2.1).
      store.setCountry(Country.US);
      expect(store.data.converter.to, 'VES');
    });
  });

  group('Productos (§2.2)', () {
    test('addProduct con firstRecord + addStore', () {
      final p = store.addProduct(
        Product(
          id: '',
          name: 'Café',
          category: ProductCategory.alimentos,
          presentation: Presentation.weight,
          size: 250,
          createdAt: DateTime(2026),
          records: const [],
        ),
        PriceRecord(
          id: '',
          price: 5.0,
          originalPrice: 200,
          currency: 'VES',
          quantity: 1,
          store: 'Bodega',
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026),
        ),
      );
      expect(p.id, isNotEmpty);
      expect(p.records.length, 1);
      expect(store.stores, contains('Bodega'));
    });

    test('deleteProduct con cascada de canasta', () {
      final p = store.addProduct(
        Product(
          id: '',
          name: 'X',
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
        null,
      );
      store.addToBasket(p.id, 2);
      store.deleteProduct(p.id);
      expect(store.products.any((x) => x.id == p.id), isFalse);
      expect(store.basket.any((b) => b.productId == p.id), isFalse);
    });

    test(
      'addRecord estampa metSince al quedar bajo meta y limpia al subir',
      () {
        final p = store.addProduct(
          Product(
            id: '',
            name: 'Y',
            category: ProductCategory.otros,
            presentation: Presentation.unit,
            size: 1,
            createdAt: DateTime(2026),
            records: const [],
          ),
          null,
        );
        store.updateProduct(
          p.id,
          Product(
            id: p.id,
            name: 'Y',
            category: ProductCategory.otros,
            presentation: Presentation.unit,
            size: 1,
            createdAt: p.createdAt,
            records: p.records,
            targetPrice: 10,
          ),
        );
        store.addRecord(
          p.id,
          PriceRecord(
            id: '',
            price: 9.0,
            originalPrice: 9,
            currency: 'USD',
            quantity: 1,
            rate: 1,
            sourceId: 'usd',
            date: DateTime(2026),
          ),
        );
        expect(store.products.first.metSince, isNotNull);
        store.addRecord(
          p.id,
          PriceRecord(
            id: '',
            price: 11.0,
            originalPrice: 11,
            currency: 'USD',
            quantity: 1,
            rate: 1,
            sourceId: 'usd',
            date: DateTime(2026, 2),
          ),
        );
        expect(store.products.first.metSince, isNull);
      },
    );

    test('setUnavailable estampa y limpia', () {
      final p = store.addProduct(
        Product(
          id: '',
          name: 'Z',
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
        null,
      );
      store.setUnavailable(p.id, true);
      expect(store.products.first.isUnavailable, isTrue);
      store.setUnavailable(p.id, false);
      expect(store.products.first.isUnavailable, isFalse);
    });

    test('importProducts dedupe por barcode y nombre', () {
      final n = store.importProducts([
        (name: 'Harina de maíz blanco', barcode: '7590211000012', date: null),
        (name: 'HARINA DE MAÍZ BLANCO', barcode: null, date: null),
        (name: 'Producto nuevo', barcode: null, date: null),
      ]);
      expect(n, 2); // dedupe por barcode+nombre: «Harina…» y «Producto nuevo»
    });

    test(
      'importProducts: barcode manda, nombre sin barcode no bloquea otro',
      () {
        // Dos productos con MISMO nombre pero distinto barcode: con barcode el
        // dedupe es EXCLUSIVAMENTE por barcode → ambos entran.
        final n = store.importProducts([
          (name: 'Café', barcode: '111', date: null),
          (name: 'Café', barcode: '222', date: null),
          (
            name: 'Café',
            barcode: null,
            date: null,
          ), // sin barcode → dedupe por nombre
        ]);
        expect(n, 2);
      },
    );

    test('addPurchase genera id único si viene sin él', () {
      store.addPurchase(
        Purchase(
          id: '',
          date: DateTime(2026),
          items: const [],
          totalUSD: 5,
          totalBS: 200,
          rate: 40,
        ),
      );
      expect(store.purchases.first.id, isNotEmpty);
    });
  });

  group('Carrito y presupuesto (§2.3)', () {
    test('addToCart: dedupe suma quantity', () {
      store.addToCart(
        const CartItem(
          id: '',
          name: 'Pan',
          quantity: 1,
          price: 10,
          currency: 'VES',
        ),
      );
      store.addToCart(
        const CartItem(
          id: '',
          name: 'pan',
          quantity: 2,
          price: 10,
          currency: 'VES',
        ),
      );
      expect(store.cart.length, 1);
      expect(store.cart.first.quantity, 3);
    });

    test('setBudget 0 limpia el monto pero CONSERVA la moneda (v19)', () {
      store.setBudget(100, 'VES');
      expect(store.data.budget.amount, 100);
      store.setBudget(0, 'VES');
      expect(store.data.budget.amount, 0);
      // Bug del dueño: cambiar la moneda sin monto la reseteaba a VES.
      store.setBudget(0, 'EUR');
      expect(store.data.budget.currency, 'EUR');
      expect(store.data.budget.amount, 0);
      store.setBudget(250, 'EUR');
      expect(store.data.budget.currency, 'EUR');
      expect(store.data.budget.amount, 250);
    });

    test('setConverterPair JAMÁS acepta divisas iguales (v19)', () {
      store.setConverterPair('USD', 'VES');
      expect(store.data.converter.from, 'USD');
      expect(store.data.converter.to, 'VES');
      // Par igual entrante → el otro lado se despeja (USD complemento).
      store.setConverterPair('VES', 'VES');
      expect(store.data.converter.from, 'VES');
      expect(store.data.converter.to, 'USD');
      expect(store.data.converter.from != store.data.converter.to, isTrue);
      // USD→USD → cae a VES.
      store.setConverterPair('USD', 'USD');
      expect(store.data.converter.to, 'VES');
      // Casos normales intactos.
      store.setConverterPair('EUR', 'COP');
      expect(store.data.converter.from, 'EUR');
      expect(store.data.converter.to, 'COP');
    });

    test('updateBasketItem <=0 elimina', () {
      final p = store.addProduct(
        Product(
          id: '',
          name: 'W',
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
        null,
      );
      store.addToBasket(p.id, 1);
      store.updateBasketItem(p.id, 0);
      expect(store.basket, isEmpty);
    });
  });

  group('Persistencia y resetAll (§2.5)', () {
    test(
      'round-trip Hive: los datos sobreviven una nueva hidratación',
      () async {
        store.addToCart(
          const CartItem(
            id: '',
            name: 'Persistente',
            quantity: 1,
            price: 1,
            currency: 'USD',
          ),
        );
        final store2 = AppStore();
        await store2.hydrate(testDir: tmp.path);
        expect(store2.cart.any((c) => c.name == 'Persistente'), isTrue);
      },
    );

    test('resetAll conserva SOLO el tablero vivo (§2.5 v15)', () {
      store.setRateBoard(
        RateBoard(
          sources: {'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026))},
        ),
      );
      store.addToCart(
        const CartItem(
          id: '',
          name: 'X',
          quantity: 1,
          price: 1,
          currency: 'USD',
        ),
      );
      store.setCountry(Country.CO); // muda settings + rateSource + converter
      store.resetAll();
      expect(store.cart, isEmpty);
      expect(store.board.sources['ves-bcv'], isNotNull);
      // Settings y rateSource vuelven a defaults de fábrica (país VE, EUR
      // oficial a Bs), el conversor al par canónico USD→VES.
      expect(store.settings.country, 'VE');
      expect(store.settings.onboarded, isFalse);
      expect(store.data.rateSource['EUR'], 'eur-ves-oficial');
      expect(store.data.converter.from, 'USD');
      expect(store.data.converter.to, 'VES');
      // El ring de notificaciones también se vacía.
      store.pushNotification(kind: NotifKind.info, title: 'T', body: 'b');
      store.resetAll();
      expect(store.notifs, isEmpty);
    });
  });

  group('Snapshots · snapshotSeries (§4)', () {
    test('recorta a los últimos [days] días', () {
      final now = DateTime.now();
      final store2 = <SnapshotPoint>[
        SnapshotPoint(
          sourceId: 'ves-bcv',
          day: SnapshotPoint.dayKey(now.subtract(const Duration(days: 200))),
          rate: 1,
        ),
        SnapshotPoint(
          sourceId: 'ves-bcv',
          day: SnapshotPoint.dayKey(now.subtract(const Duration(days: 40))),
          rate: 2,
        ),
        SnapshotPoint(
          sourceId: 'ves-bcv',
          day: SnapshotPoint.dayKey(now.subtract(const Duration(days: 5))),
          rate: 3,
        ),
        SnapshotPoint(
          sourceId: 'ves-bcv',
          day: SnapshotPoint.dayKey(now),
          rate: 4,
        ),
      ];
      final s30 = snapshotSeries(store2, 'ves-bcv', 30);
      expect(s30.length, 2); // 5 días y hoy; 40 y 200 fuera
      expect(s30.last.rate, 4);
      expect(snapshotSeries(store2, 'ves-bcv', 365).length, 4);
    });
  });

  group('Centro de notificaciones y quick-tools', () {
    test('pushNotification: dedupe título 10 min y ring 50', () {
      for (int i = 0; i < 60; i++) {
        store.pushNotification(
          kind: NotifKind.info,
          title: 'Aviso $i',
          body: 'b',
        );
      }
      expect(store.notifs.length, 50);
      final before = store.notifs.length;
      store.pushNotification(
        kind: NotifKind.info,
        title: 'Aviso 59',
        body: 'dup',
      );
      expect(store.notifs.length, before); // dedupe
    });

    test('pushRecentConversion: dedupe mismo día y máx 10 (v20)', () {
      for (int i = 0; i < 15; i++) {
        store.pushRecentConversion(i.toDouble(), Currency.usd, Currency.ves);
      }
      expect(store.readRecentConversions().length, 10);
      final before = store.readRecentConversions().length;
      store.pushRecentConversion(
        14,
        Currency.usd,
        Currency.ves,
      ); // dup inmediato
      expect(store.readRecentConversions().length, before);
    });
  });

  group('Sala · eventos remotos (guard de supresión)', () {
    test(
      'applyRemoteRoomEvent aplica item_add/update/remove/clear/replace',
      () {
        store.applyRemoteRoomEvent('item_add', {
          'item': {
            'id': 'i1',
            'name': 'Remoto',
            'quantity': 2,
            'price': 10,
            'currency': 'VES',
          },
        });
        expect(store.cart.first.name, 'Remoto');
        store.applyRemoteRoomEvent('item_update', {
          'id': 'i1',
          'patch': {'quantity': 5, 'checked': true, 'checkedBy': 'Ana'},
        });
        expect(store.cart.first.quantity, 5);
        expect(store.cart.first.checkedBy, 'Ana');
        store.applyRemoteRoomEvent('item_remove', {'id': 'i1'});
        expect(store.cart, isEmpty);
        store.applyRemoteRoomEvent('list_replace', {
          'items': [
            {
              'id': 'i2',
              'name': 'Nuevo',
              'quantity': 1,
              'price': 1,
              'currency': 'USD',
            },
          ],
        });
        expect(store.cart.first.id, 'i2');
        store.applyRemoteRoomEvent('list_clear', {});
        expect(store.cart, isEmpty);
      },
    );
  });

  group('Metas de precio · checkProductTargets (17.7 · price_targets)', () {
    test(
      'anuncia el cruce fresco una vez, fija metSince y rearma al subir',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final engine = AlertEngine(prefs);
        final notifs = NotificationsService();
        final anunciados = <String>[];

        void eval() => engine.checkProductTargets(
          store: store,
          notifs: notifs,
          persist: (kind, title, body) => anunciados.add(title),
        );

        // Producto SIN meta, precio alto.
        final p = store.addProduct(
          Product(
            id: '',
            name: 'Aceite',
            category: ProductCategory.alimentos,
            presentation: Presentation.unit,
            size: 1,
            createdAt: DateTime(2026),
            records: const [],
          ),
          null,
        );
        store.addRecord(
          p.id,
          PriceRecord(
            id: '',
            price: 5,
            originalPrice: 5,
            currency: 'USD',
            quantity: 1,
            rate: 1,
            sourceId: 'usd',
            date: DateTime(2026),
          ),
        );

        // Meta fijada SOBRE el precio ya existente (2º plano): anuncia + fija metSince.
        store.setTarget(p.id, 6);
        eval();
        expect(anunciados, hasLength(1));
        expect(anunciados.first, contains('Aceite'));
        expect(
          store.products.firstWhere((x) => x.id == p.id).metSince,
          isNotNull,
        );

        // Segunda pasada el mismo día: claim por día → silencio.
        anunciados.clear();
        eval();
        expect(anunciados, isEmpty);

        // Precio sube sobre la meta → rearma (metSince a null).
        store.addRecord(
          p.id,
          PriceRecord(
            id: '',
            price: 6,
            originalPrice: 6,
            currency: 'USD',
            quantity: 1,
            rate: 1,
            sourceId: 'usd',
            date: DateTime.now(),
          ),
        );
        eval();
        expect(store.products.firstWhere((x) => x.id == p.id).metSince, isNull);
        expect(anunciados, isEmpty);
      },
    );

    test('sin meta o sin registros: silencio absoluto', () async {
      final prefs = await SharedPreferences.getInstance();
      final engine = AlertEngine(prefs);
      final p = store.addProduct(
        Product(
          id: '',
          name: 'Sal',
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
        null,
      );
      var llamadas = 0;
      void contar(_, _, _) => llamadas++;
      engine.checkProductTargets(
        store: store,
        notifs: NotificationsService(),
        persist: contar,
      );
      expect(llamadas, 0); // sin meta → nada
      store.setTarget(p.id, 1); // meta pero SIN registros
      engine.checkProductTargets(
        store: store,
        notifs: NotificationsService(),
        persist: contar,
      );
      expect(llamadas, 0);
    });
  });

  // ── Migrado de v47_test.dart (ronda v47 · Fase 4) ──
  group('Checkout cierra la compra COMPLETA (v47 COD-1)', () {
    testWidgets('«Guardar compra» vacía el carrito y deja UN solo asiento', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final store = AppStore.withData(const AppData());
      store.addToCart(
        const CartItem(
          id: 'a',
          name: 'Arroz',
          quantity: 2,
          price: 2,
          currency: 'USD',
        ),
      );
      store.addToCart(
        const CartItem(
          id: 'b',
          name: 'Pasta',
          quantity: 1,
          price: 3,
          currency: 'USD',
        ),
      );
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final poller = RatesPoller(
        store,
        NotificationsService(),
        AlertEngine(prefs),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => ThemeController(),
              disposeNotifier: false,
            ),
            ratesPollerProvider.overrideWith(
              (ref) => poller,
              disposeNotifier: false,
            ),
            alertsProvider.overrideWith((ref) => AlertEngine(prefs)),
            notificationsProvider.overrideWith((ref) => NotificationsService()),
            sharedPreferencesProvider.overrideWithValue(prefs),
            roomControllerProvider.overrideWith(
              (ref) => RoomController(store),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => showCheckoutSheet(context),
                    child: const Text('abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(store.cart, isNotEmpty, reason: 'el carrito llegó al sheet');

      await tester.tap(find.text('Guardar compra'));
      await tester.pumpAndSettle();

      expect(
        store.cart,
        isEmpty,
        reason: 'COD-1: la compra VACÍA el carrito (regresión TASK-34)',
      );
      expect(
        store.purchases.length,
        1,
        reason: 'un toque más NO duplica el asiento',
      );
      expect(
        find.text('Guardar compra'),
        findsNothing,
        reason: 'el sheet cerró tras guardar',
      );
      poller.dispose();
    });
  });

  // ── Migrado de v48_test.dart (ronda v48 · Fase 4) ──
  group('item_add remoto conserva el id del autor (v48 COD-3)', () {
    test('mismo renglón concurrente: DOS filas con SUS ids y los granulares aplican', () {
      final store = AppStore.withData(const AppData());
      store.addToCart(
        const CartItem(
          id: 'local-1',
          name: 'Huevos',
          quantity: 1,
          price: 2,
          currency: 'USD',
        ),
      );
      // El otro editor captura el MISMO renglón (nombre+precio+moneda
      // idénticos) con SU id: antes caía a addToCart y se absorbía.
      store.applyRemoteRoomEvent('item_add', {
        'item': {
          'id': 'remote-9',
          'name': 'Huevos',
          'quantity': 1,
          'price': 2,
          'currency': 'USD',
        },
      });
      expect(
        store.cart,
        hasLength(2),
        reason: 'COD-3: el remoto entra CON SU id — sin absorción local',
      );
      expect(store.cart.where((c) => c.id == 'remote-9'), hasLength(1));

      store.applyRemoteRoomEvent('item_update', {
        'id': 'remote-9',
        'patch': {'checked': true, 'checkedBy': 'Comprador 88'},
      });
      expect(
        store.cart.firstWhere((c) => c.id == 'remote-9').checked,
        isTrue,
        reason: 'el item_update granular por id ahora SÍ aplica',
      );

      store.applyRemoteRoomEvent('item_remove', {'id': 'remote-9'});
      expect(store.cart.where((c) => c.id == 'remote-9'), isEmpty);
      expect(store.cart, hasLength(1), reason: 'el local queda intacto');
    });
  });

  // ── Migrado de v56_test.dart (ronda v56 · Fase 4) ──
  group('v56 · tabEfectiva (resalto de «Más» con el shell de 4 pestañas)', () {
    test('las 4 pestañas propias se resaltan tal cual', () {
      expect(tabEfectiva(0), 0);
      expect(tabEfectiva(1), 1);
      expect(tabEfectiva(2), 2);
      expect(tabEfectiva(3), 3);
    });
    test('Productos · Historial · Ajustes caen a «Más» (índice 3)', () {
      expect(tabEfectiva(4), 3);
      expect(tabEfectiva(5), 3);
      expect(tabEfectiva(6), 3);
    });
  });

  group(
    'v56 · validarTasaPropia (el alta de tasa ya no guarda en silencio)',
    () {
      final existentes = [CustomRate(id: 'r1', name: 'Zelle', bsPerUsd: 250)];
      test('nombre vacío o demasiado largo', () {
        expect(validarTasaPropia('  ', 100, existentes), isNotNull);
        expect(validarTasaPropia('x' * 19, 100, existentes), isNotNull);
      });
      test('valor <= 0 o no finito', () {
        expect(validarTasaPropia('Binance', 0, existentes), isNotNull);
        expect(validarTasaPropia('Binance', -5, existentes), isNotNull);
        expect(validarTasaPropia('Binance', double.nan, existentes), isNotNull);
      });
      test('duplicada case-insensitive', () {
        expect(
          validarTasaPropia('zelle', 100, existentes),
          contains('ese nombre'),
        );
      });
      test('tope de 8 con mensaje que dice qué hacer', () {
        final llenas = List.generate(
          8,
          (i) => CustomRate(id: 'i$i', name: 'T$i', bsPerUsd: 1 + i.toDouble()),
        );
        expect(validarTasaPropia('Nueva', 10, llenas), contains('retira una'));
      });
      test('válida → null (el alta procede)', () {
        expect(validarTasaPropia('Binance', 120.5, existentes), isNull);
      });
    },
  );

  // ── Migrado de v62_test.dart (ronda v62 · Fase 4) ──
  group('v62 · GF-A3 · cop-avg cuenta operandos, no exige ambos', () {
    test('TRM viva + mercado caído → cop-avg = TRM (un solo operando)', () {
      final store = _storeV62();
      store.setRateBoard(
        RateBoard(
          sources: {
            'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 12, 20)),
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      final ctx = store.contextOf();
      expect(ctx.rate('cop-avg'), 4000);
      // La vía del usuario: seleccionar «Promedio» de COP convive.
      store.setRateSource(Currency.cop, 'cop-avg');
      expect(ctx.activeRate(Currency.cop), 4000);
    });

    test('TRM + mercado vivos → promedio de ambos (regla 4 intacta)', () {
      final store = _storeV62();
      store.setRateBoard(
        RateBoard(
          sources: {
            'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 12, 20)),
            'cop-market': RateEntry(
              rate: 4200,
              updatedAt: DateTime(2026, 12, 20),
            ),
          },
        ),
      );
      expect(store.contextOf().rate('cop-avg'), 4100);
    });

    test('sin operandos vivos → no hay cop-avg (jamás inventa)', () {
      final store = _storeV62();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      expect(store.contextOf().rate('cop-avg'), 0);
    });
  });

  group('v62 · GF-A5 · paidUSD no suma el crudo como USD', () {
    test('legado COP sin paidTotalUSD → cuenta el total de la compra', () {
      final p = Purchase(
        id: 'p1',
        date: DateTime(2026, 12, 20),
        items: const [],
        totalUSD: 20,
        totalBS: 800,
        rate: 40,
        paidTotal: 50, // 50 COP crudos
        paidCurrency: 'COP',
      );
      // Antes: devolvía 50 «USD» inventados; ahora el total real de la compra.
      expect(p.paidUSD, 20);
    });

    test('legado VES conserva su conversión con la tasa de la compra', () {
      final p = Purchase(
        id: 'p2',
        date: DateTime(2026, 12, 20),
        items: const [],
        totalUSD: 20,
        totalBS: 800,
        rate: 40,
        paidTotal: 40000,
        paidCurrency: 'VES',
      );
      expect(p.paidUSD, 1000);
    });

    test('normalizado moderno manda (paidTotalUSD presente)', () {
      final p = Purchase(
        id: 'p3',
        date: DateTime(2026, 12, 20),
        items: const [],
        totalUSD: 20,
        totalBS: 800,
        rate: 40,
        paidTotal: 30,
        paidTotalUSD: 30,
        paidCurrency: 'USD',
      );
      expect(p.paidUSD, 30);
    });
  });

  testWidgets(
    'v62 · GF-A4: dos líneas homónimas con precio distinto → 2 registros',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _storeV62();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      // El carrito solo fusiona renglones con precio IGUAL: mismo nombre,
      // precios distintos conviven — antes la segunda observación moría.
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café',
          quantity: 1,
          price: 100,
          currency: 'VES',
        ),
      );
      store.addToCart(
        const CartItem(
          id: 'c2',
          name: 'Café',
          quantity: 2,
          price: 120,
          currency: 'VES',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<CheckoutModalState>(
        find.byType(CheckoutModal),
      );
      await state.confirmAndClose();
      await tester.pumpAndSettle();

      final cafe = store.products.where((p) => p.name == 'Café').toList();
      expect(cafe.length, 1, reason: 'un solo producto para ambos renglones');
      expect(
        cafe.first.records.length,
        2,
        reason: 'la segunda observación entra como récord, no se descarta',
      );
      final precios = cafe.first.records.map((r) => r.price).toList()..sort();
      expect(precios[0], closeTo(2.5, 0.001)); // 100 / 40
      expect(precios[1], closeTo(3.0, 0.001)); // 120 / 40
      expect(store.cart, isEmpty);
    },
  );

  testWidgets(
    'v62 · GF-A1: divisa de cálculo sin tasa → aviso honesto, cero cifras falsas',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      // Tablero VACÍO: la divisa de cálculo (VES por defecto) no tiene tasa.
      final store = _storeV62();
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café',
          quantity: 1,
          price: 100,
          currency: 'USD',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Vuelto: aviso honesto en vez de «Vuelto: 0,00» verde.
      expect(find.textContaining('el vuelto no se calcula'), findsOneWidget);
      expect(find.textContaining('Vuelto:'), findsNothing);
      expect(find.textContaining('Total a cubrir:'), findsNothing);
      // Reparto: respira en USD (patrón v54 de Cashea), nunca «0,00 Bs».
      expect(find.textContaining('reparto en USD'), findsOneWidget);
      expect(find.textContaining('Cada quien:'), findsOneWidget);
      // Ni el héroe ni el hint del pago muestran «VES 0,00» decorativo.
      expect(find.textContaining('VES 0,00'), findsNothing);
      expect(find.textContaining('VES sin tasa'), findsOneWidget);
    },
  );

  testWidgets(
    'v62 · GF-A1 borde: VES viva con ítem COP caído → el vuelto NO acusa a VES',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _storeV62();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      // La divisa de cálculo (VES) está VIVA; el ítem está en COP caído —
      // el total en Bs queda 0 por los ítems, no por la divisa de cálculo.
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café colombiano',
          quantity: 1,
          price: 5000,
          currency: 'COP',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // La causa falsa ya no existe: el vuelto sigue operativo y la causa
      // real la dice el aviso de ítems (patrón v56, como el héroe).
      expect(find.textContaining('Sin tasa viva para VES'), findsNothing);
      expect(find.textContaining('Total a cubrir:'), findsOneWidget);
      expect(find.textContaining('Sin tasa viva para COP'), findsOneWidget);
      // El «VES 0,00» del héroe y del hint es VERDAD aquí (nada convierte
      // a Bs) y el aviso de ítems explica la causa — no es el 0,00
      // decorativo del fix.
      expect(find.textContaining('VES 0,00'), findsWidgets);
    },
  );

  // E3 (Sprint 2 · Informe 2): un pago SOLO en divisa sin tasa viva
  // muestra el aviso honesto «Sin tasa» SIN fabricar «Vuelto: −total» en
  // rojo (Informe 1 §5.4).
  testWidgets(
    'E3: pago solo en divisa sin tasa → «Sin tasa», sin «Faltan/Vuelto»',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final store = _storeV62();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      // Carrito en VES (divisa de cálculo viva): total 400 Bs = 10 USD.
      store.addToCart(
        const CartItem(
          id: 'e3',
          name: 'Café',
          quantity: 1,
          price: 400,
          currency: 'VES',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Entrega 10 EUR — sin tasa viva de EUR en el tablero: fila missing.
      await tester.enterText(
        find.descendant(
          of: find.bySemanticsLabel('Monto entregado'),
          matching: find.byType(EditableText),
        ),
        '10',
      );
      await tester.pump();
      // El 2º selector del modal es el de la FILA de la calculadora de
      // vuelto (el 1º es el «Monto pagado» del atajo).
      await tester.tap(find.byType(CurrencySelect).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Euro'));
      await tester.pumpAndSettle();

      // El aviso honesto de la fila no convertible sigue A LA VISTA…
      expect(find.textContaining('Sin tasa viva para EUR'), findsOneWidget);
      // …pero NADA de «Vuelto: −total» / «Faltan»: sin filas convertibles
      // no hay calculadora — no se fabrica un saldo falso.
      expect(find.textContaining('Vuelto:'), findsNothing);
      expect(find.textContaining('Faltan:'), findsNothing);
    },
  );

  // ── Migrado de v63_test.dart (ronda v63 · Fase 4) ──
  group('v63 · GF-A5 · usdDerivedRate muere con su pata', () {
    test('copyWith(clearUsdDerivedRate: true) limpia de verdad', () {
      final base = RateEntry(rate: 44.20, updatedAt: DateTime(2026, 12, 21));
      final conDerivada = base.copyWith(usdDerivedRate: 1.1);
      expect(conDerivada.usdDerivedRate, 1.1);
      expect(
        conDerivada.copyWith(clearUsdDerivedRate: true).usdDerivedRate,
        isNull,
      );
      // El null explícito SIN bandera conserva (compatibilidad intacta).
      expect(conDerivada.copyWith(usdDerivedRate: null).usdDerivedRate, 1.1);
    });

    test('mergeRegionBlocks: eur sin su pata viva → derivada limpia', () {
      // Ciclo previo: eur-cop derivó de cop-trm viva (4000/44 ≈ 90.9).
      final prev = RateBoard(
        sources: {
          'eur-cop': RateEntry(
            rate: 44.00,
            updatedAt: DateTime(2026, 12, 20),
            usdDerivedRate: 4000 / 44,
          ),
        },
        providers: const ['datos.gov.co'],
        degraded: const [],
        lastUpdate: DateTime(2026, 12, 20),
        fetchedAt: DateTime(2026, 12, 20),
      );
      // Este ciclo: la pata cop-trm NO existe (ni viva ni en prev) — la
      // derivada del ciclo anterior no puede sobrevivir a su pareja muerta.
      final blocks = <RegionBlock>[
        (
          <String, RateEntry>{
            'eur-cop': RateEntry(
              rate: 44.50,
              updatedAt: DateTime(2026, 12, 21),
            ),
          },
          <String>['cop-trm: HTTP 500 (y sin previo que sobreviva)'],
          <String>['datos.gov.co'],
        ),
      ];
      final result = mergeRegionBlocks(blocks, prev);
      final eur = result.board.sources['eur-cop']!;
      expect(eur.rate, 44.50);
      expect(
        eur.usdDerivedRate,
        isNull,
        reason: 'sin pata viva la derivada se limpia (antes se arrastraba)',
      );
    });

    test('mergeRegionBlocks: pata viva → derivada se recalcula (Regla 1)', () {
      final prev = RateBoard(
        sources: const {},
        providers: const [],
        degraded: const [],
        lastUpdate: DateTime(2026, 12, 20),
        fetchedAt: DateTime(2026, 12, 20),
      );
      final blocks = <RegionBlock>[
        (
          <String, RateEntry>{
            'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 12, 21)),
            'eur-cop': RateEntry(
              rate: 44.50,
              updatedAt: DateTime(2026, 12, 21),
            ),
          },
          const <String>[],
          const <String>['datos.gov.co'],
        ),
      ];
      final result = mergeRegionBlocks(blocks, prev);
      expect(
        result.board.sources['eur-cop']!.usdDerivedRate,
        closeTo(4000 / 44.50, 1e-9),
      );
    });
  });

  // ── Migrado de v65_test.dart (ronda v65 · Fase 4) ──
  group('v65 · GF-A6 · el cartTotals vivo es el motor exacto', () {
    test('delega en analytics: mismos totales y mapeo de divisas', () {
      final store = AppStore.withData(
        const AppData(settings: Settings(onboarded: true)),
      );
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 22)),
          },
        ),
      );
      final ctx = store.contextOf(module: RateModule.calculator);
      final cart = [
        CartItem(
          id: 'i1',
          name: 'Café',
          quantity: 2,
          price: 12.5,
          currency: 'VES',
        ),
        CartItem(
          id: 'i2',
          name: 'Pan',
          quantity: 1,
          price: 1.10,
          currency: 'USD',
        ),
        // Sin tasa (COP sin sembrar): no suma al USD, sí a su divisa.
        CartItem(
          id: 'i3',
          name: 'Arepa',
          quantity: 3,
          price: 2500,
          currency: 'COP',
        ),
      ];
      final live = cartTotals(cart, ctx);
      final exact = an.cartTotals(cart, (c) => ctx.unitsPerUSD(c) ?? 0);
      expect(live.usd, exact.totalUSD); // 2×12.5/40 + 1×1.10 = 1.725
      expect(live.units, exact.units);
      expect(live.byCurrency.length, exact.byCurrency.length);
      expect(live.byCurrency[Currency.ves], exact.byCurrency['VES']);
      expect(live.byCurrency[Currency.usd], exact.byCurrency['USD']);
      expect(live.byCurrency[Currency.cop], exact.byCurrency['COP']);
    });
  });

  // ── Migrado de v66_test.dart (ronda v66 · Fase 4) ──
  TestWidgetsFlutterBinding.ensureInitialized();

  // ───────────── 1 · El motor Decimal jamás lanza (unidad) ─────────────
  group('v66 · motor Decimal inmune a no-finitos', () {
    test('cartTotals: precio inf/NaN degrada a línea 0, no lanza', () {
      final cart = [
        const CartItem(
          id: 'a',
          name: 'Inf',
          quantity: 1,
          price: double.infinity,
          currency: 'VES',
        ),
        const CartItem(
          id: 'b',
          name: 'NaN',
          quantity: 2,
          price: double.nan,
          currency: 'VES',
        ),
        const CartItem(
          id: 'c',
          name: 'Sana',
          quantity: 1,
          price: 40,
          currency: 'VES',
        ),
      ];
      final tot = an.cartTotals(cart, (_) => 40);
      // La línea sana sigue sumando; las corruptas aportan 0 y NO tumban
      // el build («no carga» era esto).
      expect(tot.totalUSD, closeTo(1, 1e-9));
      expect(tot.byCurrency['VES'], closeTo(40, 1e-9));
      expect(tot.units, 4);
    });

    test('cartTotals: tasa no finita (derivada q/0) → sin medir, no lanza', () {
      final cart = [
        const CartItem(
          id: 'a',
          name: 'Item',
          quantity: 1,
          price: 100,
          currency: 'VES',
        ),
      ];
      final tot = an.cartTotals(cart, (_) => double.infinity);
      // La tasa infinita no mide en USD (mismo bacheo que <= 0): el total
      // queda en 0 y la divisa sigue contando.
      expect(tot.totalUSD, 0);
      expect(tot.byCurrency['VES'], 100);
    });

    test('computeChange: tasa/montos no finitos → sin medir, no lanza', () {
      final r = an.computeChange(
        totalBS: double.nan,
        paidUSD: double.infinity,
        paidBS: 100,
        rate: double.infinity,
      );
      expect(r.diff, 0);
      expect(r.change, 0);
    });
  });

  // ───────────── 2 · El tablero no fabrica derivadas infinitas ────────
  group('v66 · board: la pata muerta no deriva', () {
    test('fuente EUR muerta (rate 0) + par vivo → derivada LIMPIA', () {
      // La EUR muerta viene del CICLO PREVIO persistido (stale_snapshot):
      // la verificación en vivo la rechaza, pero la semilla del paso 3 la
      // resucita — y con ella llegaba la división q / 0 a la derivación.
      final prev = RateBoard(
        sources: {
          'eur-ves-oficial': RateEntry(
            rate: 0,
            updatedAt: DateTime(2026, 12, 22),
          ),
        },
      );
      final blocks = <RegionBlock>[
        (
          {'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 23))},
          <String>[],
          <String>['dolarapi.com'],
        ),
      ];
      final result = mergeRegionBlocks(blocks, prev);
      final eur = result.board.sources['eur-ves-oficial'];
      // Antes: q / 0 → usdDerivedRate infinita (venía VIVA al motor
      // Decimal). Ahora: pata muerta → derivada limpia.
      expect(eur, isNotNull);
      expect(eur!.usdDerivedRate, isNull);
    });
  });

  // ───────────── 3 · Guardián GUI: la Lista CARGA igual ───────────────
  // Fuentes reales (patrón de la suite: medidas de teléfono, no Ahem).
  Future<void> una(String family, List<Future<ByteData>> assets) async {
    final loader = FontLoader(family);
    for (final a in assets) {
      loader.addFont(a);
    }
    await loader.load();
  }

  final root = rootBundle;
  await una('Inter', [
    root.load('assets/fonts/Inter-Regular.ttf'),
    root.load('assets/fonts/Inter-Medium.ttf'),
    root.load('assets/fonts/Inter-SemiBold.ttf'),
    root.load('assets/fonts/Inter-Bold.ttf'),
  ]);
  await una('SpaceGrotesk', [
    root.load('assets/fonts/SpaceGrotesk-Medium.ttf'),
    root.load('assets/fonts/SpaceGrotesk-Bold.ttf'),
  ]);
  await una('JetBrainsMono', [root.load('assets/fonts/JetBrainsMono.ttf')]);

  Widget host(AppStore store, ThemeController theme, SharedPreferences prefs) {
    final router = buildRouter(store: store);
    return ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        themeControllerProvider.overrideWith(
          (ref) => theme,
          disposeNotifier: false,
        ),
        ratesPollerProvider.overrideWith(
          (ref) =>
              RatesPoller(store, NotificationsService(), AlertEngine(prefs)),
          disposeNotifier: false,
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        routerConfig: router,
      ),
    );
  }

  for (final caso in [
    ('precio-inf', double.infinity),
    ('precio-nan', double.nan),
  ]) {
    testWidgets('Lista CARGA con price=${caso.$1} (antes: pantalla muerta)', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(780, 1688)
        ..devicePixelRatio = 2.0
        ..padding = FakeViewPadding(top: 118, bottom: 68);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({'valorave.tour-done': true});
      final prefs = await SharedPreferences.getInstance();
      final store = AppStore.withData(
        AppData(
          settings: const Settings(onboarded: true, country: 'VE'),
          cart: [
            CartItem(
              id: 'x1',
              name: 'Ítem del dueño',
              quantity: 1,
              price: caso.$2,
              currency: 'USD',
            ),
          ],
        ),
      );
      final theme = ThemeController();
      await tester.pumpWidget(host(store, theme, prefs));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      final listaTab = find.descendant(
        of: find.byKey(kNavBarKey),
        matching: find.text('Lista'),
      );
      await tester.tap(listaTab);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // La pantalla vive: sin excepción y el héroe de la captura carga.
      expect(
        tester.takeException(),
        isNull,
        reason: 'price=${caso.$1} mató el build de la Lista (regresión v66)',
      );
      expect(
        find.text('Producto'),
        findsWidgets,
        reason: 'La Lista no cargó con price=${caso.$1}',
      );
    });
  }

  testWidgets('Lista CARGA con tasa viva no finita (antes: pantalla muerta)', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2.0
      ..padding = FakeViewPadding(top: 118, bottom: 68);
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'valorave.tour-done': true});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore.withData(
      AppData(
        settings: const Settings(onboarded: true, country: 'VE'),
        // Tasa VES no finita (la derivada q/0 que el tablero fabricaba).
        board: RateBoard(
          sources: {
            'ves-bcv': RateEntry(
              rate: double.infinity,
              updatedAt: DateTime(2026, 12, 23),
            ),
          },
        ),
        cart: const [
          CartItem(
            id: 'x1',
            name: 'Ítem del dueño',
            quantity: 1,
            price: 2,
            currency: 'VES',
          ),
        ],
      ),
    );
    final theme = ThemeController();
    await tester.pumpWidget(host(store, theme, prefs));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final listaTab = find.descendant(
      of: find.byKey(kNavBarKey),
      matching: find.text('Lista'),
    );
    await tester.tap(listaTab);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      tester.takeException(),
      isNull,
      reason: 'tasa inf mató el build de la Lista (regresión v66)',
    );
    expect(
      find.text('Producto'),
      findsWidgets,
      reason: 'La Lista no cargó con la tasa infinita viva',
    );
  });

  // ── C3 (Fase 4): el vuelto calcula con Decimal — centavos exactos ──────
  group('C3 · calculadora de vuelto con Decimal (centavos exactos)', () {
    testWidgets(
      'pagos 0,1 + 0,7 USD contra total 0,8 USD (tasa manual 3,3): vuelto EXACTO 0,00',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        // Divisa de cálculo VES (default) con tasa MANUAL 3,3 — la tasa
        // del usuario manda sobre el tablero (regla §6).
        final store = _storeV62();
        store.setRateSource(Currency.ves, 'ves-manual');
        store.setManualRate('ves-manual', 3.3);
        // Total 2,64 Bs = 0,8 USD exacto (0,8 × 3,3).
        store.addToCart(
          const CartItem(
            id: 'c3a',
            name: 'Café',
            quantity: 1,
            price: 2.64,
            currency: 'VES',
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appStoreProvider.overrideWith(
                (ref) => store,
                disposeNotifier: false,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const Scaffold(
                body: SingleChildScrollView(child: CheckoutModal()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Se entregan 0,1 + 0,7 USD (0,8 USD = 2,64 Bs EXACTO con Decimal).
        // En double: (0,1 + 0,7) × 3,3 = 2,6399999999999997 contra el
        // total 2,64 → el vuelto quedaba en −4,44e-16 y la UI pintaba
        // «Faltan: −0,00» (signo absurdo sobre cero).
        final monto = find.descendant(
          of: find.bySemanticsLabel('Monto entregado'),
          matching: find.byType(EditableText),
        );
        // La fila 0 de la calculadora nace en VES: se pasa a USD (el
        // 2º selector del modal es el de la fila de la calculadora).
        await tester.scrollUntilVisible(
          find.text('Pagar en otra divisa'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byType(CurrencySelect).at(1));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dólar').last);
        await tester.pumpAndSettle();
        await tester.enterText(monto, '0,1');
        await tester.pump();
        await tester.tap(find.text('Pagar en otra divisa'));
        await tester.pumpAndSettle();
        // La fila nueva nace en USD (default de _addRow): 0,7 USD.
        await tester.enterText(monto.at(1), '0,7');
        await tester.pumpAndSettle();

        // Decimal: entregado 2,64 Bs exacto → Vuelto: 0,00 (sin «−0,00»).
        expect(find.text('Vuelto: 0,00 Bs'), findsOneWidget);
        expect(find.textContaining('Faltan:'), findsNothing);
      },
    );

    test('computeChange Decimal: 0,1 + 0,7 USD contra 2,64 Bs (tasa 3,3) → diff 0', () {
      final r = an.computeChange(
        totalBS: 2.64,
        paidUSD: 0.8,
        paidBS: 0,
        rate: 3.3,
      );
      expect(r.diff, 0, reason: 'Decimal: 0,8 × 3,3 = 2,64 exacto');
      expect(r.change, 0);
      // El contrapunto double: (0,1 + 0,7) × 3,3 NO es 2,64.
      expect((0.1 + 0.7) * 3.3, isNot(2.64));
    });
  });

  // ── E2 (Fase 4 · Informe 1 §5.4, Informe 2 E2): el LIBRO de precios ──
  // se siembra con la MISMA configuración de tasa por donde se entre —
  // el checkout nuevo usaba calculator mientras «Vincular» (store) y la
  // ficha usaban finance. Fuente única: RateModule.finance.
  group('E2 · el libro de precios siembra con RateModule.finance', () {
    testWidgets(
      'calculator ≠ finance → el asiento del checkout siembra la de finance',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});

        // Calculator con el Promedio (42), finance con el Dólar BCV (40):
        // configuraciones distintas por diseño — el ASIENTO y el libro
        // del checkout deben medir con finance (fuente única del libro).
        final store = AppStore.withData(const AppData());
        store.setRateBoard(
          RateBoard(
            sources: {
              'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
              'ves-avg': RateEntry(rate: 42, updatedAt: DateTime(2026, 12, 20)),
            },
          ),
        );
        store.setModuleRateSource(
          RateModule.calculator,
          Currency.ves,
          'ves-avg',
        );
        store.setModuleRateSource(RateModule.finance, Currency.ves, 'ves-bcv');
        store.addToCart(
          const CartItem(
            id: 'e2',
            name: 'Café',
            quantity: 1,
            price: 40,
            currency: 'VES',
          ),
        );
        final prefs = await SharedPreferences.getInstance();
        final poller = RatesPoller(
          store,
          NotificationsService(),
          AlertEngine(prefs),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appStoreProvider.overrideWith(
                (ref) => store,
                disposeNotifier: false,
              ),
              themeControllerProvider.overrideWith(
                (ref) => ThemeController(),
                disposeNotifier: false,
              ),
              ratesPollerProvider.overrideWith(
                (ref) => poller,
                disposeNotifier: false,
              ),
              alertsProvider.overrideWith((ref) => AlertEngine(prefs)),
              notificationsProvider.overrideWith(
                (ref) => NotificationsService(),
              ),
              sharedPreferencesProvider.overrideWithValue(prefs),
              roomControllerProvider.overrideWith(
                (ref) => RoomController(store),
                disposeNotifier: false,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: ElevatedButton(
                      onPressed: () => showCheckoutSheet(context),
                      child: const Text('abrir'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('abrir'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar compra'));
        await tester.pumpAndSettle();

        // El asiento de la compra: tasa y fuente de FINANCE (40 · BCV),
        // no las de calculator (42 · Promedio) que usaba antes.
        expect(store.purchases.length, 1);
        expect(store.purchases.first.rate, 40);
        expect(store.purchases.first.rateSourceId, 'ves-bcv');
        poller.dispose();
      },
    );
  });

  // ── Migrado de v67_test.dart (ronda v67 · Fase 4) ──
  TestWidgetsFlutterBinding.ensureInitialized();

  // ─── GF-A1 · el doble toque en «Guardar compra» NO duplica la compra ──────
  testWidgets(
    'v67 · GF-A1: confirmAndClose dos veces en la ventana del guard → 1 compra',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _storeV67();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café',
          quantity: 1,
          price: 100,
          currency: 'VES',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<CheckoutModalState>(
        find.byType(CheckoutModal),
      );
      // Doble toque: la segunda llamada entra MIENTRAS la primera está
      // pendiente (el botón sigue en pantalla durante el await del cierre
      // de sala). Antes del guard ambas pasadas corrían _save() con el
      // snapshot _cart aún lleno: 2 compras + productos duplicados.
      final primera = state.confirmAndClose();
      await state.confirmAndClose();
      await tester.pumpAndSettle();
      await primera;

      expect(store.purchases.length, 1, reason: 'UNA sola compra');
      expect(
        store.products.where((p) => p.name == 'Café').length,
        1,
        reason: 'UN solo producto en el libro',
      );
      expect(store.cart, isEmpty);
    },
  );

  // ─── GF-A2 · editar récord: el crudo NO pisa el USD normalizado ───────────
  Future<void> pumpFicha(
    WidgetTester tester,
    AppStore store,
    String productId,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProductSheet(productId: productId),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'v67 · GF-A2: récord VES 100 editado a «150» → priceUSD 3,75 (150/40)',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _storeV67();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      store.addProduct(
        Product(
          id: 'p1',
          name: 'Café',
          category: ProductCategory.alimentos,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026, 12, 20),
          records: const [],
        ),
        PriceRecord(
          id: 'r1',
          price: 2.5, // 100 VES / 40 — USD normalizado
          originalPrice: 100,
          currency: 'VES',
          quantity: 1,
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026, 12, 20),
        ),
      );
      await pumpFicha(tester, store, 'p1');

      // Abrir el diálogo de edición desde la fila del récord (el «pagó»
      // del héroe de la cifra vigente también contiene la palabra — la
      // fila del libro es la última; asegurar visibilidad en la ficha
      // larga antes del toque).
      final fila = find.textContaining('pagó').last;
      await tester.ensureVisible(fila);
      await tester.pumpAndSettle();
      await tester.tap(fila);
      await tester.pumpAndSettle();
      // Diálogo de edición abierto.
      expect(find.text('Editar registro'), findsOneWidget);
      // Los TextField de la FICHA están antes en el árbol — apuntar al del
      // diálogo (precio es el primero dentro del AlertDialog).
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
        '150',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      final r = store.products.first.records.first;
      expect(
        r.price,
        closeTo(3.75, 0.001),
        reason: 'price sigue siendo USD normalizado (150 / 40)',
      );
      expect(
        r.originalPrice,
        150,
        reason: 'el crudo tal cual se pagó queda en originalPrice',
      );
    },
  );

  testWidgets(
    'v67 · GF-A2: récord USD editado conserva la identidad (crudo = USD)',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _storeV67();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      store.addProduct(
        Product(
          id: 'p2',
          name: 'Cereal',
          category: ProductCategory.alimentos,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026, 12, 20),
          records: const [],
        ),
        PriceRecord(
          id: 'r1',
          price: 5,
          originalPrice: 5,
          currency: 'USD',
          quantity: 1,
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026, 12, 20),
        ),
      );
      await pumpFicha(tester, store, 'p2');

      final filaUsd = find.textContaining('20-dic-2026 · Sin tienda').last;
      await tester.ensureVisible(filaUsd);
      await tester.pumpAndSettle();
      await tester.tap(filaUsd);
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
        '7',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      final r = store.products.first.records.first;
      expect(r.price, 7, reason: 'USD es identidad: crudo = normalizado');
      expect(r.originalPrice, 7);
    },
  );

  // ── Migrado de v68_test.dart (ronda v68 · Fase 4) ──
  testWidgets(
    'v68 · GF-A1: VeDisposeOwner dispone al desmonte de la ruta, no en el pop',
    (tester) async {
      var disposed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(
                  onPressed: () => showDialog<void>(
                    context: ctx,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('propietario'),
                      content: VeDisposeOwner(
                        onDispose: () => disposed = true,
                        child: const TextField(),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx),
                          child: const Text('cerrar'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(disposed, isFalse, reason: 'el diálogo sigue montado');

      await tester.tap(find.text('cerrar'));
      // El future resuelve en el pop; la animación de salida aún corre y el
      // TextField sigue vivo. Aquí es donde el molde viejo disponía (bug).
      await tester.pump();
      expect(
        disposed,
        isFalse,
        reason: 'el controller sigue vivo durante la animación de salida',
      );

      await tester.pumpAndSettle();
      expect(
        disposed,
        isTrue,
        reason: 'el dispose corre cuando la ruta se desmonta de verdad',
      );
    },
  );

  testWidgets(
    'v68 · GF-A4: récord bajo meta (5) editado a 15 rearma metSince',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _storeV68();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      store.addProduct(
        Product(
          id: 'p1',
          name: 'Café',
          category: ProductCategory.alimentos,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026, 12, 20),
          records: const [],
        ),
        PriceRecord(
          id: 'r1',
          price: 5,
          originalPrice: 5,
          currency: 'USD',
          quantity: 1,
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026, 12, 20),
        ),
      );
      // Estado previo: meta fijada sobre precios existentes y el «bajo
      // meta» activo (setTarget limpia — el estampado va después).
      store.setTarget('p1', 10);
      store.setMetSince('p1', DateTime(2026, 12, 20));
      expect(store.products.first.metSince, isNotNull);

      await pumpFichaV68(tester, store, 'p1');

      // Editar el récord vigente hacia ARRIBA de la meta (diálogo real).
      final fila = find.textContaining('20-dic-2026 · Sin tienda').last;
      await tester.ensureVisible(fila);
      await tester.pumpAndSettle();
      await tester.tap(fila);
      await tester.pumpAndSettle();
      expect(find.text('Editar registro'), findsOneWidget);
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
        '15',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      final p = store.products.first;
      expect(p.records.first.price, 15, reason: 'la edición se aplicó');
      expect(
        p.metSince,
        isNull,
        reason:
            'metSince rearmado: el vigente volvió a subir por encima '
            'de la meta (checkProductTargets tras updateRecord)',
      );
    },
  );

  testWidgets(
    'v68 · GF-B13: RateHealthBanner anuncia su mensaje con liveRegion',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RateHealthBanner(stale: true))),
      );
      final node = tester.getSemantics(
        find.text('Las tasas no se actualizan desde hace más de 15 min'),
      );
      expect(
        node.flagsCollection.isLiveRegion,
        isTrue,
        reason: 'el banner entra y cambia EN VIVO (WCAG 4.1.3)',
      );
    },
  );

  testWidgets('v68 · GF-B12: «Ingresa un precio mayor que 0» es liveRegion', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = _storeV68();
    store.addProduct(
      Product(
        id: 'p2',
        name: 'Cereal',
        category: ProductCategory.alimentos,
        presentation: Presentation.unit,
        size: 1,
        createdAt: DateTime(2026, 12, 20),
        records: const [],
      ),
      null,
    );
    await pumpFichaV68(tester, store, 'p2');

    final btn = find.widgetWithText(VeBtn, 'Registrar precio');
    await tester.ensureVisible(btn);
    await tester.pumpAndSettle();
    await tester.tap(btn);
    await tester.pumpAndSettle();

    final node = tester.getSemantics(
      find.text('Ingresa un precio mayor que 0'),
    );
    expect(
      node.flagsCollection.isLiveRegion,
      isTrue,
      reason: 'el error entra dinámicamente y TalkBack lo oye',
    );
  });
}

// ── Helpers de la ronda v62 (migrados de v62_test.dart) ──
AppStore _storeV62() =>
    AppStore.withData(AppData(settings: const Settings(onboarded: true)));

// ── Helpers de la ronda v68 (migrados de v68_test.dart) ──
AppStore _storeV68() =>
    AppStore.withData(AppData(settings: const Settings(onboarded: true)));

Future<void> pumpFichaV68(
  WidgetTester tester,
  AppStore store,
  String productId,
) async {
  // v68 (GF-A4): la reevaluación de metas tras editar/borrar lee
  // alertsProvider → sharedPreferencesProvider (en la app real lo carga
  // main() antes del primer frame). El test inyecta la instancia mock.
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        sharedPreferencesProvider.overrideWith((ref) => prefs),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductSheet(productId: productId),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

// ── Helpers de la ronda v67 (migrados de v67_test.dart) ──
AppStore _storeV67() =>
    AppStore.withData(AppData(settings: const Settings(onboarded: true)));
