/// Tests de la ronda v49 (Goldfish diario):
/// · GF-A1 (P1): el hub BT comparte UNA instancia del stream de eventos del
///   plugin — los listeners temporales de connectToHost (bond/connect) ya
///   no dejan el sink nativo a null: el invitado recibe el welcome y los
///   datos del anfitrión DESPUÉS de conectar (antes quedaba sordo y caía a
///   «El anfitrión no respondió»).
/// · GF-A2 (P3): emit() itera una COPIA de los pares — un peerClosed en
///   plena difusión ya no lanza ConcurrentModificationError ni aborta el
///   broadcast: los pares restantes reciben el evento.
/// · GF-A3 (P3): el hub LAN DRENA todos los datagramas pendientes en un
///   solo evento de lectura — una ráfaga de anuncios ya no queda diferida.
/// · GF-A4 (P3): el respaldo semanal OMITE un store vacío (hydrate ciego) —
///   la retención ya no borra los respaldos buenos con uno vacío; con
///   datos, escribe el archivo como siempre.
/// · GF-A5 (P3): flushOutbox captura el enlace localmente — leave() en
///   pleno drenaje ya no lanza null-check en un futuro unawaited.
/// · B-1 (P2): VeSelect declara rol `button` — TalkBack anuncia la acción.
/// · B-2 (P3): el peso de la galería de Tickets usa coma decimal es-VE.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/tickets/tickets_screen.dart'
    show pesoGaleriaFmt;
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart'
    show RoomEvent, RoomLink, RoomStatus;
import 'package:valorave/services/bt_hub.dart';
import 'package:valorave/services/lan_hub_vm.dart';
import 'package:valorave/services/ve_log.dart';
import 'package:valorave/services/workmanager_service_vm.dart' show autoBackup;
import 'package:valorave/widgets/ve/controls.dart'
    show VeSelect, VeSelectOption;

// ── Enlace falso para el controlador de sala (seam RoomLink) ─────────────────

class GatedLink implements RoomLink {
  GatedLink(this.modeId);

  @override
  final String modeId;

  final sent = <({String to, String type, Map<String, dynamic> payload})>[];
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  /// v49 GF-A5: el test ARMA el gate para retener los send en vuelo.
  bool armed = false;
  final held = <Completer<void>>[];

  void releaseAll() {
    for (final g in held) {
      if (!g.isCompleted) g.complete();
    }
  }

  @override
  RoomStatus status = RoomStatus.disconnected;

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  void setStatus(RoomStatus s) {
    status = s;
    _statuses.add(s);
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
    setStatus(RoomStatus.connected);
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {
    if (armed) {
      final g = Completer<void>();
      held.add(g);
      await g.future;
    }
    sent.add((to: '*', type: type, payload: payload));
  }

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {
    await send(type, payload);
  }

  @override
  Future<void> disconnect() async {
    setStatus(RoomStatus.disconnected);
  }
}

AppStore storeV49() => AppStore.withData(const AppData());

// ── Mocks del plugin BT nativo (canal + eventos entrantes) ───────────────────

const MethodChannel mcBtV49 = MethodChannel('valorave/bt_spp');
const EventChannel evBtV49 = EventChannel('valorave/bt_spp/events');
final List<String> writesV49 = <String>[];

void mockBtPluginV49() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(mcBtV49, (call) async {
    switch (call.method) {
      case 'state':
        return 'on';
      case 'hasPermissions':
        return true;
      case 'isBonded':
        return true;
      case 'connect':
      case 'serverStart':
        return true;
      case 'write':
        final id = '${(call.arguments as Map)['id']}';
        writesV49.add(id);
        // v49 GF-A2: durante el await del envío a bt0, un par cae —
        // la mutación ocurre con el iterador suspendido (ventana real).
        if (id == 'bt0') {
          btEventV49({'kind': 'peerClosed', 'id': 'bt0'});
        }
        return true;
    }
    return null;
  });
}

