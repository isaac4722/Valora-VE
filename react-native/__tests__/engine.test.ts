/**
 * Puerto RN · tests del motor de tasas (paridad con currencies_test/v50/v51).
 * Los mismos números que la app Flutter — si esto pasa, el motor es el mismo.
 */
import {
  RateContext,
  AVG_POINT_IDS,
  sourceOf,
  DEFAULT_SOURCE,
} from '../src/core/currencies';

const ctx = (rates: Record<string, number>, extra: Partial<ConstructorParameters<typeof RateContext>[0]> = {}) =>
  new RateContext({
    rates,
    selected: {},
    avgPoints: ['ves-bcv', 'usdt-ves'],
    manualPairs: {},
    ...extra,
  });

describe('puerto del motor · Dólar BCV y USDT (v50)', () => {
  test('plan directo USD → VES por Dólar BCV', () => {
    const c = ctx({ 'ves-bcv': 40, 'usdt-ves': 41 });
    const p = c.plan('USD', 'VES');
    expect(p?.rate).toBe(40);
    expect(p?.direct).toBe(true);
    expect(p?.sourceIds).toEqual(['ves-bcv']);
    expect(c.convert(2, 'USD', 'VES')).toBe(80);
  });

  test('inverso VES → USD (1/rate)', () => {
    const c = ctx({ 'ves-bcv': 40 });
    const p = c.plan('VES', 'USD');
    expect(p?.rate).toBeCloseTo(1 / 40, 12);
  });

  test('brecha del mercado: USDT vs BCV', () => {
    const c = ctx({ 'ves-bcv': 40, 'usdt-ves': 44 });
    expect(c.gapPct()).toBeCloseTo(10, 9);
  });

  test('catálogo: sin «Paralelo»; usdt-manual existe como punto del promedio (v53)', () => {
    expect(sourceOf('ves-paralelo')).toBeNull();
    expect(sourceOf('eur-paralelo')).toBeNull();
    expect(AVG_POINT_IDS).toContain('usdt-manual');
    expect(AVG_POINT_IDS).toContain('ves-bcv');
    expect(DEFAULT_SOURCE.VES).toBe('ves-bcv');
  });
});

describe('puerto del motor · Promedio del usuario (v50/v53)', () => {
  test('avgVes: promedia SOLO los puntos vivos', () => {
    const c = ctx(
      { 'ves-bcv': 40, 'usdt-ves': 44, 'ves-manual': 50 },
      { avgPoints: ['ves-bcv', 'usdt-ves'] },
    );
    expect(c.avgVes()).toBe(42);
  });

  test('avgVes: sin puntos vivos devuelve 0 (no inventa cifras)', () => {
    const c = ctx({}, { avgPoints: ['ves-bcv', 'usdt-ves'] });
    expect(c.avgVes()).toBe(0);
  });

  test('parseAvgPoints: default honesto + solo ids válidos', () => {
    expect(RateContext.parseAvgPoints([])).toEqual(['ves-bcv', 'usdt-ves']);
    expect(RateContext.parseAvgPoints(['usdt-manual'])).toEqual(['usdt-manual']);
    expect(RateContext.parseAvgPoints(['ves-avg', 'inventado', 'ves-bcv'])).toEqual([
      'ves-bcv',
    ]);
  });

  test('el promedio es SIEMPRE derivado (activa el cálculo con puntos)', () => {
    const c = ctx(
      { 'ves-bcv': 40, 'usdt-ves': 50 },
      { avgPoints: ['ves-bcv', 'usdt-ves'], selected: { VES: 'ves-avg' } },
    );
    expect(c.activeRate('VES')).toBe(45);
    const p = c.plan('USD', 'VES');
    expect(p?.rate).toBe(45);
    expect(p?.sourceIds).toEqual(['ves-avg']);
  });
});

describe('puerto del motor · pares manuales (v42)', () => {
  test('el par manual MANDA sobre la arista viva (y su inverso se deriva)', () => {
    // La clave del par es «FROM/TO» = unidades de TO por 1 FROM
    // («USD/VES»: 35 = 35 Bs por dólar — la dirección natural).
    const c = ctx(
      { 'ves-bcv': 40, 'usdt-ves': 41 },
      { manualPairs: { 'USD/VES': 35 } },
    );
    const p = c.plan('USD', 'VES');
    expect(p?.rate).toBe(35);
    const inv = c.plan('VES', 'USD');
    expect(inv?.rate).toBeCloseTo(1 / 35, 12);
    // La normalización también respeta el par manual (v42 R-3).
    expect(c.unitsPerUSD('VES')).toBe(35);
  });

  test('un par IGUAL no es conversión (VES → VES jamás)', () => {
    const c = ctx({ 'ves-bcv': 40 });
    expect(c.plan('VES', 'VES')).toBeNull();
  });
});

describe('puerto del motor · puente EUR y vía dólar', () => {
  test('EUR → VES con la arista VES elegida es DIRECTA; el puente de 4 tramos salta a terceros', () => {
    // Con sel(EUR) = eur-ves-oficial, el par EUR→VES tiene arista directa
    // (4 Bs por EUR) y gana (mismo orden del motor original: directa > puente).
    const c = ctx({ 'eur-ves-oficial': 4, 'ves-bcv': 40 });
    const directo = c.plan('EUR', 'VES');
    expect(directo?.rate).toBe(4);
    expect(directo?.direct).toBe(true);
    // EUR → COP (sin arista directa): puente VISIBLE de 4 tramos
    // EUR → Bs (4) → USD (40) → COP (4000): 4000 / (40/4) = 400 COP por EUR.
    const c2 = ctx({ 'eur-ves-oficial': 4, 'ves-bcv': 40, 'cop-trm': 4000 });
    const p = c2.plan('EUR', 'COP');
    expect(p?.rate).toBe(400);
    expect(p?.path).toEqual(['EUR', 'VES', 'USD', 'COP']);
    expect(p?.sourceIds).toEqual(['eur-ves-oficial', 'ves-bcv', 'cop-trm']);
  });

  test('COP → MXN vía dólar (puente invisible)', () => {
    const c = ctx({ 'cop-trm': 4000, 'mxn-banxico': 20 });
    const p = c.plan('COP', 'MXN');
    expect(p?.rate).toBeCloseTo(20 / 4000, 12);
    expect(p?.path).toEqual(['COP', 'USD', 'MXN']);
  });

  test('USDT P2P: la arista usdt-ves resuelve como quote por USD', () => {
    const c = ctx({ 'usdt-ves': 42 });
    const p = c.plan('USDT', 'VES');
    expect(p?.rate).toBe(42);
    const inv = c.plan('VES', 'USDT');
    expect(inv?.rate).toBeCloseTo(1 / 42, 12);
  });
});
