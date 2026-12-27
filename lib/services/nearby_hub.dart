/// ─── NearbyHub · Google Nearby Connections (WiFi-Direct/BT/BLE, P2P_STAR) ──
/// Creador de sala = anfitrión (advertise) que retransmite (hub); invitados
/// hacen discover+requestConnection. El protocolo lista-sync viaja como
/// payloads de bytes JSON 1:1 igual que el servidor socket.io.
///
/// Filtrado «solo esta app»: el serviceId es exclusivo de ValoraVE
/// ([kServiceId]) y el endpointName lleva la identidad + metadata de la sala
/// («VALORAVE|{json}») — el descubrimiento solo muestra endpoints cuyo nombre
/// parsea como anuncio de la app. La verificación PIN+emoji ocurre después,
/// a nivel protocolo (room_transport).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';

import '../room/room_transport.dart';

/// v48 (COD-2): los bytes de un par Nearby son UTF-8 (emit() los envía con
/// utf8.encode); antes se decodificaban con String.fromCharCodes, que
/// mapea byte a byte como Latin-1 y convertía cada acento en mojibake
/// («Café» → «CafÃ©») en ambos sentidos. allowMalformed: un byte suelto
/// de un par defectuoso no revienta la recepción (se sustituye, nunca lanza).
@visibleForTesting
String decodePeerPayload(Uint8List bytes) =>
    utf8.decode(bytes, allowMalformed: true);

class NearbyHubImpl {
  /// ServiceId existente del proyecto — separa a ValoraVE de cualquier otra
  /// app que use Nearby en el mismo lugar.
  static const String kServiceId = 've.valorave.listasync';
  static const String kAdPrefix = 'VALORAVE|';
  static const int kMaxMembers = 10;

  RoomStatus _status = RoomStatus.disconnected;
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();
  final _ads = StreamController<Map<String, dynamic>>.broadcast();
  final Map<String, String> _endpoints = {}; // endpointId → nombre
  bool _isHost = false;
  bool _joined = false;
  bool _scanning = false;
  String _myName = 'Comprador';
  String _roomId = '';
  String _roomName = '';
  bool _roomPublic = true;
  String? _targetEndpointId;

  /// v70: corta los dial dobles mientras `requestConnection` está en el
  /// aire — el discovery puede reportar OTRO endpoint antes de que la
  /// solicitud al primero termine. v72 (GF-A8): «en el aire» dura hasta
  /// el RESULTADO (onConnectionResult) — el acuse del Task NO suelta el
  /// candado; disconnect() re-arma.
  bool _dialing = false;

  /// v70: pares cuyo intento de conexión YA falló en ESTE dial — la unión
  /// manual no se bloquea en el primero: los fallados no se repiten.
  final Set<String> _triedIds = {};

  /// v71 (GF-A3): candidatos descubiertos mientras un dial está en el
  /// aire — NO se descartan: se encolan y el siguiente entra al soltar
  /// [_dialing] si la sala sigue conectando (el fallado no se repite).
  final List<String> _candidates = <String>[];

  /// v70: nombres de pares vistos en `initiated` que TODAVÍA no cuajaron
  /// — el registro real en [_endpoints] ocurre al CONNECTED (nada de
  /// endpoints fantasma en la difusión).
  final Map<String, String> _pendingNames = {};

  RoomStatus get status => _status;
  Stream<RoomEvent> get events => _events.stream;
  Stream<RoomStatus> get statusStream => _statuses.stream;

  /// Anuncios de salas vistas (escaneo): {via, r, endpointId, name, host,
  /// pub}. Solo salas públicas llegan aquí con metadata completa — y la
  /// identidad `r` (roomId) SIEMPRE viaja: sin ella el controlador
  /// descarta el avistamiento (v41/ZOO-2).
  Stream<Map<String, dynamic>> get roomAds => _ads.stream;

  bool get isHost => _isHost;
  int get endpointCount => _endpoints.length;

