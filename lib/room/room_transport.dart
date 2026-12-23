/// ─── Sala P2P (v19.0 · reescrita desde CERO, orden del dueño) ───────────────
/// «Las conexiones son para que sincronicen en forma P2P, y todo posible sin
/// conexión a internet. Reescribe todo sobre esto desde 0 para evitar
/// inconsistencias o problemas.»
///
/// CUATRO modos, cada uno con SU tecnología:
///  · Cerca  — Google Nearby Connections (WiFi-Direct/BT/BLE, P2P_STAR):
///             sin configurar nada; requiere Google Play Services.
///  · WiFi   — misma red WiFi o el Hotspot del anfitrión: broadcast UDP
///             (descubrimiento) + TCP (protocolo).
///  · Bltth  — Bluetooth clásico RFCOMM/SPP nativo (BtSppPlugin.kt):
///             sin Play Services, con emparejamiento previo.
///  · Servidor — relay socket.io del PROPIO usuario (URL configurable):
///             devuelto por orden del dueño en v19 (ver (d) al pie); es el
///             único modo donde el relevo del anfitrión entre invitados es
///             posible — el relay re-enruta al nuevo anfitrión.
///
/// PROTOCOLO (determinista, sin bailes):
///  · El anfitrión ES la sala: valida, asigna roles y retransmite (estrella).
///  · Invitado: dial → hello{code,name} → espera welcome (10 s) — solo
///    entonces está «en sala». Sin PIN/emoji: el código de 8 caracteres
///    alfanuméricos ES el secreto de una lista de compras (v39).
///  · Items: item_add/item_update/item_remove/list_replace con suppress
///    local (los remotos aplican al store y nunca se re-emiten).
///  · Presencia: ping cada 8 s; el anfitrión barre cada 5 s y dropped a los
///    silenciosos de 30 s. Gobierno v18.0 intacto: renombrar, cerrar
///    (también auto-cierre tras compra), expulsar, roles editor/viewer.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import '../services/bt_hub.dart';
import '../services/lan_hub.dart';
import '../services/nearby_hub.dart';

export '../services/bt_hub.dart' show BtHubImpl;
export '../services/lan_hub.dart' show LanHubImpl;
export '../services/nearby_hub.dart' show NearbyHubImpl;

/// Evento normalizado del protocolo (SIN acoplarse al transporte).
/// Los hubs añaden `fromId` al payload de lo que llega de cada par.
class RoomEvent {
  final String type;
  final Map<String, dynamic> payload;

  const RoomEvent(this.type, this.payload);

  factory RoomEvent.fromMap(Map<String, dynamic> m) =>
      RoomEvent('${m['type'] ?? 'unknown'}', m);

  Map<String, dynamic> toMap() => {'type': type, ...payload};
}

/// Estados de la sala.
enum RoomStatus { disconnected, connecting, connected, error }

/// Modos de sala (v19.0): tres tecnologías P2P sin internet + SERVIDOR
/// propio por socket.io (devuelto por orden expresa del dueño: «No puedes
/// eliminar la opción de conexión de Servidor, que el mismo usuario pueda
/// hacerlo por su cuenta»).
enum RoomMode { cerca, wifi, bt, servidor }

extension RoomModeX on RoomMode {
  String get id => switch (this) {
    RoomMode.cerca => 'cerca',
    RoomMode.wifi => 'wifi',
    RoomMode.bt => 'bt',
    RoomMode.servidor => 'servidor',
  };

  /// Etiqueta humana del modo.
  String get label => switch (this) {
    RoomMode.cerca => 'Cerca',
    RoomMode.wifi => 'WiFi o Hotspot',
    RoomMode.bt => 'Bluetooth',
    RoomMode.servidor => 'Servidor',
  };

  /// Qué tecnología usa (para la UI del lobby).
  String get tech => switch (this) {
    RoomMode.cerca => 'Nearby · WiFi-Direct/BT/BLE',
    RoomMode.wifi => 'UDP + TCP en tu red',
    RoomMode.bt => 'Bluetooth clásico RFCOMM',
    RoomMode.servidor => 'socket.io · tu propio servidor',
  };

