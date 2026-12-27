/// ─── RoomController (v19.8 · protocolo hello→welcome + PIN de emojis) ───────
/// Estado + gobierno de la sala sobre cualquier [RoomLink] P2P. Reescrito
/// desde 0 junto al seam de enlaces: el anfitrión ES la autoridad (valida,
/// asigna roles, retransmite) y el invitado solo está «en sala» cuando
/// recibió `welcome` — join() JAMÁS devuelve éxito sin la confirmación del
/// anfitrión (el viejo devolvía null apenas emitía join_room: quedaban
/// salas fantasma). Guard baseline+suppress + diff del store → item_*.
/// v55 (orden del dueño): el outbox offline se retiró — sin enlace el
/// evento no sale (no hay cola intermedia).
/// v19.8: la sala puede pedir un PIN de 3 o 4 emojis al unirse (candado de
/// puerta, orden del dueño; la longitud la elige el anfitrión desde v39):
/// viaja en el hello y lo valida el anfitrión.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../core/models.dart';
import '../data/store.dart';
import 'room_transport.dart';

/// Roles de la sala (v39): 'host' (propietario) · 'coprop' (co-propietario,
/// segundo al mando: edita y hereda la sala si el dueño se cae) · 'editor'
/// (edita la lista) · 'viewer' (solo ve).
const List<String> kRoomRoles = ['editor', 'viewer', 'coprop'];

/// v54 (GF-A5): tope de ítems por sala que el protocolo heredó del
/// servidor v13.3 (y su mensaje `list_full` ya existía en el transport) —
/// el anfitrión lo impone al aplicar/retransmitir mutaciones remotas.
const int kRoomListCap = 120;

class RoomController extends ChangeNotifier {
  RoomController(this._store, {RoomLink Function(RoomMode)? linkFactory})
    : __givenFactory = linkFactory;

  final AppStore _store;
  late final RoomLink Function(RoomMode) _linkFactory =
      __givenFactory ?? _defaultLink;
  final RoomLink Function(RoomMode)? __givenFactory;

  RoomLink? _link;
  RoomStatus _status = RoomStatus.disconnected;
  String _code = '';

  /// Identidad pública de la sala (v36/F12): viaja en el anuncio/QR, pero
  /// NO es el código. El código es el secreto que el invitado escribe.
  String _roomId = '';
  String _myName = 'Comprador';
  RoomMode _mode = RoomMode.cerca;
  final List<RoomMember> _members = [];
  bool _isHost = false;
  String _roomName = '';
  bool _isPublic = true;
  String? _lastError;
  String _myPeerId = '';
  String _myRole = 'editor';

  /// PIN de 3 o 4 emojis que el anfitrión EXIGE a quien se une ('' = sin
  /// PIN) — la longitud la elige el anfitrión (v39, MVP §6).
  String _pinEmoji = '';

  /// v40 (COD-5): PIN con el que ESTE invitado entró — si la sala le pasa
  /// por relevo, el candado sobrevive (paridad con el traspaso voluntario).
  String _joinedPin = '';

  /// v40 (COD-18): el controlador murió — nadie notifica después.
  bool _disposed = false;

  /// v40 (COD-11): throttle de «escribiendo…» (~1 evento/s) y el timer que
  /// apaga la bandera del invitado si el anfitrión deja de difundir.
  int _lastTypingSentMs = 0;
  Timer? _typingClearTimer;

  /// Invitado: handshake hello→welcome en curso (null cuando no aplica).
  Completer<String?>? _welcome;

  /// v70: el «Reintentar» de Sala Viva repite el ÚLTIMO intento de unión
  /// con sus mismos argumentos — sin re-tipear nombre/código/PIN.
  Map<String, Object?>? _lastJoin;

  // Presencia (anfitrión): ping 8 s · barrido 5 s · silencio mata a los 30 s.
  static const int _staleMs = 30000;
  static const int _typingMs = 3000;
  final Map<String, int> _lastSeenMs = {};

  /// v61 (Goldfish): sello LWW por (itemId, campo) — §6 «LWW por timestamp».
  /// Los parches viajan con `ts` (ms del autor) y cada cliente guarda el
  /// máximo aplicado: un parche retrasado ya no pisa la última escritura.
  final Map<String, int> _itemFieldTs = {};
  final Map<String, int> _typingUntilMs = {};

  // Diff del store → item_* (guard contra ecos remotos).
  List<Map<String, dynamic>> _snapshot = const [];
  bool _suppress = false;

  // Escaneo de salas cercanas.
  final List<RoomAd> _foundRooms = [];
  bool _scanning = false;
  LanHubImpl? _lanScanner;
  NearbyHubImpl? _nearScanner;
  BtHubImpl? _btScanner;
  StreamSubscription<Map<String, dynamic>>? _lanAdSub;
  StreamSubscription<Map<String, dynamic>>? _nearAdSub;
  StreamSubscription<Map<String, dynamic>>? _btAdSub;
  Timer? _scanTimer;
  Timer? _btRescanTimer;

  Timer? _pingTimer;
  Timer? _sweepTimer;

  /// v39 · continuidad: el anfitrión emite `room_pulse` cada 10 s; el
  /// co-propietario vigila y si el silencio pasa de [_staleMs] reclama la
  /// sala (la sala NO cae con su dueño).
  Timer? _pulseTimer;
  Timer? _watchTimer;
  int _lastPulseMs = 0;
  StreamSubscription<RoomEvent>? _sub;
  StreamSubscription<RoomStatus>? _statusSub;

  /// v52: guardián del «conectando» — el estado connecting JAMÁS es eterno.
  /// Si un await del transporte se cuelga (plugin mudo, radio a medias), el
  /// guardián corta con leave() + error honesto dentro del plazo máximo.
  /// Es la cura del «la sala queda cargando indefinidamente»: la UI siempre
  /// se recupera sola, anfitrión o invitado.
  Timer? _connectGuard;

  RoomLink _defaultLink(RoomMode m) => switch (m) {
    RoomMode.cerca => NearbyLink(),
    RoomMode.wifi => LanLink(),
    RoomMode.bt => BtLink(),
    // Modo Servidor (v19 · devuelto por orden del dueño): el relay
    // socket.io del propio usuario.
    RoomMode.servidor => ServerLink(
      serverUrl: _serverUrl(_store),
      token: serverToken,
    ),
  };

  /// URL del servidor socket.io del usuario (vive en los prefs del store).
  static String _serverUrl(AppStore store) =>
      store.prefs?.getString('valorave.liveServerAddr') ?? '';

  String get serverAddress =>
      _store.prefs?.getString('valorave.liveServerAddr') ?? '';
  String get serverToken =>
      _store.prefs?.getString('valorave.liveServerToken') ?? '';

  /// Fija la URL del servidor (vacía = sin servidor). Tolerante sin prefs.
  void setServerAddress(String v) {
    _store.prefs?.setString('valorave.liveServerAddr', v.trim());
    notifyListeners();
  }

  void setServerToken(String v) {
    _store.prefs?.setString('valorave.liveServerToken', v.trim());
    notifyListeners();
  }

  /// Prueba el servidor del usuario (ServerLink.probe): null = OK.
  Future<String?> probeServer() async {
    final url = serverAddress.trim();
    if (url.isEmpty) return 'Pega la URL de tu servidor (host:puerto)';
    final link = ServerLink(serverUrl: url, token: serverToken);
    return link.probe();
  }

  // ── Lectura para la UI (superficie compatible con Lista/Checkout/SalaViva)

  RoomStatus get status => _status;
  String get code => _code;

  /// Identidad pública de la sala (para el QR/anuncio). No es el código.
  String get roomId => _roomId;
  String get myName => _myName;
  RoomMode get mode => _mode;
  bool get connected => _status == RoomStatus.connected;

  List<RoomMember> get members => List.unmodifiable(_members);
  bool get isHost => _isHost;
  String get roomName => _roomName;
  bool get isPublic => _isPublic;
  String? get lastError => _lastError;

  /// v53: error del ÚLTIMO INTENTO DE ESCUCHA — separado de [lastError]
  /// (el del join/create). Antes un «Te sacaron de la sala» o el corte del
  /// guardián sobrevivía a volver al hub y se pintaba bajo SALAS CERCANAS
  /// como si fuera un fallo de la radio («Error honesto del escaneo»),
  /// fuera de contexto y sin forma de limpiarlo.
  String? get lastScanError => _lastScanError;

  String? _lastScanError;
  bool get scanning => _scanning;
  List<RoomAd> get foundRooms => List.unmodifiable(_foundRooms);

  /// Identidad propia dentro de la sala.
  String get myId =>
      _myPeerId.isNotEmpty ? _myPeerId : (_isHost ? 'host' : 'me');

  /// Rol propio: 'host' | 'coprop' | 'editor' | 'viewer'.
  String get myRole => _myRole;

  /// v39: ¿soy el co-propietario (segundo al mando)?
  bool get isCoprop => _myRole == 'coprop';

  /// v39: ¿hay un co-propietario en la sala (relevo posible)?
  bool get hasCoprop => _members.any((m) => m.role == 'coprop');

  /// v39: el co-propietario PRIMERO en la fila (único reclamante del
  /// relevo: todos ven la misma lista y eligen a la misma persona).
  RoomMember? get firstCoprop {
    for (final m in _members) {
      if (m.role == 'coprop') return m;
    }
    return null;
  }

