/**
 * ─── ValoraVE · Bancos (puerto RN de lib/core/banks_ve.dart) ───────────────
 * Catálogos por país con SUDEBAN (VE), colores de marca para el monograma
 * de la insignia y el nombre + código de red que pide cualquier operación.
 */

export const VK_BANKS: string[] = [
  '100% Banco',
  'Banco Activo',
  'Banco Agrícola de Venezuela',
  'Banco del Caroní',
  'Banco del Tesoro',
  'Banco de Venezuela (BDV)',
  'Banco Digital de los Trabajadores',
  'Banco Exterior',
  'Banco Internacional de Desarrollo (BID)',
  'Banco Nacional de Crédito (BNC)',
  'Banco Plaza',
  'Banco Provincial (BBVA)',
  'Banco Venezolano de Crédito',
  'Bancamiga',
  'Bancaribe',
  'Bancrecer',
  'Banesco',
  'Banfanb',
  'Bangente',
  'Banplus',
  'BFC Banco Fondo Común',
  'DelSur Banco Universal',
  'Instituto Municipal de Crédito Popular (IMCP)',
  'Mercantil',
  'Mi Banco',
  'N58 Banco',
  'Sofitasa',
];

/** Códigos SUDEBAN de la red bancaria venezolana (v50, verificados). */
export const VK_BANK_CODES: Record<string, string> = {
  '100% Banco': '0156',
  'Banco Activo': '0171',
  'Banco Agrícola de Venezuela': '0166',
  'Banco del Caroní': '0128',
  'Banco del Tesoro': '0163',
  'Banco de Venezuela (BDV)': '0102',
  'Banco Digital de los Trabajadores': '0175',
  'Banco Exterior': '0115',
  'Banco Internacional de Desarrollo (BID)': '0173',
  'Banco Nacional de Crédito (BNC)': '0191',
  'Banco Plaza': '0138',
  'Banco Provincial (BBVA)': '0108',
  'Banco Venezolano de Crédito': '0104',
  'Bancamiga': '0172',
  'Bancaribe': '0114',
  'Bancrecer': '0168',
  'Banesco': '0134',
  'Banfanb': '0177',
  'Bangente': '0146',
  'Banplus': '0174',
  'BFC Banco Fondo Común': '0151',
  'DelSur Banco Universal': '0157',
  'Instituto Municipal de Crédito Popular (IMCP)': '0601',
  'Mercantil': '0105',
  'Mi Banco': '0169',
  'N58 Banco': '0178',
  'Sofitasa': '0137',
};

/** «Banesco · 0134» — lo que pide cualquier operación de Pago Móvil. */
export function bankWithCode(bank: string): string {
  const code = VK_BANK_CODES[bank];
  return code == null ? bank : `${bank} · ${code}`;
}

export const CO_BANKS: string[] = [
  'Bancolombia',
  'Davivienda',
  'Banco de Bogotá',
  'BBVA Colombia',
  'Banco Popular',
  'Banco de Occidente',
  'Banco AV Villas',
  'Banco Caja Social',
  'Banco Itaú',
  'Banco Colpatria',
  'Nequi',
  'Daviplata',
];

export const MX_BANKS: string[] = [
  'BBVA México',
  'Banorte',
  'Santander México',
  'Banamex',
  'HSBC México',
  'Scotiabank México',
  'Inbursa',
  'Banco Azteca',
  'Banregio',
];

export const US_BANKS: string[] = [
  'Chase',
  'Bank of America',
  'Wells Fargo',
  'Citi',
  'Capital One',
  'PNC',
  'TD Bank',
  'Truist',
  'U.S. Bank',
  'Charles Schwab',
];

/** v53: Brasil entra al alta de cuentas (CPF · CNPJ · agência). */
export const BR_BANKS: string[] = [
  'Nubank',
  'Itaú',
  'Bradesco',
  'Banco do Brasil',
  'Santander Brasil',
  'Caixa Econômica',
  'Banco Inter',
  'C6 Bank',
  'BTG Pactual',
  'Original',
];

/** Catálogo por país (la clave es el código ISO del país). */
export const BANK_CATALOGS: Record<string, string[]> = {
  VE: VK_BANKS,
  CO: CO_BANKS,
  MX: MX_BANKS,
  US: US_BANKS,
  BR: BR_BANKS,
};

