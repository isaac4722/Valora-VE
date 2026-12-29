/// TASK-35 · p2 — GUI correcta: notch y toggle de tema.
///
/// 1. NOTCH: con insets reales simulados (59 px arriba · 34 abajo, como un
///    iPhone con notch), el contenido del shell nace BAJO la barra de estado
///    — nunca la campana de la cabecera ni las pestañas quedan debajo.
/// 2. TOGGLE DE TEMA (orden del dueño): el botón de arriba vuelve — un toque
///    alterna el brillo EFECTIVO (system incluido) y persiste la elección.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle, FontLoader, ByteData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/widgets/app_router.dart' show buildRouter, kNavBarKey;
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/room/room_transport.dart' hide NearbyHubImpl;
import 'package:valorave/services/alerts.dart' show AlertEngine;
import 'package:valorave/providers/app_state.dart'
    show ThemeController, RatesPoller;
import 'package:valorave/core/currencies.dart';
import 'package:valorave/features/lista/cachea_sheet.dart' show showCacheaSheet;
import 'package:valorave/features/lista/checkout_modal.dart' show CheckoutModal;
import 'package:valorave/features/lista/lista_screen.dart' show ListaScreen;
import 'package:valorave/room/room_transport.dart';
import 'package:valorave/features/products/product_sheet.dart';
import 'package:valorave/features/home/home_screen.dart';
import 'package:valorave/core/fmt.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/widgets/ui.dart';

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Fuentes REALES (no Ahem): Ahem mide cada glifo al ancho del fontSize y
  // fabrica overflows falsos («−10 %» = 60 px en Ahem, ~34 en Inter). Con
  // las fuentes del asset las medidas son las del teléfono de verdad.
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

  Future<(AppStore, ThemeController, SharedPreferences)> prep() async {
    SharedPreferences.setMockInitialValues({
      'valorave.tour-done': true,
    }); // v55: literal
    final prefs = await SharedPreferences.getInstance();
    // Onboarded: el router manda directo a Inicio (no a la bienvenida).
    final store = AppStore.withData(
      const AppData(settings: Settings(onboarded: true)),
    );
    final theme = ThemeController();
    return (store, theme, prefs);
  }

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
        // v20: sin banner DEBUG — ensuciaba los goldens (cinta diagonal
        // roja arriba a la derecha que el VLM marcaba como slop).
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        routerConfig: router,
      ),
    );
  }

  testWidgets('notch: la cabecera nace bajo el inset superior (59 px)', (
    tester,
  ) async {
    final (store, theme, prefs) = await prep();
    // Viewport móvil 390×844 @2x con notch (59 lógicos = 118 físicos)
    // y home indicator (34 lógicos = 68 físicos).
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2.0
      ..padding = FakeViewPadding(top: 118, bottom: 68);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(store, theme, prefs));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // La campana de la cabecera de Inicio (primer contenido del shell)
    // empieza DEBAJO de la barra de estado — nunca bajo el notch.
    final bell = find.byIcon(LucideIcons.bell);
    expect(bell, findsOneWidget);
    expect(
      tester.getTopLeft(bell).dy,
      greaterThanOrEqualTo(59),
      reason: 'la cabecera debe nacer bajo el notch (inset 59)',
    );

    // Y las pestañas móviles: el contenido del tab respeta el inset inferior
    // (la barra pinta hasta el borde, el icono queda sobre el home indicator).
    final tabIcon = find.byIcon(LucideIcons.home);
    expect(tabIcon, findsOneWidget);
    final tabBottom = tester.getBottomLeft(tabIcon).dy;
    expect(tabBottom, lessThan(844 - 34 + 1));
  });

  /// v64 (orden del dueño · espacio en blanco): guardián de la UNIÓN
  /// botones pegadizos ↔ barra de tabs con un inset inferior REAL (34 px,
  /// como el home indicator). La banda en blanco que el dueño marcó nacía
  /// de DOS colas posibles y ambas quedan fijadas aquí:
  ///  1. Sticky bar ↔ hairline de la barra: pegado (≤ 20 px al texto del
  ///     botón — el resto es el padding INTERNO de la píldora, no aire).
  ///     Caza cualquier inset duplicado (SafeArea mínimo, overlay, padding
  ///     de pantalla) — la clase de bug que sospechaba el dueño.
  ///  2. Hairline ↔ iconos de las tabs: ≤ 8 px (solo el respiro del
  ///     padding). Caza la caja inflada que devolvía los ~12 px fantasma
  ///     (minHeight 64 con contenido centrado, el fix v32/v36 original).
  testWidgets(
    'pegado: la barra pegadiza abraza a la barra de tabs (sin banda)',
    (tester) async {
      final (store, theme, prefs) = await prep();
      // Carrito con ítem → la Lista muestra su barra pegadiza de botones.
      store.addToCart(
        const CartItem(
          id: 'g1',
          name: 'Pan',
          quantity: 1,
          price: 1.5,
          currency: 'USD',
        ),
      );
      tester.view
        ..physicalSize = const Size(780, 1688)
        ..devicePixelRatio = 2.0
        ..padding = FakeViewPadding(top: 118, bottom: 68);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(host(store, theme, prefs));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // A la Lista — por el NAVBAR (la tarjeta de Herramientas también dice
      // «Lista»: el descendiente del navbar desambigua, patrón widgets_test).
      // Pumps FIJOS (estilo del archivo): el poller de tasas vive con timers
      // y pumpAndSettle no tiene por qué apaciguarse.
      await tester.tap(
        find.descendant(
          of: find.byKey(kNavBarKey),
          matching: find.text('Lista'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final navTop = tester.getTopLeft(find.byKey(kNavBarKey)).dy;

      // 1 · El botón «Cerrar compra» queda APOYADO sobre el hairline con el
      //     RESPIRO LEVE del v69: el hueco al hairline vive entre 18 y 28 px —
      //     el padding interno de la píldora lg (~16 px) MÁS los 6 px leves de
      //     separación que el dueño pidió tras el pegado absoluto del v64. El
      //     mínimo (≥ 18) caza el re-pegado a 0 (la píldora sola no llega);
      //     el máximo (≤ 28) caza la banda muerta original (inset duplicado,
      //     overlay, padding de pantalla — los ~34 px que el dueño marcó).
      //     v64: el fix vive en el shell (el wrapper del navigationShell
      //     imponía el padding completo de la vista — V64DEBUG medido en CI).
      final btnBottom = tester.getBottomLeft(find.text('Cerrar compra')).dy;
      expect(
        navTop - btnBottom,
        allOf(greaterThanOrEqualTo(18), lessThanOrEqualTo(28)),
        reason:
            'los botones pegadizos abrazan la barra de tabs con UN respiro '
            'leve (6 px) — ni pegados ni con franja de papel muerto',
      );

      // 2 · Los iconos de las tabs nacen pegadas al hairline: ≤ 8 px del
      //     borde superior de la barra (solo el respiro del padding). La caja
      //     inflada (v21-v63: 64 px centrado) devolvía ~19 px de banda.
      final iconTop = tester
          .getTopLeft(
            find.descendant(
              of: find.byKey(kNavBarKey),
              matching: find.byIcon(LucideIcons.home),
            ),
          )
          .dy;
      expect(
        iconTop - navTop,
        lessThanOrEqualTo(8),
        reason: 'sin banda fantasma entre el hairline y los iconos de las tabs',
      );

      // Y la barra pegadiza de la Lista existe de verdad (guardia del propio
      // escenario: si la barra desaparece, las medidas arriba no significan).
      expect(find.byType(BottomActionBar), findsOneWidget);
    },
  );

  testWidgets('toggle de tema: un toque alterna el brillo y persiste', (
    tester,
  ) async {
    final (store, theme, prefs) = await prep();
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(store, theme, prefs));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Brillo efectivo claro (system en un host de test es claro) → luna.
    final moon = find.byIcon(LucideIcons.moon);
    expect(moon, findsOneWidget, reason: 'en claro se ofrece pasar a oscuro');

    await tester.tap(moon);
    await tester.pump();

    expect(theme.mode, ThemeMode.dark, reason: 'un toque fija el opuesto');
    expect(prefs.getString('valorave.themeMode'), 'dark');

    // Ahora el botón ofrece volver a claro (sol).
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(LucideIcons.sun), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('escritorio: el toggle también vive en el sidebar (700+ px)', (
    tester,
  ) async {
    final (store, theme, prefs) = await prep();
    tester.view
      ..physicalSize = const Size(2560, 1600)
      ..devicePixelRatio = 2.0; // 1280×800 lógicos → sidebar visible
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(store, theme, prefs));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Cabecera de Inicio + marca del sidebar: DOS interruptores en escritorio.
    expect(find.byIcon(LucideIcons.moon), findsNWidgets(2));

    // El del sidebar (a la izquierda, x < 224) también alterna.
    final sidebarMoon = find.byIcon(LucideIcons.moon).first;
    expect(tester.getTopLeft(sidebarMoon).dx, lessThan(224));
    await tester.tap(sidebarMoon);
    await tester.pump();
    expect(theme.mode, ThemeMode.dark);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('sheet Ve: TECHO — contenido larguío jamás cruza el notch', (
    tester,
  ) async {
    final (store, theme, prefs) = await prep();
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2.0
      ..padding = FakeViewPadding(top: 118, bottom: 68);
    addTearDown(tester.view.reset);

    // Host mínimo: un botón que abre una hoja Ve con contenido ENORME.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          themeControllerProvider.overrideWith(
            (ref) => theme,
            disposeNotifier: false,
          ),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showVeSheet<void>(
                    context: context,
                    title: 'Hoja de prueba',
                    builder: (_) => Column(
                      children: List.generate(
                        60,
                        (i) => Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text('fila $i'),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // La cabecera de la hoja («Hoja de prueba») nace bajo el notch…
    final header = find.text('Hoja de prueba');
    expect(header, findsOneWidget);
    expect(
      tester.getTopLeft(header).dy,
      greaterThanOrEqualTo(59),
      reason: 'la cabecera de la hoja no puede cruzar el notch',
    );

    // …y el TECHO del 88 % de la altura útil: la hoja completa mide como
    // máximo (844 − 59) × 0.88 ≈ 690 → su borde superior no sube de 844 − 690.
    final firstRow = find.text('fila 0');
    expect(firstRow, findsOneWidget);
    final sheetTop = tester.getTopLeft(header).dy;
    expect(
      sheetTop,
      greaterThanOrEqualTo(844 - (844 - 59) * 0.88 - 1),
      reason: 'el techo del 88 % de la altura útil se respeta',
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('auditoría: TODAS las rutas sin overflow a 390 con notch', (
    tester,
  ) async {
    // Recorre cada pantalla de la app a 390×844 con notch real: cualquier
    // RenderFlex overflow o excepción de layout revienta AQUÍ, no en el
    // teléfono del dueño.
    const routes = <String>[
      '/',
      '/conversor',
      '/lista',
      '/productos',
      '/historial',
      '/ajustes',
      '/tickets',
      '/sala',
      '/legal',
      // v69 (rediseño de Ajustes): Respaldo es módulo propio de «Más» —
      // auditarla también a 390 con notch real.
      '/respaldo',
      // v56: '/analisis' sale de la lista (ruta retirada en v55 — auditarla
      // era pintar la página de error del router, un test verde vacío).
    ];
    for (final path in routes) {
      final (store, theme, prefs) = await prep();
      tester.view
        ..physicalSize = const Size(780, 1688)
        ..devicePixelRatio = 2.0
        ..padding = FakeViewPadding(top: 118, bottom: 68);
      addTearDown(tester.view.reset);

      final router = buildRouter(store: store);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => theme,
              disposeNotifier: false,
            ),
            ratesPollerProvider.overrideWith(
              (ref) => RatesPoller(
                store,
                NotificationsService(),
                AlertEngine(prefs),
              ),
              disposeNotifier: false,
            ),
            // v18.0 · Sala Viva: la Lista y /sala comparten el controlador
            // de aplicación — sin él la auditoría no puede navegar a /lista.
            roomControllerProvider.overrideWith(
              (ref) => RoomController(store),
              disposeNotifier: false,
            ),
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp.router(
            // v20: sin banner DEBUG — ensuciaba los goldens (cinta diagonal
            // roja arriba a la derecha que el VLM marcaba como slop).
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            routerConfig: router,
          ),
        ),
      );
      debugPrint("RUTA-AUDIT: $path");
      router.go(path);
      await tester.pump();
      // Bombeo largo: animaciones de entrada + settle de cada pantalla.
      await tester.pump(const Duration(milliseconds: 600));
      // Cualquier excepción de layout (overflow incluido) se atribuye a la
      // ruta que la causó.
      final exc = tester.takeException();
      expect(exc, isNull, reason: 'la ruta $path no debe lanzar: $exc');
      // Un widget visible cualquiera: la pantalla no quedó en blanco.
      expect(find.byType(Scaffold), findsWidgets);
      // Limpia el árbol antes de la siguiente ruta.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    }
  });

  // ── Migrado de v28_test.dart (ronda v28 · Fase 4) ──
  TestWidgetsFlutterBinding.ensureInitialized();
  final notifs = NotificationsService();
  late SharedPreferences prefs;

  Future<RatesPoller> makePoller(AppStore store) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    return RatesPoller(store, notifs, AlertEngine(prefs));
  }

  Future<void> pumpHome(
    WidgetTester tester,
    AppStore store,
    RatesPoller poller,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: HomeScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
  }

  testWidgets('Inicio v28: equivalencia «1 USD = 40,00 Bs» con nombre único', (
    tester,
  ) async {
    final store = _storeConTableroV28();
    final poller = await makePoller(store);
    await pumpHome(tester, store, poller);

    // v34 (orden del dueño): el nombre va SOLO y COLOREADO por tipo de
    // tasa — verde oficial · rojo mercado · naranja promedio · morado
    // manual. La etiqueta secundaria «· Oficial» ya no existe.
    expect(find.text('Dólar BCV'), findsOneWidget);
    expect(find.text('Dólar BCV · Oficial'), findsNothing);
    // La equivalencia completa: lado base, símbolo igual y cifra en Bs.
    // v59: fuera del conversor manda la precisión EFECTIVA — sin el
    // toggle global de Ajustes, la app pinta REDONDEO (2 decimales).
    expect(find.text('1 USD'), findsOneWidget);
    expect(find.text('='), findsOneWidget);
    expect(
      find.text(fmtRatePrecise(40, store.settings.effectivePrecision)),
      findsOneWidget,
    );
    expect(
      store.settings.effectivePrecision,
      2,
      reason: 'v59: default global = redondeo',
    );
    expect(find.text('Bs'), findsOneWidget);
    // La fila VS existe con el badge del día anterior (39,2 → +2,0 %).
    expect(find.text('VS'), findsOneWidget);
    expect(find.text('+2,0 %'), findsOneWidget);
    // Acciones intactas: «Convertir» vive en el botón Y en el acceso rápido.
    expect(find.text('Convertir'), findsNWidgets(2));
    expect(find.text('Ver tasas'), findsOneWidget);
  });

  testWidgets('Inicio v28: NUNCA gráfica ni paralelo ni brecha', (
    tester,
  ) async {
    final store = _storeConTableroV28();
    final poller = await makePoller(store);
    await pumpHome(tester, store, poller);

    // Sin datos pequeños de paralelo/brecha aunque el tablero los traiga.
    expect(find.text('Paralelo'), findsNothing);
    expect(find.text('Brecha'), findsNothing);
    // La tarjeta del Inicio no dibuja sparkline (el tipo vive en ve/charts).
    expect(find.byType(SizedBox), findsWidgets); // sanity del árbol
    final sparkline = find.byWidgetPredicate(
      (w) => w.runtimeType.toString().contains('VeSparkline'),
    );
    expect(sparkline, findsNothing);
  });

  testWidgets('Inicio v28: VS sin dato del día anterior dice la verdad', (
    tester,
  ) async {
    final store = _storeConTableroV28(conAyer: false);
    final poller = await makePoller(store);
    await pumpHome(tester, store, poller);

    expect(find.text('VS'), findsOneWidget);
    expect(find.text('sin dato del día anterior'), findsOneWidget);
    // Y jamás un «NaN» o un porcentaje inventado.
    expect(find.textContaining('NaN'), findsNothing);
  });

  // ── Migrado de v29_test.dart (ronda v29 · Fase 4) ──
  TestWidgetsFlutterBinding.ensureInitialized();

  // R-29d: fuentes REALES del asset (el fallback fabrica falsos overflows).
  final rootV29 = rootBundle;
  Future<void> unaV29(String family, List<Future<ByteData>> assets) async {
    final loader = FontLoader(family);
    for (final a in assets) {
      loader.addFont(a);
    }
    await loader.load();
  }

  await unaV29('Inter', [
    rootV29.load('assets/fonts/Inter-Regular.ttf'),
    rootV29.load('assets/fonts/Inter-Medium.ttf'),
    rootV29.load('assets/fonts/Inter-SemiBold.ttf'),
    rootV29.load('assets/fonts/Inter-Bold.ttf'),
  ]);
  await unaV29('SpaceGrotesk', [
    rootV29.load('assets/fonts/SpaceGrotesk-Medium.ttf'),
    rootV29.load('assets/fonts/SpaceGrotesk-Bold.ttf'),
  ]);

  group('V-3 · MoneyField: el modo borrado', () {
    testWidgets('borrar un dígito de «1.000» deja «100», jamás «1,00»', (
      tester,
    ) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      // Teclado único: «1» de cortesía + 0, 0, 0 → «1.000».
      for (final k in ['0', '0', '0']) {
        await tester.tap(_teclaV29(k));
        await tester.pump();
      }
      expect(find.text('1.000'), findsOneWidget);
      // ⌫: el texto intermedio «1.00» NO se re-interpreta como 1 coma 00 —
      // la intención de edición se conserva: son 100.
      await tester.tap(_teclaV29('⌫'));
      await tester.pump();
      expect(find.text('100'), findsOneWidget);
      expect(find.text('1,00'), findsNothing);
    });

    testWidgets('R-29c: REPLACE completo («3.5» pegado) NO es borrado', (
      tester,
    ) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: MoneyField(
                controller: ctrl,
                maxDecimals: 6,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      // Escenario del hallazgo: «1.000,5» en el campo y un pegado completo
      // más corto («3.5») — hábito EN: el punto es decimal, es 3,5.
      ctrl.text = '1.000,5';
      await tester.pump();
      expect(ctrl.text, '1.000,5');
      ctrl.text = '3.5';
      await tester.pump();
      expect(ctrl.text, '3,5');
    });

    testWidgets('modo borrado a nivel de campo: «1.000» → «1.00» → «100»', (
      tester,
    ) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: MoneyField(
                controller: ctrl,
                maxDecimals: 6,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      ctrl.text = '1.000';
      await tester.pump();
      expect(ctrl.text, '1.000');
      // Borrado (subsecuencia): los puntos siguen siendo miles.
      ctrl.text = '1.00';
      await tester.pump();
      expect(ctrl.text, '100');
      // Y borrar la coma decimal de «1,5» junta los dígitos (calculadora).
      ctrl.text = '1,5';
      await tester.pump();
      expect(ctrl.text, '1,5');
      ctrl.text = '15';
      await tester.pump();
      expect(ctrl.text, '15');
    });
  });

  group('H-27 · Swap con campos vacíos (la regla del 0)', () {
    testWidgets('vacío entra, vacío sale — sin «0», sin «0,00», sin herencia', (
      tester,
    ) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      // Limpia el campo de origen (⌫ largo) y SWAP con ambos lados vacíos.
      await tester.longPress(_teclaV29('⌫'));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.swap_vert));
      await tester.pumpAndSettle();
      expect(store.data.converter.from, 'VES');
      expect(store.data.converter.to, 'USD');
      // R-29e: la aserción inspecciona los CONTROLADORES de los MoneyField
      // (find.text('0') pilla la tecla «0» del teclado).
      final fields = find.byType(MoneyField);
      final desde = tester.widget<MoneyField>(fields.first).controller!;
      final hasta = tester.widget<MoneyField>(fields.at(1)).controller!;
      expect(desde.text, '');
      expect(hasta.text, '');
      expect(find.text('0,00'), findsNothing);
    });

    testWidgets(
      'con monto: el swap lleva el resultado y el pasivo se rellena solo',
      (tester) async {
        final store = _pumpedStoreV29();
        await _initServicesV29(store);
        await _pumpConverterV29(tester, store);
        // 1 USD = 40 Bs → swap → origen «40,00» Bs (formateo smartDecimals
        // del swap) y pasivo «1» USD con la precisión por defecto del
        // conversor — E4: PRECISO (6) sin ceros de relleno (v59: «1,00»).
        await tester.tap(find.byIcon(Icons.swap_vert));
        await tester.pumpAndSettle();
        expect(store.data.converter.from, 'VES');
        // R-29e: por CONTROLLERS — find.text('1') pilla la tecla «1».
        final fields = find.byType(MoneyField);
        final desde = tester.widget<MoneyField>(fields.first).controller!;
        final hasta = tester.widget<MoneyField>(fields.at(1)).controller!;
        expect(desde.text, '40,00');
        expect(hasta.text, '1');
        // R-29b: el guard no salta la limpieza — el pasivo (USD) muestra SOLO
        // el cálculo nuevo, nunca texto heredado del lado viejo.
        expect(find.text('40.000,00'), findsNothing);
      },
    );
  });

  group('H-22 · Selector de fecha (v59: sin «Mañana»)', () {
    testWidgets('Ayer · Hoy · Fecha con rótulo y píldora de 44', (
      tester,
    ) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      expect(find.text('FECHA DE LA TASA'), findsOneWidget);
      // v59 (orden del dueño): «Mañana» se retiró del selector — quedan
      // Ayer · Hoy · Fecha.
      for (final s in ['Ayer', 'Hoy', 'Fecha']) {
        expect(find.text(s), findsOneWidget);
      }
      expect(find.text('Mañana'), findsNothing);
      // «Hace 7 días» FUERA (cualquier día via «Fecha»).
      expect(find.text('Hace 7 días'), findsNothing);
      // Segmentos de 44 px (H-22) — el control de fecha es el único
      // VeSegmented del Conversor.
      expect(
        find.byWidgetPredicate((w) => w is VeSegmented && w.height == 44),
        findsOneWidget,
      );
      // «Hoy» es la tasa viva del tablero: el pasivo VES muestra 40 Bs —
      // E4: con la precisión por defecto del conversor PRECISO (6, sin
      // ceros de relleno) el texto es «40» (v59/redondeo: «40,00»).
      final fields = find.byType(MoneyField);
      expect(tester.widget<MoneyField>(fields.at(1)).controller!.text, '40');
    });
  });

  group('H-21/H-23 · Título solo y campos gemelos', () {
    testWidgets('título «Conversor» SOLO — la tasa vive en su selector', (
      tester,
    ) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      expect(find.text('Conversor'), findsOneWidget);
      // El subtítulo gris completo del v28 NO existe.
      expect(find.text('Dólar Oficial · 1 USD = 40,0000 VES'), findsNothing);
      expect(find.textContaining('Sin tasa disponible'), findsNothing);
      // v36 (orden del dueño): el selector es UNA línea y SOLO dice la
      // fuente y su frescura — nada de conversión afuera.
      expect(find.textContaining('BCV'), findsOneWidget);
      expect(find.textContaining('BCV · Oficial'), findsNothing);
      expect(find.textContaining('1 USD = 40,0000 VES'), findsNothing);
      expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);
    });

    testWidgets('símbolos en AMBOS campos, jerarquía 17 sobre display 30', (
      tester,
    ) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      // V-1: el campo destino también pinta su símbolo; v36 (F4): el
      // símbolo baja a 17 para que la cifra (30) mande en la jerarquía.
      final usd = tester.widget<Text>(find.text(r'$'));
      final bs = tester.widget<Text>(find.text('Bs'));
      expect(usd.style?.fontSize, 17);
      expect(bs.style?.fontSize, 17);
      expect(usd.style?.fontFamily, 'SpaceGrotesk');
      expect(bs.style?.fontFamily, 'SpaceGrotesk');
    });
  });

  group('v34 · Notas retiradas (orden del dueño)', () {
    testWidgets('la pantalla es solo cálculo — sin campo de notas', (
      tester,
    ) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      // v34: las notas de conversión se retiraron — ni hint ni icono ni
      // campo libre; la pantalla quedó cálculo puro.
      expect(find.text('Nota de esta conversión'), findsNothing);
      expect(find.byIcon(LucideIcons.notebookPen), findsNothing);
      expect(find.text('NOTAS'), findsNothing);
    });
  });

  group('H-25 · Atajos eliminados (NUNCA aparecen)', () {
    testWidgets('sin fichas, sin ajustes rápidos, sin numMode', (tester) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      for (final t in [
        'Limpiar',
        'Fuentes',
        'Tabla',
        'Recientes',
        'Redondear',
        'Decimales',
        '+10 %',
        '−10 %',
        '+100',
        '−100',
        'Hace 7 días',
      ]) {
        expect(find.text(t), findsNothing, reason: t);
      }
      expect(find.byType(VeChip), findsNothing);
      // El teclado es la única vía de entrada.
      expect(find.byType(VeKeypad), findsOneWidget);
    });
  });

  group('H-26 · Precisión uniforme (escala UNA)', () {
    test('fmtNumFull: todos los decimales reales, sin ceros de relleno', () {
      expect(fmtNumFull(40), '40');
      expect(fmtNumFull(40.0), '40');
      expect(fmtNumFull(922.5637), '922,5637');
      expect(fmtNumFull(1234567.5), '1.234.567,5');
      expect(fmtNumFull(0.1), '0,1');
    });

    test('realDecimals: la medida del recorte de la vista', () {
      expect(realDecimals(40), 0);
      expect(realDecimals(43.25), 2);
      expect(realDecimals(43.2563), 4);
    });

    test('fmtMoneyPrecise clamp 2..6 con «Completo» sin relleno', () {
      const ves = Currency.ves;
      expect(fmtMoneyPrecise(43.2563, ves, 2), '43,26');
      expect(fmtMoneyPrecise(43.2563, ves, 3), '43,256');
      expect(fmtMoneyPrecise(43.2563, ves, 4), '43,2563');
      expect(fmtMoneyPrecise(43.2563, ves, 6), '43,2563');
      expect(fmtMoneyPrecise(40, ves, 6), '40');
      // COP conserva 0 por formato local.
      expect(fmtMoneyPrecise(43.2563, Currency.cop, 6), '43');
    });

    test('fmtRatePrecise con «Completo» tampoco rellena', () {
      expect(fmtRatePrecise(40, 4), '40,0000');
      expect(fmtRatePrecise(40, 6), '40');
      expect(fmtRatePrecise(922.5637, 6), '922,5637');
    });
  });

  group('H-44 · Píldora del segmented clavada a su casilla', () {
    testWidgets('VeSegmented: la píldora coincide EXACTO con el segmento', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: VeSegmented<int>(
                  value: 1,
                  onChanged: (_) {},
                  segments: const [
                    VeSegment(value: 0, label: 'Ayer'),
                    VeSegment(value: 1, label: 'Hoy'),
                    VeSegment(value: 2, label: 'Mañana'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final align = tester.widget<AnimatedAlign>(find.byType(AnimatedAlign));
      final pill = tester.getRect(find.byWidget(align.child!));
      final casilla = tester.getRect(
        find
            .ancestor(
              of: find.text('Hoy'),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      expect(pill.left, closeTo(casilla.left, 0.5));
      expect(pill.right, closeTo(casilla.right, 0.5));
      expect(pill.top, closeTo(casilla.top, 0.5));
      expect(pill.bottom, closeTo(casilla.bottom, 0.5));
    });
  });

  group('H-30 · Patrón calculadora sin scroll (390×844)', () {
    testWidgets('el cuerpo cabe: maxScrollExtent 0 y sin overflow', (
      tester,
    ) async {
      final store = _pumpedStoreV29();
      await _initServicesV29(store);
      await _pumpConverterV29(tester, store);
      expect(tester.takeException(), isNull);
      final scrollable = find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      final state = tester.state<ScrollableState>(scrollable);
      expect(
        state.position.maxScrollExtent,
        0,
        reason: 'sin subtítulo, sin atajos y sin fichas el cuerpo no scrollea',
      );
    });
  });

  // ── Migrado de v52_test.dart (ronda v52 · Fase 4) ──
  group('v52 · Lista · jerarquización y rebranding del total', () {
    testWidgets(
      'el CÁLCULO vive ENCIMA del total DENTRO de la misma tarjeta (V1 '
      '«unidos», orden del dueño)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final store = _storeV52();
        store.setRateBoard(
          RateBoard(
            sources: {
              'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime.now()),
            },
          ),
        );
        store.setSetting('calcCurrency', 'VES');
        await tester.pumpWidget(await _listaHarnessV52(store));
        await tester.pumpAndSettle();
        // v55: la zona de cálculo es PLANA — su rótulo propio
        // «CÁLCULO DE LA LISTA» sigue viviendo SOBRE del total.
        final calcY = tester.getTopLeft(find.text('CÁLCULO DE LA LISTA')).dy;
        final totalY = tester.getTopLeft(find.text('TOTAL DE LA COMPRA')).dy;
        expect(
          calcY,
          lessThan(totalY),
          reason: 'el cálculo de lista va SOBRE la tarjeta del total',
        );
        // La fuente de la tasa también vive arriba del total (su nombre
        // visible: «Dólar BCV»).
        final tasaY = tester.getTopLeft(find.text('Dólar BCV')).dy;
        expect(tasaY, lessThan(totalY));
      },
    );

    testWidgets(
      'la tarjeta del total es TAN ancha como el contenedor de captura '
      '(el ReadWindow la metía 28 px)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final store = _storeV52();
        store.setRateBoard(
          RateBoard(
            sources: {
              'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime.now()),
            },
          ),
        );
        store.setSetting('calcCurrency', 'VES');
        await tester.pumpWidget(await _listaHarnessV52(store));
        await tester.pumpAndSettle();
        final hero = tester.getSize(find.byKey(const Key('lista-hero-total')));
        final capture = tester.getSize(find.byKey(const Key('lista-captura')));
        expect(
          hero.width,
          capture.width,
          reason:
              'el dueño: «la tarjeta total no es igual de ancha» — '
              'ahora sí',
        );
      },
    );

    testWidgets('la DENOMINACIÓN viaja con la cifra: «Bs» pegado al número + '
        'referencia USD textual', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final store = _storeV52();
      store.setRateBoard(
        RateBoard(
          sources: {'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime.now())},
        ),
      );
      store.setSetting('calcCurrency', 'VES');
      // Un ítem en USD 6,00 → total VES 240 + referencia USD.
      store.addToCart(
        CartItem(
          id: 'c1',
          name: 'Café',
          quantity: 1,
          price: 6,
          currency: 'USD',
        ),
      );
      await tester.pumpWidget(await _listaHarnessV52(store));
      await tester.pumpAndSettle();
      expect(
        find.text('Bs'),
        findsOneWidget,
        reason: 'el marcador de divisa junto a la cifra',
      );
      expect(
        find.textContaining('USD'),
        findsWidgets,
        reason: 'la referencia en dólares es textual, sin iconitos',
      );
    });
  });

  // ── Migrado de v54_test.dart (ronda v54 · Fase 4) ──
  group('v54 · Lista · la atribución y el checkout honestos', () {
    testWidgets('GF-A1: en sala, marcar atribuye el NOMBRE (no «Yo»)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConRatesV54();
      store.addToCart(
        const CartItem(
          id: 'x',
          name: 'Café',
          quantity: 1,
          price: 2,
          currency: 'USD',
        ),
      );
      final room = RoomController(
        store,
        linkFactory: (_) => _FakeRoomLinkV54('wifi'),
      );
      // En testWidgets el reloj es FALSO: el `Future.delayed(400 ms)` de
      // create() resuelve con pump, no con await directo (se cuelga).
      final creating = room.create(name: 'Isa');
      await tester.pump(const Duration(milliseconds: 450));
      await creating;
      expect(room.connected, isTrue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            roomControllerProvider.overrideWith(
              (ref) => room,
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
      // pumpAndSettle NO sirve aquí: con la sala conectada el punto de
      // pulso del banner y los timers del controlador laten SIEMPRE.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // La fila del carrito vive bajo el pliegue (v59: aún más abajo —
      // el tope de gasto ahora guía DESDE ARRIBA de la lista): se baja
      // hasta ella. Sin «.first» en el finder del scroll: un .first sin
      // coincidencias construidas TRUENA en vez de esperar el scroll.
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byType(VeCheckbox),
        300,
        scrollable: scroll,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(VeCheckbox).first);
      await tester.pump();
      expect(store.cart.first.checked, isTrue);
      expect(
        store.cart.first.checkedBy,
        'Isa',
        reason: 'v54: en sala, «marcó Yo» no dice quién fue',
      );
      unawaited(room.leave());
      room.dispose();
    });

    testWidgets('GF-A2: Cashea respira en USD con la tasa de cálculo muerta', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConRatesV54(); // ves-bcv · usdt-ves — SIN COP
      final ctx = store.contextOf(module: RateModule.calculator);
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
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => showCacheaSheet(
                      context,
                      ref: ref,
                      // La divisa de cálculo es COP y su tasa está muerta:
                      // el total en COP es 0, pero el carrito tiene USD.
                      totalInCalc: 0,
                      calcCur: Currency.cop,
                      totalUsd: 12.5,
                      ctx: ctx,
                    ),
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
      // El bug: con totalInCalc = 0 la hoja decía «Agrega productos a la
      // lista para simular una compra» con el carrito LLENO.
      expect(find.textContaining('Agrega productos'), findsNothing);
      expect(find.textContaining('Total a pagar'), findsOneWidget);
      expect(find.textContaining('12,50'), findsWidgets);
    });

    testWidgets('GF-A3: el ítem sin tasa dice «sin tasa» y se AVISA', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConRatesV54(); // sin tasa COP
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café colombiano',
          quantity: 2,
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
            // El modal vive EN PRODUCCIÓN dentro de un sheet scrolleable —
            // aquí lo baña un SingleChildScrollView para no chocar con la
            // altura fija del body (el overflow real lo gobierna el sheet).
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // El bug: «0,00 USD» decorativo (§1.2) sin ninguna señal.
      expect(find.text('sin tasa'), findsWidgets);
      expect(find.textContaining('Sin tasa viva para COP'), findsOneWidget);
      expect(find.textContaining('0,00 USD'), findsNothing);
    });
  });

  // ── Migrado de v69_test.dart (ronda v69 · Fase 4) ──
  group('v69 · Lista: ítems en BLOQUES con todos los atajos', () {
    testWidgets('nombre completo + basura y lápiz visibles; eliminar quita', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTableroV69();
      await tester.pumpWidget(_hostV69(const ListaScreen(), store));
      await tester.pumpAndSettle();

      // Captura un ítem (campos anclados por Key, como el resto de la suite).
      await tester.enterText(find.byKey(const Key('lista-nombre')), 'Café');
      await tester.pump();
      await tester.enterText(find.byKey(const Key('lista-precio')), '40');
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Agregar a la lista'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Agregar a la lista'));
      await tester.pumpAndSettle();
      expect(store.cart, hasLength(1));
      // El input se limpia: find.text('Café') queda inequívoco (el valor
      // tecleado podría coincidir también con el propio EditableText).
      await tester.enterText(find.byKey(const Key('lista-nombre')), '');
      await tester.pump();

      // v69: el bloque del ítem — el nombre a la vista, sin recorte…
      expect(find.text('Café'), findsOneWidget);
      // …y TODOS los atajos visibles: eliminar (basura) y editar (lápiz).
      final basura = find.byIcon(LucideIcons.trash);
      await tester.scrollUntilVisible(
        basura,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(basura, findsOneWidget, reason: 'atajo de ELIMINAR visible');
      expect(
        find.byIcon(LucideIcons.penLine),
        findsOneWidget,
        reason: 'atajo de EDITAR visible',
      );

      // El atajo de eliminar quita el ítem SIN pasar por la hoja.
      await tester.tap(basura);
      await tester.pumpAndSettle();
      expect(store.cart, isEmpty, reason: 'la basura elimina el ítem directo');
      // El estado vacío puede quedar bajo el pliegue del ListView perezoso:
      // se baja hasta él antes de afirmarlo.
      await tester.scrollUntilVisible(
        find.text('Lista vacía'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Lista vacía'), findsOneWidget);
    });
  });

  // D4 (Sprint 2): la frescura de la fuente de la Lista sigue la regla
  // única rateStampDate — una copia servida del libro (isSnapshotFallback)
  // sella la fecha REAL del dato, no la de la ingesta (fetchedAt).
  group('D4 · Lista: frescura honesta en snapshot fallback', () {
    testWidgets(
      'copia del libro con ingesta reciente sella la fecha del DATO',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final store = AppStore.withData(const AppData());
        store.setRateBoard(
          RateBoard(
            sources: {
              // Copia del libro: la ingesta es HOY (fetchedAt=now), pero el
              // dato es de hace 5 días — el sello debe decir el dato.
              'ves-bcv': RateEntry(
                rate: 40,
                updatedAt: DateTime.now().subtract(const Duration(days: 5)),
                isSnapshotFallback: true,
              ),
            },
          ),
        );
        await tester.pumpWidget(_hostV69(const ListaScreen(), store));
        await tester.pumpAndSettle();
        // La fecha REAL del dato (hace 5 d), no la de la ingesta reciente
        // («hace instantes»/«hace X min» por fetchedAt).
        expect(find.textContaining('hace 5 d'), findsOneWidget);
        expect(find.text('hace instantes'), findsNothing);
      },
    );
  });

  group('v69 · Headers unificados: el mismo tamaño y el mismo tope', () {
    testWidgets('Lista · Productos · Historial · Ajustes nacen al ras', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({'valorave.tour-done': true});
      final prefs = await SharedPreferences.getInstance();
      final store = AppStore.withData(
        const AppData(settings: Settings(onboarded: true)),
      );
      // v69: sin banner de salud — el poller lo despliega ASÍNCRONO entre
      // ruta y ruta y desplaza el tope del título a mitad de animación
      // (+14 px medido en CI). Offline true lo apaga de determinista y el
      // tope se mide ESTABLE en las cuatro ramas.
      store.setOfflineMode(true);
      final theme = ThemeController();
      final router = buildRouter(store: store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => theme,
              disposeNotifier: false,
            ),
            ratesPollerProvider.overrideWith(
              (ref) => RatesPoller(
                store,
                NotificationsService(),
                AlertEngine(prefs),
              ),
              disposeNotifier: false,
            ),
            roomControllerProvider.overrideWith(
              (ref) => RoomController(store),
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
        ),
      );

      // v69: el título de 30 px de CADA rama del shell nace al mismo tope.
      final topes = <String, double>{};
      for (final (path, titulo) in const [
        ('/lista', 'Lista de compras'),
        ('/productos', 'Productos'),
        ('/historial', 'Historial'),
        ('/ajustes', 'Ajustes'),
      ]) {
        router.go(path);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        final f = find.text(titulo);
        expect(f, findsOneWidget, reason: 'el título vive en $path');
        topes[path] = tester.getTopLeft(f).dy;
      }
      final lista = topes['/lista']!;
      expect(
        topes['/productos'],
        closeTo(lista, 0.5),
        reason: 'Productos: mismo tamaño y lugar que Lista',
      );
      expect(
        topes['/historial'],
        closeTo(lista, 0.5),
        reason: 'Historial: mismo tamaño y lugar que Lista',
      );
      expect(
        topes['/ajustes'],
        closeTo(lista, 0.5),
        reason: 'Ajustes: mismo tamaño y lugar que Lista',
      );
    });
  });

  group('v69 · Agregar producto: SIN input de tienda', () {
    testWidgets('el alta no muestra el campo y crea sin tienda', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTableroV69();
      await tester.pumpWidget(
        _hostV69(
          Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(
                  onPressed: () => showNewProductSheet(ctx),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
          store,
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo producto'), findsOneWidget);

      // v69 (orden del dueño): el input de tienda YA NO sale en el alta.
      expect(find.text('Tienda (opcional)'), findsNothing);

      // El alta sigue funcionando: nombre + primer precio (campos en orden:
      // nombre · código · tamaño · precio) → Crear.
      await tester.enterText(find.byType(TextField).at(0), 'Arroz');
      await tester.enterText(find.byType(TextField).at(3), '500');
      await tester.tap(find.text('Crear producto'));
      await tester.pumpAndSettle();

      expect(store.products, hasLength(1));
      expect(store.products.single.records, hasLength(1));
      // El primer precio nace SIN tienda — el indicador de tiendas del
      // checkout (desglose «Sin tienda») queda intacto en su sitio.
      expect(store.products.single.records.single.store, isNull);
    });
  });
}

// ── Helpers de la ronda v52 (migrados de v52_test.dart) ──
AppStore _storeV52() => AppStore.withData(const AppData());

Future<Widget> _listaHarnessV52(AppStore store) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final notifs = NotificationsService();
  final alerts = AlertEngine(prefs);
  final poller = RatesPoller(store, notifs, alerts);
  return ProviderScope(
    overrides: [
      appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
      themeControllerProvider.overrideWith(
        (ref) => ThemeController(),
        disposeNotifier: false,
      ),
      ratesPollerProvider.overrideWith((ref) => poller, disposeNotifier: false),
      alertsProvider.overrideWith((ref) => alerts),
      notificationsProvider.overrideWith((ref) => notifs),
      sharedPreferencesProvider.overrideWithValue(prefs),
      roomControllerProvider.overrideWith(
        (ref) => RoomController(store),
        disposeNotifier: false,
      ),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: const ListaScreen()),
  );
}