  /// El anfitrión administra (renombrar/cerrar/expulsar/roles).
  bool get canAdmin => _isHost;

  /// Un observador ve la lista pero no la toca (gate en _emit).
  bool get isViewer => _myRole == 'viewer';

  /// Etiqueta humana del modo activo.
  String get modeLabel => _mode.label;

  /// Miembros normalizados: anfitrión SIEMPRE arriba, yo primero entre
  /// invitados, cada uno con su rol.
  List<RoomMember> get visibleMembers {
    final hostEntry = _isHost
        ? RoomMember(id: 'host', name: _myName, role: 'host')
        : (_members.where((m) => m.id == 'host').firstOrNull ??
              RoomMember(id: 'host', name: 'Anfitrión', role: 'host'));
    final rest = _members.where((m) => m.id != 'host').toList()
      ..sort((a, b) {
        final meA = a.id == _myPeerId ? 0 : 1;
        final meB = b.id == _myPeerId ? 0 : 1;
        if (meA != meB) return meA - meB;
        return a.name.compareTo(b.name);
      });
    return [hostEntry, ...rest];
  }

  /// Anfitrión WiFi: IP:puerto de su hub («este teléfono es la sala»).
  String get lanAddress {
    if (_mode != RoomMode.wifi || !_isHost) return '';
    final hub = _link is LanLink ? (_link as LanLink).hub : null;
    final ip = hub?.hostIp;
    return (ip == null || ip.isEmpty) ? '' : '$ip:${LanHubImpl.kTcpPort}';
  }

  // ── Config del lobby ──────────────────────────────────────────────────────

  void setMode(RoomMode m) {
    // v42 (Goldfish H-3): jamás cambia el modo de una sala VIVA. Antes el
    // selector compartido (o abrir una invitación mientras se era anfitrión)
    // dejaba el host en «Cerca» con la sala creada en WiFi: el QR mentía el
    // modo, el timeout era el equivocado y la IP del host desaparecía.
    if (_status == RoomStatus.connecting || _status == RoomStatus.connected) {
      return;
    }
    // v72 (GF-A10): voltear el segmento corta la escucha del modo VIEJO —
    // la guardia v42 M-9 de startScan solo corría si se llamaba startScan
    // DE NUEVO: con la escucha activa el radar seguía oyendo anuncios del
    // modo anterior bajo la etiqueta del nuevo («Salas públicas por WiFi»
    // con anuncios de Cerca) hasta que el usuario paraba a mano. Se PARA y
    // la pizarra se vacía (stopScan); volver a escuchar es explícito.
    if (_scanning && _scanMode != m) {
      unawaited(stopScan());
    }
    _mode = m;
    notifyListeners();
  }

  void setMyName(String v) {
    _myName = RoomProtocol.cleanName(v);
    notifyListeners();
  }

  void setRoomName(String v) {
    _roomName = v.trim().length > 32 ? v.trim().substring(0, 32) : v.trim();
    notifyListeners();
  }

  void setPublic(bool v) {
    _isPublic = v;
    notifyListeners();
  }

  // ── PIN de emojis (v19.8) ────────────────────────────────────────────────

  /// PIN actual de la sala (solo tiene sentido en el anfitrión).
  String get pinEmoji => _pinEmoji;
  bool get hasPin => _pinEmoji.isNotEmpty;

  /// Fija (o limpia) el PIN de la sala en el lobby de creación.
  void setPin(String pin) {
    _pinEmoji = pin;
    notifyListeners();
  }

  // ── Crear / Unirse (deterministas) ────────────────────────────────────────

