/// ─── Tests v72 · credencial única, LWW invitado, avisos por estado ─────────
/// Guardianes de la ronda v72 (Goldfish A/B):
/// · GF-A9: los otros dos rechazos de VALIDACIÓN que el anfitrión emite en
///   sesión (bad_remove · bad_items) NO tumban la sala del invitado —
///   gemelos del GF-A1 v71 que quedaron fuera del set;
/// · GF-A12: el filtro LWW también corre en el SALTO INVITADO — un parche
///   retransmitido más viejo que la escritura propia en vuelo NO se aplica;
///   uno más nuevo SÍ;
/// · GF-A11: el aviso de la puerta de mutación es POR ESTADO — durante
///   «Conectando…» el enlace NO está caído y el mensaje viejo mentía;
/// · GF-B26: el estado leído/no leído del centro de avisos viaja en el
///   NOMBRE accesible de la fila (TalkBack ya no lo pierde).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/room/sala_viva.dart';
import 'package:valorave/features/shell/notifs_center.dart';
import 'package:valorave/providers/room_provider.dart';
import 'package:valorave/providers/store_provider.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';

AppStore _store() => AppStore.withData(const AppData());

Future<void> _pumpSala(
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

/// Enlace falso (el seam de room_test/v71_test): graba lo enviado y deja
/// inyectar lo que llega — sin radio de por medio. [autoConnect] false
/// para estudiar la fase «Conectando…».
class _FakeLink implements RoomLink {
  _FakeLink(this.modeId, {this.autoConnect = true});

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

/// Une al invitado y cuaja la sala con un ítem compartido del anfitrión.
Future<RoomController> _invitadoConItem(_FakeLink link, AppStore store) async {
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

void main() {
  group('v72 · GF-A9: bad_remove/bad_items en sesión NO tumban la sala', () {
    for (final motivo in ['bad_remove', 'bad_items']) {
      test('$motivo en sesión: el enlace SIGUE vivo y el aviso sale', () async {
        final link = _FakeLink('cerca');
        final store = _store();
        final c = await _invitadoConItem(link, store);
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
        final link = _FakeLink('cerca');
        final store = _store();
        final c = await _invitadoConItem(link, store);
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
        final link = _FakeLink('cerca');
        final store = _store();
        final c = await _invitadoConItem(link, store);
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
      final link = _FakeLink('cerca', autoConnect: false);
      final store = _store();
      final c = RoomController(store, linkFactory: (_) => link);
      unawaited(c.join(name: 'Ana', code: 'ABC23456'));
      await tester.pump(const Duration(milliseconds: 30));
      expect(link.dials, 1);
      await _pumpSala(tester, c, store);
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

  group('v72 · GF-B26: leído/no leído viaja en el nombre accesible', () {
    testWidgets('fila sin leer dice «Sin leer · título»; leída, solo título', (
      tester,
    ) async {
      final sem = tester.ensureSemantics();
      final store = _store();
      store.pushNotification(
        kind: NotifKind.spike,
        title: 'La tasa subió',
        body: 'El BCV publicó 250 Bs por USD.',
      );
      store.pushNotification(
        kind: NotifKind.info,
        title: 'Bienvenida',
        body: 'Tu libreta está lista.',
      );
      // pushNotification inserta al FRENTE: la más nueva (Bienvenida) queda
      // primera — esa se marca LEÍDA, «La tasa subió» queda pendiente.
      store.markRead(store.notifs.first.id);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: NotificationCenterBody()),
          ),
        ),
      );
      await tester.pump();
      // El nodo Semantics de la fila se FUSIONA con el texto de la fila —
      // el match del nombre se hace con RegExps ancladas.
      expect(
        find.bySemanticsLabel(RegExp('^Sin leer · La tasa subió')),
        findsOneWidget,
        reason: 'el estado pendiente se anuncia en el NOMBRE',
      );
      expect(
        find.bySemanticsLabel(RegExp('^Bienvenida')),
        findsOneWidget,
        reason: 'la fila leída NO lleva el prefijo',
      );
      expect(
        find.bySemanticsLabel(RegExp('Sin leer · Bienvenida')),
        findsNothing,
      );
      sem.dispose();
    });
  });
}