  /// Qué necesita del usuario.
  String get hint => switch (this) {
    RoomMode.cerca =>
      'Sin configurar nada. Requiere Google Play '
          'Services (casi cualquier teléfono lo tiene).',
    RoomMode.wifi =>
      'Mismo WiFi — o el Hotspot del anfitrión con los '
          'invitados conectados a él.',
    RoomMode.bt =>
      'Empareja los teléfonos primero (Ajustes de Android). '
          'Sirve sin Google Play Services.',
    RoomMode.servidor =>
      'Pega la URL de tu servidor socket.io (con o '
          'sin internet): sirve para grupos lejanos o por datos móviles.',
  };

  static RoomMode from(String? s) => switch (s?.toLowerCase()) {
    'wifi' => RoomMode.wifi,
    'bt' => RoomMode.bt,
    // v57 (Goldfish): 'servidor' era del MODEO — si alguien cablea esta API
    // natural para el m= de un QR, caía a Cerca en silencio.
    'servidor' => RoomMode.servidor,
    _ => RoomMode.cerca,
  };
}

/// ─── Seam de ENLACE (el corazón de la reescritura) ──────────────────────────
/// Una interfaz con DOS entradas explícitas: [startHost] y [dial]. El bug
/// histórico del «crear sala» venía de inferir el rol por un parámetro
/// ambiguo: el anfitrión pasaba su código generado y los hubs lo arrancaban
/// como DESCUBRIDOR (nadie anunciaba, nadie encontraba nada). Aquí el rol se
/// declara, no se adivina. Y los tests pueden meter un enlace falso.
abstract class RoomLink {
  String get modeId; // 'cerca' | 'wifi' | 'bt'
  RoomStatus get status;
  Stream<RoomEvent> get events;
  Stream<RoomStatus> get statusStream;

  /// v65 (GF-A2 · Goldfish): identidad pública RESUELTA por el transporte
  /// durante el dial ('' si no hay). El relay lista-sync devuelve `room`
  /// en el ack de join_room: una unión MANUAL por código puede salir del
  /// dial sabiendo SU roomId — el `hello` entonces viaja como prueba HMAC
  /// (v36/F12) y el código y el PIN JAMÁS llegan en claro al relay (§6
  /// v62). Cerca/WiFi/BT resuelven por descubrimiento: siempre ''.
  String get resolvedRoomId => '';

  /// Anfitrión: la sala queda VIVA (escuchando/anunciando) cuando resuelve.
  /// Lanza/entra en error si no pudo (puerto tomado, BT apagado, permisos…).
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  });

  /// Invitado: conecta al anfitrión de esa identidad pública (roomId) y
  /// presenta el código escrito a mano en el handshake.
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  });

  /// Enviar a todos (anfitrión) / al anfitrión (invitado).
  Future<void> send(String type, Map<String, dynamic> payload);

  /// Envío 1:1 (solo anfitrión; el invitado cae a [send]).
  Future<void> sendTo(String id, String type, Map<String, dynamic> payload);

  Future<void> disconnect();
}

/// ─── (a) Cerca — Nearby Connections ─────────────────────────────────────────
class NearbyLink implements RoomLink {
  NearbyLink({NearbyHubImpl? hub}) : hub = hub ?? NearbyHubImpl();
  final NearbyHubImpl hub;

  @override
  String get modeId => 'cerca';
  @override
  String get resolvedRoomId => ''; // descubre por anunciación (v65 GF-A2)
  @override
  RoomStatus get status => hub.status;
  @override
  Stream<RoomEvent> get events => hub.events;
  @override
  Stream<RoomStatus> get statusStream => hub.statusStream;

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) => hub.startHost(
    roomId: roomId,
    roomCode: roomCode,
    myName: myName,
    roomName: roomName,
    isPublic: isPublic,
  );

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) => hub.dial(
    roomId: roomId,
    roomCode: roomCode,
    myName: myName,
    targetEndpointId: endpointId,
  );

  @override
  Future<void> send(String type, Map<String, dynamic> payload) =>
      hub.emit(type, payload);

  @override
  Future<void> sendTo(String id, String type, Map<String, dynamic> payload) =>
      hub.emitTo(id, type, payload);

  @override
  Future<void> disconnect() => hub.disconnect();
}

/// ─── (b) WiFi o Hotspot — UDP broadcast + TCP ───────────────────────────────
class LanLink implements RoomLink {
  LanLink({LanHubImpl? hub}) : hub = hub ?? LanHubImpl();
  final LanHubImpl hub;

