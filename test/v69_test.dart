/// Tests de la ronda v69 — los cinco pedidos del dueño:
///
/// 1 · ESPACIO LEVE: la barra pegadiza respeta UN respiro (6 px) sobre la
///     barra de tabs — ni pegada ni banda muerta (guardián adaptado en
///     gui_correcta_test: 18 ≤ hueco ≤ 28).
/// 2 · LISTA · SALA AL TOPE: el banner de la sala nace DEBAJO del título
///     y SOBRE el héroe del total (orden: «ubica el apartado de sala al
///     tope debajo del título»).
/// 3 · LISTA · ÍTEMS EN BLOQUES: cada ítem es una tarjeta con el nombre
///     COMPLETO y TODOS los atajos a la vista — incluido ELIMINAR directo
///     (basura) sin pasar por la hoja de edición.
/// 4 · HEADERS UNIFICADOS: el título de 30 px de cada rama del shell nace
///     al MISMO tope (Lista · Productos · Historial · Ajustes) — el
///     eyebrow MÁS ▸ del v60 desplazaba el título ~19 px.
/// 5 · ALTA SIN TIENDA: «Agregar producto» ya no muestra el input de
///     tienda (no es obligatorio) — el primer precio nace sin tienda y el
///     desglose por tienda del checkout queda intacto.
/// 6 · AJUSTES REDISEÑADO: solo preferencias — Respaldo es módulo propio
///     de «Más» y Acerca de desaparece (duplicado de Actualizaciones y
///     Privacidad, que ya viven en «Más»).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/features/more/more_screen.dart';
import 'package:valorave/features/products/product_sheet.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/widgets/app_router.dart' show buildRouter;
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

AppStore _storeConTablero() {
  final store = AppStore.withData(const AppData());
  store.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 25)),
        'usdt-ves': RateEntry(rate: 44, updatedAt: DateTime(2026, 12, 25)),
      },
    ),
  );
  return store;
}

