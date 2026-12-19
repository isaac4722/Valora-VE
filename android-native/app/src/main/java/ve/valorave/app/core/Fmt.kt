package ve.valorave.app.core

import java.time.LocalDate
import java.time.LocalDateTime
import java.util.Locale

// ─── Port de lib/core/fmt.dart — formato es-VE «1.234,56» ─────────────────

val K_MESES = listOf("enero", "febrero", "marzo", "abril", "mayo", "junio",
    "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre")

val K_DIAS = listOf("lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo")

/** Número es-VE: 1.234,56 (negativos con − inicial). */
fun fmtNum(v: Double, decimals: Int = 2): String {
    if (v.isNaN() || v.isInfinite()) return "—"
    val abs = Math.abs(v)
    val dec = decimals.coerceIn(0, 6)
    val nf = java.text.NumberFormat.getIntegerInstance(Locale("es", "VE")).apply {
        maximumFractionDigits = dec
        minimumFractionDigits = dec
        isGroupingUsed = true
    }
    val s = nf.format(abs)
    return if (v < 0) "−$s" else s
}

/** Decimales inteligentes (<1 → 4, <100 → 2, sino moneda; COP 0). */
fun smartDecimals(v: Double, c: Currency): Int {
    if (c == Currency.COP) return 0
    val abs = Math.abs(v)
    if (abs > 0 && abs < 1) return 4
    return c.decimals
}

/** Monto de divisa con símbolo SIEMPRE después del número. */
fun fmtCurrency(v: Double, c: Currency, withCode: Boolean = false): String {
    val dec = smartDecimals(v, c)
    val n = fmtNum(v, dec)
    val sym = if (withCode) c.code else c.symbol
    return "$n $sym"
}

fun fmtMoney(v: Double, c: Currency): String = fmtNum(v, smartDecimals(v, c))
fun fmtUSD(v: Double): String = fmtCurrency(v, Currency.USD)
fun fmtBS(v: Double): String = fmtCurrency(v, Currency.VES)

/** Tasa: ≥100 → 2 dec · ≥1 → 4 dec · <1 → 6 dec. */
fun fmtRate(v: Double): String {
    if (v.isNaN() || v.isInfinite()) return "—"
    val a = Math.abs(v)
    val dec = if (a >= 100) 2 else if (a >= 1) 4 else 6
    return fmtNum(v, dec)
}

/** Tasa EUR: siempre 4 decimales. */
fun fmtEurRate(v: Double): String = fmtNum(v, 4)

/** Precisión elegida (2..6; «Completo» = todos los decimales reales). */
fun fmtRatePrecise(v: Double, precision: Int): String {
    val dec = precision.coerceIn(2, 6)
    return if (dec >= 6) fmtNumFull(v) else fmtNum(v, dec)
}

/** TODOS los decimales REALES, sin ceros de relleno. */
fun fmtNumFull(v: Double): String {
    if (v.isNaN() || v.isInfinite()) return "—"
    val raw = Math.abs(v).toString()
    if (raw.contains('e') || raw.contains('E')) {
        var s = fmtNum(v, 6)
        if (s.contains(',')) {
            s = s.replace(Regex("0+$"), "").replace(Regex(",$"), "")
        }
        return s
    }
    val dot = raw.indexOf('.')
    val intDigits = if (dot < 0) raw else raw.substring(0, dot)
    var decDigits = if (dot < 0) "" else raw.substring(dot + 1)
    decDigits = decDigits.replace(Regex("0+$"), "")
    val grouped = groupThousandsDigits(intDigits)
    val body = if (decDigits.isEmpty()) grouped else "$grouped,$decDigits"
    return if (v < 0) "−$body" else body
}

private fun groupThousandsDigits(digits: String): String {
    val sb = StringBuilder()
    val n = digits.length
    for (i in 0 until n) {
        sb.append(digits[i])
        val restantes = n - 1 - i
        if (restantes > 0 && restantes % 3 == 0) sb.append('.')
    }
    return sb.toString()
}

/** Monto con la precisión elegida; COP conserva 0 decimales. */
fun fmtMoneyPrecise(v: Double, c: Currency, precision: Int): String {
    if (c == Currency.COP) return fmtNum(v, 0)
    val dec = precision.coerceIn(2, 6)
    return if (dec >= 6) fmtNumFull(v) else fmtNum(v, dec)
}

