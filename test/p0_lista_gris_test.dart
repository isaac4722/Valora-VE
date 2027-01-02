/// Fase P0 · pantalla gris al agregar el 1.er ítem en Lista: reproducir
/// en rojo con un widget test que monta ListaScreen sobre un store FRESCO
/// (sin tablero — primer arranque, offline-first: las tasas llegan de la
/// red después) y agrega un ítem (hasCart false→true). El contrato: ningún
/// ErrorWidget — `takeException()` null.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/providers/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/widgets/app_router.dart' show buildRouter;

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
  testWidgets('P0 · agregar el 1.er ítem con tablero VACÍO no rompe la pantalla', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Primer arranque honesto: AppData vacío, sin tasas todavía (la app
    // offline-first pinta vacío y refresca cuando haya conectividad).
    final store = AppStore.withData(const AppData());
    await tester.pumpWidget(_host(const ListaScreen(), store));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'arranque sin carrito sano');

    // Captura el primer ítem por los campos anclados por Key (patrón de la
    // suite): hasCart pasa de false a true.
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
    // EL punto del test: ningún ErrorWidget/pantalla gris.
    expect(tester.takeException(), isNull, reason: 'agregar el 1.er ítem no rompe la pantalla');
    // Y el carrito pinta el ítem con su total.
    expect(find.text('Café'), findsOneWidget);
  });

  testWidgets('P0 · vía la app REAL (router + shell): mismo contrato', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // Instalación fresca con onboarding ya pasado y SIN tasas (offline
    // honesto): la app real pinta la Lista vacía y espera red.
    final store = AppStore.withData(
      const AppData(settings: Settings(onboarded: true)),
    );
    final router = buildRouter(store: store);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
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
    router.go('/lista');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(store.cart, hasLength(1));
    expect(
      tester.takeException(),
      isNull,
      reason: 'agregar el 1.er ítem por la app real no rompe la pantalla',
    );
    expect(find.text('Café'), findsOneWidget);
  });

  testWidgets('P0 · texto GRANDE (textScale 2.0): el héroe y el tope se encogen, no rompen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);

    // El único defecto REAL reproducible en Lista con evidencia (traza):
    // con texto grande (accesibilidad) el Row del héroe «TOTAL DE LA
    // COMPRA · N ítems» (lista_screen.dart:599) y el Row de acción del
    // tope (MoneyField + moneda + Fijar tope, :1614) desbordaban 254 y
    // 69 px — la pantalla quedaba rota justo al agregar el 1.er ítem.
    final store = AppStore.withData(const AppData());
    await tester.pumpWidget(_host(const ListaScreen(), store));
    await tester.pumpAndSettle();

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
    expect(
      tester.takeException(),
      isNull,
      reason: 'texto grande: encogerse antes que romper (canon G-B4)',
    );
    // A texto grande el bloque del ítem queda bajo el pliegue: se baja
    // hasta él y ahí sí debe existir (la fila se construyó sin romper).
    await tester.scrollUntilVisible(
      find.text('Café'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text('Café'), findsOneWidget);
  });
}
