/// Tests de la ronda v45 (Goldfish diario):
/// · GF-A COD-1: el alta de «Transferencia» US muestra su campo Routing
///   ABA en la HOJA (no solo en el modelo) y guarda sin bloqueo.
/// · GF-A COD-2: el motor de imágenes honra el FORMATO elegido —
///   renderAccountPng / renderPagoMovilPng / renderConversionPng producen
///   el papel del spec (1:1 · 9:16 · 4:5 · 16:9), no siempre 1080×1080.
/// · GF-A COD-3: la línea de 7 días etiqueta por el DÍA real del punto
///   (restauración del fix v44 que v44.1 pisó al re-maquetar a línea).
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/rates/rates_screen.dart';
import 'package:valorave/features/settings/settings_screen.dart'
    show CuentasPagoMovil;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/state/app_state.dart' show ThemeController;
import 'package:valorave/widgets/share_card.dart';

/// prefs mockeadas (RatesScreen las lee vía sharedPreferencesProvider).
Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

/// Dimensiones del PNG desde su firma: IHDR width/height (bytes 16-24 BE).
(int, int) pngDims(Uint8List bytes) {
  expect(bytes[0], 0x89, reason: 'firma PNG');
  final w = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final h = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return (w, h);
}

const PayAccount cuentaVe = PayAccount(
  id: 'a1',
  kind: PayAccountKind.pagoMovil,
  bank: 'Banco de Venezuela',
  docId: 'V12345678',
  phone: '04141234567',
  country: 'VE',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Alta de cuenta US · Routing ABA en la hoja (v45 COD-1)', () {
    late AppStore store;

    Future<void> pumpCuentas(WidgetTester tester) async {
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
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
      );
    });

    testWidgets(
      'US + Transferencia: el campo Routing ABA existe y el alta GUARDA',
      (tester) async {
        await pumpCuentas(tester);

        await tester.tap(find.text('Agregar cuenta'));
        await tester.pumpAndSettle();
        // País → US: el pago móvil no existe y el default cae en Zelle.
        await tester.tap(find.text('US'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Transferencia'));
        await tester.pumpAndSettle();

        // El fix: la hoja muestra el campo de routing ANTES de la cuenta.
        expect(find.text('ROUTING ABA'), findsOneWidget);
        expect(find.text('NÚMERO DE CUENTA'), findsOneWidget);
        // Sin cédula en US (modelo v44.1).
        expect(find.text('CÉDULA'), findsNothing);

        // Campos visibles: Nombre(0) · Routing(1) · Número(2).
        await tester.enterText(find.byType(EditableText).at(1), '021000021');
        await tester.enterText(
          find.byType(EditableText).at(2),
          '000123456789',
        );
        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Antes del fix el snackbar «Falta el routing» salía SIEMPRE y la
        // cuenta jamás se creaba.
        expect(store.data.accounts, hasLength(1));
        expect(store.data.accounts.single.kind, PayAccountKind.transferencia);
        expect(store.data.accounts.single.country, 'US');
        expect(store.data.accounts.single.routing, '021000021');
        expect(store.data.accounts.single.number, '000123456789');
        expect(store.data.accounts.single.missingFields, isEmpty);
      },
    );

    testWidgets(
      'US + Transferencia sin routing: el guard sigue bloqueando con mensaje',
      (tester) async {
        await pumpCuentas(tester);

        await tester.tap(find.text('Agregar cuenta'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('US'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Transferencia'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).at(2), '000123456789');
        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.textContaining('Falta el routing'), findsOneWidget);
        expect(store.data.accounts, isEmpty);
      },
    );
  });

  group('Motor de imágenes · el formato manda (v45 COD-2)', () {
    Future<(Uint8List?, ShareFormat)> pumpYRender(
      WidgetTester tester,
      ShareFormat format,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const Scaffold()),
      );
      Uint8List? png;
      var done = false;
      renderAccountPng(
        tester.element(find.byType(Scaffold)),
        account: cuentaVe,
        format: format,
      ).then((v) {
        png = v;
        done = true;
      });
      for (var i = 0; i < 6 && !done; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.runAsync(() async {
        var guard = 0;
        while (!done && guard++ < 200) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      return (png, format);
    }

    for (final (format, w, h) in const [
      (ShareFormat.chat, 1080, 1080),
      (ShareFormat.story, 1080, 1920),
      (ShareFormat.feed, 1080, 1350),
      (ShareFormat.post, 1600, 900),
    ]) {
      testWidgets(
        'renderAccountPng($format) sale $w×$h (spec real)',
        (tester) async {
          final (png, _) = await pumpYRender(tester, format);
          expect(png, isNotNull, reason: 'la generación no puede fallar');
          final (gw, gh) = pngDims(png!);
          expect(gw, w, reason: 'ancho del PNG para $format');
          expect(gh, h, reason: 'alto del PNG para $format');
        },
        timeout: const Timeout(Duration(seconds: 60)),
      );
    }

    testWidgets(
      'renderPagoMovilPng(historia) sale 1080×1920 — antes salía 1:1 en silencio',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light(), home: const Scaffold()),
        );
        Uint8List? png;
        var done = false;
        renderPagoMovilPng(
          tester.element(find.byType(Scaffold)),
          montoBs: 1500,
          account: cuentaVe,
          format: ShareFormat.story,
        ).then((v) {
          png = v;
          done = true;
        });
        for (var i = 0; i < 6 && !done; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.runAsync(() async {
          var guard = 0;
          while (!done && guard++ < 200) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        expect(png, isNotNull);
        final (gw, gh) = pngDims(png!);
        expect(gw, 1080);
        expect(gh, 1920);
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );
  });

  group('Línea de 7 días · etiqueta por DÍA real (v45 COD-3)', () {
    testWidgets(
      'con hueco de fin de semana, el penúltimo punto NO se llama «Ayer»',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final now = DateTime.now();
        final prev = now.subtract(const Duration(days: 4));
        const kDias = [
          'lunes',
          'martes',
          'miércoles',
          'jueves',
          'viernes',
          'sábado',
          'domingo',
        ];
        final etiquetaEsperada =
            '${kDias[prev.weekday - 1].substring(0, 3).toUpperCase()}. ';
        final store = AppStore.withData(
          AppData(settings: const Settings(onboarded: true)),
        );
        // Los snapshots viven en la caja propia del store (no en AppData).
        store.snapshots.addAll([
          SnapshotPoint(
            sourceId: 'ves-bcv',
            day: SnapshotPoint.dayKey(prev),
            rate: 100,
          ),
          SnapshotPoint(
            sourceId: 'ves-bcv',
            day: SnapshotPoint.dayKey(now),
            rate: 110,
          ),
        ]);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final prefs = await _prefs();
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
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const Scaffold(body: RatesScreen()),
            ),
          ),
        );
        // pumpAndSettle NO aplica: la pantalla tiene animación viva
        // (skeleton/shimmer) — pumps acotados para asentar el árbol.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // La etiqueta dice el día REAL (p. ej. «MIÉ. »), no «Ayer ».
        expect(find.text(etiquetaEsperada), findsOneWidget);
        expect(find.text('Ayer '), findsNothing);
        expect(find.text('Hoy '), findsNothing);
      },
    );
  });
}
