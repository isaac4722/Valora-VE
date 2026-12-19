// ─── v61 · Red de seguridad de la ronda Goldfish diaria ─────────────────────
// 3 auditorías fresh-context → 24 hallazgos (23 aplicados + 1 escalado).
// Los fixes de lógica PURA van con su test (A1/A2/A4/A5/A6); los
// dependientes de plataforma (A3 worker/Hive, A7 watchdog en vivo, A8 red)
// quedan cubiertos por la suite existente y el gate de calidad; los de
// GUI/AA los verifica el gate visual (goldens + VLM) y analyze.
// · TASAS: appendSnapshots no escribe copias de respaldo en el libro (A1);
//   la vía SSE pasa por la misma verificación §5.2 que el poll (A2); el
//   reloj de frescura solo avanza con fuentes vivas (A4).
// · STORE: el registro de producto vinculado al checkout estampa la tasa
//   VES real (A5) — ya no la identidad USD→USD que valía SIEMPRE 1.
// · SALA: LWW por (itemId, campo) según §6 — un parche retrasado ya no pisa
//   la última escritura (A6).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/data/board.dart';
import 'package:valorave/data/rate_history.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/room/room_transport.dart';

RateEntry live(double rate, DateTime at) =>
    RateEntry(rate: rate, updatedAt: at);

RateEntry snap(double rate, DateTime at) =>
    RateEntry(rate: rate, updatedAt: at, isSnapshotFallback: true);

