/**
 * ─── ValoraVE · Store offline-first (zustand + AsyncStorage) ───────────────
 * El estado de la app en el teléfono: tablero de tasas + ajustes + carrito
 * + cuentas + libro de precios. Persistido entero en AsyncStorage (el mismo
 * contrato offline-first de la app Flutter con Hive).
 */

import { create } from 'zustand';
import AsyncStorage from '@react-native-async-storage/async-storage';
import {
  CurrencyCode,
  RateContext,
  validSourceId,
  DEFAULT_SOURCE,
} from '../core/currencies';
import {
  CartItem,
  PayAccount,
  makeAccount,
  accountMissingFields,
} from '../core/models';

export interface RateEntry {
  rate: number;
  /** ISO de la última actualización de la fuente. */
  updatedAt: string | null;
}

export interface Settings {
  country: string;
  /** Fuente elegida por divisa (override del default). */
  sourceByCurrency: Partial<Record<CurrencyCode, string>>;
  /** v50: puntos del promedio del usuario. */
  avgPoints: string[];
  manualRates: Record<string, number>;
  manualPairs: Record<string, number>;
  /** Par del conversor. */
  converterFrom: CurrencyCode;
  converterTo: CurrencyCode;
  /** Divisa de cálculo de la Lista. */
  calcCurrency: CurrencyCode;
  /** Precisión de tasas (clamp 2..6). */
  precision: number;
  theme: 'system' | 'light' | 'dark';
  onboarded: boolean;
}

export interface Budget {
  amount: number;
  currency: CurrencyCode;
}

export interface Product {
  id: string;
  name: string;
  barcode?: string;
  lastPrice?: number;
  lastCurrency?: CurrencyCode;
  store?: string;
}

interface AppState {
  /** Tablero vivo (por id de fuente). */
  board: Record<string, RateEntry>;
  boardFetchedAt: string | null;
  boardProviders: string[];
  settings: Settings;
  cart: CartItem[];
  accounts: PayAccount[];
  products: Product[];
  budget: Budget;
  /** Historial local de snapshots por día (sourceId → día → tasa). */
  snapshots: Record<string, Record<string, number>>;

  // ── Acciones ──
  hydrate: () => Promise<void>;
  setBoard: (
    sources: Record<string, RateEntry>,
    providers: string[],
    fetchedAt: string,
  ) => Promise<void>;
  setSource: (c: CurrencyCode, id: string | null) => Promise<void>;
  setAvgPoints: (ids: string[]) => Promise<void>;
  setManualRate: (id: string, value: number) => Promise<void>;
  setManualPair: (pair: 'USD/VES' | string, value: number | null) => Promise<void>;
  setConverterPair: (from: CurrencyCode, to: CurrencyCode) => Promise<void>;
  setCalcCurrency: (c: CurrencyCode) => Promise<void>;
  setCountry: (c: string) => Promise<void>;
  setPrecision: (p: number) => Promise<void>;
  setTheme: (t: Settings['theme']) => Promise<void>;
  setBudget: (amount: number, currency: CurrencyCode) => Promise<void>;
  addToCart: (item: CartItem) => Promise<void>;
  updateCartItem: (id: string, patch: Partial<CartItem>) => Promise<void>;
  removeFromCart: (id: string) => Promise<void>;
  clearCart: () => Promise<void>;
  addAccount: (a: PayAccount) => Promise<void>;
  removeAccount: (id: string) => Promise<void>;
  setDefaultAccount: (id: string) => Promise<void>;
  upsertProduct: (p: Product) => Promise<void>;
  pushSnapshot: (sourceId: string, day: string, rate: number) => Promise<void>;
  finishOnboarding: () => Promise<void>;
}

const KEY = 'valorave.store.v1';

const DEFAULT_SETTINGS: Settings = {
  country: 'VE',
  sourceByCurrency: {},
  avgPoints: ['ves-bcv', 'usdt-ves'],
  manualRates: {},
  manualPairs: {},
  converterFrom: 'USD',
  converterTo: 'VES',
  calcCurrency: 'VES',
  precision: 4,
  theme: 'system',
  onboarded: false,
};

function defaultAccountPromotion(accounts: PayAccount[]): PayAccount[] {
  if (accounts.some((a) => a.isDefault)) return accounts;
  if (accounts.length === 0) return accounts;
  return accounts.map((a, i) => (i === 0 ? { ...a, isDefault: true } : a));
}

