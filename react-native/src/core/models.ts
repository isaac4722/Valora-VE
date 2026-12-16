/**
 * ─── ValoraVE · Modelos de cuenta y carrito (puerto RN de lib/core/models.dart) ───
 * La calibración de verdad (v50 + v53): el tipo de cobro decide los campos,
 * `dataLines` es la ÚNICA fuente de la fila/copia/mensaje/tarjeta, y la
 * lectura es facilitada (teléfono «0414-123 4567» · RIF para J/G ·
 * pasaporte alfanumérico · CPF/CNPJ de Brasil).
 */

import { CurrencyCode } from './currencies';
import { fmtCurrency, fmtNum } from './fmt';
import { bankWithCode } from './banks';

// ─── Lectura de datos de cobro (v50/v53) ──────────────────────────────────

export function soloDigitos(s: string): string {
  return s.replace(/[^0-9]/g, '');
}

/** Documento venezolano legible: «V12345678» → «V-12.345.678». */
export function fmtDocVe(s: string): string {
  const raw = s.trim().toUpperCase();
  if (raw.length === 0) return '';
  const tipo = raw[0]!;
  const tieneTipo = 'VEJGP'.includes(tipo) && raw.length > 1;
  const digitos = soloDigitos(tieneTipo ? raw.slice(1) : raw);
  if (digitos.length === 0) return tieneTipo ? `${tipo}-` : '';
  const millares = digitos
    .split('')
    .map((d, i) => (i > 0 && (digitos.length - i) % 3 === 0 ? `.${d}` : d))
    .join('');
  return tieneTipo ? `${tipo}-${millares}` : millares;
}

function groupThousands(digits: string): string {
  return digits
    .split('')
    .map((d, i) => (i > 0 && (digits.length - i) % 3 === 0 ? `.${d}` : d))
    .join('');
}

/**
 * Teléfono móvil venezolano legible: «04141234567» → «0414-123 4567»
 * (v53: prefijo + guion + 3 + espacio + 4 — como lo pinta cualquier app
 * bancaria al confirmar la operación).
 */
export function fmtPhoneVe(s: string): string {
  const d = soloDigitos(s);
  if (d.length === 0) return '';
  if (d.length === 11 && d.startsWith('0')) {
    return `${d.slice(0, 4)}-${d.slice(4, 7)} ${d.slice(7)}`;
  }
  if (d.length === 10) {
    return `${d.slice(0, 3)}-${d.slice(3, 6)}-${d.slice(6)}`;
  }
  return d;
}

/** Números de cuenta largos legibles: de 4 en 4 desde la izquierda. */
export function fmtDigits4(s: string): string {
  const d = soloDigitos(s);
  if (d.length < 12) return s.trim();
  return d
    .split('')
    .map((c, i) => (i > 0 && i % 4 === 0 ? ` ${c}` : c))
    .join('');
}

/** Número de cuenta por país (v53: CO también agrupa). */
export function fmtAccountNumber(s: string, country: string): string {
  return ['MX', 'VE', 'US', 'CO'].includes(country) ? fmtDigits4(s) : s.trim();
}

/** Tipos de documento por país (v53: BR CPF · CNPJ). */
export const DOC_TYPES_BY_COUNTRY: Record<string, string[]> = {
  VE: ['V', 'E', 'J', 'G', 'P'],
  CO: ['CC', 'CE', 'NIT', 'TI', 'PA'],
  BR: ['CPF', 'CNPJ'],
};

/** Documento legible del país (v53: pasaporte alfanumérico · BR). */
export function docDisplay(country: string, docType: string, docId: string): string {
  // El pasaporte es alfanumérico («VA123456») — se conserva tal cual.
  if (country === 'VE' && docType === 'P') {
    const alnum = docId.trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
    return alnum.length === 0 ? '' : `P-${alnum}`;
  }
  const digits = soloDigitos(docId);
  if (country === 'VE') {
    if (docType.length > 0 && 'VEJGP'.includes(docType)) {
      return fmtDocVe(`${docType}${digits}`);
    }
    return fmtDocVe(docId);
  }
  if (country === 'CO') {
    const dots = digits.length === 0 ? docId.trim() : groupThousands(digits);
    return docType.length === 0 ? dots : `${docType} ${dots}`;
  }
  if (country === 'BR') {
    // CPF 123.456.789-01 · CNPJ 12.345.678/0001-90.
    if (docType === 'CPF' && digits.length === 11) {
      return `CPF ${digits.slice(0, 3)}.${digits.slice(3, 6)}.${digits.slice(6, 9)}-${digits.slice(9)}`;
    }
    if (docType === 'CNPJ' && digits.length === 14) {
      return `CNPJ ${digits.slice(0, 2)}.${digits.slice(2, 5)}.${digits.slice(5, 8)}/${digits.slice(8, 12)}-${digits.slice(12)}`;
    }
    const grouped = digits.length === 0 ? docId.trim() : groupThousands(digits);
    return docType.length === 0 ? grouped : `${docType} ${grouped}`;
  }
  return docId.trim();
}