  @override
  String get modeId => 'wifi';
  @override
  String get resolvedRoomId => ''; // descubre por broadcast (v65 GF-A2)
  @override
  RoomStatus get status => hub.status;
  @override
  Stream<RoomEvent> get events => hub.events;
  @override
  Stream<RoomStatus> get statusStream => hub.statusStream;

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) => hub.startHost(
    roomId: roomId,
    roomCode: roomCode,
    myName: myName,
    roomName: roomName,
    isPublic: isPublic,
  );

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    if (host != null && host.trim().isNotEmpty) {
      final ok = await hub.connectToHost(
        host: host.trim(),
        port: port ?? LanHubImpl.kTcpPort,
        roomId: roomId,
        roomCode: roomCode,
        myName: myName,
      );
      if (!ok) throw Exception('Sin respuesta del anfitrión');
      return;
    }
    await hub.dial(roomId: roomId, roomCode: roomCode, myName: myName);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) =>
      hub.emit(type, payload);

  @override
  Future<void> sendTo(String id, String type, Map<String, dynamic> payload) =>
      hub.emitTo(id, type, payload);

  @override
  Future<void> disconnect() => hub.disconnect();
}

/// ─── (c) Bluetooth clásico RFCOMM/SPP ───────────────────────────────────────
class BtLink implements RoomLink {
  BtLink({BtHubImpl? hub}) : hub = hub ?? BtHubImpl();
  final BtHubImpl hub;

  @override
  String get modeId => 'bt';
  @override
  String get resolvedRoomId => ''; // empareja por socket RFCOMM (v65 GF-A2)
  @override
  RoomStatus get status => hub.status;
  @override
  Stream<RoomEvent> get events => hub.events;
  @override
  Stream<RoomStatus> get statusStream => hub.statusStream;

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) => hub.connect(roomId: roomId, roomCode: roomCode, myName: myName); // BT: connect = host

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    // Invitado BT: la MAC del anfitrión llega como host/endpointId.
    final address = (endpointId ?? host ?? '').trim();
    if (address.isEmpty) {
      throw Exception('Elige el dispositivo del anfitrión en la lista');
    }
    final err = await hub.connectToHost(
      address: address,
      roomId: roomId,
      roomCode: roomCode,
      myName: myName,
    );
    if (err != null) throw Exception(err);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) =>
      hub.emit(type, payload);

  @override
  Future<void> sendTo(String id, String type, Map<String, dynamic> payload) =>
      hub.emitTo(id, type, payload);

  @override
  Future<void> disconnect() => hub.disconnect();
}

/// ─── Utilidades del protocolo ───────────────────────────────────────────────
class RoomProtocol {
  static const int maxMembers = 10;

  /// Límite de payload 16 KB (§6).
  static bool tooLarge(Map<String, dynamic> payload) =>
      utf8.encode(jsonEncode(payload)).length > 16 * 1024;

  /// Tope de los buffers de RECEPCIÓN (v47 COD-7): el límite de 16 KB solo
  /// aplica al ENVIAR; un par forjador/defectuoso que mande megas sin '\n'
  /// no crece la memoria sin techo — al rebotar se vacía el buffer y se
  /// corta al par (256 KB = 16 mensajes legítimos al máximo).
  static const int maxRxBuffer = 256 * 1024;

  /// Longitud EXACTA del código de sala (v39, orden del dueño): 8.
  static const int codeLength = 8;

  /// Base de caracteres del código (v39): alfanumérico A-Z + 0-9 — el
  /// usuario lo escribe DIRECTO del teclado; mismo alfabeto al generar y
  /// al validar (una sola verdad, sin transformaciones entre extremos).
  static const String codeAlphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  /// Código de 8 caracteres alfanuméricos (A-Z · 0-9). v40: RNG SEGURO por
  /// defecto — el de reloj era predecible y en web (precisión de
  /// milisegundos) repetía código y roomId en la misma llamada a create().
  /// Los tests siguen inyectando [nextInt].
  static String newCode([int Function(int max)? nextInt]) {
    final rnd = nextInt ?? _secureNextInt;
    var code = '';
    for (var i = 0; i < codeLength; i++) {
      code += codeAlphabet[rnd(codeAlphabet.length)];
    }
    return code;
  }

