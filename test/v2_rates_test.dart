/// ─── Tests del sistema de tasas v2.0 (cascada por capas) ────────────────────
/// Parsers de Capa 1/P2P (formas reales verificadas con curl 18/12/2026),
/// verificación §5.2 (rango/salto/frescura), sello de capa, fusión con
/// respaldo de snapshot, derivada USD (Regla 1), cruces oficial-referenciales
/// (Regla 2), promedios locales (Regla 4) y resumen de estatus (§6).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/board.dart';
import 'package:valorave/data/provider_rules.dart';
import 'package:valorave/data/rate_history.dart';
import 'package:valorave/data/store.dart';

RateContext ctx(
  Map<String, double> rates, {
  Map<Currency, String> selected = const {},
  Map<String, String> entryStatus = const {},
}) => RateContext(rates: rates, selected: selected, entryStatus: entryStatus);

RateEntry e(double rate, [DateTime? at]) =>
    RateEntry(rate: rate, updatedAt: at ?? DateTime(2026, 12, 18, 12));

void main() {
  final now = DateTime(2026, 12, 18, 12);

  group('v2.0 · parsers Capa 1 y P2P (formas reales del 18/12/2026)', () {
    test(
      'parseBcvHtml: anclas #dolar/#euro con coma decimal y punto de miles',
      () {
        const html = '''
        <div id="dolar" class="col-sm-12 col-xs-12 ">
          <div class="col-sm-6 col-xs-6 centrado textp"><strong
            class="strong-tb">940,77040000</strong> </div>
        </div>
        <div id="euro" class="col-sm-12 col-xs-12 ">
          <div class="col-sm-6 col-xs-6 centrado textp"><strong
            class="strong-tb"> 1.006,78425896</strong> </div>
        </div>
      ''';
        final out = parseBcvHtml(html);
        expect(out['ves-bcv']!.rate, closeTo(940.7704, 1e-9));
        expect(out['eur-ves-oficial']!.rate, closeTo(1006.78425896, 1e-9));
      },
    );

    test(
      'parseBcvHtml: sin anclas o valores basura → mapa vacío (nunca lanza)',
      () {
        expect(parseBcvHtml(''), isEmpty);
        expect(parseBcvHtml('<html><body>hola</body></html>'), isEmpty);
        expect(
          parseBcvHtml(
            '<div id="dolar"><strong class="strong-tb">x,9</strong></div>',
          ),
          isEmpty,
        );
        expect(
          parseBcvHtml(
            '<div id="dolar"><strong class="strong-tb">-3,0</strong></div>',
          ),
          isEmpty,
        );
      },
    );

    test('parsePtaxUsd: punto medio compra/venta de Olinda', () {
      final v = {
        'value': [
          {
            'cotacaoCompra': 6.1962,
            'cotacaoVenda': 6.2000,
            'dataHoraCotacao': '2026-12-18 10:10:00.427',
            'tipoBoletim': 'Fechamento',
          },
        ],
      };
      final out = parsePtaxUsd(v);
      expect(out, isNotNull);
      expect(out!.rate, closeTo(6.1981, 1e-9));
      // Olinda publica con milisegundos: la marca conserva la fracción.
      expect(out.updatedAt, DateTime(2026, 12, 18, 10, 10, 0, 427));
      // Solo venta (compra ausente) → venta.
      expect(
        parsePtaxUsd({
          'value': [
            {'cotacaoVenda': 6.2, 'dataHoraCotacao': '2026-12-18 10:10:00'},
          ],
        })!.rate,
        closeTo(6.2, 1e-9),
      );
      // Tolerantes: 403/HTML llega como no-Map → null.
      expect(parsePtaxUsd(null), isNull);
      expect(parsePtaxUsd({'value': []}), isNull);
      expect(
        parsePtaxUsd({
          'value': [
            {'cotacaoCompra': 0, 'cotacaoVenda': 0},
          ],
        }),
        isNull,
      );
    });

    test('parsePtaxMoeda: misma forma para EUR→BRL', () {
      final out = parsePtaxMoeda({
        'value': [
          {
            'cotacaoCompra': 6.64,
            'cotacaoVenda': 6.646,
            'dataHoraCotacao': '2026-12-18 10:10:00.427',
          },
        ],
      });
      expect(out!.rate, closeTo(6.643, 1e-9));
    });

    test('parseBinanceP2P: MEDIANA robusta de anuncios ( impar y par)', () {
      final v = {
        'code': '000000',
        'data': [
          for (final p in ['1078.0', '1080.5', '1082.0'])
            {
              'adv': {'price': p},
            },
        ],
      };
      expect(parseBinanceP2P(v)!.rate, closeTo(1080.5, 1e-9));
      // Par: promedio de los centrales.
      final par = {
        'data': [
          for (final p in ['1078.0', '1080.0', '1082.0', '1090.0'])
            {
              'adv': {'price': p},
            },
        ],
      };
      expect(parseBinanceP2P(par)!.rate, closeTo(1081.0, 1e-9));
      // Un anuncio descarriado NO mueve la mediana.
      final outlier = {
        'data': [
          for (final p in ['1078.0', '1079.0', '1080.0', '999999.0'])
            {
              'adv': {'price': p},
            },
        ],
      };
      expect(parseBinanceP2P(outlier)!.rate, closeTo(1079.5, 1e-9));
      // Tolerantes.
      expect(parseBinanceP2P(null), isNull);
      expect(parseBinanceP2P({'data': []}), isNull);
      expect(
        parseBinanceP2P({
          'data': [
            {
              'adv': {'price': 'x'},
            },
          ],
        }),
        isNull,
      );
    });

    test('parseCriptoYa: ask primero, totalAsk y bid de respaldo', () {
      const v = {
        'ask': 1078,
        'totalAsk': 1078,
        'bid': 1077.21,
        'totalBid': 1077.21,
        'time': 1797602566,
      };
      final out = parseCriptoYa(v)!;
      expect(out.rate, closeTo(1078, 1e-9));
      expect(out.updatedAt.millisecondsSinceEpoch, 1797602566000);
      // Sin ask → totalAsk.
      expect(
        parseCriptoYa({'totalAsk': 1079, 'bid': 1070, 'time': 1})!.rate,
        closeTo(1079, 1e-9),
      );
      // Solo bid.
      expect(
        parseCriptoYa({'bid': 1070, 'time': 1})!.rate,
        closeTo(1070, 1e-9),
      );
      expect(parseCriptoYa(null), isNull);
      expect(parseCriptoYa({'error': true}), isNull);
    });

    test('parseBanxicoSie: fecha dd/MM/aaaa e ISO, último dato', () {
      const v = {
        'bmx': {
          'series': [
            {
              'idSerie': 'SF43718',
              'datos': [
                {'fecha': '17/12/2026', 'dato': '20.5547'},
                {'fecha': '18/12/2026', 'dato': '20.6010'},
              ],
            },
          ],
        },
      };
      final out = parseBanxicoSie(v)!;
      expect(out.rate, closeTo(20.6010, 1e-9));
      expect(out.updatedAt, DateTime(2026, 12, 18));
      expect(parseBanxicoSie(null), isNull);
      expect(parseBanxicoSie({'bmx': {}}), isNull);
      expect(
        parseBanxicoSie({
          'bmx': {
            'series': [
              {
                'datos': [
                  {'dato': 'x'},
                ],
              },
            ],
          },
        }),
        isNull,
      );
    });

    test(
      'parseErApi: rates + sello result=success + unix de actualización',
      () {
        const v = {
          'result': 'success',
          'time_last_update_unix': 1797552151,
          'rates': {'VES': 940.7704, 'COP': 3457.21, 'EUR': 0.93337},
        };
        expect(parseErApi(v, 'VES')!.rate, closeTo(940.7704, 1e-9));
        expect(parseErApi(v, 'EUR')!.rate, closeTo(0.93337, 1e-9));
        // Sin success o sin código → null.
        expect(
          parseErApi({
            'result': 'error',
            'rates': {'VES': 1},
          }, 'VES'),
          isNull,
        );
        expect(parseErApi(null, 'VES'), isNull);
        expect(parseErApi({'result': 'success', 'rates': {}}, 'VES'), isNull);
      },
    );
  });

  group('v2.0 · verificación §5.2 (rango · salto · frescura)', () {
    test('fuera de rango plausible → RECHAZO duro', () {
      final v = verifyRate(
        sourceId: 'brl-br',
        rate: 5000,
        updatedAt: now,
        previous: e(5.1, now.subtract(const Duration(hours: 1))),
        now: now,
      );
      expect(v.accepted, isFalse);
      expect(v.result.withinBounds, isFalse);
      expect(v.reason, contains('fuera de rango'));
    });

    test('cero/NaN → RECHAZO (positiveFinite)', () {
      expect(
        verifyRate(
          sourceId: 'ves-bcv',
          rate: 0,
          updatedAt: now,
          now: now,
        ).accepted,
        isFalse,
      );
      expect(
        verifyRate(
          sourceId: 'ves-bcv',
          rate: double.nan,
          updatedAt: now,
          now: now,
        ).accepted,
        isFalse,
      );
    });

    test('salto > maxJumpPct con base RECIENTE → RECHAZO', () {
      final prev = e(234.89, now.subtract(const Duration(hours: 1)));
      final v = verifyRate(
        sourceId: 'ves-bcv',
        rate: 400, // +70 % > 35 %
        updatedAt: now,
        previous: prev,
        now: now,
      );
      expect(v.accepted, isFalse);
      expect(v.result.jumpCheckPassed, isFalse);
      expect(v.reason, contains('salto'));
    });

    test('salto con base VIEJA (>24 h) → se ACEPTA: un snapshot viejo no juzga '
        'el salto acumulado de un fin de semana', () {
      final prev = e(234.89, now.subtract(const Duration(days: 3)));
      final v = verifyRate(
        sourceId: 'ves-bcv',
        rate: 400,
        updatedAt: now,
        previous: prev,
        now: now,
      );
      expect(v.accepted, isTrue);
      expect(v.result.jumpCheckPassed, isTrue);
    });

    test('frescura suave: >96 h se ACEPTA pero degrada con advertencia', () {
      final v = verifyRate(
        sourceId: 'ves-bcv',
        rate: 940,
        updatedAt: now.subtract(const Duration(hours: 200)),
        now: now,
      );
      expect(v.accepted, isTrue);
      expect(v.result.freshDate, isFalse);
      expect(v.result.warnings, isNotEmpty);
    });

    test('usd: identidad exacta (1–1 · sin salto)', () {
      expect(
        verifyRate(sourceId: 'usd', rate: 1, updatedAt: now, now: now).accepted,
        isTrue,
      );
      expect(
        verifyRate(
          sourceId: 'usd',
          rate: 1.01,
          updatedAt: now,
          now: now,
        ).accepted,
        isFalse,
      );
    });
  });

  group('v2.0 · reglas declarativas (§2.4)', () {
    test('la tabla del §5.2 llega del catálogo por fuente', () {
      expect(kVerificationRules['ves-bcv']!.min, 10);
      expect(kVerificationRules['ves-bcv']!.max, 5000);
      expect(kVerificationRules['ves-bcv']!.maxJumpPct, 35);
      expect(kVerificationRules['cop-trm']!.maxJumpPct, 20);
      expect(kVerificationRules['brl-br']!.min, 2);
      expect(kVerificationRules['brl-br']!.max, 15);
      expect(kVerificationRules['mxn-banxico']!.min, 10);
      expect(kVerificationRules['mxn-banxico']!.max, 40);
      expect(kVerificationRules['eur-usd']!.maxJumpPct, 35);
      expect(kVerificationRules['usdt-usd']!.min, 0.5);
      expect(kVerificationRules['usdt-usd']!.max, 2);
      // Fallback por divisa y tolerante para fuentes nuevas.
      expect(verificationRuleFor('eur-cop').maxJumpPct, 35);
      expect(verificationRuleFor('no-existe').max, double.maxFinite);
    });

    test('kProviderRules: capas y timeouts (§5.3)', () {
      expect(kProviderRules['bcv.org.ve']!.tier, 1);
      expect(kProviderRules['datos.gov.co']!.tier, 1);
      expect(kProviderRules['bcb.gov.br']!.tier, 1);
      expect(kProviderRules['banxico.org.mx']!.tier, 1);
      expect(kProviderRules['frankfurter.dev']!.tier, 1);
      expect(kProviderRules['binance-p2p']!.tier, 2);
      expect(kProviderRules['criptoya.com']!.tier, 2);
      expect(kProviderRules['awesomeapi.com.br']!.tier, 2);
      expect(kProviderRules['open.er-api.com']!.tier, 2);
      expect(kProviderRules['dolarapi.com']!.tier, 3);
      // Fase 2 (núcleo de tasas): pydolarve.org (NXDOMAIN desde 07/2025) se
      // retiró del mapa — una regla muerta no es registro histórico.
      expect(kProviderRules.containsKey('pydolarve.org'), isFalse);
      // Timeouts del §5.3.
      expect(kProviderRules['bcv.org.ve']!.timeoutMs, 6500);
      expect(kProviderRules['calculaya.workers.dev']!.timeoutMs, 4000);
    });

    test('providerTimeout: la regla manda y el default es el general', () {
      // Fase 2: TODAS las consultas pasan por aquí — la regla declarativa
      // es la única fuente del timeout.
      expect(providerTimeout('bcv.org.ve'), const Duration(milliseconds: 6500));
      expect(
        providerTimeout('calculaya.workers.dev'),
        const Duration(seconds: 4),
      );
      expect(providerTimeout('no-existe.org'), const Duration(seconds: 7));
    });

    test('kSourceNativeTier: la capa donde cada fuente es «ok»', () {
      expect(kSourceNativeTier['ves-bcv'], 1);
      expect(kSourceNativeTier['usdt-ves'], 2);
      expect(kSourceNativeTier['cop-market'], 3);
      expect(kSourceNativeTier['eur-cop'], 3);
    });
  });

  group('v2.0 · sello de capa (annotateLive · §6 trazabilidad)', () {
    test('capa nativa → ok; capa de respaldo → degraded', () {
      final native = annotateLive(
        e(940),
        sourceId: 'ves-bcv',
        provider: 'bcv.org.ve',
      );
      expect(native.tierUsed, 1);
      expect(native.status, 'ok');
      expect(native.provider, 'bcv.org.ve');
      expect(native.origin, 'https://bcv.org.ve');
      final backup = annotateLive(
        e(940),
        sourceId: 'ves-bcv',
        provider: 'dolarapi.com',
      );
      expect(backup.tierUsed, 3);
      expect(backup.status, 'degraded');
      // USDT: su capa nativa es la 2 (Binance P2P) → ok.
      final usdt = annotateLive(
        e(1078),
        sourceId: 'usdt-ves',
        provider: 'binance-p2p',
      );
      expect(usdt.status, 'ok');
      expect(usdt.tierUsed, 2);
    });
  });

  group('v2.0 · mergeRegionBlocks (cascada + verificación + snapshot)', () {
    test('lo vivo sellado por su capa entra con usdDerivedRate y estatus', () {
      final bcv = annotateLive(
        e(940),
        sourceId: 'ves-bcv',
        provider: 'bcv.org.ve',
      );
      final result = mergeRegionBlocks(
        [
          (
            <String, RateEntry>{'ves-bcv': bcv},
            <String>[],
            <String>['bcv.org.ve'],
          ),
        ],
        null,
        now: now,
      );
      final entry = result.board.sources['ves-bcv']!;
      expect(entry.provider, 'bcv.org.ve');
      expect(entry.tierUsed, 1);
      expect(entry.status, 'ok');
      expect(entry.usdDerivedRate, closeTo(940, 1e-9));
      expect(entry.verification, isNotNull);
      expect(entry.verification!.valid, isTrue);
      // Resumen §6.
      expect(result.board.currencyStatus['VES']!.status, 'ok');
      expect(result.board.currencyStatus['VES']!.provider, 'bcv.org.ve');
      expect(result.board.tierSummary['1'], 1);
      expect(result.board.overallStatus, isNot('unavailable'));
      expect(result.board.allFromSnapshot, isFalse);
    });

    test(
      'dato absurdo (fuera de rango) → se RECHAZA y sobrevive el previo',
      () {
        final prev = RateBoard(
          sources: {'brl-br': e(5.10, now.subtract(const Duration(hours: 1)))},
        );
        final bad = annotateLive(
          e(5000),
          sourceId: 'brl-br',
          provider: 'awesomeapi.com.br',
        );
        final result = mergeRegionBlocks(
          [
            (
              <String, RateEntry>{'brl-br': bad},
              <String>[],
              <String>['awesomeapi.com.br'],
            ),
          ],
          prev,
          now: now,
        );
        expect(result.board.sources['brl-br']!.rate, closeTo(5.10, 1e-9));
        expect(result.board.sources['brl-br']!.isSnapshotFallback, isTrue);
        expect(result.board.sources['brl-br']!.status, 'stale_snapshot');
        expect(
          result.board.degraded.any((d) => d.contains('rechazada')),
          isTrue,
        );
      },
    );

    test('dato absurdo SIN previo → fuera del tablero (nada se inventa)', () {
      final bad = annotateLive(
        e(99999),
        sourceId: 'cop-trm',
        provider: 'datos.gov.co',
      );
      final result = mergeRegionBlocks(
        [
          (
            <String, RateEntry>{'cop-trm': bad},
            <String>[],
            <String>['datos.gov.co'],
          ),
        ],
        null,
        now: now,
      );
      expect(result.board.sources.containsKey('cop-trm'), isFalse);
      expect(result.board.degraded.any((d) => d.contains('rechazada')), isTrue);
    });

    test('fecha poco fresca → aceptada pero degraded con aviso', () {
      final vieja = annotateLive(
        e(1006),
        sourceId: 'eur-ves-oficial',
        provider: 'bcv.org.ve',
      ).copyWith(updatedAt: now.subtract(const Duration(hours: 200)));
      final result = mergeRegionBlocks(
        [
          (
            <String, RateEntry>{'eur-ves-oficial': vieja},
            <String>[],
            <String>['bcv.org.ve'],
          ),
        ],
        null,
        now: now,
      );
      final entry = result.board.sources['eur-ves-oficial']!;
      expect(entry.rate, closeTo(1006, 1e-9));
      expect(entry.status, 'degraded');
      expect(entry.notice, isNotNull);
      expect(entry.verification!.freshDate, isFalse);
      expect(entry.verification!.valid, isTrue);
    });

    test('Regla 1 · familia EUR emparejada con su gemela USD oficial', () {
      final bcv = annotateLive(
        e(50),
        sourceId: 'ves-bcv',
        provider: 'bcv.org.ve',
      );
      final eur = annotateLive(
        e(100),
        sourceId: 'eur-ves-oficial',
        provider: 'bcv.org.ve',
      );
      final trm = annotateLive(
        e(4000),
        sourceId: 'cop-trm',
        provider: 'datos.gov.co',
      );
      final eurCop = annotateLive(
        e(4400),
        sourceId: 'eur-cop',
        provider: 'dolarapi.com',
      );
      final usdt = annotateLive(
        e(55),
        sourceId: 'usdt-ves',
        provider: 'binance-p2p',
      );
      final result = mergeRegionBlocks(
        [
          (
            <String, RateEntry>{
              'ves-bcv': bcv,
              'eur-ves-oficial': eur,
              'cop-trm': trm,
              'eur-cop': eurCop,
              'usdt-ves': usdt,
            },
            <String>[],
            <String>['bcv.org.ve', 'datos.gov.co', 'dolarapi.com'],
          ),
        ],
        null,
        now: now,
      );
      final s = result.board.sources;
      // USD→X directa.
      expect(s['ves-bcv']!.usdDerivedRate, closeTo(50, 1e-9));
      expect(s['usdt-ves']!.usdDerivedRate, closeTo(55, 1e-9));
      // EUR→X emparejada: usdDerived = par/rate.
      expect(
        s['eur-ves-oficial']!.usdDerivedRate,
        closeTo(0.5, 1e-9),
      ); // 50/100
      expect(s['eur-cop']!.usdDerivedRate, closeTo(4000 / 4400, 1e-9));
    });

    test('respaldo del libro de snapshots (§5.2): la fuente oficial que no '
        'llegó viva se sirve del último punto (≤ 7 días)', () {
      final snaps = [
        const SnapshotPoint(
          sourceId: 'mxn-banxico',
          day: '2026-12-17',
          rate: 20.1,
        ),
        // Retirada (v50): JAMÁS resucita del libro.
        const SnapshotPoint(
          sourceId: 'ves-parallel',
          day: '2026-12-17',
          rate: 999,
        ),
        const SnapshotPoint(
          sourceId: 'mxn-banxico',
          day: '2026-12-16',
          rate: 20.0,
        ),
      ];
      final result = mergeRegionBlocks(
        [
          const (<String, RateEntry>{}, <String>['HTTP 503'], <String>[]),
        ],
        null,
        snapshots: snaps,
        now: now,
      );
      final entry = result.board.sources['mxn-banxico']!;
      expect(entry.rate, closeTo(20.1, 1e-9)); // el ÚLTIMO punto gana
      expect(entry.provider, 'hive:snapshots');
      expect(entry.status, 'stale_snapshot');
      expect(entry.isSnapshotFallback, isTrue);
      expect(entry.tierUsed, 0);
      expect(result.board.sources.containsKey('ves-parallel'), isFalse);
    });

    test(
      'todo el tablero del ciclo anterior (caída total) → allFromSnapshot',
      () {
        final prev = RateBoard(sources: {'ves-bcv': e(940)});
        final result = mergeRegionBlocks(
          List.generate(
            6,
            (_) =>
                const (<String, RateEntry>{}, <String>['HTTP 503'], <String>[]),
          ),
          prev,
          now: now,
        );
        expect(result.board.sources['ves-bcv']!.rate, closeTo(940, 1e-9));
        expect(result.board.allFromSnapshot, isTrue);
        expect(result.board.overallStatus, 'stale_snapshot');
        expect(result.board.currencyStatus['VES']!.status, 'stale_snapshot');
        expect(result.board.tierSummary['snapshot'], greaterThanOrEqualTo(1));
      },
    );
  });

  group('v2.0 · snapshotEntryFor (rate_history · emergencia ≤ 7 días)', () {
    test('punto fresco → entrada stale_snapshot del libro', () {
      final entry = snapshotEntryFor(
        [
          const SnapshotPoint(sourceId: 'brl-br', day: '2026-12-10', rate: 5.2),
          const SnapshotPoint(sourceId: 'brl-br', day: '2026-12-17', rate: 5.4),
        ],
        'brl-br',
        now: now,
      );
      expect(entry, isNotNull);
      expect(entry!.rate, closeTo(5.4, 1e-9));
      expect(entry.status, 'stale_snapshot');
      expect(entry.provider, 'hive:snapshots');
      expect(entry.isSnapshotFallback, isTrue);
    });

    test('más de 7 días o sin puntos → null (la app no inventa cifras)', () {
      expect(
        snapshotEntryFor(
          [
            const SnapshotPoint(
              sourceId: 'brl-br',
              day: '2026-12-01',
              rate: 5.2,
            ),
          ],
          'brl-br',
          now: now,
        ),
        isNull,
      );
      expect(snapshotEntryFor(const [], 'brl-br', now: now), isNull);
      expect(
        snapshotEntryFor(
          [const SnapshotPoint(sourceId: 'brl-br', day: 'fecha-rota', rate: 5)],
          'brl-br',
          now: now,
        ),
        isNull,
      );
    });
  });

  group('v2.0 · Regla 1 · usdDerivedRate (RateContext)', () {
    test('directas, emparejadas y manuales', () {
      final c = ctx({
        'ves-bcv': 50,
        'eur-ves-oficial': 100,
        'cop-trm': 4000,
        'eur-cop': 4400,
        'brl-br': 5,
        'eur-brl': 5.5,
        'eur-manual': 1.1,
        'usdt-ves': 55,
      });
      expect(c.usdDerived('ves-bcv'), closeTo(50, 1e-9));
      expect(c.usdDerived('usdt-ves'), closeTo(55, 1e-9));
      expect(c.usdDerived('eur-ves-oficial'), closeTo(0.5, 1e-9));
      expect(c.usdDerived('eur-cop'), closeTo(4000 / 4400, 1e-9));
      expect(c.usdDerived('eur-brl'), closeTo(5 / 5.5, 1e-9));
      expect(c.usdDerived('eur-manual'), closeTo(1 / 1.1, 1e-9));
      // Familia incompleta → null (no se mezclan fuentes de mercados distintos).
      expect(
        ctx({'eur-ves-oficial': 100}).usdDerived('eur-ves-oficial'),
        isNull,
      );
      expect(ctx({'usd': 1}).usdDerived('usd'), 1);
    });
  });

  group('v2.0 · Regla 2 · cruces oficial-referenciales (puente USD)', () {
    test('fórmula y denominación estricta', () {
      final c = ctx({'ves-bcv': 50, 'cop-trm': 4000});
      final cross = c.referentialCross(Currency.ves, Currency.cop);
      expect(cross, isNotNull);
      expect(cross!.rate, closeTo(80, 1e-9)); // 1 VES = 80 COP
      expect(cross.label, 'Oficial Referencial · puente USD');
      expect(cross.fromSource, 'ves-bcv');
      expect(cross.toSource, 'cop-trm');
      expect(cross.status, RateStatus.ok);
    });

    test('el estatus del cruce es el PEOR de sus operandos (Regla 2.4)', () {
      final c = ctx(
        {'ves-bcv': 50, 'cop-trm': 4000},
        entryStatus: {'cop-trm': 'degraded'},
      );
      expect(
        c.referentialCross(Currency.ves, Currency.cop)!.status,
        RateStatus.degraded,
      );
      final c2 = ctx(
        {'ves-bcv': 50, 'cop-trm': 4000},
        entryStatus: {'ves-bcv': 'ok', 'cop-trm': 'stale_snapshot'},
      );
      expect(
        c2.referentialCross(Currency.ves, Currency.cop)!.status,
        RateStatus.staleSnapshot,
      );
    });

    test(
      'USDT no es bancario y sin insumos no hay cruce (nada se inventa)',
      () {
        final c = ctx({'ves-bcv': 50, 'usdt-ves': 100, 'cop-trm': 4000});
        expect(c.referentialCross(Currency.usdt, Currency.cop), isNull);
        expect(c.referentialCross(Currency.usdt, Currency.ves), isNull);
        // Sin BCV no hay lado VES.
        expect(
          ctx({'cop-trm': 4000}).referentialCross(Currency.ves, Currency.cop),
          isNull,
        );
        // Par igual no es conversión.
        expect(c.referentialCross(Currency.ves, Currency.ves), isNull);
      },
    );

    test('EUR prefiere la arista DIRECTA del BCE (eur-usd)', () {
      final c = ctx({'eur-usd': 0.934, 'ves-bcv': 50});
      final cross = c.referentialCross(Currency.eur, Currency.ves);
      // 1 EUR = unitsPerUSD(VES)/unitsPerUSD(EUR) = 50/0.934.
      expect(cross!.rate, closeTo(50 / 0.934, 1e-9));
      expect(cross.fromSource, 'eur-usd');
    });
  });

  group('v2.0 · Regla 4 · promedios locales (jamás de red)', () {
    test('cop-avg = (TRM + Mercado) / 2, solo operandos vivos', () {
      final store = AppStore.withData(const AppData());
      store.setRateBoard(
        RateBoard(
          sources: {
            'cop-trm': e(4000),
            'cop-market': e(4200),
            'ves-bcv': e(940),
          },
          lastUpdate: now,
          fetchedAt: now,
        ),
      );
      final c = store.contextOf();
      expect(c.rate('cop-avg'), closeTo(4100, 1e-9));
      expect(c.avgCop(), closeTo(4100, 1e-9));
      // Regla 4: con un SOLO operando el promedio devuelve ESE valor (y la
      // UI lo ve como degradado) — igual que el promedio VES de v50.
      final store2 = AppStore.withData(const AppData());
      store2.setRateBoard(
        RateBoard(
          sources: {'cop-trm': e(4000)},
          lastUpdate: now,
          fetchedAt: now,
        ),
      );
      expect(store2.contextOf().avgCop(), closeTo(4000, 1e-9));
      // Sin NINGÚN operando → 0 (el promedio no inventa cifras).
      expect(AppStore.withData(const AppData()).contextOf().avgCop(), 0);
    });

    test('ves-avg default = (Dólar BCV + USDT) / 2 (§4 del spec, con los '
        'puntos del usuario v50)', () {
      final store = AppStore.withData(const AppData());
      store.setRateBoard(
        RateBoard(
          sources: {'ves-bcv': e(940), 'usdt-ves': e(1020)},
          lastUpdate: now,
          fetchedAt: now,
        ),
      );
      expect(store.contextOf().avgVes(), closeTo(980, 1e-9));
    });
  });

  group(
    'v2.0 · RateStatus y modelos (§6, compatibles con respaldos viejos)',
    () {
      test('códigos, severidad, worst y parse tolerante', () {
        expect(RateStatus.staleSnapshot.code, 'stale_snapshot');
        expect(RateStatus.parse('stale_snapshot'), RateStatus.staleSnapshot);
        expect(RateStatus.parse('valor-del-futuro'), RateStatus.degraded);
        expect(RateStatus.parse(null), RateStatus.degraded);
        expect(
          RateStatus.worst([RateStatus.ok, RateStatus.degraded]),
          RateStatus.degraded,
        );
        expect(
          RateStatus.worst([
            RateStatus.degraded,
            RateStatus.unavailable,
            RateStatus.staleSnapshot,
          ]),
          RateStatus.unavailable,
        );
        expect(RateStatus.worst([]), RateStatus.ok);
        expect(
          RateStatus.worst([RateStatus.staleSnapshot, RateStatus.ok]).severity,
          greaterThan(RateStatus.ok.severity),
        );
      });

      test('RateEntry: roundtrip JSON con la trazabilidad completa', () {
        final entry = RateEntry(
          rate: 940,
          updatedAt: now,
          usdDerivedRate: 940,
          tierUsed: 1,
          status: 'ok',
          provider: 'bcv.org.ve',
          origin: 'https://bcv.org.ve',
          isSnapshotFallback: false,
          verification: const VerificationResult(
            warnings: ['publicación con más de 96 h'],
            freshDate: false,
          ),
          notice: 'prueba',
        );
        final back = RateEntry.tryParse(
          Map<String, dynamic>.from(entry.toJson()),
        );
        expect(back, isNotNull);
        expect(back!.provider, 'bcv.org.ve');
        expect(back.tierUsed, 1);
        expect(back.usdDerivedRate, closeTo(940, 1e-9));
        expect(back.verification!.freshDate, isFalse);
        expect(back.verification!.valid, isTrue);
        expect(back.statusParsed, RateStatus.ok);
      });

      test(
        'RateEntry: JSON VIEJO (solo rate/updatedAt) rehidrata con defaults',
        () {
          final old = RateEntry.tryParse({
            'rate': 50,
            'updatedAt': '2026-11-01T10:00:00.000',
          });
          expect(old, isNotNull);
          expect(old!.tierUsed, 0);
          expect(old.status, 'ok');
          expect(old.provider, isEmpty);
          expect(old.isSnapshotFallback, isFalse);
          expect(old.verification, isNull);
          expect(old.usdDerivedRate, isNull);
        },
      );

      test(
        'RateBoard: currencyStatus/overall/tierSummary viajan en el JSON',
        () {
          final bcv = annotateLive(
            e(940),
            sourceId: 'ves-bcv',
            provider: 'bcv.org.ve',
          );
          final board = mergeRegionBlocks(
            [
              (
                <String, RateEntry>{'ves-bcv': bcv},
                <String>[],
                <String>['bcv.org.ve'],
              ),
            ],
            null,
            now: now,
          ).board;
          final back = RateBoard.fromJson(
            Map<String, dynamic>.from(board.toJson()),
          );
          expect(back.overallStatus, board.overallStatus);
          expect(back.currencyStatus['VES']!.provider, 'bcv.org.ve');
          expect(back.currencyStatus['VES']!.tierUsed, 1);
          expect(back.tierSummary['1'], 1);
          expect(back.allFromSnapshot, isFalse);
          // Y el JSON VIEJO (sin campos nuevos) rehidrata sin lanzar.
          final old = RateBoard.fromJson({
            'sources': {
              'ves-bcv': {'rate': 50, 'updatedAt': '2026-11-01T10:00:00.000'},
            },
            'providers': ['dolarapi.com'],
            'degraded': [],
          });
          expect(old.sources['ves-bcv']!.rate, closeTo(50, 1e-9));
          expect(old.currencyStatus, isEmpty);
          expect(old.overallStatus, 'ok');
        },
      );

      test('VerificationResult: JSON tolerante', () {
        const v = VerificationResult(
          positiveFinite: true,
          withinBounds: false,
          jumpCheckPassed: true,
          freshDate: true,
          warnings: ['fuera de rango 2–15'],
        );
        expect(v.valid, isFalse);
        final back = VerificationResult.tryParse(v.toJson());
        expect(back, isNotNull);
        expect(back!.withinBounds, isFalse);
        expect(back.warnings.single, 'fuera de rango 2–15');
        expect(VerificationResult.tryParse('basura'), isNull);
        // Campos ausentes cuentan como true (dato viejo sin verificación).
        expect(VerificationResult.tryParse({})!.valid, isTrue);
      });

      test('CurrencyStatus: roundtrip tolerante', () {
        const cs = CurrencyStatus(
          code: 'VES',
          status: 'degraded',
          sources: ['ves-bcv'],
          provider: 'dolarvzla.com',
          tierUsed: 2,
          notice: 'respaldo',
        );
        final back = CurrencyStatus.tryParse(cs.toJson());
        expect(back.code, 'VES');
        expect(back.status, 'degraded');
        expect(back.parsed, RateStatus.degraded);
        expect(back.tierUsed, 2);
        expect(CurrencyStatus.tryParse(42).code, 'USD');
      });
    },
  );

  group('v2.0 · summarizeBoard (§6 · resume cualquier tablero)', () {
    test('estatus por divisa, peor global, y USD identidad', () {
      final board = summarizeBoard(
        RateBoard(
          sources: {
            'ves-bcv': annotateLive(
              e(940),
              sourceId: 'ves-bcv',
              provider: 'bcv.org.ve',
            ),
            'usdt-ves': annotateLive(
              e(1020),
              sourceId: 'usdt-ves',
              provider: 'binance-p2p',
            ),
            // Degraded:AwesomeAPI respaldando a BRL.
            'brl-br': annotateLive(
              e(5.2),
              sourceId: 'brl-br',
              provider: 'awesomeapi.com.br',
            ),
          },
          lastUpdate: now,
          fetchedAt: now,
        ),
        now: now,
      );
      expect(board.currencyStatus['USD']!.status, 'ok');
      expect(board.currencyStatus['VES']!.status, 'ok');
      expect(board.currencyStatus['USDT']!.status, 'ok');
      expect(board.currencyStatus['BRL']!.status, 'degraded');
      expect(board.currencyStatus['EUR']!.status, 'unavailable');
      // El peor RELEVANTE: entre las divisas CON datos, BRL está degraded
      // (EUR vacía lo dice su propio estatus, no el global).
      expect(board.overallStatus, 'degraded');
      expect(board.tierSummary['1'], 1); // ves-bcv (BCV, Capa 1)
      expect(board.tierSummary['2'], 2); // usdt-ves (P2P) + brl-br (respaldo)
    });

    test('tablero vacío → unavailable y sin allFromSnapshot', () {
      final board = summarizeBoard(RateBoard.empty(), now: now);
      expect(board.overallStatus, 'unavailable');
      expect(board.allFromSnapshot, isFalse);
      expect(board.currencyStatus['VES']!.status, 'unavailable');
    });

    test('tablero PARCIAL: overall = peor entre divisas CON datos (§6)', () {
      // Solo VES viva: EUR/COP/etc. dicen «unavailable» en su propio
      // estatus, pero el tablero no es un desastre — VES está ok.
      final board = summarizeBoard(
        RateBoard(
          sources: {
            'ves-bcv': annotateLive(
              e(940),
              sourceId: 'ves-bcv',
              provider: 'bcv.org.ve',
            ),
          },
          lastUpdate: now,
          fetchedAt: now,
        ),
        now: now,
      );
      expect(board.currencyStatus['VES']!.status, 'ok');
      expect(board.currencyStatus['EUR']!.status, 'unavailable');
      expect(board.overallStatus, 'ok');
    });
  });

  group('v2.0 · resolveEur con la arista BCE (eur-usd)', () {
    test('la arista DIRECTA USD→EUR del BCE resuelve sin pareja', () {
      final c = ctx({'eur-usd': 0.934}, selected: {Currency.eur: 'eur-usd'});
      final eur = c.resolveEur();
      expect(eur, isNotNull);
      expect(eur!.eurPerUSD, closeTo(0.934, 1e-9));
      expect(eur.edge.id, 'eur-usd');
      expect(eur.pairId, 'usd');
      expect(c.unitsPerUSD(Currency.eur), closeTo(0.934, 1e-9));
    });

    test('el plan EUR por BCE pinta la ruta corta (EUR → USD → destino)', () {
      final c = ctx(
        {'eur-usd': 0.934, 'cop-trm': 4000},
        selected: {Currency.eur: 'eur-usd', Currency.cop: 'cop-trm'},
      );
      final p = c.plan(Currency.eur, Currency.cop);
      expect(p, isNotNull);
      expect(p!.rate, closeTo(4000 / 0.934, 1e-9));
      expect(p.path, [Currency.eur, Currency.usd, Currency.cop]);
      // Sin bandera repetida.
      expect(p.path.toSet().length, p.path.length);
    });

    test('la familia emparejada sigue mandando cuando no hay BCE', () {
      final c = ctx({'eur-ves-oficial': 100, 'ves-bcv': 50});
      final eur = c.resolveEur();
      expect(eur!.eurPerUSD, closeTo(0.5, 1e-9));
      expect(eur.edge.id, 'eur-ves-oficial');
    });
  });
}
