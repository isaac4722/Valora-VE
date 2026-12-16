/**
 * ─── ValoraVE · Formato es-VE (puerto RN de lib/core/fmt.dart) ────────────
 * «1.234,56» — punto de miles, coma decimal. COP 0 decimales.
 * Parsers tolerantes que aceptan «1.234,56», «1234.56», «$915,38», «Bs. 40».
 */

import { CurrencyCode, currencyDecimals, currencySymbol } from './currencies';

/** Número es-VE: 1.234,56 (negativos con − inicial). */
export function fmtNum(v: number, decimals = 2): string {
  if (!isFinite(v) || isNaN(v)) return '—';
  const dec = Math.min(Math.max(decimals, 0), 6);
  const abs = Math.abs(v);
  const fixed = abs.toFixed(dec);
  const dot = fixed.indexOf('.');
  const int = dot < 0 ? fixed : fixed.slice(0, dot);
  const frac = dot < 0 ? '' : fixed.slice(dot + 1);
  const intGrouped = int.replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  const s = frac.length > 0 ? `${intGrouped},${frac}` : intGrouped;
  return v < 0 ? `−${s}` : s;
}

/** Decimales inteligentes (<1 → 4, <100 → 2, sino moneda; COP 0). */
export function smartDecimals(v: number, c: CurrencyCode): number {
  if (c === 'COP') return 0;
  const abs = Math.abs(v);
  if (abs > 0 && abs < 1) return 4;
  return currencyDecimals(c);
}

/** Monto de divisa con símbolo SIEMPRE después del número (orden del dueño). */
export function fmtCurrency(v: number, c: CurrencyCode, withCode = false): string {
  const dec = smartDecimals(v, c);
  const n = fmtNum(v, dec);
  const sym = withCode ? c : currencySymbol(c);
  return `${n} ${sym}`;
}

/** fmtMoney formatea tal cual sin símbolo. */
export function fmtMoney(v: number, c: CurrencyCode): string {
  return fmtNum(v, smartDecimals(v, c));
}

/** USD explícito. */
export function fmtUSD(v: number): string {
  return fmtCurrency(v, 'USD');
}

/** Bs explícito. */
export function fmtBS(v: number): string {
  return fmtCurrency(v, 'VES');
}

/** Tasa: ≥100 → 2 dec · ≥1 → 4 dec · <1 → 6 dec. */
export function fmtRate(v: number): string {
  if (!isFinite(v) || isNaN(v)) return '—';
  const a = Math.abs(v);
  const dec = a >= 100 ? 2 : a >= 1 ? 4 : 6;
  return fmtNum(v, dec);
}

/** Tasa EUR: siempre 4 decimales (§3.3). */
export function fmtEurRate(v: number): string {
  return fmtNum(v, 4);
}

/** «Completo»: todos los decimales REALES (máx 6), sin ceros de relleno. */
export function fmtNumFull(v: number): string {
  let s = fmtNum(v, 6);
  if (s.includes(',')) {
    s = s.replace(/0+$/, '').replace(/,$/, '');
  }
  return s;
}

/** Precisión elegida por el usuario (clamp 2..6; 6 = sin relleno). */
export function fmtRatePrecise(v: number, precision: number): string {
  const dec = Math.min(Math.max(precision, 2), 6);
  if (dec >= 6) return fmtNumFull(v);
  return fmtNum(v, dec);
}

/** Porcentaje con signo: «+2,1 %». */
export function fmtPct(v: number, decimals = 1, forceSign = false): string {
  const s = fmtNum(Math.abs(v), decimals);
  const sign = v > 0 ? '+' : v < 0 ? '−' : forceSign ? '+' : '';
  return `${sign}${s} %`;
}

const MESES_CORTOS = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const DIAS = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

/** «02-feb-2026» (estilo del web es-VE). */
export function fmtDate(d: Date): string {
  const p2 = (n: number) => String(n).padStart(2, '0');
  return `${p2(d.getDate())}-${MESES_CORTOS[d.getMonth()]}-${d.getFullYear()}`;
}

/** «02-feb-2026 14:30». */
export function fmtDateTime(d: Date): string {
  const p2 = (n: number) => String(n).padStart(2, '0');
  return `${fmtDate(d)} ${p2(d.getHours())}:${p2(d.getMinutes())}`;
}

/** Fecha larga: «sábado, 6 de septiembre de 2026». */
export function fmtDateLong(d: Date): string {
  return `${DIAS[(d.getDay() + 6) % 7]}, ${d.getDate()} de ${MESES[d.getMonth()]} de ${d.getFullYear()}`;
}

/** Saludo por hora. */
export function saludo(d: Date): string {
  if (d.getHours() < 12) return 'Buenos días';
  if (d.getHours() < 19) return 'Buenas tardes';
  return 'Buenas noches';
}

/** «hace instantes / hace X min / hace X h / hace X d». */
export function timeAgo(then: Date, now: Date = new Date()): string {
  const ms = now.getTime() - then.getTime();
  const min = Math.floor(ms / 60000);
  if (min < 1) return 'hace instantes';
  if (min < 60) return `hace ${min} min`;
  const h = Math.floor(min / 60);
  if (h < 24) return `hace ${h} h`;
  const d = Math.floor(h / 24);
  if (d < 30) return `hace ${d} d`;
  return fmtDate(then);
}

/**
 * Acepta «1.234,56», «1234.56», «1 234», «$915,38», «Bs. 40», «-5%».
 * Devuelve null si no hay cifra interpretable.
 */
export function parseLocaleNum(raw: string | null | undefined): number | null {
  if (raw == null) return null;
  let s = raw.trim();
  if (s.length === 0) return null;
  s = s.replace(/[\s\u00A0]/g, '');
  s = s.replace(/[^0-9.,\u2212\-+]/g, ''); // deja el $ fuera
  s = s.replace(/^[.,]+/, ''); // «Bs. 40» → «40»
  if (s.length === 0) return null;
  // Detección de separador decimal: la ÚLTIMA coma o punto gana.
  const lastComma = s.lastIndexOf(',');
  const lastDot = s.lastIndexOf('.');
  let normalized: string;
  if (lastComma > lastDot) {
    // coma decimal: quita puntos de miles y cambia coma por punto.
    normalized = s.split('.').join('').replace(',', '.');
  } else if (lastDot > lastComma) {
    const decimals = s.length - lastDot - 1;
    // v19.6 (bug del dueño): sin coma en el texto, un punto con 3+
    // dígitos detrás es MILES («4.0000» = 40000, no 4), salvo cero
    // inicial («0.0001» es una tasa chiquita, no 1).
    const intPart = s.slice(0, lastDot).replace(/[^0-9]/g, '');
    const intIsZero = /^0*$/.test(intPart);
    const isThousandSep = lastDot > 0 && decimals >= 3 && !s.includes(',') && !intIsZero;
    if (lastComma >= 0) {
      normalized = s.split('.').join('').replace(',', '.');
    } else if (isThousandSep) {
      normalized = s.split('.').join('');
    } else {
      normalized = s; // punto decimal
    }
  } else {
    normalized = s;
  }
  normalized = normalized.replace(/\u2212/g, '-');
  const n = Number.parseFloat(normalized);
  return isNaN(n) ? null : n;
}

/** Parser de fecha ISO local (YYYY-MM-DD) o ISO completo; null si inválida. */
export function parseDateField(v: unknown): Date | null {
  if (v instanceof Date) return v;
  if (typeof v !== 'string' || v.length === 0) return null;
  const d = new Date(v);
  return isNaN(d.getTime()) ? null : d;
}
