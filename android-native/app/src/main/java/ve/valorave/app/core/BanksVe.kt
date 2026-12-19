package ve.valorave.app.core

// ─── Port de lib/core/banks_ve.dart — catálogos de bancos por país ──────────

val K_VK_BANKS = listOf(
    "100% Banco", "Banco Activo", "Banco Agrícola de Venezuela",
    "Banco del Caroní", "Banco del Tesoro", "Banco de Venezuela (BDV)",
    "Banco Digital de los Trabajadores", "Banco Exterior",
    "Banco Internacional de Desarrollo (BID)", "Banco Nacional de Crédito (BNC)",
    "Banco Plaza", "Banco Provincial (BBVA)", "Banco Venezolano de Crédito",
    "Bancamiga", "Bancaribe", "Bancrecer", "Banesco", "Banfanb", "Bangente",
    "Banplus", "BFC Banco Fondo Común", "DelSur Banco Universal",
    "Instituto Municipal de Crédito Popular (IMCP)", "Mercantil", "Mi Banco",
    "N58 Banco", "Sofitasa")

val K_BANK_BADGE_COLORS = mapOf(
    "100% Banco" to 0xFFB3261E.toInt(), "Banco Activo" to 0xFF0B6FA4.toInt(),
    "Banco Agrícola de Venezuela" to 0xFF2E7D32.toInt(),
    "Banco del Caroní" to 0xFFD97706.toInt(),
    "Banco del Tesoro" to 0xFF1E4E8C.toInt(),
    "Banco de Venezuela (BDV)" to 0xFFC62828.toInt(),
    "Banco Digital de los Trabajadores" to 0xFF1565C0.toInt(),
    "Banco Exterior" to 0xFF0F4C81.toInt(),
    "Banco Internacional de Desarrollo (BID)" to 0xFF1A5DAB.toInt(),
    "Banco Nacional de Crédito (BNC)" to 0xFFB71C1C.toInt(),
    "Banco Plaza" to 0xFF2E7D32.toInt(),
    "Banco Provincial (BBVA)" to 0xFF0B4F8A.toInt(),
    "Banco Venezolano de Crédito" to 0xFF1B7E4B.toInt(),
    "Bancamiga" to 0xFFE07A1F.toInt(), "Bancaribe" to 0xFF0E5A8A.toInt(),
    "Bancrecer" to 0xFFB3261E.toInt(), "Banesco" to 0xFFC62828.toInt(),
    "Banfanb" to 0xFF2E7D32.toInt(), "Bangente" to 0xFF0B6FA4.toInt(),
    "Banplus" to 0xFF0F4C81.toInt(), "BFC Banco Fondo Común" to 0xFF1E4E8C.toInt(),
    "DelSur Banco Universal" to 0xFF2E7D32.toInt(),
    "Instituto Municipal de Crédito Popular (IMCP)" to 0xFF0B4F8A.toInt(),
    "Mercantil" to 0xFF0B4F8A.toInt(), "Mi Banco" to 0xFF1565C0.toInt(),
    "N58 Banco" to 0xFF1A5DAB.toInt(), "Sofitasa" to 0xFF2E7D32.toInt())

val K_ZELLE_BRAND = 0xFF6D1EDB.toInt()

/** Código SUDEBAN de cada banco en la red de Pago Móvil (v50). */
val K_VK_BANK_CODES = mapOf(
    "100% Banco" to "0156", "Banco Activo" to "0171",
    "Banco Agrícola de Venezuela" to "0166", "Banco del Caroní" to "0128",
    "Banco del Tesoro" to "0163", "Banco de Venezuela (BDV)" to "0102",
    "Banco Digital de los Trabajadores" to "0175", "Banco Exterior" to "0115",
    "Banco Internacional de Desarrollo (BID)" to "0173",
    "Banco Nacional de Crédito (BNC)" to "0191", "Banco Plaza" to "0138",
    "Banco Provincial (BBVA)" to "0108", "Banco Venezolano de Crédito" to "0104",
    "Bancamiga" to "0172", "Bancaribe" to "0114", "Bancrecer" to "0168",
    "Banesco" to "0134", "Banfanb" to "0177", "Bangente" to "0146",
    "Banplus" to "0174", "BFC Banco Fondo Común" to "0151",
    "DelSur Banco Universal" to "0157",
    "Instituto Municipal de Crédito Popular (IMCP)" to "0601",
    "Mercantil" to "0105", "Mi Banco" to "0169", "N58 Banco" to "0178",
    "Sofitasa" to "0137")

