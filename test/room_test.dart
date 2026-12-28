/// ─── Tests de la sala P2P (v19.0 · reescrita desde 0) ───────────────────────
/// El seam RoomLink permite probar TODO el protocolo sin red ni
/// plataforma: un enlace falso graba lo enviado y deja inyectar lo que
/// llega. Se cubre: crear (host), unirse (hello→welcome), el bug histórico
/// del rol ambiguo (un host NUNCA arranca como descubridor), gobierno de
/// roles, cierre, caída del anfitrión y las reglas del protocolo.
library;

import 'dart:async';
import 'dart:convert';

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
}
