// ─── v63 · Red de seguridad de la ronda Goldfish diaria ─────────────────────
// 3 auditorías fresh-context → 19 hallazgos (0 ALTA · 7 MEDIA · 12 BAJA):
// 18 aplicados + 1 escalado al dueño (D-C2, colisión de build con la rama
// kotlin). Tests de lógica pura (GF-A1 clear de checkedBy vía anfitrión ·
// GF-A3 cop-avg SIEMPRE derivado · GF-A5 derivada muerta se limpia) y del
// kit (G-B1 piso 44 de los TextButton de diálogo · G-B9 dotLabel del
// VeIconBtn). GUI/AA restante lo verifica el gate visual (goldens + VLM);
// docs son de repositorio (D-C1/C3/C4/C5).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/board.dart';
import 'package:valorave/data/history_api.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/room/room_transport.dart';
import 'package:valorave/widgets/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ───────── GF-A1 · el clear de checkedBy sobrevive al protocolo ──────────
  group('v63 · GF-A1 · desmarcar en sala limpia la atribución', () {
    test('sanitizePatch: checkedBy null PRESENTE es un borrado (a \'\')', () {
      final out = RoomProtocol.sanitizePatch({'checkedBy': null});
      expect(out, isNotNull);
      expect(out!['checkedBy'], '');
    });

    test('sanitizePatch: \'\' sigue siendo clear válido y un nombre pasa', () {
      final out = RoomProtocol.sanitizePatch({'name': 'Café', 'checkedBy': ''});
      expect(out, isNotNull);
      expect(out!['name'], 'Café');
      expect(out['checkedBy'], '');
    });

    test(
      'applyRemoteRoomEvent: parche con checkedBy \'\' limpia el «marcó»',
      () {
        final store = AppStore.withData(
          AppData(settings: const Settings(onboarded: true)),
        );
        store.applyRemoteRoomEvent('item_add', {
          'item': {
            'id': 'i1',
            'name': 'Café',
            'quantity': 1,
            'price': 5,
            'currency': 'USD',
          },
        });
        store.applyRemoteRoomEvent('item_update', {
          'id': 'i1',
          'patch': {'checked': true, 'checkedBy': 'Ana'},
        });
        expect(store.cart.first.checkedBy, 'Ana');
        // El parche que hoy emitía null (y el anfitrión retransmitía SIN el
        // clear) ahora viaja como '' — el otro lado converge (§6).
        store.applyRemoteRoomEvent('item_update', {
          'id': 'i1',
          'patch': {'checked': false, 'checkedBy': ''},
        });
        expect(store.cart.first.checked, isFalse);
        expect(store.cart.first.checkedBy, isNull);
      },
    );
  });

  // ─────── GF-A3 · cop-avg SIEMPRE derivado (también en el histórico) ──────
  group('v63 · GF-A3 · Promedio COP en Ayer/Fecha no muere en «sin tasa»', () {
    test(
      'contexto histórico sin sembrar cop-avg → activeRate deriva local',
      () {
        // _context() del Conversor reconstruye el contexto con las tasas del
        // día — cop-avg NO viaja sembrado (solo ves-avg): antes rate() daba 0.
        final ctx = RateContext(
          rates: const {'cop-trm': 4000, 'cop-market': 4200},
          selected: const {Currency.cop: 'cop-avg'},
        );
        expect(ctx.rate('cop-avg'), 0); // jamás llega de red
        expect(ctx.activeRate(Currency.cop), 4100); // derivado SIEMPRE
      },
    );

    test('un solo operando vivo → promedio del vivo (Regla 4 de v62)', () {
      final ctx = RateContext(
        rates: const {'cop-trm': 4000},
        selected: const {Currency.cop: 'cop-avg'},
      );
      expect(ctx.activeRate(Currency.cop), 4000);
    });

    test('sin operandos vivos → 0 (el promedio no inventa)', () {
      final ctx = RateContext(
        rates: const {},
        selected: const {Currency.cop: 'cop-avg'},
      );
      expect(ctx.activeRate(Currency.cop), 0);
    });

    test('unitsPerUSD deriva cop-avg en contexto histórico SIN sembrar', () {
      // La ruta REAL del Conversor: plan()/unitsPerUSD — el early-exit
      // r<=0 mataba el puente USD aunque activeRate estuviera bien.
      final ctx = RateContext(
        rates: const {'cop-trm': 4000, 'cop-market': 4200, 'ves-bcv': 40},
        selected: const {Currency.cop: 'cop-avg', Currency.ves: 'ves-bcv'},
      );
      expect(ctx.unitsPerUSD(Currency.cop), 4100); // 1 USD = 4100 COP
      expect(ctx.plan(Currency.cop, Currency.ves), isNotNull);
      expect(ctx.toUSD(4100, Currency.cop), closeTo(1, 1e-9));
    });

    test('rateOn con localOnly jamás toca la serie remota (Modo offline)', () {
      // v63 (GF-A2): sin fallback y sin red → null honesto; con fallback →
      // el punto local. Nada de series remotas (rateOn no sale a la red).
      final local = const HistPoint(date: '2026-12-19', rate: 4100);
      expect(
        rateOn('cop-trm', '2026-12-19', localOnly: true),
        completion(isNull),
      );
      expect(
        rateOn(
          'cop-trm',
          '2026-12-19',
          localOnly: true,
          localFallback: (id, d) => local,
        ),
        completion(same(local)),
      );
    });
  });

  // ───────── GF-A5 · la derivada muerta se limpia, no se arrastra ──────────
  group('v63 · GF-A5 · usdDerivedRate muere con su pata', () {
    test('copyWith(clearUsdDerivedRate: true) limpia de verdad', () {
      final base = RateEntry(rate: 44.20, updatedAt: DateTime(2026, 12, 21));
      final conDerivada = base.copyWith(usdDerivedRate: 1.1);
      expect(conDerivada.usdDerivedRate, 1.1);
      expect(
        conDerivada.copyWith(clearUsdDerivedRate: true).usdDerivedRate,
        isNull,
      );
      // El null explícito SIN bandera conserva (compatibilidad intacta).
      expect(conDerivada.copyWith(usdDerivedRate: null).usdDerivedRate, 1.1);
    });

    test('mergeRegionBlocks: eur sin su pata viva → derivada limpia', () {
      // Ciclo previo: eur-cop derivó de cop-trm viva (4000/44 ≈ 90.9).
      final prev = RateBoard(
        sources: {
          'eur-cop': RateEntry(
            rate: 44.00,
            updatedAt: DateTime(2026, 12, 20),
            usdDerivedRate: 4000 / 44,
          ),
        },
        providers: const ['datos.gov.co'],
        degraded: const [],
        lastUpdate: DateTime(2026, 12, 20),
        fetchedAt: DateTime(2026, 12, 20),
      );
      // Este ciclo: la pata cop-trm NO existe (ni viva ni en prev) — la
      // derivada del ciclo anterior no puede sobrevivir a su pareja muerta.
      final blocks = <RegionBlock>[
        (
          <String, RateEntry>{
            'eur-cop': RateEntry(
              rate: 44.50,
              updatedAt: DateTime(2026, 12, 21),
            ),
          },
          <String>['cop-trm: HTTP 500 (y sin previo que sobreviva)'],
          <String>['datos.gov.co'],
        ),
      ];
      final result = mergeRegionBlocks(blocks, prev);
      final eur = result.board.sources['eur-cop']!;
      expect(eur.rate, 44.50);
      expect(
        eur.usdDerivedRate,
        isNull,
        reason: 'sin pata viva la derivada se limpia (antes se arrastraba)',
      );
    });

    test('mergeRegionBlocks: pata viva → derivada se recalcula (Regla 1)', () {
      final prev = RateBoard(
        sources: const {},
        providers: const [],
        degraded: const [],
        lastUpdate: DateTime(2026, 12, 20),
        fetchedAt: DateTime(2026, 12, 20),
      );
      final blocks = <RegionBlock>[
        (
          <String, RateEntry>{
            'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 12, 21)),
            'eur-cop': RateEntry(
              rate: 44.50,
              updatedAt: DateTime(2026, 12, 21),
            ),
          },
          const <String>[],
          const <String>['datos.gov.co'],
        ),
      ];
      final result = mergeRegionBlocks(blocks, prev);
      expect(
        result.board.sources['eur-cop']!.usdDerivedRate,
        closeTo(4000 / 44.50, 1e-9),
      );
    });
  });

  // ───────────── G-B3 · la casilla se anuncia con su ítem ──────────────────
  group('v63 · G-B3 · VeCheckbox lleva el label al árbol semántico', () {
    testWidgets('label muerto antes, ahora TalkBack lee el ítem', (
      tester,
    ) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: VeCheckbox(
                value: false,
                onChanged: () {},
                label: 'Marcar Café',
              ),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Marcar Café'), findsOneWidget);
      sem.dispose();
    });
  });

  // ─────────────── G-B1 · piso de golpe 44 en los TextButton ────────────────
  group('v63 · G-B1 · las acciones de diálogo miden al menos 44', () {
    testWidgets('TextButton del tema alcanza el piso §9', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: TextButton(onPressed: null, child: Text('Vaciar')),
            ),
          ),
        ),
      );
      final size = tester.getSize(find.byType(TextButton));
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });

  // ───────────── G-B9 · el punto de avisos llega a la semántica ────────────
  group('v63 · G-B9 · VeIconBtn anuncia el punto de notificación', () {
    testWidgets('con dotLabel la etiqueta semántica lo incluye', (
      tester,
    ) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: VeIconBtn(
                icon: Icons.notifications,
                label: 'Avisos',
                dot: true,
                dotLabel: 'Avisos, hay avisos sin leer',
                onTap: null,
              ),
            ),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel('Avisos, hay avisos sin leer'),
        findsOneWidget,
      );
      sem.dispose();
    });

    testWidgets('sin dotLabel la etiqueta queda como siempre', (tester) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: VeIconBtn(
                icon: Icons.notifications,
                label: 'Avisos',
                onTap: null,
              ),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Avisos'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(', hay')), findsNothing);
      sem.dispose();
    });
  });
}
