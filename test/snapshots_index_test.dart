/// UNIDAD 1 (evolución del almacenamiento de snapshots): la caja
/// `valorave.snapshots` pasa de una sola clave legado `'points'` (array con
/// todo el libro) a almacenamiento INDEXADO por clave `sourceId|day` con
/// valor JSON compacto por punto, ventana de 365 días con poda por fecha
/// (`day < hoy - 365`) y migración única sin perder historial. El contrato
/// de respaldo JSON (16 claves de AppData, sin snapshots) no cambia.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/backup.dart';
import 'package:valorave/data/rate_history.dart';
import 'package:valorave/data/store.dart';

Future<void> main() async {
  late Directory tmp;
  late AppStore store;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('valorave_snap');
    store = AppStore();
    await store.hydrate(testDir: tmp.path);
  });

  tearDown(() async {
    await Hive.close(); // aísla cajas entre tests
    await tmp.delete(recursive: true);
  });

  /// La caja ya está abierta por el store del setUp (Hive plano de tests).
  Box<String> snapBox() => Hive.box<String>(kBoxSnapshots);

  /// Comparación por valor (SnapshotPoint no define ==): clave
  /// `sourceId|day` → tasa.
  Map<String, double> asRates(List<SnapshotPoint> ps) => {
    for (final p in ps) '${p.sourceId}|${p.day}': p.rate,
  };

  /// Los puts de persistSnapshots son fire-and-forget: settle empuja el
  /// búfer a disco y deja correr la cola de eventos antes de leer la caja.
  Future<void> settle() async {
    await store.flushAll();
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }

  group('UNIDAD 1 · persist/hydrate indexado por sourceId|day', () {
    test('persist escribe una clave por punto con valor compacto {r}', () async {
      store.snapshots.addAll(const [
        SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-18', rate: 39.5),
        SnapshotPoint(sourceId: 'usdt-ves', day: '2026-12-19', rate: 44.2),
      ]);
      store.persistSnapshots();
      await settle();
      expect(snapBox().containsKey('ves-bcv|2026-12-18'), isTrue);
      expect(snapBox().containsKey('usdt-ves|2026-12-19'), isTrue);
      expect(snapBox().get('ves-bcv|2026-12-18'), '{"r":39.5}');
      expect(snapBox().get('usdt-ves|2026-12-19'), '{"r":44.2}');
      // La clave legado 'points' ya NO se escribe.
      expect(snapBox().containsKey('points'), isFalse);
    });

    test('round-trip: un segundo store hidrata el libro desde las claves', () async {
      store.snapshots.addAll(const [
        SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-18', rate: 39.5),
        SnapshotPoint(sourceId: 'usdt-ves', day: '2026-12-19', rate: 44.2),
      ]);
      store.persistSnapshots();
      await settle();
      final otro = AppStore();
      await otro.hydrate(testDir: tmp.path);
      expect(asRates(otro.snapshots), {
        'ves-bcv|2026-12-18': 39.5,
        'usdt-ves|2026-12-19': 44.2,
      });
    });

    test('dedup por clave: un punto por sourceId|day, el último valor gana', () async {
      // El libro en memoria dedupea (appendSnapshots/mergeSeries); si por lo
      // que fuera llegan dos puntos con la MISMA clave, el almacenamiento
      // indexado conserva UNA sola clave con el último valor.
      store.snapshots.addAll(const [
        SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-18', rate: 39.5),
        SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-18', rate: 39.6),
      ]);
      store.persistSnapshots();
      await settle();
      expect(snapBox().keys.where((k) => '$k'.startsWith('ves-bcv|')).length, 1);
      expect(snapBox().get('ves-bcv|2026-12-18'), '{"r":39.6}');
      final otro = AppStore();
      await otro.hydrate(testDir: tmp.path);
      expect(otro.snapshots.length, 1);
      expect(otro.snapshots.single.rate, 39.6);
    });

    test('regla del viernes: el oficial del sábado se sella bajo el viernes y sobrevive el ciclo', () async {
      // Sábado 2026-12-19: el oficial se sella bajo el VIERNES 2026-12-18
      // (referenceRateDay) — la clave indexada es la del día de referencia.
      final sabado = DateTime(2026, 12, 19, 11);
      appendSnapshots(
        store.snapshots,
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 39.5, updatedAt: sabado),
            'usdt-ves': RateEntry(rate: 44.2, updatedAt: sabado),
          },
        ),
        now: sabado,
      );
      store.persistSnapshots();
      await settle();
      expect(snapBox().containsKey('ves-bcv|2026-12-18'), isTrue);
      expect(snapBox().containsKey('ves-bcv|2026-12-19'), isFalse);
      expect(snapBox().containsKey('usdt-ves|2026-12-19'), isTrue);
      final otro = AppStore();
      await otro.hydrate(testDir: tmp.path);
      expect(
        otro.snapshots.singleWhere((p) => p.sourceId == 'ves-bcv').day,
        '2026-12-18',
      );
    });
  });

  group('UNIDAD 1 · migración única desde la clave legado points', () {
    test('vuelca cada punto a su clave sourceId|day y elimina points', () async {
      final legado = [
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-18', rate: 39.5),
        const SnapshotPoint(sourceId: 'usdt-ves', day: '2026-12-19', rate: 44.2),
        const SnapshotPoint(sourceId: 'cop-trm', day: '2026-12-18', rate: 4200),
      ];
      await snapBox().put(
        'points',
        jsonEncode(legado.map((e) => e.toJson()).toList()),
      );
      final migrado = AppStore();
      await migrado.hydrate(testDir: tmp.path);
      // Historial completo, sin claves legado.
      expect(asRates(migrado.snapshots), asRates(legado));
      expect(snapBox().containsKey('points'), isFalse);
      expect(snapBox().get('ves-bcv|2026-12-18'), '{"r":39.5}');
      expect(snapBox().get('usdt-ves|2026-12-19'), '{"r":44.2}');
      expect(snapBox().get('cop-trm|2026-12-18'), '{"r":4200.0}');
      // La migración es de UNA sola vez: un tercer hydrate no re-vuelca nada.
      final tercero = AppStore();
      await tercero.hydrate(testDir: tmp.path);
      expect(asRates(tercero.snapshots), asRates(legado));
      expect(snapBox().containsKey('points'), isFalse);
    });

    test('libro legado corrupto no tumba el arranque (caja queda con sus claves)', () async {
      await snapBox().put('points', '{no es json');
      await snapBox().put('ves-bcv|2026-12-18', '{"r":39.5}');
      final migrado = AppStore();
      await migrado.hydrate(testDir: tmp.path);
      expect(migrado.snapshots.length, 1);
      expect(migrado.snapshots.single.sourceId, 'ves-bcv');
    });
  });

  group('UNIDAD 1 · ventana de 365 días con poda por fecha', () {
    test('poda en caja: day < hoy-365 se borra incluso de las claves', () async {
      final inicio = DateTime(2026, 1, 1);
      final fin = inicio.add(const Duration(days: 399)); // 400 días corridos
      // La caja nace YA con 400 claves indexadas (como si viniera de un
      // backfill): la poda tiene que borrarlas de la caja, no solo de RAM.
      final entries = <dynamic, String>{
        for (var i = 0; i < 400; i++)
          'usdt-ves|${SnapshotPoint.dayKey(inicio.add(Duration(days: i)))}':
              '{"r":${40.0 + i}}',
      };
      await snapBox().putAll(entries);
      final store400 = AppStore();
      await store400.hydrate(testDir: tmp.path);
      expect(store400.snapshots.length, 400);

      final now = fin; // append del último día → poda con hoy = fin
      appendSnapshots(
        store400.snapshots,
        RateBoard(
          sources: {'usdt-ves': RateEntry(rate: 439.0, updatedAt: now)},
        ),
        now: now,
      );
      expect(store400.snapshots.length, 366); // día >= hoy-365 (ventana inclusiva)
      store400.persistSnapshots();
      await Future<void>.delayed(const Duration(milliseconds: 25));
      await store400.flushAll();
      await Future<void>.delayed(const Duration(milliseconds: 25));

      final cutoff = SnapshotPoint.dayKey(
        fin.subtract(const Duration(days: 365)),
      ); // 2026-02-04
      final claves = snapBox().keys.where((k) => '$k'.startsWith('usdt-ves|'));
      expect(claves.length, 366);
      expect(snapBox().containsKey('usdt-ves|${SnapshotPoint.dayKey(inicio)}'), isFalse);
      expect(snapBox().containsKey('usdt-ves|$cutoff'), isTrue);
      // La clave legado no aparece por arte de la poda.
      expect(snapBox().containsKey('points'), isFalse);
    });

    test('resetAll borra también las claves indexadas de la caja', () async {
      store.snapshots.add(
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-18', rate: 39.5),
      );
      store.persistSnapshots();
      await settle();
      expect(snapBox().containsKey('ves-bcv|2026-12-18'), isTrue);
      store.resetAll();
      await settle();
      expect(snapBox().isEmpty, isTrue);
    });
  });

  group('UNIDAD 1 · respaldo JSON intacto', () {
    test('export no lleva snapshots y el JSON de siempre importa igual', () {
      store.snapshots.add(
        const SnapshotPoint(sourceId: 'ves-bcv', day: '2026-12-18', rate: 39.5),
      );
      final raw = exportBackupJson(store.data);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      // El contrato histórico: {version, data (16 claves), savedAt} — los
      // snapshots NUNCA viajaron en el respaldo y siguen sin viajar.
      expect(map.containsKey('snapshots'), isFalse);
      expect(map['data'], isMap);
      expect(map.containsKey('savedAt'), isTrue);
      // Round-trip en ambos modos con un respaldo "viejo" (sin snapshots).
      expect(importBackup(store.data, raw, merge: false).ok, isTrue);
      expect(importBackup(store.data, raw, merge: true).ok, isTrue);
    });
  });
}