/** Nombre del banco para COBRAR: nombre + código en la red («Banesco · 0134»). */
fun bankWithCode(bank: String): String =
    K_VK_BANK_CODES[bank]?.let { "$bank · $it" } ?: bank

/** Asset drawable del logo (sin «bank_» prefijo final ni extensión). */
private val K_BANK_BADGE_ASSETS = mapOf(
    "100% Banco" to "100-banco", "Banco Activo" to "banco-activo",
    "Banco Agrícola de Venezuela" to "banco-agricola",
    "Banco del Caroní" to "banco-del-caroni",
    "Banco del Tesoro" to "banco-del-tesoro",
    "Banco de Venezuela (BDV)" to "banco-de-venezuela",
    "Banco Digital de los Trabajadores" to "banco-digital-trabajadores",
    "Banco Exterior" to "banco-exterior",
    "Banco Internacional de Desarrollo (BID)" to "bid",
    "Banco Nacional de Crédito (BNC)" to "bnc",
    "Banco Plaza" to "banco-plaza",
    "Banco Provincial (BBVA)" to "banco-provincial",
    "Banco Venezolano de Crédito" to "bvc",
    "Bancamiga" to "bancamiga", "Bancaribe" to "bancaribe",
    "Bancrecer" to "bancrecer", "Banesco" to "banesco",
    "Banfanb" to "banfanb", "Bangente" to "bangente",
    "Banplus" to "banplus", "BFC Banco Fondo Común" to "bfc",
    "DelSur Banco Universal" to "delsur",
    "Instituto Municipal de Crédito Popular (IMCP)" to "imcp",
    "Mercantil" to "mercantil", "Mi Banco" to "mi-banco",
    "N58 Banco" to "n58", "Sofitasa" to "sofitasa")

private val K_BANK_BADGE_ASSETS_LATAM = mapOf(
    "Bancolombia" to "co-bancolombia", "Davivienda" to "co-davivienda",
    "Banco de Bogotá" to "co-banco-de-bogota", "BBVA Colombia" to "co-bbva",
    "Banco Popular" to "co-banco-popular",
    "Banco de Occidente" to "co-banco-de-occidente",
    "Banco AV Villas" to "co-av-villas",
    "Banco Caja Social" to "co-caja-social", "Banco Itaú" to "co-itau",
    "Banco Colpatria" to "co-colpatria", "Nequi" to "co-nequi",
    "Daviplata" to "co-daviplata",
    "BBVA México" to "mx-bbva", "Banorte" to "mx-banorte",
    "Santander México" to "mx-santander", "Banamex" to "mx-banamex",
    "HSBC México" to "mx-hsbc", "Scotiabank México" to "mx-scotiabank",
    "Inbursa" to "mx-inbursa", "Banco Azteca" to "mx-banco-azteca",
    "Banregio" to "mx-banregio",
    "Chase" to "us-chase", "Bank of America" to "us-bank-of-america",
    "Wells Fargo" to "us-wells-fargo", "Citi" to "us-citi",
    "Capital One" to "us-capital-one", "PNC" to "us-pnc",
    "TD Bank" to "us-td-bank", "Truist" to "us-truist",
    "U.S. Bank" to "us-us-bank", "Charles Schwab" to "us-charles-schwab")

const val ZELLE_BADGE_ASSET = "zelle"

/** Nombre del recurso drawable (bank_<slug> en snake_case) del logo, si existe. */
fun bankBadgeAsset(bank: String): String? =
    (K_BANK_BADGE_ASSETS[bank] ?: K_BANK_BADGE_ASSETS_LATAM[bank])
        ?.let { "bank_" + it.replace('-', '_') }

/** Iniciales cortas para el fallback sin asset. */
fun bankInitials(bank: String): String {
    val words = bank.replace(Regex("\\([^)]*\\)"), "")
        .split(Regex("\\s+")).filter { it.isNotEmpty() }
    if (words.isEmpty()) return "B"
    val stop = setOf("de", "del", "la", "los", "las", "el")
    val sig = words.filter { it.lowercase() !in stop }
    val src = if (sig.isEmpty()) words else sig
    if (src.size == 1) {
        return if (src.first().length <= 3) src.first().uppercase()
        else src.first().substring(0, 3).uppercase()
    }
    if (Regex("^[A-Z0-9%]{2,4}$").matches(src.first())) return src.first()
    return src.take(3).map { it[0].uppercaseChar() }.joinToString("")
}

