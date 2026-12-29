/// ─── Fase 2 · Núcleo de divisas, tasas y conversor — guardianes ──────────────
/// Blinda las reglas nuevas de la fase: la regla de fin de semana (la tasa
/// del VIERNES manda en sábado/domingo para los oficiales), la tabla única
/// del puente EUR→USD (kEurUsdPairs) y las piezas puras compartidas del
/// motor (diffChangedSources · applyVerification). Los comportamientos
/// previos que la fase conserva (catálogo de 19, verificación §5.2, Reglas
/// 1/2/4) siguen blindados en currencies_test / v2_rates_test.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/board.dart';
import 'package:valorave/data/history_api.dart';
import 'package:valorave/data/provider_rules.dart';
import 'package:valorave/data/rate_history.dart';

RateContext ctx({
  Map<String, double> rates = const {},
  Map<Currency, String> selected = const {},
}) => RateContext(rates: rates, selected: selected);

void main() {
  group('Fase 2 · regla de fin de semana (referenceRateDay)', () {
    test('lunes a viernes: el día de referencia es el mismo día', () {
      // 2026-12-14 es lunes; 2026-12-18 es viernes.
      for (var d = 14; d <= 18; d++) {
        expect(
          referenceRateDay(DateTime(2026, 12, d)),
          DateTime(2026, 12, d),
          reason: '2026-12-$d debe ser su propio día de referencia',
        );
      }
    });

    test('sábado y domingo caen al VIERNES anterior', () {
      expect(referenceRateDay(DateTime(2026, 12, 19)), DateTime(2026, 12, 18));
      expect(referenceRateDay(DateTime(2026, 12, 20)), DateTime(2026, 12, 18));
    });

    test('isOfficialSource: solo la Capa 1 nativa es oficial', () {
      expect(isOfficialSource('ves-bcv'), isTrue);
      expect(isOfficialSource('eur-ves-oficial'), isTrue);
      expect(isOfficialSource('cop-trm'), isTrue);
      expect(isOfficialSource('brl-br'), isTrue);
      expect(isOfficialSource('mxn-banxico'), isTrue);
      expect(isOfficialSource('eur-usd'), isTrue);
      // Mercado/cripto/promedios publican (o derivan) los 7 días.
      expect(isOfficialSource('usdt-ves'), isFalse);
      expect(isOfficialSource('cop-market'), isFalse);
      expect(isOfficialSource('eur-cop'), isFalse);
      expect(isOfficialSource('ves-avg'), isFalse);
    });
  });

  group('Fase 2 · appendSnapshots con la regla del finde', () {
    test('el OFICIAL vivo del sábado se sella bajo el VIERNES', () {
      final store = <SnapshotPoint>[];
      final sabado = DateTime(2026, 12, 19, 11);
      final board = RateBoard(
        sources: {
          'ves-bcv': RateEntry(rate: 39.5, updatedAt: sabado), // oficial
          'usdt-ves': RateEntry(rate: 44.2, updatedAt: sabado), // mercado
        },
      );
      appendSnapshots(store, board, now: sabado);
      final bcv = store.singleWhere((p) => p.sourceId == 'ves-bcv');
      expect(bcv.day, '2026-12-18'); // viernes: la tasa del finde ES esa
      final usdt = store.singleWhere((p) => p.sourceId == 'usdt-ves');
      expect(usdt.day, '2026-12-19'); // el mercado publica los 7 días
    });

    test('domingo re-sella el MISMO viernes (dedupe, un punto por día)', () {
      final store = <SnapshotPoint>[];
      final sabado = DateTime(2026, 12, 19, 11);
      final domingo = DateTime(2026, 12, 20, 10);
      final board = RateBoard(
        sources: {'ves-bcv': RateEntry(rate: 39.5, updatedAt: sabado)},
      );
      appendSnapshots(store, board, now: sabado);
      appendSnapshots(store, board, now: domingo);
      final bcv = store.where((p) => p.sourceId == 'ves-bcv').toList();
      expect(bcv.length, 1);
      expect(bcv.single.day, '2026-12-18');
    });

    test('la copia de respaldo del viernes SIGUE sin escribirse (v61)', () {
      final store = <SnapshotPoint>[];
      final sabado = DateTime(2026, 12, 19, 11);
      final board = RateBoard(
        sources: {
          'ves-bcv': RateEntry(
            rate: 39.5,
            updatedAt: DateTime(2026, 12, 18, 15),
            isSnapshotFallback: true,
          ),
        },
      );
      appendSnapshots(store, board, now: sabado);
      expect(store, isEmpty);
    });
  });

  group('Fase 2 · rateOn consulta con el día de referencia', () {
    test('oficial en sábado → pide y responde el VIERNES', () async {
      String? pedida;
      final p = await rateOn(
        'ves-bcv',
        '2026-12-19', // sábado
        preferLocal: true,
        localFallback: (id, date) {
          pedida = date;
          return HistPoint(date: date, rate: 39.5);
        },
      );
      expect(pedida, '2026-12-18'); // viernes
      expect(p?.rate, 39.5);
      expect(p?.date, '2026-12-18');
    });

    test('mercado en sábado → consulta su fecha tal cual', () async {
      String? pedida;
      await rateOn(
        'usdt-ves',
        '2026-12-19',
        preferLocal: true,
        localFallback: (id, date) {
          pedida = date;
          return null;
        },
      );
      expect(pedida, '2026-12-19'); // publica los 7 días
    });
  });

  group('Fase 2 · tabla única del puente EUR→USD (kEurUsdPairs)', () {
    test('la tabla declara las tres familias oficiales', () {
      expect(kEurUsdPairs['eur-ves-oficial'], 'ves-bcv');
      expect(kEurUsdPairs['eur-cop'], 'cop-trm');
      expect(kEurUsdPairs['eur-brl'], 'brl-br');
      expect(kEurUsdPairs.containsKey('eur-usd'), isFalse); // sin pareja: BCE
    });

    test('usdDerived y resolveEur derivan con la MISMA tabla', () {
      final c = ctx(
        rates: {'eur-ves-oficial': 44, 'ves-bcv': 40},
        selected: {Currency.eur: 'eur-ves-oficial', Currency.ves: 'ves-bcv'},
      );
      // Regla 1: usdDerived(eur) = ves-bcv / eur-ves = 40/44 EUR por USD.
      expect(c.usdDerived('eur-ves-oficial'), closeTo(40 / 44, 1e-9));
      // El puente resuelve la misma cifra con el mismo par.
      final eur = c.resolveEur();
      expect(eur, isNotNull);
      expect(eur!.eurPerUSD, closeTo(40 / 44, 1e-9));
      expect(eur.edge.id, 'eur-ves-oficial');
      expect(eur.pairId, 'ves-bcv');
    });

    test('el referencial oficial cruza por el mismo puente (Regla 2)', () {
      final c = ctx(
        rates: {'ves-bcv': 40, 'eur-usd': 0.9},
        selected: {Currency.ves: 'ves-bcv', Currency.eur: 'eur-usd'},
      );
      // EUR prefiere la arista DIRECTA del BCE (0,9 EUR/USD).
      final cross = c.referentialCross(Currency.eur, Currency.ves);
      expect(cross, isNotNull);
      expect(cross!.rate, closeTo(40 / 0.9, 1e-9));
      expect(cross.fromSource, 'eur-usd');
      expect(cross.toSource, 'ves-bcv');
    });
  });

  group('Fase 2 · regla país (punto único kCountryUtilities)', () {
    test('Cashea y el ticker EUR son de Venezuela; nadie más los tiene', () {
      expect(countryHas(Country.VE, CountryUtility.cashea), isTrue);
      expect(countryHas(Country.VE, CountryUtility.eurOficialTicker), isTrue);
      for (final c in [Country.CO, Country.BR, Country.MX, Country.US]) {
        expect(countryHas(c, CountryUtility.cashea), isFalse);
        expect(countryHas(c, CountryUtility.eurOficialTicker), isFalse);
      }
    });

    test('las divisas siguen siendo GLOBALES (no viven en el registro)', () {
      expect(CountryX.from('CO').currency, Currency.cop);
      expect(
        CountryX.from('VE').featured,
        containsAll(['ves-bcv', 'usdt-ves']),
      );
      expect(CountryX.from(null), Country.VE); // default honesto
    });
  });

  group('Fase 2 · piezas puras compartidas del motor', () {
    test('diffChangedSources: nuevas, movidas > épsilon y desaparecidas', () {
      RateEntry e(double r) => RateEntry(rate: r, updatedAt: DateTime(2026));
      final prev = {'ves-bcv': e(40), 'usdt-ves': e(45), 'cop-trm': e(4000)};
      final next = {
        'ves-bcv': e(40.0001), // dentro del épsilon: no cambia
        'usdt-ves': e(46), // movida
        'eur-usd': e(0.9), // nueva
        // cop-trm desapareció
      };
      final changed = diffChangedSources(prev, next);
      expect(changed, containsAll(['usdt-ves', 'eur-usd', 'cop-trm']));
      expect(changed, isNot(contains('ves-bcv')));
    });

    test('diffChangedSources: tablero anterior vacío → todo es nuevo', () {
      final next = {'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026))};
      expect(diffChangedSources(const {}, next), ['ves-bcv']);
    });

    test('applyVerification: fresca viaja limpio, vieja degrada con aviso', () {
      final e = RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 18));
      final fresca = applyVerification(
        e,
        const VerificationResult(
          positiveFinite: true,
          withinBounds: true,
          jumpCheckPassed: true,
          freshDate: true,
        ),
      );
      expect(fresca.status, 'ok');
      expect(fresca.verification?.freshDate, isTrue);
      final vieja = applyVerification(
        e,
        const VerificationResult(
          positiveFinite: true,
          withinBounds: true,
          jumpCheckPassed: true,
          freshDate: false,
        ),
      );
      expect(vieja.status, 'degraded');
      expect(vieja.notice, 'fecha poco fresca');
    });
  });

  // E5 (Sprint 2 · Informe 2): el histórico cancela la petición HTTP al
  // vencer el timeout (patrón board.dart v23.3 P2-1 / v72 GF-A13) — antes
  // el `.timeout` pelado dejaba la consulta viva en segundo plano.
  group('E5 · histórico: la petición de fondo se CANCELA al timeout', () {
    test(
      'timeout vencido → CancelToken cancelado y error controlado (sin dato)',
      () async {
        final original = historyDio.httpClientAdapter;
        final cuelga = _ServidorCuelga();
        historyDio.httpClientAdapter = cuelga;
        addTearDown(() => historyDio.httpClientAdapter = original);

        // ve.dolarapi.com colgado: el timeout de la regla (7 s) vence y el
        // error es controlado («timeout host» — el Conversor cae a «sin
        // dato» sin excepción no controlada).
        await expectLater(
          veHistory(eur: false, paralelo: false, days: 5),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'mensaje',
              contains('timeout'),
            ),
          ),
        );

        // La petición fantasma MUERE: el transporte vio el CancelToken
        // cancelarse justo al vencer el timeout (nada vivo en 2º plano).
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(
          cuelga.cancelado,
          isTrue,
          reason:
              'la petición HTTP debe abortarse al vencer el timeout (E5: '
              'CancelToken, patrón board.dart)',
        );
      },
    );
  });
}

/// Transporte que CUELGA (servidor que jamás responde). Honra la
/// cancelación como el adaptador real de dio: cuando el CancelToken de la
/// petición se cancela, `cancelFuture` se resuelve y el transporte corta.
class _ServidorCuelga implements HttpClientAdapter {
  bool cancelado = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    final c = Completer<ResponseBody>();
    cancelFuture?.then((_) {
      cancelado = true;
      if (!c.isCompleted) {
        c.completeError(
          DioException(
            requestOptions: options,
            type: DioExceptionType.cancel,
            error: 'petición cancelada',
          ),
        );
      }
    });
    return c.future;
  }

  @override
  void close({bool force = false}) {}
}