  /// Crea la sala: el enlace arranca como ANFITRIÓN (rol explícito — nunca
  /// se infiere). Devuelve null si la sala quedó viva.
  Future<String?> create({
    required String name,
    String roomName = '',
    bool isPublic = true,
    RoomMode? mode,
    String pin = '',
    // v63 (Goldfish FINAL · BAJA): seam de tests — el gate visual hornea el
    // código de sala para que el golden NO cambie en cada regeneración
    // (Random.secure masca el pixel-compare del asset de regresión).
    // Producción: null → el código sigue saliendo del RNG seguro.
    String? code,
  }) async {
    if (_status == RoomStatus.connecting) return 'Ya hay una conexión en curso';
    if (_status == RoomStatus.connected) {
      return 'Ya estás en una sala: sal primero para crear otra';
    }
    if (name.trim().isEmpty) return 'Escribe tu nombre';
    // v54 (GF-A7): en Servidor sin URL no hay nada que abrir — antes el
    // _linkFactory armaba ServerLink('') y el usuario esperaba la cortina
    // 8-12 s hasta el fallo (o un error técnico crudo). El guard usa la
    // MISMA frase honesta de probeServer().
    final effMode = mode ?? _mode;
    if (effMode == RoomMode.servidor && serverAddress.trim().isEmpty) {
      return 'Pega la URL de tu servidor (host:puerto)';
    }
    await stopScan();

    _myName = RoomProtocol.cleanName(name);
    _mode = mode ?? _mode;
    _isHost = true;
    _roomName = roomName.trim();
    _isPublic = isPublic;
    _pinEmoji = pin;
    _code = (code != null && code.isNotEmpty) ? code : RoomProtocol.newCode();
    // v36/F12: la identidad pública es un ID distinto del código. El
    // anuncio/QR lleva `_roomId`; el código solo se comparte de palabra.
    _roomId = RoomProtocol.newCode();
    // v40 (COD-10): defensa en profundidad — identidad y credencial JAMÁS
    // coinciden (el RNG ya es seguro, pero el invariant se blinda).
    while (_roomId == _code) {
      _roomId = RoomProtocol.newCode();
    }
    _myPeerId = 'host';
    _myRole = 'host';
    _lastError = null;
    _members.clear();

    // v43 (Goldfish P3 · re-chequeo del Goldfish final): SIN awaits entre
    // el check y «connecting» — antes el bloque iba tras _teardown/_wire y
    // el perdedor del doble tap desconectaba el enlace del ganador.
    if (_status == RoomStatus.connecting || _status == RoomStatus.connected) {
      return 'Ya hay una conexión en curso';
    }
    _status = RoomStatus.connecting;
    _armConnectGuard(); // v52: connecting jamás es eterno
    notifyListeners();

    final link = _linkFactory(_mode);
    await _teardown();
    _link = link;
    _wire(link);

    try {
      await link.startHost(
        roomId: _roomId,
        roomCode: _code,
        myName: _myName,
        roomName: _roomName,
        isPublic: _isPublic,
      );
      // BT falla por stream (serverStart false → status error): se le da un
      // instante para que llegue antes de declarar victoria. v40 (COD-3):
      // además del error explícito, SOLO hay victoria con el enlace VIVO —
      // sin salas fantasma «En vivo» a las que nadie puede entrar.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (_status != RoomStatus.connected) {
        final reason = _lastError ?? 'No se pudo crear la sala';
        await leave();
        return reason;
      }
      _status = RoomStatus.connected;
      _disarmConnectGuard(); // v52: sala viva — el guardián calla
      _snapshot = _sanitizedCart();
      attachStoreListener();
      _startTimers();
      notifyListeners();
      return null;
    } catch (e) {
      await leave();
      // Mensaje humano si el Exception trae un reason conocido (v40/COD-20:
      // una sola asignación — la primera era código muerto).
      final raw = '$e'.replaceAll('Exception: ', '');
      _lastError = RoomProtocol.errorMessage(raw) == 'Error: $raw'
          ? 'No se pudo crear la sala: revisa Bluetooth/red'
          : RoomProtocol.errorMessage(raw);
      notifyListeners();
      return _lastError;
    }
  }

  /// Se une a una sala por código (o a un anuncio del escaneo / invitación
  /// QR). Solo hay éxito cuando el ANFITRIÓN contestó con `welcome` — sin
  /// salas fantasma. v40 (COD-1): [roomId] lleva la identidad pública de
  /// la invitación (QR/deep link) hasta el dial — sin ella, NINGÚN
  /// transporte podía resolver código→sala.
  Future<String?> join({
    required String name,
    required String code,
    RoomMode? mode,
    RoomAd? ad,
    String? roomId,
    String pin = '',
    String? host,
    int? port,
  }) async {
    if (_status == RoomStatus.connecting) return 'Ya hay una conexión en curso';
    if (_status == RoomStatus.connected) {
      return 'Ya estás en una sala: sal primero para unirte a otra';
    }
    if (name.trim().isEmpty) return 'Escribe tu nombre';
    final c = code.trim().toUpperCase();
    if (!RoomProtocol.isValidCode(c)) {
      return 'El código de la sala tiene 8 caracteres (letras y números)';
    }
    // v54 (GF-A7): guard temprano del modo Servidor sin URL (igual que en
    // create) — nada de cortinas eternas sobre un ServerLink('') vacío.
    // El ServerLink del relay SOLO lee serverUrl de los prefs: el host/port
    // es de los otros modos y no lo salva.
    final effMode = ad?.mode ?? mode ?? _mode;
    if (effMode == RoomMode.servidor && serverAddress.trim().isEmpty) {
      return 'Pega la URL de tu servidor (host:puerto)';
    }
    await stopScan();

    // v70: el intento queda grabado (con todos sus argumentos) para el
    // «Reintentar conexión» de Sala Viva tras un error honesto.
    _lastJoin = {
      'name': name,
      'code': code,
      'mode': mode,
      'ad': ad,
      'roomId': roomId,
      'pin': pin,
      'host': host,
      'port': port,
    };

    _myName = RoomProtocol.cleanName(name);
    _mode = ad?.mode ?? mode ?? _mode;
    _isHost = false;
    // v36/F12: el código es SOLO el que el invitado escribió. El anuncio
    // aporta la identidad pública (roomId), nunca la credencial.
    _code = c;
    _roomId =
        ad?.roomId ??
        (roomId != null && roomId.trim().isNotEmpty ? roomId.trim() : '');
    _roomName = ad?.roomName ?? '';
    _isPublic = true;
    _pinEmoji = '';
    _joinedPin = pin; // v40 (COD-5): el candado viaja conmigo
    _myPeerId = '';
    _myRole = 'editor';
    _lastError = null;
    _members.clear();

    // v43 (Goldfish P3 · re-chequeo del Goldfish final): mismo orden que en
    // create — check y «connecting» sin awaits intermedios.
    if (_status == RoomStatus.connecting || _status == RoomStatus.connected) {
      return 'Ya hay una conexión en curso';
    }
    _status = RoomStatus.connecting;
    _armConnectGuard(); // v52: connecting jamás es eterno
    notifyListeners();

    final link = _linkFactory(_mode);
    await _teardown();
    _link = link;
    _wire(link);

    try {
      await link.dial(
        roomId: _roomId,
        roomCode: _code,
        myName: _myName,
        host: ad?.host ?? host,
        port: ad?.port ?? port,
        endpointId: ad?.endpointId,
      );
      // Enlace a nivel transporte (BT puede tardar por el emparejamiento).
      final linked = await _waitForStatus(link, _dialTimeout());
      if (!linked) {
        await leave();
        // v52: si el guardián cortó (transporte mudo), SU error honesto
        // manda sobre el genérico.
        return _lastError ??
            (_mode == RoomMode.bt
                ? RoomProtocol.errorMessage('bt_timeout')
                : 'No se encontró esa sala por ${_mode.label}. ¿El anfitrión la '
                      'creó en otro modo?');
      }
      // v65 (GF-A2): la unión MANUAL por código en Servidor sale del dial
      // con la identidad pública resuelta por el relay (ack `room`). Se
      // adopta ANTES del hello — entonces viaja como prueba HMAC (v36/F12)
      // y el código y el PIN JAMÁS pasan en claro por el relay (§6 v62).
      if (_roomId.isEmpty) {
        final rid = link.resolvedRoomId.trim();
        if (rid.isNotEmpty) _roomId = rid;
      }
      // Handshake: hello → welcome. Sin respuesta del anfitrión no hay sala.
      // v36/F12: cuando se conoce la identidad pública (roomId — por
      // anunciación o resuelta por el relay, v65 GF-A2), el código y el PIN
      // viajan como HMAC-SHA256(code|pin, roomId) — el relay ve la prueba,
      // no la credencial. El fallback con `code` queda SOLO para uniones
      // cuyo transporte no resolvió identidad pública (pares viejos).
      _welcome = Completer<String?>();
      final hello = <String, dynamic>{'name': _myName};
      if (_roomId.isNotEmpty) {
        hello['proof'] = _proofFor(_code, pin);
      } else {
        hello['code'] = _code;
        hello['pin'] = pin;
      }
      await link.send('hello', hello);
      final err = await _welcome!.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => 'El anfitrión no respondió (¿código correcto?)',
      );
      _welcome = null;
      if (err != null) {
        await leave();
        return err;
      }
      _disarmConnectGuard(); // v52: welcome confirmado — el guardián calla
      attachStoreListener();
      _startTimers();
      notifyListeners();
      return null;
    } catch (e) {
      await leave();
      final raw = '$e'.replaceAll('Exception: ', '');
      final human = RoomProtocol.errorMessage(raw);
      return human == 'Error: $raw' ? 'No se pudo conectar: $raw' : human;
    }
  }

  /// Plazo del enlace por modo (BT: emparejamiento hasta 45 s).
  /// v52: [debugDialTimeoutOverride] es el seam de tests — el guardián del
  /// connecting hereda el mismo plazo.
  @visibleForTesting
  Duration? debugDialTimeoutOverride;

  Duration _dialTimeout() =>
      debugDialTimeoutOverride ??
      switch (_mode) {
        RoomMode.bt => const Duration(seconds: 50),
        RoomMode.cerca => const Duration(seconds: 25),
        RoomMode.servidor => const Duration(seconds: 12),
        RoomMode.wifi => const Duration(seconds: 15),
      };

  /// Espera a que el enlace quede conectado o falle dentro del plazo.
  Future<bool> _waitForStatus(RoomLink link, Duration timeout) async {
    if (link.status == RoomStatus.connected) return true;
    if (link.status == RoomStatus.error) return false;
    final c = Completer<bool>();
    late final StreamSubscription<RoomStatus> sub;
    sub = link.statusStream.listen((s) {
      if (c.isCompleted) return;
      if (s == RoomStatus.connected) {
        c.complete(true);
      } else if (s == RoomStatus.error) {
        c.complete(false);
      } else if (s == RoomStatus.disconnected) {
        // v42 (Goldfish H-4): la desconexión explícita (cancelar) también
        // corta la espera del dial.
        c.complete(false);
      }
    });
    final t = Timer(timeout, () {
      if (!c.isCompleted) c.complete(false);
    });
    final r = await c.future;
    await sub.cancel();
    t.cancel();
    return r;
  }

  // ── Cableado del enlace ───────────────────────────────────────────────────

  void _wire(RoomLink link) {
    // v46 (COD-A1): el listener lleva onError — cualquier sorpresa futura del
    // borde de red muere con rastro (room_error honesto al usuario), no en
    // silencio en el zone guard de main.dart.
    _sub = link.events.listen(
      _onEvent,
      onError: (Object e) {
        // Sorpresa del borde de red: el estado refleja el fallo honesto
        // (misma ruta que room_error), no muere en silencio.
        // v62 (GF-A6): es un error del ENLACE, no de una validación de
        // parche — «Cambio inválido» decía lo que no pasaba.
        _lastError = RoomProtocol.errorMessage('link_lost');
        if (_status == RoomStatus.connected && !_disposed) {
          _status = RoomStatus.error;
          notifyListeners();
        }
      },
    );
    _statusSub = link.statusStream.listen((s) {
      if (s == RoomStatus.error &&
          _status == RoomStatus.connected &&
          !_isHost) {
        // Invitado conectado cuyo enlace murió: host_lost honesto, no limbo.
        _lastError = RoomProtocol.errorMessage('host_lost');
        _store.pushNotification(
          kind: NotifKind.info,
          title: 'Se perdió al anfitrión',
          body: 'La sala se cerró. Vuelve a la lista.',
        );
        unawaited(leave());
        return;
      }
      // El ANFITRIÓN vive con su enlace. El INVITADO NO: su estado de sala
      // solo cambia con welcome/room_error (el «conectado» del transporte es
      // apenas el cable — sin la confirmación del anfitrión no hay sala).
      if (_isHost) _status = s;
      // v47 (COD-5): guard tras awaits del transporte — un callback en
      // vuelo que retome tras dispose() no lanza (familia COD-18 v40).
      if (!_disposed) notifyListeners();
    });
  }

  // ── Eventos entrantes (protocolo v19) ─────────────────────────────────────

  void _onEvent(RoomEvent ev) {
    final fromId = '${ev.payload['fromId'] ?? ''}';
    if (fromId.isNotEmpty) _touch(fromId);
    switch (ev.type) {
      // ── Anfitrión: un invitado llama a la puerta ──
      case 'hello' when _isHost:
        _hostOnHello(fromId, ev.payload);

      case 'ping' when _isHost:
        _touch(fromId);

      case 'typing':
        if (_isHost && fromId.isNotEmpty) {
          _typingUntilMs[fromId] = _nowMs + _typingMs;
          // v40 (COD-11): el anfitrión también VE quién escribe (Sala Viva).
          final m = _members.where((x) => x.id == fromId).firstOrNull;
          if (m != null && !m.typing) m.typing = true;
        } else if (!_isHost) {
          // v40 (COD-11): circuito cerrado — el anfitrión difunde quién
          // escribe y los invitados lo ven en la Sala Viva.
          // v41 (COD-7): el casamiento es por ID, no por nombre — dos
          // «Comprador» en la sala ya no encienden juntos, y nadie se ve
          // escribir a sí mismo.
          final ids = (ev.payload['ids'] as List?) ?? const [];
          for (final m in _members) {
            m.typing = m.id != _myPeerId && ids.contains(m.id);
          }
          _typingClearTimer?.cancel();
          _typingClearTimer = Timer(const Duration(seconds: 4), () {
            _typingClearTimer = null;
            var changed = false;
            for (final m in _members) {
              if (m.typing) {
                m.typing = false;
                changed = true;
              }
            }
            if (changed && !_disposed) notifyListeners();
          });
        }

      // ── Invitado: la sala existe ──
      case 'welcome':
        _onWelcome(ev.payload);

      // v41 (COD-1): el anfitrión ES la autoridad — los eventos de gobierno
      // (members · role_change · your_role · kicked · host_transfer ·
      // room_closed · room_renamed) solo viajan DEL anfitrión a los
      // miembros. Si le llegan a ÉL, son forjados o ecos: se ignoran
      // (un mensaje ya no vacía ni secuestra la sala).
      case 'members' ||
              'role_change' ||
              'your_role' ||
              'kicked' ||
              'host_transfer' ||
              'room_closed' ||
              'room_renamed'
          when _isHost:
        // Eventos de gobierno que llegan AL anfitrión: forjados o ecos.
        // Se ignoran (un mensaje ya no vacía ni secuestra la sala).
        break;

      case 'members':
        _applyMembers(ev.payload['members']);

      case 'room_pulse':
        // v39: el anfitrión está vivo — el vigilante reinicia su reloj.
        _lastPulseMs = _nowMs;

      case 'host_transfer':
        _onHostTransfer(ev.payload);

      case 'room_renamed':
        final n = '${ev.payload['name'] ?? ''}'.trim();
        if (n.isNotEmpty) _roomName = n;

      case 'room_closed':
        final reason = '${ev.payload['reason'] ?? 'closed'}';
        _lastError = reason == 'purchase'
            ? 'La compra se cerró: la sala terminó'
            : 'El anfitrión cerró la sala';
        _store.pushNotification(
          kind: NotifKind.info,
          title: 'La sala se cerró',
          body: reason == 'purchase'
              ? 'La compra se guardó y la sala terminó. Vuelve a la lista.'
              : 'El anfitrión terminó la sala.',
        );
        unawaited(leave());

      case 'role_change':
        final id = '${ev.payload['id'] ?? ''}';
        final role = '${ev.payload['role'] ?? 'editor'}';
        if (id.isNotEmpty && kRoomRoles.contains(role)) {
          final m = _members.where((x) => x.id == id).firstOrNull;
          if (m != null) m.role = role;
        }

      case 'your_role':
        final role = '${ev.payload['role'] ?? 'editor'}';
        if (kRoomRoles.contains(role)) {
          _myRole = role;
          _store.pushNotification(
            kind: NotifKind.info,
            title: switch (role) {
              'viewer' => 'Ahora eres visualizador',
              'coprop' => 'Ahora eres co-propietario',
              _ => 'Ahora puedes editar',
            },
            body: switch (role) {
              'viewer' => 'Puedes VER la lista, pero no modificarla.',
              'coprop' =>
                'Editas la lista y llevas la sala si el anfitrión se '
                    'desconecta.',
              _ => 'El anfitrión te devolvió la edición de la lista.',
            },
          );
        }

      case 'kicked':
        _lastError = RoomProtocol.errorMessage('kicked');
        unawaited(leave());

      case 'item_add' ||
          'item_update' ||
          'item_remove' ||
          'list_clear' ||
          'list_replace':
        // v40 (COD-7): el anfitrión es la autoridad — valida ANTES de
        // aplicar y de retransmitir (un parche fuera de regla jamás entra
        // al store ni se propaga). El invitado confía: ya pasó por el host.
        if (_isHost) {
          // v41 (COD-1): además de la regla, la PUERTA — el anfitrión solo
          // obedece mutaciones de MIEMBROS (sockets que pasaron por
          // hello→welcome). Un intruso con el roomId (que es público) ya
          // no inyecta ítems en la lista de todos.
          if (fromId.isEmpty || !_members.any((m) => m.id == fromId)) {
            if (fromId.isNotEmpty) {
              unawaited(
                _link?.sendTo(fromId, 'room_error', {'reason': 'not_found'}),
              );
            }
            return;
          }
          final author = fromId.isNotEmpty ? fromId : 'host';
          switch (ev.type) {
            case 'item_add':
              final item = RoomProtocol.sanitizeItem(
                ev.payload['item'],
                author,
              );
              if (item == null) {
                if (fromId.isNotEmpty) {
                  unawaited(
                    _link?.sendTo(fromId, 'room_error', {'reason': 'bad_item'}),
                  );
                }
                return;
              }
              // v54 (GF-A5): el tope de 120 que el protocolo heredó del
              // servidor v13.3 era letra muerta — sin él, un par podía
              // inflar la lista sin techo (solo el límite de 16 KB por
              // mensaje la acotaba). El anfitrión lo impone ANTES de
              // aplicar y de retransmitir.
              if (_store.cart.length >= kRoomListCap) {
                if (fromId.isNotEmpty) {
                  unawaited(
                    _link?.sendTo(fromId, 'room_error', {
                      'reason': 'list_full',
                    }),
                  );
                }
                return;
              }
              _applyRemote(ev.type, {'item': item, 'byId': fromId});
              _relay(ev.type, {'item': item, 'byId': fromId}, fromId);
            case 'item_update':
              final id = '${ev.payload['id'] ?? ''}';
              final patch = RoomProtocol.sanitizePatch(ev.payload['patch']);
              if (id.isEmpty || patch == null) {
                if (fromId.isNotEmpty) {
                  unawaited(
                    _link?.sendTo(fromId, 'room_error', {
                      'reason': 'bad_update',
                    }),
                  );
                }
                return;
              }
              // v61 (Goldfish): LWW por (itemId, campo) — el ts ORIGINAL del
              // autor descarta los campos viejos y el anfitrión retransmite
              // el parche vivo CON su ts original para que los invitados
              // decidan igual (todos convergen al mismo estado).
              final ts = (ev.payload['ts'] as num?)?.toInt() ?? 0;
              final live = RoomProtocol.filterPatchLww(
                _itemFieldTs,
                id,
                patch,
                ts,
              );
              if (ts > 0 && live.isEmpty) {
                return; // parche viejo: nada que aplicar
              }
              _applyRemote(ev.type, {'id': id, 'patch': live, 'byId': fromId});
              _relay(ev.type, {
                'id': id,
                'patch': live,
                'ts': ts,
                'byId': fromId,
              }, fromId);
            case 'item_remove':
              final id = '${ev.payload['id'] ?? ''}';
              if (id.isEmpty) {
                if (fromId.isNotEmpty) {
                  unawaited(
                    _link?.sendTo(fromId, 'room_error', {
                      'reason': 'bad_remove',
                    }),
                  );
                }
                return;
              }
              _itemFieldTs.removeWhere((k, _) => k.startsWith('$id/'));
              _applyRemote(ev.type, ev.payload);
              _relay(ev.type, ev.payload, fromId);
            case 'list_replace':
              final items = RoomProtocol.sanitizeItems(
                ev.payload['items'],
                author,
              );
              if (items == null) {
                if (fromId.isNotEmpty) {
                  unawaited(
                    _link?.sendTo(fromId, 'room_error', {
                      'reason': 'bad_items',
                    }),
                  );
                }
                return;
              }
              // v54 (GF-A5): un reemplazo tampoco entra con más del tope.
              if (items.length > kRoomListCap) {
                if (fromId.isNotEmpty) {
                  unawaited(
                    _link?.sendTo(fromId, 'room_error', {
                      'reason': 'list_full',
                    }),
                  );
                }
                return;
              }
              _applyRemote(ev.type, {'items': items, 'byId': fromId});
              _relay(ev.type, {'items': items, 'byId': fromId}, fromId);
            default: // list_clear: viaja liviano, sin payload que validar
              _applyRemote(ev.type, ev.payload);
              _relay(ev.type, ev.payload, fromId);
          }
        } else {
          // v72 (GF-A12): LWW también en el salto invitado — el anfitrión
          // retransmite el parche con su ts ORIGINAL (v61) «para que los
          // invitados decidan igual», pero la rama invitada aplicaba TODO
          // lo que llegaba sin el filtro: un parche ajeno MÁS VIEJO que la
          // escritura propia en vuelo se aplicaba igual (el invitado veía
          // su valor irse y volver hasta que el relevo propio regresaba y
          // §6 «LWW por timestamp» solo se cumplía a un salto). Espejo
          // exacto del filtro del anfitrión (arriba); para el resto de los
          // tipos y parches sin ts el comportamiento no cambia.
          var payload = ev.payload;
          if (ev.type == 'item_update') {
            final id = '${payload['id'] ?? ''}';
            final patch = RoomProtocol.sanitizePatch(payload['patch']);
            final ts = (payload['ts'] as num?)?.toInt() ?? 0;
            if (id.isNotEmpty && patch != null && ts > 0) {
              final live = RoomProtocol.filterPatchLww(
                _itemFieldTs,
                id,
                patch,
                ts,
              );
              if (live.isEmpty) {
                return; // parche viejo: nada que aplicar (espejo del host)
              }
              payload = {
                'id': id,
                'patch': live,
                'byId': '${payload['byId'] ?? ''}',
              };
            }
          }
          _applyRemote(ev.type, payload);
        }

      case 'member_left':
        // El enlace vio caer a un par (solo importa del lado del anfitrión).
        if (_isHost) {
          final id = fromId.isNotEmpty ? fromId : '${ev.payload['id'] ?? ''}';
          if (id.isEmpty || id == 'host') return;
          _dropMember(id);
        }

      case 'room_error':
        // v42 (Goldfish M-8): solo el INVITADO reacciona. Antes un peer
        // cualquiera podía tumbar el estado del anfitrión con un mensaje
        // falsificado y la sala viva aparecía «con error».
        if (_isHost) return;
        final reason = '${ev.payload['reason'] ?? 'error'}';
        if (_welcome != null && !_welcome!.isCompleted) {
          _welcome!.complete(RoomProtocol.errorMessage(reason));
          return;
        }
        _lastError = RoomProtocol.errorMessage(reason);
        // v71 (GF-A1): solo un motivo de sala/enlace MUERTO tumba el
        // estado. Un rechazo de VALIDACIÓN en sesión (bad_item ·
        // bad_update · list_full — p. ej. el ítem 121 con
        // kRoomListCap = 120) llega con el enlace CONNECTED y la lista
        // siguiendo sincronizada: antes pasaba el estado a error con el
        // sello «Enlace caído» mintiendo y las mutaciones del invitado
        // mudas, y el único remedio ofrecido era el re-join completo.
        // El aviso vive en [_lastError] — el banner de la Sala Viva lo
        // pinta en cualquier estado.
        const validacion = {
          'bad_item',
          'bad_update',
          'list_full',
          // v72 (GF-A9): los otros dos rechazos de VALIDACIÓN que el propio
          // anfitrión EMITE en sesión (item_remove sin id · list_replace
          // insalible) — quedaron fuera del set v71 y tumbaban la sala del
          // invitado con el enlace CONNECTED, el defecto GF-A1 por otra
          // puerta.
          'bad_remove',
          'bad_items',
        };
        if (!validacion.contains(reason) || _status != RoomStatus.connected) {
          _status = RoomStatus.error;
        }
    }
    if (!_disposed) notifyListeners();
  }

  /// v39: la sala cambia de dueño — o porque el anfitrión SALIÓ (traspaso
  /// voluntario) o porque enmudeció y el co-propietario reclamó (relevo).
  /// El nuevo anfitrión recibe la sala completa (miembros + ítems + PIN)
  /// y la re-difunde; el resto actualiza su lista y sigue EN SALA.
  void _onHostTransfer(Map<String, dynamic> p) {
    final newHost = '${p['newHost'] ?? ''}';
    if (newHost.isEmpty) return;
    if (newHost == _myPeerId) {
      // ¡El relevo es conmigo! Me convierto en anfitrión SIN cerrar la
      // sala: sigo en la misma habitación con la misma lista.
      _isHost = true;
      _myRole = 'host';
      // El candado sobrevive al traspaso: el PIN viene del anfitrión
      // saliente (confianza de pares del propio protocolo).
      _pinEmoji = '${p['pin'] ?? ''}';
      _members
        ..clear()
        ..addAll(
          ((p['members'] as List?) ?? const [])
              .whereType<Map>()
              .map((m) => RoomMember.fromMap(Map<String, dynamic>.from(m)))
              .where((m) => m.id != _myPeerId && m.id != 'host'),
        );
      // La lista del anfitrión saliente es la verdad final: se aplica
      // suprimida (sin eco).
      _suppress = true;
      _store.applyRemoteRoomEvent('list_replace', {
        'items': (p['items'] as List?) ?? const [],
      });
      _suppress = false;
      _snapshot = _sanitizedCart();
      _startTimers(); // rama anfitrión: barrido + pulso
      unawaited(_broadcast('members', {'members': _allMembers()}));
      _store.pushNotification(
        kind: NotifKind.info,
        title: 'La sala es tuya',
        body: '${p['newHostName'] ?? 'El anfitrión'} te entregó la sala.',
      );
    } else {
      // Otro miembro lleva la sala ahora: actualizo y sigo como estaba.
      _applyMembers(p['members']);
      // v40 (COD-4): el reloj del vigilante NACE con el nuevo anfitrión —
      // sin esto, el segundo co-propietario veía silencio «viejo» (>30 s
      // del anfitrión MUERTO) y reclamaba de nuevo: split-brain con ≥2
      // coprops. Ahora tiene el presupuesto completo de 30 s.
      _lastPulseMs = _nowMs;
      _store.pushNotification(
        kind: NotifKind.info,
        title: 'Nuevo anfitrión',
        body: '${p['newHostName'] ?? 'El co-propietario'} lleva la sala ahora.',
      );
    }
  }

  /// Prueba HMAC-SHA256(code|pin, roomId) (v36/F12): el relay ve la prueba,
  /// no el código ni el PIN. El anfitrión la recalcula con sus secretos.
  String _proofFor(String code, String pin) {
    final key = utf8.encode('${code.toUpperCase()}|$pin');
    final data = utf8.encode(_roomId);
    return Hmac(sha256, key).convert(data).toString();
  }

  /// Anfitrión: valida código, PIN, cupo y asigna rol y entrega el estado
  /// COMPLETO.
  Future<void> _hostOnHello(String fromId, Map<String, dynamic> p) async {
    if (fromId.isEmpty) return;
    // v36/F12: si el invitado conoce el roomId, valida la prueba HMAC y
    // nunca compara el código en claro. Si no (unión manual por código),
    // conserva el camino antiguo.
    final proof = '${p['proof'] ?? ''}';
    if (proof.isNotEmpty) {
      if (proof != _proofFor(_code, _pinEmoji)) {
        await _link?.sendTo(fromId, 'room_error', {'reason': 'not_found'});
        return;
      }
    } else {
      final code = '${p['code'] ?? ''}'.trim().toUpperCase();
      if (code != _code) {
        await _link?.sendTo(fromId, 'room_error', {'reason': 'not_found'});
        return;
      }
      // PIN de emojis (v19.8): el candado de la puerta — sin coincidencia
      // exacta no entra, aunque tenga el código.
      if (_pinEmoji.isNotEmpty && '${p['pin'] ?? ''}' != _pinEmoji) {
        await _link?.sendTo(fromId, 'room_error', {'reason': 'bad_pin'});
        return;
      }
    }
    if (_members.length >= RoomProtocol.maxMembers) {
      await _link?.sendTo(fromId, 'room_error', {'reason': 'room_full'});
      return;
    }
    if (_members.any((m) => m.id == fromId)) return; // ya dentro
    final name = RoomProtocol.cleanName('${p['name'] ?? ''}');
    _members.add(RoomMember(id: fromId, name: name, role: 'editor'));
    _lastSeenMs[fromId] = _nowMs;
    await _link?.sendTo(fromId, 'welcome', {
      'roomName': _roomName,
      // v42 (Goldfish M-6): el invitado necesita la identidad pública para
      // volver a compartir el QR; sin ella la Sala Viva del invitado nacía
      // sin QR ni forma de invitar a nadie más.
      'roomId': _roomId,
      'isPublic': _isPublic,
      'you': fromId,
      'yourRole': 'editor',
      'members': _allMembers(),
      'items': _sanitizedCart(),
    });
    _broadcast('members', {'members': _allMembers()});
    _store.pushNotification(
      kind: NotifKind.info,
      title: 'Se unió $name',
      body:
          '${_members.length + 1} ${_members.isEmpty ? 'persona' : 'personas'} '
          'en la sala.',
    );
  }

  /// Invitado: el anfitrión entregó la sala completa — AHORA está en sala.
  void _onWelcome(Map<String, dynamic> p) {
    // v65 (GF-A7): el welcome SOLO vale durante el handshake propio
    // (hello→welcome). Uno repetido o fuera de tiempo es un eco/forjado —
    // re-aplicaría list_replace + members sobre la sala VIVA del invitado
    // (el gemelo COD-1 v41 del lado anfitrión, ahora cerrado en el otro).
    // v67 (GF-A3): endurecimiento del guard de la v65 (GF-A7) — además del
    // null, un welcome que llega con el handshake YA RESUELTO (rechazado o
    // cancelado: la ventana entre `complete(err)` y `_welcome = null`) no
    // re-aplica `list_replace` sobre el store.
    if (_isHost || _welcome == null || _welcome!.isCompleted) return;
    // v70: un code vacío ('' presente, no null) NUNCA sobrescribe la
    // credencial que el invitado escribió — el welcome del anfitrión no
    // reenvía el código y un '' borraba el pill de Sala Viva.
    final wc = '${p['code'] ?? ''}'.trim().toUpperCase();
    if (wc.isNotEmpty) _code = wc;
    _roomName = '${p['roomName'] ?? ''}';
    // v42 (Goldfish M-6): la identidad pública viaja en el welcome.
    final rid = '${p['roomId'] ?? ''}'.trim();
    if (rid.isNotEmpty) _roomId = rid;
    if (p['isPublic'] != null) _isPublic = p['isPublic'] != false;
    final you = '${p['you'] ?? ''}';
    if (you.isNotEmpty) _myPeerId = you;
    _myRole = '${p['yourRole'] ?? 'editor'}';
    _applyMembers(p['members']);
    _suppress = true;
    _store.applyRemoteRoomEvent('list_replace', {
      'items': (p['items'] as List?) ?? const [],
    });
    _suppress = false;
    _status = RoomStatus.connected;
    if (_welcome != null && !_welcome!.isCompleted) _welcome!.complete(null);
  }

  void _applyMembers(dynamic raw) {
    _members
      ..clear()
      ..addAll(
        ((raw as List?) ?? const []).whereType<Map>().map(
          (m) => RoomMember.fromMap(Map<String, dynamic>.from(m)),
        ),
      );
  }

  /// Aplica un evento remoto al store sin eco (guard de supresión). v40.
  void _applyRemote(String type, Map<String, dynamic> payload) {
    _suppress = true;
    _store.applyRemoteRoomEvent(type, payload);
    _suppress = false;
  }

  /// Lista completa de miembros (anfitrión incluido) para difusión.
  // v41 (COD-9): sin `online` — campo muerto (siempre true) retirado.
  List<Map<String, dynamic>> _allMembers() => [
    {'id': 'host', 'name': _myName, 'role': 'host'},
    for (final m in _members) {'id': m.id, 'name': m.name, 'role': m.role},
  ];

  void _relay(String type, Map<String, dynamic> payload, String fromId) {
    // Copia: los sends abren microtasks y otro evento puede mutar la lista
    // mientras se recorre (concurrencia de hello's simultáneos).
    for (final m in [..._members]) {
      if (m.id == fromId) continue;
      unawaited(_link?.sendTo(m.id, type, payload));
    }
  }

  void _dropMember(String id) {
    final m = _members.where((x) => x.id == id).firstOrNull;
    _members.removeWhere((x) => x.id == id);
    _lastSeenMs.remove(id);
    _typingUntilMs.remove(id);
    if (m != null) {
      _broadcast('members', {'members': _allMembers()});
      _store.pushNotification(
        kind: NotifKind.info,
        title: '${m.name} se fue',
        body:
            '${_members.length + 1} ${_members.isEmpty ? 'persona' : 'personas'} '
            'en la sala.',
      );
    }
  }

  // ── Timers: ping del invitado · barrido del anfitrión ─────────────────────

  void _startTimers() {
    _pingTimer?.cancel();
    _sweepTimer?.cancel();
    _pulseTimer?.cancel();
    _watchTimer?.cancel();
    if (!_isHost) {
      _lastPulseMs = _nowMs; // acaba de escuchar al anfitrión
      _pingTimer = Timer.periodic(const Duration(seconds: 8), (_) {
        if (connected) unawaited(_link?.send('ping', {}));
      });
      // v39: vigilante del relevo — silencio del anfitrión + soy el primer
      // co-propietario → la sala pasa a mis manos (jamás un limbo).
      _watchTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _watchdog(),
      );
    } else {
      _lastSeenMs
        ..clear()
        ..['host'] = _nowMs;
      _sweepTimer = Timer.periodic(const Duration(seconds: 5), (_) => _sweep());
      // v39: pulso de vida del anfitrión — cada 10 s, barato y suficiente.
      _pulseTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        if (connected) {
          unawaited(_broadcast('room_pulse', {'t': _nowMs}));
        }
      });
    }
  }

  /// v39: vigilante del invitado — si el anfitrión enmudece (> [_staleMs])
  /// y soy el PRIMER co-propietario, reclamo la sala.
  ///
  /// v41 (COD-2): el relevo por silencio SOLO puede cumplirse en Servidor,
  /// donde el relay re-enruta los mensajes del nuevo anfitrión. En los
  /// modos P2P la topología es ESTRELLA: el invitado solo tiene enlace al
  /// anfitrión, así que su `host_transfer` y sus pulsos jamás llegan a
  /// los demás (los `emitTo` de invitado degradan a `emit`) — «la sala no
  /// cae» se volvía «la sala se parte en silencio». En P2P el honesto es
  /// cerrar con `host_lost`: el anfitrión enmudeció y sin él no hay sala.
  void _watchdog() {
    if (!connected || _isHost) return;
    if (_nowMs - _lastPulseMs <= _staleMs) return;
    if (_mode != RoomMode.servidor) {
      _lastError = RoomProtocol.errorMessage('host_lost');
      _store.pushNotification(
        kind: NotifKind.info,
        title: 'Se perdió al anfitrión',
        body: 'La sala se cerró. Vuelve a la lista.',
      );
      unawaited(leave());
      return;
    }
    final co = firstCoprop;
    if (co == null) {
      // v61 (Goldfish): en Servidor sin co-propietario NADIE puede reclamar
      // la sala — antes el vigilante regresaba y los invitados quedaban
      // «conectados» para siempre con pings a un anfitrión muerto y el sello
      // «Sincronizado» mentiroso. §6: el limbo jamás es eterno — tras una
      // ventana extra de silencio (2×_staleMs) se cierra igual que en P2P.
      if (_nowMs - _lastPulseMs <= _staleMs * 2) return;
      _lastError = RoomProtocol.errorMessage('host_lost');
      _store.pushNotification(
        kind: NotifKind.info,
        title: 'Se perdió al anfitrión',
        body: 'La sala se cerró. Vuelve a la lista.',
      );
      unawaited(leave());
      return;
    }
    if (co.id != _myPeerId) return; // no me toca a mí
    unawaited(_claimHost());
  }

  /// v39: RELEVO — me convierto en anfitrión y la sala completa viaja a
  /// todos los demás (los datos quedan en espera hasta completar el envío).
  Future<void> _claimHost() async {
    if (!connected || _isHost) return;
    _isHost = true;
    _myRole = 'host';
    // v40 (COD-5): el candado NO se pierde — el PIN con el que este
    // miembro entró sigue siendo la llave de la puerta (paridad con el
    // traspaso voluntario, que ya viajaba con 'pin').
    _pinEmoji = _joinedPin;
    // El viejo anfitrión se fue; yo salgo de la lista de miembros (paso a
    // ser el 'host' de la lista) y me quedo con el resto tal cual.
    _members.removeWhere((m) => m.id == _myPeerId || m.id == 'host');
    _snapshot = _sanitizedCart();
    _startTimers(); // rama anfitrión: barrido + pulso
    final items = _sanitizedCart();
    // Copia: cada send abre microtasks y la lista puede mutar.
    for (final m in [..._members]) {
      try {
        await _link?.sendTo(m.id, 'host_transfer', {
          'newHost': _myPeerId,
          'newHostName': _myName,
          'members': _allMembers(),
          'items': items,
          'pin': _pinEmoji, // v40 (COD-5): el candado sobrevive al relevo
        });
      } catch (_) {
        /* el relevo sigue con el resto */
      }
    }
    _store.pushNotification(
      kind: NotifKind.info,
      title: 'La sala es tuya',
      body: 'El anfitrión se desconectó y tú eres el nuevo anfitrión.',
    );
    notifyListeners();
  }

  /// v39: TRASPASO voluntario — el anfitrión que SALE (sin cerrar) entrega
  /// la sala al co-propietario. Envía a TODOS y ESPERA cada envío: los
  /// datos quedan en espera hasta completar la entrega.
  Future<bool> _handoffToCoprop() async {
    final co = firstCoprop;
    if (co == null || _link == null || !connected) return false;
    final items = _sanitizedCart();
    for (final m in [..._members]) {
      try {
        await _link!.sendTo(m.id, 'host_transfer', {
          'newHost': co.id,
          'newHostName': co.name,
          'members': _allMembers(),
          'items': items,
          'pin': _pinEmoji, // el candado sobrevive al traspaso
        });
      } catch (_) {
        /* sigue con el resto */
      }
    }
    return true;
  }

  /// Anfitrión: presencia (silencio > 30 s fuera) + typing agregado.
  void _sweep() {
    if (!(_isHost && connected)) return;
    final now = _nowMs;
    _lastSeenMs['host'] = now;
    var changed = false;
    for (final m in [..._members]) {
      final t = _lastSeenMs[m.id];
      if (t == null || now - t > _staleMs) {
        _dropMember(m.id);
        changed = true;
      } else {
        // v40 (COD-11): la bandera «escribe…» vive y muere con el stamp.
        // v41 (COD-9): el baile de `online` se retiró — era un campo
        // perpetuamente true (los mudos se expulsan, nunca se marcan
        // offline) que solo pesaba en cada difusión.
        final wasTyping = m.typing;
        m.typing = (_typingUntilMs[m.id] ?? 0) > now;
        if (wasTyping != m.typing) changed = true;
      }
    }
    final typing = <String>[
      for (final m in _members)
        if ((_typingUntilMs[m.id] ?? 0) > now) m.id,
    ];
    if (changed) _broadcast('members', {'members': _allMembers()});
    if (typing.isNotEmpty) {
      // v41 (COD-7): la difusión viaja por ID (mismo criterio del receptor).
      _broadcast('typing', {'ids': typing});
    }
    if (!_disposed) notifyListeners(); // v47 (COD-5): tras awaits del broadcast
  }

  void _touch(String id) {
    if (id.isEmpty || id == 'host') return;
    _lastSeenMs[id] = _nowMs;
  }

  int get _nowMs => DateTime.now().millisecondsSinceEpoch;

  // ── Gobierno de la sala (v18.0 intacto) ───────────────────────────────────

  /// Anfitrión: renombra la sala (todos lo ven al instante).
  Future<void> renameRoom(String name) async {
    if (!canAdmin || !connected) return;
    final n = name.trim();
    if (n.isEmpty) return;
    _roomName = n.length > 32 ? n.substring(0, 32) : n;
    unawaited(_broadcast('room_renamed', {'name': _roomName}));
    notifyListeners();
  }

  /// Anfitrión: cierra la sala para todos (ellos vuelven solos a la Lista).
  /// v39: cerrar es CERRAR — sin traspaso (el traspaso es para SALIR sin
  /// cerrar, ver [leave]).
  Future<void> closeRoom({String reason = 'closed'}) async {
    if (!canAdmin || !connected) return;
    try {
      await _broadcast('room_closed', {'reason': reason});
    } finally {
      await leave(handoff: false);
    }
  }

  /// Anfitrión: cierra la sala al guardar una compra (auto-cierre v18.0).
  Future<void> closeAfterPurchase() async {
    if (!_isHost || !connected) return;
    try {
      await closeRoom(reason: 'purchase');
    } catch (_) {
      /* la compra manda */
    }
  }

  /// Anfitrión: saca a un miembro (solo a él; el resto sigue).
  Future<void> kickMember(String id) async {
    if (!canAdmin || !connected || id == 'host' || id == _myPeerId) return;
    await _link?.sendTo(id, 'kicked', {});
    _dropMember(id);
  }

  /// Anfitrión: cambia el rango de un miembro (v39: editor ↔ visualizador
  /// ↔ co-propietario — el co-propietario es el segundo al mando).
  Future<void> setMemberRole(String id, String role) async {
    if (!canAdmin || !connected || id == 'host') return;
    if (!kRoomRoles.contains(role)) return;
    final m = _members.where((x) => x.id == id).firstOrNull;
    if (m == null || m.role == role) return;
    m.role = role;
    unawaited(_broadcast('role_change', {'id': id, 'role': role}, exclude: id));
    unawaited(_link?.sendTo(id, 'your_role', {'role': role}));
    if (!_disposed) notifyListeners(); // v47 (COD-5): tras awaits del broadcast
  }

  // ── Acciones de la UI ─────────────────────────────────────────────────────

  /// Señal «escribiendo…» — v40 (COD-11): el circuito completo. El
  /// invitado se la manda al anfitrión (que la agrega y difunde); el
  /// anfitrión difunde la suya directo. Throttle ~1 s (un evento por golpe
  /// de teclado sería ruido).
  void sendTyping() {
    if (!connected) return;
    final now = _nowMs;
    if (now - _lastTypingSentMs < 900) return;
    _lastTypingSentMs = now;
    if (_isHost) {
      // v41 (COD-7): la identidad del anfitrión en la lista de los
      // invitados es el id 'host' — así nadie se casa por nombre.
      unawaited(
        _broadcast('typing', {
          'ids': ['host'],
        }),
      );
    } else {
      // El transporte porta la identidad en `fromId` — el payload no
      // necesita repetirla (revisión de diff v41: clave muerta fuera).
      unawaited(_link?.send('typing', {}));
    }
  }

  Map<String, dynamic>? _itemToMap(CartItem c) => RoomProtocol.sanitizeItem({
    'id': c.id,
    'name': c.name,
    'quantity': c.quantity,
    'price': c.price,
    'currency': c.currency,
    'checked': c.checked,
    if ((c.checkedBy ?? '').isNotEmpty) 'checkedBy': c.checkedBy,
  }, myId);

  List<Map<String, dynamic>> _sanitizedCart() =>
      _store.cart.map(_itemToMap).whereType<Map<String, dynamic>>().toList();

  /// Diff del store → item_add/item_update/item_remove. Las mutaciones
  /// REMOTAS llegan suprimidas y solo refrescan el snapshot.
  void _onStoreChanged() {
    final now = _sanitizedCart();
    // v40 (COD-6): el ANFITRIÓN cuya sala sigue viva (el enlace murió, la
    // sala no) difiere la salida de sus eventos; el invitado sin enlace YA
    // salió (host_lost), no tiene sala que reconstruir.
    final wasSuppressed =
        _suppress || (!_isHost && (!connected || _link == null));
    if (!wasSuppressed) {
      final prev = {for (final m in _snapshot) '${m['id']}': m};
      final next = {for (final m in now) '${m['id']}': m};
      for (final m in now) {
        final old = prev['${m['id']}'];
        if (old == null) {
          unawaited(_emit('item_add', {'item': m, 'byId': myId}));
        } else {
          final patch = <String, dynamic>{};
          for (final k in [
            'name',
            'quantity',
            'price',
            'currency',
            'checked',
            'checkedBy',
          ]) {
            if (old[k] != m[k]) {
              // v63 (GF-A1): el borrado viaja como '' (protocolo), no como
              // null — un parche con null no limpia la atribución del otro
              // lado y la sala diverge (§6).
              patch[k] = (k == 'checkedBy' && m[k] == null) ? '' : m[k];
            }
          }
          if (patch.isNotEmpty) {
            // v61 (Goldfish): el parche PROPIO viaja con sello ts y lo
            // registra en la memoria LWW local — un parche ajeno retrasado
            // (ts menor) será descartado al llegar.
            final ts = _nowMs;
            RoomProtocol.recordPatchLww(_itemFieldTs, '${m['id']}', patch, ts);
            unawaited(
              _emit('item_update', {
                'id': m['id'],
                'patch': patch,
                'ts': ts,
                'byId': myId,
              }),
            );
          }
        }
      }
      for (final id in prev.keys) {
        if (!next.containsKey(id)) {
          _itemFieldTs.removeWhere((k, _) => k.startsWith('$id/'));
          unawaited(_emit('item_remove', {'id': id, 'byId': myId}));
        }
      }
    }
    _snapshot = now;
  }

  // ── Escaneo de salas cercanas (lobby) ─────────────────────────────────────

  /// Escanea salas del modo activo (públicas). BT re-descubre cada 12 s
  /// (Android corta el discovery solo).
  Future<void> startScan() async {
    if (connected || _status == RoomStatus.connecting) return;
    // v42 (Goldfish M-9): si ya se escanea en OTRO modo, se corta antes de
    // arrancar el nuevo — antes el guard `_scanning` ignoraba el cambio y
    // el escáner viejo seguía bajo la etiqueta del modo nuevo.
    if (_scanning && _scanMode != _mode) await stopScan();
    if (_scanning) return;
    _scanning = true;
    _scanMode = _mode;
    _lastScanError = null; // v53: escucha nueva, pizarra limpia
    _foundRooms.clear();
    notifyListeners();
    try {
      switch (_mode) {
        case RoomMode.servidor:
          // El relay no anuncia salas: se entra con el código de 8 caracteres.
          _scanning = false;
          notifyListeners();
          return;
        case RoomMode.cerca:
          _nearScanner ??= NearbyHubImpl();
          await _nearAdSub?.cancel();
          _nearAdSub = _nearScanner!.roomAds.listen(_onAd);
          // v47 (COD-4): el bool de retorno es la vía SILENCIOSA de fallo
          // (discovery sin Play Services, bind UDP ocupado) — sin honorarlo
          // la UI quedaba en «Escuchando…» eterno (la v42 M-9 solo cubrió la
          // vía de EXCEPCIÓN).
          if (!await _nearScanner!.startScan()) throw Exception('scan-failed');
        case RoomMode.wifi:
          _lanScanner ??= LanHubImpl();
          await _lanAdSub?.cancel();
          _lanAdSub = _lanScanner!.roomAds.listen(_onAd);
          if (!await _lanScanner!.startScan()) throw Exception('scan-failed');
        case RoomMode.bt:
          _btScanner ??= BtHubImpl();
          await _btAdSub?.cancel();
          _btAdSub = _btScanner!.roomAds.listen(_onAd);
          await _btScanner!.startScan();
          _btRescanTimer?.cancel();
          _btRescanTimer = Timer.periodic(
            const Duration(seconds: 12),
            (_) => _btScanner?.startDiscovery(),
          );
      }
      _scanTimer?.cancel();
      _scanTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => _pruneAds(),
      );
    } catch (e) {
      // v42 (Goldfish M-9): un plugin de red puede lanzar (permisos,
      // Bluetooth apagado, hotspot sin MULTICAST). Antes la excepción se
      // perdía en el fire-and-forget y la UI quedaba en «Buscando…» eterno.
      _scanning = false;
      // v53: el error vive en el canal de ESCUCHA (el hub lo pinta bajo
      // SALAS CERCANAS; ya no contamina con errores de join/create).
      _lastScanError =
          'No se pudo escuchar salas por ${_mode.label}: '
          'revisa los permisos de red y Bluetooth.';
      if (!_disposed) notifyListeners();
    }
  }

  /// Modo del escaneo en curso (v42): para no mezclar transports.
  RoomMode? _scanMode;

  Future<void> stopScan() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    _btRescanTimer?.cancel();
    _btRescanTimer = null;
    await _lanAdSub?.cancel();
    await _nearAdSub?.cancel();
    await _btAdSub?.cancel();
    _lanAdSub = null;
    _nearAdSub = null;
    _btAdSub = null;
    await _lanScanner?.stopScan();
    await _nearScanner?.stopScan();
    await _btScanner?.stopScan();
    // v53: al parar, las salas avistadas se van con la escucha — antes la
    // lista sobrevivía a salir del hub y al volver ofrecía «Unirse» a
    // anfitriones ya muertos (el prune de 18 s solo corre con el timer
    // vivo).
    final hadRooms = _foundRooms.isNotEmpty || _scanning;
    _foundRooms.clear();
    if (_scanning || hadRooms) {
      _scanning = false;
      if (!_disposed) notifyListeners(); // v40 (COD-18)
    }
  }

  void _onAd(Map<String, dynamic> ad) {
    // v47 (COD-4): el hub BT reporta su incapacidad por anuncio de ERROR
    // ('off' | 'unavailable' | 'permissions') — antes caía al return por
    // roomId vacío y el lobby quedaba en «Buscando…» eterno y mudo.
    final scanErr = ad['error'];
    if (scanErr != null) {
      _scanning = false;
      // v53: error de ESCUCHA en su canal propio (ver [lastScanError]).
      _lastScanError = RoomProtocol.errorMessage('$scanErr');
      if (!_disposed) notifyListeners();
      return;
    }
    // v36/F12: el anuncio trae la identidad pública (`r`/`roomId`), nunca
    // el código. El código lo escribe el invitado.
    final roomId = '${ad['r'] ?? ad['roomId'] ?? ''}'.trim();
    if (roomId.isEmpty) return;
    final isPublic = ad['pub'] == true || ad['pub'] == 1;
    if (!isPublic) return; // privadas: solo por código
    final via = '${ad['via'] ?? ''}';
    final mode = via == 'bt'
        ? RoomMode.bt
        : (via == 'lan' ? RoomMode.wifi : RoomMode.cerca);
    final built = RoomAd(
      mode: mode,
      roomId: roomId,
      roomName: '${ad['name'] ?? ''}',
      hostName: '${ad['host'] ?? ''}',
      isPublic: true,
      seen: DateTime.now(),
      host: '${ad['ip'] ?? ad['address'] ?? ''}',
      // v46 (COD-1): puerto tolerante del anuncio — String de un par
      // forjador ya no lanza TypeError (cae al puerto del kit).
      port: ad['port'] is num
          ? (ad['port'] as num).toInt()
          : int.tryParse('${ad['port'] ?? ''}') ?? LanHubImpl.kTcpPort,
      endpointId: '${ad['endpointId'] ?? ''}',
    );
    final idx = _foundRooms.indexWhere((r) => r.key == built.key);
    if (idx >= 0) {
      _foundRooms[idx] = built;
    } else {
      _foundRooms.add(built);
    }
    _pruneAds();
    notifyListeners();
  }

  /// Seam de tests: inyecta un anuncio como si lo hubiera avistado el
  /// escáner — permite probar la UI de búsqueda y salas cercanas sin
  /// radio (mismo espíritu del seam RoomLink).
  @visibleForTesting
  void debugInjectAd(Map<String, dynamic> ad) => _onAd(ad);

  /// Seam de tests (v39 · continuidad): envejece el último pulso del
  /// anfitrión más allá del umbral — el vigilante verá silencio.
  @visibleForTesting
  void debugPulseStale() {
    _lastPulseMs = _nowMs - _staleMs - 1000;
  }

  /// Seam de tests (v39 · continuidad): dispara el vigilante a mano (sin
  /// esperar el Timer de 5 s).
  @visibleForTesting
  void debugWatchdog() => _watchdog();

  void _pruneAds() {
    final before = _foundRooms.length;
    _foundRooms.removeWhere((r) => r.stale);
    if (_foundRooms.length != before) notifyListeners();
  }

  // ── Emisión directa: sin enlace el evento no sale (v55: sin cola) ─────

  Future<void> _emit(String type, Map<String, dynamic> payload) async {
    // Gate de observador: un viewer VE la lista pero no la toca.
    if (isViewer &&
        (type.startsWith('item_') ||
            type == 'list_replace' ||
            type == 'list_clear')) {
      return;
    }
    if (_link == null || !connected) return;
    if (RoomProtocol.tooLarge(payload)) {
      // v40 (COD-17): el tope de 16 KB del protocolo se respeta — el
      // evento simplemente no viaja.
      return;
    }
    await _link!.send(type, payload);
  }

  /// Envía a todos los pares (anfitrión), salvo [exclude] (pe. quien ya
  /// recibió el evento 1:1).
  Future<void> _broadcast(
    String type,
    Map<String, dynamic> payload, {
    String? exclude,
  }) async {
    if (_link == null) return;
    if (_isHost) {
      // Copia: cada send abre microtasks y un hello simultáneo puede
      // mutar _members en medio de la iteración.
      for (final m in [..._members]) {
        if (exclude != null && m.id == exclude) continue;
        await _link!.sendTo(m.id, type, payload);
      }
    } else {
      await _link!.send(type, payload);
    }
  }

  /// v70: ¿hay un intento de unión que repetir? (para el «Reintentar
  /// conexión» de Sala Viva tras un error honesto).
  bool get canRetryLastJoin => _lastJoin != null;

  /// v70: repite el ÚLTIMO intento de unión con sus mismos argumentos
  /// (nombre · código · vía · anuncio · PIN · host) — el «Reintentar
  /// conexión» de Sala Viva no pide re-tipear nada.
  Future<String?> retryLastJoin() {
    final j = _lastJoin;
    if (j == null) return Future.value('No hay un intento que repetir');
    return join(
      name: j['name'] as String,
      code: j['code'] as String,
      mode: j['mode'] as RoomMode?,
      ad: j['ad'] as RoomAd?,
      roomId: j['roomId'] as String?,
      pin: (j['pin'] as String?) ?? '',
      host: j['host'] as String?,
      port: j['port'] as int?,
    );
  }

  /// Sale de la sala. v39: si el ANFITRIÓN sale con [handoff] y hay
  /// co-propietario, la sala NO cae — se entrega completa (miembros +
  /// ítems + PIN) y el co-propietario pasa a ser el anfitrión.
  Future<void> leave({bool handoff = true}) async {
    _disarmConnectGuard(); // v52: ya hay resolución — el guardián calla
    if (handoff && _isHost && connected) {
      await _handoffToCoprop();
    }
    _pingTimer?.cancel();
    _pingTimer = null;
    _sweepTimer?.cancel();
    _sweepTimer = null;
    _pulseTimer?.cancel();
    _pulseTimer = null;
    _watchTimer?.cancel();
    _watchTimer = null;
    // v42 (Goldfish H-4): cancelar también cierra el saludo pendiente —
    // antes el join seguía esperando 10 s y terminaba con «El anfitrión no
    // respondió» aunque el usuario ya hubiera cancelado.
    if (_welcome != null && !_welcome!.isCompleted) {
      _welcome!.complete('Cancelado');
    }
    _welcome = null;
    _typingClearTimer?.cancel();
    _typingClearTimer = null;
    _store.removeListener(_onStoreChanged);
    await _teardown();
    _status = RoomStatus.disconnected;
    _members.clear();
    _myPeerId = '';
    _myRole = 'editor';
    _isHost = false; // v40: sin anfitrión fantasma tras salir
    _pinEmoji = '';
    _joinedPin = '';
    _lastSeenMs.clear();
    _itemFieldTs.clear(); // v61: el sello LWW muere con la sala
    _typingUntilMs.clear();
    _snapshot = const [];
    if (!_disposed) notifyListeners(); // v47 (COD-5): tras awaits del leave
  }

  Future<void> _teardown() async {
    _sub?.cancel();
    _statusSub?.cancel();
    _sub = null;
    _statusSub = null;
    final l = _link;
    _link = null;
    if (l == null) return;
    try {
      // v52: tope de 3 s — un disconnect mudo del transporte (plugin
      // colgado, radio a medias) ya no congela el leave() y con él toda
      // la UI de la sala.
      await l.disconnect().timeout(const Duration(seconds: 3));
    } catch (_) {
      // Timeout o excepción: el enlace muerto se abandona — el estado
      // honesto ya lo pinta el leave().
    }
  }

  /// v52: arma el guardián del connecting — [deadline] es el plazo máximo
  /// razonable del flujo (dial del modo + margen). Si vence y TODAVÍA se
  /// está conectando, corta con leave() y un error honesto.
  @visibleForTesting
  Duration debugConnectGuardMargin = const Duration(seconds: 30);

  void _armConnectGuard() {
    _connectGuard?.cancel();
    final deadline = _dialTimeout() + debugConnectGuardMargin;
    _connectGuard = Timer(deadline, () {
      if (_disposed || _status != RoomStatus.connecting) return;
      _lastError =
          'La conexión tardó demasiado y se canceló. Revisa que ambos '
          'teléfonos usen el mismo modo y estén cerca.';
      unawaited(leave());
    });
  }

  void _disarmConnectGuard() {
    _connectGuard?.cancel();
    _connectGuard = null;
  }

  /// Engancha el diff del store (al entrar en sala).
  void attachStoreListener() {
    _store.removeListener(_onStoreChanged);
    _store.addListener(_onStoreChanged);
    _snapshot = _sanitizedCart();
  }

  @override
  void dispose() {
    _disposed = true; // v40 (COD-18): nada notifica tras la muerte
    _connectGuard?.cancel(); // v52
    _connectGuard = null;
    _pingTimer?.cancel();
    _sweepTimer?.cancel();
    _pulseTimer?.cancel();
    _watchTimer?.cancel();
    _scanTimer?.cancel();
    _btRescanTimer?.cancel();
    _typingClearTimer?.cancel();
    _store.removeListener(_onStoreChanged);
    unawaited(stopScan());
    _sub?.cancel();
    _statusSub?.cancel();
    _link?.disconnect();
    super.dispose();
  }
}