/** Porcentaje con signo: «+2,1 %». */
fun fmtPct(v: Double, decimals: Int = 1, forceSign: Boolean = false): String {
    val s = fmtNum(Math.abs(v), decimals)
    val sign = if (v > 0) "+" else if (v < 0) "−" else if (forceSign) "+" else ""
    return "$sign$s %"
}

private val MESES_CORTOS = arrayOf("ene", "feb", "mar", "abr", "may", "jun",
    "jul", "ago", "sep", "oct", "nov", "dic")

/** «02-feb-2026». */
fun fmtDate(d: LocalDate): String =
    String.format(Locale.ROOT, "%02d-%s-%d", d.dayOfMonth, MESES_CORTOS[d.monthValue - 1], d.year)

fun fmtDate(d: LocalDateTime): String = fmtDate(d.toLocalDate())

/** «02-feb-2026 14:30». */
fun fmtDateTime(d: LocalDateTime): String =
    "${fmtDate(d)} ${String.format(Locale.ROOT, "%02d:%02d", d.hour, d.minute)}"

/** Fecha larga: «sábado, 6 de septiembre de 2026». */
fun fmtDateLong(d: LocalDateTime): String =
    "${K_DIAS[d.dayOfWeek.value - 1]}, ${d.dayOfMonth} de ${K_MESES[d.monthValue - 1]} de ${d.year}"

fun fmtDateLong(d: LocalDate): String =
    "${K_DIAS[d.dayOfWeek.value - 1]}, ${d.dayOfMonth} de ${K_MESES[d.monthValue - 1]} de ${d.year}"

/** Mes corto: «sep». */
fun fmtMesCorto(month: Int): String = K_MESES[month - 1].substring(0, 3)

/** Saludo por hora. */
fun saludo(d: LocalDateTime = LocalDateTime.now()): String =
    if (d.hour < 12) "Buenos días" else if (d.hour < 19) "Buenas tardes" else "Buenas noches"

/** Días completos desde [then]. */
fun daysSince(then: LocalDateTime, now: LocalDateTime = LocalDateTime.now()): Int =
    now.toLocalDate().toEpochDay().toInt() - then.toLocalDate().toEpochDay().toInt()

/** «hace instantes / hace X min / hace X h / hace X d». */
fun timeAgo(then: LocalDateTime, now: LocalDateTime = LocalDateTime.now()): String {
    val diff = java.time.Duration.between(then, now)
    val mins = diff.toMinutes()
    if (mins < 1) return "hace instantes"
    if (mins < 60) return "hace ${mins} min"
    if (diff.toHours() < 24) return "hace ${diff.toHours()} h"
    if (diff.toDays() < 30) return "hace ${diff.toDays()} d"
    return fmtDate(then)
}

/** Texto de arista: «1 USD = 915,38 VES». */
fun sourceEdgeText(s: RateSource, rate: Double): String =
    "1 ${s.base.code} = ${if (s.currency == Currency.EUR) fmtEurRate(rate) else fmtRate(rate)} ${s.quote.code}"

/** Etiqueta de presentación + tamaño: «1 kg» · «2 L» · «Paquete 4 pzas». */
fun presentationLabel(p: Product): String = when (p.presentation) {
    Presentation.UNIT -> "Unidad"
    Presentation.WEIGHT -> {
        val g = p.size
        if (g >= 1000) "${fmtNum(g / 1000, if (g % 1000 == 0.0) 0 else 2)} kg"
        else "${fmtNum(g, 0)} g"
    }
    Presentation.VOLUME -> {
        val ml = p.size
        if (ml >= 1000) "${fmtNum(ml / 1000, if (ml % 1000 == 0.0) 0 else 2)} L"
        else "${fmtNum(ml, 0)} ml"
    }
    Presentation.PACK -> "Paquete · ${fmtNum(p.size, 0)} pzas"
}

/** Unidad base del producto ('kg', 'L', 'pza'…). */
fun baseUnitLabel(p: Product): String = when (p.presentation) {
    Presentation.UNIT -> "pza"
    Presentation.WEIGHT -> "kg"
    Presentation.VOLUME -> "L"
    Presentation.PACK -> "pza"
}

/** Precio por unidad base (USD): g→kg, ml→L, pzas→pza. */
fun pricePerBase(r: PriceRecord, p: Product): Double? {
    if (p.size <= 0) return null
    return when (p.presentation) {
        Presentation.WEIGHT -> r.price * 1000 / p.size
        Presentation.VOLUME -> r.price * 1000 / p.size
        Presentation.UNIT, Presentation.PACK -> r.price / p.size
    }
}

// ─── Parsers tolerantes ─────────────────────────────────────────────────────

