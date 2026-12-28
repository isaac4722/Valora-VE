/// Tests del ciclo offline REAL (v17.8 · connectivity_plus + RatesPoller).
/// La señal del dueño: «client-side + offline es una de las principales
/// funciones y constantemente no se logra». Aquí se prueba el contrato:
/// · Sin red: ni loading falso ni consulta ni martilleo de reintentos.
/// · Vuelve la red: refresco automático (si el usuario lo permite).
/// · Arranque SIN red: el flag nace verdadero (no espera una transición).
/// · Degradación honesta: sin canal de plataforma queda «online».
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/connectivity.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/providers/app_state.dart' show RatesPoller;
import 'package:dio/dio.dart';
import 'package:valorave/data/sse_stream.dart';

/// Plataforma falsa: estado controlable + stream manual.
class _FakeConnPlatform extends ConnectivityPlatform {
  final StreamController<List<ConnectivityResult>> _changes =
      StreamController<List<ConnectivityResult>>.broadcast();
  List<ConnectivityResult> state = const [ConnectivityResult.wifi];

  void emit() => _changes.add(state);

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => state;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _changes.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('servicio tolerante: sin canal de plataforma queda «online»', () async {
    // Sin fake: el canal real no existe en el host de pruebas → catch → true.
    final svc = ConnectivityService();
    await svc.init();
    expect(svc.isOnline, isTrue);
    expect(svc.recheck(), completion(isTrue));
    svc.dispose();
  });

  testWidgets('arranque SIN red: el flag nace verdadero y NO se consulta', (
    tester,
  ) async {
    final fake = _FakeConnPlatform()..state = const [ConnectivityResult.none];
    ConnectivityPlatform.instance = fake;
    final svc = ConnectivityService();
    await svc.init();
    expect(svc.isOnline, isFalse);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore.withData(const AppData());
    final poller = RatesPoller(
      store,
      NotificationsService(),
      AlertEngine(prefs),
      connectivity: svc,
    );
    expect(poller.offlineNet, isTrue, reason: 'nace sin red, sin transición');

    var notifications = 0;
    poller.addListener(() => notifications++);
    await poller.refreshNow();
    await tester.pump(const Duration(milliseconds: 100));
    // Ni loading fingido ni consulta: CERO ruido de notificaciones.
    expect(notifications, 0);
    expect(poller.loading, isFalse);
    expect(poller.networkBlocked, isFalse, reason: 'nunca intentó consultar');
    poller.dispose();
    svc.dispose();
    await fake._changes.close();
  });

  testWidgets('vuelve la red: refresco automático y estado honesto', (
    tester,
  ) async {
    final fake = _FakeConnPlatform()..state = const [ConnectivityResult.none];
    ConnectivityPlatform.instance = fake;
    final svc = ConnectivityService();
    await svc.init();

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore.withData(const AppData());
    final poller = RatesPoller(
      store,
      NotificationsService(),
      AlertEngine(prefs),
      connectivity: svc,
    );
    addTearDown(svc.dispose);
    addTearDown(fake._changes.close);

    // La red vuelve (wifi).
    fake.state = const [ConnectivityResult.wifi];
    fake.emit();
    await tester.pump(const Duration(milliseconds: 50));
    expect(poller.offlineNet, isFalse);

    // El refresco automático corrió: en el host de pruebas todas las
    // fuentes fallan y se ingiere un tablero VACÍO (fallo por fuente, no
    // de red). v61: la evidencia del intento es la ÚLTIMA INGESTA del ciclo
    // (lastIngestAt) — el reloj de frescura (lastBoardOk) solo avanza con
    // fuentes vivas (hallazgo A4: el tablero 100 % respaldo ya no refresca
    // el «vivo» y el banner de salud vuelve a ser alcanzable).
    await tester.pump(const Duration(milliseconds: 700));
    expect(
      poller.lastIngestAt,
      isNotNull,
      reason: 'consultó al volver la red (ciclo completo)',
    );
    expect(
      poller.lastBoardOk,
      isNull,
      reason: 'sin fuentes vivas el reloj de frescura no avanza (A4)',
    );
    expect(poller.loading, isFalse);
    expect(poller.offlineNet, isFalse);
    // El latido auto quedó programado (startAuto): se cancela ANTES del
    // fin del cuerpo — el invariant !timersPending corre antes de los
    // tearDown.
    poller.dispose();
  });

