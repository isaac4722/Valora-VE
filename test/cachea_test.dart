/// Tests del Cálculo Cashea (v27.3 · v39 rebranding): inicial + cuotas.
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/cachea.dart';

void main() {
  group('CacheaQuote', () {
    test('inicial 40 % + 3 cuotas: 40 + 20 + 20 + 20', () {
      final q = cacheaQuote(total: 100, initialPct: 40, quotas: 3)!;
      expect(q.initial, closeTo(40, 1e-9));
      expect(q.remaining, closeTo(60, 1e-9));
      expect(q.quota, closeTo(20, 1e-9));
      expect(q.totalWithInterest, closeTo(100, 1e-9));
      expect(q.payments, 4);
    });

    test('inicial 0 %: todo en cuotas; inicial 100 %: sin cuota pendiente', () {
      final a = cacheaQuote(total: 300, initialPct: 0, quotas: 6)!;
      expect(a.initial, 0);
      expect(a.quota, closeTo(50, 1e-9));
      final b = cacheaQuote(total: 300, initialPct: 100, quotas: 6)!;
      expect(b.initial, 300);
      expect(b.quota, 0);
    });

    test('datos inválidos → null (nunca lanza)', () {
      expect(cacheaQuote(total: 0, initialPct: 40, quotas: 3), isNull);
      expect(cacheaQuote(total: -10, initialPct: 40, quotas: 3), isNull);
      expect(cacheaQuote(total: 100, initialPct: 101, quotas: 3), isNull);
      expect(cacheaQuote(total: 100, initialPct: 40, quotas: 0), isNull);
      expect(cacheaQuote(total: double.nan, initialPct: 40, quotas: 3), isNull);
    });

    test('constantes del mercado: iniciales y cuotas', () {
      expect(kCacheaLevels.map((l) => l.initialPct), [60, 50, 40, 40, 40, 40]);
      expect(kCacheaQuotas, [3, 6, 9, 12]);
    });

    test('C6: schedule = el calendario quincenal completo del plan', () {
      final q = cacheaQuote(total: 100, initialPct: 40, quotas: 3)!;
      final s = q.schedule;
      // Pago inicial (día 0) + una cuota cada 14 días, en orden.
      expect(s.length, 4);
      expect(s[0].label, 'Pago inicial');
      expect(s[0].amount, closeTo(40, 1e-9));
      expect(s[0].daysFromNow, 0);
      for (var i = 1; i <= 3; i++) {
        expect(s[i].label, 'Cuota $i');
        expect(s[i].amount, closeTo(20, 1e-9));
        expect(s[i].daysFromNow, i * 14);
      }
      // La suma del calendario conserva el total (inicial + Σ cuotas).
      final sum = s.fold<double>(0, (a, p) => a + p.amount);
      expect(sum, closeTo(q.total, 1e-9));
    });
  });

  // ── Migrado de v46_test.dart (ronda v46 · Fase 4) ──
  group('Cashea · niveles reales de la FAQ oficial (v46 COD-A3c)', () {
    test('6 niveles con inicial 60/50/40/40/40/40 y tope de cuotas '
        '3/3/3/6/9/12', () {
      expect(kCacheaLevels.map((l) => l.initialPct), [60, 50, 40, 40, 40, 40]);
      // EL dato nuevo v44.1 (MVP §3): máximo de cuotas 3-12 según nivel.
      // Un nivel mal escrito ya no pasa el gate.
      expect(kCacheaLevels.map((l) => l.maxQuotas), [3, 3, 3, 6, 9, 12]);
      expect(kCacheaLevels, hasLength(6));
    });
  });
}

// ── Helpers de la ronda v46 (migrados de v46_test.dart) ──
(int, int) pngDims(Uint8List bytes) {
  expect(bytes[0], 0x89, reason: 'firma PNG');
  final w =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final h =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return (w, h);
}
