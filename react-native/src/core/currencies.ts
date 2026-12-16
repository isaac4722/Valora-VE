/**
 * ─── ValoraVE · Divisas y motor de tasas (puerto RN de lib/core/currencies.dart) ───
 * Solo las 7 divisas de la app. Sin «Paralelo» (retirada por orden del dueño
 * en v50): la única tasa oficial del bolívar es el Dólar BCV y el mercado
 * vive en la referencia P2P USDT + el Promedio que el usuario arma.
 */

export type CurrencyCode = 'USD' | 'VES' | 'COP' | 'EUR' | 'BRL' | 'MXN' | 'USDT';

export const CURRENCIES: CurrencyCode[] = ['USD', 'VES', 'COP', 'EUR', 'BRL', 'MXN', 'USDT'];

export function currencyFrom(s: string | null | undefined): CurrencyCode {
  const up = (s ?? '').toUpperCase() as CurrencyCode;
  return CURRENCIES.includes(up) ? up : 'USD';
}

export function currencySymbol(c: CurrencyCode): string {
  switch (c) {
    case 'USD': return '$';
    case 'VES': return 'Bs';
    case 'EUR': return '€';
    case 'BRL': return 'R$';
    case 'USDT': return '₮';
    default: return c; // COP y MXN viajan con su código (₮ vive en Inter)
  }
}

export function currencyLabel(c: CurrencyCode): string {
  switch (c) {
    case 'USD': return 'Dólar';
    case 'VES': return 'Bolívar';
    case 'COP': return 'Peso colombiano';
    case 'EUR': return 'Euro';
    case 'BRL': return 'Real';
    case 'MXN': return 'Peso mexicano';
    case 'USDT': return 'Tether';
  }
}

/** Decimales por defecto al mostrar montos (COP 0, resto 2). */
export function currencyDecimals(c: CurrencyCode): number {
  return c === 'COP' ? 0 : 2;
}

/** Orden canónico del foco: VES · USD · EUR · COP · BRL · MXN · USDT. */
export const FOCUS: CurrencyCode[] = ['VES', 'USD', 'EUR', 'COP', 'BRL', 'MXN', 'USDT'];
export const FOCUS_MAIN: CurrencyCode[] = FOCUS.filter((c) => c !== 'USD');

// ─── Países con tablero propio (default VE) ─────────────────────────────────

export type CountryCode = 'VE' | 'CO' | 'BR' | 'MX' | 'US';

export function countryFrom(s: string | null | undefined): CountryCode {
  const up = (s ?? '').toUpperCase();
  return (['VE', 'CO', 'BR', 'MX', 'US'] as const).includes(up as CountryCode)
    ? (up as CountryCode)
    : 'VE';
}

const COUNTRY_CURRENCY: Record<CountryCode, CurrencyCode> = {
  VE: 'VES',
  CO: 'COP',
  BR: 'BRL',
  MX: 'MXN',
  US: 'USD',
};

export function countryCurrency(c: CountryCode): CurrencyCode {
  return COUNTRY_CURRENCY[c];
}

// ─── Fuentes de tasa (catálogo v53) ────────────────────────────────────────

export type SourceCategory = 'official' | 'mixed' | 'parallel' | 'manual';

export const CATEGORY_LABEL: Record<SourceCategory, string> = {
  official: 'Oficial',
  mixed: 'Promedio',
  parallel: 'Mercado',
  manual: 'Manual',
};

export interface RateSource {
  id: string;
  /** Divisa protagonista (a la que pertenece en el selector). */
  currency: CurrencyCode;
  label: string;
  detail: string;
  /** Arista base → quote (p. ej. USD → VES en ves-bcv). */
  base: CurrencyCode;
  quote: CurrencyCode;
  /** live (de red) · derived (ves-avg) · manual (del usuario). */
  live: boolean;
  category: SourceCategory;
}

const src = (
  id: string,
  currency: CurrencyCode,
  label: string,
  detail: string,
  base: CurrencyCode,
  quote: CurrencyCode,
  opts?: Partial<Pick<RateSource, 'live' | 'category'>>,
): RateSource => ({
  id,
  currency,
  label,
  detail,
  base,
  quote,
  live: opts?.live ?? true,
  category: opts?.category ?? 'official',
});

