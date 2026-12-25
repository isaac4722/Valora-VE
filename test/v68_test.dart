// ─── v68 · Red de seguridad de la ronda Goldfish diaria ─────────────────────
// 3 auditorías fresh-context sobre el hot v67 (HEAD 1de6624). Tests de los
// fixes que tocan datos/GUI: GF-A1 el ciclo de vida de controllers de
// diálogos/hojas (el dispose corre al desmontarse la ruta de verdad, no en
// el pop — VeDisposeOwner en kit), GF-A4 metSince reevaluado al editar el
// récord (el estado «bajo meta» ya no queda rancio), GF-B13 banner de
// salud en vivo y GF-B12 error del alta de precio en vivo (TalkBack). Los
// de docs son de repositorio (GF-C10/C11); Nearby (GF-A2) necesita radio
// real y se verifica por código — patrón del GF-A4 v67.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/products/product_sheet.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/widgets/ui.dart';

AppStore _store() => AppStore.withData(
  AppData(settings: const Settings(onboarded: true)),
);

Future<void> pumpFicha(
  WidgetTester tester,
  AppStore store,
  String productId,
) async {
  // v68 (GF-A4): la reevaluación de metas tras editar/borrar lee
  // alertsProvider → sharedPreferencesProvider (en la app real lo carga
  // main() antes del primer frame). El test inyecta la instancia mock.
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        sharedPreferencesProvider.overrideWith((ref) => prefs),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ─── GF-A1 · el dispose corre al desmontarse la ruta, no en el pop ────────
  // El future de showDialog resuelve ANTES de la animación de salida: el
  // molde viejo disponía ahí y el TextField se reconstruía cada frame con
  // un controller muerto («used after being disposed» en debug; oyentes
  // perdidos en release). VeDisposeOwner desplaza el dispose al desmonte
  // real — mismo diagnóstico del GF-A2b v67, ahora para los 5 gemelos.
  testWidgets(
    'v68 · GF-A1: VeDisposeOwner dispone al desmonte de la ruta, no en el pop',
    (tester) async {
      var disposed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(
                  onPressed: () => showDialog<void>(
                    context: ctx,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('propietario'),
                      content: VeDisposeOwner(
                        onDispose: () => disposed = true,
                        child: const TextField(),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx),
                          child: const Text('cerrar'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(disposed, isFalse, reason: 'el diálogo sigue montado');

      await tester.tap(find.text('cerrar'));
      // El future resuelve en el pop; la animación de salida aún corre y el
      // TextField sigue vivo. Aquí es donde el molde viejo disponía (bug).
      await tester.pump();
      expect(
        disposed,
        isFalse,
        reason: 'el controller sigue vivo durante la animación de salida',
      );

      await tester.pumpAndSettle();
      expect(
        disposed,
        isTrue,
        reason: 'el dispose corre cuando la ruta se desmonta de verdad',
      );
    },
  );

  // ─── GF-A4 · metSince reevaluado al editar el récord ──────────────────────
  // updateRecord no reestampa metSince: un récord editado hacia ARRIBA de
  // la meta dejaba el estado «bajo meta» rancio toda la sesión (el único
  // sanador era el alta o la tarea horaria de WorkManager). La edición
  // ahora reevalúa con el mismo camino del 2º plano.
  testWidgets(
    'v68 · GF-A4: récord bajo meta (5) editado a 15 rearma metSince',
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
          price: 5,
          originalPrice: 5,
          currency: 'USD',
          quantity: 1,
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026, 12, 20),
        ),
      );
      // Estado previo: meta fijada sobre precios existentes y el «bajo
      // meta» activo (setTarget limpia — el estampado va después).
      store.setTarget('p1', 10);
      store.setMetSince('p1', DateTime(2026, 12, 20));
      expect(store.products.first.metSince, isNotNull);

      await pumpFicha(tester, store, 'p1');

      // Editar el récord vigente hacia ARRIBA de la meta (diálogo real).
      final fila = find.textContaining('20-dic-2026 · Sin tienda').last;
      await tester.ensureVisible(fila);
      await tester.pumpAndSettle();
      await tester.tap(fila);
      await tester.pumpAndSettle();
      expect(find.text('Editar registro'), findsOneWidget);
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
        '15',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      final p = store.products.first;
      expect(p.records.first.price, 15, reason: 'la edición se aplicó');
      expect(
        p.metSince,
        isNull,
        reason: 'metSince rearmado: el vigente volvió a subir por encima '
            'de la meta (checkProductTargets tras updateRecord)',
      );
    },
  );

  // ─── GF-B13 · el banner de salud se anuncia en vivo ───────────────────────
  // El aviso de honestidad de datos (§5) vive sobre TODAS las tabs y su
  // mensaje conmuta dinámicamente; para TalkBack no existía.
  testWidgets(
    'v68 · GF-B13: RateHealthBanner anuncia su mensaje con liveRegion',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: RateHealthBanner(stale: true)),
        ),
      );
      final node = tester.getSemantics(
        find.text('Las tasas no se actualizan desde hace más de 15 min'),
      );
      expect(
        node.flagsCollection.isLiveRegion,
        isTrue,
        reason: 'el banner entra y cambia EN VIVO (WCAG 4.1.3)',
      );
    },
  );

  // ─── GF-B12 · el error del alta de precio se anuncia en vivo ──────────────
  // _priceError es el error del formulario «Registrar precio»; sus dos
  // gemelos del mismo archivo ya lo llevaban (B3 v61, GF-B2 v67).
  testWidgets(
    'v68 · GF-B12: «Ingresa un precio mayor que 0» es liveRegion',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _store();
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
        null,
      );
      await pumpFicha(tester, store, 'p2');

      final btn = find.widgetWithText(VeBtn, 'Registrar precio');
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();

      final node = tester.getSemantics(
        find.text('Ingresa un precio mayor que 0'),
      );
      expect(
        node.flagsCollection.isLiveRegion,
        isTrue,
        reason: 'el error entra dinámicamente y TalkBack lo oye',
      );
    },
  );
}