void main() {
  // ───────────────────────── A1 · libro de snapshots honesto ────────────────
  test('appendSnapshots no escribe copias de respaldo en el libro (A1)', () {
    final store = <SnapshotPoint>[];
    final board = RateBoard(
      sources: {
        // La copia de respaldo conserva EL MISMO id que la fuente real
        // (board.dart siembra prev con isSnapshotFallback: true).
        'ves-bcv': snap(233, DateTime(2026, 12, 18, 10)),
        'cop-trm': live(4200, DateTime(2026, 12, 19, 9)),
      },
    );
    appendSnapshots(store, board, now: DateTime(2026, 12, 19, 10));
    // El respaldo del viernes JAMÁS se convierte en «dato propio de hoy».
    expect(store.any((p) => p.sourceId == 'ves-bcv'), isFalse);
    expect(store.any((p) => p.sourceId == 'cop-trm'), isTrue);
  });

  // ───────────────────────── A2 · SSE verificado §5.2 ───────────────────────
  test(
    'verifySseSources rechaza saltos/inválidos y adjunta verificación (A2)',
    () {
      final previous = {'ves-bcv': live(234.5, DateTime(2026, 12, 19, 9, 50))};
      final incoming = {
        // Salto ~900 % (umbral 35 %): rechazo duro.
        'ves-bcv': RateEntry(rate: 2345, updatedAt: DateTime(2026, 12, 19, 10)),
        // No positivo: rechazo duro.
        'cop-trm': RateEntry(rate: -5, updatedAt: DateTime(2026, 12, 19, 10)),
        // Plausible sin base previa: acepta y VIAJA VERIFICADO.
        'usdt-ves': RateEntry(rate: 245, updatedAt: DateTime(2026, 12, 19, 10)),
      };
      final out = verifySseSources(
        incoming,
        previous,
        now: DateTime(2026, 12, 19, 10, 1),
      );
      expect(out.containsKey('ves-bcv'), isFalse);
      expect(out.containsKey('cop-trm'), isFalse);
      expect(out['usdt-ves']!.verification, isNotNull);
      expect(out['usdt-ves']!.verification!.valid, isTrue);
    },
  );

  // ───────────────────────── A4 · reloj de frescura §5 ──────────────────────
  test('boardHasLiveSources: tablero 100 % respaldo no es «fetch OK» (A4)', () {
    final allSnap = RateBoard(
      sources: {'ves-bcv': snap(233, DateTime(2026, 12, 18))},
    );
    expect(boardHasLiveSources(allSnap), isFalse);
    final mixed = RateBoard(
      sources: {
        'ves-bcv': snap(233, DateTime(2026, 12, 18)),
        'cop-trm': live(4200, DateTime(2026, 12, 19)),
      },
    );
    expect(boardHasLiveSources(mixed), isTrue);
  });

  // ───────────────────────── A5 · tasa del registro vinculando ──────────────
  test('recordPurchaseItemOnProduct estampa la tasa VES real (A5)', () {
    final s = AppStore.withData(
      AppData(
        products: [
          Product(
            id: 'p1',
            name: 'Arroz',
            category: ProductCategory.alimentos,
            presentation: Presentation.unit,
            size: 1,
            createdAt: DateTime(2026, 12, 1),
            records: const [],
          ),
        ],
      ),
    );
    s.setRateBoard(
      RateBoard(
        sources: {
          'ves-bcv': RateEntry(
            rate: 234.5,
            updatedAt: DateTime(2026, 12, 19, 9),
          ),
        },
      ),
    );
    s.recordPurchaseItemOnProduct(
      'p1',
      const PurchaseItem(
        name: 'Arroz',
        quantity: 1,
        priceUSD: 10,
        originalPrice: 2345,
        currency: 'VES',
      ),
    );
    final rec = s.products.first.records.single;
    // Antes valía SIEMPRE 1 (identidad USD→USD); ahora la de VES.
    expect(rec.rate, 234.5);
    expect(rec.sourceId, 'ves-bcv');
  });

  // ───────────────────────── A6 · LWW por (itemId, campo) ───────────────────
  test('filterPatchLww descarta campos viejos por (item, campo) (A6)', () {
    final seen = <String, int>{};
    // Escritura inicial ts=1000.
    final first = RoomProtocol.filterPatchLww(seen, 'i1', {
      'name': 'Arroz',
      'price': 10.0,
    }, 1000);
    expect(first, {'name': 'Arroz', 'price': 10.0});
    // Escritura más nueva del campo quantity: ts=1500.
    final q = RoomProtocol.filterPatchLww(seen, 'i1', {'quantity': 3}, 1500);
    expect(q, {'quantity': 3});
    // Parche retrasado (ts 500 < 1000): descartado COMPLETO.
    final late = RoomProtocol.filterPatchLww(seen, 'i1', {
      'name': 'Frijol',
    }, 500);
    expect(late, isEmpty);
    // Mixto por CAMPO con ts=1200: name (sello 1000) aplica; quantity
    // (sello 1500) se descarta — el orden de llegada ya no manda.
    final mixed = RoomProtocol.filterPatchLww(seen, 'i1', {
      'name': 'Maíz',
      'quantity': 2,
    }, 1200);
    expect(mixed, {'name': 'Maíz'});
    expect(seen['i1/name'], 1200);
    expect(seen['i1/quantity'], 1500);
    // Editar OTRO ítem no hereda el sello del primero.
    final other = RoomProtocol.filterPatchLww(seen, 'i2', {
      'name': 'Café',
    }, 600);
    expect(other, {'name': 'Café'});
    // Cliente sin sello (ts 0): pasa tal cual (compatibilidad).
    final legacy = RoomProtocol.filterPatchLww(seen, 'i3', {'name': 'X'}, 0);
    expect(legacy, {'name': 'X'});
  });

  test(
    'recordPatchLww estampa la escritura propia y frena el eco tarde (A6)',
    () {
      final seen = <String, int>{};
      RoomProtocol.recordPatchLww(seen, 'i1', {'name': 'Arroz'}, 1000);
      expect(seen['i1/name'], 1000);
      final late = RoomProtocol.filterPatchLww(seen, 'i1', {
        'name': 'Frijol',
      }, 900);
      expect(late, isEmpty);
    },
  );
}
