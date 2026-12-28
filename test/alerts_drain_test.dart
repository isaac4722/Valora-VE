/// ─── TESTS · drain() del AlertEngine (fix TASK-32 · notificaciones en
/// 2º plano) ──────────────────────────────────────────────────────────────────
/// El worker de workmanager debe ESPERAR los show() en vuelo antes de
/// retornar; antes los futuros quedaban huérfanos y el engine moría sin
/// notificar (el aviso solo salía al abrir la app). drain() cubre ese hueco.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/providers/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/core/theme.dart' show AppTheme;
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/features/shell/notifs_center.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AlertEngine.drain · worker en 2º plano (TASK-32)', () {
    test(
      'reminderCheck encola el show y drain() lo espera (persist 1:1)',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final engine = AlertEngine(prefs);
        engine.setReminderEnabled(true);
        engine.setReminderHour(9);

        final persist = <(NotifKind, String, String)>[];
        // Plugin ausente en el host de pruebas: show() se protege adentro y
        // completa — exactamente el caso del isolate de 2º plano sin canal.
        engine.reminderCheck(
          NotificationsService(),
          now: DateTime(2026, 9, 24, 9, 15),
          persist: (k, t, b) => persist.add((k, t, b)),
        );
        expect(persist, hasLength(1), reason: 'el claim del día pasó (1ª vez)');
        expect(persist.first.$1, NotifKind.reminder);

        // El drain DEBE completar sin colgar (antes: futuro huérfano).
        await engine.drain();
      },
    );

    test(
      'drain() es idempotente y con cola vacía completa al instante',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final engine = AlertEngine(await SharedPreferences.getInstance());
        await engine.drain();
        await engine.drain();
        expect(engine.drain(), completes);
      },
    );

    test('claim por día: el mismo día no duplica avisos tras drain', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final engine = AlertEngine(prefs);
      engine.setReminderEnabled(true);
      engine.setReminderHour(9);

      final persist = <(NotifKind, String, String)>[];
      final notifs = NotificationsService();
      engine.reminderCheck(
        notifs,
        now: DateTime(2026, 9, 24, 9, 5),
        persist: (k, t, b) => persist.add((k, t, b)),
      );
      await engine.drain();
      engine.reminderCheck(
        notifs,
        now: DateTime(2026, 9, 24, 9, 55),
        persist: (k, t, b) => persist.add((k, t, b)),
      );
      await engine.drain();
      expect(persist, hasLength(1), reason: 'claim por día deduplica');
    });
  });

  // ── Migrado de v47_test.dart (ronda v47 · Fase 4) ──
  group('flushAll drena LAS 3 cajas (v47 COD-2/C-16 · v55 sin outbox)', () {
    test(
      'el drenaje final sobrevive al kill: data y notifs en disco',
      () async {
        final tmp = await Directory.systemTemp.createTemp('v47_flush_v55');
        final store = AppStore();
        await store.hydrate(testDir: tmp.path);
        store.addToCart(
          const CartItem(
            id: 'x',
            name: 'Café',
            quantity: 1,
            price: 2,
            currency: 'USD',
          ),
        );
        store.pushNotification(
          kind: NotifKind.info,
          title: 'Sala',
          body: 'prueba de drenaje',
        );
        await store.flushAll();

        await Hive.close(); // aísla cajas entre aperturas
        final store2 = AppStore();
        await store2.hydrate(testDir: tmp.path);
        expect(
          store2.cart.length,
          1,
          reason: 'COD-2: el carrito sobrevive al kill (drenaje final)',
        );
        expect(store2.notifs.length, 1);

        await Hive.close();
        await tmp.delete(recursive: true);
      },
    );
  });

  // ── Migrado de v50_test.dart (ronda v50 · Fase 4) ──
  group('v50 · alertas sin Paralelo', () {
    late AlertEngine alerts;
    late AppStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      alerts = AlertEngine(prefs);
      store = AppStore.withData(
        AppData(settings: const Settings(spikeAlerts: false)),
      );
    });

    test('la brecha vive con el Dólar BCV y la referencia USDT', () {
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
            'usdt-ves': RateEntry(rate: 50, updatedAt: DateTime(2026, 12, 15)),
          },
        ),
      );
      expect(store.contextOf().gapPct(), closeTo(25, 0.001));
      // Con el umbral en 20 % dispara el aviso de brecha nuevo — grabado
      // por el callback persist (la app lo escribe al centro interno).
      alerts.setThreshold('gap', 20);
      final shown = <(String, String)>[];
      alerts.evaluate(
        store: store,
        changed: const [],
        notifs: NotificationsService(),
        persist: (kind, title, body) => shown.add((title, body)),
      );
      expect(shown, isNotEmpty);
      expect(shown.first.$1, contains('Brecha Dólar BCV ↔ USDT'));
      expect(shown.first.$1, isNot(contains('Paralelo')));
    });
  });

  // ── Migrado de v51_test.dart (ronda v51 · Fase 4) ──
  group('GF-A4 · parseSpikeWatch: purgada completa → default', () {
    test('solo ids retirados (respaldo pre-v50) cae a ves-bcv', () {
      final s = Settings.fromJson({
        'spikeWatch': ['ves-parallel'],
      });
      expect(s.spikeWatch, ['ves-bcv']);
    });

    test('lista vacía y nula caen al default', () {
      expect(parseSpikeWatch(const []), ['ves-bcv']);
      expect(parseSpikeWatch(null), ['ves-bcv']);
    });

    test('lista viva se conserva tal cual', () {
      final s = Settings.fromJson({
        'spikeWatch': ['ves-bcv', 'usdt-ves'],
      });
      expect(s.spikeWatch, ['ves-bcv', 'usdt-ves']);
    });
  });

  // ── Migrado de v56_test.dart (ronda v56 · Fase 4) ──
  group('v56 · Lista honesta (héroe y avisos de tasas faltantes)', () {
    testWidgets(
      'GF-A2: divisa de cálculo muerta con carrito → «sin tasa», no «0,00»',
      (tester) async {
        final store = _storeConV56(
          fuentes: {
            'ves-bcv': RateEntry(rate: 36.5, updatedAt: DateTime.now()),
          },
          cart: [
            const CartItem(
              id: 'c1',
              name: 'Café colombiano',
              quantity: 1,
              price: 8000,
              currency: 'COP',
            ),
          ],
          settings: const Settings(onboarded: true, calcCurrency: 'COP'),
        );
        await _pumpListaV56(tester, store);
        expect(find.text('sin tasa'), findsOneWidget);
        // Las filas del carrito y sus avisos viven bajo el pliegue del
        // ListView perezoso: se baja a ellos antes de exigir el aviso.
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        expect(
          find.textContaining(
            'Sin tasa viva para COP: 1 ítem no suma al total.',
          ),
          findsOneWidget,
        );
      },
    );
    testWidgets(
      'GF-A2b: cálculo vivo con ítem sin tasa → el héroe suma y el aviso cuenta',
      (tester) async {
        final store = _storeConV56(
          fuentes: {
            'ves-bcv': RateEntry(rate: 36.5, updatedAt: DateTime.now()),
          },
          cart: [
            const CartItem(
              id: 'c1',
              name: 'Café colombiano',
              quantity: 1,
              price: 8000,
              currency: 'COP',
            ),
            const CartItem(
              id: 'c2',
              name: 'Arroz',
              quantity: 2,
              price: 2,
              currency: 'USD',
            ),
          ],
        );
        await _pumpListaV56(tester, store);
        // El cálculo está vivo (VES con tasa): el héroe NO dice «sin tasa».
        expect(find.text('sin tasa'), findsNothing);
        // Pero el ítem COP sin tasa SE AVISA con su conteo (antes el total
        // lo omitía en silencio en la Lista) — bajo el pliegue del ListView.
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        expect(
          find.textContaining(
            'Sin tasa viva para COP: 1 ítem no suma al total.',
          ),
          findsOneWidget,
        );
      },
    );
    testWidgets(
      'regresión v56: carrito vacío → héroe «0,00» honesto y SIN aviso falso',
      (tester) async {
        final store = _storeConV56(
          fuentes: {
            'ves-bcv': RateEntry(rate: 36.5, updatedAt: DateTime.now()),
          },
          settings: const Settings(onboarded: true, calcCurrency: 'COP'),
        );
        await _pumpListaV56(tester, store);
        // Sin carrito no hay «sin tasa» en el héroe: el cero ES honesto.
        expect(find.text('sin tasa'), findsNothing);
        // Y ningún aviso de ítems sin tasa (el bloque vive en la rama con
        // carrito — el v54 ya lo tenía así y se conserva).
        expect(find.textContaining('Sin tasa viva'), findsNothing);
      },
    );
  });

  // ── Migrado de v57_test.dart (ronda v57 · Fase 4) ──
  group('v57 · GF-A11 addRecord con UNA notificación', () {
    late Directory tmp;
    late AppStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('valorave_v57');
      store = AppStore();
      await store.hydrate(testDir: tmp.path);
    });

    tearDown(() async {
      await Hive.close();
      await tmp.delete(recursive: true);
    });

    test('alta con tienda nueva notifica 1 vez y agrega la tienda', () {
      final p = store.addProduct(
        Product(
          id: '',
          name: 'Café',
          category: ProductCategory.alimentos,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
        null,
      );

      int n = 0;
      store.addListener(() => n++);
      store.addRecord(
        p.id,
        PriceRecord(
          id: '',
          price: 5.0,
          originalPrice: 200,
          currency: 'VES',
          quantity: 1,
          store: 'Bodega Nueva',
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026),
        ),
      );

      expect(n, 1, reason: 'un solo notify: sin estado intermedio sin récord');
      expect(store.data.stores, contains('Bodega Nueva'));
      expect(store.data.products.first.records, hasLength(1));
      expect(store.data.products.first.records.first.store, 'Bodega Nueva');
    });

    test(
      'la misma tienda no se duplica (criterio addStore case-insensitive)',
      () {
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
        PriceRecord rec(String tienda) => PriceRecord(
          id: '',
          price: 6.0,
          originalPrice: 240,
          currency: 'VES',
          quantity: 1,
          store: tienda,
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026),
        );
        store.addRecord(p.id, rec('Bodega'));
        store.addRecord(p.id, rec('bodega'));
        expect(
          store.data.stores.where((s) => s.toLowerCase() == 'bodega'),
          hasLength(1),
        );
      },
    );
  });

  // ── Migrado de v65_test.dart (ronda v65 · Fase 4) ──
  group('v65 · GF-A1 · récord en 0 jamás es «bajo meta»', () {
    AppStore storeWithTarget() => AppStore.withData(
      AppData(
        settings: const Settings(onboarded: true),
        products: [
          Product(
            id: 'p1',
            name: 'Café',
            category: ProductCategory.otros,
            presentation: Presentation.unit,
            size: 1,
            createdAt: DateTime(2026, 12, 1),
            records: const [],
            targetPrice: 5,
          ),
        ],
      ),
    );

    test('addRecord con precio 0 no estampa metSince (antes mentía)', () {
      final store = storeWithTarget();
      store.addRecord(
        'p1',
        PriceRecord(
          id: '',
          price: 0,
          originalPrice: 0,
          currency: 'USD',
          quantity: 1,
          rate: 1,
          sourceId: 'prueba',
          date: DateTime(2026, 12, 22),
        ),
      );
      final p = store.products.first;
      expect(p.records.length, 1);
      // 0 < 5×(1−ε) era «bajo meta» decorativo — ahora no lo es (§1.2).
      expect(p.metSince, isNull);
    });

    test('control positivo: precio real bajo meta SÍ estampa metSince', () {
      final store = storeWithTarget();
      store.addRecord(
        'p1',
        PriceRecord(
          id: '',
          price: 3,
          originalPrice: 3,
          currency: 'USD',
          quantity: 1,
          rate: 1,
          sourceId: 'prueba',
          date: DateTime(2026, 12, 22),
        ),
      );
      expect(store.products.first.metSince, isNotNull);
    });
  });

  // ── Migrado de v72_test.dart (ronda v72 · Fase 4) ──
  group('v72 · GF-B26: leído/no leído viaja en el nombre accesible', () {
    testWidgets('fila sin leer dice «Sin leer · título»; leída, solo título', (
      tester,
    ) async {
      final sem = tester.ensureSemantics();
      final store = _storeV72();
      store.pushNotification(
        kind: NotifKind.spike,
        title: 'La tasa subió',
        body: 'El BCV publicó 250 Bs por USD.',
      );
      store.pushNotification(
        kind: NotifKind.info,
        title: 'Bienvenida',
        body: 'Tu libreta está lista.',
      );
      // pushNotification inserta al FRENTE: la más nueva (Bienvenida) queda
      // primera — esa se marca LEÍDA, «La tasa subió» queda pendiente.
      store.markRead(store.notifs.first.id);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: NotificationCenterBody()),
          ),
        ),
      );
      await tester.pump();
      // El nodo Semantics de la fila se FUSIONA con el texto de la fila —
      // el match del nombre se hace con RegExps ancladas.
      expect(
        find.bySemanticsLabel(RegExp('^Sin leer · La tasa subió')),
        findsOneWidget,
        reason: 'el estado pendiente se anuncia en el NOMBRE',
      );
      expect(
        find.bySemanticsLabel(RegExp('^Bienvenida')),
        findsOneWidget,
        reason: 'la fila leída NO lleva el prefijo',
      );
      expect(
        find.bySemanticsLabel(RegExp('Sin leer · Bienvenida')),
        findsNothing,
      );
      sem.dispose();
    });
  });
}