void btEventV49(Map<String, dynamic> payload) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
    evBtV49.name,
    const StandardMethodCodec().encodeSuccessEnvelope(payload),
    (ByteData? _) {},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(mockBtPluginV49);

  // ─── GF-A1 · P1 · el invitado BT ya no queda sordo tras conectar ──────────

  group('v49 GF-A1 · hub BT con UNA instancia del stream nativo', () {
    test('el invitado recibe el welcome del anfitrión DESPUÉS de conectar',
        () async {
      final hub = BtHubImpl();
      final events = <RoomEvent>[];
      final sub = hub.events.listen(events.add);

      // Conecta como invitado: el listener persistente (_listen) y los dos
      // temporales (bond/connect) ahora comparten la MISMA instancia; al
      // cancelarse los temporales el canal nativo sigue vivo.
      final joining = hub.connectToHost(
        address: 'AA:BB:CC:DD:EE:FF',
        roomId: 'ROOMA1',
        roomCode: 'ABC23456',
        myName: 'Ana',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      btEventV49({'kind': 'connected'});
      final err = await joining;
      expect(err, isNull, reason: 'conectó limpio con los mocks');

      // El anfitrión responde el welcome: si el sink nativo muriera con los
      // listeners temporales cancelados, este evento NO llega (bug GF-A1).
      final welcome = jsonEncode({
        'type': 'welcome',
        'you': 'g1',
        'yourRole': 'editor',
        'members': <dynamic>[],
        'items': const <dynamic>[],
      });
      btEventV49({
        'kind': 'data',
        'id': 'host',
        'data': Uint8List.fromList(utf8.encode('$welcome\n')),
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        events.where((e) => e.type == 'welcome'),
        hasLength(1),
        reason: 'el invitado escucha tras conectar (GF-A1)',
      );
      await sub.cancel();
    });

    test('la instancia del stream es UNA para todos los listeners', () {
      final hub = BtHubImpl();
      // puerta de test: _listen(), _waitFor y el listener de connect
      // comparten esta MISMA instancia (late final) — el fan-out es local.
      expect(hub.nativeEventsForTest, same(hub.nativeEventsForTest));
    });
  });

  // ─── GF-A2 · P3 · emit itera copia: peerClosed en plena difusión ──────────

  group('v49 GF-A2 · emit difunde aunque un par caiga a mitad', () {
    test('BT: los pares restantes reciben el evento, sin excepción', () async {
      final hub = BtHubImpl();
      await hub.connect(
        roomId: 'ROOMA2',
        roomCode: 'ABC23457',
        myName: 'Isa',
      );
      btEventV49({'kind': 'accepted', 'id': 'bt0'});
      btEventV49({'kind': 'accepted', 'id': 'bt1'});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // El write a bt0 dispara peerClosed(bt0) DESDE el mock (la mutación
      // ocurre mientras emit está suspendido en el await del primer envío).
      // Sin la copia (GF-A2), el moveNext del Set vivo lanzaba
      // ConcurrentModificationError y abortaba el broadcast: bt1 sin dato.
      final res = await hub.emit('item_update', {'id': 'i1'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(res?['ok'], isTrue);
      expect(writesV49, ['bt0', 'bt1'], reason: 'bt1 recibió pese a la caída');
    });
  });

  // ─── GF-A3 · P3 · el hub LAN drena TODOS los datagramas pendientes ────────

  group('v49 GF-A3 · drenado UDP del hub LAN', () {
    test('una ráfaga de 3 anuncios se procesa en UN evento de lectura',
        () async {
      final hub = LanHubImpl();
      final got = <Map<String, dynamic>>[];
      final sub = hub.roomAds.listen(got.add);
      // Escaneo activo (invitado, sin sala): los anuncios entran a roomAds.
      final scanning = await hub.startScan();
      expect(scanning, isTrue);
      final rx = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final tx = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final ad = jsonEncode({
        'r': 'ROOMDRAIN',
        'port': LanHubImpl.kTcpPort,
        'name': 'Compra',
        'host': 'Isa',
        'pub': 1,
      });
      for (var i = 0; i < 3; i++) {
        tx.send(
          utf8.encode('${LanHubImpl.kAdPrefix}$ad'),
          InternetAddress.loopbackIPv4,
          rx.port,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      // UN solo evento de lectura — el drenado procesa los 3 pendientes.
      hub.pumpUdpForTest(rx);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        got.where((a) => a['r'] == 'ROOMDRAIN'),
        hasLength(3),
        reason: 'sin el drenado, un pump dejaba 2 de 3 diferidos',
      );
      await sub.cancel();
      await hub.stopScan();
      rx.close();
      tx.close();
    });
  });

  // ─── GF-A4 · P3 · el respaldo semanal no guarda un store vacío ────────────

  group('v49 GF-A4 · respaldo semanal honesto', () {
    test('store VACÍO (hydrate ciego) → NO escribe y deja rastro', () async {
      VeLog.install();
      await autoBackup(AppStore()); // sin hydrate: AppData vacío
      expect(
        VeLog.exportText(),
        contains('respaldo omitido'),
        reason: 'el dueño debe SABER que el respaldo se omitió',
      );
    });

    test('store con datos SÍ escribe el respaldo (el guard no sobre-actúa)',
        () async {
      VeLog.install();
      final dir = await Directory.systemTemp.createTemp('valora_v49_backup');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => dir.path,
      );
      final store = AppStore.withData(const AppData(customRates: [
        CustomRate(id: 'c1', name: 'Tasa propia', bsPerUsd: 100),
      ]));
      await autoBackup(store);
      final file = File(
        '${dir.path}/backups/backup-valorave-'
        '${DateTime.now().toIso8601String().substring(0, 10)}.json',
      );
      expect(file.existsSync(), isTrue, reason: 'con datos, respaldo normal');
      final doc = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final data = doc['data'] as Map<String, dynamic>;
      expect((data['customRates'] as List).length, 1);
      await dir.delete(recursive: true);
    });
  });

  // ─── GF-A7 · P2 · exportText muestra el mensaje real (talker 5.x) ─────────

  group('v49 GF-A7 · VeLog.exportText legible', () {
    test('el texto exportado contiene el MENSAJE, no «Instance of TalkerLog»',
        () {
      VeLog.install();
      VeLog.w('v49:test', 'mensaje de prueba GF-A7');
      final txt = VeLog.exportText();
      expect(
        txt,
        contains('mensaje de prueba GF-A7'),
        reason: 'talker 5.x no sobreescribe toString(); el texto real vive '
            'en generateTextMessage() — el visor de Diagnóstico y la '
            'exportación mostraban «Instance of TalkerLog»',
      );
    });
  });

  // ─── GF-A5 · P3 · flushOutbox sobrevive a leave() concurrente ─────────────

  group('v49 GF-A5 · drenaje del outbox con enlace nulo', () {
    test('leave() en pleno drenaje NO lanza null-check en futuro unawaited',
        () async {
      final s = storeV49();
      final link = GatedLink('wifi');
      final c = RoomController(s, linkFactory: (_) => link);
      await c.create(name: 'Isa', roomName: 'Compra');

      // Cola sellada precargada (como la dejaría un kill sin leave):
      s.outbox
        ..clear()
        ..add({
          'type': 'item_add',
          'roomId': c.roomId,
          'queuedAt': DateTime.now().toIso8601String(),
          'payload': <String, dynamic>{'item': <String, dynamic>{}},
        })
        ..add({
          'type': 'item_add',
          'roomId': c.roomId,
          'queuedAt': DateTime.now().toIso8601String(),
          'payload': <String, dynamic>{'item': <String, dynamic>{}},
        });

      // Drenaje arranca; el primer send queda RETENIDO en el gate.
      link.armed = true;
      final flushing = c.flushOutbox();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(link.held, hasLength(1), reason: 'el envío m1 está en vuelo');

      // leave() durante el drenaje: _link = null y cola limpia.
      await c.leave(handoff: false);
      expect(s.outbox, isEmpty, reason: 'leave limpia la cola (COD-6 v40)');

      // El drenaje sigue: m1 sale (ya estaba en vuelo), m2 corta SIN lanzar.
      link.releaseAll();
      await expectLater(flushing, completes);
      expect(
        link.sent.where((m) => m.type == 'item_add'),
        hasLength(1),
        reason: 'm1 salió; m2 cortó limpio (antes: _link! lanzaba)',
      );
    });
  });

  // ─── B-1 · P2 · VeSelect con rol button ───────────────────────────────────

  group('v49 B-1 · VeSelect declara rol button', () {
    testWidgets('el trigger del selector es un botón para TalkBack',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VeSelect<String>(
              value: 'Bancolombia',
              semantic: 'Banco',
              options: const [
                VeSelectOption(value: 'Bancolombia', label: 'Bancolombia'),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = tester.getSemantics(
        find.byWidgetPredicate((w) => w is VeSelect<String>),
      );
      expect(
        node.flagsCollection.isButton,
        isTrue,
        reason: 'el trigger abre/cierra el menú (familia B-1/B-2/B-3 v47-v48)',
      );
      handle.dispose();
    });
  });

  // ─── B-2 · P3 · coma decimal es-VE en el peso de la galería ───────────────

  group('v49 B-2 · peso de la galería con coma es-VE', () {
    test('«0,5 MB» y «≤0,1», nunca punto decimal', () {
      expect(pesoGaleriaFmt(0.5), '0,5');
      expect(pesoGaleriaFmt(0.05), '≤0,1');
      expect(pesoGaleriaFmt(12.34), '12,3');
      expect(pesoGaleriaFmt(104.5), '104,5');
    });
  });
}