  testWidgets(
    'modo offline ELEGIDO sigue mandando: la red que vuelve no consulta',
    (tester) async {
      final fake = _FakeConnPlatform()..state = const [ConnectivityResult.none];
      ConnectivityPlatform.instance = fake;
      final svc = ConnectivityService();
      await svc.init();

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = AppStore.withData(const AppData());
      store.setOfflineMode(true); // decisión del dueño: NADA de consultas
      final poller = RatesPoller(
        store,
        NotificationsService(),
        AlertEngine(prefs),
        connectivity: svc,
      );
      addTearDown(svc.dispose);
      addTearDown(fake._changes.close);

      fake.state = const [ConnectivityResult.wifi];
      fake.emit();
      await tester.pump(const Duration(milliseconds: 700));
      // Volvió la red pero el modo offline manda: ni consulta (reloj de
      // frescura intacto) ni loading. Dispose en el cuerpo: cero timers.
      expect(
        poller.lastBoardOk,
        isNull,
        reason: 'modo offline manda sobre la red',
      );
      expect(poller.loading, isFalse);
      poller.dispose();
    },
  );

  // ── Migrado de v47_test.dart (ronda v47 · Fase 4) ──
  group('Modo offline manda sobre el SSE (v47 COD-3)', () {
    testWidgets(
      'el flip del toggle con stream configurado re-sincroniza sin crash',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = AppStore.withData(const AppData());
        store.setSseUrl('http://127.0.0.1:9/api'); // cae: sin servidor
        final poller = RatesPoller(
          store,
          NotificationsService(),
          AlertEngine(prefs),
        );
        await tester.pump(const Duration(milliseconds: 60));

        // EL FLIP (COD-3): el toggle corta el stream — «la app NO consulta
        // ninguna API» vale también con el SSE configurado, y el estado es
        // honesto (sin ingesta por detrás). Sin crash ni timer huérfano.
        store.setOfflineMode(true);
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          poller.sseConnected,
          isFalse,
          reason: 'offline manda: el stream no ingiere por detrás',
        );

        // Al desactivar, el stream vuelve SIN esperar un resume/flap.
        store.setOfflineMode(false);
        await tester.pump(const Duration(milliseconds: 60));
        expect(poller.sseConnected, isFalse, reason: 'sin servidor: honesto');

        poller.dispose(); // cancela retry timers ANTES del fin del cuerpo
      },
    );
  });

  // ── Migrado de v57_test.dart (ronda v57 · Fase 4) ──
  group('v57 · GF-A7 SSE tolerante a CRLF', () {
    Future<List<SseEvent>> recoger(List<Uint8List> chunks) async {
      final dio = Dio();
      dio.httpClientAdapter = _CrlfAdapterV57(chunks);
      final client = SseClient(dio);
      final events = <SseEvent>[];
      final sub = client.connect('http://localhost/stream').listen(events.add);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await sub.cancel();
      client.close();
      return events;
    }

    test('un servidor CRLF emite eventos (antes quedaba mudo)', () async {
      final body = utf8.encode('event: rates\r\ndata: {"a":1}\r\n\r\n');
      final events = await recoger([Uint8List.fromList(body)]);
      expect(events, hasLength(1));
      expect(events.single.event, 'rates');
      expect(events.single.json, {'a': 1});
    });

    test('\\r\\n partido ENTRE chunks también normaliza', () async {
      // La arista más filosa: chunk1 termina EN el '\\r' y chunk2 abre con
      // el '\\n' — el '\\r' suelto sobrevive al primer normalize y el
      // segundo lo casa con su '\\n'.
      final c1 = Uint8List.fromList(
        utf8.encode('event: rates\r\ndata: {"b":2}\r'),
      );
      final c2 = Uint8List.fromList(utf8.encode('\n\r\n'));
      final events = await recoger([c1, c2]);
      expect(events, hasLength(1));
      expect(events.single.json, {'b': 2});
    });
  });
}

// ── Helpers de la ronda v57 (migrados de v57_test.dart) ──
class _CrlfAdapterV57 implements HttpClientAdapter {
  final List<Uint8List> chunks;
  _CrlfAdapterV57(this.chunks);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody(
      Stream.fromIterable(chunks),
      200,
      headers: {
        'content-type': ['text/event-stream'],
      },
    );
  }
}
