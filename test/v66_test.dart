/// ─── v66 · «el módulo de Lista no carga» — el motor Decimal jamás lanza ──
///
/// Orden del dueño (23/12/2026): el módulo de Lista murió en el dispositivo
/// tras la ronda v65. Reproducido con causa raíz:
///
/// El v65 (GF-A6) hizo que el héroe de la Lista normalice el carrito con
/// el motor Decimal EXACTO (core/analytics.dart) — `Decimal.parse(…)` lanza
/// FormatException con un double NO FINITO. Un precio (dato viejo de
/// Hive/relay) o una tasa (derivada `q / 0` del tablero vivo) en inf/NaN
/// mataba el build ENTERO de la pantalla → «no carga». Los tests de CI no
/// lo vieron: corren con carritos sanos y tableros finitos.
///
/// El parche es GENERAL (la filosofía de la app: «nunca lanza», como
/// parseLocaleNum / CurrencyX.from / fmtNum):
///  · core/analytics.dart — `_decOf`: no finito → 0; tasa no finita →
///    sin medir en USD (mismo bacheo que u <= 0). computeChange idéntico.
///  · data/board.dart — la derivada usdDerivedRate solo nace con las DOS
///    patas vivas y finitas (antes `q / e.rate` con la fuente EUR muerta
///    fabricaba un infinito que llegaba vivo al motor).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle, FontLoader, ByteData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/analytics.dart' as an;
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/board.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/state/app_state.dart';
import 'package:valorave/widgets/app_router.dart' show buildRouter, kNavBarKey;
import 'package:valorave/providers/providers.dart';

Future<void> main() async {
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
          {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 23)),
          },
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
}
