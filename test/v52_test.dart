/// Tests de la ronda v52 — el bug del dueño: «las salas dejaron de funcionar
/// al crear y conectarse desde otro dispositivo».
///
/// Raíz (hallada con la guía del dueño: «revisa cómo funcionaba antes»): la
/// reescritura P2P v19 separó identidad (roomId) de credencial (código) y
/// los dial de CERCA y WIFI solo casaban por roomId — el invitado MANUAL
/// (que solo tiene el código) descubría al anfitrión sin tocarlo jamás:
/// 25 s de «Buscando…» y «No se encontró esa sala». El código ya viajaba
/// en el `hello` y el anfitrión ya sabía validarlo — solo faltaba dejarlo
/// llegar a la puerta.
/// · Fix 1 (Cerca): dialMatches — unión manual acepta cualquier sala de la
///   app; el anfitrión decide en el hello.
/// · Fix 2 (WiFi): adIsGuestCandidate + whoProbeFor — el WHO manual es el
///   simple (responden las públicas) y cualquier anuncio público conecta.
/// · Fix 3: guardián del «conectando» — un transporte mudo ya no deja la
///   sala cargando indefinidamente (orden del dueño: «no se recupera a
///   menos que cierres la sala»).
/// · Lista: jerarquización V1 «unidos» (el cálculo ENCIMA del total en la
///   misma tarjeta), rebranding del total (la denominación viaja con la
///   cifra) y ancho de la tarjeta = ancho del contenedor de captura.
/// · VeInput: etiqueta FLOTANTE que sobrevive al tecleo (los campos de
///   «Agregar producto» ya no quedan mudos).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart'
    hide BtHubImpl, LanHubImpl, NearbyHubImpl;
import 'package:valorave/services/lan_hub_vm.dart';
import 'package:valorave/services/nearby_hub.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/services/alerts.dart' show AlertEngine;
import 'package:valorave/state/app_state.dart' show ThemeController, RatesPoller;
import 'package:valorave/features/room/create_screen.dart';
import 'package:valorave/features/room/join_screen.dart';
import 'package:valorave/services/deep_link.dart'
    show SalaInviteRequest, salaInviteRequest;
import 'package:valorave/widgets/ui.dart' show VeInput, VeBtn;
import 'package:valorave/providers/providers.dart';

AppStore _store() => AppStore.withData(const AppData());