// ─── PayAccount (v30 H-43 · el tipo decide los datos) ─────────────────────

export type PayAccountKind = 'pagoMovil' | 'transferencia' | 'zelle';

export const PAY_ACCOUNT_KIND_LABEL: Record<PayAccountKind, string> = {
  pagoMovil: 'Pago Móvil',
  transferencia: 'Transferencia',
  zelle: 'Zelle',
};

export interface PayAccount {
  id: string;
  kind: PayAccountKind;
  bank: string;
  country: string;
  type: 'corriente' | 'ahorro';
  number: string;
  routing: string;
  docId: string;
  docType: string;
  phone: string;
  concept: string;
  label: string;
  holderName: string;
  isDefault: boolean;
}

export function newAccountId(): string {
  return `a${Date.now().toString(36)}${Math.random().toString(36).slice(2, 7)}`;
}

export function makeAccount(partial: Partial<PayAccount>): PayAccount {
  return {
    id: partial.id ?? newAccountId(),
    kind: partial.kind ?? 'pagoMovil',
    bank: partial.bank ?? '',
    country: partial.country ?? 'VE',
    type: partial.type ?? 'corriente',
    number: partial.number ?? '',
    routing: partial.routing ?? '',
    docId: partial.docId ?? '',
    docType: partial.docType ?? '',
    phone: partial.phone ?? '',
    concept: partial.concept ?? '',
    label: partial.label ?? '',
    holderName: partial.holderName ?? '',
    isDefault: partial.isDefault ?? false,
  };
}

export function accountTypeLabel(a: PayAccount): string {
  return a.type === 'ahorro' ? 'Ahorro' : 'Corriente';
}

/** ¿Cobra en bolívares? La hoja de cobro solo arma cobros en Bs. */
export function accountCobraEnBs(a: PayAccount): boolean {
  return a.country === 'VE' && a.kind !== 'zelle';
}

/** v53: el rótulo del documento VE dice lo que ES (RIF para J/G). */
function docLabelVe(docType: string): string {
  if (docType === 'J' || docType === 'G') return 'RIF';
  if (docType === 'P') return 'Doc.';
  return 'C.I';
}

/**
 * Las líneas EXACTAS del tipo: única fuente de verdad de la fila, la
 * copia, el mensaje de cobro y la tarjeta.
 */
export function accountDataLines(a: PayAccount): [string, string][] {
  const lines: [string, string][] = [];
  const push = (label: string, value: string) => {
    if (value.trim().length > 0) lines.push([label, value]);
  };
  switch (a.kind) {
    case 'pagoMovil':
      push('Banco', a.country === 'VE' ? bankWithCode(a.bank) : a.bank);
      push(docLabelVe(a.docType), docDisplay('VE', a.docType, a.docId));
      push('Teléfono', fmtPhoneVe(a.phone));
      push('Concepto', a.concept.trim());
      break;
    case 'transferencia':
      switch (a.country) {
        case 'US':
          push('Banco', a.bank);
          push('Routing', a.routing);
          // v53: sin «Cuenta Corriente» — el tipo no existe en el alta US.
          push('Cuenta', fmtAccountNumber(a.number, 'US'));
          break;
        case 'MX':
          push('Banco', a.bank);
          push('CLABE', fmtAccountNumber(a.number, 'MX'));
          push('RFC', a.docId);
          break;
        case 'CO':
          push('Banco', a.bank);
          push(
            `Cuenta ${accountTypeLabel(a).toLowerCase()}`,
            fmtAccountNumber(a.number, 'CO'),
          );
          push('Cédula', docDisplay('CO', a.docType, a.docId));
          break;
        case 'BR':
          push('Banco', a.bank);
          push('Agência', a.routing);
          push('Cuenta', a.number);
          push(
            a.docType.length === 0 ? 'Documento' : a.docType,
            docDisplay('BR', a.docType, a.docId),
          );
          break;
        default:
          push('Banco', bankWithCode(a.bank));
          push(
            `Cuenta ${accountTypeLabel(a).toLowerCase()}`,
            fmtAccountNumber(a.number, 'VE'),
          );
          push(docLabelVe(a.docType), docDisplay('VE', a.docType, a.docId));
          break;
      }
      break;
    case 'zelle':
      push('Titular', a.holderName.trim());
      push('Zelle', a.phone);
      break;
  }
  return lines;
}

