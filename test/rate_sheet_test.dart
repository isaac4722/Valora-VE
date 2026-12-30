/// Tests del selector de TASA visual (v19.0): lista agrupada USD/EUR del
/// Inicio, filas [Bandera][Nombre][Precio + símbolo] con color de categoría
/// y acceso a la tasa manual SIN ir a Ajustes (encargo del dueño).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/rates/rates_screen.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/features/rates/rate_sheet.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/widgets/ui.dart';
import 'package:valorave/data/history_api.dart';
import 'package:valorave/data/backup.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/features/shell/main_shell.dart' show tabEfectiva;
import 'package:valorave/core/fmt.dart';
import 'package:valorave/features/lista/item_editor.dart';
import 'package:valorave/features/more/cuentas_screen.dart';
import 'package:valorave/features/products/products_screen.dart';
import 'package:valorave/providers/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/widgets/app_router.dart' show buildRouter;
import 'package:lucide_icons_flutter/lucide_icons.dart';

AppStore _storeConTablero() {
  final store = AppStore.withData(const AppData());
  store.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 16, 10)),
        'ves-parallel': RateEntry(
          rate: 44,
          updatedAt: DateTime(2026, 9, 16, 10),
        ),
        'cop-trm': RateEntry(rate: 4200, updatedAt: DateTime(2026, 9, 16, 10)),
        'eur-ves-oficial': RateEntry(
          rate: 45,
          updatedAt: DateTime(2026, 9, 16, 10),
        ),
      },
    ),
  );
  return store;
}

