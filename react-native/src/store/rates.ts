/**
 * ─── ValoraVE · Ingesta del tablero (puerto RN de lib/data/board.dart) ─────
 * DolarAPI VE (USD y EUR oficiales) + respaldo DolarVZLA + CoinGecko para
 * el tether global. El promedio «ves-avg» NUNCA se pide a la red: se
 * deriva local de los puntos del usuario.
 */

import { useStore, type RateEntry } from './useStore';

interface RawEntry {
  rate: number;
  updatedAt: string | null;
}

async function fetchJson(url: string, timeoutMs = 6000): Promise<unknown> {
  const ctrl = new AbortController();
  const t = setTimeout(() => ctrl.abort(), timeoutMs);
  try {
    const res = await fetch(url, {
      signal: ctrl.signal,
      headers: { Accept: 'application/json' },
    });
    if (!res.ok) return null;
    return await res.json();
  } catch {
    return null;
  } finally {
    clearTimeout(t);
  }
}

function entryFromDolarApi(row: Record<string, unknown> | null | undefined): RawEntry | null {
  if (!row) return null;
  const rate = Number(row['promedio']);
  if (!isFinite(rate) || rate <= 0) return null;
  const raw = row['fechaActualizacion'];
  const updatedAt = typeof raw === 'string' ? new Date(raw).toISOString() : null;
  return { rate, updatedAt };
}

/** Descarga el tablero completo y lo persiste (v50: sin «Paralelo»). */
export async function refreshBoard(): Promise<{ errors: string[]; fetchedAt: string | null }> {
  const errors: string[] = [];
  const sources: Record<string, RateEntry> = {};
  const providers = new Set<string>();

  // 1) DolarAPI VE — USD y EUR oficiales.
  const dolares = (await fetchJson('https://ve.dolarapi.com/v1/dolares')) as
    | Record<string, unknown>[]
    | null;
  if (Array.isArray(dolares)) {
    for (const row of dolares) {
      if (String(row['fuente'] ?? '') !== 'oficial') continue; // v50: sin paralelo
      const e = entryFromDolarApi(row);
      if (e) sources['ves-bcv'] = e;
    }
    providers.add('dolarapi.com');
  } else {
    errors.push('ve.dolarapi/dolares sin respuesta');
  }

  const euros = (await fetchJson('https://ve.dolarapi.com/v1/euros')) as
    | Record<string, unknown>[]
    | null;
  if (Array.isArray(euros)) {
    for (const row of euros) {
      if (String(row['fuente'] ?? '') !== 'oficial') continue;
      const e = entryFromDolarApi(row);
      if (e) sources['eur-ves-oficial'] = e;
    }
    providers.add('dolarapi.com');
  }

  // 2) Respaldo VE: DolarVZLA — solo si el oficial no llegó.
  if (!sources['ves-bcv']) {
    const data = (await fetchJson('https://rates.dolarvzla.com/bcv/current.json', 4000)) as
      | Record<string, unknown>
      | null;
    if (data && typeof data['usd'] === 'object' && data['usd'] != null) {
      const usd = data['usd'] as Record<string, unknown>;
      const rate = Number(usd['promedio'] ?? usd['rate']);
      if (isFinite(rate) && rate > 0) {
        sources['ves-bcv'] = { rate, updatedAt: new Date().toISOString() };
        providers.add('dolarvzla.com');
      }
    }
  }

  // 3) Tether global (CoinGecko simple price).
  const cg = (await fetchJson(
    'https://api.coingecko.com/api/v3/simple/price?ids=tether&vs_currencies=usd',
  )) as Record<string, Record<string, number>> | null;
  const tetherUsd = cg?.['tether']?.['usd'];
  if (tetherUsd != null && isFinite(tetherUsd)) {
    sources['usdt-usd'] = {
      rate: tetherUsd,
      updatedAt: new Date().toISOString(),
    };
    providers.add('coingecko.com');
  }

  // 4) COP (TRM de datos.gov.co) — mejor esfuerzo.
  const trm = (await fetchJson(
    'https://www.datos.gov.co/resource/32sa-8pi3.json?$limit=1&$order=vigenciadesde DESC',
  )) as Record<string, unknown>[] | null;
  if (Array.isArray(trm) && trm.length > 0) {
    const row = trm[0]!;
    const rate = Number(row['valor']);
    if (isFinite(rate) && rate > 0) {
      const raw = row['vigenciadesde'];
      sources['cop-trm'] = {
        rate,
        updatedAt: typeof raw === 'string' ? new Date(raw).toISOString() : new Date().toISOString(),
      };
      providers.add('datos.gov.co');
    }
  }

  const fetchedAt = new Date().toISOString();
  if (Object.keys(sources).length > 0) {
    await useStore.getState().setBoard(sources, [...providers], fetchedAt);
    // Snapshot del día para el historial local (fuente por fuente).
    const day = new Date().toISOString().slice(0, 10);
    for (const [id, e] of Object.entries(sources)) {
      await useStore.getState().pushSnapshot(id, day, e.rate);
    }
  }
  return { errors, fetchedAt: Object.keys(sources).length > 0 ? fetchedAt : null };
}