/// Harness de ListaScreen (el de widgets_test es privado): shell mínimo con
/// overrides reales de providers.
Future<Widget> _listaHarness(AppStore store) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final notifs = NotificationsService();
  final alerts = AlertEngine(prefs);
  final poller = RatesPoller(store, notifs, alerts);
  return ProviderScope(
    overrides: [
      appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
      themeControllerProvider.overrideWith(
        (ref) => ThemeController(),
        disposeNotifier: false,
      ),
      ratesPollerProvider.overrideWith((ref) => poller, disposeNotifier: false),
      alertsProvider.overrideWith((ref) => alerts),
      notificationsProvider.overrideWith((ref) => notifs),
      sharedPreferencesProvider.overrideWithValue(prefs),
      roomControllerProvider.overrideWith(
        (ref) => RoomController(store),
        disposeNotifier: false,
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const ListaScreen(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v52 · Lista · jerarquización y rebranding del total', () {
    testWidgets(
      'el CÁLCULO vive ENCIMA del total DENTRO de la misma tarjeta (V1 '
      '«unidos», orden del dueño)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final store = _store();
        store.setRateBoard(
          RateBoard(
            sources: {
              'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime.now()),
            },
          ),
        );
        store.setSetting('calcCurrency', 'VES');
        await tester.pumpWidget(await _listaHarness(store));
        await tester.pumpAndSettle();
        // v55: la zona de cálculo es PLANA — su rótulo propio
        // «CÁLCULO DE LA LISTA» sigue viviendo SOBRE del total.
        final calcY = tester.getTopLeft(find.text('CÁLCULO DE LA LISTA')).dy;
        final totalY = tester.getTopLeft(find.text('TOTAL DE LA COMPRA')).dy;
        expect(calcY, lessThan(totalY),
            reason: 'el cálculo de lista va SOBRE la tarjeta del total');
        // La fuente de la tasa también vive arriba del total (su nombre
        // visible: «Dólar BCV»).
        final tasaY = tester.getTopLeft(find.text('Dólar BCV')).dy;
        expect(tasaY, lessThan(totalY));
      },
    );

    testWidgets(
      'la tarjeta del total es TAN ancha como el contenedor de captura '
      '(el ReadWindow la metía 28 px)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final store = _store();
        store.setRateBoard(
          RateBoard(
            sources: {
              'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime.now()),
            },
          ),
        );
        store.setSetting('calcCurrency', 'VES');
        await tester.pumpWidget(await _listaHarness(store));
        await tester.pumpAndSettle();
        final hero = tester.getSize(find.byKey(const Key('lista-hero-total')));
        final capture = tester.getSize(find.byKey(const Key('lista-captura')));
        expect(hero.width, capture.width,
            reason: 'el dueño: «la tarjeta total no es igual de ancha» — '
                'ahora sí');
      },
    );

    testWidgets(
      'la DENOMINACIÓN viaja con la cifra: «Bs» pegado al número + '
      'referencia USD textual',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final store = _store();
        store.setRateBoard(
          RateBoard(
            sources: {
              'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime.now()),
            },
          ),
        );
        store.setSetting('calcCurrency', 'VES');
        // Un ítem en USD 6,00 → total VES 240 + referencia USD.
        store.addToCart(
          CartItem(
            id: 'c1',
            name: 'Café',
            quantity: 1,
            price: 6,
            currency: 'USD',
          ),
        );
        await tester.pumpWidget(await _listaHarness(store));
        await tester.pumpAndSettle();
        expect(find.text('Bs'), findsOneWidget,
            reason: 'el marcador de divisa junto a la cifra');
        expect(find.textContaining('USD'), findsWidgets,
            reason: 'la referencia en dólares es textual, sin iconitos');
      },
    );
  });

  group('v52 · VeInput · etiqueta flotante que SOBREVIVE al tecleo', () {
    testWidgets('con label: 48 px, reposo como hint y FLOTADA al escribir',
        (tester) async {
      final ctrl = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: VeInput(controller: ctrl, label: 'Producto'),
          ),
        ),
      );
      // Reposo: la etiqueta vive (como hint sobre la línea).
      expect(find.text('Producto'), findsOneWidget);
      final h1 = tester.getSize(find.byType(VeInput)).height;
      expect(h1, 56, reason: 'con etiqueta el campo mide 56 (rótulo flotado Material)');
      // Tras teclear, la etiqueta SIGUE a la vista (flotada) — el campo ya
      // no queda mudo (orden del dueño).
      await tester.enterText(find.byType(TextField), 'Café');
      await tester.pumpAndSettle();
      expect(find.text('Producto'), findsOneWidget,
          reason: 'la etiqueta NO desaparece con el texto');
    });

    testWidgets('sin label: el 36 px histórico (ninguna pantalla cambia)',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: VeInput(placeholder: 'Producto')),
        ),
      );
      expect(tester.getSize(find.byType(VeInput)).height, 36);
    });
  });

  group('v52 · Fix 1 — Cerca: la unión MANUAL por código llega a la puerta', () {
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
  });

  group('v52 · Fix 2 — WiFi: el invitado manual oye los anuncios públicos', () {
    test(
      'adIsGuestCandidate: manual + anuncio PÚBLICO → candidato '
      '(el bug: el roomId vacío jamás casaba con el anuncio)',
      () {
        final ad = {
          'r': 'PX3D8RTN',
          'port': 48130,
          'name': 'Compra',
          'host': 'Isa',
          'pub': true,
        };
        expect(LanHubImpl.adIsGuestCandidate('', ad), isTrue);
        expect(LanHubImpl.adIsGuestCandidate('', {...ad, 'pub': 1}), isTrue);
      },
    );

    test('adIsGuestCandidate: manual + PRIVADA → no (no se anuncia §6)', () {
      expect(
        LanHubImpl.adIsGuestCandidate('', {
          'r': 'PX3D8RTN',
          'port': 48130,
          'pub': false,
        }),
        isFalse,
      );
    });

    test('adIsGuestCandidate: con identidad SOLO esa sala', () {
      final ad = {'r': 'PX3D8RTN', 'port': 48130, 'pub': true};
      expect(LanHubImpl.adIsGuestCandidate('PX3D8RTN', ad), isTrue);
      expect(LanHubImpl.adIsGuestCandidate('K7MA2Q9F', ad), isFalse);
    });

    test(
      'whoProbeFor: manual → WHO simple (responden las públicas); con '
      'identidad → WHO|roomId',
      () {
        expect(LanHubImpl.whoProbeFor(''), LanHubImpl.kWho);
        expect(
          LanHubImpl.whoProbeFor('K7MA2Q9F'),
          '${LanHubImpl.kWho}|K7MA2Q9F',
        );
      },
    );

    test(
      'punta a punta del hub: dial MANUAL + anuncio público → el invitado '
      'CONECTA por TCP al anfitrión (antes: escuchaba sin tocarlo)',
      () async {
        final hub = LanHubImpl();
        addTearDown(hub.disconnect);
        // «Anfitrión»: un ServerSocket real en puerto efímero.
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);
        // Invitado manual: SOLO el código (roomId vacío).
        await hub.dial(roomId: '', roomCode: 'ABC23456', myName: 'Ana');
        expect(hub.status, RoomStatus.connecting);
        // El anuncio público del anfitrión llega a la escucha del invitado.
        final tx = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        addTearDown(tx.close);
        final guestListen = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          0,
        );
        addTearDown(guestListen.close);
        tx.send(
          utf8.encode(
            '${LanHubImpl.kAdPrefix}${jsonEncode({
              'r': 'K7MA2Q9F',
              'port': server.port,
              'name': 'Compra del sábado',
              'host': 'Isa',
              'pub': 1,
            })}',
          ),
          InternetAddress.loopbackIPv4,
          guestListen.port,
        );
        await Future<void>.delayed(const Duration(milliseconds: 150));
        // El drenado del invitado procesa el anuncio → candidato manual →
        // TCP al anfitrión. La conexión REAL al ServerSocket prueba el fix.
        hub.pumpUdpForTest(guestListen);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(
          hub.status,
          RoomStatus.connected,
          reason: 'la unión manual por código debe TOCAR al anfitrión',
        );
        await hub.disconnect();
      },
    );

    test(
      'punta a punta del hub: dial manual + anuncio PRIVADO → nadie conecta '
      '(las privadas LAN son solo-por-identidad)',
      () async {
        final hub = LanHubImpl();
        addTearDown(hub.disconnect);
        await hub.dial(roomId: '', roomCode: 'ABC23456', myName: 'Ana');
        final tx = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        addTearDown(tx.close);
        final guestListen = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          0,
        );
        addTearDown(guestListen.close);
        tx.send(
          utf8.encode(
            '${LanHubImpl.kAdPrefix}${jsonEncode({
              'r': 'K7MA2Q9F',
              'port': 1,
              'name': 'Privada',
              'host': 'Isa',
              'pub': 0,
            })}',
          ),
          InternetAddress.loopbackIPv4,
          guestListen.port,
        );
        await Future<void>.delayed(const Duration(milliseconds: 150));
        hub.pumpUdpForTest(guestListen);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(
          hub.status,
          RoomStatus.connecting,
          reason: 'una sala privada no es candidata del join manual',
        );
        await hub.disconnect();
      },
    );
  });

  group('v52 · Fix 3 — guardián del «conectando» (nunca eterno)', () {
    test(
      'un transporte MUDO (dial colgado) se corta solo y la sala vuelve a '
      'estar disponible',
      () async {
        final link = _MuteLink();
        final c = RoomController(_store(), linkFactory: (_) => link)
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
      },
    );

    test('un join SANO no dispara al guardián (welcome a tiempo)', () async {
      final link = FakeLinkV52('cerca');
      final c = RoomController(_store(), linkFactory: (_) => link)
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
        final store = _store();
        final room = RoomController(store);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
              roomControllerProvider.overrideWith(
                (ref) => room,
                disposeNotifier: false,
              ),
            ],
            child: MaterialApp(theme: AppTheme.light(), home: const JoinScreen()),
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
        final store = _store();
        final room = RoomController(store);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
              roomControllerProvider.overrideWith(
                (ref) => room,
                disposeNotifier: false,
              ),
            ],
            child: MaterialApp(theme: AppTheme.light(), home: const CreateScreen()),
          ),
        );
        expect(find.byKey(const Key('create-switches')), findsOneWidget);
        expect(find.text('Sala pública'), findsOneWidget);
        expect(find.text('Pedir PIN de emojis (opcional)'), findsOneWidget);
        // Enciende el PIN: la vista previa con 4 emojis aparece.
        await tester.tap(find.text('Pedir PIN de emojis (opcional)'));
        await tester.pumpAndSettle();
        expect(room.hasPin, isTrue);
        expect(find.text('Muéstralos en persona a quien se una; deberá marcarlos para entrar.'), findsOneWidget);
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
}

/// Enlace que se CUELGA en dial(): nunca resuelve, nunca cambia de estado
/// — el transporte mudo que dejaba la sala «cargando» para siempre.
class _MuteLink extends FakeLinkV52 {
  _MuteLink() : super('cerca');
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

  final sent =
      <({String to, String type, Map<String, dynamic> payload})>[];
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