  void _setStatus(RoomStatus s) {
    _status = s;
    _statuses.add(s);
  }

  /// SDK de Android (para pedir solo los permisos que aplican a ESTE nivel).
  /// Si no se puede leer, asume una API moderna (33) — prudente.
  Future<int> _androidSdk() async {
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      return info.version.sdkInt;
    } catch (_) {
      return 33;
    }
  }

  /// Pide los permisos que Nearby necesita en ESTE nivel de Android
  /// (permission_handler): API 31+ → BLUETOOTH_SCAN/ADVERTISE/CONNECT;
  /// API 33+ → + NEARBY_WIFI_DEVICES; API ≤30 → ACCESS_FINE_LOCATION
  /// (Nearby lo exige para el scan). Antes era un stub que devolvía true y
  /// la sala «no hacía nada»: sin el permiso concedido, advertise/discover
  /// fallan en silencio. Devuelve true solo si TODO lo necesario quedó OK.
  Future<bool> _granted() async {
    final sdk = await _androidSdk();
    final perms = <Permission>[
      if (sdk >= 31) ...[
        Permission.bluetoothScan,
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
      ],
      if (sdk >= 33) Permission.nearbyWifiDevices,
      if (sdk < 31) Permission.locationWhenInUse,
    ];
    if (perms.isEmpty) return true;
    final res = await perms.request();
    final ok = perms.every((p) {
      final s = res[p];
      return s == null || s.isGranted || s.isLimited;
    });
    if (!ok) {
      // Avisa a la sala con un motivo claro (el banner lo muestra).
      _events.add(const RoomEvent('room_error', {'reason': 'permissions'}));
    }
    return ok;
  }

  /// Nombre del endpoint anfitrión: identidad + metadata de la sala.
  /// «VALORAVE|{"r":ROOMID,"n":nombre,"p":0|1,"h":anfitrión}» — sin
  /// código: el anuncio es PÚBLICO y la credencial jamás se difunde (§6).
  String _adName() {
    final meta = jsonEncode({
      'r': _roomId,
      'n': _roomName,
      'p': _roomPublic ? 1 : 0,
      'h': _myName,
    });
    return '$kAdPrefix$meta';
  }

  /// Parsea el endpointName de la app. null = dispositivo ajeno (se oculta).
  static Map<String, dynamic>? parseAdName(String name) {
    if (!name.startsWith(kAdPrefix)) return null;
    try {
      final m = jsonDecode(name.substring(kAdPrefix.length));
      if (m is Map && m['r'] is String) return Map<String, dynamic>.from(m);
    } catch (_) {}
    return null;
  }

  /// v52 (fix del «no entra por código»): ¿el endpoint hallado es candidato
  /// a conectar para ESTE dial?
  /// · objetivo explícito (escaneo/QR): solo ese endpointId;
  /// · con identidad (roomId del QR/deep link): solo esa sala;
  /// · MANUAL (sin roomId ni endpointId): cualquier sala de la app — el
  ///   código se presenta en el `hello` y el ANFITRIÓN decide (welcome ·
  ///   not_found). El bug histórico: `adRoomId == ''` jamás casaba y el
  ///   invitado descubría al anfitrión sin tocarlo (25 s a «Buscando…»).
  @visibleForTesting
  static bool dialMatches({
    required bool manual,
    String? targetEndpointId,
    required String endpointId,
    required String dialRoomId,
    required String adRoomId,
  }) {
    final byTarget = targetEndpointId != null && endpointId == targetEndpointId;
    final byRoomId = adRoomId == dialRoomId;
    return byTarget || byRoomId || manual;
  }

  /// v19.0 · rol EXPLÍCITO: [startHost] anuncia la sala con su código
  /// real; [dial] descubre y conecta. El rol YA NO se infiere del código
  /// vacío (bug histórico del «crear sala»: el host pasaba su código
  /// generado y el hub lo arrancaba como descubridor — nadie anunciaba).
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    String roomName = '',
    bool isPublic = true,
  }) async {
    if (!await _granted()) {
      _setStatus(RoomStatus.error);
      return;
    }
    _myName = myName;
    _roomId = roomId;
    _roomName = roomName;
    _roomPublic = isPublic;
    _isHost = true;
    _joined = false;
    _setStatus(RoomStatus.connecting);
    final strategy = Strategy.P2P_STAR;

    // Anfitrión: anuncia con su metadata; el controlador hace de hub.
    final ok = await Nearby().startAdvertising(
      _adName(),
      strategy,
      serviceId: kServiceId,
      onConnectionInitiated: _onConnInitiated,
      onConnectionResult: (id, result) {
        // v70: el miembro se registra al CONNECTED (con el nombre que dejó
        // _onConnInitiated en pendientes) — en fallo se limpia el pendiente.
        if (result == Status.CONNECTED) {
          _endpoints[id] = _pendingNames.remove(id) ?? id;
        } else {
          _pendingNames.remove(id);
          _endpoints.remove(id);
        }
      },
      onDisconnected: (id) {
        _endpoints.remove(id);
        _pendingNames.remove(id);
        _events.add(RoomEvent('member_left', {'id': id}));
      },
    );
    if (!ok) {
      _setStatus(RoomStatus.error);
      return;
    }
    // La sala existe desde que se anuncia.
    _setStatus(RoomStatus.connected);
  }

  /// Invitado: descubre el endpoint del código (o entra directo al
  /// endpointId del escaneo) y conecta.
  ///
  /// v52 (fix del «no entra por código»): unión MANUAL (sin roomId de QR ni
  /// endpointId del escaneo) — cualquier endpoint de la app es candidato:
  /// el enlace solo acerca al anfitrión; el CÓDIGO se presenta en el
  /// `hello` y el anfitrión decide (welcome · not_found). Antes
  /// `meta['r'] == ''` jamás casaba y el invitado se quedaba 25 s mirando
  /// cómo descubría al anfitrión sin tocarlo.
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? targetEndpointId,
  }) async {
    if (!await _granted()) {
      _setStatus(RoomStatus.error);
      return;
    }
    _myName = myName;
    _roomId = roomId;
    _isHost = false;
    _joined = false;
    _dialing = false;
    _targetEndpointId = targetEndpointId;
    _triedIds.clear();
    _candidates.clear();
    _pendingNames.clear();
    _setStatus(RoomStatus.connecting);
    final strategy = Strategy.P2P_STAR;
    // v52: unión manual por código — sin identidad conocida.
    final manual = targetEndpointId == null && _roomId.isEmpty;

    final ok = await Nearby().startDiscovery(
      _myName,
      strategy,
      serviceId: kServiceId,
      onEndpointFound: (id, name, serviceId2) async {
        if (serviceId2 != kServiceId) return;
        final meta = parseAdName(name);
        if (meta == null) return; // dispositivo ajeno a la app: se ignora
        if (_scanning) {
          _ads.add({
            'via': 'nearby',
            'endpointId': id,
            'r': meta['r'],
            'name': '${meta['n'] ?? ''}',
            'host': '${meta['h'] ?? 'Anfitrión'}',
            'pub': meta['p'] == 1,
          });
          return;
        }
        // v71 (GF-A3): ni unido, ni repetir un par que ya falló en este
        // dial (la unión manual sigue con el SIGUIENTE cercano).
        if (_joined) return;
        if (_triedIds.contains(id)) return;
        // v52: la decisión de candidatura vive en dialMatches (pura y
        // testeable) — manual por código acepta cualquier sala de la app.
        if (!dialMatches(
          manual: manual,
          targetEndpointId: _targetEndpointId,
          endpointId: id,
          dialRoomId: _roomId,
          adRoomId: '${meta['r']}',
        )) {
          return;
        }
        // v71 (GF-A3): con una solicitud en el aire el endpoint NO se
        // descarta — se ENCOLA. Antes los candidatos descubiertos durante
        // el dial se perdían para siempre: con ≥2 anfitriones en la misma
        // ventana, el fallo del 1º dejaba el dial sin candidatos y el
        // guardián mandaba a los 25 s aunque hubiera una sala válida al
        // lado (el «el siguiente cercano se intenta» de v70 D3 no
        // cumplía con varios hallados juntos).
        if (_dialing) {
          if (!_candidates.contains(id)) _candidates.add(id);
          return;
        }
        await _requestEndpoint(id, manual);
      },
      onEndpointLost: (id) {
        // v70: la pérdida del descubrimiento SOLO tumba el intento si aún
        // NO hay conexión — con la sala ya cuajada, la caída real llega
        // por onDisconnected; matarla aquí dejaba el «En sala» de la Lista
        // mintiendo frente a un «Conectando…» eterno en Sala Viva.
        // v71 (GF-A3): el guard `_joined && _status != connected` era
        // condición MUERTA (_joined solo se fija junto con connected) —
        // el intento real es el objetivo perdido EN FASE connecting.
        // La sala cuajada sigue intocable (v70 D4).
        if (id != null &&
            !_joined &&
            id == _targetEndpointId &&
            _status == RoomStatus.connecting) {
          _candidates.remove(id);
          _joined = false;
          _setStatus(RoomStatus.error);
          _events.add(const RoomEvent('room_error', {'reason': 'host_lost'}));
        }
      },
    );
    if (!ok) {
      _setStatus(RoomStatus.error);
    }
  }

  /// v71 (GF-A3): el intento de conexión a UN endpoint — extraído del
  /// discovery para poder ENCOLAR candidatos (onEndpointFound durante un
  /// dial en el aire) y encadenar el siguiente al fallar, dentro del
  /// mismo plazo del guardián. El par fallado queda en [_triedIds] y no
  /// se repite (v70 D3). En unión dirigida (escaneo/QR) el error sale ya
  /// ([_failedDial]; en manual espera a que se acaben los candidatos).
  Future<void> _requestEndpoint(String id, bool manual) async {
    // v70: `requestConnection` puede fallar de verdad (permiso tardío,
    // radio a medias, par que ya se fue) — antes `_joined = true` se
    // fijaba ANTES de la solicitud y sin try/catch: el fallo dejaba el
    // intento colgado hasta el guardián (25 s) SIN estado de error y la
    // UI mintiendo. Ahora: `_joined` solo tras una solicitud aceptada;
    // si falla, [_failedDial] limpia y canta el error real (o libera
    // al candidato para el siguiente cercano en unión manual).
    // v72 (GF-A8): el acuse del Task NO es el resultado — el plugin
    // resuelve `requestConnection` cuando la solicitud quedó en camino
    // y el resultado REAL llega por `onConnectionResult` (CONNECTED o
    // rechazo). [_dialing] se suelta con el RESULTADO: soltarlo en el
    // acuse dejaba dos `requestConnection` en paralelo (el segundo
    // candidato salía al aire mientras el primero aceptaba) y, si ambos
    // cuajaban, el `hello` salía a los DOS — con el código y el PIN de
    // la sala en claro para el anfitrión ajeno en unión manual. El
    // guardián del connecting (25 s) cubre el resultado que nunca llega.
    _dialing = true;
    try {
      final started = await Nearby().requestConnection(
        _myName,
        id,
        onConnectionInitiated: _onConnInitiated,
        onConnectionResult: (rid, result) async {
          if (result == Status.CONNECTED) {
            // v70: el par entra al mapa de envío SOLO al cuajar la
            // conexión (con el nombre guardado en initiated) — antes se
            // registraba al inicio y quedaban endpoints fantasma.
            // v72 (GF-A8): aquí se suelta [_dialing] — el dial quedó
            // cerrado con un resultado real.
            _endpoints[rid] = _pendingNames.remove(rid) ?? rid;
            _joined = true;
            _dialing = false;
            _setStatus(RoomStatus.connected);
            // v68 (GF-A2 · Goldfish): el invitado «Cerca» deja de
            // descubrir al conectar — gemelo del GF-A4 v67 en el
            // invitado WiFi (radio/batería toda la sesión).
            // stopScan() no sirve aquí: en la vía dial() _scanning es
            // false y el guard lo bloquea — se detiene el discovery
            // directo.
            try {
              await Nearby().stopDiscovery();
            } catch (_) {}
          } else {
            _failedDial(rid, manual);
          }
        },
        onDisconnected: (rid) {
          _endpoints.remove(rid);
          _pendingNames.remove(rid);
          _joined = false;
          _setStatus(RoomStatus.error);
          _events.add(const RoomEvent('room_error', {'reason': 'host_lost'}));
        },
      );
      if (!started) _failedDial(id, manual);
    } catch (_) {
      _failedDial(id, manual);
    }
  }

  /// v70: fallo del intento de conexión con un par. Limpia el bloqueo y, en
  /// unión MANUAL, NO canta el error de inmediato — puede haber más
  /// anfitriones cerca que sean la sala buscada (el guardián del
  /// «conectando» pone el plazo); el par fallado queda en [_triedIds] para
  /// no repetirlo. En unión dirigida (escaneo/QR) el error sale ya.
  /// v72 (GF-A8): aquí vive también el encadenado del siguiente candidato
  /// (antes corría al soltar el `finally` del acuse) — la cola solo avanza
  /// con un RESULTADO real: rechazo por `onConnectionResult`, `started ==
  /// false` o excepción de la solicitud.
  void _failedDial(String id, bool manual) {
    _triedIds.add(id);
    _joined = false;
    _dialing = false;
    _pendingNames.remove(id);
    if (!manual) {
      _setStatus(RoomStatus.error);
      _events.add(const RoomEvent('room_error', {'reason': 'link_lost'}));
    }
    unawaited(_encadenarSiguiente(manual));
  }

  /// v71 (GF-A3): el dial cayó con RESULTADO y la sala sigue queriendo
  /// conectar — el siguiente candidato ENCOLADO entra al tiro (el fallado
  /// no se repite; en unión dirigida el error ya salió por [_failedDial]).
  Future<void> _encadenarSiguiente(bool manual) async {
    if (_joined || _status != RoomStatus.connecting || _candidates.isEmpty) {
      return;
    }
    final next = _candidates.removeAt(0);
    if (!_triedIds.contains(next)) {
      await _requestEndpoint(next, manual);
    }
  }

  Future<void> _onConnInitiated(String id, ConnectionInfo info) async {
    // v70: el nombre se guarda en PENDIENTES — el registro en [_endpoints]
    // (por donde viajan los bytes) ocurre al CONNECTED; registrar aquí
    // dejaba endpoints fantasma si la conexión no cuajaba.
    _pendingNames[id] = info.endpointName;
    await Nearby().acceptConnection(
      id,
      onPayLoadRecieved: (endid, payload) async {
        if (payload.type != PayloadType.BYTES) return;
        // v48 (COD-2): los bytes del par llegan UTF-8 (emit() codifica con
        // utf8.encode) — fromCharCodes mapeaba byte a byte como Latin-1 y
        // CUALQUIER acento («Café», «Papel higiénico») llegaba mojibake a
        // la sala en ambos sentidos (§6 «misma base de caracteres»).
        final text = decodePeerPayload(payload.bytes as Uint8List);
        try {
          final m = Map<String, dynamic>.from(jsonDecode(text) as Map);
          m['fromId'] = endid; // el anfitrión usa este id para responder 1:1
          _events.add(RoomEvent.fromMap(m));
        } catch (_) {
          /* línea corrupta: se descarta */
        }
      },
    );
  }

  /// Escaneo de salas públicas cercanas (sin unirse). Los anuncios llegan
  /// por [roomAds]. No corre durante una sala activa.
  Future<bool> startScan() async {
    if (_scanning) return true;
    if (_status != RoomStatus.disconnected) return false;
    // v70: el escaneo TAMBIÉN pide permisos — antes lanzaba el discovery
    // directo y, sin BLUETOOTH_SCAN/NEARBY_WIFI_DEVICES concedidos, moría
    // en silencio («salas cercanas» eternamente vacías).
    if (!await _granted()) return false;
    _scanning = true;
    bool ok;
    try {
      ok = await Nearby().startDiscovery(
        'VALORAVE',
        Strategy.P2P_STAR,
        serviceId: kServiceId,
        onEndpointFound: (id, name, serviceId2) {
          if (serviceId2 != kServiceId) return;
          final meta = parseAdName(name);
          if (meta == null) return; // solo endpoints que responden a la app
          _ads.add({
            'via': 'nearby',
            'endpointId': id,
            // v41 (ZOO-2/COD-6): la identidad pública (r) es lo que el
            // controlador necesita para armar el avistamiento — sin ella,
            // «Salas cercanas» quedaba SIEMPRE vacío en Cerca. Las claves
            // muertas `code`/`emoji` (vacías desde F12) se retiraron.
            'r': meta['r'],
            'name': '${meta['n'] ?? ''}',
            'host': '${meta['h'] ?? 'Anfitrión'}',
            'pub': meta['p'] == 1,
          });
        },
        onEndpointLost: (_) {},
      );
    } catch (_) {
      // v70: radios apagadas / plugin a medias: fallo honesto, no crash.
      ok = false;
    }
    if (!ok) _scanning = false;
    return ok;
  }

  Future<void> stopScan() async {
    if (!_scanning) return;
    _scanning = false;
    try {
      await Nearby().stopDiscovery();
    } catch (_) {}
  }

  /// Emite al anfitrión (invitado) o a todos (anfitrión-hub retransmite).
  Future<Map<String, dynamic>?> emit(
    String type,
    Map<String, dynamic> payload,
  ) async {
    final msg = jsonEncode({'type': type, ...payload});
    final bytes = Uint8List.fromList(utf8.encode(msg));
    // v49 (GF-A2): copia de las claves — el await de sendBytesPayload abre
    // ventana a que onDisconnected/onConnectionResult borre un endpoint en
    // plena difusión y el iterador vivo lance ConcurrentModificationError
    // abortando el broadcast a medias.
    for (final id in [..._endpoints.keys]) {
      try {
        await Nearby().sendBytesPayload(id, bytes);
      } catch (_) {}
    }
    return {'type': 'ok'};
  }

  /// Emisión 1:1 (solo tiene efecto en el anfitrión).
  Future<Map<String, dynamic>?> emitTo(
    String targetId,
    String type,
    Map<String, dynamic> payload,
  ) async {
    if (!_isHost) return emit(type, payload);
    if (!_endpoints.containsKey(targetId)) return null;
    try {
      await Nearby().sendBytesPayload(
        targetId,
        Uint8List.fromList(utf8.encode(jsonEncode({'type': type, ...payload}))),
      );
    } catch (_) {}
    return {'type': 'ok'};
  }

  Future<void> disconnect() async {
    // v52: cada stop vive en SU try — un stop que lanza (API no iniciada,
    // radio a medias) ya no se salta a los demás ni bloquea el leave().
    try {
      await Nearby().stopAllEndpoints();
    } catch (_) {}
    try {
      await Nearby().stopAdvertising();
    } catch (_) {}
    try {
      await Nearby().stopDiscovery();
    } catch (_) {}
    _endpoints.clear();
    _pendingNames.clear();
    _triedIds.clear();
    _scanning = false;
    _joined = false;
    _dialing = false;
    _setStatus(RoomStatus.disconnected);
  }

  Future<List<String>> discover() async => _endpoints.keys.toList();
}
