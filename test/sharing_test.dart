/// Tests de los generadores de PNG para compartir (v18/v19.4): la tarjeta
/// del conversor (renderConversionSharePng) debe producir bytes reales.
/// Regresión del «No pude generar la tarjeta»: el GlobalKey estaba sobre un
/// KeyedSubtree (findRenderObject devolvía un render descendiente, el cast
/// a RenderRepaintBoundary reventaba y el catch lo tragaba → null SIEMPRE),
/// y los Future.delayed ganaban la carrera contra el vsync.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/widgets/share_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/rates/rates_screen.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/providers/app_state.dart' show ThemeController;
import 'package:valorave/providers/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('la tarjeta del conversor genera un PNG válido', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const Scaffold()),
    );
    Uint8List? png;
    var done = false;
    renderConversionSharePng(
      tester.element(find.byType(Scaffold)),
      from: Currency.usd,
      to: Currency.ves,
      inputAmount: 10,
      resultAmount: 3624.5,
      rateLine: '1 USD = 362,45 Bs',
      sourceLabel: 'BCV · oficial',
      date: DateTime(2026, 9, 17),
    ).then((v) {
      png = v;
      done = true;
    });
    // Frames primero: montaje del árbol offstage + los dos endOfFrame
    // internos (montaje+layout y settle de pintura).
    for (var i = 0; i < 6 && !done; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      find.byType(ConversionShareCard),
      findsOneWidget,
      reason: 'la tarjeta se montó offstage',
    );
    // El toImage/toByteData del engine necesitan el event loop real.
    await tester.runAsync(() async {
      var guard = 0;
      while (!done && guard++ < 200) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    // Antes del fix esto era null SIEMPRE (cast roto + carrera de frames).
    expect(png, isNotNull, reason: 'la generación no puede fallar');
    final bytes = png!;
    // Firma PNG (\x89PNG).
    expect(bytes[0], 0x89);
    expect(bytes[1], 0x50);
    expect(bytes[2], 0x4E);
    expect(bytes[3], 0x47);
    // 1080×1080 reescalado y comprimido: pesa de sobra esto.
    expect(bytes.length, greaterThan(5000));
    // El overlay se limpia (finally): no queda basura en el árbol.
    await tester.pump();
    expect(find.byType(ConversionShareCard), findsNothing);
  });

  // ── Migrado de v45_test.dart (ronda v45 · Fase 4) ──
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
        account: cuentaVeV45,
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
      testWidgets('renderAccountPng($format) sale $w×$h (spec real)', (
        tester,
      ) async {
        final (png, _) = await pumpYRender(tester, format);
        expect(png, isNotNull, reason: 'la generación no puede fallar');
        final (gw, gh) = pngDims(png!);
        expect(gw, w, reason: 'ancho del PNG para $format');
        expect(gh, h, reason: 'alto del PNG para $format');
      }, timeout: const Timeout(Duration(seconds: 60)));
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
          monto: 1500,
          moneda: Currency.ves,
          account: cuentaVeV45,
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
        final prefs = await _prefsV45();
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

  // ── Migrado de v46_test.dart (ronda v46 · Fase 4) ──
  group('Motor de imágenes · la vía del Conversor (v46 COD-A3b)', () {
    Future<(Uint8List?, bool)> pumpYRender(
      WidgetTester tester,
      ShareFormat format,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const Scaffold()),
      );
      Uint8List? png;
      var done = false;
      renderConversionPng(
        tester.element(find.byType(Scaffold)),
        from: Currency.usd,
        to: Currency.ves,
        inputAmount: 10,
        resultAmount: 250,
        rateLine: '1 USD = 250.00 Bs',
        sourceLabel: 'BCV · Oficial',
        date: DateTime(2026, 12, 11),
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
      return (png, done);
    }

    for (final (format, w, h) in const [
      (ShareFormat.feed, 1080, 1350),
      (ShareFormat.post, 1600, 900),
    ]) {
      testWidgets(
        'renderConversionPng($format) sale $w×$h — el papel real del spec',
        (tester) async {
          final (png, done) = await pumpYRender(tester, format);
          expect(done, isTrue, reason: 'la generación terminó');
          expect(png, isNotNull, reason: 'la generación no puede fallar');
          final (gw, gh) = pngDimsV46(png!);
          expect(gw, w, reason: 'ancho del PNG para $format');
          expect(gh, h, reason: 'alto del PNG para $format');
        },
        timeout: const Timeout(Duration(seconds: 60)),
      );
    }
  });

  // ── Migrado de v50_test.dart (ronda v50 · Fase 4) ──
  group('v50 · generador de imágenes: estándares de COMPARTIR', () {
    test('la hoja de formatos ofrece SOLO chat e historia', () {
      expect(
        kShareFormatSpecs.where((s) => s.shareStandard).map((s) => s.format),
        [ShareFormat.chat, ShareFormat.story],
      );
      // El motor sigue respondiendo los 4 tamaños (compatibilidad).
      expect(kShareFormatSpecs.length, 4);
      expect(shareFormatSpec(ShareFormat.post).targetWidth, 1600);
    });
  });
}

// ── Helpers de la ronda v45 (migrados de v45_test.dart) ──
Future<SharedPreferences> _prefsV45() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

(int, int) pngDims(Uint8List bytes) {
  expect(bytes[0], 0x89, reason: 'firma PNG');
  final w =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final h =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return (w, h);
}

const PayAccount cuentaVeV45 = PayAccount(
  id: 'a1',
  kind: PayAccountKind.pagoMovil,
  bank: 'Banco de Venezuela',
  docId: 'V12345678',
  phone: '04141234567',
  country: 'VE',
);

// ── Helpers de la ronda v46 (migrados de v46_test.dart) ──
(int, int) pngDimsV46(Uint8List bytes) {
  expect(bytes[0], 0x89, reason: 'firma PNG');
  final w =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final h =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return (w, h);
}
