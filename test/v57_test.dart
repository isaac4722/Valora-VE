/// ─── Tests v57 · Goldfish diario ───────────────────────────────────────────
/// Cubre la ronda v57: borde del respaldo de fotos sin path traversal
/// (GF-A1), importBackup con UNA sola verdad (GF-A2), lectura de overrides
/// de módulo con id muerto cae a la fuente global (GF-A3), SSE tolerante a
/// CRLF (GF-A7), par igual del respaldo reparado al revés (GF-A8) y
/// addRecord con un solo notify/persist (GF-A11).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/backup.dart';
import 'package:valorave/data/sse_stream.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/services/ticket_files_vm.dart';

/// Adaptador dio falso que sirve UNA respuesta SSE CRLF partida en chunks.
class _CrlfAdapter implements HttpClientAdapter {
  final List<Uint8List> chunks;
  _CrlfAdapter(this.chunks);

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v57 · GF-A1 borde del respaldo de fotos (path traversal)', () {
    test('kTicketRefPattern acepta SOLO el patrón que saveTicketFile produce', () {
      expect(
        kTicketRefPattern.hasMatch('tickets/t-1700000000000-0.jpg'),
        isTrue,
      );
      expect(kTicketRefPattern.hasMatch('tickets/t-1-42.jpg'), isTrue);
      // Fuera de tickets/ (la caja de datos vive al lado):
      expect(kTicketRefPattern.hasMatch('tickets/../valorave.data.hive'), isFalse);
      // Subcarpetas y traversal encubierto:
      expect(kTicketRefPattern.hasMatch('tickets/sub/x.jpg'), isFalse);
      expect(kTicketRefPattern.hasMatch('tickets/t.jpg/../../y.jpg'), isFalse);
      // Extensiones raras y vacío:
      expect(kTicketRefPattern.hasMatch('tickets/x.txt'), isFalse);
      expect(kTicketRefPattern.hasMatch(''), isFalse);
      // Data URL legacy: no es ref de archivo (isTicketPath ya lo excluye).
      expect(kTicketRefPattern.hasMatch('data:image/jpeg;base64,AAAA'), isFalse);
    });
  });

  group('v57 · GF-A2 importBackup con UNA sola verdad', () {
    test('merge devuelve el AppData fusionado con los pares manuales locales', () {
      final local = AppData(
        version: kDataVersion,
        manualPairRates: const {'USD/COP': 4200.0},
      );
      final raw = jsonEncode({
        'version': kDataVersion,
        'data': {'products': []},
      });
      final r = importBackup(local, raw, merge: true);
      expect(r.ok, isTrue);
      expect(r.error, isNull);
      expect(r.data, isNotNull);
      expect(r.data!.manualPairRates['USD/COP'], 4200.0);
      expect(r.counts, isNotNull);
    });

    test('replace devuelve el AppData construido (familia COD-1 por construcción)', () {
      final local = AppData(version: kDataVersion);
      final raw = jsonEncode({
        'version': kDataVersion,
        'data': {
          'products': [],
          'manualPairRates': {'USD/BRL': 5.5},
          'customRates': [],
          'accounts': [],
        },
      });
      final r = importBackup(local, raw, merge: false);
      expect(r.ok, isTrue);
      expect(r.data, isNotNull);
      // El replace restaura los pares manuales del respaldo SIN copia manual:
      expect(r.data!.manualPairRates['USD/BRL'], 5.5);
      expect(r.counts, isNotNull);
    });

    test('los errores también tipan data: null', () {
      final local = AppData(version: kDataVersion);
      expect(importBackup(local, 'no-json', merge: false).data, isNull);
      expect(
        importBackup(local, '{"data":{}}', merge: false).data,
        isNull,
      );
    });
  });

  group('v57 · GF-A3 override de módulo con id muerto cae a la global', () {
    late Directory tmp;
    late AppStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('valorave_v57');
      store = AppStore();
      await store.hydrate(testDir: tmp.path);
    });

    tearDown(() async {
      await Hive.close();
      await tmp.delete(recursive: true);
    });

    test("un respaldo viejo con 'ves-parallel' ya no clava Dólar BCV", () {
      // La vía REAL de entrada de un id muerto: settings viaja intacta por
      // el replace del respaldo (el setter jamás guardaría este id). El
      // respaldo traería la fuente GLOBAL del usuario (Promedio).
      final raw = jsonEncode({
        'version': kDataVersion,
        'data': {
          'products': [],
          'rateSource': {'VES': 'ves-avg'},
          'settings': {
            'rateSourcesByModule': {'calculator:VES': 'ves-parallel'},
          },
        },
      });
      final r = importBackup(store.data, raw, merge: false);
      expect(r.ok, isTrue);
      store.replaceAll(r.data!);

      // El módulo cae a la fuente GLOBAL (ves-avg), no al default BCV:
      expect(
        store.contextOf(module: RateModule.calculator).sel(Currency.ves),
        'ves-avg',
      );
      // ...y el módulo sin override hereda la global igual:
      expect(
        store.contextOf(module: RateModule.converter).sel(Currency.ves),
        'ves-avg',
      );
    });

    test('un override VÁLIDO de módulo se aplica igual que siempre', () {
      final raw = jsonEncode({
        'version': kDataVersion,
        'data': {
          'products': [],
          'rateSource': {'VES': 'ves-avg'},
          'settings': {
            'rateSourcesByModule': {'converter:VES': 'ves-manual'},
          },
        },
      });
      final r = importBackup(store.data, raw, merge: false);
      store.replaceAll(r.data!);
      expect(
        store.contextOf(module: RateModule.converter).sel(Currency.ves),
        'ves-manual',
      );
    });
  });

  group('v57 · GF-A7 SSE tolerante a CRLF', () {
    Future<List<SseEvent>> recoger(List<Uint8List> chunks) async {
      final dio = Dio();
      dio.httpClientAdapter = _CrlfAdapter(chunks);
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
      final c1 = Uint8List.fromList(utf8.encode('event: rates\r\ndata: {"b":2}\r'));
      final c2 = Uint8List.fromList(utf8.encode('\n\r\n'));
      final events = await recoger([c1, c2]);
      expect(events, hasLength(1));
      expect(events.single.json, {'b': 2});
    });
  });

  group('v57 · GF-A8 par igual del respaldo reparado', () {
    test('ConverterState.fromJson repara USD→USD al revés', () {
      final cs = ConverterState.fromJson({'from': 'USD', 'to': 'USD'});
      expect(cs.from, 'USD');
      expect(cs.to, 'VES');
      // No-USD igual: cae al complemento.
      final cop = ConverterState.fromJson({'from': 'cop', 'to': 'COP'});
      expect(cop.from, 'COP');
      expect(cop.to, 'USD');
      // Par legítimo pasa sin cambios.
      final ok = ConverterState.fromJson({'from': 'usd', 'to': 'brl'});
      expect(ok.from, 'USD');
      expect(ok.to, 'BRL');
    });
  });

  group('v57 · GF-A11 addRecord con UNA notificación', () {
    late Directory tmp;
    late AppStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('valorave_v57');
      store = AppStore();
      await store.hydrate(testDir: tmp.path);
    });

    tearDown(() async {
      await Hive.close();
      await tmp.delete(recursive: true);
    });

    test('alta con tienda nueva notifica 1 vez y agrega la tienda', () {
      final p = store.addProduct(
        Product(
          id: '',
          name: 'Café',
          category: ProductCategory.alimentos,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
        null,
      );

      int n = 0;
      store.addListener(() => n++);
      store.addRecord(
        p.id,
        PriceRecord(
          id: '',
          price: 5.0,
          originalPrice: 200,
          currency: 'VES',
          quantity: 1,
          store: 'Bodega Nueva',
          rate: 40,
          sourceId: 'ves-bcv',
          date: DateTime(2026),
        ),
      );

      expect(n, 1, reason: 'un solo notify: sin estado intermedio sin récord');
      expect(store.data.stores, contains('Bodega Nueva'));
      expect(store.data.products.first.records, hasLength(1));
      expect(store.data.products.first.records.first.store, 'Bodega Nueva');
    });

    test('la misma tienda no se duplica (criterio addStore case-insensitive)', () {
      final p = store.addProduct(
        Product(
          id: '',
          name: 'X',
          category: ProductCategory.otros,
          presentation: Presentation.unit,
          size: 1,
          createdAt: DateTime(2026),
          records: const [],
        ),
        null,
      );
      PriceRecord rec(String tienda) => PriceRecord(
        id: '',
        price: 6.0,
        originalPrice: 240,
        currency: 'VES',
        quantity: 1,
        store: tienda,
        rate: 40,
        sourceId: 'ves-bcv',
        date: DateTime(2026),
      );
      store.addRecord(p.id, rec('Bodega'));
      store.addRecord(p.id, rec('bodega'));
      expect(
        store.data.stores.where((s) => s.toLowerCase() == 'bodega'),
        hasLength(1),
      );
    });
  });
}