/** Catálogo completo (v50/v53: sin «Paralelo»; usdt-manual es punto elegible). */
export const RATE_SOURCES: RateSource[] = [
  // VES — la única tasa oficial del bolívar es el Dólar BCV.
  src('ves-bcv', 'VES', 'Dólar BCV', 'Oficial · Banco Central de Venezuela', 'USD', 'VES'),
  src('ves-avg', 'VES', 'Promedio', 'Promedia las tasas que elijas', 'USD', 'VES', {
    live: false,
    category: 'mixed',
  }),
  src('ves-manual', 'VES', 'Manual', 'Tu propia tasa en VES por USD', 'USD', 'VES', {
    live: false,
    category: 'manual',
  }),
  // COP
  src('cop-trm', 'COP', 'TRM', 'Superfinanciera', 'USD', 'COP'),
  src('cop-market', 'COP', 'Mercado', 'DolarAPI Colombia', 'USD', 'COP', {
    category: 'parallel',
  }),
  src('cop-manual', 'COP', 'Manual', 'Tu propia tasa en COP por USD', 'USD', 'COP', {
    live: false,
    category: 'manual',
  }),
  // BRL
  src('brl-br', 'BRL', 'Brasil', 'Cotización oficial de Brasil', 'USD', 'BRL'),
  src('brl-manual', 'BRL', 'Manual', 'Tu propia tasa en BRL por USD', 'USD', 'BRL', {
    live: false,
    category: 'manual',
  }),
  // MXN
  src('mxn-banxico', 'MXN', 'Banxico', 'Banco de México', 'USD', 'MXN'),
  src('mxn-manual', 'MXN', 'Manual', 'Tu propia tasa en MXN por USD', 'USD', 'MXN', {
    live: false,
    category: 'manual',
  }),
  // EUR: aristas emparejadas (familia misma fuente).
  src('eur-ves-oficial', 'EUR', 'Oficial a Bs', 'EUR Oficial a Bs · Dólar BCV', 'EUR', 'VES'),
  src('eur-cop', 'EUR', 'a COP', 'EUR a COP · DolarAPI Colombia', 'EUR', 'COP'),
  src('eur-brl', 'EUR', 'a BRL', 'EUR a BRL · Brasil', 'EUR', 'BRL'),
  // USDT: la referencia P2P del mercado venezolano.
  src('usdt-ves', 'USDT', 'USDT', 'Referencia P2P · mercado local', 'USDT', 'VES', {
    category: 'parallel',
  }),
  src('usdt-usd', 'USDT', 'Global', 'Precio global del tether', 'USDT', 'USD', {
    category: 'parallel',
  }),
  src('usdt-manual', 'USDT', 'Manual', 'Tu propia tasa en Bs por USDT', 'USDT', 'VES', {
    live: false,
    category: 'manual',
  }),
  // v42: EUR también tiene su arista manual (completa el puente a mano).
  src('eur-manual', 'EUR', 'Manual', 'Tu propia tasa en USD por EUR', 'EUR', 'USD', {
    live: false,
    category: 'manual',
  }),
];

const BY_ID: Record<string, RateSource> = Object.fromEntries(
  RATE_SOURCES.map((s) => [s.id, s]),
);

export function sourceOf(id: string | null | undefined): RateSource | null {
  if (!id) return null;
  return BY_ID[id] ?? null;
}

export function sourcesFor(c: CurrencyCode): RateSource[] {
  return RATE_SOURCES.filter((s) => s.currency === c);
}

/** Oficiales por defecto (§1.10 DEFAULT_RATE_SOURCE). */
export const DEFAULT_SOURCE: Record<CurrencyCode, string> = {
  USD: 'usd',
  VES: 'ves-bcv',
  COP: 'cop-trm',
  EUR: 'eur-ves-oficial',
  BRL: 'brl-br',
  MXN: 'mxn-banxico',
  USDT: 'usdt-ves',
};

/** ¿El id es válido para esta divisa (con fallback al default)? */
export function validSourceId(c: CurrencyCode, id: string | null): string {
  if (!id) return DEFAULT_SOURCE[c];
  const s = sourceOf(id);
  return s && s.currency === c ? s.id : DEFAULT_SOURCE[c];
}

// ─── Plan y contexto ──────────────────────────────────────────────────────

export interface ConversionPlan {
  rate: number;
  /** Ruta legible (divisas para las banderas). */
  path: CurrencyCode[];
  sourceIds: string[];
  /** true SOLO con arista directa (o par manual). */
  direct: boolean;
}

export interface RateSnapshot {
  /** Tasas por id de fuente (vivas + manuales). */
  rates: Record<string, number>;
  /** Fuente seleccionada por divisa. */
  selected: Partial<Record<CurrencyCode, string>>;
  /** v50: puntos del promedio del usuario (ids de fuentes VES). */
  avgPoints: string[];
  /** v42: tasas manuales de PAR («COP/VES» = 1 COP en VES). */
  manualPairs: Record<string, number>;
}

