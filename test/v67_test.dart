// ─── v67 · Red de seguridad de la ronda Goldfish diaria ─────────────────────
// 3 auditorías fresh-context sobre la v62, rebasadas a la v66 (las rondas
// v63-v66 de la otra sesión cerraron 4 de los 24 ítems; los 20 restantes se
// aplican aquí). Tests de los fixes que tocan dinero/datos: GF-A1 guard de
// reentrada del checkout (el doble toque duplicaba la compra) y GF-A2/A2b
// edición de récord que pisaba el USD normalizado con el crudo de la divisa
// (con el diálogo dueño de sus controllers). Los de GUI/AA los verifica el
// gate visual (goldens + VLM) y analyze (B2-B10); los de docs son de
// repositorio (C1-C9).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/checkout_modal.dart'
    show CheckoutModal, CheckoutModalState;
import 'package:valorave/features/products/product_sheet.dart';
import 'package:valorave/providers/providers.dart';

AppStore _store() => AppStore.withData(
  AppData(settings: const Settings(onboarded: true)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ─── GF-A1 · el doble toque en «Guardar compra» NO duplica la compra ──────
  testWidgets(
    'v67 · GF-A1: confirmAndClose dos veces en la ventana del guard → 1 compra',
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
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café',
          quantity: 1,
          price: 100,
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
      // Doble toque: la segunda llamada entra MIENTRAS la primera está
      // pendiente (el botón sigue en pantalla durante el await del cierre
      // de sala). Antes del guard ambas pasadas corrían _save() con el
      // snapshot _cart aún lleno: 2 compras + productos duplicados.
      final primera = state.confirmAndClose();
      await state.confirmAndClose();
      await tester.pumpAndSettle();
      await primera;

      expect(store.purchases.length, 1, reason: 'UNA sola compra');
      expect(
        store.products.where((p) => p.name == 'Café').length,
        1,
        reason: 'UN solo producto en el libro',
      );
      expect(store.cart, isEmpty);
    },
  );

  // ─── GF-A2 · editar récord: el crudo NO pisa el USD normalizado ───────────
  Future<void> pumpFicha(
    WidgetTester tester,
    AppStore store,
    String productId,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(child: ProductSheet(productId: productId)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'v67 · GF-A2: récord VES 100 editado a «150» → priceUSD 3,75 (150/40)',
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
      store.addProduct(
        Product(
          id: 'p1',
          name: 'Café',
          category: ProductCategory.alimentos,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026, 12, 20),
          records: const [],
        ),
        PriceRecord(
          id: 'r1',
          price: 2.5, // 100 VES / 40 — USD normalizado
          originalPrice: 100,
          currency: 'VES',
          quantity: 1,
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026, 12, 20),
        ),
      );
      await pumpFicha(tester, store, 'p1');

      // Abrir el diálogo de edición desde la fila del récord (el «pagó»
      // del héroe de la cifra vigente también contiene la palabra — la
      // fila del libro es la última; asegurar visibilidad en la ficha
      // larga antes del toque).
      final fila = find.textContaining('pagó').last;
      await tester.ensureVisible(fila);
      await tester.pumpAndSettle();
      await tester.tap(fila);
      await tester.pumpAndSettle();
      // Diálogo de edición abierto.
      expect(find.text('Editar registro'), findsOneWidget);
      // Los TextField de la FICHA están antes en el árbol — apuntar al del
      // diálogo (precio es el primero dentro del AlertDialog).
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ).first,
        '150',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      final r = store.products.first.records.first;
      expect(r.price, closeTo(3.75, 0.001),
          reason: 'price sigue siendo USD normalizado (150 / 40)');
      expect(r.originalPrice, 150,
          reason: 'el crudo tal cual se pagó queda en originalPrice');
    },
  );

  testWidgets(
    'v67 · GF-A2: récord USD editado conserva la identidad (crudo = USD)',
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
      store.addProduct(
        Product(
          id: 'p2',
          name: 'Cereal',
          category: ProductCategory.alimentos,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026, 12, 20),
          records: const [],
        ),
        PriceRecord(
          id: 'r1',
          price: 5,
          originalPrice: 5,
          currency: 'USD',
          quantity: 1,
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026, 12, 20),
        ),
      );
      await pumpFicha(tester, store, 'p2');

      final filaUsd = find.textContaining('20-dic-2026 · Sin tienda').last;
      await tester.ensureVisible(filaUsd);
      await tester.pumpAndSettle();
      await tester.tap(filaUsd);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ).first,
        '7',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      final r = store.products.first.records.first;
      expect(r.price, 7, reason: 'USD es identidad: crudo = normalizado');
      expect(r.originalPrice, 7);
    },
  );
}
