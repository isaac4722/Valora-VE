// ─── v60 · Orden del dueño: selectores de tasas, precisión y ajustes de UI ──
// Tests de la red de seguridad de la ronda v60:
// · CRITERIOS DEL SELECTOR: sin promedios forzados cuando existe tasa
//   directa de API; el Promedio Referencial se excluye del cruce COP↔VES
//   (Colombia no promedia) mientras el BCV-USDT sigue VÁLIDO para
//   Venezuela como fuente de VES.
// · DISEÑO DEL SELECTOR: el activo muestra solo nombre + fecha (sin
//   valores de cálculo); el menú, solo bandera + nombre; «Seguir usando
//   la global» vive DENTRO del selector.
// · PRECISIÓN Y REDONDEO: redondeo = parte entera, coma y dos decimales;
//   precisión = parte entera, coma y TODOS los decimales posibles.
// · MODAL DE EDICIÓN: Quitar y Guardar cambios miden lo mismo.
// · CUENTAS DE COBRO: el estado vacío se centra y guía con pasos.
// · GALERÍA → LISTA: «Ir a la lista de compras» navega directo (go).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/fmt.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/features/lista/item_editor.dart';
import 'package:valorave/features/more/cuentas_screen.dart';
import 'package:valorave/features/products/products_screen.dart';
import 'package:valorave/features/shell/main_shell.dart' show tabEfectiva;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/state/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/widgets/app_router.dart' show buildRouter;
import 'package:valorave/features/rates/rate_sheet.dart';
import 'package:valorave/widgets/ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
          'mxn-banxico': RateEntry(
            rate: 20,
            updatedAt: DateTime(2026, 12, 15),
          ),
        },
      ),
    );
    return s;
  }

  group('v60 · Criterios del selector de tasas', () {
    test('marketAverages: Venezuela sí, Colombia no (contexto por mercado)', () {
      expect(marketAverages(Currency.ves), isTrue);
      expect(marketAverages(Currency.cop), isFalse);
    });

    test('COP↔VES: Oficial + Mercado, SIN Promedio Referencial', () {
      final ctx = storeConTablero().contextOf(module: RateModule.converter);
      final opts = ctx.referentialOptions(Currency.cop, Currency.ves);
      expect(opts, hasLength(2));
      expect(
        opts.map((o) => o.label).toSet(),
        {'Oficial Referencial', 'Mercado Referencial'},
      );
      // La exclusión no es rígida por par: la pata COP es la que no
      // promedia (TRM+Mercado no se promedia en Colombia).
      expect(
        opts.where((o) => o.label == 'Promedio Referencial'),
        isEmpty,
      );
    });

    test('sin promedios forzados cuando existe tasa directa de API', () {
      final ctx = storeConTablero().contextOf(module: RateModule.converter);
      // USD→VES (Dólar BCV) y USD→COP (TRM) tienen arista directa viva:
      // el cruce referencial no arma NADA encima de la tasa directa.
      expect(ctx.referentialOptions(Currency.usd, Currency.ves), isEmpty);
      expect(ctx.referentialOptions(Currency.usd, Currency.cop), isEmpty);
      // VES↔COP no tiene arista directa: los tipos referenciales viven.
      expect(ctx.referentialOptions(Currency.ves, Currency.cop), isNotEmpty);
    });

    test('el Promedio BCV-USDT sigue VÁLIDO para Venezuela (fuente de VES)', () {
      final store = storeConTablero();
      store.setRateSource(Currency.ves, 'ves-avg');
      final ctx = store.contextOf(module: RateModule.converter);
      // USD→VES con Promedio activo: (40 + 44)/2 = 42 — el promedio del
      // usuario alimenta el par como fuente elegible de VES.
      final plan = ctx.plan(Currency.usd, Currency.ves);
      expect(plan, isNotNull);
      expect(plan!.rate, closeTo(42, 1e-9));
      expect(ctx.rate('ves-avg'), closeTo(42, 1e-9));
    });
  });

  group('v60 · Regla de precisión y redondeo', () {
    test('redondeo: parte entera, coma y DOS decimales', () {
      expect(fmtNum(919.8227, decimals: 2), '919,82');
      expect(fmtNum(1234.5, decimals: 2), '1.234,50');
      expect(fmtRatePrecise(919.8227, 2), '919,82');
    });

    test('precisión: parte entera, coma y TODOS los decimales posibles', () {
      // Sin techo de 6: la expansión real del double, completa.
      expect(fmtNumFull(1 / 3), '0,3333333333333333');
      expect(fmtNumFull(2 / 3), '0,6666666666666666');
      expect(fmtNumFull(922.5637), '922,5637');
      expect(fmtNumFull(40), '40');
      expect(fmtNumFull(1234567.5), '1.234.567,5');
      expect(fmtNumFull(-43.2563), '−43,2563');
      // «Completo» (6) del conversor y de Ajustes hereda la regla.
      expect(fmtRatePrecise(919.8227, 6), '919,8227');
      expect(fmtMoneyPrecise(1 / 3, Currency.ves, 6), '0,3333333333333333');
      // Números fuera del rango plano: techo honesto de 6 (sin inventar).
      expect(fmtNumFull(1e21), isNotNull);
    });

    test('realDecimals mide más allá de 6 cuando los hay', () {
      expect(realDecimals(40), 0);
      expect(realDecimals(922.5637), 4);
      expect(realDecimals(1 / 3), greaterThan(6));
    });
  });

  group('v60 · Selector del Conversor: activo, menú y opción global', () {
    testWidgets('el selector activo: nombre + fecha, sin valores de cálculo', (
      tester,
    ) async {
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
      // El nombre de la fuente activa…
      expect(find.text('Dólar BCV'), findsOneWidget);
      // …y SOLO la fecha de actualización debajo (v60) — la línea
      // «1 USD = 40,00 VES» se retiró del selector.
      expect(find.textContaining('hace'), findsOneWidget);
      expect(
        find.textContaining('1 USD =', findRichText: true),
        findsNothing,
      );
      // El botón externo «Seguir global» ya no existe: la opción vive
      // dentro del selector (se prueba abajo con la hoja abierta).
      expect(find.text('Seguir global'), findsNothing);
    });

    testWidgets('la opción «seguir usando la global» vive DENTRO del menú', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConTablero();
      store.setConverterPair('usd', 'ves');
      // Override del conversor: el Promedio (una de las fuentes del par
      // USD→VES) en lugar del Dólar BCV global.
      store.setModuleRateSource(RateModule.converter, Currency.ves, 'ves-avg');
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
      // El selector activo muestra la fuente del override.
      expect(find.text('Promedio').first, findsOneWidget);
      // Se abre el menú del selector.
      await tester.tap(find.text('Promedio').first);
      await tester.pumpAndSettle();
      expect(find.text('Fuentes de USD → VES'), findsOneWidget);
      // La fila de la opción global vive DENTRO de la hoja…
      expect(find.text('Seguir usando la global'), findsOneWidget);
      // …y el menú muestra SOLO nombre + bandera: sin valores ni líneas
      // secundarias en las filas.
      expect(find.text('Dólar BCV'), findsWidgets);
      expect(find.text('40,0000'), findsNothing);
      expect(
        find.text('USD → VES · Oficial · Banco Central de Venezuela'),
        findsNothing,
      );
      // Elegir «seguir usando la global» retira el override del módulo.
      await tester.tap(find.text('Seguir usando la global'));
      await tester.pumpAndSettle();
      expect(
        store.data.settings.rateSourcesByModule.containsKey(
          moduleRateKey('converter', 'VES'),
        ),
        isFalse,
      );
      expect(
        store.sourceFor(Currency.ves, module: RateModule.converter),
        'ves-bcv',
      );
    });

    testWidgets('RateTile plain: solo bandera + nombre (menú)', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: ListView(
                children: <Widget>[
                  RateTile(
                    sourceId: 'ves-bcv',
                    rate: 40.25,
                    selected: false,
                    onTap: _noop,
                  ),
                  RateTile(
                    sourceId: 'ves-bcv',
                    rate: 40.25,
                    selected: false,
                    plain: true,
                    onTap: _noop,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      // Ambas filas nombran la fuente con su bandera…
      expect(find.text('Dólar BCV'), findsNWidgets(2));
      expect(find.byType(Flag), findsNWidgets(2));
      // …pero SOLO la fila completa (Tasas) muestra cifra y detalle: la
      // del menú (plain) quedó en el nombre pelado.
      expect(find.text('40,2500'), findsOneWidget);
      expect(find.textContaining('USD → VES'), findsOneWidget);
    });
  });

  group('v60 · Modal de edición: botones uniformes', () {
    testWidgets('Quitar y Guardar cambios miden lo mismo', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
      final item = CartItem(
        id: 'x',
        name: 'Café',
        quantity: 1,
        price: 3.5,
        currency: 'USD',
      );
      var abierta = false;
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
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      abierta = true;
                      showItemEditorSheet(
                        context,
                        store: store,
                        initial: item,
                        removable: true,
                      );
                    },
                    child: const Text('abrir editor'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir editor'));
      await tester.pumpAndSettle();
      expect(abierta, isTrue);
      expect(find.text('Quitar'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);
      // Proporciones uniformes: misma altura y mismo ancho (mitad y mitad).
      final quitar = tester.getRect(
        find.ancestor(
          of: find.text('Quitar'),
          matching: find.byType(VeBtn),
        ),
      );
      final guardar = tester.getRect(
        find.ancestor(
          of: find.text('Guardar cambios'),
          matching: find.byType(VeBtn),
        ),
      );
      expect(quitar.height, closeTo(guardar.height, 0.5));
      expect(quitar.width, closeTo(guardar.width, 2));
      expect(tester.takeException(), isNull);
    });
  });

  group('v60 · Cuentas de cobro: estado vacío centrado y con guía', () {
    testWidgets('sin cuentas: mensaje centrado + pasos + acción', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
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
            home: const Scaffold(body: CuentasScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // El estado enriquecido: título, guía jerárquica y acción directa.
      expect(find.text('Aún no tienes cuentas'), findsOneWidget);
      expect(find.text('ASÍ FUNCIONA'), findsOneWidget);
      expect(find.text('Elige el tipo de cobro'), findsOneWidget);
      expect(find.text('Cobra desde el Conversor'), findsOneWidget);
      expect(find.text('Agregar cuenta'), findsOneWidget);
      // Centrado HORIZONTAL: el medallón vive en el eje de la pantalla.
      final medallon = tester.getRect(find.byIcon(LucideIcons.landmark).first);
      expect(medallon.center.dx, closeTo(195, 6));
      // Centrado VERTICAL: el bloque respira en el medio del cuerpo, no
      // pegado a la cabecera.
      expect(medallon.center.dy, greaterThan(180));
      expect(tester.takeException(), isNull);
    });
  });

  group('v60 · Galería de Tickets → Lista de compras', () {
    testWidgets('«Ir a la lista de compras» navega directo (go, no blank)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = AppStore.withData(const AppData());
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
          },
        ),
      );
      final poller = RatesPoller(
        store,
        NotificationsService(),
        AlertEngine(prefs),
      );
      final router = buildRouter(store: store);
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
            sharedPreferencesProvider.overrideWithValue(prefs),
            ratesPollerProvider.overrideWith(
              (ref) => poller,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      // Sin compras: la galería ofrece ir a la lista principal.
      router.go('/tickets');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Ir a la lista de compras'), findsOneWidget);
      // v60: navegación DIRECTA y funcional — la pantalla principal de la
      // lista carga (nada de pantalla en blanco).
      await tester.tap(find.text('Ir a la lista de compras'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Lista de compras'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('v60 · Jerarquía del módulo «Más»', () {
    test('tabEfectiva: las rutas del hub caen a la pestaña Más (v56)', () {
      // Guardián del resalto de «Más» con las pantallas del hub abiertas.
      expect(tabEfectiva(4), 3);
      expect(tabEfectiva(5), 3);
      expect(tabEfectiva(6), 3);
    });

    testWidgets('v69: headers sin camino — solo el título grande al tope', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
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
            home: const ProductsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // v69 (orden del dueño · «títulos o headers del mismo tamaño y lugar
      // originalmente»): el camino MÁS ▸ del v60 se RETIRA — el eyebrow
      // desplazaba el título ~19 px respecto de Lista/Conversor y los
      // headers saltaban al cambiar de pestaña. Queda el título de 30 px,
      // UNA sola vez, al ras del tope (VeModuleHeader fuera del kit).
      expect(find.text('MÁS'), findsNothing);
      expect(find.text('Productos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

void _noop() {}
