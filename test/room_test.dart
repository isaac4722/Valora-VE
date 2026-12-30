/// ─── Tests de la sala P2P (v19.0 · reescrita desde 0) ───────────────────────
/// El seam RoomLink permite probar TODO el protocolo sin red ni
/// plataforma: un enlace falso graba lo enviado y deja inyectar lo que
/// llega. Se cubre: crear (host), unirse (hello→welcome), el bug histórico
/// del rol ambiguo (un host NUNCA arranca como descubridor), gobierno de
/// roles, cierre, caída del anfitrión y las reglas del protocolo.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/features/room/pin_emoji.dart';
import 'package:valorave/features/room/code_cells.dart';
import 'package:valorave/features/room/join_screen.dart';
import 'package:valorave/features/room/room_screen.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart'
    show RatesPoller, ThemeController;
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/services/nearby_hub.dart';
import 'package:valorave/services/alerts.dart' show AlertEngine;
import 'package:valorave/providers/app_state.dart'
    show ThemeController, RatesPoller;
import 'package:valorave/features/room/create_screen.dart';
import 'package:valorave/services/deep_link.dart'
    show SalaInviteRequest, salaInviteRequest;
import 'package:valorave/widgets/ui.dart' show VeInput, VeBtn;
import 'package:valorave/features/lista/lista_screen.dart' show ListaScreen;
import 'package:valorave/features/more/cuentas_screen.dart' show CuentasScreen;
import 'package:valorave/features/room/join_screen.dart'
    show JoinContext, JoinScreen;
import 'package:valorave/data/board.dart';
import 'package:valorave/widgets/ui.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/widgets/app_router.dart' show buildRouter;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/features/room/sala_viva.dart';
import 'package:valorave/core/banks_ve.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/features/settings/settings_screen.dart'
    show accountSoftWarnings;
import 'package:valorave/features/lista/item_editor.dart';
import 'package:valorave/features/rates/rate_sheet.dart' show kAvgPointIds;

/// Enlace falso: implementa el SEAM tal cual — el controlador no sabe que
/// no hay radio de por medio.
class FakeLink implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  FakeLink(this.modeId);

  @override
  final String modeId;

  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  RoomStatus status = RoomStatus.disconnected;

  bool hostStarted = false;
  bool dialed = false;
  String? lastDialedCode;
  String? lastDialedRoomId; // v40 (COD-1): la identidad de la invitación

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  void setStatus(RoomStatus s) {
    status = s;
    _statuses.add(s);
  }

  /// Simula la llegada de un mensaje de un par (con fromId).
  void inject(String type, Map<String, dynamic> payload, [String fromId = '']) {
    _events.add(
      RoomEvent(type, {...payload, if (fromId.isNotEmpty) 'fromId': fromId}),
    );
  }

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    hostStarted = true;
    lastDialedCode = roomCode; // el código real viaja al anuncio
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
    dialed = true;
    lastDialedCode = roomCode;
    lastDialedRoomId = roomId; // v40 (COD-1)
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    sent.add((to: '*', type: type, payload: payload));
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {
    setStatus(RoomStatus.disconnected);
  }
}

AppStore _store() => AppStore.withData(const AppData());

/// v54 (GF-A7): los releos por Servidor entran con el guard de URL viva —
/// los tests pegan su relay de mentira en prefs (en producción el usuario
/// lo pega en el hub).
Future<AppStore> _storeConServidor() async {
  final store = _store();
  SharedPreferences.setMockInitialValues({});
  final sp = await SharedPreferences.getInstance();
  store.prefs = sp;
  await sp.setString('valorave.liveServerAddr', 'relay.test:3000');
  return store;
}

/// Enlace que SIEMPRE muere al arrancar como anfitrión (serverStart false
/// estilo BT) — para probar que create() jamás declara victoria (COD-3).
class _DeadLink extends FakeLink {
  _DeadLink() : super('wifi');

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    hostStarted = true;
    setStatus(RoomStatus.error);
  }
}

