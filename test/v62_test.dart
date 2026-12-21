// ─── v62 · Red de seguridad de la ronda Goldfish diaria ─────────────────────
// 3 auditorías fresh-context → 22 hallazgos aplicables (0 ALTA · 11 MEDIA ·
// 11 BAJA). Los fixes de lógica PURA van con su test (GF-A3 cop-avg por
// operandos, GF-A5 pago sin tasa en USD); los de flujo del checkout con
// test de widget (GF-A4 homónimo al libro · GF-A1 vuelto/reparto honestos
// sin tasa viva); los de GUI/AA los verifica el gate visual (goldens +
// VLM) y analyze (G1-G10); los de docs son de repositorio (D1-D6).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/checkout_modal.dart'
    show CheckoutModal, CheckoutModalState;
import 'package:valorave/providers/providers.dart';

AppStore _store() => AppStore.withData(
  AppData(settings: const Settings(onboarded: true)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ───────────── GF-A3 · cop-avg por operandos (> 0), como ves-avg ──────────
  group('v62 · GF-A3 · cop-avg cuenta operandos, no exige ambos', () {
    test('TRM viva + mercado caído → cop-avg = TRM (un solo operando)', () {
      final store = _store();
      store.setRateBoard(
        RateBoard(
          sources: {
            'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 12, 20)),
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      final ctx = store.contextOf();
      expect(ctx.rate('cop-avg'), 4000);
      // La vía del usuario: seleccionar «Promedio» de COP convive.
      store.setRateSource(Currency.cop, 'cop-avg');
      expect(ctx.activeRate(Currency.cop), 4000);
    });

    test('TRM + mercado vivos → promedio de ambos (regla 4 intacta)', () {
      final store = _store();
      store.setRateBoard(
        RateBoard(
          sources: {
            'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 12, 20)),
            'cop-market':
                RateEntry(rate: 4200, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      expect(store.contextOf().rate('cop-avg'), 4100);
    });

    test('sin operandos vivos → no hay cop-avg (jamás inventa)', () {
      final store = _store();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      expect(store.contextOf().rate('cop-avg'), 0);
    });
  });

  // ───────────── GF-A5 · pago en moneda sin tasa NO es USD crudo ────────────
  group('v62 · GF-A5 · paidUSD no suma el crudo como USD', () {
    test('legado COP sin paidTotalUSD → cuenta el total de la compra', () {
      final p = Purchase(
        id: 'p1',
        date: DateTime(2026, 12, 20),
        items: const [],
        totalUSD: 20,
        totalBS: 800,
        rate: 40,
        paidTotal: 50, // 50 COP crudos
        paidCurrency: 'COP',
      );
      // Antes: devolvía 50 «USD» inventados; ahora el total real de la compra.
      expect(p.paidUSD, 20);
    });

    test('legado VES conserva su conversión con la tasa de la compra', () {
      final p = Purchase(
        id: 'p2',
        date: DateTime(2026, 12, 20),
        items: const [],
        totalUSD: 20,
        totalBS: 800,
        rate: 40,
        paidTotal: 40000,
        paidCurrency: 'VES',
      );
      expect(p.paidUSD, 1000);
    });

    test('normalizado moderno manda (paidTotalUSD presente)', () {
      final p = Purchase(
        id: 'p3',
        date: DateTime(2026, 12, 20),
        items: const [],
        totalUSD: 20,
        totalBS: 800,
        rate: 40,
        paidTotal: 30,
        paidTotalUSD: 30,
        paidCurrency: 'USD',
      );
      expect(p.paidUSD, 30);
    });
  });

  // ───────── GF-A4 · el renglón homónimo llega al libro de precios ─────────
  testWidgets(
    'v62 · GF-A4: dos líneas homónimas con precio distinto → 2 registros',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _store();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      // El carrito solo fusiona renglones con precio IGUAL: mismo nombre,
      // precios distintos conviven — antes la segunda observación moría.
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café',
          quantity: 1,
          price: 100,
          currency: 'VES',
        ),
      );
      store.addToCart(
        const CartItem(
          id: 'c2',
          name: 'Café',
          quantity: 2,
          price: 120,
          currency: 'VES',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<CheckoutModalState>(
        find.byType(CheckoutModal),
      );
      await state.confirmAndClose();
      await tester.pumpAndSettle();

      final cafe = store.products.where((p) => p.name == 'Café').toList();
      expect(cafe.length, 1, reason: 'un solo producto para ambos renglones');
      expect(
        cafe.first.records.length,
        2,
        reason: 'la segunda observación entra como récord, no se descarta',
      );
      final precios = cafe.first.records.map((r) => r.price).toList()..sort();
      expect(precios[0], closeTo(2.5, 0.001)); // 100 / 40
      expect(precios[1], closeTo(3.0, 0.001)); // 120 / 40
      expect(store.cart, isEmpty);
    },
  );

  // ───── GF-A1 · vuelto y reparto honestos sin tasa de cálculo viva ────────
  testWidgets(
    'v62 · GF-A1: divisa de cálculo sin tasa → aviso honesto, cero cifras falsas',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      // Tablero VACÍO: la divisa de cálculo (VES por defecto) no tiene tasa.
      final store = _store();
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café',
          quantity: 1,
          price: 100,
          currency: 'USD',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Vuelto: aviso honesto en vez de «Vuelto: 0,00» verde.
      expect(
        find.textContaining('el vuelto no se calcula'),
        findsOneWidget,
      );
      expect(find.textContaining('Vuelto:'), findsNothing);
      expect(find.textContaining('Total a cubrir:'), findsNothing);
      // Reparto: respira en USD (patrón v54 de Cashea), nunca «0,00 Bs».
      expect(find.textContaining('reparto en USD'), findsOneWidget);
      expect(find.textContaining('Cada quien:'), findsOneWidget);
      // Ni el héroe ni el hint del pago muestran «VES 0,00» decorativo.
      expect(find.textContaining('VES 0,00'), findsNothing);
      expect(find.textContaining('VES sin tasa'), findsOneWidget);
    },
  );

  // ── GF-A1 · borde (Goldfish final): la CAUSA honesta es la tasa ──────────
  testWidgets(
    'v62 · GF-A1 borde: VES viva con ítem COP caído → el vuelto NO acusa a VES',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _store();
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 20)),
          },
        ),
      );
      // La divisa de cálculo (VES) está VIVA; el ítem está en COP caído —
      // el total en Bs queda 0 por los ítems, no por la divisa de cálculo.
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café colombiano',
          quantity: 1,
          price: 5000,
          currency: 'COP',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // La causa falsa ya no existe: el vuelto sigue operativo y la causa
      // real la dice el aviso de ítems (patrón v56, como el héroe).
      expect(
        find.textContaining('Sin tasa viva para VES'),
        findsNothing,
      );
      expect(find.textContaining('Total a cubrir:'), findsOneWidget);
      expect(find.textContaining('Sin tasa viva para COP'), findsOneWidget);
      // El «VES 0,00» del héroe y del hint es VERDAD aquí (nada convierte
      // a Bs) y el aviso de ítems explica la causa — no es el 0,00
      // decorativo del fix.
      expect(find.textContaining('VES 0,00'), findsWidgets);
    },
  );
}
