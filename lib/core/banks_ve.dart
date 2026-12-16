/// ─── Bancos para cobro por país (v23 · v42 VE/CO/MX/US · v44.1 logos) ─────
///
/// Catálogos por país: 27 bancos de Venezuela con pago móvil (procedencia:
/// CalculaYa 1.1.0, verificados contra su APK) y los de CO · MX · US para
/// transferencia/Zelle (kCoBanks · kMxBanks · kUsBanks).
///
/// v44.1 (orden del dueño): el `BankBadge` pinta el LOGO del banco desde
/// assets/banks (27 PNG VE + 31 de Latam, Wikimedia Commons normalizados
/// a 256×256; kBankBadgeAssets y kBankBadgeAssetsLatam) con fallback de
/// monograma cuando el asset falta — la marca de terceros se muestra tal
/// cual la muestra cualquier app bancaria, junto a los datos que el
/// usuario guarda.
library;

const List<String> kVkBanks = <String>[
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

/// Color de marca de cada banco para su insignia original (v27). La clave
/// es el nombre EXACTO de [kVkBanks]. No son logos oficiales: la insignia
/// es un monograma pintado en Flutter sobre este color, para lectura rápida
/// sin empaquetar activos de terceros.
const Map<String, int> kBankBadgeColors = <String, int>{
  '100% Banco': 0xFFB3261E,
  'Banco Activo': 0xFF0B6FA4,
  'Banco Agrícola de Venezuela': 0xFF2E7D32,
  'Banco del Caroní': 0xFFD97706,
  'Banco del Tesoro': 0xFF1E4E8C,
  'Banco de Venezuela (BDV)': 0xFFC62828,
  'Banco Digital de los Trabajadores': 0xFF1565C0,
  'Banco Exterior': 0xFF0F4C81,
  'Banco Internacional de Desarrollo (BID)': 0xFF1A5DAB,
  'Banco Nacional de Crédito (BNC)': 0xFFB71C1C,
  'Banco Plaza': 0xFF2E7D32,
  'Banco Provincial (BBVA)': 0xFF0B4F8A,
  'Banco Venezolano de Crédito': 0xFF1B7E4B,
  'Bancamiga': 0xFFE07A1F,
  'Bancaribe': 0xFF0E5A8A,
  'Bancrecer': 0xFFB3261E,
  'Banesco': 0xFFC62828,
  'Banfanb': 0xFF2E7D32,
  'Bangente': 0xFF0B6FA4,
  'Banplus': 0xFF0F4C81,
  'BFC Banco Fondo Común': 0xFF1E4E8C,
  'DelSur Banco Universal': 0xFF2E7D32,
  'Instituto Municipal de Crédito Popular (IMCP)': 0xFF0B4F8A,
  'Mercantil': 0xFF0B4F8A,
  'Mi Banco': 0xFF1565C0,
  'N58 Banco': 0xFF1A5DAB,
  'Sofitasa': 0xFF2E7D32,
};

/// Color de marca de Zelle para su monograma de Pago Móvil (v41 · VIS-28:
/// el púrpura crudo vivía suelto en la pantalla — ahora es token del
/// catálogo, junto a [kBankBadgeColors]).
const int kZelleBrand = 0xFF6D1EDB;

/// ─── Código universal de cada banco en la red de Pago Móvil (v50) ────────
/// El Pago Móvil venezolano identifica al banco por su código SUDEBAN de
/// 4 dígitos (el «id de la red bancaria» que pide cualquier operación):
/// con el nombre + este código el que paga arma el cobro sin adivinar.
/// Procedencia verificada 15/12/2026 contra la lista pública de códigos
/// de Pago Móvil (El Estímulo 21/10/2025) y la tabla IBP del BCV 2025 —
/// sin dato verificado no se inventa (N58 = 0178, Banco Digital de los
/// Trabajadores = 0175, IMCP = 0601).
const Map<String, String> kVkBankCodes = <String, String>{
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

/// Nombre del banco para COBRAR: el nombre tal cual + su código en la red
/// («Banesco · 0134»). Sin código verificado devuelve solo el nombre
/// (jamás se inventa un id bancario).
String bankWithCode(String bank) {
  final code = kVkBankCodes[bank];
  return code == null ? bank : '$bank · $code';
}

/// Insignias REALES por banco (v27.1 · REA del APK de CalculaYa 1.1.0):
/// los 27 PNG originales, normalizados a 128×128 sobre fondo blanco para
/// que la fila respire. La clave es el nombre EXACTO de [kVkBanks].
const Map<String, String> kBankBadgeAssets = <String, String>{
  '100% Banco': 'assets/banks/100-banco.png',
  'Banco Activo': 'assets/banks/banco-activo.png',
  'Banco Agrícola de Venezuela': 'assets/banks/banco-agricola.png',
  'Banco del Caroní': 'assets/banks/banco-del-caroni.png',
  'Banco del Tesoro': 'assets/banks/banco-del-tesoro.png',
  'Banco de Venezuela (BDV)': 'assets/banks/banco-de-venezuela.png',
  'Banco Digital de los Trabajadores':
      'assets/banks/banco-digital-trabajadores.png',
  'Banco Exterior': 'assets/banks/banco-exterior.png',
  'Banco Internacional de Desarrollo (BID)': 'assets/banks/bid.png',
  'Banco Nacional de Crédito (BNC)': 'assets/banks/bnc.png',
  'Banco Plaza': 'assets/banks/banco-plaza.png',
  'Banco Provincial (BBVA)': 'assets/banks/banco-provincial.png',
  'Banco Venezolano de Crédito': 'assets/banks/bvc.png',
  'Bancamiga': 'assets/banks/bancamiga.png',
  'Bancaribe': 'assets/banks/bancaribe.png',
  'Bancrecer': 'assets/banks/bancrecer.png',
  'Banesco': 'assets/banks/banesco.png',
  'Banfanb': 'assets/banks/banfanb.png',
  'Bangente': 'assets/banks/bangente.png',
  'Banplus': 'assets/banks/banplus.png',
  'BFC Banco Fondo Común': 'assets/banks/bfc.png',
  'DelSur Banco Universal': 'assets/banks/delsur.png',
  'Instituto Municipal de Crédito Popular (IMCP)': 'assets/banks/imcp.png',
  'Mercantil': 'assets/banks/mercantil.png',
  'Mi Banco': 'assets/banks/mi-banco.png',
  'N58 Banco': 'assets/banks/n58.png',
  'Sofitasa': 'assets/banks/sofitasa.png',
};

/// Logos REALES de CO/MX/US (v44 · pedido del dueño). Wikimedia Commons,
/// normalizados a 256×256 sobre blanco; clave = nombre EXACTO del banco.
const Map<String, String> kBankBadgeAssetsLatam = <String, String>{
  'Bancolombia': 'assets/banks/co-bancolombia.png',
  'Davivienda': 'assets/banks/co-davivienda.png',
  'Banco de Bogotá': 'assets/banks/co-banco-de-bogota.png',
  'BBVA Colombia': 'assets/banks/co-bbva.png',
  'Banco Popular': 'assets/banks/co-banco-popular.png',
  'Banco de Occidente': 'assets/banks/co-banco-de-occidente.png',
  'Banco AV Villas': 'assets/banks/co-av-villas.png',
  'Banco Caja Social': 'assets/banks/co-caja-social.png',
  'Banco Itaú': 'assets/banks/co-itau.png',
  'Banco Colpatria': 'assets/banks/co-colpatria.png',
  'Nequi': 'assets/banks/co-nequi.png',
  'Daviplata': 'assets/banks/co-daviplata.png',
  'BBVA México': 'assets/banks/mx-bbva.png',
  'Banorte': 'assets/banks/mx-banorte.png',
  'Santander México': 'assets/banks/mx-santander.png',
  'Banamex': 'assets/banks/mx-banamex.png',
  'HSBC México': 'assets/banks/mx-hsbc.png',
  'Scotiabank México': 'assets/banks/mx-scotiabank.png',
  'Inbursa': 'assets/banks/mx-inbursa.png',
  'Banco Azteca': 'assets/banks/mx-banco-azteca.png',
  'Banregio': 'assets/banks/mx-banregio.png',
  'Chase': 'assets/banks/us-chase.png',
  'Bank of America': 'assets/banks/us-bank-of-america.png',
  'Wells Fargo': 'assets/banks/us-wells-fargo.png',
  'Citi': 'assets/banks/us-citi.png',
  'Capital One': 'assets/banks/us-capital-one.png',
  'PNC': 'assets/banks/us-pnc.png',
  'TD Bank': 'assets/banks/us-td-bank.png',
  'Truist': 'assets/banks/us-truist.png',
  'U.S. Bank': 'assets/banks/us-us-bank.png',
  'Charles Schwab': 'assets/banks/us-charles-schwab.png',
};

const String kZelleBadgeAsset = 'assets/banks/zelle.png';

String? bankBadgeAsset(String bank) =>
    kBankBadgeAssets[bank] ?? kBankBadgeAssetsLatam[bank];

/// Iniciales cortas para el fallback sin asset (nunca debería pasar con el
/// catálogo completo, pero la UI no puede depender de un PNG).
String bankInitials(String bank) {
  final words = bank
      .replaceAll(RegExp(r'\([^)]*\)'), '')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return 'B';
  final stop = {'de', 'del', 'la', 'los', 'las', 'el'};
  final sig = words.where((w) => !stop.contains(w.toLowerCase())).toList();
  final src = sig.isEmpty ? words : sig;
  if (src.length == 1) {
    return src.first.length <= 3
        ? src.first.toUpperCase()
        : src.first.substring(0, 3).toUpperCase();
  }
  // Siglas explícitas al inicio (BFC, N58, 100 %) se respetan.
  if (RegExp(r'^[A-Z0-9%]{2,4}$').hasMatch(src.first)) return src.first;
  return src.take(3).map((w) => w[0].toUpperCase()).join();
}

/// ─── Bancos por país (v42 · pedido del dueño) ───────────────────────────────
/// Además de Venezuela, el alta de cuentas ofrece Colombia, México y EE. UU.
/// Los nombres son los bancos universales más usados para transferencias
/// domestically. v44/44.1: los catálogos CO/MX/US llevan logos REALES
/// ([kBankBadgeAssetsLatam] → assets Wikimedia) con fallback al monograma
/// de [BankBadge] sobre el color de marca de [kBankBadgeColors] cuando el
/// asset falta.
const List<String> kCoBanks = <String>[
  'Bancolombia', 'Davivienda', 'Banco de Bogotá', 'BBVA Colombia',
  'Banco Popular', 'Banco de Occidente', 'Banco AV Villas',
  'Banco Caja Social', 'Banco Itaú', 'Banco Colpatria', 'Nequi', 'Daviplata',
];

const List<String> kMxBanks = <String>[
  'BBVA México', 'Banorte', 'Santander México', 'Banamex', 'HSBC México',
  'Scotiabank México', 'Inbursa', 'Banco Azteca', 'Banregio',
];

const List<String> kUsBanks = <String>[
  'Chase', 'Bank of America', 'Wells Fargo', 'Citi', 'Capital One', 'PNC',
  'TD Bank', 'Truist', 'U.S. Bank', 'Charles Schwab',
];

/// v53: Brasil entra al alta de cuentas (el tablero ya hablaba BRL y la
/// cuenta caía EN SILENCIO a Venezuela). Los grandes de siempre + los
/// digitales que la gente usa todos los días.
const List<String> kBrBanks = <String>[
  'Nubank', 'Itaú', 'Bradesco', 'Banco do Brasil', 'Santander Brasil',
  'Caixa Econômica', 'Banco Inter', 'C6 Bank', 'BTG Pactual', 'Original',
];

/// Catálogo de bancos por país (la clave es el código ISO del país).
const Map<String, List<String>> kBankCatalogs = <String, List<String>>{
  'VE': kVkBanks,
  'CO': kCoBanks,
  'MX': kMxBanks,
  'US': kUsBanks,
  'BR': kBrBanks,
};

/// Bancos del país (desconocido → Venezuela, que es el foco del producto).
List<String> banksForCountry(String country) =>
    kBankCatalogs[country.toUpperCase()] ?? kVkBanks;

/// Colores de marca de los bancos no venezolanos (monograma).
const Map<String, int> kBankBadgeColorsLatam = <String, int>{
  'Bancolombia': 0xFF1F4E79,
  'Davivienda': 0xFFC8102E,
  'Banco de Bogotá': 0xFF003B7A,
  'BBVA Colombia': 0xFF072146,
  'Banco Popular': 0xFF00549F,
  'Banco de Occidente': 0xFF0B6E4F,
  'Banco AV Villas': 0xFF6A1B9A,
  'Banco Caja Social': 0xFF00843D,
  'Banco Itaú': 0xFF0033A0,
  'Banco Colpatria': 0xFF0D47A1,
  'Nequi': 0xFF3D0099,
  'Daviplata': 0xFF009B3A,
  'BBVA México': 0xFF072146,
  'Banorte': 0xFFC60000,
  'Santander México': 0xFFEC0000,
  'Banamex': 0xFF00377B,
  'HSBC México': 0xFFDB0011,
  'Scotiabank México': 0xFFC60000,
  'Inbursa': 0xFF6D1EDB,
  'Banco Azteca': 0xFF00786F,
  'Banregio': 0xFF006341,
  'Banorte XXI': 0xFFC60000,
  'Chase': 0xFF0F5CAD,
  'Bank of America': 0xFF012169,
  'Wells Fargo': 0xFFB31B1B,
  'Citi': 0xFF003B70,
  'Capital One': 0xFF004977,
  'PNC': 0xFF0B3D2E,
  'TD Bank': 0xFF008A00,
  'Truist': 0xFF1A1A1A,
  'U.S. Bank': 0xFF0C2074,
  'Charles Schwab': 0xFF0090D0,
  // v53: Brasil (monogramas con el color de marca).
  'Nubank': 0xFF820AD1,
  'Itaú': 0xFFEC7000,
  'Bradesco': 0xFFCC092F,
  'Banco do Brasil': 0xFFFAA61A,
  'Santander Brasil': 0xFFEC0000,
  'Caixa Econômica': 0xFF003399,
  'Banco Inter': 0xFFFF7A00,
  'C6 Bank': 0xFF242424,
  'BTG Pactual': 0xFF00B2A9,
  'Original': 0xFF1C1C1C,
};

/// Color de marca de un banco (catálogo VE + catálogo internacional).
int bankBrandColor(String bank) =>
    kBankBadgeColors[bank] ?? kBankBadgeColorsLatam[bank] ?? 0xFF5E5E67;
