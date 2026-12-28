// ─── v65 · Red de seguridad de la ronda Goldfish diaria ─────────────────────
// 3 auditorías fresh-context → 19 hallazgos (1 ALTA escalada al dueño ·
// 9 MEDIA · 9 BAJA): 18 aplicados. Tests del libro honesto (GF-A1 metSince
// con precio 0), de la sala que ya no envía credenciales en claro (GF-A2
// hello por prueba HMAC · GF-A7 welcome fuera de handshake ignorado), del
// ciclo que obedece a la config (GF-A3), de una sola verdad de totales
// (GF-A6) y del kit que respira con Dynamic Type (G-B4). La cadena IME de
// la captura y el tope inmedible (G-B1 · GF-A5) se cubren por widget.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/analytics.dart' as an;
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/checkout_modal.dart' show cartTotals;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/widgets/app_router.dart' show buildRouter;
import 'package:valorave/widgets/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ── GF-A1 · el libro no siembra «0,00» ni metSince de mentira ─────────────
  group('v65 · GF-A1 · récord en 0 jamás es «bajo meta»', () {
    AppStore storeWithTarget() => AppStore.withData(
      AppData(
        settings: const Settings(onboarded: true),
        products: [
          Product(
            id: 'p1',
            name: 'Café',
            category: ProductCategory.otros,
            presentation: Presentation.unit,
            size: 1,
            createdAt: DateTime(2026, 12, 1),
            records: const [],
            targetPrice: 5,
          ),
        ],
      ),
    );

    test('addRecord con precio 0 no estampa metSince (antes mentía)', () {
      final store = storeWithTarget();
      store.addRecord(
        'p1',
        PriceRecord(
          id: '',
          price: 0,
          originalPrice: 0,
          currency: 'USD',
          quantity: 1,
          rate: 1,
          sourceId: 'prueba',
          date: DateTime(2026, 12, 22),
        ),
      );
      final p = store.products.first;
      expect(p.records.length, 1);
      // 0 < 5×(1−ε) era «bajo meta» decorativo — ahora no lo es (§1.2).
      expect(p.metSince, isNull);
    });

    test('control positivo: precio real bajo meta SÍ estampa metSince', () {
      final store = storeWithTarget();
      store.addRecord(
        'p1',
        PriceRecord(
          id: '',
          price: 3,
          originalPrice: 3,
          currency: 'USD',
          quantity: 1,
          rate: 1,
          sourceId: 'prueba',
          date: DateTime(2026, 12, 22),
        ),
      );
      expect(store.products.first.metSince, isNotNull);
    });
  });

  // ── GF-A6 · una sola verdad de totales (Decimal) ──────────────────────────
  group('v65 · GF-A6 · el cartTotals vivo es el motor exacto', () {
    test('delega en analytics: mismos totales y mapeo de divisas', () {
      final store = AppStore.withData(
        const AppData(settings: Settings(onboarded: true)),
      );
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 22)),
          },
        ),
      );
      final ctx = store.contextOf(module: RateModule.calculator);
      final cart = [
        CartItem(
          id: 'i1',
          name: 'Café',
          quantity: 2,
          price: 12.5,
          currency: 'VES',
        ),
        CartItem(
          id: 'i2',
          name: 'Pan',
          quantity: 1,
          price: 1.10,
          currency: 'USD',
        ),
        // Sin tasa (COP sin sembrar): no suma al USD, sí a su divisa.
        CartItem(
          id: 'i3',
          name: 'Arepa',
          quantity: 3,
          price: 2500,
          currency: 'COP',
        ),
      ];
      final live = cartTotals(cart, ctx);
      final exact = an.cartTotals(cart, (c) => ctx.unitsPerUSD(c) ?? 0);
      expect(live.usd, exact.totalUSD); // 2×12.5/40 + 1×1.10 = 1.725
      expect(live.units, exact.units);
      expect(live.byCurrency.length, exact.byCurrency.length);
      expect(live.byCurrency[Currency.ves], exact.byCurrency['VES']);
      expect(live.byCurrency[Currency.usd], exact.byCurrency['USD']);
      expect(live.byCurrency[Currency.cop], exact.byCurrency['COP']);
    });
  });

  // ── GF-A2/A7 · la unión manual ya no envía credenciales en claro ──────────
  group('v65 · GF-A2/A7 · hello por prueba HMAC y welcome con guard', () {
    late _LinkV65 link;
    late RoomController room;
    late AppStore store;

    Future<String?> joinManual() =>
        room.join(name: 'Ana', code: 'ABCD2345', mode: RoomMode.servidor);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final sp = await SharedPreferences.getInstance();
      store = AppStore.withData(
        const AppData(settings: Settings(onboarded: true)),
      );
      store.prefs = sp;
      // v54 (GF-A7): la URL del servidor vive en prefs (patrón room_test).
      await sp.setString('valorave.liveServerAddr', 'relay.test:3000');
      link = _LinkV65(resolved: 'room-xyz');
      room = RoomController(store, linkFactory: (_) => link);
    });

    test(
      'unión manual por código en Servidor: hello viaja como prueba',
      () async {
        final err = await joinManual();
        expect(err, isNull);
        // La identidad pública resuelta por el relay se ADOPTÓ — el hello
        // sale por la ruta HMAC (§6: el relay ve la prueba, no la credencial).
        expect(room.roomId, 'room-xyz');
        final hello = link.sent.firstWhere((e) => e.type == 'hello');
        expect(hello.payload.containsKey('code'), isFalse);
        expect(hello.payload.containsKey('pin'), isFalse);
        expect((hello.payload['proof'] as String).isNotEmpty, isTrue);
        expect(hello.payload['name'], 'Ana');
      },
    );

    test('welcome repetido fuera del handshake NO re-aplica la sala', () async {
      final err = await joinManual();
      expect(err, isNull);
      // Estado vivo del invitado: su propio ítem local.
      store.addToCart(
        const CartItem(
          id: 'local-1',
          name: 'Café propio',
          quantity: 1,
          price: 10,
          currency: 'USD',
        ),
      );
      // Un welcome tardío (eco/forjado) intenta reemplazar TODO.
      link.emit(
        RoomEvent('welcome', {
          'roomName': 'Otra sala',
          'roomId': 'room-otra',
          'you': 'p9',
          'yourRole': 'editor',
          'members': [
            {'id': 'mal1', 'name': 'Forjador', 'role': 'host'},
          ],
          'items': [
            {
              'id': 'f1',
              'name': 'Inyectado',
              'quantity': 1,
              'price': 999,
              'currency': 'USD',
            },
          ],
        }),
      );
      await Future<void>.delayed(Duration.zero);
      // El guard v65 lo ignora: la sala sigue siendo la que era (§6).
      expect(room.roomId, 'room-xyz');
      expect(room.roomName, 'Sala de Ana');
      expect(store.cart.map((c) => c.name), contains('Café propio'));
      expect(store.cart.map((c) => c.name), isNot(contains('Inyectado')));
    });
  });

  // ── GF-A3 · el ciclo de polling obedece a la config ───────────────────────
  group('v65 · GF-A3 · el latido re-arma con la config', () {
    testWidgets(
      'offline off → latido vivo; pollMinutes re-agenda; idle no revive',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = AppStore.withData(
          const AppData(settings: Settings(onboarded: true, autoRefresh: true)),
        );
        final poller = RatesPoller(
          store,
          NotificationsService(),
          AlertEngine(prefs),
        );
        addTearDown(poller.dispose);

        poller.startAuto();
        expect(poller.debugPollTimerActive, isTrue);

        // Modo offline ELEGIDO: el latido se apaga (no consulta APIs).
        store.setOfflineMode(true);
        expect(poller.debugPollTimerActive, isFalse);
        // Apagar el modo: el latido VUELVE sin esperar un flap (GF-A3).
        store.setOfflineMode(false);
        expect(poller.debugPollTimerActive, isTrue);
        // Cambiar el período: re-agenda sin morir.
        store.setPollMinutes(45);
        expect(poller.debugPollTimerActive, isTrue);
        // v23.3 intacto: pausado por idle/background NO revive con settings.
        poller.stopAuto();
        expect(poller.debugPollTimerActive, isFalse);
        store.setPollMinutes(30);
        expect(poller.debugPollTimerActive, isFalse);
        // ...y markActive re-arma con la config nueva.
        poller.markActive();
        expect(poller.debugPollTimerActive, isTrue);
        // Cierre limpio del test: el latido apagado (nada pendiente).
        poller.stopAuto();
        expect(poller.debugPollTimerActive, isFalse);
      },
    );
  });

  // ── G-B4 · el kit respira con Dynamic Type ────────────────────────────────
  group('v65 · G-B4 · stepper y chip se encogen antes de romper', () {
    Widget escala(double s, Widget child) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(s)),
        child: Scaffold(body: Center(child: child)),
      ),
    );

    testWidgets('VeStepper con 999 a textScale 2.0 no desborda', (
      tester,
    ) async {
      await tester.pumpWidget(
        escala(2.0, VeStepper(value: 999, min: 1, max: 999, onChanged: (_) {})),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('VeChip con rótulo largo a textScale 2.0 no desborda', (
      tester,
    ) async {
      await tester.pumpWidget(
        escala(
          2.0,
          Wrap(
            spacing: 8,
            children: [
              VeChip(
                active: true,
                onTap: () {},
                child: const Text('Peso (g · kg)'),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  // ── G-B1 · GF-A4 · GF-A5 · la captura de la Lista ─────────────────────────
  group(
    'v65 · captura de la Lista: cadena IME, tope de nombre y tope honesto',
    () {
      Future<(AppStore, SharedPreferences)> pumpLista(
        WidgetTester tester, {
        AppData? data,
      }) async {
        SharedPreferences.setMockInitialValues({'valorave.tour-done': true});
        final prefs = await SharedPreferences.getInstance();
        final store = AppStore.withData(
          data ?? const AppData(settings: Settings(onboarded: true)),
        );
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
                (ref) => RoomController(store, linkFactory: (_) => _LinkV65()),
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
        await tester.pump(const Duration(milliseconds: 400));
        return (store, prefs);
      }

      testWidgets('paste de 300 caracteres queda en el tope 200 (GF-A4)', (
        tester,
      ) async {
        await pumpLista(tester);
        await tester.enterText(
          find.byKey(const Key('lista-nombre')),
          'a' * 300,
        );
        final campo = tester.widget<VeInput>(
          find.byKey(const Key('lista-nombre')),
        );
        expect(campo.controller!.text.length, 200);
      });

      testWidgets(
        'Enter encadena Producto → Cant. → Precio → Tienda y agrega (G-B1)',
        (tester) async {
          final (store, _) = await pumpLista(tester);
          await tester.enterText(
            find.byKey(const Key('lista-nombre')),
            'Café pilado',
          );
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pump();
          expect(
            tester
                .widget<VeInput>(find.byKey(const Key('lista-cant')))
                .focusNode!
                .hasFocus,
            isTrue,
            reason: 'Enter en Producto salta a Cant.',
          );
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pump();
          await tester.enterText(
            find.byKey(const Key('lista-precio')),
            '12,50',
          );
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pump();
          expect(
            tester
                .widget<VeInput>(find.byKey(const Key('lista-tienda')))
                .focusNode!
                .hasFocus,
            isTrue,
            reason: 'Enter en Precio salta a Tienda (el selector de moneda queda fuera)',
          );
          // El último eslabón AGREGA (molde G-B7: tienda → crear).
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(store.cart.length, 1);
          expect(store.cart.first.name, 'Café pilado');
          // Y el foco vuelve al nombre para el siguiente ítem.
          expect(
            tester
                .widget<VeInput>(find.byKey(const Key('lista-nombre')))
                .focusNode!
                .hasFocus,
            isTrue,
          );
        },
      );

      testWidgets(
        'tope en divisa sin tasa: «No se pudo medir» se dice (GF-A5)',
        (tester) async {
          // v69: la sala SUBIÓ al tope y la captura bajó del pliegue del
          // 800×600 default — viewport ALTO para este test: la captura entera
          // nace a la vista (la semántica de scrollUntilVisible no entra al
          // juego y el tap del botón no puede caer fuera del render root).
          tester.view.physicalSize = const Size(800, 1600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final (store, _) = await pumpLista(
            tester,
            data: const AppData(
              settings: Settings(onboarded: true),
              budget: Budget(amount: 100, currency: 'EUR'),
            ),
          );
          // Tablero vacío: EUR (el TOPE) no tiene tasa viva → antes entraba
          // mudo y el pop-up del §9 quedaba desactivado.
          await tester.enterText(find.byKey(const Key('lista-nombre')), 'Café');
          await tester.enterText(find.byKey(const Key('lista-precio')), '5');
          await tester.tap(find.text('Agregar a la lista'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('No se pudo medir el tope'), findsOneWidget);
          // Cancelar no agrega (las tres salidas honestas del v63 GF-A4).
          await tester.tap(find.text('Cancelar'));
          await tester.pump(const Duration(milliseconds: 200));
          expect(store.cart, isEmpty);
          // «Agregar igual» sí agrega, pero JAMÁS mide (el panel muestra «—»).
          await tester.tap(find.text('Agregar a la lista'));
          await tester.pump(const Duration(milliseconds: 200));
          await tester.tap(find.text('Agregar igual'));
          await tester.pump(const Duration(milliseconds: 200));
          expect(store.cart.length, 1);
        },
      );
    },
  );
}

/// ── Enlace falso de v65 (mismo seam que room_test.dart) ─────────────────────
/// Resuelve identidad pública opcional (GF-A2: el relay devuelve `room` en
/// el ack) y graba lo enviado; al recibir `hello` contesta `welcome` como
/// el anfitrión real (estrella del protocolo).
class _LinkV65 implements RoomLink {
  _LinkV65({this.resolved = ''});

  /// Identidad pública que el «relay» devuelve en el ack (GF-A2).
  final String resolved;
  final sent = <RoomEvent>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();
  RoomStatus _status = RoomStatus.disconnected;

  @override
  String get modeId => 'servidor';
  @override
  RoomStatus get status => _status;
  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;
  // v65 (GF-A2): los fakes resuelven SOLO si el escenario lo pide.
  @override
  String get resolvedRoomId => resolved;

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    _status = RoomStatus.connected;
    _statuses.add(_status);
  }

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    _status = RoomStatus.connected;
    _statuses.add(_status);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    sent.add(RoomEvent(type, payload));
    if (type == 'hello') {
      // El anfitrión responde con la sala completa (estrella §6).
      emit(
        RoomEvent('welcome', {
          'roomName': 'Sala de Ana',
          'roomId': resolved.isNotEmpty ? resolved : 'room-fake',
          'you': 'p1',
          'yourRole': 'editor',
          'members': [
            {'id': 'host1', 'name': 'Anfitrión', 'role': 'host'},
          ],
          'items': const [],
        }),
      );
    }
  }

  @override
  Future<void> sendTo(String id, String type, Map<String, dynamic> payload) =>
      send(type, payload);

  @override
  Future<void> disconnect() async {
    _status = RoomStatus.disconnected;
    _statuses.add(_status);
  }

  void emit(RoomEvent ev) => _events.add(ev);
}
