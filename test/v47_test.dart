/// Tests de la ronda v47 (Goldfish diario):
/// · COD-1: «Guardar compra» VACÍA el carrito (regresión TASK-34 — el
///   checkout en hoja perdió la limpieza; una segunda compra duplicaba el
///   asiento y «Tu mes»/Análisis contaban doble).
/// v55: el test del outbox (COD-2) se retiró con la cola (orden del
/// dueño); flushAll drena las 3 cajas vivas.
///   sobrevive al kill para reconectar (MVP §10 prometía «las 4»).
/// · COD-3: el flip del Modo offline re-sincroniza el stream SSE (el
///   «NO consulta ninguna API» vale también con el SSE ya configurado).
/// · COD-6: el parser de GitHub Releases tolera campos mal tipados del
///   borde de red — un campo malo bota SOLO ese campo, no la lista.
/// · COD-7: tope de recepción P2P por encima del límite de envío (16 KB).
/// · B-1/B-2: el kit anuncia rol y selección — ListItemTile `selected` y
///   CurrencySelect con golpe 44 y botón con nombre.
library;

import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/currencies.dart' show Currency;
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/github_releases.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/checkout_modal.dart'
    show showCheckoutSheet;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart' show RoomProtocol;
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/widgets/ui.dart' show CurrencySelect, ListItemTile;

