/// Tests de la ronda v46 (Goldfish diario):
/// · COD-A1: los saneadores del protocolo P2P toleran números como String
///   en el borde de red (un par remoto con «"quantity": "3"» ya no mata el
///   evento en silencio — contrato «null si inválido», jamás excepción).
/// · COD-A3a (v50: selector Dólar BCV/USDT): el selector de Análisis
///   conmuta las series y
///   «Ambas» solo está con datos de ambas (cobertura del código v44.1).
/// · COD-A3b: renderConversionPng honra el FORMATO (feed 4:5 · post 16:9)
///   — la vía del Conversor, no solo la de cuenta/cobro de v45.
/// · COD-A3c: los NIVELES Cashea reales 1-6 de la FAQ oficial (inicial y
///   TOPE de cuotas por nivel — el dato nuevo v44.1).
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/cachea.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/insights/insights_screen.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_transport.dart' show RoomProtocol;
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/state/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/widgets/share_card.dart';
import 'package:valorave/widgets/ve/controls.dart' show VeChip;

/// Dimensiones del PNG desde su firma: IHDR width/height (bytes 16-24 BE).
(int, int) pngDims(Uint8List bytes) {
  expect(bytes[0], 0x89, reason: 'firma PNG');
  final w =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final h =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return (w, h);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Borde de red de la sala · números como String (v46 COD-A1)', () {
    test('sanitizeItem acepta «"quantity": "3"» de un par remoto', () {
      // Un cliente defectuoso (o un par forjador) manda String: antes el
      // cast crudo `as num?` lanzaba TypeError y el evento moría en el
      // zone guard SIN room_error ni rastro.
      final ok = RoomProtocol.sanitizeItem({
        'id': 'i1',
        'name': 'Café',
        'quantity': '3',
        'price': '2.5',
        'currency': 'USD',
      }, 'me');
      expect(ok, isNotNull, reason: 'números como String son parseables');
      expect(ok!['quantity'], 3);
      expect(ok['price'], 2.5);
    });

    test('sanitizePatch acepta «"price": "7"» y sigue rechazando basura', () {
      final ok = RoomProtocol.sanitizePatch({'price': '7', 'quantity': '2'});
      expect(ok, isNotNull);
      expect(ok!['price'], 7);
      expect(ok['quantity'], 2);

      // No parseable → null (la ruta de rechazo, SIN excepción).
      expect(
        RoomProtocol.sanitizeItem({
          'id': 'i2',
          'name': 'X',
          'quantity': 'tres',
          'price': 1,
          'currency': 'USD',
        }, 'me'),
        isNull,
        reason: '«tres» no es un número: null, no TypeError',
      );
      expect(RoomProtocol.sanitizePatch({'quantity': Object()}), isNull);
    });
  });

  group('Cashea · niveles reales de la FAQ oficial (v46 COD-A3c)', () {
    test('6 niveles con inicial 60/50/40/40/40/40 y tope de cuotas '
        '3/3/3/6/9/12', () {
      expect(kCacheaLevels.map((l) => l.initialPct), [60, 50, 40, 40, 40, 40]);
      // EL dato nuevo v44.1 (MVP §3): máximo de cuotas 3-12 según nivel.
      // Un nivel mal escrito ya no pasa el gate.
      expect(kCacheaLevels.map((l) => l.maxQuotas), [3, 3, 3, 6, 9, 12]);
      expect(kCacheaLevels, hasLength(6));
    });
  });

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
          final (gw, gh) = pngDims(png!);
          expect(gw, w, reason: 'ancho del PNG para $format');
          expect(gh, h, reason: 'alto del PNG para $format');
        },
        timeout: const Timeout(Duration(seconds: 60)),
      );
    }
  });

  group('Análisis · selector Dólar BCV/USDT (v46 COD-A3a · v50)', () {
    late AppStore store;
    late SharedPreferences prefs;
    late RatesPoller poller;
    late AlertEngine alerts;

    Future<void> pumpInsights(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      alerts = AlertEngine(prefs);
      poller = RatesPoller(store, NotificationsService(), alerts);

      // Series locales para el fallback honesto (la red falla en tests):
      // 5 días de BCV y 5 de USDT → ambas con datos, selector vivo.
      final hoy = DateTime.now();
      String day(int d) {
        final f = hoy.subtract(Duration(days: d));
        return '${f.year}-${f.month.toString().padLeft(2, '0')}-'
            '${f.day.toString().padLeft(2, '0')}';
      }

      store.snapshots.addAll([
        for (var i = 4; i >= 0; i--) ...[
          SnapshotPoint(sourceId: 'ves-bcv', day: day(i), rate: 50 + i * 0.1),
          SnapshotPoint(
            sourceId: 'usdt-ves',
            day: day(i),
            rate: 52 + i * 0.2,
          ),
        ],
      ]);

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
            alertsProvider.overrideWith((ref) => alerts),
            notificationsProvider.overrideWith((ref) => NotificationsService()),
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: InsightsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() {
      store = AppStore.withData(const AppData());
    });

    testWidgets('los chips Dólar BCV y USDT conmutan: «Ambas» solo con datos '
        'de ambas series', (tester) async {
      await pumpInsights(tester);

      // El aviso de «Ambas» vive SOLO con ambas series y modo both.
      const aviso =
          'Cuando una serie tiene menos historial, toca su chip para '
          'verla sola: la comparación día a día exige ambas tasas.';
      expect(find.textContaining(aviso.substring(0, 40)), findsOneWidget);

      // El chip de la divisa: SOLO el VeChip del kit (otros textos «Dólar
      // BCV» de la pantalla son rótulos de tarjetas/panel).
      final chipBcv = find.descendant(
        of: find.byType(VeChip),
        matching: find.text('Dólar BCV'),
      );
      expect(chipBcv, findsOneWidget);

      // Toca Dólar BCV → una serie (el aviso de «Ambas» desaparece).
      await tester.tap(chipBcv);
      await tester.pumpAndSettle();
      expect(find.textContaining(aviso.substring(0, 40)), findsNothing);

      // Vuelve a Dólar BCV → «Ambas» regresa SOLO porque ambas series
      // tienen datos (con una vacía el chip vendría deshabilitado).
      await tester.tap(chipBcv);
      await tester.pumpAndSettle();
      expect(find.textContaining(aviso.substring(0, 40)), findsOneWidget);
    });
  });
}
