/**
 * Puerto RN · tests de formato es-VE y cuentas calibradas
 * (paridad con fmt_test / v50_test / v53_test de la app Flutter).
 */
import {
  fmtNum,
  fmtCurrency,
  fmtUSD,
  fmtRate,
  parseLocaleNum,
  smartDecimals,
  fmtPct,
  timeAgo,
} from '../src/core/fmt';
import {
  fmtPhoneVe,
  fmtDocVe,
  docDisplay,
  fmtAccountNumber,
  accountDataLines,
  accountMissingFields,
  accountSoftWarnings,
  pagoMovilMessage,
  makeAccount,
  cartTotalsUsd,
  makeCartItem,
} from '../src/core/models';
import { bankWithCode, banksForCountry, BANK_CATALOGS } from '../src/core/banks';
import { RateContext } from '../src/core/currencies';

describe('puerto · formato es-VE (fmt_test)', () => {
  test('«1.234,56»: punto de miles, coma decimal', () => {
    expect(fmtNum(1234.56)).toBe('1.234,56');
    expect(fmtNum(0)).toBe('0,00');
    expect(fmtNum(-5, 0)).toBe('−5');
    expect(fmtNum(40000.5, 1)).toBe('40.000,5');
  });

  test('símbolo SIEMPRE después del número (orden del dueño v28)', () => {
    expect(fmtUSD(915.38)).toBe('915,38 $');
    expect(fmtCurrency(10000, 'VES')).toBe('10.000,00 Bs');
  });

  test('COP 0 decimales; tasas chiquitas 4', () => {
    expect(smartDecimals(4200000, 'COP')).toBe(0);
    expect(fmtCurrency(4200000, 'COP')).toBe('4.200.000 COP');
    expect(fmtCurrency(0.5, 'EUR')).toBe('0,5000 €');
  });

  test('tasa: ≥100 → 2 dec · ≥1 → 4 dec · <1 → 6 dec', () => {
    expect(fmtRate(922.56)).toBe('922,56');
    expect(fmtRate(40)).toBe('40,0000');
    expect(fmtRate(0.000123)).toBe('0,000123');
  });

  test('parseLocaleNum tolerante: «1.234,56» · «1234.56» · «$915,38» · «Bs. 40»', () => {
    expect(parseLocaleNum('1.234,56')).toBe(1234.56);
    expect(parseLocaleNum('1234.56')).toBe(1234.56);
    expect(parseLocaleNum('$915,38')).toBe(915.38);
    expect(parseLocaleNum('Bs. 40')).toBe(40);
    expect(parseLocaleNum('4.000')).toBe(4000); // v19.6: miles, no 4
    expect(parseLocaleNum('0.0001')).toBe(0.0001); // tasa chiquita
    expect(parseLocaleNum('')).toBeNull();
  });

  test('porcentaje con signo y timeAgo', () => {
    expect(fmtPct(2.1)).toBe('+2,1 %');
    expect(fmtPct(-0.04)).toBe('−0,0 %');
    const ahora = new Date();
    expect(timeAgo(new Date(ahora.getTime() - 30_000), ahora)).toBe('hace instantes');
    expect(timeAgo(new Date(ahora.getTime() - 5 * 60_000), ahora)).toBe('hace 5 min');
    expect(timeAgo(new Date(ahora.getTime() - 3 * 3_600_000), ahora)).toBe('hace 3 h');
  });
});

describe('puerto · lectura facilitada de cuentas (v50 + v53)', () => {
  test('C.I legible: «V12345678» → «V-12.345.678»', () => {
    expect(fmtDocVe('V12345678')).toBe('V-12.345.678');
    expect(fmtDocVe('12345678')).toBe('12.345.678');
    expect(fmtDocVe('J123456789')).toBe('J-123.456.789');
  });

  test('teléfono: «04141234567» → «0414-123 4567» (v53, idempotente)', () => {
    expect(fmtPhoneVe('04141234567')).toBe('0414-123 4567');
    expect(fmtPhoneVe('0412-123 4567')).toBe('0412-123 4567');
    expect(fmtPhoneVe('02121234567')).toBe('0212-123 4567');
    expect(fmtPhoneVe('')).toBe('');
  });

  test('docDisplay: pasaporte alfanumérico + CPF/CNPJ de Brasil (v53)', () => {
    expect(docDisplay('VE', 'P', 'va123456')).toBe('P-VA123456');
    expect(docDisplay('VE', 'V', '12345678')).toBe('V-12.345.678');
    expect(docDisplay('BR', 'CPF', '12345678901')).toBe('CPF 123.456.789-01');
    expect(docDisplay('BR', 'CNPJ', '12345678000190')).toBe(
      'CNPJ 12.345.678/0001-90',
    );
  });

  test('cuentas largas agrupadas de 4 en 4; cortas intactas', () => {
    expect(fmtAccountNumber('01020345678901234567', 'VE')).toBe(
      '0102 0345 6789 0123 4567',
    );
    expect(fmtAccountNumber('123456789', 'US')).toBe('123456789');
    // v53: CO también agrupa.
    expect(fmtAccountNumber('00012345678901', 'CO')).toBe('0001 2345 6789 01');
  });
});