/** Puntos ELEGIBLES del promedio (v53: usdt-manual visible). */
export const AVG_POINT_IDS = ['ves-bcv', 'usdt-ves', 'ves-manual', 'usdt-manual'];

/**
 * El motor (puerto 1:1 de RateContext). Todas las reglas son las del
 * original: par manual manda, arista directa por selección, puente EUR
 * VISIBLE de 4 tramos, vía dólar para el resto.
 */
export class RateContext {
  readonly rates: Record<string, number>;
  readonly selected: Partial<Record<CurrencyCode, string>>;
  readonly avgPoints: string[];
  readonly manualPairs: Record<string, number>;

  constructor(snap: RateSnapshot) {
    this.rates = snap.rates;
    this.selected = snap.selected;
    this.avgPoints =
      snap.avgPoints.length > 0 ? snap.avgPoints : ['ves-bcv', 'usdt-ves'];
    this.manualPairs = snap.manualPairs;
  }

  /** Tasa manual del par (o su inversa). null = no hay. */
  manualPair(from: CurrencyCode, to: CurrencyCode): number | null {
    if (from === to) return null;
    const d = this.manualPairs[`${from}/${to}`];
    if (d != null && d > 0) return d;
    const i = this.manualPairs[`${to}/${from}`];
    if (i != null && i > 0) return 1 / i;
    return null;
  }

  rate(id: string): number {
    // «ves-avg» es SIEMPRE derivado, nunca de red — el mismo contrato del
    // store de la app Flutter (contextOf inyecta el promedio calculado).
    if (id === 'ves-avg') return this.avgVes();
    return this.rates[id] ?? 0;
  }

  sel(c: CurrencyCode): string {
    return this.selected[c] ?? DEFAULT_SOURCE[c] ?? '';
  }

  /** Tasa activa de la divisa (fuente seleccionada; live/derived/manual). */
  activeRate(c: CurrencyCode): number {
    if (c === 'USD') return 1;
    const id = this.sel(c);
    const def = sourceOf(id);
    if (def && def.category === 'manual') return this.rate(id);
    if (id === 'ves-avg') return this.avgVes();
    return this.rate(id);
  }

  /** ves-avg derivado local: promedio de los puntos VIVOS del usuario. */
  avgVes(): number {
    const vivos = this.avgPoints
      .filter((id) => id !== 'ves-avg' && this.rate(id) > 0)
      .map((id) => this.rate(id));
    if (vivos.length === 0) return 0;
    return vivos.reduce((a, b) => a + b, 0) / vivos.length;
  }

  /** Puntos ELEGIBLES del promedio que parsea un respaldo (v53). */
  static parseAvgPoints(raw: unknown): string[] {
    const list = Array.isArray(raw)
      ? raw.filter((x): x is string => typeof x === 'string')
      : [];
    const valid = AVG_POINT_IDS.filter((id) => list.includes(id));
    return valid.length > 0 ? valid : ['ves-bcv', 'usdt-ves'];
  }

  /** EUR → mejores aristas (familia emparejada de la misma fuente). */
  resolveEur(): { eurPerUSD: number; edge: RateSource; pairId: string } | null {
    const fallbackOrder = ['eur-ves-oficial', 'eur-brl', 'eur-cop', 'eur-manual'];
    const pairSource: Record<string, string> = {
      'eur-ves-oficial': 'ves-bcv',
      'eur-cop': 'cop-trm',
      'eur-brl': 'brl-br',
    };
    for (const id of [this.sel('EUR'), ...fallbackOrder]) {
      const def = sourceOf(id);
      if (!def || def.base !== 'EUR') continue;
      const r = this.rate(def.id);
      if (r <= 0) continue;
      // La manual EUR→USD no necesita pareja: ella ES el puente.
      if (def.quote === 'USD') {
        return { eurPerUSD: r, edge: def, pairId: 'usd' };
      }
      const pairId = pairSource[def.id] ?? this.sel(def.quote);
      const pairDef = sourceOf(pairId);
      if (!pairDef || pairDef.base !== 'USD' || pairDef.quote !== def.quote) {
        continue;
      }
      const q = this.rate(pairDef.id);
      if (q <= 0) continue;
      return { eurPerUSD: q / r, edge: def, pairId: pairDef.id };
    }
    return null;
  }