/// Copia mínima del FakeLink de room_test.dart (el original es privado de
/// ese archivo): graba lo enviado y deja inyectar lo que llega.
class FakeLinkV52 implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  FakeLinkV52(this.modeId);
  @override
  final String modeId;
  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();
  @override
  RoomStatus status = RoomStatus.disconnected;
  bool hostStarted = false;
  bool dialed = false;
  String? lastDialedCode;
  String? lastDialedRoomId;
  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;
  void setStatus(RoomStatus s) {
    status = s;
    _statuses.add(s);
  }

  void inject(String type, Map<String, dynamic> payload, [String fromId = '']) {
    _events.add(
      RoomEvent(type, {...payload, if (fromId.isNotEmpty) 'fromId': fromId}),
    );
  }

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    hostStarted = true;
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    dialed = true;
    lastDialedCode = roomCode;
    lastDialedRoomId = roomId;
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    sent.add((to: '*', type: type, payload: payload));
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {
    setStatus(RoomStatus.disconnected);
  }
}

// ── Helpers de la ronda v54 (migrados de v54_test.dart) ──
class _FakeRoomLinkV54 implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  _FakeRoomLinkV54(this.modeId);

  @override
  final String modeId;

  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  RoomStatus status = RoomStatus.disconnected;

  void setStatus(RoomStatus s) {
    status = s;
    _statuses.add(s);
  }

  void inject(String type, Map<String, dynamic> payload, [String fromId = '']) {
    _events.add(
      RoomEvent(type, {...payload, if (fromId.isNotEmpty) 'fromId': fromId}),
    );
  }

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {}

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {}

  void dispose() {
    _events.close();
    _statuses.close();
  }
}