describe('puerto · dataLines: la única fuente de verdad', () => {
  test('Pago Móvil: Banco(código) · C.I · Teléfono (v50, sin cuenta)', () => {
    const a = makeAccount({
      kind: 'pagoMovil',
      bank: 'Banesco',
      docType: 'V',
      docId: 'V12345678',
      phone: '04141234567',
    });
    expect(accountDataLines(a)).toEqual([
      ['Banco', 'Banesco · 0134'],
      ['C.I', 'V-12.345.678'],
      ['Teléfono', '0414-123 4567'],
    ]);
    expect(accountMissingFields(a)).toEqual([]);
  });

  test('RIF para J/G — «C.I» solo para cédulas (v53)', () => {
    const j = makeAccount({
      kind: 'pagoMovil',
      bank: 'Banesco',
      docType: 'J',
      docId: 'J123456789',
      phone: '04141234567',
    });
    const labels = accountDataLines(j).map((l) => l[0]);
    expect(labels).toContain('RIF');
    expect(labels).not.toContain('C.I');
  });

  test('US: la cuenta SIN «Corriente» heredado de Venezuela (v53)', () => {
    const us = makeAccount({
      kind: 'transferencia',
      bank: 'Chase',
      country: 'US',
      routing: '021000021',
      number: '1234567890',
    });
    const labels = accountDataLines(us).map((l) => l[0]);
    expect(labels).toContain('Cuenta');
    expect(labels).not.toContain('Cuenta Corriente');
    expect(accountMissingFields(us)).toEqual([]);
  });

  test('Brasil: agência + cuenta + CPF legible (v53)', () => {
    const br = makeAccount({
      kind: 'transferencia',
      bank: 'Nubank',
      country: 'BR',
      docType: 'CPF',
      docId: '12345678901',
      routing: '1234',
      number: '5678901',
    });
    expect(accountDataLines(br)).toEqual([
      ['Banco', 'Nubank'],
      ['Agência', '1234'],
      ['Cuenta', '5678901'],
      ['CPF', 'CPF 123.456.789-01'],
    ]);
    expect(accountMissingFields(br)).toEqual([]);
    const sinAg = makeAccount({ kind: 'transferencia', bank: 'Itaú', country: 'BR' });
    expect(accountMissingFields(sinAg)).toContain('la agência (4 o 5 dígitos)');
  });

  test('mensaje de cobro: monto + las líneas del tipo, plano', () => {
    const a = makeAccount({
      kind: 'pagoMovil',
      bank: 'Banco de Venezuela (BDV)',
      docType: 'V',
      docId: 'V12345678',
      phone: '04141234567',
    });
    expect(pagoMovilMessage(915.38, a)).toBe(
      'Pago Móvil · 915,38 Bs\n' +
        'Banco: Banco de Venezuela (BDV) · 0102\n' +
        'C.I: V-12.345.678\n' +
        'Teléfono: 0414-123 4567',
    );
  });
});

describe('puerto · avisos suaves de cuentas (v53)', () => {
  test('prefijo fijo VE: el 0212 no es móvil', () => {
    const fijo = makeAccount({
      kind: 'pagoMovil',
      bank: 'Banesco',
      docType: 'V',
      docId: 'V12345678',
      phone: '02121234567',
    });
    expect(accountSoftWarnings(fijo).join(' ')).toContain('no es de un móvil');
  });

  test('el pasaporte no es cédula: sin aviso de dígitos', () => {
    const p = makeAccount({
      kind: 'pagoMovil',
      bank: 'Banesco',
      docType: 'P',
      docId: 'VA123456',
      phone: '04141234567',
    });
    expect(accountSoftWarnings(p).join(' ')).not.toContain('la cédula tiene');
  });

  test('Brasil: documento con dígitos raros avisa', () => {
    const br = makeAccount({
      kind: 'transferencia',
      bank: 'Nubank',
      country: 'BR',
      docType: 'CPF',
      docId: '123',
      routing: '1234',
      number: '5678901',
    });
    expect(accountSoftWarnings(br).join(' ')).toContain('CPF 11 · CNPJ 14');
  });
});

describe('puerto · catálogo de bancos', () => {
  test('«Banesco · 0134» — nombre + código de red', () => {
    expect(bankWithCode('Banesco')).toBe('Banesco · 0134');
    expect(bankWithCode('Banco de Venezuela (BDV)')).toBe(
      'Banco de Venezuela (BDV) · 0102',
    );
    expect(bankWithCode('Instituto Municipal de Crédito Popular (IMCP)')).toBe(
      'Instituto Municipal de Crédito Popular (IMCP) · 0601',
    );
  });

  test('5 países con catálogo (v53: BR incluido)', () => {
    expect(Object.keys(BANK_CATALOGS).sort()).toEqual(['BR', 'CO', 'MX', 'US', 'VE']);
    expect(banksForCountry('br')).toContain('Nubank');
    expect(banksForCountry('xx')).toEqual(banksForCountry('VE'));
  });
});

describe('puerto · carrito normalizado', () => {
  test('total USD con divisas mezcladas (tasas activas)', () => {
    const c = new RateContext({
      rates: { 'ves-bcv': 40, 'cop-trm': 4000 },
      selected: {},
      avgPoints: ['ves-bcv', 'usdt-ves'],
      manualPairs: {},
    });
    const items = [
      makeCartItem({ name: 'Café', price: 2, quantity: 1, currency: 'USD' }),
      makeCartItem({ name: 'Pan', price: 40, quantity: 2, currency: 'VES' }), // 2 Bs
      makeCartItem({ name: 'Arepa', price: 4000, quantity: 1, currency: 'COP' }), // 1 USD
    ];
    expect(cartTotalsUsd(items, (a, cur) => c.toUSD(a, cur))).toBeCloseTo(5, 9);
  });
});