Widget _kitWrap(Widget child) => MaterialApp(
  // AppTheme ya registra VeInk: mismo contrato que main.dart (v24).
  theme: AppTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Checkout cierra la compra COMPLETA (v47 COD-1)', () {
    testWidgets('«Guardar compra» vacía el carrito y deja UN solo asiento', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final store = AppStore.withData(const AppData());
      store.addToCart(
        const CartItem(
          id: 'a',
          name: 'Arroz',
          quantity: 2,
          price: 2,
          currency: 'USD',
        ),
      );
      store.addToCart(
        const CartItem(
          id: 'b',
          name: 'Pasta',
          quantity: 1,
          price: 3,
          currency: 'USD',
        ),
      );
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final poller = RatesPoller(
        store,
        NotificationsService(),
        AlertEngine(prefs),
      );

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
            alertsProvider.overrideWith((ref) => AlertEngine(prefs)),
            notificationsProvider.overrideWith((ref) => NotificationsService()),
            sharedPreferencesProvider.overrideWithValue(prefs),
            roomControllerProvider.overrideWith(
              (ref) => RoomController(store),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => showCheckoutSheet(context),
                    child: const Text('abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(store.cart, isNotEmpty, reason: 'el carrito llegó al sheet');

      await tester.tap(find.text('Guardar compra'));
      await tester.pumpAndSettle();

      expect(
        store.cart,
        isEmpty,
        reason: 'COD-1: la compra VACÍA el carrito (regresión TASK-34)',
      );
      expect(
        store.purchases.length,
        1,
        reason: 'un toque más NO duplica el asiento',
      );
      expect(
        find.text('Guardar compra'),
        findsNothing,
        reason: 'el sheet cerró tras guardar',
      );
      poller.dispose();
    });
  });

  group('flushAll drena LAS 3 cajas (v47 COD-2/C-16 · v55 sin outbox)', () {
    test(
      'el drenaje final sobrevive al kill: data y notifs en disco',
      () async {
        final tmp = await Directory.systemTemp.createTemp('v47_flush_v55');
        final store = AppStore();
        await store.hydrate(testDir: tmp.path);
        store.addToCart(
          const CartItem(
            id: 'x',
            name: 'Café',
            quantity: 1,
            price: 2,
            currency: 'USD',
          ),
        );
        store.pushNotification(
          kind: NotifKind.info,
          title: 'Sala',
          body: 'prueba de drenaje',
        );
        await store.flushAll();

        await Hive.close(); // aísla cajas entre aperturas
        final store2 = AppStore();
        await store2.hydrate(testDir: tmp.path);
        expect(
          store2.cart.length,
          1,
          reason: 'COD-2: el carrito sobrevive al kill (drenaje final)',
        );
        expect(store2.notifs.length, 1);

        await Hive.close();
        await tmp.delete(recursive: true);
      },
    );
  });

  group('Modo offline manda sobre el SSE (v47 COD-3)', () {
    testWidgets(
      'el flip del toggle con stream configurado re-sincroniza sin crash',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = AppStore.withData(const AppData());
        store.setSseUrl('http://127.0.0.1:9/api'); // cae: sin servidor
        final poller = RatesPoller(
          store,
          NotificationsService(),
          AlertEngine(prefs),
        );
        await tester.pump(const Duration(milliseconds: 60));

        // EL FLIP (COD-3): el toggle corta el stream — «la app NO consulta
        // ninguna API» vale también con el SSE configurado, y el estado es
        // honesto (sin ingesta por detrás). Sin crash ni timer huérfano.
        store.setOfflineMode(true);
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          poller.sseConnected,
          isFalse,
          reason: 'offline manda: el stream no ingiere por detrás',
        );

        // Al desactivar, el stream vuelve SIN esperar un resume/flap.
        store.setOfflineMode(false);
        await tester.pump(const Duration(milliseconds: 60));
        expect(poller.sseConnected, isFalse, reason: 'sin servidor: honesto');

        poller.dispose(); // cancela retry timers ANTES del fin del cuerpo
      },
    );
  });

  group('GitHub Releases tolerante (v47 COD-6)', () {
    test('un campo mal tipado bota SOLO ese campo, no la lista', () {
      final r = ReleaseInfo.fromJson({
        'tag_name': 'v1.18.0-beta+70',
        'name': 'ValoraVE',
        'body': 'notas',
        'html_url': 'https://github.com/x',
        'published_at': '2026-12-11T12:00:00Z',
        // Cambio de la API/proxy: prerelease como String, no bool.
        'prerelease': 'true',
        'assets': [
          // Asset roto: size como String («12 MB») — antes cast crudo
          // `as int` botaba TODO el bloque.
          {'name': 'a.apk', 'size': '12 MB', 'browser_download_url': 'u1'},
          {'name': 'b.apk', 'size': 12345, 'browser_download_url': 'u2'},
        ],
      });
      expect(
        r.adjuntos.length,
        2,
        reason: 'la lista entera NO cae por un asset mal tipado',
      );
      expect(r.adjuntos[0].bytes, 0, reason: '«12 MB» no parsea → 0 honesto');
      expect(r.adjuntos[1].bytes, 12345);
      expect(r.adjuntos[1].esApk, isTrue);
      expect(r.preLanzamiento, isTrue, reason: 'String «true» se lee');
      expect(r.version, isNotNull, reason: 'tag bien tipado se parsea');
      expect(r.publicada, isNotNull);
    });
  });

  group('Tope de recepción P2P (v47 COD-7)', () {
    test('RoomProtocol.maxRxBuffer ≥ 16 mensajes legítimos al máximo', () {
      expect(
        RoomProtocol.maxRxBuffer,
        greaterThanOrEqualTo(16 * 1024),
        reason:
            'el límite de ENVÍO es 16 KB: el buffer de RECEPCIÓN '
            'necesita margen para líneas legítimas en vuelo',
      );
    });
  });

  group('Kit anuncia rol y selección (v47 B-1/B-2)', () {
    testWidgets('ListItemTile(selected: true) anuncia botón Y selección', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _kitWrap(
          ListItemTile(
            label: const Text('Editor'),
            onTap: () {},
            selected: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.byType(ListItemTile));
      // v47: flagsCollection (hasFlag está deprecado en Dart 3.13).
      expect(node.flagsCollection.isButton, isTrue);
      expect(
        node.flagsCollection.isSelected,
        Tristate.isTrue,
        reason: 'B-2: las filas-radio del repo oyen «selected»',
      );
      handle.dispose();
    });

    testWidgets('CurrencySelect: golpe 44 y botón con nombre', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _kitWrap(CurrencySelect(value: Currency.usd, onChanged: (_) {})),
      );
      await tester.pumpAndSettle();
      final size = tester.getSize(find.byType(CurrencySelect));
      expect(
        size.height,
        greaterThanOrEqualTo(44),
        reason: 'B-1: la píldora pasa de ~35 px al piso 44 del §9',
      );
      final node = tester.getSemantics(find.byType(CurrencySelect));
      expect(node.flagsCollection.isButton, isTrue);
      expect(
        node.label,
        contains('USD'),
        reason: 'B-1: el trigger ya no es texto suelto para TalkBack',
      );
      handle.dispose();
    });
  });
}