void main() {
  final notifs = NotificationsService();

  late SharedPreferences prefs;

  Future<RatesPoller> makePoller(AppStore store) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    return RatesPoller(store, notifs, AlertEngine(prefs));
  }

  void noop() {}

  testWidgets('Tasas: lista agrupada USD/EUR con filas visuales', (
    tester,
  ) async {
    final store = _storeConTablero();
    final poller = await makePoller(store);
    // TASK-34 (p5): el Inicio usa el kit «Ve» (shadcn_ui) — necesita
    // ShadTheme en el árbol, como el ShadApp.custom real de main.dart.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          // TASK-35 (p2): la cabecera de Inicio observa el tema (toggle).
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          // v19.4: los widgets de Inicio leen sus prefs (como la app).
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(child: RatesBoard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Encabezados de sección (v28): bandera + «USD · Dólar» / «EUR · Euro».
    expect(find.text('USD · Dólar'), findsOneWidget);
    expect(find.text('EUR · Euro'), findsOneWidget);
    // Filas: nombre de la fuente + precio con símbolo de la divisa quote.
    // v50: «Dólar BCV» (rebranding) y sin la fila «Paralelo» (retirada).
    expect(find.text('Dólar BCV'), findsWidgets); // héroe + fila
    expect(find.text('Paralelo'), findsNothing);
    expect(find.text('TRM'), findsOneWidget);
    // La fila EUR puede quedar bajo el pliegue: scroll hasta ella. v36
    // (F6): la dirección ISO 4217 vive en la línea de detalle, no en el
    // nombre ambiguo «EUR Oficial a Bs».
    await tester.scrollUntilVisible(
      find.textContaining('EUR → VES'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('EUR → VES'), findsOneWidget);
    // La fila Manual del país SIEMPRE visible (acceso rápido).
    expect(find.text('Manual'), findsOneWidget);
    // Tocar una fila la activa (fuente global de su divisa).
    await tester.tap(find.text('TRM').first);
    await tester.pump();
    expect(store.sourceFor(Currency.cop), 'cop-trm');
  });

  testWidgets('Tasas: tasa manual desde la fila, SIN ir a Ajustes', (
    tester,
  ) async {
    final store = _storeConTablero();
    final poller = await makePoller(store);
    // TASK-34 (p5): mismo shell ShadApp del main.dart real (kit «Ve»).
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          // TASK-35 (p2): la cabecera de Inicio observa el tema (toggle).
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          // v19.4: los widgets de Inicio leen sus prefs (como la app).
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(child: RatesBoard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // v22.0: el hint de la sección Cotización baja el contenido y el lápiz
    // de la fila Manual quedó al borde del viewport — ensureVisible lo trae
    // a la vista antes del tap (misma conducta: el lápiz abre el editor).
    await tester.ensureVisible(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Lápiz de la fila Manual → editor inline con MoneyField.
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Tasa manual VES'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '42,5');
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Guardada y ACTIVADA al instante.
    expect(store.data.manualRates['ves-manual'], 42.5);
    expect(store.sourceFor(Currency.ves), 'ves-manual');
  });

  testWidgets('RateTile: precio + símbolo y estado sin definir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            children: <Widget>[
              RateTile(
                sourceId: 'ves-bcv',
                rate: 40.25,
                selected: true,
                onTap: noop,
              ),
              RateTile(
                sourceId: 'ves-manual',
                rate: 0,
                selected: false,
                onTap: noop,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Dólar BCV'), findsWidgets); // héroe + fila
    expect(find.text('Manual'), findsOneWidget);
    expect(find.text('40,2500'), findsOneWidget); // fmtRate: 4 decimales ≥ 1
    expect(find.text('—'), findsOneWidget); // manual sin definir
    expect(find.text('Fija tu tasa con el lápiz'), findsOneWidget);
  });

  // ── Migrado de v27_test.dart (ronda v27 · Fase 4) ──
  group('Precisión decimal (REA CalculaYa · v29 escala única)', () {
    test('default 4 · setPrecision clamp 2..6 · persiste en JSON', () {
      const s = Settings(onboarded: true);
      expect(s.precision, 4);
      expect(s.copyWith(precision: 4).toJson()['precision'], 4);
      // v29 (H-26 · R-29a): el clamp vive también en fromJson — «Completo»
      // (6) jamás rebota a 4.
      final parsed = Settings.fromJson({'precision': 9});
      expect(parsed.precision, 6);
      expect(Settings.fromJson(const {}).precision, 4);
    });

    test('AppStore.setPrecision actualiza el ajuste', () {
      final store = AppStore.withData(const AppData());
      store.setPrecision(3);
      expect(store.settings.precision, 3);
      store.setPrecision(1);
      expect(store.settings.precision, 2);
      // v29: «Completo» = 6, tope del clamp.
      store.setPrecision(6);
      expect(store.settings.precision, 6);
      store.setPrecision(9);
      expect(store.settings.precision, 6);
    });
  });

  // ── Migrado de v50_test.dart (ronda v50 · Fase 4) ──
  group('v50 · Promedio con los PUNTOS que el usuario elige', () {
    test(
      'parseAvgPoints: solo fuentes VES, sin duplicados, default honesto',
      () {
        expect(parseAvgPoints(['ves-bcv', 'usdt-ves']), [
          'ves-bcv',
          'usdt-ves',
        ]);
        expect(parseAvgPoints(['ves-bcv', 'ves-bcv']), ['ves-bcv']);
        // Ids retirados o de otra divisa se purgan.
        expect(parseAvgPoints(['ves-parallel', 'cop-trm']), [
          'ves-bcv',
          'usdt-ves',
        ]);
        expect(parseAvgPoints(null), ['ves-bcv', 'usdt-ves']);
        expect(parseAvgPoints(<String>[]), ['ves-bcv', 'usdt-ves']);
      },
    );

    test('Settings.fromJson lee avgPoints y purga el spikeWatch retirado', () {
      final s = Settings.fromJson(const {
        'avgPoints': ['usdt-ves', 'ves-manual'],
        'spikeWatch': ['ves-bcv', 'ves-parallel'],
      });
      expect(s.avgPoints, ['usdt-ves', 'ves-manual']);
      expect(s.spikeWatch, ['ves-bcv']);
      // v50: la meta «Paralelo» se retiró con su fuente — la clave vieja
      // simplemente se ignora (fromJson NUNCA lanza).
      expect(
        Settings.fromJson(const {
          'rateTargetAlerts': {'bcv': 900, 'parallel': 1000},
        }).targetBcv,
        900,
      );
      final s2 = Settings.fromJson(const {
        'rateTargetAlerts': {'bcv': 900, 'parallel': 1000},
      });
      expect(s2.toJson()['rateTargetAlerts'], {'bcv': 900.0});
    });

    test('store.setAvgPoints recalcula el promedio del contexto', () {
      final store = AppStore.withData(const AppData());
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
            'usdt-ves': RateEntry(rate: 50, updatedAt: DateTime(2026, 12, 15)),
          },
        ),
      );
      expect(store.contextOf().rate('ves-avg'), closeTo(45, 1e-9));
      // El usuario deja solo el USDT → el promedio ES el USDT.
      store.setAvgPoints(['usdt-ves']);
      expect(store.contextOf().rate('ves-avg'), closeTo(50, 1e-9));
      // La lista vacía calza el default honesto (nunca promedio roto).
      store.setAvgPoints([]);
      expect(store.settings.avgPoints, ['ves-bcv', 'usdt-ves']);
      expect(store.contextOf().rate('ves-avg'), closeTo(45, 1e-9));
    });
  });

  group('v50 · teclado del Conversor respeta el cursor', () {
    late AppStore store;
    late RatesPoller poller;
    late AlertEngine alerts;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      store = AppStore.withData(const AppData());
      alerts = AlertEngine(prefs);
      poller = RatesPoller(store, NotificationsService(), alerts);
    });

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
          },
        ),
      );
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
            ratesPollerProvider.overrideWith(
              (ref) => poller,
              disposeNotifier: false,
            ),
            sharedPreferencesProvider.overrideWithValue(
              await SharedPreferences.getInstance(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: ConverterScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder tecla(String k) =>
        find.descendant(of: find.byType(VeKeypad), matching: find.text(k));

    testWidgets('⌫ borra EN el cursor, no «el último» a ciegas', (
      tester,
    ) async {
      await pump(tester);
      // Limpia la cortesía «1» y teclea 123.
      await tester.longPress(tecla('⌫'));
      await tester.pump();
      for (final k in ['1', '2', '3']) {
        await tester.tap(tecla(k));
        await tester.pump();
      }
      expect(find.text('123'), findsOneWidget);
      // Toca el campo al INICIO: el cursor queda en 0 → ⌫ NO borra nada
      // (antes borraba el «3» del final sin importar el cursor).
      final campo = find.byType(MoneyField).first;
      final size = tester.getSize(campo);
      await tester.tapAt(
        tester.getTopLeft(campo) + Offset(size.width * 0.15, size.height / 2),
      );
      await tester.pump();
      await tester.tap(tecla('⌫'));
      await tester.pump();
      expect(find.text('123'), findsOneWidget, reason: 'cursor al inicio');
      // Un dígito con el cursor al inicio se ANTEPONE (el MoneyField lo
      // re-formatea con punto de miles: 7123 → 7.123).
      await tester.tap(tecla('7'));
      await tester.pump();
      expect(find.text('7.123'), findsOneWidget);
      // ⌫ ahora SÍ borra el 7 (el carácter antes del cursor).
      await tester.tap(tecla('⌫'));
      await tester.pump();
      expect(find.text('123'), findsOneWidget);
    });

    testWidgets('el selector dice «Tasa:» y su frescura SIEMPRE presente', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Tasa:'), findsOneWidget);
      // Con el input vacío (cortesía «1» borrada) el sello de actualización
      // sigue visible — «sin tasa» SOLO sin dato en la fuente.
      await tester.longPress(tecla('⌫'));
      await tester.pump();
      expect(find.text('Tasa:'), findsOneWidget);
      expect(find.text('sin tasa'), findsNothing);
      // Los rótulos «De»/«A» ya no existen (solo confundían).
      expect(find.text('De'), findsNothing);
      expect(find.text('A'), findsNothing);
    });
  });

  // ── Migrado de v51_test.dart (ronda v51 · Fase 4) ──
  group('GF-A1 · rateOn cae al libro local sin serie remota', () {
    test('usdt-ves (sin serie) devuelve el punto LOCAL y no lanza', () async {
      final p = await rateOn(
        'usdt-ves',
        '2026-12-10',
        localFallback: (id, d) {
          expect(id, 'usdt-ves');
          return HistPoint(date: d, rate: 41.5);
        },
      );
      expect(p, isNotNull);
      expect(p!.rate, 41.5);
      expect(p.date, '2026-12-10');
    });

    test(
      'sin libro local y sin serie → null honesto (nunca excepción)',
      () async {
        final p = await rateOn('usdt-ves', '2026-12-10');
        expect(p, isNull);
      },
    );
  });

  // ── UNIDAD 3 (evolución del histórico): consulta PUNTUAL por fecha para
  // días más allá de la ventana local de 365 — sin expandir la ventana ni
  // descargar días intermedios. Soporte: Frankfurter /{yyyy-MM-dd} y
  // Superfinanciera (datos.gov.co · vigencia de la TRM). Caché LRU aparte
  // (máx 30 fechas) que la poda de 365 NUNCA toca. Los demás proveedores
  // degradan honesto a «sin dato».
  group('UNIDAD 3 · rateOn puntual para fechas > 365 días', () {
    late _PuntualFake fake;

    /// Lunes determinista ~400 días atrás (día hábil: la referencia del
    /// finde de los oficiales no interviene por azar del día de la corrida).
    String lunesHace400() {
      final base = DateTime.now().subtract(const Duration(days: 400));
      final lunes = base.add(Duration(days: (8 - base.weekday) % 7));
      return SnapshotPoint.dayKey(lunes);
    }

    setUp(() {
      clearHistoryCache();
      clearPointCache();
      fake = _PuntualFake();
      final original = historyDio.httpClientAdapter;
      historyDio.httpClientAdapter = fake;
      addTearDown(() => historyDio.httpClientAdapter = original);
    });

    test('Frankfurter: UNA sola consulta de esa fecha (sin serie intermedia)', () async {
      final vieja = lunesHace400();
      fake.resolver = (uri) {
        if (uri.host == 'api.frankfurter.dev') {
          return {
            'amount': 1,
            'base': 'USD',
            'date': vieja,
            'rates': {'BRL': 5.69},
          };
        }
        return null;
      };
      final p = await rateOn('brl-br', vieja, localFallback: (_, _) => null);
      expect(p, isNotNull);
      expect(p!.rate, 5.69);
      expect(p.date, vieja);
      // Ni ventana expandida ni días intermedios: UNA petición, la del
      // endpoint puntual de ESA fecha.
      expect(fake.pedidos.length, 1);
      expect(fake.pedidos.single.path, '/v1/$vieja');
      expect(fake.pedidos.single.queryParameters['symbols'], 'BRL');
    });

    test('la repetida sale de la caché LRU puntual (cero red)', () async {
      final vieja = lunesHace400();
      fake.resolver = (uri) => {
        'amount': 1,
        'base': 'USD',
        'date': vieja,
        'rates': {'BRL': 5.7},
      };
      await rateOn('brl-br', vieja, localFallback: (_, _) => null);
      await rateOn('brl-br', vieja, localFallback: (_, _) => null);
      expect(fake.pedidos.length, 1, reason: 'la 2ª consulta sale de la caché');
    });

    test('finde: ventana mínima hacia atrás (≤5 días) con fecha efectiva honesta', () async {
      // Sábado real ~400 días atrás: el oficial (brl-br · BCE) se consulta
      // por su día de referencia (viernes) — y si ese viernes no tiene tasa,
      // la ventana mínima cae al hábil anterior y la tasa se sella con SU
      // fecha real, nunca como «dato del sábado».
      final base = DateTime.now().subtract(const Duration(days: 400));
      final sabadoDt = base.add(Duration(days: (6 - base.weekday) % 7));
      final sabado = SnapshotPoint.dayKey(sabadoDt);
      final viernes = SnapshotPoint.dayKey(
        sabadoDt.subtract(const Duration(days: 1)),
      );
      final jueves = SnapshotPoint.dayKey(
        sabadoDt.subtract(const Duration(days: 2)),
      );
      fake.resolver = (uri) {
        if (uri.host != 'api.frankfurter.dev') return null;
        final fecha = uri.path.replaceAll('/v1/', '');
        if (fecha == viernes) {
          return {'amount': 1, 'base': 'USD', 'date': viernes, 'rates': <String, double>{}}; // feriado/huérfano
        }
        if (fecha == jueves) {
          return {
            'amount': 1,
            'base': 'USD',
            'date': jueves,
            'rates': {'BRL': 5.8},
          };
        }
        return null;
      };
      final p = await rateOn('brl-br', sabado, localFallback: (_, _) => null);
      expect(p, isNotNull);
      expect(p!.rate, 5.8);
      expect(p.date, jueves, reason: 'la tasa del finde ES la del último hábil');
      // Sábado→referencia viernes; viernes sin tasa→jueves: DOS pasos de
      // la ventana mínima y NADA más.
      expect(fake.pedidos.length, 2);
    });

    test('TRM (datos.gov.co): consulta puntual por vigencia', () async {
      final vieja = lunesHace400();
      fake.resolver = (uri) {
        if (uri.host != 'www.datos.gov.co') return null;
        expect(uri.path, '/resource/32sa-8pi3.json');
        final where = uri.queryParameters['\$where'] ?? '';
        // La vigencia de la TRM cubre el día pedido (la del viernes cubre
        // el finde — mismo criterio del día de referencia).
        expect(where, contains(vieja));
        return [
          {'valor': 4200, 'vigenciadesde': '${vieja}T00:00:00.000'},
        ];
      };
      final p = await rateOn('cop-trm', vieja, localFallback: (_, _) => null);
      expect(p, isNotNull);
      expect(p!.rate, 4200);
      expect(p.date, vieja);
      expect(fake.pedidos.length, 1);
    });

    test('proveedor SIN soporte puntual (DolarAPI/AwesomeAPI/P2P): «sin dato» honesto', () async {
      final vieja = lunesHace400();
      // Ves oficial (DolarAPI), COP mercado (AwesomeAPI) y P2P usdt-ves:
      // sin endpoint puntual → CERO red (ni serie de 180/365 días se baja)
      // y null honesto vía el libro (que ya no tiene esa fecha).
      fake.resolver = (_) => throw Exception('no debe consultarse nada');
      for (final id in ['ves-bcv', 'eur-ves-oficial', 'cop-market', 'usdt-ves']) {
        final p = await rateOn(id, vieja, localFallback: (_, _) => null);
        expect(p, isNull, reason: '$id sin soporte puntual degrada sin dato');
      }
      expect(fake.pedidos, isEmpty);
    });

    test('dentro de la ventana (≤365 días) NO consulta puntual: el camino de siempre', () async {
      final reciente = SnapshotPoint.dayKey(
        DateTime.now().subtract(const Duration(days: 30)),
      );
      fake.resolver = (_) => throw Exception('no debe consultarse nada');
      final local = HistPoint(date: reciente, rate: 6.1);
      final p = await rateOn(
        'brl-br',
        reciente,
        preferLocal: true,
        localFallback: (_, _) => local,
      );
      expect(p, isNotNull); // respondió el libro local como siempre
      expect(p!.rate, 6.1);
      expect(fake.pedidos, isEmpty);
    });

    test('la caché puntual queda acotada a 30 fechas (LRU desaloja)', () async {
      fake.resolver = (uri) {
        final fecha = uri.path.replaceAll('/v1/', '');
        return {
          'amount': 1,
          'base': 'USD',
          'date': fecha,
          'rates': {'BRL': 5.9},
        };
      };
      // 45 días corridos desde un lunes ~450 días atrás (>30 días HÁBILES,
      // todos >365): los findes de los oficiales caen a su viernes de
      // referencia — la LRU guarda solo claves hábiles, y con >30 desaloja
      // a la más vieja.
      final base = DateTime.now().subtract(const Duration(days: 450));
      final lunes = base.add(Duration(days: (8 - base.weekday) % 7));
      final primera = SnapshotPoint.dayKey(lunes);
      for (var i = 0; i < 45; i++) {
        final d = SnapshotPoint.dayKey(lunes.add(Duration(days: i)));
        final p = await rateOn('brl-br', d, localFallback: (_, _) => null);
        expect(p, isNotNull);
      }
      // La más vieja (la primera) fue desalojada por el LRU: re-consulta.
      await rateOn('brl-br', primera, localFallback: (_, _) => null);
      expect(
        fake.pedidos.where((u) => u.path == '/v1/$primera').length,
        2,
        reason: 'desalojada por el LRU de 30 → vuelve a consultar',
      );
    });
  });

  group('B-3 · el lápiz anuncia lo que abre', () {
    testWidgets('lápiz del Promedio: «Editar puntos del promedio»', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ListView(
              children: <Widget>[
                RateTile(
                  sourceId: 'ves-avg',
                  rate: 0,
                  selected: false,
                  onTap: noopV51,
                  onEdit: noopV51,
                ),
              ],
            ),
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel('Editar puntos del promedio'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('lápiz de la manual: «Editar tasa manual» intacto', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ListView(
              children: <Widget>[
                RateTile(
                  sourceId: 'ves-manual',
                  rate: 0,
                  selected: false,
                  onTap: noopV51,
                  onEdit: noopV51,
                ),
              ],
            ),
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Editar tasa manual'), findsOneWidget);
      handle.dispose();
    });
  });

  group('B-4 · cancelar el editor de puntos NO selecciona el Promedio', () {
    Future<void> pumpHost(WidgetTester tester, List<bool> resultados) async {
      SharedPreferences.setMockInitialValues({});
      final store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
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
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () async {
                      resultados.add(
                        await showAvgPointsEditor(
                          context,
                          ref: ref,
                          ctx: ctxDemoV51,
                        ),
                      );
                    },
                    child: const Text('abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Cancelar devuelve false y no toca el store', (tester) async {
      final resultados = <bool>[];
      await pumpHost(tester, resultados);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Puntos del Promedio'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(resultados, [false]);
    });

    testWidgets('Guardar devuelve true y persiste los puntos', (tester) async {
      final resultados = <bool>[];
      await pumpHost(tester, resultados);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      // Desmarcar USDT (queda solo Dólar BCV) y guardar — ≥1 punto vivo.
      await tester.tap(find.text('USDT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(resultados, [true]);
      final store = tester
          .state<ConsumerState>(find.byType(Consumer))
          .ref
          .read(appStoreProvider);
      expect(store.settings.avgPoints, ['ves-bcv']);
    });
  });

  group('B-2/GF-A2/C-3 · el nativo ya no promete el «Paralelo»', () {
    test('strings.xml: description con USDT y huérfanas fuera', () {
      final s = File('android/app/src/main/res/values/strings.xml')
          .readAsStringSync();
      expect(s, contains('El dólar oficial, con la referencia USDT al lado'));
      expect(s, isNot(contains('widget_parallel_description')));
      expect(s, isNot(contains('widget_gap_description')));
      expect(s.toLowerCase(), isNot(contains('paralelo')));
    });

    test('widget_bcv.xml: el preview crudo del picker dice USDT', () {
      final s = File('android/app/src/main/res/layout/widget_bcv.xml')
          .readAsStringSync();
      expect(s, contains('android:text="USDT —"'));
      expect(s, isNot(contains('android:text="Paralelo')));
    });

    test('widget_colors.xml: acentos de la familia retirada fuera', () {
      for (final f in <String>[
        'android/app/src/main/res/values/widget_colors.xml',
        'android/app/src/main/res/values-night/widget_colors.xml',
      ]) {
        final s = File(f).readAsStringSync();
        expect(s, isNot(contains('widget_accent_parallel')));
        expect(s, isNot(contains('widget_accent_gap')));
      }
    });
  });

  // ── Migrado de v56_test.dart (ronda v56 · Fase 4) ──
  group('v56 · merge honesto en el borde del tope (8 tasas / 4 cuentas)', () {
    test('con el local EN 8, las entrantes no se cuentan ni entran', () {
      final local = AppData(
        customRates: List.generate(
          8,
          (i) => CustomRate(id: 'l$i', name: 'L$i', bsPerUsd: 1 + i.toDouble()),
        ),
      );
      final entrante = AppData(
        customRates: [
          CustomRate(id: 'x1', name: 'Externa 1', bsPerUsd: 50),
          CustomRate(id: 'x2', name: 'Externa 2', bsPerUsd: 60),
        ],
      );
      final r = mergeBackupData(local, entrante);
      expect(r.counts.customRates, 0);
      expect(r.data.customRates.length, 8);
    });
    test('con hueco libre, solo las que ENTRARON se cuentan', () {
      final local = AppData(
        customRates: List.generate(
          6,
          (i) => CustomRate(id: 'l$i', name: 'L$i', bsPerUsd: 1 + i.toDouble()),
        ),
      );
      final entrante = AppData(
        customRates: [
          CustomRate(id: 'x1', name: 'Externa 1', bsPerUsd: 50),
          CustomRate(id: 'x2', name: 'Externa 2', bsPerUsd: 60),
          CustomRate(id: 'x3', name: 'Externa 3', bsPerUsd: 70),
        ],
      );
      final r = mergeBackupData(local, entrante);
      expect(r.counts.customRates, 2);
      expect(r.data.customRates.length, 8);
    });
    test('cuentas: mismo criterio con el tope de 4', () {
      final local = AppData(
        accounts: List.generate(
          4,
          (i) => PayAccount(
            id: 'a$i',
            label: 'A$i',
            kind: PayAccountKind.pagoMovil,
            bank: '0102',
            phone: '041412345$i$i',
            docId: '1$i$i$i$i$i$i$i',
          ),
        ),
      );
      final entrante = AppData(
        accounts: [
          PayAccount(
            id: 'y1',
            label: 'Externa',
            kind: PayAccountKind.pagoMovil,
            bank: '0102',
            phone: '04141234999',
            docId: '11111111111',
          ),
        ],
      );
      final r = mergeBackupData(local, entrante);
      expect(r.counts.accounts, 0);
      expect(r.data.accounts.length, 4);
    });
  });

  // ── Migrado de v59_test.dart (ronda v59 · Fase 4) ──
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
    test('default: conversor en preciso (6) y app en redondeo (2)', () {
      final s = AppStore.withData(const AppData());
      // E4: el toggle del conversor es binario real — default 6; la
      // escala global de Ajustes sigue abriendo en redondeo (2).
      expect(s.data.converter.precision, 6);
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

  // E1 (Sprint 2 · Informe 2): la tinta de ADVERTENCIA de la barra del
  // tope sigue el umbral configurable topeAlertPct — antes era un 80 % fijo
  // y con umbral 95 avisaba 15 puntos antes (Informe 1 §5.2).
  group('E1 · barra del tope alineada con topeAlertPct', () {
    /// Pump de la Lista con un ítem de [precio] Bs en el carrito y vuelve
    /// (color, widthFactor) del FILL de la barra del tope.
    Future<(Color, double)> fillDeLaBarra(
      WidgetTester tester,
      AppStore store, {
      required double precio,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      store.addToCart(
        CartItem(
          id: 'e1-$precio',
          name: 'Ítem del tope',
          quantity: 1,
          price: precio,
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
      final fsb = tester.widget<FractionallySizedBox>(
        find.byWidgetPredicate(
          (w) => w is FractionallySizedBox && w.child is Container,
        ),
      );
      return ((fsb.child! as Container).color!, fsb.widthFactor!);
    }

    testWidgets('85 % con umbral 95: SIN tinta de aviso (nada de 80 fijo)', (
      tester,
    ) async {
      final store = storeConTablero(); // VES 40
      store.setTopeAlertPct(95);
      store.setBudget(400, 'VES'); // 400 Bs = 10 USD
      final (fill, ancho) = await fillDeLaBarra(
        tester,
        store,
        precio: 340,
      ); // 8,5 USD = 85 %
      final ctx = tester.element(find.text('TOPE DE GASTO DEL MES'));
      final ink = Theme.of(ctx).extension<VeInk>()!;
      final scheme = ctx.ve.colorScheme;
      expect(fill, isNot(ink.warn), reason: '85 % < umbral 95: no es aviso');
      expect(fill, scheme.foreground);
      // El ancho dinámico de la barra sigue siendo el porcentaje real.
      expect(ancho, closeTo(0.85, 0.0001));
    });

    testWidgets('95 % con umbral 95, SIN exceder: SÍ tinta de aviso', (
      tester,
    ) async {
      final store = storeConTablero();
      store.setTopeAlertPct(95);
      store.setBudget(400, 'VES');
      final (fill, ancho) = await fillDeLaBarra(
        tester,
        store,
        precio: 380,
      ); // 9,5 USD = 95 % (9,5 < 10: sin exceder)
      final ctx = tester.element(find.text('TOPE DE GASTO DEL MES'));
      final ink = Theme.of(ctx).extension<VeInk>()!;
      expect(fill, ink.warn);
      expect(ancho, closeTo(0.95, 0.0001));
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

  // ── Migrado de v60_test.dart (ronda v60 · Fase 4) ──
  TestWidgetsFlutterBinding.ensureInitialized();

  AppStore storeConTableroV60() {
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

  group('v60 · Criterios del selector de tasas', () {
    test(
      'marketAverages: Venezuela sí, Colombia no (contexto por mercado)',
      () {
        expect(marketAverages(Currency.ves), isTrue);
        expect(marketAverages(Currency.cop), isFalse);
      },
    );

    test('COP↔VES: Oficial + Mercado, SIN Promedio Referencial', () {
      final ctx = storeConTableroV60().contextOf(module: RateModule.converter);
      final opts = ctx.referentialOptions(Currency.cop, Currency.ves);
      expect(opts, hasLength(2));
      expect(opts.map((o) => o.label).toSet(), {
        'Oficial Referencial',
        'Mercado Referencial',
      });
      // La exclusión no es rígida por par: la pata COP es la que no
      // promedia (TRM+Mercado no se promedia en Colombia).
      expect(opts.where((o) => o.label == 'Promedio Referencial'), isEmpty);
    });

    test('sin promedios forzados cuando existe tasa directa de API', () {
      final ctx = storeConTableroV60().contextOf(module: RateModule.converter);
      // USD→VES (Dólar BCV) y USD→COP (TRM) tienen arista directa viva:
      // el cruce referencial no arma NADA encima de la tasa directa.
      expect(ctx.referentialOptions(Currency.usd, Currency.ves), isEmpty);
      expect(ctx.referentialOptions(Currency.usd, Currency.cop), isEmpty);
      // VES↔COP no tiene arista directa: los tipos referenciales viven.
      expect(ctx.referentialOptions(Currency.ves, Currency.cop), isNotEmpty);
    });

    test(
      'el Promedio BCV-USDT sigue VÁLIDO para Venezuela (fuente de VES)',
      () {
        final store = storeConTableroV60();
        store.setRateSource(Currency.ves, 'ves-avg');
        final ctx = store.contextOf(module: RateModule.converter);
        // USD→VES con Promedio activo: (40 + 44)/2 = 42 — el promedio del
        // usuario alimenta el par como fuente elegible de VES.
        final plan = ctx.plan(Currency.usd, Currency.ves);
        expect(plan, isNotNull);
        expect(plan!.rate, closeTo(42, 1e-9));
        expect(ctx.rate('ves-avg'), closeTo(42, 1e-9));
      },
    );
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
      final store = storeConTableroV60();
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
      expect(find.textContaining('1 USD =', findRichText: true), findsNothing);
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
      final store = storeConTableroV60();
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
                    onTap: _noopV60,
                  ),
                  RateTile(
                    sourceId: 'ves-bcv',
                    rate: 40.25,
                    selected: false,
                    plain: true,
                    onTap: _noopV60,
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
        find.ancestor(of: find.text('Quitar'), matching: find.byType(VeBtn)),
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

  // ── Migrado de v61_test.dart (ronda v61 · Fase 4) ──
  test('recordPurchaseItemOnProduct estampa la tasa VES real (A5)', () {
    final s = AppStore.withData(
      AppData(
        products: [
          Product(
            id: 'p1',
            name: 'Arroz',
            category: ProductCategory.alimentos,
            presentation: Presentation.unit,
            size: 1,
            createdAt: DateTime(2026, 12, 1),
            records: const [],
          ),
        ],
      ),
    );
    s.setRateBoard(
      RateBoard(
        sources: {
          'ves-bcv': RateEntry(
            rate: 234.5,
            updatedAt: DateTime(2026, 12, 19, 9),
          ),
        },
      ),
    );
    s.recordPurchaseItemOnProduct(
      'p1',
      const PurchaseItem(
        name: 'Arroz',
        quantity: 1,
        priceUSD: 10,
        originalPrice: 2345,
        currency: 'VES',
      ),
    );
    final rec = s.products.first.records.single;
    // Antes valía SIEMPRE 1 (identidad USD→USD); ahora la de VES.
    expect(rec.rate, 234.5);
    expect(rec.sourceId, 'ves-bcv');
  });

  // ── Migrado de v63_test.dart (ronda v63 · Fase 4) ──
  group('v63 · GF-A3 · Promedio COP en Ayer/Fecha no muere en «sin tasa»', () {
    test(
      'contexto histórico sin sembrar cop-avg → activeRate deriva local',
      () {
        // _context() del Conversor reconstruye el contexto con las tasas del
        // día — cop-avg NO viaja sembrado (solo ves-avg): antes rate() daba 0.
        final ctx = RateContext(
          rates: const {'cop-trm': 4000, 'cop-market': 4200},
          selected: const {Currency.cop: 'cop-avg'},
        );
        expect(ctx.rate('cop-avg'), 0); // jamás llega de red
        expect(ctx.activeRate(Currency.cop), 4100); // derivado SIEMPRE
      },
    );

    test('un solo operando vivo → promedio del vivo (Regla 4 de v62)', () {
      final ctx = RateContext(
        rates: const {'cop-trm': 4000},
        selected: const {Currency.cop: 'cop-avg'},
      );
      expect(ctx.activeRate(Currency.cop), 4000);
    });

    test('sin operandos vivos → 0 (el promedio no inventa)', () {
      final ctx = RateContext(
        rates: const {},
        selected: const {Currency.cop: 'cop-avg'},
      );
      expect(ctx.activeRate(Currency.cop), 0);
    });

    test('unitsPerUSD deriva cop-avg en contexto histórico SIN sembrar', () {
      // La ruta REAL del Conversor: plan()/unitsPerUSD — el early-exit
      // r<=0 mataba el puente USD aunque activeRate estuviera bien.
      final ctx = RateContext(
        rates: const {'cop-trm': 4000, 'cop-market': 4200, 'ves-bcv': 40},
        selected: const {Currency.cop: 'cop-avg', Currency.ves: 'ves-bcv'},
      );
      expect(ctx.unitsPerUSD(Currency.cop), 4100); // 1 USD = 4100 COP
      expect(ctx.plan(Currency.cop, Currency.ves), isNotNull);
      expect(ctx.toUSD(4100, Currency.cop), closeTo(1, 1e-9));
    });

    test('rateOn con localOnly jamás toca la serie remota (Modo offline)', () {
      // v63 (GF-A2): sin fallback y sin red → null honesto; con fallback →
      // el punto local. Nada de series remotas (rateOn no sale a la red).
      final local = const HistPoint(date: '2026-12-19', rate: 4100);
      expect(
        rateOn('cop-trm', '2026-12-19', localOnly: true),
        completion(isNull),
      );
      expect(
        rateOn(
          'cop-trm',
          '2026-12-19',
          localOnly: true,
          localFallback: (id, d) => local,
        ),
        completion(same(local)),
      );
    });
  });
}

// ── Helpers de la ronda v51 (migrados de v51_test.dart) ──
void noopV51() {}

void noopKeyV51(String _) {}

const RateContext ctxDemoV51 = RateContext(
  rates: {'ves-bcv': 40.0, 'usdt-ves': 42.0, 'ves-manual': 0},
  selected: {},
);

// ── Helpers de la ronda v60 (migrados de v60_test.dart) ──

void _noopV60() {}

// ── UNIDAD 3 · fake del transporte del histórico puntual (patrón E5) ──

/// Transporte falso con resolución por URI y registro de TODO lo pedido
/// (mismo molde que los fakes E5/_AdaptadorFijo: el contrato es el
/// HttpClientAdapter de dio detrás del seam historyDio).
class _PuntualFake implements HttpClientAdapter {
  Object? Function(Uri)? resolver;
  final pedidos = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelReceiveProgress,
  ) async {
    final uri = options.uri;
    pedidos.add(uri);
    final cuerpo = resolver?.call(uri);
    if (cuerpo == null) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody(
      Stream.value(utf8.encode(jsonEncode(cuerpo))),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