/** Bancos del país (desconocido → Venezuela, el foco del producto). */
export function banksForCountry(country: string): string[] {
  return BANK_CATALOGS[country.toUpperCase()] ?? VK_BANKS;
}

/** Colores de marca para el monograma de la insignia (VE + internacional). */
export const BANK_BADGE_COLORS: Record<string, string> = {
  '100% Banco': '#B3261E',
  'Banco Activo': '#0B6FA4',
  'Banco Agrícola de Venezuela': '#2E7D32',
  'Banco del Caroní': '#D97706',
  'Banco del Tesoro': '#1E4E8C',
  'Banco de Venezuela (BDV)': '#C62828',
  'Banco Digital de los Trabajadores': '#1565C0',
  'Banco Exterior': '#0F4C81',
  'Banco Internacional de Desarrollo (BID)': '#1A5DAB',
  'Banco Nacional de Crédito (BNC)': '#B71C1C',
  'Banco Plaza': '#2E7D32',
  'Banco Provincial (BBVA)': '#0B4F8A',
  'Banco Venezolano de Crédito': '#1B7E4B',
  'Bancamiga': '#E07A1F',
  'Bancaribe': '#0E5A8A',
  'Bancrecer': '#B3261E',
  'Banesco': '#C62828',
  'Banfanb': '#2E7D32',
  'Bangente': '#0B6FA4',
  'Banplus': '#0F4C81',
  'BFC Banco Fondo Común': '#1E4E8C',
  'DelSur Banco Universal': '#2E7D32',
  'Instituto Municipal de Crédito Popular (IMCP)': '#0B4F8A',
  'Mercantil': '#0B4F8A',
  'Mi Banco': '#1565C0',
  'N58 Banco': '#1A5DAB',
  'Sofitasa': '#2E7D32',
  Zelle: '#6D1EDB',
  // Colombia
  'Bancolombia': '#1F4E79',
  'Davivienda': '#C8102E',
  'Banco de Bogotá': '#003B7A',
  'BBVA Colombia': '#072146',
  'Banco Popular': '#00549F',
  'Banco de Occidente': '#0B6E4F',
  'Banco AV Villas': '#6A1B9A',
  'Banco Caja Social': '#00843D',
  'Banco Itaú': '#0033A0',
  'Banco Colpatria': '#0D47A1',
  'Nequi': '#3D0099',
  'Daviplata': '#009B3A',
  // México
  'BBVA México': '#072146',
  'Banorte': '#C60000',
  'Santander México': '#EC0000',
  'Banamex': '#00377B',
  'HSBC México': '#DB0011',
  'Scotiabank México': '#C60000',
  'Inbursa': '#6D1EDB',
  'Banco Azteca': '#00786F',
  'Banregio': '#006341',
  // EE. UU.
  'Chase': '#0F5CAD',
  'Bank of America': '#012169',
  'Wells Fargo': '#B31B1B',
  'Citi': '#003B70',
  'Capital One': '#004977',
  'PNC': '#0B3D2E',
  'TD Bank': '#008A00',
  'Truist': '#1A1A1A',
  'U.S. Bank': '#0C2074',
  'Charles Schwab': '#0090D0',
  // Brasil (v53)
  'Nubank': '#820AD1',
  'Itaú': '#EC7000',
  'Bradesco': '#CC092F',
  'Banco do Brasil': '#FAA61A',
  'Santander Brasil': '#EC0000',
  'Caixa Econômica': '#003399',
  'Banco Inter': '#FF7A00',
  'C6 Bank': '#242424',
  'BTG Pactual': '#00B2A9',
  'Original': '#1C1C1C',
};

/** Color de marca de un banco (monograma de la insignia). */
export function bankBrandColor(bank: string): string {
  return BANK_BADGE_COLORS[bank] ?? '#5E5E67';
}

/** Iniciales del monograma de la insignia (1-2 letras). */
export function bankInitials(bank: string): string {
  const clean = bank.replace(/\(.*\)/g, '').trim();
  const words = clean.split(/\s+/).filter((w) => w.length > 2);
  if (words.length >= 2) {
    return (words[0]![0]! + words[1]![0]!).toUpperCase();
  }
  return clean.slice(0, 2).toUpperCase();
}