  /// ¿Es un código válido? EXACTAMENTE 8 caracteres de A-Z o 0-9.
  static bool isValidCode(String code) =>
      RegExp('^[A-Z0-9]{$codeLength}\$').hasMatch(code);

  static final Random _secure = Random.secure();
  static int _secureNextInt(int max) => _secure.nextInt(max);

  /// SHA-256 hex del código (en mayúsculas) — la HUELLA que viaja al relay
  /// para indexar la sala en uniones manuales (v40). El código NUNCA sale
  /// del teléfono: el relay solo ve su hash unidireccional.
  static String codeHash(String code) =>
      sha256.convert(utf8.encode(code.toUpperCase())).toString();

  /// Nombre limpio ≤24 (cleanName del servidor).
  static String cleanName(String raw) {
    final s = raw.trim();
    return s.isEmpty ? 'Comprador' : (s.length > 24 ? s.substring(0, 24) : s);
  }

  /// Número tolerante del borde de red (v46 · COD-A1): un par remoto puede
  /// mandar 'quantity': "3" (cliente defectuoso o par forjador). Un cast
  /// crudo `as num?` lanzaba TypeError y el evento moría en silencio — el
  /// contrato de los saneadores es «null si inválido», jamás excepción.
  /// Acepta num real o String parseable; cualquier otra cosa → null.
  static num? _numOf(dynamic v) =>
      v is num ? v : (v is String ? num.tryParse(v.trim()) : null);