// ── Helpers de la ronda v56 (migrados de v56_test.dart) ──
AppStore _storeConV56({
  required Map<String, RateEntry> fuentes,
  List<CartItem> cart = const [],
  Settings settings = const Settings(onboarded: true),
}) {
  final ahora = DateTime.now();
  return AppStore.withData(
    AppData(
      board: RateBoard(
        sources: fuentes,
        providers: const ['ve.dolarapi.com'],
        lastUpdate: ahora,
        fetchedAt: ahora,
      ),
      cart: cart,
      settings: settings,
    ),
  );
}

Future<void> _pumpListaV56(WidgetTester tester, AppStore store) async {
  SharedPreferences.setMockInitialValues({'valorave.tour-done': true});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        themeControllerProvider.overrideWith(
          (ref) => ThemeController(),
          disposeNotifier: false,
        ),
        ratesPollerProvider.overrideWith(
          (ref) =>
              RatesPoller(store, NotificationsService(), AlertEngine(prefs)),
          disposeNotifier: false,
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        roomControllerProvider.overrideWith(
          (ref) => RoomController(store),
          disposeNotifier: false,
        ),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const ListaScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

// ── Helpers de la ronda v72 (migrados de v72_test.dart) ──
AppStore _storeV72() => AppStore.withData(const AppData());