val K_CO_BANKS = listOf("Bancolombia", "Davivienda", "Banco de Bogotá",
    "BBVA Colombia", "Banco Popular", "Banco de Occidente", "Banco AV Villas",
    "Banco Caja Social", "Banco Itaú", "Banco Colpatria", "Nequi", "Daviplata")

val K_MX_BANKS = listOf("BBVA México", "Banorte", "Santander México", "Banamex",
    "HSBC México", "Scotiabank México", "Inbursa", "Banco Azteca", "Banregio")

val K_US_BANKS = listOf("Chase", "Bank of America", "Wells Fargo", "Citi",
    "Capital One", "PNC", "TD Bank", "Truist", "U.S. Bank", "Charles Schwab")

val K_BR_BANKS = listOf("Nubank", "Itaú", "Bradesco", "Banco do Brasil",
    "Santander Brasil", "Caixa Econômica", "Banco Inter", "C6 Bank",
    "BTG Pactual", "Original")

val K_BANK_CATALOGS = mapOf(
    "VE" to K_VK_BANKS, "CO" to K_CO_BANKS, "MX" to K_MX_BANKS,
    "US" to K_US_BANKS, "BR" to K_BR_BANKS)

fun banksForCountry(country: String): List<String> =
    K_BANK_CATALOGS[country.uppercase()] ?: K_VK_BANKS

val K_BANK_BADGE_COLORS_LATAM = mapOf(
    "Bancolombia" to 0xFF1F4E79.toInt(), "Davivienda" to 0xFFC8102E.toInt(),
    "Banco de Bogotá" to 0xFF003B7A.toInt(), "BBVA Colombia" to 0xFF072146.toInt(),
    "Banco Popular" to 0xFF00549F.toInt(), "Banco de Occidente" to 0xFF0B6E4F.toInt(),
    "Banco AV Villas" to 0xFF6A1B9A.toInt(), "Banco Caja Social" to 0xFF00843D.toInt(),
    "Banco Itaú" to 0xFF0033A0.toInt(), "Banco Colpatria" to 0xFF0D47A1.toInt(),
    "Nequi" to 0xFF3D0099.toInt(), "Daviplata" to 0xFF009B3A.toInt(),
    "BBVA México" to 0xFF072146.toInt(), "Banorte" to 0xFFC60000.toInt(),
    "Santander México" to 0xFFEC0000.toInt(), "Banamex" to 0xFF00377B.toInt(),
    "HSBC México" to 0xFFDB0011.toInt(), "Scotiabank México" to 0xFFC60000.toInt(),
    "Inbursa" to 0xFF6D1EDB.toInt(), "Banco Azteca" to 0xFF00786F.toInt(),
    "Banregio" to 0xFF006341.toInt(),
    "Chase" to 0xFF0F5CAD.toInt(), "Bank of America" to 0xFF012169.toInt(),
    "Wells Fargo" to 0xFFB31B1B.toInt(), "Citi" to 0xFF003B70.toInt(),
    "Capital One" to 0xFF004977.toInt(), "PNC" to 0xFF0B3D2E.toInt(),
    "TD Bank" to 0xFF008A00.toInt(), "Truist" to 0xFF1A1A1A.toInt(),
    "U.S. Bank" to 0xFF0C2074.toInt(), "Charles Schwab" to 0xFF0090D0.toInt(),
    "Nubank" to 0xFF820AD1.toInt(), "Itaú" to 0xFFEC7000.toInt(),
    "Bradesco" to 0xFFCC092F.toInt(), "Banco do Brasil" to 0xFFFAA61A.toInt(),
    "Santander Brasil" to 0xFFEC0000.toInt(), "Caixa Econômica" to 0xFF003399.toInt(),
    "Banco Inter" to 0xFFFF7A00.toInt(), "C6 Bank" to 0xFF242424.toInt(),
    "BTG Pactual" to 0xFF00B2A9.toInt(), "Original" to 0xFF1C1C1C.toInt())

fun bankBrandColor(bank: String): Int =
    K_BANK_BADGE_COLORS[bank] ?: K_BANK_BADGE_COLORS_LATAM[bank] ?: 0xFF5E5E67.toInt()