void main() {
  group('RoomProtocol · reglas del servidor (§6)', () {
    test('código de 8 caracteres alfanuméricos (A-Z 0-9, v39)', () {
      final code = RoomProtocol.newCode((max) => 3);
      expect(code, hasLength(8));
      expect(code, 'DDDDDDDD'); // (max)=>3 → siempre el 4.º símbolo
      expect(RegExp('^[A-Z0-9]{8}\$').hasMatch(code), isTrue);
      // Validador: EXACTO 8, solo A-Z 0-9.
      expect(RoomProtocol.isValidCode('AB12CD34'), isTrue);
      expect(RoomProtocol.isValidCode('ab12cd34'), isFalse); // minúsculas no
      expect(RoomProtocol.isValidCode('AB12CD3'), isFalse); // 7 corto
      expect(RoomProtocol.isValidCode('AB12CD345'), isFalse); // 9 largo
      expect(RoomProtocol.isValidCode('AB12CD3-'), isFalse); // símbolo no
      expect(RoomProtocol.isValidCode(''), isFalse);
    });

    test('límite de payload 16 KB', () {
      expect(RoomProtocol.tooLarge({'x': 'a' * 1024}), isFalse);
      expect(RoomProtocol.tooLarge({'x': 'a' * (16 * 1024)}), isTrue);
    });

    test('cleanName ≤24 y nunca vacío', () {
      expect(RoomProtocol.cleanName('  '), 'Comprador');
      expect(RoomProtocol.cleanName('a' * 40), hasLength(24));
    });

    test('sanitizeItem: qty 1–999, price≥0, moneda 3 mayúsculas', () {
      final ok = RoomProtocol.sanitizeItem({
        'id': 'i1',
        'name': 'Café',
        'quantity': 2,
        'price': 3.5,
        'currency': 'USD',
      }, 'me');
      expect(ok, isNotNull);
      expect(
        RoomProtocol.sanitizeItem({
          'id': 'i1',
          'name': 'X',
          'quantity': 0,
          'price': 1,
          'currency': 'USD',
        }, 'me'),
        isNull,
      );
      expect(
        RoomProtocol.sanitizeItem({
          'id': 'i1',
          'name': 'X',
          'quantity': 1,
          'price': 1,
          'currency': 'usd',
        }, 'me'),
        isNull,
      );
    });

    test('mensajes humanos de error', () {
      expect(RoomProtocol.errorMessage('not_found'), 'No existe esa sala');
      expect(RoomProtocol.errorMessage('host_lost'), 'Se perdió al anfitrión');
      expect(
        RoomProtocol.errorMessage('permissions'),
        contains('permiso de Bluetooth/Nearby'),
      );
      // Fase 4: los motivos de radio BT ('bt_timeout' y familia) se
      // retiraron con el transporte — un reason desconocido cae al
      // prefijo honesto, jamás a un mensaje que mienta el origen.
      expect(RoomProtocol.errorMessage('reason_nuevo'), 'Error: reason_nuevo');
      // C1-b: el relay con RELAY_TOKEN rechaza el create sin API key —
      // el reason llega traducido a humano (no al prefijo crudo).
      expect(
        RoomProtocol.errorMessage('unauthorized'),
        contains('API key'),
      );
    });

    test('RoomMember: rol con round-trip y default editor', () {
      final m = RoomMember.fromMap(RoomMember(id: 'g1', name: 'Ana').toMap());
      expect(m.role, 'editor');
      expect(m.id, 'g1');
    });
  });

  group('RoomController · protocolo hello→welcome (enlace falso)', () {
    test(
      'crear: el enlace arranca como ANFITRIÓN con su código real',
      () async {
        final link = FakeLink('cerca');
        final c = RoomController(_store(), linkFactory: (_) => link);
        final err = await c.create(
          name: 'Isa',
          roomName: 'Compras',
          isPublic: true,
        );
        expect(err, isNull, reason: 'crear no debe fallar');
        expect(c.connected, isTrue);
        expect(c.code, hasLength(8));
        expect(c.isHost, isTrue);
        expect(c.myRole, 'host');
        // EL bug histórico: el host debe anunciar (startHost), NUNCA descubrir.
        expect(
          link.hostStarted,
          isTrue,
          reason: 'el host NO puede arrancar como descubridor',
        );
        expect(link.dialed, isFalse);
        expect(
          link.lastDialedCode,
          c.code,
          reason: 'el anuncio lleva el código real',
        );
        expect(c.visibleMembers.first.role, 'host');
        await c.leave();
      },
    );

    test('unirse: hello→welcome y SOLO entonces conectado', () async {
      final link = FakeLink('cerca');
      final c = RoomController(_store(), linkFactory: (_) => link);
      final future = c.join(name: 'Ana', code: 'ABC23456');
      // El join NO resuelve hasta que el anfitrión conteste welcome.
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(c.connected, isFalse);
      // El hello salió con código y nombre.
      expect(link.sent.any((m) => m.type == 'hello' && m.to == '*'), isTrue);
      // El anfitrión responde: welcome con identidad y estado completo.
      link.inject('welcome', {
        'code': 'ABC23456',
        'roomName': 'Compras',
        'you': 'g7',
        'yourRole': 'editor',
        'members': [
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
        ],
        'items': <dynamic>[],
      });
      final err = await future;
      expect(err, isNull);
      expect(c.connected, isTrue);
      expect(c.myId, 'g7');
      expect(c.roomName, 'Compras');
      expect(c.isHost, isFalse);
      expect(c.visibleMembers.length, 1); // el anfitrión
      await c.leave();
    });

    test(
      'unirse a una sala equivocada: error humano, sin sala fantasma',
      () async {
        final link = FakeLink('cerca');
        final c = RoomController(_store(), linkFactory: (_) => link);
        final future = c.join(name: 'Ana', code: 'ZZZ99999');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link.inject('room_error', {'reason': 'not_found'});
        final err = await future;
        expect(err, 'No existe esa sala');
        expect(c.connected, isFalse);
        expect(c.status, RoomStatus.disconnected);
      },
    );

    test('anfitrión: hello válido → welcome + members al resto', () async {
      final link = FakeLink('wifi');
      final c = RoomController(_store(), linkFactory: (_) => link);
      await c.create(name: 'Isa');
      link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // welcome 1:1 al nuevo.
      final welcome = link.sent.firstWhere((m) => m.type == 'welcome');
      expect(welcome.to, 'g1');
      expect(welcome.payload['you'], 'g1');
      expect(welcome.payload['yourRole'], 'editor');
      expect((welcome.payload['members'] as List).length, 2); // host + Ana
      // members difundido al resto (aquí nadie más: broadcast vacío).
      expect(c.visibleMembers.length, 2);
      // hello con código incorrecto → not_found 1:1, sala intacta.
      link.inject('hello', {'code': 'OTRO9999', 'name': 'X'}, 'g2');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        link.sent.any(
          (m) => m.type == 'room_error' && m.payload['reason'] == 'not_found',
        ),
        isTrue,
      );
      expect(c.visibleMembers.length, 2);
      await c.leave();
    });

    test(
      'roles: viewer no toca la lista; your_role cambia en caliente',
      () async {
        final link = FakeLink('cerca');
        final c = RoomController(_store(), linkFactory: (_) => link);
        final future = c.join(name: 'Ana', code: 'ABC23456');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link.inject('welcome', {
          'code': 'ABC23456',
          'you': 'g1',
          'yourRole': 'editor',
          'members': <dynamic>[],
          'items': <dynamic>[],
        });
        await future;
        expect(c.isViewer, isFalse);
        // El anfitrión lo degrada a observador (el evento llega por el stream:
        // se espera un microtask antes de afirmar).
        link.inject('your_role', {'role': 'viewer'});
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.isViewer, isTrue);
        await c.leave();
      },
    );

    test(
      'rangos v39: el anfitrión asigna co-propietario; your_role lo anuncia',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(_store(), linkFactory: (_) => link);
        await c.create(name: 'Isa');
        // Entran Ana y Beto (Beto recibe el cambio difundido).
        link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
        link.inject('hello', {'code': c.code, 'name': 'Beto'}, 'g2');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // El anfitrión asciende a Ana a co-propietaria.
        await c.setMemberRole('g1', 'coprop');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // La miembro quedó con el rango y su your_role viajó 1:1.
        expect(c.visibleMembers.length, 3);
        final ana = c.visibleMembers.firstWhere((m) => m.id == 'g1');
        expect(ana.role, 'coprop');
        final yr = link.sent.firstWhere(
          (m) => m.type == 'your_role' && m.to == 'g1',
        );
        expect(yr.payload['role'], 'coprop');
        // Y el cambio se difundió al resto.
        expect(link.sent.any((m) => m.type == 'role_change'), isTrue);
        await c.leave();
      },
    );

    test(
      'rangos v39: rol inválido se ignora (solo editor/viewer/coprop)',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(_store(), linkFactory: (_) => link);
        await c.create(name: 'Isa');
        link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await c.setMemberRole('g1', 'admin');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final ana = c.visibleMembers.firstWhere((m) => m.id == 'g1');
        expect(ana.role, 'editor'); // sin cambio: rango desconocido
        await c.leave();
      },
    );

    test(
      'cierre del anfitrión: room_closed llega y el invitado se va',
      () async {
        final link = FakeLink('cerca');
        final c = RoomController(_store(), linkFactory: (_) => link);
        final future = c.join(name: 'Ana', code: 'ABC23456');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link.inject('welcome', {
          'code': 'ABC23456',
          'you': 'g1',
          'yourRole': 'editor',
          'members': <dynamic>[],
          'items': <dynamic>[],
        });
        await future;
        expect(c.connected, isTrue);
        link.inject('room_closed', {'reason': 'purchase'});
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.connected, isFalse);
        expect(c.lastError, contains('compra'));
      },
    );

    test('caída del anfitrión (host_lost): salida honesta, no limbo', () async {
      final link = FakeLink('bt');
      final c = RoomController(_store(), linkFactory: (_) => link);
      final future = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('welcome', {
        'code': 'ABC23456',
        'you': 'g1',
        'yourRole': 'editor',
        'members': <dynamic>[],
        'items': <dynamic>[],
      });
      await future;
      expect(c.connected, isTrue);
      // El enlace muere (watchdog del hub).
      link.setStatus(RoomStatus.error);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.connected, isFalse);
      expect(c.lastError, 'Se perdió al anfitrión');
    });

    test('gobierno: kick y cambio de rol del anfitrión', () async {
      final link = FakeLink('wifi');
      final c = RoomController(_store(), linkFactory: (_) => link);
      await c.create(name: 'Isa');
      link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
      link.inject('hello', {'code': c.code, 'name': 'Beto'}, 'g2');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.visibleMembers.length, 3); // host + Ana + Beto
      // Rol: your_role 1:1 al afectado, role_change al RESTO.
      await c.setMemberRole('g1', 'viewer');
      expect(
        link.sent.any((m) => m.type == 'your_role' && m.to == 'g1'),
        isTrue,
      );
      expect(
        link.sent.any((m) => m.type == 'role_change' && m.to == 'g2'),
        isTrue,
      );
      // Kick: solo al afectado; el resto sigue.
      await c.kickMember('g1');
      expect(link.sent.any((m) => m.type == 'kicked' && m.to == 'g1'), isTrue);
      expect(c.visibleMembers.length, 2); // host + Beto
      await c.leave();
    });
  });

  group('RoomEvent / RoomStatus', () {
    test('fromMap usa el campo type', () {
      final e = RoomEvent.fromMap({'type': 'ping', 'x': 1});
      expect(e.type, 'ping');
      expect(e.payload['x'], 1);
    });
  });

  group('CodeCells · entrada del código (v39)', () {
    testWidgets('teclado directo: mayúsculas, solo A-Z 0-9, tope 8', (
      tester,
    ) async {
      final ctrl = TextEditingController();
      var completed = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: CodeCells(
                controller: ctrl,
                onCompleted: () => completed++,
              ),
            ),
          ),
        ),
      );

      // Escribir directo del teclado: minúsculas → MAYÚSCULAS.
      await tester.enterText(find.byType(TextField), 'ab12cd34');
      await tester.pump();
      expect(ctrl.text, 'AB12CD34');
      expect(completed, 1); // completó los 8 exactos

      // 9 caracteres: el 9.º no entra (mínimo y máximo 8).
      await tester.enterText(find.byType(TextField), 'AB12CD345');
      await tester.pump();
      expect(ctrl.text, hasLength(8));

      // Símbolos y espacios filtrados: solo queda el alfanumérico.
      await tester.enterText(find.byType(TextField), 'ab-1 2cd3');
      await tester.pump();
      expect(ctrl.text, 'AB12CD3');

      // Las 8 celdas existen y pintan cada carácter.
      expect(find.byType(AnimatedContainer), findsNWidgets(8));
      ctrl.dispose();
    });
  });

  group('Salas cercanas (UI del hub · v52 · prototipo del dueño)', () {
    // v52: el escaneo es EXPLÍCITO — el radar y su búsqueda viven en la
    // tarjeta SALAS CERCANAS del hub (la búsqueda del panel CREAR se
    // retiró con el lobby v39). Modo servidor: la radio no existe en el
    // test y los anuncios entran por el seam.
    final lobbyScroll = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final searchField = find.byKey(const Key('lobby-cercanas-buscar'));

    Finder enCercanas(Finder f) => find.descendant(
      of: find.byKey(const Key('lobby-cercanas')),
      matching: f,
    );

    testWidgets('escucha y avista: las salas con su búsqueda y orden', (
      tester,
    ) async {
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      // v53: en modo Servidor la sección YA no ofrece escucha (el relay no
      // anuncia salas — botón retirado); el harness de cercanas usa Cerca
      // (Fase 4: el único modo con escucha): los anuncios entran por el
      // seam `debugInjectAd`.
      room.setMode(RoomMode.cerca);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: RoomScreen()),
        ),
      );
      // Sin salas: el radar en REPOSO con su invitación a escuchar (el
      // escaneo es EXPLÍCITO — orden del dueño).
      await tester.scrollUntilVisible(
        find.text('SALAS CERCANAS'),
        300,
        scrollable: lobbyScroll,
      );
      expect(enCercanas(find.text('Escuchar')), findsOneWidget);
      expect(
        enCercanas(
          find.text('Toca «Escuchar» para ver las salas públicas cerca.'),
        ),
        findsOneWidget,
      );

      // Se avistan dos salas públicas (el seam inyecta el anuncio).
      room.debugInjectAd({
        'via': 'nearby',
        'r': 'ROOM1',
        'name': 'Mercado del barrio',
        'host': 'Anita',
        'pub': true,
      });
      room.debugInjectAd({
        'via': 'nearby',
        'r': 'ROOM2',
        'name': 'Ferretería',
        'host': 'Luis',
        'pub': true,
      });
      await tester.pump();
      expect(enCercanas(find.text('Mercado del barrio')), findsOneWidget);
      expect(enCercanas(find.text('Ferretería')), findsOneWidget);
      expect(enCercanas(find.text('anfitrión Anita')), findsOneWidget);

      // La búsqueda filtra por nombre, sin importar mayúsculas ni tildes.
      await tester.scrollUntilVisible(
        searchField,
        200,
        scrollable: lobbyScroll,
      );
      await tester.enterText(searchField, 'mercado');
      await tester.pump();
      expect(enCercanas(find.text('Mercado del barrio')), findsOneWidget);
      expect(enCercanas(find.text('Ferretería')), findsNothing);

      // Por anfitrión — la lista sobrevive sin re-escuchar.
      await tester.enterText(searchField, 'luis');
      await tester.pump();
      expect(enCercanas(find.text('Ferretería')), findsOneWidget);
      expect(enCercanas(find.text('Mercado del barrio')), findsNothing);

      // Por identidad pública (roomId), en minúsculas también.
      await tester.enterText(searchField, 'room2');
      await tester.pump();
      expect(enCercanas(find.text('Ferretería')), findsOneWidget);

      // Sin resultados: mensaje honesto, sin inventar salas.
      await tester.enterText(searchField, 'zzz');
      await tester.pump();
      expect(
        enCercanas(find.textContaining('Sin coincidencias')),
        findsOneWidget,
      );
      expect(enCercanas(find.text('Ferretería')), findsNothing);

      // El orden alterna: Nombre A–Z ↔ Vistas primero.
      await tester.enterText(searchField, '');
      await tester.pump();
      await tester.tap(enCercanas(find.text('Nombre A–Z')));
      await tester.pumpAndSettle();
      expect(enCercanas(find.text('Vistas primero')), findsOneWidget);
    });

    testWidgets(
      'cada sala avistada abre la pantalla de UNIRSE con su contexto',
      (tester) async {
        final store = AppStore.withData(const AppData());
        final room = RoomController(store);
        // v53: idem — modo Cerca (en Servidor ya no existe el botón Escuchar).
        room.setMode(RoomMode.cerca);
        // v52: el tap EMPUJA la ruta /sala/unirse — el harness monta el
        // GoRouter real (mismo mapa que app_router.dart).
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (_, _) => RoomScreen()),
            GoRoute(
              path: '/sala',
              builder: (_, _) => RoomScreen(),
              routes: [
                GoRoute(
                  path: 'unirse',
                  builder: (_, s) => JoinScreen(ctx: s.extra as JoinContext?),
                ),
              ],
            ),
          ],
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              roomControllerProvider.overrideWith(
                (ref) => room,
                disposeNotifier: false,
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.light(),
              routerConfig: router,
            ),
          ),
        );
        room.debugInjectAd({
          'via': 'nearby',
          'r': 'ROOM1',
          'name': 'Mercado del barrio',
          'host': 'Anita',
          'pub': true,
        });
        await tester.pump();
        await tester.scrollUntilVisible(
          find.text('SALAS CERCANAS'),
          300,
          scrollable: lobbyScroll,
        );
        // El tap del renglón abre «Unirse a una sala» con el contexto de la
        // sala ya lleno (v52: sin hojas intermedias). El renglón se trae al
        // viewport primero (el tap no cae fuera de pantalla).
        await tester.scrollUntilVisible(
          find.text('Mercado del barrio'),
          200,
          scrollable: lobbyScroll,
        );
        // Un arrastre extra para que el renglón quede DEL TODO dentro del
        // viewport (el centro del texto debe ser tocable).
        await tester.drag(lobbyScroll, const Offset(0, -90));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mercado del barrio'));
        await tester.pumpAndSettle();
        expect(find.text('Unirse a una sala'), findsOneWidget);
        expect(find.byKey(const Key('join-invite-context')), findsOneWidget);
        expect(find.text('Sala «Mercado del barrio» de Anita'), findsOneWidget);
      },
    );
  });

  /// ─── v39 · Misma base de caracteres: ida y vuelta EXACTA ────────────────
  group('Sala · sincronización carácter a carácter (v39)', () {
    test('sanitizeItem preserva el nombre EXACTO (sin transformaciones)', () {
      const nombre = 'Café ÅÜ 🍌 ×—¿? ñÑ 3.5% ';
      final m = RoomProtocol.sanitizeItem({
        'id': 'i1',
        'name': nombre,
        'quantity': 2,
        'price': 3.5,
        'currency': 'USD',
      }, 'host');
      expect(m, isNotNull);
      expect(m!['name'], nombre, reason: 'los mismos caracteres, exactos');
      // Blanco puro sigue siendo inválido (no inventa contenido).
      expect(
        RoomProtocol.sanitizeItem({
          'id': 'i2',
          'name': '   ',
          'quantity': 1,
          'price': 1,
          'currency': 'USD',
        }, 'host'),
        isNull,
      );
    });

    test(
      'round-trip del ítem: lo que se envía es EXACTO lo que llega',
      () async {
        // Lado EMISOR (editor g1): agrega un ítem con caracteres difíciles.
        final linkG = FakeLink('wifi');
        final storeG = _store();
        final g = RoomController(storeG, linkFactory: (_) => linkG);
        final jf = g.join(name: 'Ana', code: 'ABC23456');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        linkG.inject('welcome', {
          'code': 'ABC23456',
          'you': 'g1',
          'yourRole': 'editor',
          'members': <dynamic>[],
          'items': const <dynamic>[],
        });
        await jf;
        const nombre = 'Queso llanero 500g ñÜ×¿… «delicioso»';
        storeG.addToCart(
          const CartItem(
            id: 'i9',
            name: nombre,
            quantity: 1,
            price: 4.2,
            currency: 'USD',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // El evento salió con el nombre tal cual.
        final add = linkG.sent.firstWhere((m) => m.type == 'item_add');
        expect(add.payload['item']['name'], nombre);

        // Lado RECEPTOR (anfitrión): llega por el enlace y se aplica.
        final linkH = FakeLink('wifi');
        final storeH = _store();
        final h = RoomController(storeH, linkFactory: (_) => linkH);
        await h.create(name: 'Isa');
        // v41 (COD-1): g1 pasa por la puerta (hello→miembro) antes de que
        // su ítem viaje — el anfitrión solo obedece a sus miembros.
        linkH.inject('hello', {'code': h.code, 'name': 'Ana'}, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        linkH.inject('item_add', Map<String, dynamic>.from(add.payload), 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          storeH.cart.any((i) => i.name == nombre),
          isTrue,
          reason: 'el receptor ve EXACTAMENTE los mismos caracteres',
        );
        // Carácter a carácter (misma base, sin transformaciones).
        final rx = storeH.cart.firstWhere((i) => i.id == 'i9');
        expect(rx.name.characters.toList(), nombre.characters.toList());
        await g.leave(handoff: false);
        await h.leave(handoff: false);
      },
    );
  });

  /// ─── v39 · Continuidad: la sala NO cae con su dueño ──────────────────────
  group('Sala · relevo del co-propietario (v39)', () {
    test(
      'traspaso voluntario: el anfitrión que sale entrega la sala completa',
      () async {
        final link1 = FakeLink('wifi');
        final hostStore = _store();
        final host = RoomController(hostStore, linkFactory: (_) => link1);
        await host.create(name: 'Isa', pin: '🍎🍌🌵');
        // Entran Ana (g1) y Beto (g2) — con el PIN que la sala exige;
        // Ana asciende a co-propietaria.
        link1.inject('hello', {
          'code': host.code,
          'name': 'Ana',
          'pin': '🍎🍌🌵',
        }, 'g1');
        link1.inject('hello', {
          'code': host.code,
          'name': 'Beto',
          'pin': '🍎🍌🌵',
        }, 'g2');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await host.setMemberRole('g1', 'coprop');
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Un ítem en la lista del anfitrión: los DATOS deben viajar en el
        // traspaso (quedan en espera hasta completar el envío).
        hostStore.addToCart(
          const CartItem(
            id: 'i1',
            name: 'Café',
            quantity: 2,
            price: 3.5,
            currency: 'USD',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // El anfitrión SALE (leave, no closeRoom): traspaso al coprop.
        await host.leave();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // El traspaso viajó a TODOS, con la sala completa dentro.
        final toG1 = link1.sent.firstWhere(
          (m) => m.type == 'host_transfer' && m.to == 'g1',
        );
        final toG2 = link1.sent.firstWhere(
          (m) => m.type == 'host_transfer' && m.to == 'g2',
        );
        expect(toG1.payload['newHost'], 'g1');
        expect(toG1.payload['newHostName'], 'Ana');
        expect(toG2.payload['newHost'], 'g1');
        expect((toG1.payload['items'] as List), isNotEmpty);
        expect(toG1.payload['pin'], '🍎🍌🌵'); // el candado sobrevive
        // El anfitrión salió de verdad.
        expect(host.connected, isFalse);

        // ── Lado de ANA (la co-propietaria): recibe el traspaso y asciende.
        final link2 = FakeLink('wifi');
        final anaStore = _store();
        final ana = RoomController(anaStore, linkFactory: (_) => link2);
        final jf = ana.join(name: 'Ana', code: host.code);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link2.inject('welcome', {
          'code': host.code,
          'you': 'g1',
          'yourRole': 'coprop',
          'members': <dynamic>[],
          'items': const <dynamic>[],
        });
        await jf;
        link2.inject('host_transfer', Map<String, dynamic>.from(toG1.payload));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(ana.isHost, isTrue, reason: 'Ana hereda la sala');
        expect(ana.myRole, 'host');
        expect(ana.pinEmoji, '🍎🍌🌵');
        // Los DATOS llegaron: el ítem del anfitrión saliente está en su lista.
        expect(
          anaStore.cart.any((i) => i.name == 'Café'),
          isTrue,
          reason: 'el ítem del anfitrión viajó en el traspaso',
        );
        // La sala sigue viva para ella: difunde la lista de miembros.
        expect(
          link2.sent.any((m) => m.type == 'members'),
          isTrue,
          reason: 'el nuevo anfitrión re-difunde los miembros',
        );
        expect(ana.connected, isTrue);
        await ana.leave(handoff: false);

        // ── Lado de BETO: la autoridad cambió de manos, sigue en sala.
        final link3 = FakeLink('wifi');
        final beto = RoomController(_store(), linkFactory: (_) => link3);
        final jf2 = beto.join(name: 'Beto', code: host.code);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link3.inject('welcome', {
          'code': host.code,
          'you': 'g2',
          'yourRole': 'editor',
          'members': <dynamic>[],
          'items': const <dynamic>[],
        });
        await jf2;
        link3.inject('host_transfer', Map<String, dynamic>.from(toG2.payload));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(beto.isHost, isFalse, reason: 'Beto no hereda: no es coprop');
        expect(beto.connected, isTrue, reason: 'Beto sigue en la sala');
        await beto.leave(handoff: false);
      },
    );

    test(
      'relevo automático: silencio del anfitrión → el primer coprop reclama',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(
          await _storeConServidor(),
          linkFactory: (_) => link,
        );
        // v41 (COD-2): el relevo por silencio es del modo Servidor (donde
        // el relay re-enruta los mensajes del nuevo anfitrión).
        c.setMode(RoomMode.servidor);
        final jf = c.join(name: 'Ana', code: 'ABC23456');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link.inject('welcome', {
          'code': 'ABC23456',
          'you': 'g1',
          'yourRole': 'coprop',
          'members': <dynamic>[
            {'id': 'host', 'name': 'Isa', 'role': 'host'},
            {'id': 'g1', 'name': 'Ana', 'role': 'coprop'},
            {'id': 'g2', 'name': 'Beto', 'role': 'editor'},
          ],
          'items': const <dynamic>[],
        });
        await jf;
        expect(c.connected, isTrue);
        // El anfitrión enmudece: el vigilante ve silencio y reclama.
        c.debugPulseStale();
        c.debugWatchdog();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.isHost, isTrue, reason: 'el primer coprop toma la sala');
        expect(c.myRole, 'host');
        // La sala completa viajó a los demás (Beto).
        final transfer = link.sent.firstWhere((m) => m.type == 'host_transfer');
        expect(transfer.to, 'g2');
        expect(transfer.payload['newHost'], 'g1');
        expect(transfer.payload['newHostName'], 'Ana');
        // El viejo anfitrión ya no está en la lista del nuevo.
        expect(
          c.visibleMembers.any((m) => m.id == 'host' && m.name == 'Isa'),
          isFalse,
        );
        await c.leave(handoff: false);
      },
    );

    test(
      'relevo automático: un coprop QUE NO ES EL PRIMERO jamás reclama',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(
          await _storeConServidor(),
          linkFactory: (_) => link,
        );
        c.setMode(RoomMode.servidor); // v41 (COD-2): relevo = modo Servidor
        final jf = c.join(name: 'Beto', code: 'ABC23456');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link.inject('welcome', {
          'code': 'ABC23456',
          'you': 'g2',
          'yourRole': 'coprop',
          'members': <dynamic>[
            {'id': 'host', 'name': 'Isa', 'role': 'host'},
            {'id': 'g1', 'name': 'Ana', 'role': 'coprop'}, // PRIMERA en la fila
            {'id': 'g2', 'name': 'Beto', 'role': 'coprop'},
          ],
          'items': const <dynamic>[],
        });
        await jf;
        c.debugPulseStale();
        c.debugWatchdog();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          c.isHost,
          isFalse,
          reason: 'la fila manda: Ana reclama, no Beto',
        );
        await c.leave(handoff: false);
      },
    );

    test(
      'pulso del anfitrión: room_pulse reinicia el reloj del vigilante',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(
          await _storeConServidor(),
          linkFactory: (_) => link,
        );
        c.setMode(RoomMode.servidor); // v41 (COD-2): relevo = modo Servidor
        final jf = c.join(name: 'Ana', code: 'ABC23456');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link.inject('welcome', {
          'code': 'ABC23456',
          'you': 'g1',
          'yourRole': 'coprop',
          'members': <dynamic>[
            {'id': 'g1', 'name': 'Ana', 'role': 'coprop'},
          ],
          'items': const <dynamic>[],
        });
        await jf;
        c.debugPulseStale();
        // Llega el pulso: el anfitrión está vivo.
        link.inject('room_pulse', {'t': 1});
        await Future<void>.delayed(const Duration(milliseconds: 20));
        c.debugWatchdog();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.isHost, isFalse, reason: 'con pulso fresco no hay relevo');
        await c.leave(handoff: false);
      },
    );
  });

  /// ─── v19.8 · PIN de emojis + QR deep link ────────────────────────────────
  group('Sala · PIN de emojis (v19.8)', () {
    test('generatePinEmoji: 3 o 4 emojis de la paleta, sin repetir (v39)', () {
      var seed = 7;
      int rnd(int max) {
        seed = (seed * 1103515245 + 12345) % 2147483648;
        return seed % max;
      }

      final pin4 = generatePinEmoji(nextInt: rnd);
      expect(pin4.characters.length, 4);
      expect(isValidPin(pin4), isTrue);
      // Sin repetir: el generador saca de la polla sin devolver.
      expect(pin4.characters.toSet().length, 4);

      final pin3 = generatePinEmoji(length: 3, nextInt: rnd);
      expect(pin3.characters.length, 3);
      expect(isValidPin(pin3), isTrue);
      expect(pin3.characters.toSet().length, 3);
    });

    test('isValidPin: 3 o 4 de la paleta, nada más (v39)', () {
      expect(isValidPin('🍎🍌🌵🐳'), isTrue);
      expect(isValidPin('🍎🍌🌵'), isTrue); // 3 también vale (v39)
      expect(isValidPin('🍎🍎🌵🐳'), isTrue); // repetidos válidos si los marca
      expect(isValidPin('🍎🌵'), isFalse); // corto
      expect(isValidPin('🍎🍌🌵'), isTrue);
      expect(isValidPin('🍎🍌🌵🐳⚡'), isFalse); // largo
      expect(isValidPin('abc🌵🐳⚡'), isFalse); // fuera de la paleta
      expect(isValidPin(''), isFalse);
    });

    test(
      'anfitrión con PIN: hello sin PIN → bad_pin; con PIN → welcome',
      () async {
        final link = FakeLink('cerca');
        final c = RoomController(_store(), linkFactory: (_) => link);
        await c.create(name: 'Isa', pin: '🍎🍌🌵🐳');
        expect(c.hasPin, isTrue);
        expect(c.pinEmoji, '🍎🍌🌵🐳');

        // Sin PIN → rechazado con bad_pin y mensaje humano.
        link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final rejected = link.sent.firstWhere(
          (m) => m.type == 'room_error' && m.to == 'g1',
        );
        expect(rejected.payload['reason'], 'bad_pin');
        expect(c.visibleMembers.length, 1); // sigue solo el anfitrión

        // PIN incorrecto → también bad_pin.
        link.inject('hello', {
          'code': c.code,
          'name': 'Ana',
          'pin': '🍎🍎🍎🍎',
        }, 'g2');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          link.sent.any(
            (m) =>
                m.type == 'room_error' &&
                m.to == 'g2' &&
                m.payload['reason'] == 'bad_pin',
          ),
          isTrue,
        );

        // PIN correcto → welcome.
        link.inject('hello', {
          'code': c.code,
          'name': 'Ana',
          'pin': '🍎🍌🌵🐳',
        }, 'g3');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          link.sent.any((m) => m.type == 'welcome' && m.to == 'g3'),
          isTrue,
        );
        expect(c.visibleMembers.length, 2);
        await c.leave();
        // leave limpia el PIN (la próxima sala empieza abierta).
        expect(c.hasPin, isFalse);
      },
    );

    test('invitado: el PIN viaja en el hello', () async {
      final link = FakeLink('cerca');
      final c = RoomController(_store(), linkFactory: (_) => link);
      final future = c.join(name: 'Ana', code: 'ABC23456', pin: '⭐🌙🚀🎧');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final hello = link.sent.firstWhere((m) => m.type == 'hello');
      expect(hello.payload['pin'], '⭐🌙🚀🎧');
      link.inject('room_error', {'reason': 'bad_pin'});
      final err = await future;
      expect(err, contains('PIN de emojis incorrecto'));
      expect(c.connected, isFalse);
    });

    test('anfitrión SIN PIN: el hello sin pin entra normal', () async {
      final link = FakeLink('cerca');
      final c = RoomController(_store(), linkFactory: (_) => link);
      await c.create(name: 'Isa'); // sin pin
      expect(c.hasPin, isFalse);
      link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(link.sent.any((m) => m.type == 'welcome' && m.to == 'g1'), isTrue);
      await c.leave();
    });
  });

  group('Sala · prueba HMAC del hello (v36/F12)', () {
    test('entra con la prueba y rechaza una prueba incorrecta', () async {
      final link = FakeLink('cerca');
      final c = RoomController(_store(), linkFactory: (_) => link);
      await c.create(name: 'Isa', pin: '🍎🍌🌵🐳');
      final key = utf8.encode('${c.code}|${c.pinEmoji}');
      final proof = Hmac(sha256, key).convert(utf8.encode(c.roomId)).toString();
      link.inject('hello', {'proof': proof, 'name': 'Ana'}, 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(link.sent.any((m) => m.type == 'welcome' && m.to == 'g1'), isTrue);
      link.inject('hello', {'proof': 'mal', 'name': 'Beto'}, 'g2');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        link.sent.any(
          (m) =>
              m.type == 'room_error' &&
              m.to == 'g2' &&
              m.payload['reason'] == 'not_found',
        ),
        isTrue,
      );
      await c.leave();
    });
  });

  group('SalaInvite · QR deep link (v19.8 → v36/F12)', () {
    test(
      'parsea el formato v36: identidad + sala + anfitrión + modo + PIN',
      () {
        final inv = SalaInvite.tryParse(
          'valorave://sala?r=ROOM1&n=Casa&h=Ana&m=cerca&p=1',
        )!;
        expect(inv.roomId, 'ROOM1');
        expect(inv.roomName, 'Casa');
        expect(inv.hostName, 'Ana');
        expect(inv.mode, RoomMode.cerca);
        expect(inv.hasPin, isTrue);
        expect(inv.legacy, isFalse);
      },
    );

    test(
      'Fase 4: un QR antiguo con modo retirado (m=wifi|m=bt) parsea sin modo '
      '— la pantalla cae al modo ACTIVO',
      () {
        final inv = SalaInvite.tryParse(
          'valorave://sala?r=ROOM1&n=Casa&h=Ana&m=wifi&p=0',
        )!;
        expect(inv.roomId, 'ROOM1');
        expect(inv.mode, isNull);
        final bt = SalaInvite.tryParse(
          'valorave://sala?r=ROOM2&n=Casa&h=Ana&m=bt&p=0',
        )!;
        expect(bt.mode, isNull);
      },
    );

    test(
      'el código NUNCA viaja: un QR con c= se marca antiguo y no autocompleta',
      () {
        final inv = SalaInvite.tryParse('valorave://sala?c=ABC123&m=wifi&p=1')!;
        expect(inv.legacy, isTrue);
        expect(inv.roomId, isEmpty);
      },
    );

    test('QR histórico valorave-sala:CODE → legacy, sin credencial', () {
      final inv = SalaInvite.tryParse('valorave-sala:ABC123')!;
      expect(inv.legacy, isTrue);
      expect(inv.roomId, isEmpty);
    });

    test('código pelado → legacy, sin credencial', () {
      final inv = SalaInvite.tryParse('abc123')!;
      expect(inv.legacy, isTrue);
      expect(inv.roomId, isEmpty);
    });

    test('basura → null (nunca inventa salas)', () {
      expect(SalaInvite.tryParse(''), isNull);
      expect(SalaInvite.tryParse('http://otra.app/sala?r=ROOM1'), isNull);
      expect(SalaInvite.tryParse('valorave://otro?r=ROOM1'), isNull);
    });
  });

  group('v40 · acceso y continuidad (Goldfish · v55 sin outbox)', () {
    test('codeHash: SHA-256 del código en mayúsculas (v40)', () {
      expect(
        RoomProtocol.codeHash('abc23456'),
        equals(RoomProtocol.codeHash('ABC23456')),
      );
      expect(RoomProtocol.codeHash('ABC23456'), hasLength(64));
      expect(
        RoomProtocol.codeHash('ABC23456'),
        isNot(equals(RoomProtocol.codeHash('ABC23457'))),
      );
    });

    test(
      'newCode sin inyección: RNG seguro — códigos válidos y variados (COD-10)',
      () {
        final codes = {for (var i = 0; i < 8; i++) RoomProtocol.newCode()};
        expect(
          codes.length,
          greaterThan(1),
          reason: 'el RNG de reloj repetía el mismo código en el mismo ms',
        );
        for (final c in codes) {
          expect(RoomProtocol.isValidCode(c), isTrue);
        }
      },
    );

    test(
      'join con roomId de invitación: la identidad LLEGA al dial (COD-1)',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(_store(), linkFactory: (_) => link);
        final jf = c.join(name: 'Ana', code: 'ABC23456', roomId: 'ROOMID99');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(link.dialed, isTrue);
        expect(
          link.lastDialedRoomId,
          'ROOMID99',
          reason: 'la identidad del QR ya no se descarta en el camino al dial',
        );
        // Sin welcome no hay sala: el error del anfitrión cierra limpio.
        link.inject('room_error', {'reason': 'not_found'});
        final err = await jf;
        expect(err, isNotNull);
      },
    );

    test('create: enlace que muere NO declara victoria — sin salas fantasma (COD-3)', () async {
      final link = _DeadLink();
      final c = RoomController(_store(), linkFactory: (_) => link);
      final err = await c.create(name: 'Isa', roomName: 'Compra');
      expect(
        err,
        isNotNull,
        reason: 'el fallo del enlace ES error, nunca éxito',
      );
      expect(c.connected, isFalse);
      expect(
        c.isHost,
        isFalse,
        reason: 'leave resetea el rol: sin anfitrión fantasma',
      );
    });

    test('relevo: el SEGUNDO coprop no parte la sala tras el host_transfer (COD-4)', () async {
      final link = FakeLink('wifi');
      final c = RoomController(
        await _storeConServidor(),
        linkFactory: (_) => link,
      );
      c.setMode(RoomMode.servidor); // v41 (COD-2): relevo = modo Servidor
      final jf = c.join(name: 'Beto', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('welcome', {
        'code': 'ABC23456',
        'you': 'g2',
        'yourRole': 'coprop',
        'members': <dynamic>[
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
          {'id': 'g1', 'name': 'Ana', 'role': 'coprop'},
          {'id': 'g2', 'name': 'Beto', 'role': 'coprop'},
        ],
        'items': const <dynamic>[],
      });
      await jf;
      // El silencio que hizo reclamar a Ana también venció el reloj de
      // Beto… pero Ana ya reclamó y el traspaso LLEGÓ antes del tick.
      c.debugPulseStale();
      link.inject('host_transfer', {
        'newHost': 'g1',
        'newHostName': 'Ana',
        'members': <dynamic>[
          {'id': 'host', 'name': 'Ana', 'role': 'host'},
          {'id': 'g2', 'name': 'Beto', 'role': 'coprop'},
        ],
        'items': const <dynamic>[],
      }, 'g1');
      // El vigilante de Beto corre en la ventana de red: su reloj NACIÓ
      // con el traspaso — no reclama. Sin el fix, reclamaba (split-brain).
      c.debugWatchdog();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        c.isHost,
        isFalse,
        reason: 'el reloj del vigilante nació con el nuevo anfitrión',
      );
      await c.leave(handoff: false);
    });

    test(
      'relevo: el candado (PIN) sobrevive — la sala no queda abierta (COD-5)',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(
          await _storeConServidor(),
          linkFactory: (_) => link,
        );
        const pin = '🍕🍕🍕';
        c.setMode(RoomMode.servidor); // v41 (COD-2): relevo = modo Servidor
        final jf = c.join(name: 'Ana', code: 'ABC23456', pin: pin);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        link.inject('welcome', {
          'code': 'ABC23456',
          'you': 'g1',
          'yourRole': 'coprop',
          'members': <dynamic>[
            {'id': 'host', 'name': 'Isa', 'role': 'host'},
            {'id': 'g1', 'name': 'Ana', 'role': 'coprop'},
            {'id': 'g2', 'name': 'Beto', 'role': 'editor'},
          ],
          'items': const <dynamic>[],
        });
        await jf;
        c.debugPulseStale();
        c.debugWatchdog();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.isHost, isTrue);
        expect(
          c.pinEmoji,
          pin,
          reason: 'el PIN con el que entró sigue siendo la llave de la puerta',
        );
        // El traspaso del relevo lleva el candado (como el voluntario).
        final transfer = link.sent.firstWhere((m) => m.type == 'host_transfer');
        expect(transfer.to, 'g2');
        expect(
          transfer.payload['pin'],
          pin,
          reason: 'el candado viaja con el relevo (como en el traspaso)',
        );
        await c.leave(handoff: false);
      },
    );

    test(
      'anfitrión: parche fuera de regla NO entra ni se propaga (COD-7)',
      () async {
        final s = _store();
        final link = FakeLink('wifi');
        final c = RoomController(s, linkFactory: (_) => link);
        await c.create(name: 'Isa', roomName: 'Compra');
        // v41 (COD-1): la puerta del anfitrión exige miembro — g1 entra por
        // hello→welcome antes de poder mutar la lista.
        link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // Un invitado válido mete un ítem…
        link.inject('item_add', {
          'item': {
            'id': 'i1',
            'name': 'Pan',
            'quantity': 1,
            'price': 1.0,
            'currency': 'USD',
          },
          'byId': 'g1',
        }, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(s.cart, hasLength(1));
        // …y después manda un parche imposible (cliente bugueado o trucado).
        link.inject('item_update', {
          'id': 'i1',
          'patch': {'price': -50},
          'byId': 'g1',
        }, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // El store del anfitrión no mutó…
        expect(
          s.cart.first.price,
          1.0,
          reason: 'el parche inválido jamás entra',
        );
        // …y el autor recibió el error humano, no silencio.
        final err = link.sent.firstWhere(
          (m) => m.to == 'g1' && m.type == 'room_error',
        );
        expect(err.payload['reason'], 'bad_update');
        await c.leave(handoff: false);
      },
    );

    test('anfitrión: list_replace con un ítem inválido se rechaza COMPLETA (COD-7)', () async {
      final s = _store();
      final link = FakeLink('wifi');
      final c = RoomController(s, linkFactory: (_) => link);
      await c.create(name: 'Isa', roomName: 'Compra');
      // v41 (COD-1): g1 debe ser miembro (hello) antes de mutar la lista.
      link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('list_replace', {
        'items': [
          {
            'id': 'i1',
            'name': 'Pan',
            'quantity': 1,
            'price': 1.0,
            'currency': 'USD',
          },
          {
            'id': 'i2',
            'name': '   ',
            'quantity': 1,
            'price': 2.0,
            'currency': 'USD',
          },
        ],
        'byId': 'g1',
      }, 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        s.cart,
        isEmpty,
        reason: 'todo o nada: la lista jamás entra a medias',
      );
      final err = link.sent.firstWhere(
        (m) => m.to == 'g1' && m.type == 'room_error',
      );
      expect(err.payload['reason'], 'bad_items');
      await c.leave(handoff: false);
    });

    // v55 (orden del dueño): el outbox se retiró — sin enlace el evento
    // NO sale (no hay cola intermedia). La edición local se aplica normal.
    test('sin enlace: la edición local se aplica y NO encola (v55)', () async {
      final s = _store();
      final link = FakeLink('wifi');
      final c = RoomController(s, linkFactory: (_) => link);
      await c.create(name: 'Isa', roomName: 'Compra');
      // El enlace muere (la sala sigue viva del lado del anfitrión).
      link.setStatus(RoomStatus.error);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(c.connected, isFalse);
      // Edición local sin enlace: se aplica, no lanza, no encola nada.
      s.addToCart(
        CartItem(id: 'i1', name: 'Pan', quantity: 1, price: 1, currency: 'USD'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(s.cart.length, 1, reason: 'la edición local vive en el store');
      expect(
        link.sent.where((m) => m.type.startsWith('item_')),
        isEmpty,
        reason: 'sin enlace no sale evento alguno (v55: sin cola)',
      );
      await c.leave(handoff: false);
    });
  });

  /// ─── v41 · Estrella sobre el relay, relevo honesto y cola sellada ──────
  group('v41 · sala: gobierno blindado y cola sellada (Goldfish)', () {
    test('P2P: silencio del anfitrión → host_lost honesto, no relevo en solitario (COD-2)', () async {
      final link = FakeLink('wifi');
      final c = RoomController(_store(), linkFactory: (_) => link);
      // SIN setMode: modo P2P por defecto — la estrella no puede repartir
      // el relevo (el host_transfer del reclamante no llega a nadie).
      final jf = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('welcome', {
        'code': 'ABC23456',
        'you': 'g1',
        'yourRole': 'coprop',
        'members': <dynamic>[
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
          {'id': 'g1', 'name': 'Ana', 'role': 'coprop'},
        ],
        'items': const <dynamic>[],
      });
      await jf;
      expect(c.connected, isTrue);
      c.debugPulseStale();
      c.debugWatchdog();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.isHost, isFalse, reason: 'en P2P nadie se corona solo');
      expect(
        c.connected,
        isFalse,
        reason: 'la sala cierra honesta, no se parte',
      );
      expect(c.lastError, RoomProtocol.errorMessage('host_lost'));
      expect(
        link.sent.where((m) => m.type == 'host_transfer'),
        isEmpty,
        reason: 'jamás sale un host_transfer que nadie recibiría',
      );
    });

    test(
      'anfitrión: eventos de gobierno forjados se ignoran (COD-1)',
      () async {
        final link = FakeLink('wifi');
        final c = RoomController(_store(), linkFactory: (_) => link);
        await c.create(name: 'Isa', roomName: 'Compra');
        link.inject('hello', {'code': c.code, 'name': 'Ana'}, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        // 'kicked' fraguado dirigido al anfitrión: la sala NO se vacía.
        link.inject('kicked', {}, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          c.connected,
          isTrue,
          reason: 'el anfitrión no obedece "kicked" de un invitado',
        );
        // 'members' fraguado no pisa su lista.
        link.inject('members', {
          'members': <dynamic>[
            {'id': 'mal', 'name': 'Malo', 'role': 'coprop'},
          ],
        }, 'g1');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          c.members.any((m) => m.id == 'mal'),
          isFalse,
          reason: 'la lista de miembros es solo del anfitrión',
        );
        // Y un intruso SIN hello no muta la lista (v41: puerta de miembros).
        link.inject('item_add', {
          'item': {
            'id': 'ix',
            'name': 'Veneno',
            'quantity': 1,
            'price': 1.0,
            'currency': 'USD',
          },
        }, 'intruso');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(c.members.any((m) => m.id == 'intruso'), isFalse);
        final err = link.sent.firstWhere(
          (m) => m.to == 'intruso' && m.type == 'room_error',
        );
        expect(err.payload['reason'], 'not_found');
        await c.leave(handoff: false);
      },
    );

    test('typing por ID: homónimos no encienden juntos (COD-7)', () async {
      final link = FakeLink('wifi');
      final c = RoomController(_store(), linkFactory: (_) => link);
      final jf = c.join(name: 'Comprador', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('welcome', {
        'code': 'ABC23456',
        'you': 'g1',
        'yourRole': 'editor',
        'members': <dynamic>[
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
          {'id': 'g1', 'name': 'Comprador', 'role': 'editor'},
          {'id': 'g2', 'name': 'Comprador', 'role': 'editor'},
        ],
        'items': const <dynamic>[],
      });
      await jf;
      // El anfitrión difunde que g2 escribe: el homónimo g1 no se
      // enciende, y aunque su propio id figurara, nadie se ve a sí mismo.
      link.inject('typing', {
        'ids': ['g2', 'g1'],
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final m1 = c.members.firstWhere((m) => m.id == 'g1');
      final m2 = c.members.firstWhere((m) => m.id == 'g2');
      expect(m2.typing, isTrue);
      expect(
        m1.typing,
        isFalse,
        reason: 'el propio autor jamás se ve escribir',
      );
      await c.leave(handoff: false);
    });

    // v55: sin cola sellada que descartar (el outbox se retiró) — queda la
    // garantía que cubría: una sesión MUERTA no dispara nada en la nueva.
    test(
      'sesión muerta: nada de la sala vieja viaja a la nueva (v55)',
      () async {
        final s = _store();
        // Sesión 1: anfitrión de la sala A con el enlace caído.
        final linkA = FakeLink('wifi');
        final cA = RoomController(s, linkFactory: (_) => linkA);
        await cA.create(name: 'Isa', roomName: 'A');
        linkA.setStatus(RoomStatus.error);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        s.addToCart(
          CartItem(
            id: 'i1',
            name: 'Pan',
            quantity: 1,
            price: 1,
            currency: 'USD',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        // La app muere SIN leave (caso real).
        cA.dispose();
        // Sesión 2: se entra a OTRA sala — nada de la sala A se dispara.
        final linkB = FakeLink('wifi');
        final cB = RoomController(s, linkFactory: (_) => linkB);
        final jf = cB.join(name: 'Beto', code: 'XYZ99887');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        linkB.inject('welcome', {
          'code': 'XYZ99887',
          'you': 'g2',
          'yourRole': 'editor',
          'members': <dynamic>[],
          'items': const <dynamic>[],
        });
        await jf;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(
          linkB.sent.where((m) => m.type.startsWith('item_')),
          isEmpty,
          reason: 'nada de la sala muerta se disparó contra la nueva',
        );
        expect(cB.connected, isTrue);
        await cB.leave(handoff: false);
      },
    );
  });

  // ── Migrado de v46_test.dart (ronda v46 · Fase 4) ──
  group('Borde de red de la sala · números como String (v46 COD-A1)', () {
    test('sanitizeItem acepta «"quantity": "3"» de un par remoto', () {
      // Un cliente defectuoso (o un par forjador) manda String: antes el
      // cast crudo `as num?` lanzaba TypeError y el evento moría en el
      // zone guard SIN room_error ni rastro.
      final ok = RoomProtocol.sanitizeItem({
        'id': 'i1',
        'name': 'Café',
        'quantity': '3',
        'price': '2.5',
        'currency': 'USD',
      }, 'me');
      expect(ok, isNotNull, reason: 'números como String son parseables');
      expect(ok!['quantity'], 3);
      expect(ok['price'], 2.5);
    });

    test('sanitizePatch acepta «"price": "7"» y sigue rechazando basura', () {
      final ok = RoomProtocol.sanitizePatch({'price': '7', 'quantity': '2'});
      expect(ok, isNotNull);
      expect(ok!['price'], 7);
      expect(ok['quantity'], 2);

      // No parseable → null (la ruta de rechazo, SIN excepción).
      expect(
        RoomProtocol.sanitizeItem({
          'id': 'i2',
          'name': 'X',
          'quantity': 'tres',
          'price': 1,
          'currency': 'USD',
        }, 'me'),
        isNull,
        reason: '«tres» no es un número: null, no TypeError',
      );
      expect(RoomProtocol.sanitizePatch({'quantity': Object()}), isNull);
    });
  });

  // ── Migrado de v47_test.dart (ronda v47 · Fase 4) ──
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

  // ── Migrado de v48_test.dart (ronda v48 · Fase 4) ──
  group('Cerca decodifica UTF-8 (v48 COD-2)', () {
    test('los acentos del par llegan íntegros — fromCharCodes los rompía', () {
      const nombre = 'Café molido · Papel higiénico nº1';
      final bytes = Uint8List.fromList(utf8.encode(nombre));
      expect(
        decodePeerPayload(bytes),
        nombre,
        reason: 'COD-2: utf8.decode preserva la «misma base de caracteres»',
      );
      // Regresión documental: el patrón viejo SÍ corrompía estos bytes.
      expect(String.fromCharCodes(bytes), isNot(nombre));
    });
    test('un byte malformado no revienta la recepción (allowMalformed)', () {
      final roto = Uint8List.fromList([0xC3, 0x28, 0x43, 0x61, 0x66, 0xE9]);
      expect(
        decodePeerPayload(roto),
        isA<String>(),
        reason: 'nunca lanza: un par defectuoso no tumba la sala',
      );
    });
  });

  // ── Migrado de v52_test.dart (ronda v52 · Fase 4) ──
  group(
    'v52 · Fix 1 — Cerca: la unión MANUAL por código llega a la puerta',
    () {
      test(
        'dialMatches: manual (sin roomId ni endpointId) acepta CUALQUIER sala '
        'de la app — el anfitrión valida el código en el hello',
        () {
          // El escenario del bug: invitado con solo el código, anfitrión con
          // su roomId real. Antes: '' != 'K7MA2Q9F' → jamás conectaba.
          expect(
            NearbyHubImpl.dialMatches(
              manual: true,
              targetEndpointId: null,
              endpointId: 'ep1',
              dialRoomId: '',
              adRoomId: 'K7MA2Q9F',
            ),
            isTrue,
            reason: 'la unión manual debe tocar a la primera sala de la app',
          );
        },
      );

      test('dialMatches: con identidad (QR) solo esa sala', () {
        expect(
          NearbyHubImpl.dialMatches(
            manual: false,
            targetEndpointId: null,
            endpointId: 'ep1',
            dialRoomId: 'K7MA2Q9F',
            adRoomId: 'K7MA2Q9F',
          ),
          isTrue,
        );
        expect(
          NearbyHubImpl.dialMatches(
            manual: false,
            targetEndpointId: null,
            endpointId: 'ep1',
            dialRoomId: 'K7MA2Q9F',
            adRoomId: 'OTRASALA',
          ),
          isFalse,
          reason: 'con roomId del QR, la otra sala no es candidata',
        );
      });

      test('dialMatches: objetivo del escaneo SOLO por endpointId', () {
        expect(
          NearbyHubImpl.dialMatches(
            manual: false,
            targetEndpointId: 'ep9',
            endpointId: 'ep9',
            dialRoomId: 'X',
            adRoomId: 'Y',
          ),
          isTrue,
        );
        expect(
          NearbyHubImpl.dialMatches(
            manual: false,
            targetEndpointId: 'ep9',
            endpointId: 'ep1',
            dialRoomId: 'X',
            adRoomId: 'Y',
          ),
          isFalse,
          reason: 'el tap de la sala avistada va SOLO a su endpoint',
        );
      });
    },
  );

  group('v52 · Fix 3 — guardián del «conectando» (nunca eterno)', () {
    test('un transporte MUDO (dial colgado) se corta solo y la sala vuelve a '
        'estar disponible', () async {
      final link = _MuteLinkV52();
      final c = RoomController(_storeV52(), linkFactory: (_) => link)
        ..debugDialTimeoutOverride = const Duration(milliseconds: 60)
        ..debugConnectGuardMargin = const Duration(milliseconds: 120);
      // El join no llega a ninguna parte: dial() jamás resuelve.
      unawaited(c.join(name: 'Ana', code: 'ABC23456'));
      // El guardián vence (60 + 120 ms) y corta con leave() honesto.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(c.status, RoomStatus.disconnected);
      expect(c.lastError, contains('tardó demasiado'));
      expect(c.lastError, contains('mismo modo'));
      // La sala VOLVIÓ a estar disponible: otro join puede empezar.
      expect(c.connected, isFalse);
      c.debugDialTimeoutOverride = null;
      c.debugConnectGuardMargin = const Duration(seconds: 30);
    });

    test('un join SANO no dispara al guardián (welcome a tiempo)', () async {
      final link = FakeLinkV52('cerca');
      final c = RoomController(_storeV52(), linkFactory: (_) => link)
        ..debugDialTimeoutOverride = const Duration(seconds: 5)
        ..debugConnectGuardMargin = const Duration(milliseconds: 150);
      final jf = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      link.inject('welcome', {
        'roomName': 'Compra',
        'roomId': 'K7MA2Q9F',
        'you': 'g1',
        'yourRole': 'editor',
        'members': [
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
        ],
        'items': const <dynamic>[],
      });
      expect(await jf, isNull, reason: 'el welcome sano gana al guardián');
      expect(c.connected, isTrue);
      c.debugDialTimeoutOverride = null;
      c.debugConnectGuardMargin = const Duration(seconds: 30);
      await c.leave();
    });
  });

  group('v52 · Pantallas de la sala (prototipo del dueño)', () {
    testWidgets(
      'el QR y el deep link SOLO LLENAN el contexto — jamás entran solos '
      '(orden del dueño)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = _storeV52();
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
              home: const JoinScreen(),
            ),
          ),
        );
        // Llega la invitación (deep link externo / QR escaneado).
        // v54: la petición viaja con sello de tiempo (SalaInviteRequest).
        salaInviteRequest.value = SalaInviteRequest(
          const SalaInvite(
            roomId: 'K7MA2Q9F',
            roomName: 'Compra del sábado',
            hostName: 'Ana',
            hasPin: true,
          ),
          DateTime.now(),
        );
        await tester.pump();
        // El contexto SE LLENA...
        expect(find.byKey(const Key('join-invite-context')), findsOneWidget);
        expect(find.text('Sala «Compra del sábado» de Ana'), findsOneWidget);
        expect(find.byKey(const Key('join-code-card')), findsOneWidget);
        // ...pero NADIE entra solo: sin código escrito, el botón vive
        // apagado y la pantalla sigue ahí esperando los 8 caracteres.
        expect(room.status, RoomStatus.disconnected);
        expect(find.text('Unirme por Cerca'), findsOneWidget);
        final btn = tester.widget<VeBtn>(find.byType(VeBtn).last);
        expect(btn.enabled, isFalse, reason: 'sin código no hay unirse');
        salaInviteRequest.value = null;
      },
    );

    testWidgets(
      'crear: interruptores + PIN en vista previa + botón «Crear por …»',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final store = _storeV52();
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
              home: const CreateScreen(),
            ),
          ),
        );
        expect(find.byKey(const Key('create-switches')), findsOneWidget);
        expect(find.text('Sala pública'), findsOneWidget);
        expect(find.text('Pedir PIN de emojis (opcional)'), findsOneWidget);
        // Enciende el PIN: la vista previa con 4 emojis aparece.
        await tester.tap(find.text('Pedir PIN de emojis (opcional)'));
        await tester.pumpAndSettle();
        expect(room.hasPin, isTrue);
        expect(
          find.text(
            'Muéstralos en persona a quien se una; deberá marcarlos para entrar.',
          ),
          findsOneWidget,
        );
        // v53: los chips del PIN ganaron su pista de 44 (golpe del
        // producto) y la tarjeta creció — la línea de vía scrollea hasta
        // la vista antes de verificarse (el botón vive en la barra fija).
        await tester.scrollUntilVisible(
          find.byKey(const Key('create-mode-line')),
          120,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.byKey(const Key('create-mode-line')), findsOneWidget);
        expect(find.text('Crear por Cerca'), findsOneWidget);
      },
    );
  });

  // ── Migrado de v53_test.dart (ronda v53 · Fase 4) ──
  TestWidgetsFlutterBinding.ensureInitialized();

  AppStore storeConRates({Map<String, double>? manualPairs}) {
    final s = AppStore.withData(
      AppData(
        settings: const Settings(onboarded: true),
        manualPairRates: manualPairs ?? const {},
      ),
    );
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

  // ─────────────────────────────────────────────── SALA · join honesto ─────

  group('v53 · Sala · la unión se toca de verdad', () {
    testWidgets('P0: escribir nombre + código HABILITA «Unirme»', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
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
          child: MaterialApp(theme: AppTheme.light(), home: const JoinScreen()),
        ),
      );
      // El nombre nace pre-lleno («Comprador»): se BORRA para probar la
      // pista honesta de la pantalla.
      final nombre = find.byType(EditableText).first;
      await tester.enterText(nombre, '');
      await tester.pump();
      // Nada escrito: apagado con su pista honesta.
      var btn = tester.widget<VeBtn>(find.byType(VeBtn).last);
      expect(btn.enabled, isFalse, reason: 'sin datos no hay unirse');
      expect(find.text('Escribe tu nombre para continuar'), findsOneWidget);

      // El nombre SE TECLEA y el padre reacciona (el bug: onChanged no-op).
      await tester.enterText(nombre, 'Ana');
      await tester.pump();
      btn = tester.widget<VeBtn>(find.byType(VeBtn).last);
      expect(btn.enabled, isFalse, reason: 'falta el código');
      expect(find.text('Completa el código de 8 caracteres'), findsOneWidget);

      // Las 8 celdas: cada tecla reevalúa el estado (el listener del padre).
      final celdas = find.byType(EditableText).at(1);
      await tester.enterText(celdas, 'COMPRA12');
      await tester.pump();
      btn = tester.widget<VeBtn>(find.byType(VeBtn).last);
      expect(btn.enabled, isTrue, reason: 'v53: teclear habilita el botón');
      expect(find.text('Unirme por Cerca'), findsOneWidget);
    });

    testWidgets(
      'la VÍA elegida manda: «Unirme por Servidor» marca el dial por servidor',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        // Fase 4: la hoja de modos ofrece Cerca y Servidor — el override se
        // prueba con Servidor (necesita URL en prefs, patrón v65 GF-A2).
        SharedPreferences.setMockInitialValues({});
        final sp = await SharedPreferences.getInstance();
        await sp.setString('valorave.liveServerAddr', 'relay.test:3000');
        final store = AppStore.withData(const AppData());
        store.prefs = sp;
        final factoryCalls = <RoomMode>[];
        final room = RoomController(
          store,
          linkFactory: (m) {
            factoryCalls.add(m);
            return _FailDialLinkV53();
          },
        );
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
              home: const JoinScreen(),
            ),
          ),
        );
        // Cambia la vía por la hoja de modos.
        await tester.tap(find.byKey(const Key('join-mode-line')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Servidor').last);
        await tester.pumpAndSettle();
        expect(find.text('Unirme por Servidor'), findsOneWidget);

        // Escribe y conéctate: el dial sale por la VÍA elegida (antes
        // viajaba por el modo del QR/hub y el rótulo mentía).
        await tester.enterText(find.byType(EditableText).first, 'Ana');
        await tester.enterText(find.byType(EditableText).at(1), 'COMPRA12');
        await tester.pump();
        await tester.tap(find.text('Unirme por Servidor'));
        await tester.pump();
        expect(factoryCalls, isNotEmpty);
        expect(factoryCalls.last, RoomMode.servidor);
      },
    );

    testWidgets('el fallo vive EN la cortina: caja honesta con «Reintentar»', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
      final dialCalls = <int>[];
      final room = RoomController(
        store,
        linkFactory: (m) => _FailDialLinkV53(onDial: dialCalls.add),
      );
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
          child: MaterialApp(theme: AppTheme.light(), home: const JoinScreen()),
        ),
      );
      await tester.enterText(find.byType(EditableText).first, 'Ana');
      await tester.enterText(find.byType(EditableText).at(1), 'COMPRA12');
      await tester.pump();
      await tester.tap(find.text('Unirme por Cerca'));
      await tester.pump();
      // La cortina del fallo: título, caja y el botón que era código muerto.
      expect(find.text('No se pudo conectar'), findsOneWidget);
      expect(find.textContaining('boom'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      // Reintentar dispara UN dial nuevo.
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(dialCalls, hasLength(2));
    });
  });

  // ───────────────────────────────── SALA · hub y escucha honesta ─────────

  group('v53 · Sala · el hub y la escucha', () {
    test('stopScan se lleva las salas avistadas (nada de muertos)', () async {
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      room.debugInjectAd({
        'via': 'nearby',
        'r': 'ROOM1',
        'name': 'Mercado',
        'host': 'Anita',
        'pub': true,
      });
      expect(room.foundRooms, hasLength(1));
      await room.stopScan();
      expect(
        room.foundRooms,
        isEmpty,
        reason: 'v53: la lista muere con la escucha',
      );
    });

    test('el error de ESCUCHA vive en su canal (no en el del join)', () {
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      room.debugInjectAd({'error': 'bluetooth_off'});
      expect(room.lastScanError, isNotNull);
      expect(
        room.lastError,
        isNull,
        reason: 'el hub ya no hereda errores ajenos',
      );
    });

    testWidgets('Servidor: sin botón muerto — la sección explica', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      room.setMode(RoomMode.servidor);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: RoomScreen()),
        ),
      );
      final lobbyScroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('SALAS CERCANAS'),
        300,
        scrollable: lobbyScroll,
      );
      // Ni «Escuchar» ni su promesa: en Servidor la radio no existe.
      expect(
        find.descendant(
          of: find.byKey(const Key('lobby-cercanas')),
          matching: find.text('Escuchar'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lobby-cercanas')),
          matching: find.textContaining('no se anuncian'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'crear: los pasos del CREADOR por fin se ven («Generando el código»)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final store = AppStore.withData(const AppData());
        final room = RoomController(
          store,
          linkFactory: (m) => _HangHostLinkV53(),
        );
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
              home: const CreateScreen(),
            ),
          ),
        );
        // El nombre basta para crear (la sala es opcional).
        await tester.enterText(find.byType(EditableText).first, 'Ana');
        await tester.pump();
        await tester.tap(find.text('Crear por Cerca'));
        await tester.pump();
        // Antes el adivino por longitud pintaba SIEMPRE los pasos del
        // invitado («Buscando al anfitrión» en pantalla de CREAR).
        expect(find.text('Generando el código'), findsOneWidget);
        expect(find.text('Abriendo el canal'), findsOneWidget);
        expect(find.text('Esperando invitados'), findsOneWidget);
        expect(find.text('Buscando al anfitrión'), findsNothing);
        // El startHost cuelga a propósito: cortar el guardián para que el
        // test muera sin timers pendientes (leave() desarma y limpia).
        await room.leave();
      },
    );
  });

  // ─────────────────────────────────────────── LISTA · editor y tope ──────

  group('v53 · Lista · etiquetas y tope', () {
    testWidgets('el editor de ítems: etiquetas flotantes que sobreviven', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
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
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: TextButton(
                    onPressed: () => showItemEditorSheet(ctx, store: store),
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
      // El MISMO término de la captura: «Producto» (no «Nombre»).
      expect(find.text('Producto'), findsOneWidget);
      expect(find.text('Precio unitario'), findsOneWidget);
      expect(find.text('Código de barras'), findsOneWidget);
      // Teclea y la etiqueta SOBREVIVE (el requisito de v52, aquí también).
      final campo = find.byType(EditableText).first;
      await tester.enterText(campo, 'Café');
      await tester.pump();
      expect(find.text('Producto'), findsOneWidget);
      // Peso → el campo Contenido etiquetado. Los chips viven ABAJO en la
      // hoja: se sube el contenido primero (la hoja nace a media pantalla).
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Peso (g · kg)'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -220),
      );
      await tester.pumpAndSettle();
      expect(find.text('Contenido'), findsOneWidget);
    });

    testWidgets('el tope dice «Marcados» y sus chips hablan la divisa', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConRates();
      store.setBudget(100, 'VES');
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
            home: const ListaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('TOPE DE GASTO DEL MES'),
        300,
        scrollable: scroll,
      );
      // Con tope fijado, el pulso del carrito se llama «Marcados» — no
      // «En lista» (que chocaba con el «N ítems» del héroe).
      expect(find.textContaining('Marcados: 0 ítems'), findsOneWidget);
      // Los montos rápidos usan el SÍMBOLO con cifras de la divisa.
      expect(find.text('500 Bs'), findsOneWidget);
      expect(find.text('1000 Bs'), findsOneWidget);
      expect(
        find.textContaining('VES)'),
        findsNothing,
        reason: 'el código ISO no es para gente',
      );
    });

    testWidgets('«Vaciar» CONFIRMA antes de desnudar la lista', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConRates();
      store.addToCart(
        const CartItem(
          id: 'x',
          name: 'Café',
          quantity: 1,
          price: 2,
          currency: 'USD',
        ),
      );
      store.addToCart(
        const CartItem(
          id: 'y',
          name: 'Pan',
          quantity: 2,
          price: 1,
          currency: 'USD',
        ),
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
            home: const ListaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // v59: el tope de gasto ahora vive SOBRE la lista — «Vaciar» queda
      // más abajo; se hace visible con el scroll y un arrastre extra (la
      // barra inferior «Cerrar compra» tape el borde del viewport).
      await tester.scrollUntilVisible(
        find.text('Vaciar'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vaciar'));
      await tester.pumpAndSettle();
      // La confirmación: cuánto se pierde y una salida sin daño.
      expect(find.text('¿Vaciar la lista?'), findsOneWidget);
      expect(find.textContaining('Se quitan los 2 ítems'), findsOneWidget);
      await tester.tap(find.text('Conservar'));
      await tester.pumpAndSettle();
      expect(store.cart, hasLength(2), reason: 'conservar no borra nada');
      // Asegundo sí: la lista se vacía de verdad.
      await tester.scrollUntilVisible(
        find.text('Vaciar'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vaciar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Vaciar'));
      await tester.pumpAndSettle();
      expect(store.cart, isEmpty);
    });
  });

  // ─────────────────────────────────── CONVERSOR · par manual y coma ──────

  group('v53 · Conversor · el par manual con nombre', () {
    testWidgets('el selector dice «Manual VES/USD» y «tu tasa manual»', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConRates(manualPairs: const {'VES/USD': 36.5});
      store.setConverterPair('ves', 'usd');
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
            home: const Scaffold(body: ConverterScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Antes la CLAVE cruda «VES/USD» hacía de nombre y la frescura
      // venía del tablero vivo («hace N h») sobre TU tasa fija. v59: el
      // nombre es «Manual del par» — dice QUÉ es, sin la clave técnica.
      expect(find.text('Manual del par'), findsOneWidget);
      expect(find.text('tu tasa manual'), findsOneWidget);
    });

    test('kAvgPointIds: el punto USDT manual existe (nada invisible)', () {
      expect(kAvgPointIds, contains('usdt-manual'));
      expect(kAvgPointIds, contains('ves-bcv'));
    });
  });

  // ─────────────────────────────────────────── CUENTAS · calibración ──────

  group('v53 · Cuentas · calibración de verdad', () {
    test('pasaporte: alfanumérico y sin degollar letras', () {
      expect(docDisplay('VE', 'P', 'va123456'), 'P-VA123456');
      expect(docDisplay('VE', 'P', ''), '');
    });

    test('RIF para J/G · «C.I» solo para cédulas', () {
      const j = PayAccount(
        id: 'j1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'J',
        docId: 'J123456789',
        phone: '04141234567',
      );
      final labels = j.dataLines.map((l) => l.$1).toList();
      expect(labels, contains('RIF'));
      expect(labels, isNot(contains('C.I')));
      const v = PayAccount(
        id: 'v1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'V',
        docId: 'V12345678',
        phone: '04141234567',
      );
      expect(v.dataLines.map((l) => l.$1), contains('C.I'));
    });

    test('US: la cuenta SIN «Corriente» heredado de Venezuela', () {
      const us = PayAccount(
        id: 'us1',
        kind: PayAccountKind.transferencia,
        bank: 'Chase',
        docId: '',
        country: 'US',
        routing: '021000021',
        number: '1234567890',
      );
      final labels = us.dataLines.map((l) => l.$1).toSet();
      expect(labels, contains('Cuenta'));
      expect(labels, isNot(contains('Cuenta Corriente')));
      expect(us.missingFields, isEmpty);
    });

    test('Brasil: catálogo, CPF legible, agência y campos que exige', () {
      expect(kBankCatalogs, contains('BR'));
      expect(kBankCatalogs['BR'], contains('Nubank'));
      expect(banksForCountry('br').first, isNotNull);

      expect(docDisplay('BR', 'CPF', '12345678901'), 'CPF 123.456.789-01');
      expect(
        docDisplay('BR', 'CNPJ', '12345678000190'),
        'CNPJ 12.345.678/0001-90',
      );

      const br = PayAccount(
        id: 'br1',
        kind: PayAccountKind.transferencia,
        bank: 'Nubank',
        country: 'BR',
        docType: 'CPF',
        docId: '12345678901',
        routing: '1234',
        number: '5678901',
      );
      expect(br.dataLines, [
        ('Banco', 'Nubank'),
        ('Agência', '1234'),
        ('Cuenta', '5678901'),
        ('CPF', 'CPF 123.456.789-01'),
      ]);
      expect(br.missingFields, isEmpty);
      // Sin agência no hay cuenta brasileña.
      const sinAg = PayAccount(
        id: 'br2',
        kind: PayAccountKind.transferencia,
        bank: 'Itaú',
        country: 'BR',
        docType: 'CPF',
        docId: '12345678901',
        number: '5678901',
      );
      expect(sinAg.missingFields, contains('la agência (4 o 5 dígitos)'));
      // El respaldo con country 'BR' ya no se remapea a VE.
      expect(
        PayAccount.tryParse({
          'id': 'br3',
          'kind': 'transferencia',
          'bank': 'C6 Bank',
          'country': 'BR',
          'docId': '12345678901',
          'number': '5678901',
          'routing': '1234',
        })?.country,
        'BR',
      );
    });

    test('avisos suaves: prefijo fijo y pasaporte sin mentiras', () {
      const fijo = PayAccount(
        id: 'f1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'V',
        docId: 'V12345678',
        phone: '02121234567',
      );
      final avisos = accountSoftWarnings(fijo);
      expect(
        avisos.join(' '),
        contains('no es de un móvil'),
        reason: 'v53: un fijo pasaba sin ninguna señal',
      );

      const pasaporte = PayAccount(
        id: 'p1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'P',
        docId: 'VA123456',
        phone: '04141234567',
      );
      expect(
        accountSoftWarnings(pasaporte).join(' '),
        isNot(contains('la cédula tiene')),
        reason: 'el pasaporte es alfanumérico — no se le cuentan dígitos',
      );
    });
  });

  // ── Migrado de v54_test.dart (ronda v54 · Fase 4) ──
  group('v54 · Sala · el tope existe y el Servidor falla temprano', () {
    test(
      'GF-A5: el tope de 120 se impone (list_full) y no retransmite',
      () async {
        final linkH = _FakeRoomLinkV54('wifi');
        final storeH = _storeV54();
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
      final store = _storeV54();
      store.prefs = await SharedPreferences.getInstance();
      final room = RoomController(
        store,
        linkFactory: (_) => _FakeRoomLinkV54('servidor'),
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

  group('v54 · Cuentas · la cabecera de país no miente', () {
    testWidgets('GF-B1: la cuenta BR encabeza como BRASIL (no VENEZUELA)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeV54();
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

  group('v54 · Unirse · la pista del PIN no pierde el dato', () {
    testWidgets('GF-B4: «llevas N · son 3 o 4» al marcar emojis', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeV54();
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

  // ── Migrado de v61_test.dart (ronda v61 · Fase 4) ──
  test(
    'verifySseSources rechaza saltos/inválidos y adjunta verificación (A2)',
    () {
      final previous = {
        'ves-bcv': liveV61(234.5, DateTime(2026, 12, 19, 9, 50)),
      };
      final incoming = {
        // Salto ~900 % (umbral 35 %): rechazo duro.
        'ves-bcv': RateEntry(rate: 2345, updatedAt: DateTime(2026, 12, 19, 10)),
        // No positivo: rechazo duro.
        'cop-trm': RateEntry(rate: -5, updatedAt: DateTime(2026, 12, 19, 10)),
        // Plausible sin base previa: acepta y VIAJA VERIFICADO.
        'usdt-ves': RateEntry(rate: 245, updatedAt: DateTime(2026, 12, 19, 10)),
      };
      final out = verifySseSources(
        incoming,
        previous,
        now: DateTime(2026, 12, 19, 10, 1),
      );
      expect(out.containsKey('ves-bcv'), isFalse);
      expect(out.containsKey('cop-trm'), isFalse);
      expect(out['usdt-ves']!.verification, isNotNull);
      expect(out['usdt-ves']!.verification!.valid, isTrue);
    },
  );

  test('filterPatchLww descarta campos viejos por (item, campo) (A6)', () {
    final seen = <String, int>{};
    // Escritura inicial ts=1000.
    final first = RoomProtocol.filterPatchLww(seen, 'i1', {
      'name': 'Arroz',
      'price': 10.0,
    }, 1000);
    expect(first, {'name': 'Arroz', 'price': 10.0});
    // Escritura más nueva del campo quantity: ts=1500.
    final q = RoomProtocol.filterPatchLww(seen, 'i1', {'quantity': 3}, 1500);
    expect(q, {'quantity': 3});
    // Parche retrasado (ts 500 < 1000): descartado COMPLETO.
    final late = RoomProtocol.filterPatchLww(seen, 'i1', {
      'name': 'Frijol',
    }, 500);
    expect(late, isEmpty);
    // Mixto por CAMPO con ts=1200: name (sello 1000) aplica; quantity
    // (sello 1500) se descarta — el orden de llegada ya no manda.
    final mixed = RoomProtocol.filterPatchLww(seen, 'i1', {
      'name': 'Maíz',
      'quantity': 2,
    }, 1200);
    expect(mixed, {'name': 'Maíz'});
    expect(seen['i1/name'], 1200);
    expect(seen['i1/quantity'], 1500);
    // Editar OTRO ítem no hereda el sello del primero.
    final other = RoomProtocol.filterPatchLww(seen, 'i2', {
      'name': 'Café',
    }, 600);
    expect(other, {'name': 'Café'});
    // Cliente sin sello (ts 0): pasa tal cual (compatibilidad).
    final legacy = RoomProtocol.filterPatchLww(seen, 'i3', {'name': 'X'}, 0);
    expect(legacy, {'name': 'X'});
  });

  test(
    'recordPatchLww estampa la escritura propia y frena el eco tarde (A6)',
    () {
      final seen = <String, int>{};
      RoomProtocol.recordPatchLww(seen, 'i1', {'name': 'Arroz'}, 1000);
      expect(seen['i1/name'], 1000);
      final late = RoomProtocol.filterPatchLww(seen, 'i1', {
        'name': 'Frijol',
      }, 900);
      expect(late, isEmpty);
    },
  );

  // ── Migrado de v63_test.dart (ronda v63 · Fase 4) ──
  group('v63 · GF-A1 · desmarcar en sala limpia la atribución', () {
    test('sanitizePatch: checkedBy null PRESENTE es un borrado (a \'\')', () {
      final out = RoomProtocol.sanitizePatch({'checkedBy': null});
      expect(out, isNotNull);
      expect(out!['checkedBy'], '');
    });

    test('sanitizePatch: \'\' sigue siendo clear válido y un nombre pasa', () {
      final out = RoomProtocol.sanitizePatch({'name': 'Café', 'checkedBy': ''});
      expect(out, isNotNull);
      expect(out!['name'], 'Café');
      expect(out['checkedBy'], '');
    });

    test(
      'applyRemoteRoomEvent: parche con checkedBy \'\' limpia el «marcó»',
      () {
        final store = AppStore.withData(
          AppData(settings: const Settings(onboarded: true)),
        );
        store.applyRemoteRoomEvent('item_add', {
          'item': {
            'id': 'i1',
            'name': 'Café',
            'quantity': 1,
            'price': 5,
            'currency': 'USD',
          },
        });
        store.applyRemoteRoomEvent('item_update', {
          'id': 'i1',
          'patch': {'checked': true, 'checkedBy': 'Ana'},
        });
        expect(store.cart.first.checkedBy, 'Ana');
        // El parche que hoy emitía null (y el anfitrión retransmitía SIN el
        // clear) ahora viaja como '' — el otro lado converge (§6).
        store.applyRemoteRoomEvent('item_update', {
          'id': 'i1',
          'patch': {'checked': false, 'checkedBy': ''},
        });
        expect(store.cart.first.checked, isFalse);
        expect(store.cart.first.checkedBy, isNull);
      },
    );
  });

  // ── Migrado de v65_test.dart (ronda v65 · Fase 4) ──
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
        'Fase 3: Enter encadena Producto → Cant. → Precio y AGREGA (G-B1 · sin tienda)',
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
          // Fase 3: SIN campo de tienda — Precio es el ÚLTIMO eslabón y
          // su Enter AGREGA el ítem (la tienda se elige en «Cerrar
          // compra»; el selector de moneda queda fuera de la cadena).
          expect(find.byKey(const Key('lista-tienda')), findsNothing);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(store.cart.length, 1);
          expect(store.cart.first.name, 'Café pilado');
          expect(
            store.cart.first.store,
            isNull,
            reason: 'sin tienda al capturar',
          );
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

  // ── Migrado de v69_test.dart (ronda v69 · Fase 4) ──
  group('v69 · Lista: la sala al tope, debajo del título', () {
    testWidgets('el banner de la sala nace sobre el héroe del total', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = _storeConTableroV69();
      await tester.pumpWidget(_hostV69(const ListaScreen(), store));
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

  // ── Migrado de v70_test.dart (ronda v70 · Fase 4) ──
  group('v70 · sala honesta: welcome y reintento', () {
    test('welcome con code \'\' NO borra la credencial del invitado', () async {
      final link = _FakeLinkV70('cerca');
      final c = RoomController(_storeV70(), linkFactory: (_) => link);
      final future = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // El anfitrión NO reenvía el código: un '' presente no puede borrar
      // la credencial que el invitado escribió (el pill de Sala Viva
      // quedaba hueco y «Copiar código» copiaba nada).
      link.inject('welcome', {
        'code': '',
        'roomName': 'Compras',
        'you': 'g7',
        'yourRole': 'editor',
        'members': [
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
        ],
        'items': <dynamic>[],
      });
      final err = await future;
      expect(err, isNull);
      expect(c.connected, isTrue);
      expect(c.code, 'ABC23456', reason: 'el «code: \'\'» no la borra');
      await c.leave();
    });

    test('retryLastJoin repite el intento con SUS MISMOS argumentos', () async {
      final link = _FakeLinkV70('cerca');
      final c = RoomController(_storeV70(), linkFactory: (_) => link);
      // Primer intento: el anfitrión no conoce esa sala (not_found).
      final first = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('room_error', {'reason': 'not_found'});
      final err1 = await first;
      expect(err1, 'No existe esa sala');
      expect(c.connected, isFalse);
      expect(
        c.canRetryLastJoin,
        isTrue,
        reason: 'el intento quedó grabado para el «Reintentar conexión»',
      );
      // El reintento: MISMO nombre, MISMO código — sin re-tipear nada.
      final future = c.retryLastJoin();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(link.dials, 2, reason: 're-dial con los mismos argumentos');
      expect(link.lastDialedCode, 'ABC23456');
      // Ahora el anfitrión responde bien: la sala cuaja.
      link.inject('welcome', {
        'roomName': 'Compras',
        'you': 'g7',
        'yourRole': 'editor',
        'members': [
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
        ],
        'items': <dynamic>[],
      });
      expect(await future, isNull);
      expect(c.connected, isTrue);
      await c.leave();
    });

    test('sin intento previo no hay reintento que ofrecer', () async {
      final link = _FakeLinkV70('cerca');
      final c = RoomController(_storeV70(), linkFactory: (_) => link);
      expect(c.canRetryLastJoin, isFalse);
      expect(await c.retryLastJoin(), 'No hay un intento que repetir');
    });
  });

  // ── Migrado de v71_test.dart (ronda v71 · Fase 4) ──
  group('v71 · GF-A1: el rechazo de validación no tumba la sala', () {
    test('list_full en sesión: el enlace SIGUE vivo y el aviso sale', () async {
      final link = _FakeLinkV71('cerca');
      final store = _storeV71();
      final c = RoomController(store, linkFactory: (_) => link);
      final future = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('welcome', {
        'roomName': 'Compras',
        'you': 'g7',
        'yourRole': 'editor',
        'members': [
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
        ],
        'items': <dynamic>[],
      });
      expect(await future, isNull);
      expect(c.connected, isTrue);
      // El anfitrión rechaza una mutación de VALIDACIÓN (ítem 121 con
      // kRoomListCap = 120) — antes pasaba el estado a error: el sello
      // «Enlace caído» mentía (el enlace sigue CONNECTED y la lista sigue
      // viviendo) y las mutaciones del invitado quedaban mudas.
      link.inject('room_error', {'reason': 'list_full'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        c.connected,
        isTrue,
        reason: 'un rechazo de validación NO es un enlace caído',
      );
      expect(c.status, RoomStatus.connected);
      expect(
        c.lastError,
        'La sala llegó a 120 ítems',
        reason: 'el aviso vive en lastError (el banner lo pinta)',
      );
      await c.leave();
    });

    test('host_lost en sesión SÍ tumba: sala/enlace muerta → error', () async {
      final link = _FakeLinkV71('cerca');
      final store = _storeV71();
      final c = RoomController(store, linkFactory: (_) => link);
      final future = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('welcome', {
        'roomName': 'Compras',
        'you': 'g7',
        'yourRole': 'editor',
        'members': [
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
        ],
        'items': <dynamic>[],
      });
      expect(await future, isNull);
      link.inject('room_error', {'reason': 'host_lost'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.connected, isFalse);
      expect(c.status, RoomStatus.error);
      expect(c.lastError, 'Se perdió al anfitrión');
      expect(c.canRetryLastJoin, isTrue);
      await c.leave();
    });
  });

  group('v71 · deuda v70: la Sala Viva widget dice la verdad por estado', () {
    testWidgets('conectada: subtítulo en vivo y el código a la vista', (
      tester,
    ) async {
      final link = _FakeLinkV71('cerca');
      final store = _storeV71();
      final c = RoomController(store, linkFactory: (_) => link);
      final future = c.join(name: 'Ana', code: 'ABC23456');
      await tester.pump(const Duration(milliseconds: 30));
      link.inject('welcome', {
        'roomName': 'Compras',
        'you': 'g7',
        'yourRole': 'editor',
        'members': [
          {'id': 'host', 'name': 'Isa', 'role': 'host'},
        ],
        'items': <dynamic>[],
      });
      await tester.pump(const Duration(milliseconds: 30));
      expect(await future, isNull);
      await _pumpSalaV71(tester, c, store);
      expect(
        find.textContaining('En vivo'),
        findsOneWidget,
        reason: 'subtítulo por estado connected',
      );
      expect(
        find.text('ABC23456'),
        findsWidgets,
        reason: 'el pill del código muestra la credencial del invitado',
      );
      expect(find.text('Reintentar conexión'), findsNothing);
      await c.leave();
      await tester.pump();
    });

    testWidgets('conectando: carrusel y «Conectando por…», sin Reintentar', (
      tester,
    ) async {
      final link = _FakeLinkV71('cerca', autoConnect: false);
      final store = _storeV71();
      final c = RoomController(store, linkFactory: (_) => link);
      unawaited(c.join(name: 'Ana', code: 'ABC23456'));
      await tester.pump(const Duration(milliseconds: 30));
      expect(link.dials, 1);
      await _pumpSalaV71(tester, c, store);
      expect(
        find.text('Conectando por Cerca…'),
        findsWidgets,
        reason:
            'subtítulo por estado connecting (el carrusel repite el '
            'texto — dos nodos legítimos)',
      );
      expect(
        find.text('Cancelar'),
        findsOneWidget,
        reason: 'el carrusel _Conectando es cancelable',
      );
      expect(
        find.text('Reintentar conexión'),
        findsNothing,
        reason: 'Reintentar es del ESTADO error, no del connecting',
      );
      await c.leave();
      await tester.pump();
      // El guardián del connecting (dial + 30 s) es one-shot: el reloj
      // fake lo agota aquí para no dejar timers colgando al desmontar.
      await tester.pump(const Duration(seconds: 61));
    });

    testWidgets(
      'error: subtítulo corto (GF-B20) + mensaje real + Reintentar que '
      're-dial el mismo código',
      (tester) async {
        final link = _FakeLinkV71('cerca');
        final store = _storeV71();
        final c = RoomController(store, linkFactory: (_) => link);
        final future = c.join(name: 'Ana', code: 'ABC23456');
        await tester.pump(const Duration(milliseconds: 30));
        link.inject('welcome', {
          'roomName': 'Compras',
          'you': 'g7',
          'yourRole': 'editor',
          'members': [
            {'id': 'host', 'name': 'Isa', 'role': 'host'},
          ],
          'items': <dynamic>[],
        });
        await tester.pump(const Duration(milliseconds: 30));
        expect(await future, isNull);
        link.inject('room_error', {'reason': 'host_lost'});
        await tester.pump(const Duration(milliseconds: 30));
        await _pumpSalaV71(tester, c, store);
        expect(
          find.text('Error de conexión'),
          findsOneWidget,
          reason:
              'GF-B20: subtítulo CORTO — el lastError largo se leía a '
              '~5 px dentro del FittedBox de la cabecera',
        );
        expect(
          find.text('Se perdió al anfitrión'),
          findsOneWidget,
          reason: 'el mensaje completo vive en el aviso del cuerpo',
        );
        expect(find.text('Reintentar conexión'), findsOneWidget);
        await tester.tap(find.text('Reintentar conexión'));
        await tester.pump();
        expect(link.dials, 2, reason: 'retryLastJoin re-dial');
        expect(
          link.lastDialedCode,
          'ABC23456',
          reason: 'MISMO código — sin re-tipear nada',
        );
        await c.leave();
        await tester.pump();
      },
    );

    testWidgets(
      'GF-A4: el descuento real cierra las hojas abiertas y vuelve a la '
      'Lista',
      (tester) async {
        final link = _FakeLinkV71('cerca');
        final store = _storeV71();
        final c = RoomController(store, linkFactory: (_) => link);
        final future = c.join(name: 'Ana', code: 'ABC23456');
        await tester.pump(const Duration(milliseconds: 30));
        link.inject('welcome', {
          'roomName': 'Compras',
          'you': 'g7',
          'yourRole': 'editor',
          'members': [
            {'id': 'host', 'name': 'Isa', 'role': 'host'},
          ],
          'items': <dynamic>[],
        });
        await tester.pump(const Duration(milliseconds: 30));
        expect(await future, isNull);
        await _pumpSalaV71(tester, c, store);
        // Una hoja abierta (gobierno de persona) sobre la sala.
        final ctx = tester.element(find.byType(SalaVivaScreen));
        unawaited(
          showModalBottomSheet<void>(
            context: ctx,
            builder: (_) =>
                const Scaffold(body: Center(child: Text('Hoja de gobierno'))),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Hoja de gobierno'), findsOneWidget);
        // La sala se cierra de verdad: las hojas montadas en el root
        // navigator NO quedaban cerradas por go() — flotaban sobre la Lista
        // con botones que actuaban sobre un controlador muerto.
        await c.leave();
        await tester.pumpAndSettle();
        expect(
          find.text('Hoja de gobierno'),
          findsNothing,
          reason: 'GF-A4: las hojas se cierran ANTES de navegar',
        );
        expect(find.byType(SalaVivaScreen), findsNothing);
        expect(
          find.text('La Lista'),
          findsOneWidget,
          reason: 'el desconecto real devuelve a la Lista',
        );
      },
    );
  });

  // ── Migrado de v72_test.dart (ronda v72 · Fase 4) ──
  group('v72 · GF-A9: bad_remove/bad_items en sesión NO tumban la sala', () {
    for (final motivo in ['bad_remove', 'bad_items']) {
      test('$motivo en sesión: el enlace SIGUE vivo y el aviso sale', () async {
        final link = _FakeLinkV72('cerca');
        final store = _storeV72();
        final c = await _invitadoConItemV72(link, store);
        expect(c.connected, isTrue);
        // El anfitrión rechaza una mutación de VALIDACIÓN (item_remove sin
        // id · list_replace insalible) — antes pasaba el estado a error con
        // el enlace CONNECTED: el defecto GF-A1 v71 por otra puerta.
        link.inject('room_error', {'reason': motivo});
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          c.connected,
          isTrue,
          reason: 'un rechazo de validación NO es un enlace caído',
        );
        expect(c.status, RoomStatus.connected);
        expect(c.lastError, isNotEmpty, reason: 'el aviso vive en lastError');
        await c.leave();
      });
    }
  });

  group('v72 · GF-A12: el LWW también decide en el salto invitado', () {
    test(
      'parche retransmitido MÁS VIEJO que mi escritura: se descarta',
      () async {
        final link = _FakeLinkV72('cerca');
        final store = _storeV72();
        final c = await _invitadoConItemV72(link, store);
        // Escritura propia del invitado: el parche viaja con sello ts y la
        // memoria LWW local lo registra.
        final item = store.cart.firstWhere((x) => x.id == 'i1');
        store.updateCartItem('i1', item.copyWith(checked: true));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final propio = link.sent.lastWhere((s) => s.type == 'item_update');
        final ts = propio.payload['ts'] as int;
        expect(store.cart.firstWhere((x) => x.id == 'i1').checked, isTrue);
        // El anfitrión retransmite un parche de otro invitado con ts ORIGINAL
        // MÁS VIEJO que la escritura propia en vuelo (el clásico del relevo
        // atrasado) — antes se aplicaba igual: el invitado veía su valor irse
        // y volver (§6 LWW solo a un salto).
        link.inject('item_update', {
          'id': 'i1',
          'patch': {'checked': false},
          'ts': ts - 10000,
        }, 'host');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          store.cart.firstWhere((x) => x.id == 'i1').checked,
          isTrue,
          reason: 'el parche viejo no pisa la escritura propia (LWW invitado)',
        );
        await c.leave();
      },
    );

    test(
      'parche retransmitido MÁS NUEVO que mi escritura: se aplica',
      () async {
        final link = _FakeLinkV72('cerca');
        final store = _storeV72();
        final c = await _invitadoConItemV72(link, store);
        final item = store.cart.firstWhere((x) => x.id == 'i1');
        store.updateCartItem('i1', item.copyWith(checked: true));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final propio = link.sent.lastWhere((s) => s.type == 'item_update');
        final ts = propio.payload['ts'] as int;
        // Otro invitado marcó DESPUÉS — el anfitrión retransmite su ts.
        link.inject('item_update', {
          'id': 'i1',
          'patch': {'checked': false},
          'ts': ts + 10000,
        }, 'host');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          store.cart.firstWhere((x) => x.id == 'i1').checked,
          isFalse,
          reason: 'el parche nuevo se aplica — el filtro solo corta el viejo',
        );
        await c.leave();
      },
    );
  });

  group('v72 · GF-A11: el aviso de mutación es POR ESTADO', () {
    testWidgets('conectando: «Conectando…», jamás «El enlace está caído»', (
      tester,
    ) async {
      final link = _FakeLinkV72('cerca', autoConnect: false);
      final store = _storeV72();
      final c = RoomController(store, linkFactory: (_) => link);
      unawaited(c.join(name: 'Ana', code: 'ABC23456'));
      await tester.pump(const Duration(milliseconds: 30));
      expect(link.dials, 1);
      await _pumpSalaV72(tester, c, store);
      expect(
        find.text('Conectando por Cerca…'),
        findsWidgets,
        reason: 'la sala está EN FASE connecting (carrusel v70)',
      );
      // Captura rápida en la lista compartida mientras conecta: el «+» de
      // alta rápida es el ÚNICO icono plus de la pantalla en este estado.
      await tester.enterText(find.byType(TextField).first, 'Café');
      await tester.pump();
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.textContaining('Conectando…: tus cambios por ahora son locales'),
        findsOneWidget,
        reason:
            'GF-A11: el mensaje cierto para el estado conectando, fusionado '
            'con la confirmación en UN solo toast (dos seguidos se '
            'tragaban — hideCurrentSnackBar)',
      );
      expect(
        find.textContaining('«Café» en la lista'),
        findsOneWidget,
        reason: 'la confirmación de la mutación sigue presente',
      );
      expect(
        find.textContaining('El enlace está caído'),
        findsNothing,
        reason: 'el enlace NO está caído: se está estableciendo',
      );
      expect(
        store.cart.where((x) => x.name == 'Café'),
        isNotEmpty,
        reason: 'la captura local SÍ procede (avisar, no bloquear)',
      );
      await c.leave();
      await tester.pump();
      // El guardián del connecting (dial + 30 s) es one-shot: el reloj
      // fake lo agota aquí para no dejar timers colgando al desmontar.
      await tester.pump(const Duration(seconds: 61));
    });
  });
}

// ── Helpers de la ronda v46 (migrados de v46_test.dart) ──
(int, int) pngDims(Uint8List bytes) {
  expect(bytes[0], 0x89, reason: 'firma PNG');
  final w =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final h =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return (w, h);
}

// ── Helpers de la ronda v52 (migrados de v52_test.dart) ──
AppStore _storeV52() => AppStore.withData(const AppData());

/// Enlace que se CUELGA en dial(): nunca resuelve, nunca cambia de estado
/// — el transporte mudo que dejaba la sala «cargando» para siempre.
class _MuteLinkV52 extends FakeLinkV52 {
  _MuteLinkV52() : super('cerca');
  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    dialed = true;
    lastDialedCode = roomCode;
    lastDialedRoomId = roomId;
    // MUDO: ni setStatus ni return — se queda colgado.
    await Completer<void>().future;
  }
}

/// Copia mínima del FakeLink de room_test.dart (el original es privado de
/// ese archivo): graba lo enviado y deja inyectar lo que llega.
class FakeLinkV52 implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  FakeLinkV52(this.modeId);
  @override
  final String modeId;
  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();
  @override
  RoomStatus status = RoomStatus.disconnected;
  bool hostStarted = false;
  bool dialed = false;
  String? lastDialedCode;
  String? lastDialedRoomId;
  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;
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
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    hostStarted = true;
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
    dialed = true;
    lastDialedCode = roomCode;
    lastDialedRoomId = roomId;
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    sent.add((to: '*', type: type, payload: payload));
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {
    setStatus(RoomStatus.disconnected);
  }
}

// ── Helpers de la ronda v54 (migrados de v54_test.dart) ──
class _FakeRoomLinkV54 implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  _FakeRoomLinkV54(this.modeId);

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

AppStore _storeV54({Map<String, double>? manualPairs}) => AppStore.withData(
  AppData(
    settings: const Settings(onboarded: true),
    manualPairRates: manualPairs ?? const {},
  ),
);

// ── Helpers de la ronda v61 (migrados de v61_test.dart) ──
RateEntry liveV61(double rate, DateTime at) =>
    RateEntry(rate: rate, updatedAt: at);

RateEntry snapV61(double rate, DateTime at) =>
    RateEntry(rate: rate, updatedAt: at, isSnapshotFallback: true);

// ── Helpers de la ronda v65 (migrados de v65_test.dart) ──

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

// ── Helpers de la ronda v69 (migrados de v69_test.dart) ──
AppStore _storeConTableroV69() {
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

Widget _hostV69(Widget home, AppStore store) {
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

// ── Helpers de la ronda v70 (migrados de v70_test.dart) ──
AppStore _storeV70() => AppStore.withData(const AppData());

class _FakeLinkV70 implements RoomLink {
  _FakeLinkV70(this.modeId);

  @override
  final String modeId;

  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  RoomStatus status = RoomStatus.disconnected;

  int dials = 0;
  String? lastDialedCode;

  @override
  String get resolvedRoomId => '';

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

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
    dials++;
    lastDialedCode = roomCode;
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    sent.add((to: '*', type: type, payload: payload));
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {
    setStatus(RoomStatus.disconnected);
  }
}

// ── Helpers de la ronda v71 (migrados de v71_test.dart) ──
AppStore _storeV71() => AppStore.withData(const AppData());

Future<void> _pumpSalaV71(
  WidgetTester tester,
  RoomController c,
  AppStore store,
) async {
  // Router mínimo: el listener de la Sala Viva hace context.go('/lista')
  // al desconecto real — en MaterialApp plano eso revienta. También da la
  // ruta /lista para el guardián GF-A4.
  final router = GoRouter(
    initialLocation: '/sala',
    routes: [
      GoRoute(path: '/sala', builder: (_, _) => const SalaVivaScreen()),
      GoRoute(
        path: '/lista',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('La Lista'))),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        roomControllerProvider.overrideWith((ref) => c, disposeNotifier: false),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.pump();
}

class _FakeLinkV71 implements RoomLink {
  _FakeLinkV71(this.modeId, {this.autoConnect = true});

  @override
  final String modeId;

  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  RoomStatus status = RoomStatus.disconnected;

  bool autoConnect;
  int dials = 0;
  String? lastDialedCode;

  @override
  String get resolvedRoomId => '';

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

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
    dials++;
    lastDialedCode = roomCode;
    if (autoConnect) setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    sent.add((to: '*', type: type, payload: payload));
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {
    setStatus(RoomStatus.disconnected);
  }
}

// ── Helpers de la ronda v72 (migrados de v72_test.dart) ──
AppStore _storeV72() => AppStore.withData(const AppData());

Future<void> _pumpSalaV72(
  WidgetTester tester,
  RoomController c,
  AppStore store,
) async {
  // Router mínimo: el listener de la Sala Viva hace context.go('/lista')
  // al desconecto real — en MaterialApp plano eso revienta.
  final router = GoRouter(
    initialLocation: '/sala',
    routes: [
      GoRoute(path: '/sala', builder: (_, _) => const SalaVivaScreen()),
      GoRoute(
        path: '/lista',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('La Lista'))),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        roomControllerProvider.overrideWith((ref) => c, disposeNotifier: false),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.pump();
}

class _FakeLinkV72 implements RoomLink {
  _FakeLinkV72(this.modeId, {this.autoConnect = true});

  @override
  final String modeId;

  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  RoomStatus status = RoomStatus.disconnected;

  bool autoConnect;
  int dials = 0;
  String? lastDialedCode;

  @override
  String get resolvedRoomId => '';

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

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
    dials++;
    lastDialedCode = roomCode;
    if (autoConnect) setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    sent.add((to: '*', type: type, payload: payload));
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    sent.add((to: id, type: type, payload: payload));
  }

  @override
  Future<void> disconnect() async {
    setStatus(RoomStatus.disconnected);
  }
}

Future<RoomController> _invitadoConItemV72(
  _FakeLinkV72 link,
  AppStore store,
) async {
  final c = RoomController(store, linkFactory: (_) => link);
  final future = c.join(name: 'Ana', code: 'ABC23456');
  await Future<void>.delayed(const Duration(milliseconds: 20));
  link.inject('welcome', {
    'roomName': 'Compras',
    'you': 'g7',
    'yourRole': 'editor',
    'members': [
      {'id': 'host', 'name': 'Isa', 'role': 'host'},
    ],
    'items': [
      {
        'id': 'i1',
        'name': 'Café',
        'quantity': 1,
        'price': 0,
        'currency': 'USD',
      },
    ],
  });
  expect(await future, isNull);
  return c;
}

// ── Helpers de la ronda v53 (migrados de v53_test.dart) ──

/// Enlace que revienta en dial(): para la cortina del fallo con Reintentar.
class _FailDialLinkV53 implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  _FailDialLinkV53({this.onDial});
  final void Function(int call)? onDial;
  int _calls = 0;
  @override
  final String modeId = 'cerca';
  @override
  RoomStatus status = RoomStatus.disconnected;
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();
  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;
  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    _calls++;
    onDial?.call(_calls);
    throw Exception('boom');
  }

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {}
  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {}
  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {}
  @override
  Future<void> disconnect() async {}
  void dispose() {
    _events.close();
    _statuses.close();
  }
}

/// Enlace que cuelga en startHost(): la cortina de CREAR queda viva para
/// fotografiar los pasos del creador.
class _HangHostLinkV53 implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  @override
  final String modeId = 'cerca';
  @override
  RoomStatus status = RoomStatus.disconnected;
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();
  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;
  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {}
  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    // Cuelga: la cortina del «Preparando tu sala» queda arriba.
    await Completer<void>().future;
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {}
  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {}
  @override
  Future<void> disconnect() async {}
  void dispose() {
    _events.close();
    _statuses.close();
  }
}