  /// Sanea ítem entrante (sanitizeItem del servidor) — null si inválido.
  static Map<String, dynamic>? sanitizeItem(dynamic raw, String by) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    final id = m['id'];
    // v39 · misma base de caracteres: el nombre viaja EXACTO — SIN trim
    // ni transformaciones. El receptor ve los MISMOS caracteres que envió
    // el autor (los espacios de los extremos son parte de lo escrito).
    // Solo se VALIDA (contra blanco puro / tope de longitud), jamás se
    // reescribe.
    final name = '${m['name'] ?? ''}';
    final qty = _numOf(m['quantity'])?.toDouble() ?? -1;
    final price = _numOf(m['price'])?.toDouble() ?? -1;
    final currency = '${m['currency'] ?? ''}';
    final validId = id is String && id.isNotEmpty && id.length <= 64;
    final validCur = RegExp(r'^[A-Z]{3}$').hasMatch(currency);
    if (!validId ||
        name.trim().isEmpty ||
        name.length > 200 ||
        qty < 1 ||
        qty > 999 ||
        price < 0 ||
        !validCur) {
      return null;
    }
    final out = <String, dynamic>{
      'id': id,
      'name': name,
      'quantity': qty.round(),
      'price': price,
      'currency': currency,
      'by': by,
    };
    if (m['checked'] is bool) out['checked'] = m['checked'];
    if (m['checkedBy'] is String) {
      final cb = (m['checkedBy'] as String).trim();
      if (cb.isNotEmpty && cb.length <= 24) out['checkedBy'] = cb;
    }
    return out;
  }

  /// v61 (Goldfish): LWW por (itemId, campo) — §6 lo declara y el protocolo
  /// no lo cumplía: los parches viajaban sin sello y el orden de LLEGADA
  /// ganaba, así que un mensaje retrasado pisaba la última escritura.
  /// Filtra del [patch] los campos con `ts <= ` al último aplicado por
  /// (itemId, campo) y estampa los que aplican sobre [seen] (mapa compartido
  /// del cliente). Devuelve el parche vivo; vacío = todo viejo.
  /// `ts <= 0` (clientes sin sello) pasa tal cual: compatibilidad hacia atrás.
  static Map<String, dynamic> filterPatchLww(
    Map<String, int> seen,
    String itemId,
    Map<String, dynamic> patch,
    int ts,
  ) {
    if (ts <= 0) return patch;
    final out = <String, dynamic>{};
    patch.forEach((k, v) {
      final key = '$itemId/$k';
      if (ts > (seen[key] ?? 0)) {
        seen[key] = ts;
        out[k] = v;
      }
    });
    return out;
  }

  /// v61: estampa el ts de una escritura PROPIA — el autor no pasa por el
  /// filtro (su escritura es, por definición, la más nueva que conoce), pero
  /// su sello debe quedar registrado para descartar parches retrasados ajenos.
  static void recordPatchLww(
    Map<String, int> seen,
    String itemId,
    Map<String, dynamic> patch,
    int ts,
  ) {
    if (ts <= 0) return;
    for (final k in patch.keys) {
      final key = '$itemId/$k';
      if (ts > (seen[key] ?? 0)) seen[key] = ts;
    }
  }

  /// Sanea un parche de `item_update` (espejo de las reglas del antiguo
  /// servidor v13.3, con la exactitud v39: el nombre se VALIDA sin
  /// reescribir) — null si algún campo rompe la regla. v40 (COD-7): el
  /// anfitrión valida los parches de los invitados ANTES de aplicarlos.
  static Map<String, dynamic>? sanitizePatch(dynamic raw) {
    if (raw is! Map) return null;
    final r = Map<String, dynamic>.from(raw);
    final out = <String, dynamic>{};
    if (r['name'] != null) {
      final n = '${r['name']}';
      if (n.trim().isEmpty || n.length > 200) return null;
      out['name'] = n; // v39: viaja EXACTO, sin trim
    }
    if (r['quantity'] != null) {
      final q = _numOf(r['quantity'])?.toDouble();
      if (q == null || q < 1 || q > 999) return null;
      out['quantity'] = q.round();
    }
    if (r['price'] != null) {
      final p = _numOf(r['price'])?.toDouble();
      if (p == null || p < 0) return null;
      out['price'] = p;
    }
    if (r['currency'] != null) {
      final c = '${r['currency']}';
      if (!RegExp(r'^[A-Z]{3}$').hasMatch(c)) return null;
      out['currency'] = c;
    }
    if (r['checked'] != null) {
      if (r['checked'] is! bool) return null;
      out['checked'] = r['checked'];
    }
    // v63 (GF-A1): la clave PRESENTE con valor null es un BORRADO — sin
    // esto el anfitrión aplicaba y retransmitía el parche sin el clear y
    // los pares conservaban «marcó X» sobre un ítem desmarcado (§6).
    if (r.containsKey('checkedBy')) {
      if (r['checkedBy'] == null) {
        out['checkedBy'] = '';
      } else {
        if (r['checkedBy'] is! String) return null;
        final cb = (r['checkedBy'] as String).trim();
        if (cb.length > 24) return null;
        out['checkedBy'] = cb; // '' limpia la atribución
      }
    }
    return out.isNotEmpty ? out : null;
  }

  /// Sanea una lista completa (`list_replace`): todo o nada — null si
  /// ALGUNO es inválido (la lista jamás entra a medias). v40 (COD-7).
  static List<Map<String, dynamic>>? sanitizeItems(dynamic raw, String by) {
    if (raw is! List) return null;
    final out = <Map<String, dynamic>>[];
    for (final e in raw) {
      final item = sanitizeItem(e, by);
      if (item == null) return null;
      out.add(item);
    }
    return out;
  }

  /// Errores humanos.
  static String errorMessage(String reason) => switch (reason) {
    'not_found' => 'No existe esa sala',
    'bad_pin' =>
      'PIN de emojis incorrecto: pídele al anfitrión los emojis en orden',
    'room_full' => 'La sala está llena (10 invitados y el anfitrión)',
    'exists' => 'Esa sala ya está activa en el servidor',
    'bad_room' => 'Identificador de sala inválido',
    'too_large' => 'El mensaje pesa más de 16 KB',
    'bad_item' => 'Ítem inválido',
    'bad_update' => 'Cambio inválido',
    'bad_remove' => 'No se puede quitar ese ítem',
    'bad_items' => 'Lista inválida',
    'list_full' => 'La sala llegó a 120 ítems',
    // v62 (GF-A6): error del PROPIO enlace (.onError del stream) — distinto
    // de una validación de parche («Cambio inválido» era mentira honesta).
    'link_lost' => 'Se perdió el enlace de la sala',
    'host_lost' => 'Se perdió al anfitrión',
    'permissions' =>
      'La sala necesita permiso de Bluetooth/Nearby (y '
          'ubicación en Android antiguo). Concédelo cuando lo pida y reintenta',
    'unavailable' => 'Este teléfono no tiene Bluetooth',
    'off' => 'Enciende el Bluetooth para usar este modo',
    'bt_timeout' => 'El otro teléfono no respondió a tiempo',
    'bt_connect' => 'No se pudo conectar por Bluetooth',
    'kicked' => 'Te sacaron de la sala',
    'room_closed' => 'La sala se cerró',
    _ => 'Error: $reason',
  };
}

