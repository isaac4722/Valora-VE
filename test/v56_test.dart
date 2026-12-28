/// Tests de la ronda v56 (Goldfish diario sobre el cierre v55):
/// 1. tabEfectiva — el resalto de «Más» tras el shell de 4 pestañas (el
///    clamp viejo de 5 dejaba Productos/Historial/Ajustes sin tab activo).
/// 2. validarTasaPropia — el alta de tasas propias ya NO guarda en silencio.
/// 3. merge honesto en el borde del tope (8 tasas / 4 cuentas).
/// 4. Lista honesta — el héroe dice «sin tasa» y avisa con el conteo de
///    ítems por divisa (el patrón GF-A3 de v54 llegaba al checkout, no al
///    héroe de la Lista).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart' show AppTheme;
import 'package:valorave/data/backup.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/features/settings/settings_screen.dart'
    show validarTasaPropia;
import 'package:valorave/features/shell/main_shell.dart' show tabEfectiva;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';

AppStore _storeCon({
  required Map<String, RateEntry> fuentes,
  List<CartItem> cart = const [],
  Settings settings = const Settings(onboarded: true),
}) {
  final ahora = DateTime.now();
  return AppStore.withData(
    AppData(
      board: RateBoard(
        sources: fuentes,
        providers: const ['ve.dolarapi.com'],
        lastUpdate: ahora,
        fetchedAt: ahora,
      ),
      cart: cart,
      settings: settings,
    ),
  );
}

Future<void> _pumpLista(WidgetTester tester, AppStore store) async {
  SharedPreferences.setMockInitialValues({'valorave.tour-done': true});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        themeControllerProvider.overrideWith(
          (ref) => ThemeController(),
          disposeNotifier: false,
        ),
        ratesPollerProvider.overrideWith(
          (ref) =>
              RatesPoller(store, NotificationsService(), AlertEngine(prefs)),
          disposeNotifier: false,
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        roomControllerProvider.overrideWith(
          (ref) => RoomController(store),
          disposeNotifier: false,
        ),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const ListaScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('v56 · tabEfectiva (resalto de «Más» con el shell de 4 pestañas)', () {
    test('las 4 pestañas propias se resaltan tal cual', () {
      expect(tabEfectiva(0), 0);
      expect(tabEfectiva(1), 1);
      expect(tabEfectiva(2), 2);
      expect(tabEfectiva(3), 3);
    });
    test('Productos · Historial · Ajustes caen a «Más» (índice 3)', () {
      expect(tabEfectiva(4), 3);
      expect(tabEfectiva(5), 3);
      expect(tabEfectiva(6), 3);
    });
  });

  group(
    'v56 · validarTasaPropia (el alta de tasa ya no guarda en silencio)',
    () {
      final existentes = [CustomRate(id: 'r1', name: 'Zelle', bsPerUsd: 250)];
      test('nombre vacío o demasiado largo', () {
        expect(validarTasaPropia('  ', 100, existentes), isNotNull);
        expect(validarTasaPropia('x' * 19, 100, existentes), isNotNull);
      });
      test('valor <= 0 o no finito', () {
        expect(validarTasaPropia('Binance', 0, existentes), isNotNull);
        expect(validarTasaPropia('Binance', -5, existentes), isNotNull);
        expect(validarTasaPropia('Binance', double.nan, existentes), isNotNull);
      });
      test('duplicada case-insensitive', () {
        expect(
          validarTasaPropia('zelle', 100, existentes),
          contains('ese nombre'),
        );
      });
      test('tope de 8 con mensaje que dice qué hacer', () {
        final llenas = List.generate(
          8,
          (i) => CustomRate(id: 'i$i', name: 'T$i', bsPerUsd: 1 + i.toDouble()),
        );
        expect(validarTasaPropia('Nueva', 10, llenas), contains('retira una'));
      });
      test('válida → null (el alta procede)', () {
        expect(validarTasaPropia('Binance', 120.5, existentes), isNull);
      });
    },
  );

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

  group('v56 · Lista honesta (héroe y avisos de tasas faltantes)', () {
    testWidgets(
      'GF-A2: divisa de cálculo muerta con carrito → «sin tasa», no «0,00»',
      (tester) async {
        final store = _storeCon(
          fuentes: {
            'ves-bcv': RateEntry(rate: 36.5, updatedAt: DateTime.now()),
          },
          cart: [
            const CartItem(
              id: 'c1',
              name: 'Café colombiano',
              quantity: 1,
              price: 8000,
              currency: 'COP',
            ),
          ],
          settings: const Settings(onboarded: true, calcCurrency: 'COP'),
        );
        await _pumpLista(tester, store);
        expect(find.text('sin tasa'), findsOneWidget);
        // Las filas del carrito y sus avisos viven bajo el pliegue del
        // ListView perezoso: se baja a ellos antes de exigir el aviso.
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        expect(
          find.textContaining(
            'Sin tasa viva para COP: 1 ítem no suma al total.',
          ),
          findsOneWidget,
        );
      },
    );
    testWidgets(
      'GF-A2b: cálculo vivo con ítem sin tasa → el héroe suma y el aviso cuenta',
      (tester) async {
        final store = _storeCon(
          fuentes: {
            'ves-bcv': RateEntry(rate: 36.5, updatedAt: DateTime.now()),
          },
          cart: [
            const CartItem(
              id: 'c1',
              name: 'Café colombiano',
              quantity: 1,
              price: 8000,
              currency: 'COP',
            ),
            const CartItem(
              id: 'c2',
              name: 'Arroz',
              quantity: 2,
              price: 2,
              currency: 'USD',
            ),
          ],
        );
        await _pumpLista(tester, store);
        // El cálculo está vivo (VES con tasa): el héroe NO dice «sin tasa».
        expect(find.text('sin tasa'), findsNothing);
        // Pero el ítem COP sin tasa SE AVISA con su conteo (antes el total
        // lo omitía en silencio en la Lista) — bajo el pliegue del ListView.
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pump();
        expect(
          find.textContaining(
            'Sin tasa viva para COP: 1 ítem no suma al total.',
          ),
          findsOneWidget,
        );
      },
    );
    testWidgets(
      'regresión v56: carrito vacío → héroe «0,00» honesto y SIN aviso falso',
      (tester) async {
        final store = _storeCon(
          fuentes: {
            'ves-bcv': RateEntry(rate: 36.5, updatedAt: DateTime.now()),
          },
          settings: const Settings(onboarded: true, calcCurrency: 'COP'),
        );
        await _pumpLista(tester, store);
        // Sin carrito no hay «sin tasa» en el héroe: el cero ES honesto.
        expect(find.text('sin tasa'), findsNothing);
        // Y ningún aviso de ítems sin tasa (el bloque vive en la rama con
        // carrito — el v54 ya lo tenía así y se conserva).
        expect(find.textContaining('Sin tasa viva'), findsNothing);
      },
    );
  });
}
