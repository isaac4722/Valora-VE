/// ─── Tests v71 · el rechazo honesto, el canal cancelable y la Sala Viva ────
/// Guardianes de la ronda v71 (Goldfish A/B + deuda widget de la v70):
/// · GF-A1: un room_error de VALIDACIÓN en sesión (list_full) NO tumba la
///   sala del invitado — el enlace sigue vivo y la lista sincronizada;
///   los motivos de sala/enlace muerta (host_lost) SÍ pasan a error;
/// · GF-A2: la descarga del canal dev es CANCELABLE — un CancelToken
///   cancelado corta dio (DioExceptionType.cancel) sin colgar;
/// · GF-B16: los ± del VeStepper son botones NOMBRADOS para TalkBack;
/// · deuda v70: la Sala Viva widget real dice la VERDAD por estado
///   (conectada · conectando · error) y el descuento real cierra las hojas
///   y vuelve a la Lista (GF-A4) con subtítulo corto en error (GF-B20).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/room/sala_viva.dart';
import 'package:valorave/providers/room_provider.dart';
import 'package:valorave/providers/store_provider.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';
import 'package:valorave/services/instalador_apk.dart';
import 'package:valorave/widgets/ve/controls.dart';

AppStore _store() => AppStore.withData(const AppData());

Future<void> _pumpSala(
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

/// Enlace falso (el seam de room_test/v70_test): graba lo enviado y deja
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

void main() {
  group('v71 · GF-A1: el rechazo de validación no tumba la sala', () {
    test('list_full en sesión: el enlace SIGUE vivo y el aviso sale', () async {
      final link = _FakeLink('cerca');
      final store = _store();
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
      final link = _FakeLink('cerca');
      final store = _store();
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

  group('v71 · GF-A2: la descarga del canal dev es cancelable', () {
    test(
      'CancelToken cancelado → dio corta con DioExceptionType.cancel',
      () async {
        final dir = await Directory.systemTemp.createTemp('v71_instalador');
        final inst = InstaladorApk(dio: Dio()..httpClientAdapter = _NoRed());
        final token = CancelToken()..cancel();
        await expectLater(
          inst.descargar(
            url: 'https://ejemplo/valorave.apk',
            nombre: 'valorave.apk',
            carpetaBase: dir.path,
            cancelToken: token,
          ),
          throwsA(
            isA<DioException>().having(
              (e) => e.type,
              'tipo de fallo',
              DioExceptionType.cancel,
            ),
          ),
        );
      },
    );
  });

  group('v71 · GF-B16: los ± del VeStepper tienen nombre y rol', () {
    testWidgets('Semantics(button) con «Quitar una de X» / «Agregar una a X»', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: VeStepper(value: 2, onChanged: (v) {}, semantic: 'Café'),
            ),
          ),
        ),
      );
      await tester.pump();
      final quitar = find.bySemanticsLabel('Quitar una de Café');
      final agregar = find.bySemanticsLabel('Agregar una a Café');
      expect(quitar, findsOneWidget, reason: 'el − ya no es anónimo');
      expect(agregar, findsOneWidget, reason: 'el + ya no es anónimo');
      expect(tester.getSemantics(quitar).flagsCollection.isButton, isTrue);
      expect(tester.getSemantics(agregar).flagsCollection.isButton, isTrue);
    });
  });

  group('v71 · deuda v70: la Sala Viva widget dice la verdad por estado', () {
    testWidgets('conectada: subtítulo en vivo y el código a la vista', (
      tester,
    ) async {
      final link = _FakeLink('cerca');
      final store = _store();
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
      await _pumpSala(tester, c, store);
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
        final link = _FakeLink('cerca');
        final store = _store();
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
        await _pumpSala(tester, c, store);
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
        final link = _FakeLink('cerca');
        final store = _store();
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
        await _pumpSala(tester, c, store);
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
}

/// Adaptador de dio sin red: si llegara a llamarse, el test está mal
/// planteado (la cancelación correcta corta ANTES del adapter).
class _NoRed implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelReceiveProgress,
  ) async {
    throw StateError('la descarga cancelada jamás debió llegar a la red');
  }

  @override
  void close({bool force = false}) {}
}