/// Miembro de la sala (rol: host | coprop | editor | viewer).
class RoomMember {
  RoomMember({
    required this.id,
    required this.name,
    this.role = 'editor',
    this.typing = false,
  });

  final String id;
  final String name;
  String role;
  bool typing;

  // v41 (COD-9): el campo `online` se retiró — era perpetuamente true
  // (los mudos se expulsan en el barrido, nunca se marcan offline) y solo
  // pesaba en cada difusión de members.

  factory RoomMember.fromMap(Map<String, dynamic> m) => RoomMember(
    id: '${m['id'] ?? ''}',
    name: '${m['name'] ?? ''}',
    role: '${m['role'] ?? 'editor'}',
  );

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'role': role};
}

/// Sala pública avistada cerca (escaneo del lobby).
class RoomAd {
  const RoomAd({
    required this.mode,
    required this.roomId,
    required this.roomName,
    required this.hostName,
    required this.isPublic,
    required this.seen,
    this.host = '',
    this.port = LanHubImpl.kTcpPort,
    this.endpointId = '',
  });

  final RoomMode mode;

  /// Identidad PÚBLICA de la sala (v36/F12): NO es el código. El código es
  /// un secreto que el invitado escribe a mano; el anuncio solo dice quién
  /// es la sala para que puedas elegirla.
  final String roomId;
  final String roomName;
  final String hostName;
  final bool isPublic;

  /// LAN: IP del anfitrión · BT: MAC · Cerca: endpointId (viaja en endpointId).
  final String host;
  final int port;
  final String endpointId;
  final DateTime seen;

  String get key => '$mode-$roomId';
  bool get stale =>
      DateTime.now().difference(seen) > const Duration(seconds: 18);

  String get label => roomName.isNotEmpty
      ? roomName
      : (hostName.isNotEmpty ? hostName : 'Sala cercana');
}

/// Invitación a una sala (v19.8 → v36/F12): el QR de la sala es un deep
/// link `valorave://sala?r=ROOMID&n=NAME&h=HOST&m=MODE&p=0|1`. **NO lleva el
/// código**: el código es un secreto que el invitado escribe a mano. El QR
/// solo identifica la sala y su anfitrión.
class SalaInvite {
  const SalaInvite({
    required this.roomId,
    this.mode,
    this.hasPin = false,
    this.roomName = '',
    this.hostName = '',
    this.host = '',
    this.port = 0,
    this.legacy = false,
  });

  final String roomId;
  final RoomMode? mode;
  final bool hasPin;
  final String roomName;
  final String hostName;

  /// v42 (Goldfish M-11): dirección directa del anfitrión (`IP:puerto`) para
  /// WiFi. El QR anterior solo llevaba el nombre del anfitrión y el invitado
  /// caía al broadcast UDP, que falla en redes con aislamiento de clientes.
  final String host;
  final int port;

  /// true cuando el QR venía en un formato antiguo que traía el código; se
  /// ignora el código y se pide a mano.
  final bool legacy;

  /// Parsea el payload de un QR o deep link de sala. Acepta:
  /// · `valorave://sala?r=ROOMID&n=NAME&h=HOST&m=MODE&p=1` (formato v36)
  /// · `valorave://sala?c=CODE…` (formato anterior: el código se IGNORA)
  /// · `valorave-sala:CODE` / código pelado (se IGNORA como credencial)
  static SalaInvite? tryParse(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    if (s.startsWith('valorave://')) {
      final uri = Uri.tryParse(s);
      if (uri == null || uri.host != 'sala') return null;
      final roomId = (uri.queryParameters['r'] ?? '').trim();
      final legacyCode = (uri.queryParameters['c'] ?? '').trim();
      if (roomId.isEmpty && legacyCode.isEmpty) return null;
      final m = uri.queryParameters['m'] ?? '';
      final mode = RoomMode.values.where((v) => v.id == m).firstOrNull;
      final addr = (uri.queryParameters['a'] ?? '').trim();
      final colon = addr.lastIndexOf(':');
      final host = colon > 0 ? addr.substring(0, colon) : addr;
      final port = colon > 0 ? int.tryParse(addr.substring(colon + 1)) ?? 0 : 0;
      return SalaInvite(
        roomId: roomId,
        mode: mode,
        hasPin: uri.queryParameters['p'] == '1',
        roomName: uri.queryParameters['n'] ?? '',
        hostName: uri.queryParameters['h'] ?? '',
        host: host,
        port: port,
        legacy: roomId.isEmpty && legacyCode.isNotEmpty,
      );
    }
    final legacy = s.startsWith('valorave-sala:')
        ? s.substring('valorave-sala:'.length).toUpperCase()
        : '';
    if (RegExp(r'^[A-Z0-9]{4,8}$').hasMatch(legacy) ||
        RegExp(r'^[A-Z0-9]{4,8}$').hasMatch(s.toUpperCase())) {
      // Formato antiguo: NO se usa el código escaneado como credencial.
      return const SalaInvite(
        roomId: '',
        legacy: true,
        roomName: 'Sala de QR antiguo',
      );
    }
    return null;
  }
}