/** Acepta «1.234,56», «1234.56», «$915,38», «Bs. 40». */
fun parseLocaleNum(raw: String?): Double? {
    if (raw == null) return null
    var s = raw.trim()
    if (s.isEmpty()) return null
    s = s.replace(Regex("[\\s\\u00A0]"), "")
    s = s.replace(Regex("[^0-9.,\\u2212\\-+]"), "")
    s = s.replace(Regex("^[.,]+"), "")
    if (s.isEmpty()) return null
    val lastComma = s.lastIndexOf(',')
    val lastDot = s.lastIndexOf('.')
    var normalized: String
    if (lastComma > lastDot) {
        normalized = s.replace(".", "").replace(",", ".")
    } else if (lastDot > lastComma) {
        val decimals = s.length - lastDot - 1
        val intPart = s.substring(0, lastDot).replace(Regex("[^0-9]"), "")
        val intIsZero = Regex("^0*$").matches(intPart)
        val isThousandSep = lastDot > 0 && decimals >= 3 && !s.contains(',') && !intIsZero
        normalized = when {
            lastComma >= 0 -> s.replace(".", "").replace(",", ".")
            isThousandSep -> s.replace(".", "")
            else -> s
        }
    } else {
        normalized = s
    }
    normalized = normalized.replace('−', '-')
    return normalized.toDoubleOrNull()
}

fun parseDateField(v: Any?): LocalDateTime? = dtOf(v)

// ─── CSV (RFC 4180) ─────────────────────────────────────────────────────────

/** Serializa filas a CSV con delimitador y CRLF. */
fun toCSV(rows: List<List<String>>, delimiter: String = ","): String {
    val sb = StringBuilder()
    for (row in rows) {
        val cells = row.joinToString(delimiter) { cell ->
            val needs = cell.contains(delimiter) || cell.contains("\"") ||
                cell.contains("\n") || cell.contains("\r")
            if (needs) "\"" + cell.replace("\"", "\"\"") + "\"" else cell
        }
        sb.append(cells).append("\r\n")
    }
    return sb.toString()
}

/** Parsea CSV tolerante: detecta delimitador, soporta «""» y \n embebido. */
fun parseCSV(text: String): List<List<String>> {
    var input = text
    if (input.startsWith("﻿")) input = input.substring(1)
    val semis = input.count { it == ';' }
    val commas = input.count { it == ',' }
    val delimiter = if (semis > commas) ';' else ','
    val rows = ArrayList<List<String>>()
    val row = ArrayList<String>()
    val cell = StringBuilder()
    var inQuotes = false
    var i = 0
    while (i < input.length) {
        val ch = input[i]
        if (inQuotes) {
            if (ch == '"') {
                if (i + 1 < input.length && input[i + 1] == '"') {
                    cell.append('"'); i += 2; continue
                }
                inQuotes = false; i++; continue
            }
            cell.append(ch); i++; continue
        }
        when {
            ch == '"' -> { inQuotes = true; i++ }
            ch == delimiter -> { row.add(cell.toString()); cell.setLength(0); i++ }
            ch == '\n' || ch == '\r' -> {
                row.add(cell.toString()); cell.setLength(0)
                rows.add(ArrayList(row)); row.clear()
                if (ch == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++
                i++
            }
            else -> { cell.append(ch); i++ }
        }
    }
    if (cell.isNotEmpty() || row.isNotEmpty()) {
        row.add(cell.toString()); rows.add(ArrayList(row))
    }
    return rows.map { r -> r.map { c -> c.trim() } }
        .filter { r -> r.any { c -> c.isNotEmpty() } }
}

/** Normaliza texto para búsqueda sin acentos (fold). */
fun fold(s: String): String {
    val lower = s.lowercase()
    val withDiacritics = "áéíóúüñÁÉÍÓÚÜÑ"
    val without = "aeiouunaeiouun"
    val sb = StringBuilder()
    for (ch in lower) {
        val idx = withDiacritics.indexOf(ch)
        sb.append(if (idx >= 0) without[idx] else ch)
    }
    return sb.toString()
}

/** ISO local sin zona (YYYY-MM-DD) — la clave de los snapshots. */
fun isoDay(d: LocalDateTime): String = SnapshotPoint.dayKey(d.toLocalDate())

/** Rótulo «DD/MM/YYYY». */
fun fmtFechaCampo(d: LocalDateTime?): String = if (d == null) "" else
    String.format(Locale.ROOT, "%02d/%02d/%d", d.dayOfMonth, d.monthValue, d.year)