  /** Unidades de c por 1 USD (recursivo con guard anti-ciclo). */
  unitsPerUSD(c: CurrencyCode, visited: Set<CurrencyCode> = new Set()): number | null {
    if (c === 'USD') return 1;
    if (visited.has(c)) return null;
    visited.add(c);
    // Un par manual con USD manda también en la normalización (v42 R-3).
    const mpDirect = this.manualPair('USD', c);
    if (mpDirect != null && mpDirect > 0) return mpDirect;
    const mpInverse = this.manualPair(c, 'USD');
    if (mpInverse != null && mpInverse > 0) return 1 / mpInverse;
    if (c === 'EUR') return this.resolveEur()?.eurPerUSD ?? null;
    const def = sourceOf(this.sel(c));
    if (!def) return null;
    const r = this.rate(def.id);
    if (r <= 0) return null;
    if (def.id === 'ves-avg') {
      const a = this.avgVes();
      return a > 0 ? a : null;
    }
    if (def.base === 'USD' && def.quote === c) return r;
    const quoteU = this.unitsPerUSD(def.quote, visited);
    if (quoteU == null) return null;
    return quoteU / r;
  }

  /** Plan de conversión from → to con ruta legible. */
  plan(from: CurrencyCode, to: CurrencyCode): ConversionPlan | null {
    if (from === to) return null;
    // 0) Par manual del usuario: manda sobre cualquier arista viva.
    const mp = this.manualPair(from, to);
    if (mp != null) {
      return {
        rate: mp,
        path: [from, to],
        sourceIds: [`${from}/${to}`],
        direct: true,
      };
    }
    // 1) Arista directa por la fuente seleccionada de from/to.
    for (const c of [from, to]) {
      const def = sourceOf(this.sel(c));
      if (!def) continue;
      const r = this.rate(def.id);
      if (r <= 0) continue;
      if (def.base === from && def.quote === to) {
        return { rate: r, path: [from, to], sourceIds: [def.id], direct: true };
      }
      if (def.base === to && def.quote === from) {
        return { rate: 1 / r, path: [from, to], sourceIds: [def.id], direct: true };
      }
    }
    // 2) Puente EUR VISIBLE con ruta de 4 tramos.
    if (from === 'EUR' && to !== 'USD') {
      const eur = this.resolveEur();
      const tU = this.unitsPerUSD(to);
      if (eur && tU != null && tU > 0) {
        return {
          rate: tU / eur.eurPerUSD,
          path:
            eur.edge.quote === 'USD' || eur.edge.quote === to
              ? [from, 'USD', to]
              : [from, eur.edge.quote, 'USD', to],
          sourceIds: [eur.edge.id, eur.pairId, this.sel(to)],
          direct: false,
        };
      }
    }
    if (to === 'EUR' && from !== 'USD') {
      const eur = this.resolveEur();
      const fU = this.unitsPerUSD(from);
      if (eur && fU != null && fU > 0) {
        return {
          rate: eur.eurPerUSD / fU,
          path:
            eur.edge.quote === 'USD' || eur.edge.quote === from
              ? [from, 'USD', to]
              : [from, 'USD', eur.edge.quote, to],
          sourceIds: [this.sel(from), eur.pairId, eur.edge.id],
          direct: false,
        };
      }
    }
    // 3) Vía dólar (puente invisible para no-EUR).
    const fU = this.unitsPerUSD(from);
    const tU = this.unitsPerUSD(to);
    if (fU != null && fU > 0 && tU != null && tU > 0) {
      return {
        rate: tU / fU,
        path: [from, 'USD', to],
        sourceIds: [this.sel(from), this.sel(to)],
        direct: false,
      };
    }
    return null;
  }

  /** Convierte amount from → to con el plan activo (0 si no hay ruta). */
  convert(amount: number, from: CurrencyCode, to: CurrencyCode): number {
    if (amount <= 0 || from === to) return amount;
    const p = this.plan(from, to);
    return p ? amount * p.rate : 0;
  }

  /** Normaliza cualquier monto a USD (rate<=0 → 0). */
  toUSD(amount: number, currency: CurrencyCode): number {
    if (currency === 'USD') return amount;
    const u = this.unitsPerUSD(currency);
    if (u == null || u <= 0) return 0;
    return amount / u;
  }

  /** Brecha del mercado (USDT P2P) vs el Dólar BCV, en %. */
  gapPct(): number | null {
    const b = this.rate('ves-bcv');
    const m = this.rate('usdt-ves');
    if (b <= 0 || m <= 0) return null;
    return (m / b - 1) * 100;
  }
}
