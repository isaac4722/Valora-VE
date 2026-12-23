// ─── v54 · Goldfish diario: la atribución honesta, el tope que por fin ────
// existe y el pulido AA de la cortina ─────────────────────────────────────
// Tests de la red de seguridad de la ronda v54 (hallazgos GF-A1…A-8, GF-B1…
// B-10 de las tres auditorías Goldfish de contexto fresco):
// · LISTA: en sala, el checkbox atribuye el NOMBRE real (no «Yo»); el
//   Cálculo Cashea respira en USD cuando la tasa de la divisa de cálculo
//   está muerta; el checkout marca «sin tasa» y avisa antes de guardar.
// · SALA: el tope de 120 ítems se impone de verdad (list_full), el modo
//   Servidor sin URL falla temprano con frase honesta (create y join) y
//   la invitación del deep link EXPIRA.
// · CUENTAS: la cuenta brasileña encabeza como BRASIL (el duplicado de la
//   UI se quedó atrás de la v53 D-4).
// · UNIRSE: la pista del PIN no pierde el dato («llevas 2 · son 3 o 4»).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/lista/cachea_sheet.dart' show showCacheaSheet;
import 'package:valorave/features/lista/checkout_modal.dart' show CheckoutModal;
import 'package:valorave/features/lista/lista_screen.dart' show ListaScreen;
import 'package:valorave/features/more/cuentas_screen.dart' show CuentasScreen;
import 'package:valorave/features/room/join_screen.dart'
    show JoinContext, JoinScreen;
import 'package:valorave/features/room/pin_emoji.dart' show kPinEmojis;
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';
import 'package:valorave/services/deep_link.dart' show SalaInviteRequest;
import 'package:valorave/state/app_state.dart' show ThemeController;
import 'package:valorave/widgets/ve/controls.dart' show VeCheckbox;

/// Enlace falso para pruebas de CONTROLADOR: graba lo enviado y permite
/// inyectar eventos de un par (el mismo patrón de room_test).
class _FakeRoomLink implements RoomLink {

  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  _FakeRoomLink(this.modeId);

  @override
  final String modeId;

  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  RoomStatus status = RoomStatus.disconnected;

  void setStatus(RoomStatus s) {
    status = s;
    _statuses.add(s);
  }

  void inject(String type, Map<String, dynamic> payload, [String fromId = '']) {
    _events.add(
      RoomEvent(type, {...payload, if (fromId.isNotEmpty) 'fromId': fromId}),
    );
  }

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    setStatus(RoomStatus.connected);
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
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {}

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {}

  void dispose() {
    _events.close();
    _statuses.close();
  }
}

AppStore _store({Map<String, double>? manualPairs}) => AppStore.withData(
  AppData(
    settings: const Settings(onboarded: true),
    manualPairRates: manualPairs ?? const {},
  ),
);