Widget _host(Widget home, AppStore store) {
  return ProviderScope(
    overrides: [
      appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
      themeControllerProvider.overrideWith(
        (ref) => ThemeController(),
        disposeNotifier: false,
      ),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: home),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v69 · Lista: la sala al tope, debajo del título', () {
    testWidgets('el banner de la sala nace sobre el héroe del total', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTablero();
      await tester.pumpWidget(_host(const ListaScreen(), store));
      await tester.pumpAndSettle();

      final titulo = tester.getTopLeft(find.text('Lista de compras')).dy;
      final sala = tester.getTopLeft(find.text('Sala en vivo')).dy;
      final heroe = tester
          .getTopLeft(find.byKey(const Key('lista-hero-total')))
          .dy;
      expect(
        titulo,
        lessThan(sala),
        reason: 'la sala nace DEBAJO del título (orden del dueño)',
      );
      expect(
        sala,
        lessThan(heroe),
        reason: 'v69: la sala SUBE al tope — vive sobre el héroe del total',
      );
    });
  });

  group('v69 · Lista: ítems en BLOQUES con todos los atajos', () {
    testWidgets('nombre completo + basura y lápiz visibles; eliminar quita', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTablero();
      await tester.pumpWidget(_host(const ListaScreen(), store));
      await tester.pumpAndSettle();

      // Captura un ítem (campos anclados por Key, como el resto de la suite).
      await tester.enterText(find.byKey(const Key('lista-nombre')), 'Café');
      await tester.pump();
      await tester.enterText(find.byKey(const Key('lista-precio')), '40');
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Agregar a la lista'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Agregar a la lista'));
      await tester.pumpAndSettle();
      expect(store.cart, hasLength(1));
      // El input se limpia: find.text('Café') queda inequívoco (el valor
      // tecleado podría coincidir también con el propio EditableText).
      await tester.enterText(find.byKey(const Key('lista-nombre')), '');
      await tester.pump();

      // v69: el bloque del ítem — el nombre a la vista, sin recorte…
      expect(find.text('Café'), findsOneWidget);
      // …y TODOS los atajos visibles: eliminar (basura) y editar (lápiz).
      final basura = find.byIcon(LucideIcons.trash);
      await tester.scrollUntilVisible(
        basura,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(basura, findsOneWidget, reason: 'atajo de ELIMINAR visible');
      expect(
        find.byIcon(LucideIcons.penLine),
        findsOneWidget,
        reason: 'atajo de EDITAR visible',
      );

      // El atajo de eliminar quita el ítem SIN pasar por la hoja.
      await tester.tap(basura);
      await tester.pumpAndSettle();
      expect(store.cart, isEmpty, reason: 'la basura elimina el ítem directo');
      // El estado vacío puede quedar bajo el pliegue del ListView perezoso:
      // se baja hasta él antes de afirmarlo.
      await tester.scrollUntilVisible(
        find.text('Lista vacía'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Lista vacía'), findsOneWidget);
    });
  });

  group('v69 · Headers unificados: el mismo tamaño y el mismo tope', () {
    testWidgets('Lista · Productos · Historial · Ajustes nacen al ras', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({'valorave.tour-done': true});
      final prefs = await SharedPreferences.getInstance();
      final store = AppStore.withData(
        const AppData(settings: Settings(onboarded: true)),
      );
      // v69: sin banner de salud — el poller lo despliega ASÍNCRONO entre
      // ruta y ruta y desplaza el tope del título a mitad de animación
      // (+14 px medido en CI). Offline true lo apaga de determinista y el
      // tope se mide ESTABLE en las cuatro ramas.
      store.setOfflineMode(true);
      final theme = ThemeController();
      final router = buildRouter(store: store);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => theme,
              disposeNotifier: false,
            ),
            ratesPollerProvider.overrideWith(
              (ref) => RatesPoller(
                store,
                NotificationsService(),
                AlertEngine(prefs),
              ),
              disposeNotifier: false,
            ),
            roomControllerProvider.overrideWith(
              (ref) => RoomController(store),
              disposeNotifier: false,
            ),
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            routerConfig: router,
          ),
        ),
      );

      // v69: el título de 30 px de CADA rama del shell nace al mismo tope.
      final topes = <String, double>{};
      for (final (path, titulo) in const [
        ('/lista', 'Lista de compras'),
        ('/productos', 'Productos'),
        ('/historial', 'Historial'),
        ('/ajustes', 'Ajustes'),
      ]) {
        router.go(path);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        final f = find.text(titulo);
        expect(f, findsOneWidget, reason: 'el título vive en $path');
        topes[path] = tester.getTopLeft(f).dy;
      }
      final lista = topes['/lista']!;
      expect(
        topes['/productos'],
        closeTo(lista, 0.5),
        reason: 'Productos: mismo tamaño y lugar que Lista',
      );
      expect(
        topes['/historial'],
        closeTo(lista, 0.5),
        reason: 'Historial: mismo tamaño y lugar que Lista',
      );
      expect(
        topes['/ajustes'],
        closeTo(lista, 0.5),
        reason: 'Ajustes: mismo tamaño y lugar que Lista',
      );
    });
  });

  group('v69 · Agregar producto: SIN input de tienda', () {
    testWidgets('el alta no muestra el campo y crea sin tienda', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTablero();
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(
                  onPressed: () => showNewProductSheet(ctx),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
          store,
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo producto'), findsOneWidget);

      // v69 (orden del dueño): el input de tienda YA NO sale en el alta.
      expect(find.text('Tienda (opcional)'), findsNothing);

      // El alta sigue funcionando: nombre + primer precio (campos en orden:
      // nombre · código · tamaño · precio) → Crear.
      await tester.enterText(find.byType(TextField).at(0), 'Arroz');
      await tester.enterText(find.byType(TextField).at(3), '500');
      await tester.tap(find.text('Crear producto'));
      await tester.pumpAndSettle();

      expect(store.products, hasLength(1));
      expect(store.products.single.records, hasLength(1));
      // El primer precio nace SIN tienda — el indicador de tiendas del
      // checkout (desglose «Sin tienda») queda intacto en su sitio.
      expect(store.products.single.records.single.store, isNull);
    });
  });

  group('v69 · Ajustes rediseñado: Respaldo es módulo propio de «Más»', () {
    testWidgets('el hub «Más» ofrece Respaldo como módulo', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTablero();
      await tester.pumpWidget(_host(const MoreScreen(), store));
      await tester.pumpAndSettle();
      expect(
        find.text('Respaldo'),
        findsOneWidget,
        reason: 'v69: el respaldo vive en «Más», ya no en Ajustes',
      );
      expect(find.text('Ajustes'), findsOneWidget);
    });
  });
}
