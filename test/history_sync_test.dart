/// UNIDAD 2 (doble ritmo de sincronización histórica): syncLive rellena el
/// hueco reciente (lastLocalDay+1..hoy) de las fuentes con serie remota;
/// el backfill masivo (semanal por WorkManager + botón manual de Ajustes)
/// recorre hasta 365 días insertando SOLO claves que falten. Las fuentes
/// sin histórico remoto (Binance P2P, CoinGecko, CalculaYa…) se saltan y el
/// histórico NUNCA dispara notificaciones.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/history_api.dart' show clearHistoryCache, historyDio;
import 'package:valorave/data/history_sync.dart';
import 'package:valorave/data/rate_history.dart'
    show addMissingDays, lastLocalDay;
import 'package:valorave/data/store.dart';
import 'package:valorave/providers/app_state.dart' show RatesPoller;
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/services/workmanager_service_vm.dart'
    show historyBackfillTask;

void main() {
  // ─── Fake del transporte del histórico (patrón fase2 E5: historyDio) ─────
  // Cada test resuelve por URI y el fake registra TODO lo pedido.
  late _SeriesFake fake;
  late Directory tmp;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('valorave_sync');
    clearHistoryCache(); // sin caché de 10 min entre tests (seam U2)
    fake = _SeriesFake();
    final original = historyDio.httpClientAdapter;
    historyDio.httpClientAdapter = fake;
    addTearDown(() async {
      historyDio.httpClientAdapter = original;
      await Hive.close();
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });
  });

  /// Punto del libro: día → tasa.
  Map<String, double> diasDe(List<SnapshotPoint> ps, String id) => {
    for (final p in ps)
      if (p.sourceId == id) p.day: p.rate,
  };

  // Falso «hoy»: jueves 2026-12-31 (semana: 21..25 · 28..31 hábiles).
  final ahora = DateTime(2026, 12, 31, 10);

  /// Serie oficial VE (dólares) de días hábiles 2026-12-01..31.
  List<Map<String, Object>> serieDolares({double? viejo}) => [
    for (final d in [
      '2026-12-01', '2026-12-02', '2026-12-03', '2026-12-04', //
      '2026-12-07', '2026-12-08', '2026-12-09', '2026-12-10', '2026-12-11',
      '2026-12-14', '2026-12-15', '2026-12-16', '2026-12-17', '2026-12-18',
      '2026-12-21', '2026-12-22', '2026-12-23', '2026-12-24', '2026-12-25',
      '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31',
    ])
      {'fuente': 'oficial', 'fecha': d, 'promedio': 39.0 + d.hashCode % 7},
    if (viejo != null) {'fuente': 'oficial', 'fecha': '2025-06-15', 'promedio': viejo},
  ];

  group('UNIDAD 2 · lastLocalDay / addMissingDays / pruneSnapshots (puras)', () {
    test('lastLocalDay: máximo día de la fuente; null si no tiene puntos', () {
      final libro = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-01', rate: 39),
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39.5),
        const SnapshotPoint(sourceId: 'usdt-ves', day: '2026-12-30', rate: 44),
      ];
      expect(lastLocalDay(libro, 'ves-bcv'), '2026-12-23');
      expect(lastLocalDay(libro, 'usdt-ves'), '2026-12-30');
      expect(lastLocalDay(libro, 'cop-trm'), isNull);
    });

    test('addMissingDays: SOLO claves que faltan — nada se duplica ni pisa', () {
      final libro = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39.0),
      ];
      final entrantes = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39.9), // ya está
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-24', rate: 40.1), // falta
        const SnapshotPoint(sourceId: 'cop-trm', day: '2026-12-24', rate: 4200), // otra fuente
      ];
      final agregados = addMissingDays(libro, entrantes);
      expect(agregados.length, 2);
      expect(diasDe(libro, 'ves-bcv'), {'2026-12-23': 39.0, '2026-12-24': 40.1});
      expect(diasDe(libro, 'cop-trm'), {'2026-12-24': 4200.0});
      // La clave existente NO se pisó (39.0, no 39.9) y no se duplicó.
    });
  });

  group('UNIDAD 2 · syncLive: relleno del hueco reciente', () {
    test('libro atrás: consulta SOLO el hueco y añade solo días que falten', () async {
      fake.resolver = (uri) {
        if (uri.host == 've.dolarapi.com' && uri.path.contains('dolares')) {
          return serieDolares();
        }
        return null; // ningún otro endpoint debe consultarse en este ciclo
      };
      final libro = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39.0),
      ];
      final agregados = await fillRecentGaps(libro, now: ahora);
      // Hueco 12-24..12-31 (hábiles) + días previos que faltaban (12-21,
      // 12-22) — solo claves que falten, la existente (12-23) intacta.
      expect(agregados, {'ves-bcv': 8});
      expect(diasDe(libro, 'ves-bcv')['2026-12-23'], 39.0);
      expect(
        diasDe(libro, 'ves-bcv').keys,
        containsAll([
          '2026-12-21', '2026-12-22', '2026-12-24', '2026-12-25',
          '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31',
        ]),
      );
      // Sin punto fabricado del finde (regla del viernes/referenceRateDay).
      expect(diasDe(libro, 'ves-bcv').keys, isNot(contains('2026-12-26')));
      expect(diasDe(libro, 'ves-bcv').keys, isNot(contains('2026-12-27')));
      // Consultó UNA sola vez (el hueco de esa fuente), nada más.
      expect(fake.pedidos.map((u) => u.host).toSet(), {'ve.dolarapi.com'});
    });

    test('al día (hoy o ayer): NO consulta nada', () async {
      final alDia = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-31', rate: 39),
      ];
      expect(await fillRecentGaps(alDia, now: ahora), isEmpty);
      final ayer = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-30', rate: 39),
      ];
      expect(await fillRecentGaps(ayer, now: ahora), isEmpty);
      expect(fake.pedidos, isEmpty);
    });

    test('sin libro local: el ciclo rápido NO descarga histórico (es del masivo)', () async {
      final libro = [
        const SnapshotPoint(sourceId: 'usdt-ves', day: '2026-12-30', rate: 44),
      ];
      expect(await fillRecentGaps(libro, now: ahora), isEmpty);
      expect(fake.pedidos, isEmpty);
    });

    test('fuente caída no tumba el ciclo: devuelve vacío sin lanzar', () async {
      fake.resolver = (_) => null; // todos los hosts caídos
      final libro = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39),
      ];
      expect(await fillRecentGaps(libro, now: ahora), isEmpty);
    });
  });

  group('UNIDAD 2 · backfill masivo hasta 365 días', () {
    /// Fakes completos: las 7 fuentes con serie remota responden.
    void armarTodo() {
      fake.resolver = (uri) {
        if (uri.host == 've.dolarapi.com') {
          return uri.path.contains('euros')
              ? [
                  {'fuente': 'oficial', 'fecha': '2026-12-30', 'promedio': 46.1},
                  {'fuente': 'oficial', 'fecha': '2026-12-31', 'promedio': 46.2},
                ]
              : serieDolares(viejo: 35.0); // incluye un día >365d (2025-06-15)
        }
        if (uri.host == 'www.datos.gov.co') {
          return [
            {'valor': 4200, 'vigenciadesde': '2026-12-23T00:00:00'},
            {'valor': 4250, 'vigenciadesde': '2026-12-30T00:00:00'},
            {'valor': 4300, 'vigenciadesde': '2026-12-31T00:00:00'},
          ];
        }
        if (uri.host == 'api.frankfurter.dev') {
          return {
            'rates': {
              '2026-12-23': {'COP': 4200, 'BRL': 5.9, 'MXN': 20.1, 'EUR': 0.95},
              '2026-12-30': {'COP': 4250, 'BRL': 6.0, 'MXN': 20.2, 'EUR': 0.96},
              '2026-12-31': {'COP': 4300, 'BRL': 6.1, 'MXN': 20.3, 'EUR': 0.97},
            },
          };
        }
        return null;
      };
    }

    test('inserta SOLO claves que falten — sin duplicar ni sobreescribir', () async {
      armarTodo();
      final libro = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39.0),
        const SnapshotPoint(sourceId: 'cop-trm', day: '2026-12-23', rate: 4200),
      ];
      final agregados = await backfillHistory(libro, now: ahora);
      // 12-23 existía y NO se pisó ni contó; el resto de días hábiles entró.
      expect(diasDe(libro, 'ves-bcv')['2026-12-23'], 39.0);
      expect(diasDe(libro, 'cop-trm')['2026-12-23'], 4200.0);
      expect(diasDe(libro, 'ves-bcv').keys, contains('2026-12-31'));
      expect(diasDe(libro, 'eur-ves-oficial').keys, contains('2026-12-31'));
      expect(diasDe(libro, 'brl-br').keys, contains('2026-12-31'));
      // La ventana de 365 poda el punto de 2025-06-15 (day < hoy-365).
      expect(diasDe(libro, 'ves-bcv').keys, isNot(contains('2025-06-15')));
      // Un punto por clave (fuente, día) — cero duplicados.
      final claves = <String>{for (final p in libro) '${p.sourceId}|${p.day}'};
      expect(claves.length, libro.length);
      expect(agregados['ves-bcv'], isPositive);
    });

    test('salta las fuentes SIN histórico remoto (Binance P2P, CoinGecko, CalculaYa)', () async {
      armarTodo();
      final libro = [
        const SnapshotPoint(sourceId: 'usdt-ves', day: '2026-12-23', rate: 44),
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39),
      ];
      await backfillHistory(libro, now: ahora);
      // Solo los hosts de las 7 fuentes con serie remota se consultaron.
      expect(
        fake.pedidos.map((u) => u.host).toSet(),
        {'ve.dolarapi.com', 'www.datos.gov.co', 'api.frankfurter.dev'},
      );
      // El libro del P2P no se tocó (sin descargas para usdt-ves).
      expect(diasDe(libro, 'usdt-ves'), {'2026-12-23': 44.0});
    });

    test('el cron semanal respeta lastBackfillAt (≥7 días) — puro', () {
      final hoy = DateTime(2026, 12, 31, 10);
      expect(shouldRunWeeklyBackfill(null, hoy), isTrue);
      expect(
        shouldRunWeeklyBackfill(
          hoy.subtract(const Duration(days: 6)).toIso8601String(),
          hoy,
        ),
        isFalse,
      );
      expect(
        shouldRunWeeklyBackfill(
          hoy.subtract(const Duration(days: 8)).toIso8601String(),
          hoy,
        ),
        isTrue,
      );
    });
  });

  group('UNIDAD 2 · store: metadata lastBackfillAt en Hive', () {
    test('set/lastBackfillAt redondean por la caja de snapshots', () async {
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      expect(await store.lastBackfillAt(), isNull);
      final t = DateTime(2026, 12, 31, 9);
      await store.setLastBackfillAt(t);
      expect(await store.lastBackfillAt(), t.toIso8601String());
      expect(
        Hive.box<String>(kBoxSnapshots).get('meta|lastBackfillAt'),
        t.toIso8601String(),
      );
      // La metadata NO es un punto del libro (hydrate la ignora).
      final otro = AppStore();
      await otro.hydrate(testDir: tmp.path);
      expect(otro.snapshots, isEmpty);
    });

    test('resetAll borra también la metadata del backfill', () async {
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      await store.setLastBackfillAt(DateTime(2026, 12, 31));
      store.resetAll();
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(Hive.box<String>(kBoxSnapshots).get('meta|lastBackfillAt'), isNull);
    });
  });

  group('UNIDAD 2 · completeHistoryBackfill (libro + persist + metadata)', () {
    test('añade días, persiste claves y sella lastBackfillAt — sin notificar', () async {
      fake.resolver = (uri) {
        if (uri.host == 've.dolarapi.com') {
          return uri.path.contains('euros')
              ? [
                  {'fuente': 'oficial', 'fecha': '2026-12-31', 'promedio': 46.2},
                ]
              : serieDolares();
        }
        if (uri.host == 'www.datos.gov.co') {
          return [
            {'valor': 4300, 'vigenciadesde': '2026-12-31T00:00:00'},
          ];
        }
        if (uri.host == 'api.frankfurter.dev') {
          return {
            'rates': {
              '2026-12-31': {'COP': 4300, 'BRL': 6.1, 'MXN': 20.3, 'EUR': 0.97},
            },
          };
        }
        return null;
      };
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      store.snapshots.add(
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-23', rate: 39.0),
      );
      final agregados = await completeHistoryBackfill(store, now: ahora);
      expect(agregados['ves-bcv'], isPositive);
      // Persistió las claves indexadas nuevas en la caja.
      await Future<void>.delayed(const Duration(milliseconds: 25));
      await store.flushAll();
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(
        Hive.box<String>(kBoxSnapshots).containsKey('ves-bcv|2026-12-31'),
        isTrue,
      );
      // Selló la metadata del backfill.
      expect(await store.lastBackfillAt(), ahora.toIso8601String());
      // El histórico NUNCA dispara notificaciones: anillo vacío.
      expect(store.notifs, isEmpty);
      expect(Hive.box<String>(kBoxNotifs).get('ring'), anyOf(isNull, '[]'));
    });

    test('respeta el modo offline ELEGIDO: cero consultas', () async {
      fake.resolver = (_) => throw Exception('no debe consultarse');
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      store.setOfflineMode(true);
      expect(await completeHistoryBackfill(store, now: ahora), isEmpty);
      expect(fake.pedidos, isEmpty);
      expect(await store.lastBackfillAt(), isNull);
    });
  });

  group('UNIDAD 2 · cron del worker (kBackfillTask)', () {
    test('corre hace 3 días → NO corre (respeta lastBackfillAt)', () async {
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      await store.setLastBackfillAt(
        DateTime.now().subtract(const Duration(days: 3)),
      );
      await historyBackfillTask(store);
      expect(fake.pedidos, isEmpty);
      expect(store.snapshots, isEmpty);
    });

    test('corre hace 8 días → corre y sella la nueva marca', () async {
      fake.resolver = (uri) {
        if (uri.host == 've.dolarapi.com') {
          return uri.path.contains('euros')
              ? [
                  {'fuente': 'oficial', 'fecha': '2026-12-30', 'promedio': 46.1},
                ]
              : serieDolares();
        }
        if (uri.host == 'www.datos.gov.co') {
          return [
            {'valor': 4300, 'vigenciadesde': '2026-12-31T00:00:00'},
          ];
        }
        if (uri.host == 'api.frankfurter.dev') {
          return {
            'rates': {
              '2026-12-31': {'COP': 4300, 'BRL': 6.1, 'MXN': 20.3, 'EUR': 0.97},
            },
          };
        }
        return null;
      };
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      await store.setLastBackfillAt(
        DateTime.now().subtract(const Duration(days: 8)),
      );
      await historyBackfillTask(store);
      expect(fake.pedidos, isNotEmpty);
      expect(store.snapshots, isNotEmpty);
      expect(await store.lastBackfillAt(), isNotNull);
    });

    test('modo offline ELEGIDO con marca vieja → cero consultas', () async {
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      await store.setLastBackfillAt(
        DateTime.now().subtract(const Duration(days: 20)),
      );
      store.setOfflineMode(true);
      await historyBackfillTask(store);
      expect(fake.pedidos, isEmpty);
    });
  });

  group('UNIDAD 2 · syncLive engancha al ciclo (RatesPoller)', () {
    // Plain test (zona async REAL): el hook se dispara tras la ingesta con
    // o sin red — el tablero vacío/degradado también ingiere (fetchBoard
    // nunca lanza) y el relleno corre igual. El seam del gapFiller evita
    // red del histórico; el tablero sigue el camino real del ciclo.
    test('refreshNow dispara el relleno del hueco tras la ingesta', () async {
      final store = AppStore();
      await store.hydrate(testDir: tmp.path);
      final prefs = await SharedPreferences.getInstance();
      var llamado = 0;
      final poller = RatesPoller(
        store,
        NotificationsService(),
        AlertEngine(prefs),
        gapFiller: (libro, {now}) async {
          llamado++;
          libro.add(
            const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-30', rate: 40.2),
          );
          return {'ves-bcv': 1};
        },
      );
      addTearDown(poller.dispose);
      await poller.refreshNow();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(llamado, 1, reason: 'el ciclo rápido rellena tras cada ingesta');
      expect(
        store.snapshots.any((p) => p.sourceId == 'ves-bcv' && p.day == '2026-12-30'),
        isTrue,
      );
      // …y lo persistió en la caja indexada.
      await store.flushAll();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        Hive.box<String>(kBoxSnapshots).containsKey('ves-bcv|2026-12-30'),
        isTrue,
      );
    });
  });
}

/// Transporte falso del histórico: resuelve por URI y registra TODO lo
/// pedido (patrón _AdaptadorFijo / _ServidorCuelga de los tests E5).
class _SeriesFake implements HttpClientAdapter {
  Object? Function(Uri)? resolver;
  final pedidos = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelReceiveProgress,
  ) async {
    final uri = options.uri;
    pedidos.add(uri);
    final cuerpo = resolver?.call(uri);
    if (cuerpo == null) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody(
      Stream.value(utf8.encode(jsonEncode(cuerpo))),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