AppStore _storeV54({Map<String, double>? manualPairs}) => AppStore.withData(
  AppData(
    settings: const Settings(onboarded: true),
    manualPairRates: manualPairs ?? const {},
  ),
);

AppStore _storeConRatesV54() {
  final s = _storeV54();
  s.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
        'usdt-ves': RateEntry(rate: 41, updatedAt: DateTime(2026, 12, 15)),
      },
    ),
  );
  return s;
}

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

// ── Helpers de la ronda v28 (migrados de v28_test.dart) ──
AppStore _storeConTableroV28({bool conAyer = true}) {
  final store = AppStore.withData(const AppData());
  store.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 16, 10)),
        'ves-parallel': RateEntry(
          rate: 44,
          updatedAt: DateTime(2026, 9, 16, 10),
        ),
      },
    ),
  );
  if (conAyer) {
    // Snapshot de AYER (fecha real del día anterior): habilita la fila VS.
    store.snapshots.add(
      SnapshotPoint(
        sourceId: 'ves-bcv',
        day: SnapshotPoint.dayKey(
          DateTime.now().subtract(const Duration(days: 1)),
        ),
        rate: 39.2,
      ),
    );
  }
  return store;
}

// ── Helpers de la ronda v29 (migrados de v29_test.dart) ──
AppStore _pumpedStoreV29() {
  SharedPreferences.setMockInitialValues({});
  return AppStore.withData(const AppData());
}

