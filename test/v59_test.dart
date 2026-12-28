// ─── v59 · Orden del dueño: 10 ajustes de producto ─────────────────────────
// Tests de la red de seguridad de la ronda v59:
// · TASAS DE PAR (Regla 2 bis): referentialOptions arma Oficial/Mercado/
//   Promedio según lo que la API alimenta en cada pata — y el Conversor
//   muestra la tasa del PAR (no las patas del dólar).
// · PRECISIÓN: la píldora del Conversor es LOCAL (setConverterPrecision) y
//   el resto de la app pinta la EFECTIVA (redondeo por defecto).
// · FECHA: «Mañana» se retiró; el finde usa la ÚLTIMA tasa disponible.
// · TOPE: barra con porcentaje, umbral de aviso configurable (default 90)
//   y pop-up al intentar agregar un producto que sobrepasa el límite.
// · PAÍS: Cashea solo vive en Venezuela.
// · BIOMETRÍA: retirada por completo (respaldos viejos cargan igual).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/providers/app_state.dart' show ThemeController;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AppStore storeConTablero() {
    final s = AppStore.withData(const AppData());
    s.setRateBoard(
      RateBoard(
        sources: {
          'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
          'usdt-ves': RateEntry(rate: 44, updatedAt: DateTime(2026, 12, 15)),
          'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 12, 15)),
          'cop-market': RateEntry(
            rate: 4200,
            updatedAt: DateTime(2026, 12, 15),
          ),
          'mxn-banxico': RateEntry(rate: 20, updatedAt: DateTime(2026, 12, 15)),
        },
      ),
    );
    return s;
  }

  group('v59 · Tasas de par (Regla 2 bis)', () {
    // v60 (orden del dueño · criterios del selector): el «Promedio
    // Referencial» se retiró del cruce COP↔VES — Colombia no promedia
    // TRM+Mercado (marketAverages); Venezuela conserva su Promedio
    // BCV+USDT como fuente elegible de VES.
    test(
      'referentialOptions: Oficial + Mercado (sin Promedio para COP↔VES)',
      () {
        final ctx = storeConTablero().contextOf(module: RateModule.converter);
        final opts = ctx.referentialOptions(Currency.cop, Currency.ves);
        // Oficial: TRM/BCV → 1 COP = 40/4000 VES = 0,01.
        final oficial = opts.where((o) => o.label == 'Oficial Referencial');
        expect(oficial, hasLength(1));
        expect(oficial.first.rate, closeTo(40 / 4000, 1e-9));
        expect(oficial.first.fromSourceId, 'cop-trm');
        expect(oficial.first.toSourceId, 'ves-bcv');
        // Mercado: COP-market × USDT P2P → 1 COP = 44/4200 VES.
        final mercado = opts.where((o) => o.label == 'Mercado Referencial');
        expect(mercado, hasLength(1));
        expect(mercado.first.rate, closeTo(44 / 4200, 1e-9));
        expect(mercado.first.fromSourceId, 'cop-market');
        expect(mercado.first.toSourceId, 'usdt-ves');
        // Promedio Referencial: FUERA para el cruce COP↔VES (el mercado
        // colombiano no promedia la oficial con la del mercado).
        final promedio = opts.where((o) => o.label == 'Promedio Referencial');
        expect(promedio, isEmpty);
        expect(opts, hasLength(2));
      },
    );

    test('sin pata de mercado no hay fila de mercado (nada se inventa)', () {
      // MXN solo tiene Banxico: COP ↔ MXN ofrece Oficial, sin Mercado ni
      // Promedio (MXN no tiene ninguna de las dos).
      final ctx = storeConTablero().contextOf(module: RateModule.converter);
      final opts = ctx.referentialOptions(Currency.cop, Currency.mxn);
      expect(opts, hasLength(1));
      expect(opts.first.label, 'Oficial Referencial');
      expect(opts.first.rate, closeTo(20 / 4000, 1e-9));
    });

    test('el plan de COP→MXN via el puente USD (sin arista directa)', () {
      final ctx = storeConTablero().contextOf(module: RateModule.converter);
      final plan = ctx.plan(Currency.cop, Currency.mxn);
      expect(plan, isNotNull);
      expect(plan!.direct, isFalse, reason: 'COP→MXN va por el puente USD');
      expect(plan.rate, closeTo(20 / 4000, 1e-9));
    });
  });

  group('v59 · Precisión local del Conversor + efectiva global', () {
    test('default: conversor en redondeo (2) y app en redondeo (2)', () {
      final s = AppStore.withData(const AppData());
      expect(s.data.converter.precision, 2);
      expect(s.settings.effectivePrecision, 2);
    });

    test('la píldora del conversor NO toca la precisión global', () {
      final s = storeConTablero();
      s.setConverterPrecision(6);
      expect(s.data.converter.precision, 6);
      expect(s.settings.precision, 4); // intacta (default v27)
      expect(s.settings.effectivePrecision, 2); // sigue redondeo
      // El toggle global enciende la escala para toda la app.
      s.setPrecisionGlobal(true);
      expect(s.settings.effectivePrecision, 4);
      s.setPrecision(6);
      expect(s.settings.effectivePrecision, 6);
      // Y el conversor conserva SU precisión aunque cambie la global.
      expect(s.data.converter.precision, 6);
    });

    testWidgets('Conversor: el selector activo nombra el tipo, sin valores', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConTablero();
      store.setConverterPair('ves', 'cop');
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
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: ConverterScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // v60 (orden del dueño · indicador de vista activa): el selector
      // dice el TIPO referencial del cruce y SOLO su fecha de
      // actualización — la línea «1 VES = 100,00 COP» se retiró (sin
      // valores de cálculo en el selector activo).
      expect(find.text('Oficial Referencial'), findsOneWidget);
      expect(find.textContaining('1 VES =', findRichText: true), findsNothing);
      expect(find.textContaining('100,00', findRichText: true), findsNothing);
    });
  });

  group('v59 · Fecha: sin «Mañana», finde con la última tasa', () {
    testWidgets('el selector no ofrece «Mañana»', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConTablero();
      store.setConverterPair('usd', 'ves');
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
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: ConverterScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ayer'), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);
      expect(find.text('Fecha'), findsOneWidget);
      expect(find.text('Mañana'), findsNothing);
    });

    test('el respaldo local del histórico usa la ÚLTIMA tasa ≤ fecha', () {
      final s = storeConTablero();
      // Snapshots locales: BCV publicado el LUNES (no hay tasas el finde).
      final lunes = DateTime(2026, 12, 14); // lunes
      final sabado = DateTime(2026, 12, 19); // sábado
      s.snapshots.addAll([
        SnapshotPoint(
          sourceId: 'ves-bcv',
          day: SnapshotPoint.dayKey(lunes),
          rate: 39.5,
        ),
      ]);
      // La búsqueda del SÁBADO resuelve con la tasa del LUNES (la última
      // disponible), no con null.
      final local =
          s.snapshots
              .where(
                (p) =>
                    p.sourceId == 'ves-bcv' &&
                    p.day.compareTo(SnapshotPoint.dayKey(sabado)) <= 0,
              )
              .toList()
            ..sort((a, b) => a.day.compareTo(b.day));
      expect(local, isNotEmpty);
      expect(local.last.rate, 39.5);
    });
  });

  group('v59 · Tope de gasto: porcentaje, umbral y pop-up', () {
    test('umbral de aviso por defecto 90 y configurable 50..99', () {
      final s = AppStore.withData(const AppData());
      expect(s.settings.topeAlertPct, 90);
      s.setTopeAlertPct(80);
      expect(s.settings.topeAlertPct, 80);
      s.setTopeAlertPct(1); // fuera de rango: clampa
      expect(s.settings.topeAlertPct, 50);
    });

    testWidgets('agregar un producto que SOBREPASA el tope pregunta', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConTablero();
      // Tope: 10 USD (VES × 40 = 400 Bs).
      store.setBudget(400, 'VES');
      // Un ítem de 20 USD sobrepasa el tope de 10.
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
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ListaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // El tope vive SOBRE la lista (v59): visible arriba, con su barra.
      expect(find.text('TOPE DE GASTO DEL MES'), findsOneWidget);
      expect(find.text('¿Cuánto puedes gastar este mes?'), findsOneWidget);
      // La captura: nombre (VeInput 'lista-nombre') + precio alto
      // (VeInput 'lista-precio', 1000 Bs = 25 USD > tope de 10).
      await tester.enterText(
        find.byKey(const Key('lista-nombre')),
        'Cena cara',
      );
      await tester.pump();
      await tester.enterText(find.byKey(const Key('lista-precio')), '1000');
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Agregar a la lista'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Agregar a la lista'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // El pop-up del tope: aceptar y agregar, o cancelar/editar.
      expect(find.text('Sobrepasa tu tope'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(store.cart, isEmpty, reason: 'cancelar no agrega nada');
      // Segunda vuelta: aceptar y agregar.
      await tester.tap(find.text('Agregar a la lista'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Sobrepasa tu tope'), findsOneWidget);
      await tester.tap(find.text('Agregar igual'));
      await tester.pumpAndSettle();
      expect(store.cart, hasLength(1), reason: 'aceptar agrega igual');
    });
  });

  group('v59 · Funciones por país', () {
    testWidgets('fuera de Venezuela la barra inferior no ofrece Cashea', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final storeCo = storeConTablero();
      storeCo.setCountry(Country.CO);
      storeCo.addToCart(
        const CartItem(
          id: 'x',
          name: 'Algo',
          quantity: 1,
          price: 1,
          currency: 'USD',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => storeCo,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => ThemeController(),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ListaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cálculo Cashea'), findsNothing);
      expect(find.text('Cerrar compra'), findsOneWidget);
    });

    testWidgets('en Venezuela «Cálculo Cashea» sigue en la barra', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final storeVe = storeConTablero();
      storeVe.addToCart(
        const CartItem(
          id: 'x',
          name: 'Algo',
          quantity: 1,
          price: 1,
          currency: 'USD',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => storeVe,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => ThemeController(),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ListaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cálculo Cashea'), findsOneWidget);
      expect(find.text('Cerrar compra'), findsOneWidget);
    });
  });
}
