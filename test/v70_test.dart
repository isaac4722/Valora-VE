/// ─── Tests v70 · la sala honesta y el canal dev rodante ─────────────────────
/// Guardianes de la ronda v70 (el bug Cerca del dueño):
/// · el welcome ya NO borra el código del invitado con un '' presente —
///   el pill de Sala Viva quedaba hueco mintiendo «0 ítems / sin código»;
/// · «Reintentar conexión» repite el ÚLTIMO intento con sus mismos
///   argumentos (retryLastJoin);
/// · el actualizador lee la versión REAL del dev-version.json que el
///   workflow adjunta a la pre-release rodante «dev-latest» (sin red: el
///   adaptador de dio devuelve el cuerpo crudo, el mismo seam del
///   actualizaciones_test).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/github_releases.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';

AppStore _store() => AppStore.withData(const AppData());

/// Enlace falso (el mismo seam de room_test.dart): graba lo enviado y deja
/// inyectar lo que llega — sin radio de por medio.
class _FakeLink implements RoomLink {
  _FakeLink(this.modeId);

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

  void inject(String type, Map<String, dynamic> payload,
      [String fromId = '']) {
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

void main() {
  group('v70 · sala honesta: welcome y reintento', () {
    test(
      'welcome con code \'\' NO borra la credencial del invitado',
      () async {
        final link = _FakeLink('cerca');
        final c = RoomController(_store(), linkFactory: (_) => link);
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
      },
    );

    test('retryLastJoin repite el intento con SUS MISMOS argumentos',
        () async {
      final link = _FakeLink('cerca');
      final c = RoomController(_store(), linkFactory: (_) => link);
      // Primer intento: el anfitrión no conoce esa sala (not_found).
      final first = c.join(name: 'Ana', code: 'ABC23456');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      link.inject('room_error', {'reason': 'not_found'});
      final err1 = await first;
      expect(err1, 'No existe esa sala');
      expect(c.connected, isFalse);
      expect(c.canRetryLastJoin, isTrue,
          reason: 'el intento quedó grabado para el «Reintentar conexión»');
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
      final link = _FakeLink('cerca');
      final c = RoomController(_store(), linkFactory: (_) => link);
      expect(c.canRetryLastJoin, isFalse);
      expect(await c.retryLastJoin(), 'No hay un intento que repetir');
    });
  });

  group('v70 · actualizador: la versión real del canal rodante', () {
    test('versionDev lee el dev-version.json del adjunto', () async {
      final dio = Dio()
        ..httpClientAdapter = _AdaptadorFijo(200, {
          'version': '1.19.0-beta+94',
          'buildNumber': 512,
          'commit': 'deadbeef',
        });
      final r = ReleaseInfo.fromJson({
        'tag_name': 'dev-latest',
        'name': 'ValoraVE dev-latest',
        'prerelease': true,
        'assets': [
          {
            'name': 'dev-version.json',
            'size': 96,
            'browser_download_url': 'https://ejemplo/dev-version.json',
          },
        ],
      });
      final v = await GithubReleasesClient(dio: dio).versionDev(r);
      expect(v?.bonito, '1.19.0-beta+94');
    });

    test('versionDev SIN adjunto: null directo, sin tocar la red', () async {
      final r = ReleaseInfo.fromJson({
        'tag_name': 'dev-latest',
        'assets': const <dynamic>[],
      });
      expect(await GithubReleasesClient().versionDev(r), isNull);
    });
  });
}

/// Adaptador de dio sin red (el mismo seam del actualizaciones_test):
/// devuelve el cuerpo crudo que el workflow escribiría en dev-version.json.
class _AdaptadorFijo implements HttpClientAdapter {
  _AdaptadorFijo(this.codigo, this.cuerpo);

  final int codigo;
  final Object cuerpo;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelReceiveProgress,
  ) async {
    return ResponseBody(
      Stream.value(utf8.encode(jsonEncode(cuerpo))),
      codigo,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