AppStore _storeConRates() {
  final s = _store();
  s.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
        'usdt-ves': RateEntry(rate: 41, updatedAt: DateTime(2026, 12, 15)),
      },
    ),
  );
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ─────────────────────────── LISTA · atribución y honestidad ─────────────

  group('v54 · Lista · la atribución y el checkout honestos', () {
    testWidgets('GF-A1: en sala, marcar atribuye el NOMBRE (no «Yo»)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConRates();
      store.addToCart(
        const CartItem(
          id: 'x',
          name: 'Café',
          quantity: 1,
          price: 2,
          currency: 'USD',
        ),
      );
      final room = RoomController(
        store,
        linkFactory: (_) => _FakeRoomLink('wifi'),
      );
      // En testWidgets el reloj es FALSO: el `Future.delayed(400 ms)` de
      // create() resuelve con pump, no con await directo (se cuelga).
      final creating = room.create(name: 'Isa');
      await tester.pump(const Duration(milliseconds: 450));
      await creating;
      expect(room.connected, isTrue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => ThemeController(),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ListaScreen(),
          ),
        ),
      );
      // pumpAndSettle NO sirve aquí: con la sala conectada el punto de
      // pulso del banner y los timers del controlador laten SIEMPRE.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // La fila del carrito vive bajo el pliegue (v59: aún más abajo —
      // el tope de gasto ahora guía DESDE ARRIBA de la lista): se baja
      // hasta ella. Sin «.first» en el finder del scroll: un .first sin
      // coincidencias construidas TRUENA en vez de esperar el scroll.
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byType(VeCheckbox),
        300,
        scrollable: scroll,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(VeCheckbox).first);
      await tester.pump();
      expect(store.cart.first.checked, isTrue);
      expect(
        store.cart.first.checkedBy,
        'Isa',
        reason: 'v54: en sala, «marcó Yo» no dice quién fue',
      );
      unawaited(room.leave());
      room.dispose();
    });

    testWidgets('GF-A2: Cashea respira en USD con la tasa de cálculo muerta', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConRates(); // ves-bcv · usdt-ves — SIN COP
      final ctx = store.contextOf(module: RateModule.calculator);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => showCacheaSheet(
                      context,
                      ref: ref,
                      // La divisa de cálculo es COP y su tasa está muerta:
                      // el total en COP es 0, pero el carrito tiene USD.
                      totalInCalc: 0,
                      calcCur: Currency.cop,
                      totalUsd: 12.5,
                      ctx: ctx,
                    ),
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
      // El bug: con totalInCalc = 0 la hoja decía «Agrega productos a la
      // lista para simular una compra» con el carrito LLENO.
      expect(find.textContaining('Agrega productos'), findsNothing);
      expect(find.textContaining('Total a pagar'), findsOneWidget);
      expect(find.textContaining('12,50'), findsWidgets);
    });

    testWidgets('GF-A3: el ítem sin tasa dice «sin tasa» y se AVISA', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConRates(); // sin tasa COP
      store.addToCart(
        const CartItem(
          id: 'c1',
          name: 'Café colombiano',
          quantity: 2,
          price: 5000,
          currency: 'COP',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            // El modal vive EN PRODUCCIÓN dentro de un sheet scrolleable —
            // aquí lo baña un SingleChildScrollView para no chocar con la
            // altura fija del body (el overflow real lo gobierna el sheet).
            home: const Scaffold(
              body: SingleChildScrollView(child: CheckoutModal()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // El bug: «0,00 USD» decorativo (§1.2) sin ninguna señal.
      expect(find.text('sin tasa'), findsWidgets);
      expect(find.textContaining('Sin tasa viva para COP'), findsOneWidget);
      expect(find.textContaining('0,00 USD'), findsNothing);
    });
  });

  // ─────────────────────────── SALA · tope y guard honesto ─────────────────

  group('v54 · Sala · el tope existe y el Servidor falla temprano', () {
    test(
      'GF-A5: el tope de 120 se impone (list_full) y no retransmite',
      () async {
        final linkH = _FakeRoomLink('wifi');
        final storeH = _store();
        for (var i = 0; i < kRoomListCap; i++) {
          storeH.addToCart(
            CartItem(
              id: 'h$i',
              name: 'H$i',
              quantity: 1,
              price: 1,
              currency: 'USD',
            ),
          );
        }
        final h = RoomController(storeH, linkFactory: (_) => linkH);
        await h.create(name: 'Isa');
        // El invitado pasa por la puerta (hello→miembro) antes de mutar.
        linkH.inject('hello', {'code': h.code, 'name': 'Ana'}, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));

        linkH.inject('item_add', {
          'item': {
            'id': 'g1a',
            'name': 'Queso',
            'quantity': 1,
            'price': 1,
            'currency': 'USD',
          },
          'byId': 'g1',
        }, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          storeH.cart.length,
          kRoomListCap,
          reason: 'el ítem 121 no entra al carrito de todos',
        );
        expect(
          linkH.sent.any(
            (m) =>
                m.type == 'room_error' &&
                m.to == 'g1' &&
                m.payload['reason'] == 'list_full',
          ),
          isTrue,
          reason: 'el invitado recibe el mensaje honesto que ya existía',
        );

        // Un reemplazo con 121 tampoco pasa.
        linkH.inject('list_replace', {
          'items': [
            for (var i = 0; i < kRoomListCap + 1; i++)
              {
                'id': 'r$i',
                'name': 'R$i',
                'quantity': 1,
                'price': 1,
                'currency': 'USD',
              },
          ],
          'byId': 'g1',
        }, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(storeH.cart.length, kRoomListCap);
        expect(
          linkH.sent
              .where(
                (m) =>
                    m.type == 'room_error' &&
                    m.to == 'g1' &&
                    m.payload['reason'] == 'list_full',
              )
              .length,
          2,
        );

        // Con sitio libre, el ítem del invitado entra normal.
        storeH.removeFromCart('h0');
        linkH.inject('item_add', {
          'item': {
            'id': 'g1b',
            'name': 'Pan',
            'quantity': 1,
            'price': 1,
            'currency': 'USD',
          },
          'byId': 'g1',
        }, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(storeH.cart.any((i) => i.id == 'g1b'), isTrue);
      },
    );

    test('GF-A7: Servidor sin URL falla TEMPRANO en create y join', () async {
      // La URL del servidor vive en prefs: con mock, setServerAddress pega.
      SharedPreferences.setMockInitialValues({});
      final store = _store();
      store.prefs = await SharedPreferences.getInstance();
      final room = RoomController(
        store,
        linkFactory: (_) => _FakeRoomLink('servidor'),
      );
      expect(
        await room.create(name: 'Isa', mode: RoomMode.servidor),
        'Pega la URL de tu servidor (host:puerto)',
      );
      expect(
        await room.join(name: 'Ana', code: 'ABC23456', mode: RoomMode.servidor),
        'Pega la URL de tu servidor (host:puerto)',
      );
      expect(room.status, RoomStatus.disconnected);

      // Con la URL puesta, el guard NO estorba: la sala se crea.
      room.setServerAddress('relay.midominio:3000');
      expect(await room.create(name: 'Isa', mode: RoomMode.servidor), isNull);
      expect(room.connected, isTrue);
      unawaited(room.leave());
      room.dispose();
    });

    test('GF-A8: la invitación del deep link EXPIRA (2 minutos)', () {
      const invite = SalaInvite(roomId: 'ROOMAB12');
      final now = DateTime.now();
      expect(
        SalaInviteRequest(invite, now).expired,
        isFalse,
        reason: 'recién llegada: llena el contexto',
      );
      expect(
        SalaInviteRequest(
          invite,
          now.subtract(const Duration(minutes: 3)),
        ).expired,
        isTrue,
        reason: 'el QR de ayer no llena el formulario de hoy',
      );
    });
  });

  // ─────────────────────────── CUENTAS · Brasil a la vista ─────────────────

  group('v54 · Cuentas · la cabecera de país no miente', () {
    testWidgets('GF-B1: la cuenta BR encabeza como BRASIL (no VENEZUELA)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _store();
      expect(
        store.addAccount(
          const PayAccount(
            id: 'br1',
            kind: PayAccountKind.transferencia,
            country: 'BR',
            bank: 'Nubank',
            number: '12345678901',
            docId: 'CPF 123.456.789-01',
            routing: '1234',
          ),
        ),
        isTrue,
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
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: CuentasScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // El bug: el switch de _CountryHeader no tenía caso 'BR' y la cuenta
      // brasileña encabezaba con «VENEZUELA» y bandera VE.
      expect(find.text('BRASIL'), findsOneWidget);
      expect(find.text('VENEZUELA'), findsNothing);
    });
  });

  // ─────────────────────────── UNIRSE · pista del PIN ──────────────────────

  group('v54 · Unirse · la pista del PIN no pierde el dato', () {
    testWidgets('GF-B4: «llevas N · son 3 o 4» al marcar emojis', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _store();
      final room = RoomController(store);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const JoinScreen(
              ctx: JoinContext(
                invite: SalaInvite(roomId: 'ROOMAB12', hasPin: true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Nombre + código completos → la pista pasa al PIN.
      await tester.enterText(find.byType(EditableText).first, 'Ana');
      await tester.enterText(find.byType(EditableText).at(1), 'COMPRA12');
      await tester.pump();
      expect(find.textContaining('Marca el PIN de emojis'), findsOneWidget);
      // Marca DOS emojis del pad: la pista cuenta lo que llevas.
      await tester.tap(find.text(kPinEmojis[0]).last);
      await tester.pump();
      await tester.tap(find.text(kPinEmojis[1]).last);
      await tester.pump();
      expect(
        find.text('Marca el PIN de emojis (llevas 2 · son 3 o 4)'),
        findsOneWidget,
        reason: 'v54: «faltan» a secas no decía cuántos llevabas',
      );
    });
  });
}