final NotificationsService _notifsV29 = NotificationsService();
late RatesPoller _pollerV29;
late AlertEngine _alertsV29;
late SharedPreferences _prefsV29;

Future<void> _initServicesV29(AppStore store) async {
  SharedPreferences.setMockInitialValues({});
  _prefsV29 = await SharedPreferences.getInstance();
  store.prefs = _prefsV29;
  _alertsV29 = AlertEngine(_prefsV29);
  _pollerV29 = RatesPoller(store, _notifsV29, _alertsV29);
}

Widget _wrapV29(Widget child, {required AppStore store}) {
  return ProviderScope(
    overrides: [
      appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
      themeControllerProvider.overrideWith(
        (ref) => ThemeController(),
        disposeNotifier: false,
      ),
      ratesPollerProvider.overrideWith(
        (ref) => _pollerV29,
        disposeNotifier: false,
      ),
      alertsProvider.overrideWith((ref) => _alertsV29),
      notificationsProvider.overrideWith((ref) => _notifsV29),
      sharedPreferencesProvider.overrideWithValue(_prefsV29),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: child,
    ),
  );
}

Future<void> _pumpConverterV29(
  WidgetTester tester,
  AppStore store, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  store.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
        'ves-parallel': RateEntry(rate: 44, updatedAt: DateTime(2026, 9, 17)),
      },
    ),
  );
  store.setConverterPair('usd', 'ves');
  await tester.pumpWidget(_wrapV29(const ConverterScreen(), store: store));
  await tester.pumpAndSettle();
}

Finder _teclaV29(String k) =>
    find.descendant(of: find.byType(VeKeypad), matching: find.text(k));