/** Lo que se muestra como título: alias o la identidad natural del tipo. */
export function accountDisplayLabel(a: PayAccount): string {
  const alias = a.label.trim();
  if (alias.length > 0) return alias;
  switch (a.kind) {
    case 'pagoMovil':
      return `${a.bank} · ${PAY_ACCOUNT_KIND_LABEL.pagoMovil}`;
    case 'transferencia':
      return `${a.bank} · ${accountTypeLabel(a)}`;
    case 'zelle':
      return a.holderName.trim().length === 0
        ? PAY_ACCOUNT_KIND_LABEL.zelle
        : `${PAY_ACCOUNT_KIND_LABEL.zelle} · ${a.holderName.trim()}`;
  }
}

/** Validación dura POR TIPO: qué falta para que la cuenta exista. */
export function accountMissingFields(a: PayAccount): string[] {
  const falta: string[] = [];
  const empty = (s: string) => s.trim().length === 0;
  switch (a.kind) {
    case 'pagoMovil':
      if (empty(a.bank)) falta.push('el banco');
      if (empty(a.docId)) falta.push('el tipo y número de documento');
      if (empty(a.phone)) falta.push('el teléfono');
      break;
    case 'transferencia':
      if (empty(a.bank)) falta.push('el banco');
      if (a.country === 'US' && empty(a.routing)) falta.push('el routing (9 dígitos)');
      if (a.country === 'BR' && empty(a.routing)) falta.push('la agência (4 o 5 dígitos)');
      if (empty(a.number)) {
        falta.push(a.country === 'MX' ? 'la CLABE (18 dígitos)' : 'el número de cuenta');
      }
      if (a.country !== 'US' && a.country !== 'MX' && empty(a.docId)) {
        falta.push('el tipo y número de documento');
      }
      break;
    case 'zelle':
      if (empty(a.holderName)) falta.push('el titular');
      if (empty(a.phone)) falta.push('el correo o teléfono de EE. UU.');
      break;
  }
  return falta;
}

/**
 * Avisos SUAVES de datos de cobro (nunca bloquean). v53: prefijo móvil de
 * verdad para VE, pasaporte sin contar dígitos, Brasil agência/CPF/CNPJ.
 */