export const useStore = create<AppState>((set, get) => {
  const persist = async () => {
    const s = get();
    try {
      await AsyncStorage.setItem(
        KEY,
        JSON.stringify({
          board: s.board,
          boardFetchedAt: s.boardFetchedAt,
          boardProviders: s.boardProviders,
          settings: s.settings,
          cart: s.cart,
          accounts: s.accounts,
          products: s.products,
          budget: s.budget,
          snapshots: s.snapshots,
        }),
      );
    } catch {
      // Sin disco no explota: la app vive en memoria esta sesión.
    }
  };

  const mut = (fn: () => void) => {
    fn();
    void persist();
  };

  return {
    board: {},
    boardFetchedAt: null,
    boardProviders: [],
    settings: DEFAULT_SETTINGS,
    cart: [],
    accounts: [],
    products: [],
    budget: { amount: 0, currency: 'VES' },
    snapshots: {},

    hydrate: async () => {
      try {
        const raw = await AsyncStorage.getItem(KEY);
        if (!raw) return;
        const d = JSON.parse(raw) as Partial<AppState>;
        set({
          board: d.board ?? {},
          boardFetchedAt: d.boardFetchedAt ?? null,
          boardProviders: d.boardProviders ?? [],
          settings: { ...DEFAULT_SETTINGS, ...d.settings },
          cart: d.cart ?? [],
          accounts: d.accounts ?? [],
          products: d.products ?? [],
          budget: d.budget ?? { amount: 0, currency: 'VES' },
          snapshots: d.snapshots ?? {},
        });
      } catch {
        // Un respaldo corrupto no tumba la app: nace limpia.
      }
    },

    setBoard: async (sources, providers, fetchedAt) => {
      mut(() => {
        set({
          board: { ...get().board, ...sources },
          boardProviders: providers,
          boardFetchedAt: fetchedAt,
        });
      });
    },

    setSource: async (c, id) => {
      mut(() => {
        const cur = get().settings.sourceByCurrency;
        const next = { ...cur };
        if (id == null || id === DEFAULT_SOURCE[c]) {
          delete next[c];
        } else {
          next[c] = validSourceId(c, id);
        }
        set({ settings: { ...get().settings, sourceByCurrency: next } });
      });
    },

    setAvgPoints: async (ids) => {
      mut(() => {
        set({
          settings: {
            ...get().settings,
            avgPoints: ids.length > 0 ? ids : ['ves-bcv', 'usdt-ves'],
          },
        });
      });
    },

    setManualRate: async (id, value) => {
      mut(() => {
        const mr = { ...get().settings.manualRates };
        if (value > 0) mr[id] = value;
        else delete mr[id];
        set({ settings: { ...get().settings, manualRates: mr } });
      });
    },

    setManualPair: async (pair, value) => {
      mut(() => {
        const mp = { ...get().settings.manualPairs };
        if (value != null && value > 0) mp[pair] = value;
        else delete mp[pair];
        set({ settings: { ...get().settings, manualPairs: mp } });
      });
    },

    setConverterPair: async (from, to) => {
      mut(() => set({ settings: { ...get().settings, converterFrom: from, converterTo: to } }));
    },

    setCalcCurrency: async (c) => {
      mut(() => set({ settings: { ...get().settings, calcCurrency: c } }));
    },

    setCountry: async (c) => {
      mut(() => set({ settings: { ...get().settings, country: c } }));
    },

    setPrecision: async (p) => {
      mut(() => set({
        settings: {
          ...get().settings,
          precision: Math.min(Math.max(Math.round(p), 2), 6),
        },
      }));
    },

    setTheme: async (t) => {
      mut(() => set({ settings: { ...get().settings, theme: t } }));
    },

    setBudget: async (amount, currency) => {
      mut(() => set({ budget: { amount, currency } }));
    },

    addToCart: async (item) => {
      mut(() => set({ cart: [...get().cart, item] }));
    },

    updateCartItem: async (id, patch) => {
      mut(() =>
        set({ cart: get().cart.map((it) => (it.id === id ? { ...it, ...patch } : it)) }),
      );
    },

    removeFromCart: async (id) => {
      mut(() => set({ cart: get().cart.filter((it) => it.id !== id) }));
    },

    clearCart: async () => {
      mut(() => set({ cart: [] }));
    },

    addAccount: async (a) => {
      mut(() => {
        const cuentas = get().accounts;
        const completa = accountMissingFields(a).length === 0;
        if (!completa) return;
        const primera = cuentas.length === 0;
        set({
          accounts: [
            ...cuentas.map((x) => (x.isDefault && primera ? { ...x, isDefault: false } : x)),
            primera ? { ...a, isDefault: true } : a,
          ],
        });
      });
    },

    removeAccount: async (id) => {
      mut(() => {
        const rest = get().accounts.filter((a) => a.id !== id);
        set({ accounts: defaultAccountPromotion(rest) });
      });
    },

    setDefaultAccount: async (id) => {
      mut(() =>
        set({
          accounts: get().accounts.map((a) => ({ ...a, isDefault: a.id === id })),
        }),
      );
    },

    upsertProduct: async (p) => {
      mut(() => {
        const list = get().products;
        const i = list.findIndex((x) => x.id === p.id);
        if (i < 0) {
          set({ products: [...list, p] });
        } else {
          const copy = [...list];
          copy[i] = { ...copy[i]!, ...p };
          set({ products: copy });
        }
      });
    },

    pushSnapshot: async (sourceId, day, rate) => {
      mut(() => {
        const snaps = { ...get().snapshots };
        const serie = { ...(snaps[sourceId] ?? {}) };
        serie[day] = rate;
        snaps[sourceId] = serie;
        set({ snapshots: snaps });
      });
    },

    finishOnboarding: async () => {
      mut(() => set({ settings: { ...get().settings, onboarded: true } }));
    },
  };
});

/** El contexto de tasas RESUELTO para el día a día (vivas + manuales). */
export function rateContextOf(s: {
  board: Record<string, RateEntry>;
  settings: Settings;
}): RateContext {
  const rates: Record<string, number> = {};
  for (const [id, e] of Object.entries(s.board)) {
    if (e.rate > 0) rates[id] = e.rate;
  }
  for (const [id, v] of Object.entries(s.settings.manualRates)) {
    if (v > 0) rates[id] = v;
  }
  return new RateContext({
    rates,
    selected: s.settings.sourceByCurrency,
    avgPoints: s.settings.avgPoints,
    manualPairs: s.settings.manualPairs,
  });
}

export { makeAccount };
