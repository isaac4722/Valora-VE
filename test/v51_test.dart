/// Tests de la ronda v51 (Goldfish diario):
/// · GF-A1: `rateOn` cae al LIBRO LOCAL cuando la serie remota no existe
///   (usdt-ves no tiene serie — la excepción del switch ya no salta el
///   respaldo de snapshots ni lanza al caller).
/// · GF-A4: `parseSpikeWatch` — la lista vigilada PURGADA completa de ids
///   retirados cae al default honesto («Picos de tasa» no muere en
///   silencio con `spikeAlerts` ON).
/// · B-1: el RFC de México TECLEA — teclado texto (el numérico de la
///   mejora VE/CO de v50 no tiene letras); VE sigue numérico.
/// · B-3: el lápiz del Promedio anuncia «Editar puntos del promedio».
/// · B-4: cancelar el editor de puntos NO selecciona el Promedio
///   (`showAvgPointsEditor` devuelve true solo si GUARDÓ).
/// · B-6: «⌫» anuncia el borrado ANTES DEL CURSOR (contrato v50).
/// · B-8: «Agregar» de la galería de widgets a golpe 44.
/// · B-2/C-1/C-3: el nativo del widget ya no promete el «Paralelo»
///   (description del picker y texto inicial del preview) y los recursos
///   huérfanos de la familia retirada ya no están.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/history_api.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/settings/app_widgets.dart';
import 'package:valorave/features/settings/settings_screen.dart'
    show CuentasPagoMovil;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/providers/app_state.dart' show ThemeController;
import 'package:valorave/features/rates/rate_sheet.dart';
import 'package:valorave/widgets/ui.dart';

void noop() {}

void noopKey(String _) {}

const RateContext ctxDemo = RateContext(
  rates: {'ves-bcv': 40.0, 'usdt-ves': 42.0, 'ves-manual': 0},
  selected: {},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('B-1 · teclado del documento por país', () {
    TextField? docField(WidgetTester tester, String hint) {
      for (final t in tester.widgetList<TextField>(find.byType(TextField))) {
        if (t.decoration?.hintText == hint) return t;
      }
      return null;
    }

    Future<void> pumpCuentas(WidgetTester tester, String country) async {
      SharedPreferences.setMockInitialValues({});
      final store = AppStore.withData(
        AppData(settings: Settings(country: country, onboarded: true)),
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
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
            home: const Scaffold(
              body: SingleChildScrollView(child: CuentasPagoMovil()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar cuenta'));
      await tester.pumpAndSettle();
    }

    testWidgets('MX: el RFC es TECLEABLE (teclado texto)', (tester) async {
      await pumpCuentas(tester, 'MX');
      final doc = docField(tester, 'XXXX000000XXX');
      expect(doc, isNotNull, reason: 'el campo RFC de MX aparece en el alta');
      expect(doc!.keyboardType, TextInputType.text);
    });

    testWidgets('VE: el documento sigue con teclado numérico', (tester) async {
      await pumpCuentas(tester, 'VE');
      final doc = docField(tester, '12345678');
      expect(doc, isNotNull);
      expect(doc!.keyboardType, TextInputType.number);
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
                  onTap: noop,
                  onEdit: noop,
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
                  onTap: noop,
                  onEdit: noop,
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
                          ctx: ctxDemo,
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

  group('B-6 · ⌫ anuncia el borrado antes del cursor', () {
    testWidgets('label del teclado alineado con el contrato v50', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: VeKeypad(onKey: noopKey, onClear: noop),
            ),
          ),
        ),
      );
      final handle = tester.ensureSemantics();
      // Con onClear el label es la forma LARGA (mantener pulsado).
      expect(
        find.bySemanticsLabel(RegExp('Borrar el dígito anterior al cursor')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('B-8 · galería de widgets a golpe 44', () {
    testWidgets('el botón «Agregar» mide 44 px de alto', (tester) async {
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
          ],
          child: MaterialApp(
            // AppTheme registra VeInk/VeThemeData — el kit Ve lo exige.
            theme: AppTheme.light(),
            home: const AppWidgetsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final botonAgregar = find.widgetWithText(FilledButton, 'Agregar');
      expect(botonAgregar, findsOneWidget);
      final box = tester.getSize(botonAgregar);
      expect(box.height, 44);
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
}
