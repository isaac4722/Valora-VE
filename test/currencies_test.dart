/// Tests del motor de divisas (MVP Fase B · §3.2).
/// Aristas directas/inversas/EUR/puente USD/promedio derivado/brecha/rechazo.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/currencies.dart';

RateContext ctx({
  Map<String, double>? rates,
  Map<Currency, String>? selected,
}) => RateContext(rates: rates ?? const {}, selected: selected ?? const {});

void main() {
  group('RateSource · 19 fuentes (v2.0: sin Paralelo VES/EUR · + eur-usd BCE · + cop-avg)', () {
    test('catálogo exacto de fuentes', () {
      expect(RateSource.all.length, 19);
      expect(RateSource.byId['eur-manual']!.category, SourceCategory.manual);
      expect(RateSource.byId['ves-bcv']!.category, SourceCategory.official);
      // v50 (rebranding): «Dólar BCV», nunca «BCV» a secas.
      expect(RateSource.byId['ves-bcv']!.label, 'Dólar BCV');
      // v50: las fuentes «Paralelo» (VES y EUR) se retiraron por orden del
      // dueño — ya no existen en el catálogo.
      expect(RateSource.byId.containsKey('ves-parallel'), isFalse);
      expect(RateSource.byId.containsKey('eur-ves-paralelo'), isFalse);
      expect(RateSource.byId['ves-avg']!.live, isFalse);
      expect(RateSource.byId['ves-manual']!.category, SourceCategory.manual);
      expect(RateSource.sourcesFor(Currency.ves).length, 3);
      // v2.0: COP gana el promedio local (TRM + Mercado)/2 (Regla 4).
      expect(RateSource.sourcesFor(Currency.cop).length, 4);
      expect(RateSource.byId['cop-avg']!.live, isFalse);
      expect(RateSource.byId['cop-avg']!.category, SourceCategory.mixed);
      // v2.0: EUR gana la arista DIRECTA del BCE (USD→EUR, Regla 1).
      expect(RateSource.sourcesFor(Currency.eur).length, 5);
      expect(RateSource.byId['eur-usd']!.category, SourceCategory.official);
      expect(RateSource.byId['eur-usd']!.base, Currency.usd);
      expect(RateSource.byId['eur-usd']!.quote, Currency.eur);
      // v23.2: USDT (P2P + global + manual). v2.0: sello PROPIO — la
      // referencia P2P NO es el paralelo tradicional retirado.
      expect(RateSource.sourcesFor(Currency.usdt).length, 3);
      expect(RateSource.byId['usdt-ves']!.category, SourceCategory.usdt);
      expect(RateSource.byId['usdt-ves']!.base, Currency.usdt);
      expect(RateSource.byId['usdt-ves']!.quote, Currency.ves);
      expect(RateSource.byId['usdt-usd']!.base, Currency.usdt);
      expect(RateSource.byId['usdt-usd']!.quote, Currency.usd);
      expect(RateSource.byId['usdt-usd']!.category, SourceCategory.usdt);
    });

    test('DEFAULT_RATE_SOURCE = v15 oficiales + cripto v23.2', () {
      expect(RateSource.defaultSource[Currency.usd], 'usd');
      expect(RateSource.defaultSource[Currency.ves], 'ves-bcv');
      expect(RateSource.defaultSource[Currency.cop], 'cop-trm');
      expect(RateSource.defaultSource[Currency.eur], 'eur-ves-oficial');
      expect(RateSource.defaultSource[Currency.brl], 'brl-br');
      expect(RateSource.defaultSource[Currency.mxn], 'mxn-banxico');
      expect(RateSource.defaultSource[Currency.usdt], 'usdt-ves');
    });

    test('validSourceId rechaza ids muertos con fallback', () {
      expect(
        RateSource.validSourceId(Currency.ves, 'fuente-inventada'),
        'ves-bcv',
      );
      // v50: «ves-parallel» es un id MUERTO (fuente retirada) → fallback.
      expect(
        RateSource.validSourceId(Currency.ves, 'ves-parallel'),
        'ves-bcv',
      );
      expect(RateSource.validSourceId(Currency.ves, null), 'ves-bcv');
    });

    test('RateSource.of rechaza ids desconocidos', () {
      expect(RateSource.of('no-existe'), isNull);
      expect(RateSource.of('ves-bcv'), isNotNull);
      expect(RateSource.of(null), isNull);
    });
  });

  group('Motor · puente USD', () {
    test('USD↔VES directo con fuente seleccionada', () {
      final c = ctx(
        rates: {'ves-bcv': 40, 'usdt-ves': 45},
        selected: {Currency.ves: 'ves-bcv'},
      );
      expect(c.unitsPerUSD(Currency.usd), 1);
      expect(c.unitsPerUSD(Currency.ves), 40);
      expect(c.convert(10, Currency.usd, Currency.ves), 400);
    });

    test('X↔Y sin arista directa pasa por USD', () {
      // COP 4000/USD · BRL 5/USD → 100 COP = 100/4000*5 BRL = 0.125 BRL
      final c = ctx(
        rates: {'cop-trm': 4000, 'brl-br': 5},
        selected: {Currency.cop: 'cop-trm', Currency.brl: 'brl-br'},
      );
      final plan = c.plan(Currency.cop, Currency.brl)!;
      expect(plan.path, [Currency.cop, Currency.usd, Currency.brl]);
      expect(
        c.convert(100, Currency.cop, Currency.brl),
        closeTo(0.125, 0.0001),
      );
    });

    test('inversa de arista directa (VES→USD)', () {
      final c = ctx(
        rates: {'ves-bcv': 40},
        selected: {Currency.ves: 'ves-bcv'},
      );
      expect(c.convert(400, Currency.ves, Currency.usd), closeTo(10, 0.0001));
    });

    test('ves-avg SIEMPRE derivado local (nunca de red)', () {
      // Aunque «ves-avg» viniera de red, el motor recalcula el promedio de
      // los PUNTOS del usuario (v50: default Dólar BCV + USDT).
      final c = ctx(
        rates: {'ves-bcv': 40, 'usdt-ves': 44, 'ves-avg': 999},
        selected: {Currency.ves: 'ves-avg'},
      );
      expect(c.avgVes(), closeTo(42, 0.0001));
      expect(c.unitsPerUSD(Currency.ves), closeTo(42, 0.0001));
    });

    test('ves-avg promedia SOLO los puntos vivos del usuario', () {
      // Con el default (BCV + USDT) y el USDT caído: promedia los vivos.
      final c = ctx(
        rates: {'ves-bcv': 40},
        selected: {Currency.ves: 'ves-avg'},
      );
      expect(c.avgVes(), 40);
    });

    test('v50 · ves-avg con los puntos QUE EL USUARIO ELIGIÓ', () {
      final c = RateContext(
        rates: const {'ves-bcv': 40, 'usdt-ves': 50, 'ves-manual': 62},
        selected: const {Currency.ves: 'ves-avg'},
        avgPoints: const ['ves-manual', 'usdt-ves'],
      );
      // (62 + 50) / 2 = 56 — el Dólar BCV quedó fuera a propósito.
      expect(c.avgVes(), closeTo(56, 0.0001));
    });

    test('v50 · ves-avg sin puntos vivos devuelve 0 (no inventa)', () {
      final c = RateContext(
        rates: const {'ves-bcv': 40},
        selected: const {Currency.ves: 'ves-avg'},
        avgPoints: const ['usdt-ves'],
      );
      expect(c.avgVes(), 0);
      expect(c.unitsPerUSD(Currency.ves), isNull);
    });
  });

  group('Motor · cripto (v23.2 USDT)', () {
    test('USDT↔Bs arista DIRECTA con la referencia P2P', () {
      final c = ctx(
        rates: {'usdt-ves': 1075.67},
        selected: {Currency.usdt: 'usdt-ves'},
      );
      final plan = c.plan(Currency.usdt, Currency.ves)!;
      expect(plan.direct, isTrue);
      expect(plan.path, [Currency.usdt, Currency.ves]);
      expect(plan.sourceIds, ['usdt-ves']);
      expect(
        c.convert(100, Currency.usdt, Currency.ves),
        closeTo(107567, 0.01),
      );
      expect(
        c.convert(1075.67, Currency.ves, Currency.usdt),
        closeTo(1, 0.0001),
      );
    });

    test('USDT global ↔ USD: 1 USDT = 0.9986 USD', () {
      final c = ctx(
        rates: {'usdt-usd': 0.9986},
        selected: {Currency.usdt: 'usdt-usd'},
      );
      expect(c.unitsPerUSD(Currency.usdt), closeTo(1.0014, 0.0001));
      expect(
        c.convert(100, Currency.usd, Currency.usdt),
        closeTo(100.1406, 0.001),
      );
      final plan = c.plan(Currency.usd, Currency.usdt)!;
      expect(plan.direct, isTrue);
    });

    test('USDT→Bs a través del puente USD si el usuario eligió Global', () {
      final c = ctx(
        rates: {'usdt-usd': 1.0, 'ves-bcv': 1069.74},
        selected: {Currency.usdt: 'usdt-usd', Currency.ves: 'ves-bcv'},
      );
      expect(
        c.convert(1, Currency.usdt, Currency.ves),
        closeTo(1069.74, 0.001),
      );
    });

    test('unitsPerUSD(USDT) con la referencia local en Bs', () {
      // Bs 918.77/USD y Bs 1075.67/USDT → 1 USD = 0.854 USDT.
      final c = ctx(
        rates: {'usdt-ves': 1075.67, 'ves-bcv': 918.77},
        selected: {Currency.usdt: 'usdt-ves', Currency.ves: 'ves-bcv'},
      );
      expect(c.unitsPerUSD(Currency.usdt), closeTo(0.85413, 0.0001));
    });

    test('foco = 7 divisas y parser tolerante de códigos cripto', () {
      expect(CurrencyX.focus.length, 7);
      expect(CurrencyX.from('usdt'), Currency.usdt);
      expect(Currency.usdt.symbol, '₮');
      expect(Currency.usdt.label, 'Tether');
    });
  });

  group('Motor · EUR visible (resolveEur)', () {
    test('EUR→VES usa su arista directa emparejada', () {
      final c = ctx(
        rates: {'eur-ves-oficial': 43.4, 'ves-bcv': 40},
        selected: {Currency.eur: 'eur-ves-oficial', Currency.ves: 'ves-bcv'},
      );
      final plan = c.plan(Currency.eur, Currency.ves)!;
      expect(plan.path, [Currency.eur, Currency.ves]);
      expect(plan.sourceIds, ['eur-ves-oficial']);
      expect(c.convert(1, Currency.eur, Currency.ves), closeTo(43.4, 0.001));
    });

    test('EUR→USD vía par emparejado (oficial↔BCV)', () {
      final c = ctx(
        rates: {'eur-ves-oficial': 43.4, 'ves-bcv': 40},
        selected: {Currency.eur: 'eur-ves-oficial', Currency.ves: 'ves-bcv'},
      );
      // eurPerUSD = 40 / 43.4
      expect(c.resolveEur()!.eurPerUSD, closeTo(40 / 43.4, 0.0001));
    });

    test('familia EUR emparejada: cop↔TRM (v50 sin paralelo↔paralelo)', () {
      final c = ctx(
        rates: {'eur-cop': 4500, 'cop-trm': 4000},
        selected: {Currency.eur: 'eur-cop', Currency.cop: 'cop-trm'},
      );
      expect(c.resolveEur()!.eurPerUSD, closeTo(4000 / 4500, 0.0001));
    });

    test('fallback de aristas EUR cuando la preferida no está viva', () {
      final c = ctx(
        rates: {'eur-brl': 5.4, 'brl-br': 5},
        selected: {Currency.eur: 'eur-ves-oficial', Currency.brl: 'brl-br'},
      );
      // eur-ves-oficial no está en rates → cae a eur-brl
      expect(c.resolveEur()!.edge.id, 'eur-brl');
      expect(c.resolveEur()!.eurPerUSD, closeTo(5 / 5.4, 0.0001));
    });

    test('COP→EUR con ruta EUR visible', () {
      final c = ctx(
        rates: {'cop-trm': 4000, 'eur-cop': 4500, 'cop-market': 4100},
        selected: {Currency.cop: 'cop-market', Currency.eur: 'eur-cop'},
      );
      final plan = c.plan(Currency.cop, Currency.eur);
      expect(plan, isNotNull);
      expect(plan!.rate, greaterThan(0));
    });

    test('ConversionPlan.direct: true solo en arista directa', () {
      // VES→USD con BCV: arista directa (inversa).
      final c1 = ctx(
        rates: {'ves-bcv': 40},
        selected: {Currency.ves: 'ves-bcv'},
      );
      expect(c1.plan(Currency.ves, Currency.usd)!.direct, isTrue);
      expect(c1.plan(Currency.usd, Currency.ves)!.direct, isTrue);
      // COP→BRL: vía dólar → NO directa.
      final c2 = ctx(
        rates: {'cop-trm': 4000, 'brl-br': 5},
        selected: {Currency.cop: 'cop-trm', Currency.brl: 'brl-br'},
      );
      expect(c2.plan(Currency.cop, Currency.brl)!.direct, isFalse);
    });

    test('ruta EUR de 4 tramos COMPLETA (EUR→BRL por VES+USD)', () {
      final c = ctx(
        rates: {'eur-ves-oficial': 43.4, 'ves-bcv': 40, 'brl-br': 5},
        selected: {Currency.eur: 'eur-ves-oficial', Currency.brl: 'brl-br'},
      );
      final plan = c.plan(Currency.eur, Currency.brl)!;
      // 1 EUR = 43.4 Bs → 43.4/40 USD → ×5 BRL = 5.425 BRL.
      expect(plan.rate, closeTo(5.425, 0.001));
      expect(plan.direct, isFalse);
      // La ruta se pinta COMPLETA: EUR → VES → USD → BRL (4 tramos).
      expect(plan.path, [
        Currency.eur,
        Currency.ves,
        Currency.usd,
        Currency.brl,
      ]);
      expect(plan.sourceIds, ['eur-ves-oficial', 'ves-bcv', 'brl-br']);
    });

    test('ruta EUR de 4 tramos inversa (BRL→EUR por USD+VES)', () {
      final c = ctx(
        rates: {'eur-ves-oficial': 43.4, 'ves-bcv': 40, 'brl-br': 5},
        selected: {Currency.eur: 'eur-ves-oficial', Currency.brl: 'brl-br'},
      );
      final plan = c.plan(Currency.brl, Currency.eur)!;
      expect(plan.rate, closeTo(1 / 5.425, 0.001));
      expect(plan.path, [
        Currency.brl,
        Currency.usd,
        Currency.ves,
        Currency.eur,
      ]);
      expect(plan.sourceIds, ['brl-br', 'ves-bcv', 'eur-ves-oficial']);
    });

    test('resolveEur expone pairId del puente (fuente USD emparejada)', () {
      final c = ctx(
        rates: {'eur-ves-oficial': 43.4, 'ves-bcv': 40},
        selected: {Currency.eur: 'eur-ves-oficial', Currency.ves: 'ves-bcv'},
      );
      final eur = c.resolveEur()!;
      expect(eur.pairId, 'ves-bcv');
      expect(eur.edge.id, 'eur-ves-oficial');
    });

    test('recursivo anti-ciclo no cuelga', () {
      final c = ctx(
        rates: {'ves-bcv': 40},
        selected: {Currency.ves: 'ves-bcv'},
      );
      // USD pide unitsPerUSD(ves) que pide unitsPerUSD(usd) → resuelve 40.
      expect(c.unitsPerUSD(Currency.ves), 40);
    });
  });

  group('Motor · rechazos', () {
    test('sin tasas → plan null y convert 0', () {
      final c = ctx();
      expect(c.plan(Currency.usd, Currency.ves), isNull);
      expect(c.convert(10, Currency.usd, Currency.ves), 0);
      expect(c.toUSD(10, Currency.ves), 0);
    });

    test('tasas muertas (≤0) se ignoran', () {
      final c = ctx(
        rates: {'ves-bcv': -5},
        selected: {Currency.ves: 'ves-bcv'},
      );
      expect(c.plan(Currency.usd, Currency.ves), isNull);
    });

    test('from==to → NULL (v19: no existe X→X, no se ofrece 1 a 1)', () {
      final c = ctx(
        rates: {'ves-bcv': 40},
        selected: {Currency.ves: 'ves-bcv'},
      );
      expect(c.plan(Currency.ves, Currency.ves), isNull);
      expect(c.plan(Currency.usd, Currency.usd), isNull);
      // convert() sigue siendo honesto: mismo monto, misma moneda.
      expect(c.convert(100, Currency.ves, Currency.ves), 100);
    });

    test('toUSD con rate<=0 → 0 (nunca divide por cero)', () {
      final c = ctx(rates: {'ves-bcv': 0}, selected: {Currency.ves: 'ves-bcv'});
      expect(c.toUSD(100, Currency.ves), 0);
    });
  });

  group('Brecha y missing', () {
    test('gapPct: la referencia USDT vs el Dólar BCV (v50)', () {
      final c = ctx(
        rates: {'ves-bcv': 40, 'usdt-ves': 45},
        selected: {Currency.ves: 'ves-bcv'},
      );
      expect(c.gapPct(), closeTo(12.5, 0.001));
    });

    test('gapPct null sin ambas fuentes', () {
      final c = ctx(
        rates: {'ves-bcv': 40},
        selected: {Currency.ves: 'ves-bcv'},
      );
      expect(c.gapPct(), isNull);
    });
  });

  group('focusOrder y países', () {
    test('focusOrder respeta preferencia y SIEMPRE devuelve 7 (v23.2)', () {
      final order = CurrencyX.focusOrder(['EUR', 'VES', 'XX', 'ves']);
      expect(order.length, 7);
      expect(order.first, Currency.eur);
      expect(order[1], Currency.ves);
      expect(order.map((c) => c).toSet().length, 7);
      // La cripto entra al final del orden canónico si el usuario no la
      // movió: VES·USD·EUR·COP·BRL·MXN·USDT.
      final canon = CurrencyX.focusOrder(null);
      expect(canon[6], Currency.usdt);
    });

    test('setCountry-estilo: fuente EUR por país', () {
      expect(Country.VE.eurSource, 'eur-ves-oficial');
      expect(Country.CO.eurSource, 'eur-cop');
      expect(Country.BR.eurSource, 'eur-brl');
    });

    test('parsers de enums tolerantes (nunca lanzan)', () {
      expect(CurrencyX.from('VES'), Currency.ves);
      expect(CurrencyX.from('xxx'), Currency.usd);
      expect(CurrencyX.from(null), Currency.usd);
      expect(CountryX.from('CO'), Country.CO);
      expect(CountryX.from('zz'), Country.VE);
    });
  });

  group('v42 · tasas de par y dirección manual', () {
    test('un par manual manda sobre la fuente viva y su inverso se deriva', () {
      final c = RateContext(
        rates: const {'ves-bcv': 100},
        selected: const {Currency.ves: 'ves-bcv'},
        manualPairs: const {'COP/VES': 0.25},
      );
      expect(c.plan(Currency.cop, Currency.ves)!.rate, 0.25);
      expect(c.plan(Currency.ves, Currency.cop)!.rate, 4);
      // Con la manual del par, la arista viva no participa.
      expect(c.plan(Currency.cop, Currency.ves)!.sourceIds, ['COP/VES']);
    });

    test('unitsPerUSD respeta un par manual con USD (misma cifra en Lista)', () {
      final c = RateContext(
        rates: const {'ves-bcv': 100},
        selected: const {Currency.ves: 'ves-bcv'},
        manualPairs: const {'USD/VES': 120},
      );
      expect(c.unitsPerUSD(Currency.ves), 120);
      expect(c.toUSD(240, Currency.ves), 2);
    });

    test('usdt-manual (Bs por USDT) ya no se lee como USD por USDT', () {
      final c = RateContext(
        rates: const {'usdt-manual': 200, 'ves-bcv': 100},
        selected: const {
          Currency.usdt: 'usdt-manual',
          Currency.ves: 'ves-bcv',
        },
      );
      // 1 USDT = 200 Bs y 1 USD = 100 Bs → 1 USD = 0.5 USDT.
      expect(c.plan(Currency.usd, Currency.usdt)!.rate, closeTo(0.5, 1e-9));
    });

    test('eur-manual resuelve el puente EUR sin aristas vivas', () {
      final c = RateContext(
        rates: const {'eur-manual': 1.1},
        selected: const {Currency.eur: 'eur-manual'},
      );
      expect(c.unitsPerUSD(Currency.eur), closeTo(1.1, 1e-9));
      expect(c.plan(Currency.eur, Currency.usd)!.rate, closeTo(1.1, 1e-9));
    });
  });
}