/// ─── (d) Servidor — socket.io del propio usuario (v19 · DEVUELTO) ───────────
/// Orden expresa del dueño: «No puedes eliminar la opción de conexión de
/// "Servidor", que el mismo usuario pueda hacerlo por su cuenta». El
/// servidor del usuario actúa de RELAY: el protocolo (roles, items,
/// presencia) lo corre el RoomController en el teléfono del anfitrión —
/// igual que en los modos P2P; el socket solo transporta eventos.
///
/// Contrato del relay (v40 · `server/lista-sync/index.ts`, la referencia
/// que vive en el repo — la guía de la pantalla enlaza aquí):
/// · anfitrión emite `create_room` {name, room: roomId, codeHash} → ack
///   {ok, id} y crea la sala socket.io `roomId`;
/// · invitado emite `join_room` {name, room: roomId} (QR/deep link) o
///   {name, codeHash} (código a mano: SOLO el SHA-256 del código viaja) →
///   ack {ok, id} y entra al room;
/// · cliente emite `room_event` con `{type, ...payload}` → si es el
///   ANFITRIÓN de la sala, el relay lo reenvía a LOS DEMÁS del room con
///   `from: socketId`; si es un invitado, llega SOLO al anfitrión
///   (estrella sobre el relay, v41/COD-1: nadie suplanta al anfitrión);
/// · cliente emite `room_event_to` con `{to, type, ...payload}` → 1:1;
///   de invitado a invitado solo se permite `host_transfer` (el relevo
///   legítimo, que además entrega la titularidad del relay al `newHost`);
/// · `room_event` recibido entra al stream [events] con fromId = from.
class ServerLink implements RoomLink {
  ServerLink({required this.serverUrl, this.token = ''});

  /// v65 (GF-A2): identidad pública que el relay entregó en el ack del
  /// join_room (index.ts devuelve `room: roomId`). La unión MANUAL por
  /// código dial SIN roomId y sale de aquí sabiendo cuál es — con ella el
  /// `hello` viaja como prueba HMAC y NADA sensible pasa en claro (§6).
  String _resolvedRoomId = '';
  @override
  String get resolvedRoomId => _resolvedRoomId;

  /// URL base del socket.io del usuario (http://host:puerto).
  final String serverUrl;
  final String token;

  sio.Socket? _socket;
  RoomStatus _status = RoomStatus.disconnected;
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();
  String _myId = '';

  @override
  String get modeId => 'servidor';
  @override
  RoomStatus get status => _status;
  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  void _setStatus(RoomStatus s) {
    _status = s;
    _statuses.add(s);
  }

  sio.Socket _connect() => sio.io(
    serverUrl,
    sio.OptionBuilder()
        .setTransports(['websocket'])
        .setPath('/')
        .enableForceNew()
        // v40 (COD-12): sin zombis — la reconexión automática cambiaba el
        // socket.id y el relay dejaba de enrutar (sala «En vivo» que no
        // sincroniza jamás). La caída es error honesto; el usuario decide.
        .disableReconnection()
        .build(),
  );

  /// Cierre MANUAL en curso: la caída del socket durante disconnect() no
  /// es error (v40).
  bool _closing = false;

