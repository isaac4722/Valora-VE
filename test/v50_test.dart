/// Tests v50 (orden del dueño · paridad):
/// · Fuentes «Paralelo» retiradas (VES/EUR) — el mercado vive en USDT.
/// · Promedio NUEVO: el usuario elige los PUNTOS a promediar (no por API).
/// · Rebranding «Dólar BCV» + lectura facilitada (C.I · teléfono · banco
///   con su código de red bancaria) y concepto OPCIONAL del cobro.
/// · Teclado del Conversor respeta el cursor (inserta/borra EN el cursor).
/// · El generador de imágenes ofrece SOLO los tamaños estándar de compartir.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/banks_ve.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/state/app_state.dart';
import 'package:valorave/widgets/share_card.dart';
import 'package:valorave/widgets/ui.dart';
import 'package:valorave/providers/providers.dart';

void main() {
  group('v50 · lectura facilitada (fmtDocVe · fmtPhoneVe · fmtDigits4)', () {
    test('C.I legible: «V12345678» → «V-12.345.678»', () {
      expect(fmtDocVe('V12345678'), 'V-12.345.678');
      expect(fmtDocVe('E456789'), 'E-456.789');
      expect(fmtDocVe('12345678'), '12.345.678');
      expect(fmtDocVe('V-12.345.678'), 'V-12.345.678'); // idempotente
      expect(fmtDocVe(''), '');
    });

    test('Teléfono legible: «04141234567» → «0414-123 4567»', () {
      // v53: los 7 restantes viajan 3+4 con espacio — como lo pinta
      // cualquier app bancaria al confirmar la operación.
      expect(fmtPhoneVe('04141234567'), '0414-123 4567');
      expect(fmtPhoneVe('0412-123 4567'), '0412-123 4567'); // idempotente
      expect(fmtPhoneVe('02121234567'), '0212-123 4567');
      expect(fmtPhoneVe(''), '');
    });

    test('Cuentas largas agrupadas de 4 en 4; cortas intactas', () {
      expect(
        fmtAccountNumber('01020000000000000000', 'VE'),
        '0102 0000 0000 0000 0000',
      );
      expect(fmtAccountNumber('123456789', 'US'), '123456789'); // routing
      expect(
        fmtAccountNumber('032180001234567890', 'MX'),
        '0321 8000 1234 5678 90',
      );
    });

    test('docDisplay junta el TIPO elegido con el número', () {
      expect(docDisplay('VE', 'V', '12345678'), 'V-12.345.678');
      // Sin tipo (respaldo viejo): el prefijo del propio docId manda.
      expect(docDisplay('VE', '', 'V12345678'), 'V-12.345.678');
      expect(docDisplay('CO', 'CC', '1020304050'), 'CC 1.020.304.050');
      expect(docDisplay('MX', '', 'XAXX010101000'), 'XAXX010101000');
    });
  });

  group('v50 · códigos de la red bancaria (Pago Móvil)', () {
    test('cada banco VE lleva su código SUDEBAN verificado', () {
      // Muestra verificada contra la lista pública de Pago Móvil (BCV/IBP
      // 2025 · El Estímulo 21/10/2025 — ver kVkBankCodes).
      expect(kVkBankCodes['Banesco'], '0134');
      expect(kVkBankCodes['Mercantil'], '0105');
      expect(kVkBankCodes['Banco de Venezuela (BDV)'], '0102');
      expect(kVkBankCodes['Banco Provincial (BBVA)'], '0108');
      expect(kVkBankCodes['Banco Nacional de Crédito (BNC)'], '0191');
      expect(kVkBankCodes['N58 Banco'], '0178');
      expect(
        kVkBankCodes['Instituto Municipal de Crédito Popular (IMCP)'],
        '0601',
      );
      // El catálogo COMPLETO tiene código (27/27 — nada se inventa).
      for (final b in kVkBanks) {
        expect(kVkBankCodes, containsPair(b, anything), reason: b);
      }
      expect(bankWithCode('Banesco'), 'Banesco · 0134');
    });
  });

  group('v50 · PayAccount con tipo de documento y concepto', () {
    test('tryParse migra respaldos viejos derivando el tipo del docId', () {
      final ve = PayAccount.tryParse(const {
        'id': 'old',
        'kind': 'pagoMovil',
        'bank': 'Banesco',
        'docId': 'V12345678',
        'phone': '04141234567',
      });
      expect(ve!.docType, 'V');
      expect(ve.concept, '');
      final co = PayAccount.tryParse(const {
        'id': 'oldco',
        'kind': 'transferencia',
        'bank': 'Bancolombia',
        'number': '000123456789',
        'docId': '1020304050',
        'country': 'CO',
      });
      expect(co!.docType, 'CC');
    });

    test('round-trip conserva docType y concept', () {
      const a = PayAccount(
        id: 'x',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'E',
        docId: 'E12345678',
        phone: '04141234567',
        concept: 'Compra #1023',
      );
      final again = PayAccount.tryParse(
        Map<String, dynamic>.from(a.toJson()),
      )!;
      expect(again.docType, 'E');
      expect(again.concept, 'Compra #1023');
      // La línea del concepto viaja con el cobro cuando existe.
      expect(
        again.dataLines,
        contains(('Concepto', 'Compra #1023')),
      );
      // Y el banco con su código de red.
      expect(again.dataLines.first, ('Banco', 'Banesco · 0134'));
    });
  });

  group('v50 · Promedio con los PUNTOS que el usuario elige', () {
    test('parseAvgPoints: solo fuentes VES, sin duplicados, default honesto', () {
      expect(parseAvgPoints(['ves-bcv', 'usdt-ves']), ['ves-bcv', 'usdt-ves']);
      expect(parseAvgPoints(['ves-bcv', 'ves-bcv']), ['ves-bcv']);
      // Ids retirados o de otra divisa se purgan.
      expect(parseAvgPoints(['ves-parallel', 'cop-trm']), [
        'ves-bcv',
        'usdt-ves',
      ]);
      expect(parseAvgPoints(null), ['ves-bcv', 'usdt-ves']);
      expect(parseAvgPoints(<String>[]), ['ves-bcv', 'usdt-ves']);
    });

    test('Settings.fromJson lee avgPoints y purga el spikeWatch retirado', () {
      final s = Settings.fromJson(const {
        'avgPoints': ['usdt-ves', 'ves-manual'],
        'spikeWatch': ['ves-bcv', 'ves-parallel'],
      });
      expect(s.avgPoints, ['usdt-ves', 'ves-manual']);
      expect(s.spikeWatch, ['ves-bcv']);
      // v50: la meta «Paralelo» se retiró con su fuente — la clave vieja
      // simplemente se ignora (fromJson NUNCA lanza).
      expect(Settings.fromJson(const {
        'rateTargetAlerts': {'bcv': 900, 'parallel': 1000},
      }).targetBcv, 900);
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
            'usdt-ves': RateEntry(
              rate: 50,
              updatedAt: DateTime(2026, 12, 15),
            ),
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
            'usdt-ves': RateEntry(
              rate: 50,
              updatedAt: DateTime(2026, 12, 15),
            ),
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
}