export function accountSoftWarnings(a: PayAccount): string[] {
  const avisos: string[] = [];
  const digitos = (s: string) => soloDigitos(s).length;
  const cedula = (docId: string, min = 5, max = 9) => {
    if (a.country === 'VE' && a.docType === 'P') return;
    const n = digitos(docId);
    if (docId.length > 0 && (n < min || n > max)) {
      avisos.push(`la cédula tiene ${n} dígitos, no entre ${min} y ${max}`);
    }
  };
  switch (a.kind) {
    case 'transferencia':
      switch (a.country) {
        case 'US': {
          const nRouting = digitos(a.routing);
          if (a.routing.length > 0 && nRouting !== 9) {
            avisos.push(`el routing tiene ${nRouting} dígitos, no 9`);
          }
          const nCuenta = digitos(a.number);
          if (a.number.length > 0 && (nCuenta < 4 || nCuenta > 17)) {
            avisos.push(`la cuenta tiene ${nCuenta} dígitos. Revisa que esté completa`);
          }
          break;
        }
        case 'MX': {
          const nClabe = digitos(a.number);
          if (a.number.length > 0 && nClabe !== 18) {
            avisos.push(`la CLABE tiene ${nClabe} dígitos, no 18`);
          }
          const rfc = a.docId.trim();
          if (rfc.length > 0 && (rfc.length < 12 || rfc.length > 13)) {
            avisos.push(`el RFC tiene ${rfc.length} caracteres, no 12 o 13`);
          }
          break;
        }
        case 'CO': {
          const nCuenta = digitos(a.number);
          if (a.number.length > 0 && (nCuenta < 6 || nCuenta > 17)) {
            avisos.push(`la cuenta tiene ${nCuenta} dígitos. Revisa que esté completa`);
          }
          cedula(a.docId, 6, 10);
          break;
        }
        case 'BR': {
          const nAg = digitos(a.routing);
          if (a.routing.length > 0 && (nAg < 4 || nAg > 5)) {
            avisos.push(`la agência tiene ${nAg} dígitos, no 4 o 5`);
          }
          const nDoc = digitos(a.docId);
          if (a.docId.length > 0 && nDoc !== 11 && nDoc !== 14) {
            avisos.push(`el documento tiene ${nDoc} dígitos (CPF 11 · CNPJ 14)`);
          }
          const nCuenta = digitos(a.number);
          if (a.number.length > 0 && (nCuenta < 4 || nCuenta > 14)) {
            avisos.push(`la cuenta tiene ${nCuenta} dígitos. Revisa que esté completa`);
          }
          break;
        }
        default: {
          const nCuenta = digitos(a.number);
          if (a.number.length > 0 && nCuenta !== 20) {
            avisos.push(
              `la cuenta tiene ${nCuenta} dígitos, no 20. Revisa que esté completa`,
            );
          }
          cedula(a.docId);
          break;
        }
      }
      break;
    case 'pagoMovil': {
      cedula(a.docId);
      const nTel = digitos(a.phone);
      if (a.phone.length > 0 && nTel !== 11) {
        avisos.push(`el teléfono tiene ${nTel} dígitos, no 11. Revisa que esté completo`);
      }
      // v53: prefijo MÓVIL de verdad — un fijo 0212 no recibe Pago Móvil.
      const moviles = ['0412', '0414', '0416', '0424', '0426'];
      if (nTel === 11) {
        const pref = soloDigitos(a.phone).slice(0, 4);
        if (!moviles.includes(pref)) {
          avisos.push(
            `el prefijo ${pref} no es de un móvil (0412 · 0414 · 0416 · 0424 · 0426)`,
          );
        }
      }
      break;
    }
    case 'zelle': {
      const c = a.phone.trim();
      if (c.includes('@')) {
        if (!/@[^.@\s]+\.[^.@\s]+/.test(c)) {
          avisos.push('el correo no tiene dominio completo. Revísalo');
        }
      } else if (c.length > 0) {
        const n = digitos(c);
        if (n !== 10 && n !== 11) {
          avisos.push(`el teléfono de EE. UU. tiene ${n} dígitos, no 10. Revísalo`);
        }
      }
      break;
    }
  }
  return avisos;
}

/** Mensaje de cobro por Pago Móvil (texto plano, sin marcas). */
export function pagoMovilMessage(
  montoBs: number,
  a: PayAccount,
  para?: Date,
): string {
  const p2 = (n: number) => String(n).padStart(2, '0');
  const buf: string[] = [
    `${a.kind === 'transferencia' ? 'Transferencia' : 'Pago Móvil'} · ${fmtNum(montoBs, 2)} Bs`,
  ];
  if (para) {
    buf.push(`Fecha: ${p2(para.getDate())}/${p2(para.getMonth() + 1)} (mañana)`);
  }
  for (const [label, value] of accountDataLines(a)) {
    buf.push(`${label}: ${value}`);
  }
  return buf.join('\n');
}

// ─── Carrito (Lista) ────────────────────────────────────────────────────────

export interface CartItem {
  id: string;
  productId?: string;
  name: string;
  quantity: number;
  price: number;
  currency: CurrencyCode;
  barcode?: string;
  store?: string;
  checked?: boolean;
  checkedBy?: string;
  size?: number;
  sizeUnit?: string;
}

export function makeCartItem(partial: Partial<CartItem> & { name: string }): CartItem {
  return {
    id: partial.id ?? `i${Date.now().toString(36)}${Math.random().toString(36).slice(2, 7)}`,
    name: partial.name,
    quantity: partial.quantity ?? 1,
    price: partial.price ?? 0,
    currency: partial.currency ?? 'USD',
    productId: partial.productId,
    barcode: partial.barcode,
    store: partial.store,
    checked: partial.checked,
    checkedBy: partial.checkedBy,
    size: partial.size,
    sizeUnit: partial.sizeUnit,
  };
}

export interface CartTotals {
  /** Total normalizado a USD con las tasas activas. */
  usd: number;
  /** Total en la divisa de cálculo elegida. */
  calc: number;
}

/** Total del carrito normalizado a USD (v50: con las tasas del contexto). */
export function cartTotalsUsd(
  items: CartItem[],
  toUSD: (amount: number, currency: CurrencyCode) => number,
): number {
  return items.reduce((acc, it) => acc + toUSD(it.price * it.quantity, it.currency), 0);
}