  Future<void> _handshake({
    required String roomId,
    required String roomCode,
    required String myName,
    required bool host,
  }) async {
    _closing = false;
    _setStatus(RoomStatus.connecting);
    final connected = Completer<bool>();
    _socket = _connect()
      ..onConnect((_) {
        if (!connected.isCompleted) connected.complete(true);
      })
      ..onConnectError((e) {
        _setStatus(RoomStatus.error);
        if (!connected.isCompleted) connected.complete(false);
      })
      ..onDisconnect((_) {
        // v40 (COD-12): caída a mitad de sala = error honesto (el invitado
        // lo ve como host_lost; el anfitrión ve la sala caída y decide).
        if (!_closing) _setStatus(RoomStatus.error);
      })
      ..on('room_event', (data) {
        if (data is! Map) return;
        final m = Map<String, dynamic>.from(data);
        final type = '${m.remove('type') ?? 'unknown'}';
        _events.add(RoomEvent(type, {...m, 'fromId': '${m['from'] ?? ''}'}));
      });
    final ok = await connected.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () => false,
    );
    if (!ok) {
      await disconnect();
      // v40 (COD-3): sin salas fantasma — el fallo del handshake ES error.
      throw Exception('Sin respuesta del servidor');
    }
    // v36/F12: el relay usa la identidad pública (roomId) como clave de
    // sala, no el código. El host crea la sala con su roomId; el invitado
    // se une por roomId (o por código solo si no lo conoce). El código y el
    // PIN viajan después como HMAC en el `hello`, no en el join.
    final ack = Completer<Map<String, dynamic>?>();
    final event = host ? 'create_room' : 'join_room';
    final payload = <String, dynamic>{
      'name': myName,
      if (host) 'room': roomId,
      // v40: la HUELLA del código (SHA-256) indexa la sala en el relay para
      // uniones manuales — el código NUNCA viaja al servidor.
      if (host) 'codeHash': RoomProtocol.codeHash(roomCode),
      if (!host)
        if (roomId.trim().isNotEmpty)
          'room': roomId.trim()
        else
          'codeHash': RoomProtocol.codeHash(roomCode),
      if (token.trim().isNotEmpty) 'token': token.trim(),
    };
    _socket!.emitWithAck(
      event,
      payload,
      ack: (data) {
        if (data is Map) {
          ack.complete(Map<String, dynamic>.from(data));
        } else {
          ack.complete(null);
        }
      },
    );
    final res = await ack.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () => null,
    );
    if (res == null || res['ok'] != true) {
      final reason = res == null ? '' : '${res['reason'] ?? ''}';
      await disconnect();
      // v40 (COD-3): el ack negativo (exists/not_found/room_full…) sube con
      // su reason — create()/join() lo traducen a mensaje humano.
      throw Exception(reason.isEmpty ? 'Sin respuesta del servidor' : reason);
    }
    _myId = '${res['id'] ?? _socket!.id ?? ''}';
    // v65 (GF-A2): el relay devuelve la identidad pública resuelta (por
    // roomId o por codeHash). El invitado manual sale del dial sabiendo
    // SU roomId — el controlador la adopta y el `hello` viaja como prueba
    // HMAC (§6: el relay ve la prueba, no la credencial).
    _resolvedRoomId = '${res['room'] ?? ''}'.trim();
    _setStatus(RoomStatus.connected);
  }

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) => _handshake(
    roomId: roomId,
    roomCode: roomCode,
    myName: myName,
    host: true,
  );

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) => _handshake(
    roomId: roomId,
    roomCode: roomCode,
    myName: myName,
    host: false,
  );

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    _socket?.emit('room_event', {'type': type, ...payload});
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    _socket?.emit('room_event_to', {'to': id, 'type': type, ...payload});
  }

  /// Id propio dentro del relay (para roles y «(tú)»).
  String get myId => _myId;

  /// Prueba de conexión (6 s): null = OK, texto = error humano.
  Future<String?> probe() async {
    final done = Completer<String?>();
    _closing = false;
    _socket = _connect()
      ..onConnect((_) {
        if (!done.isCompleted) done.complete(null);
      })
      ..onConnectError((e) {
        if (!done.isCompleted) done.complete('No se pudo conectar');
      });
    final res = await done.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () => 'Sin respuesta en 6 s',
    );
    await disconnect();
    return res;
  }

  @override
  Future<void> disconnect() async {
    _closing = true; // cierre manual: onDisconnect no es error (v40)
    _socket?.dispose();
    _socket = null;
    _myId = '';
    _setStatus(RoomStatus.disconnected);
  }
}
