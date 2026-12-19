package ve.valorave.app.core

// ─── Port de lib/core/currencies.dart — dominio y motor de conversión ──────
// USD es el puente de todas las conversiones indirectas; EUR resuelve con la
// mejor arista viva de su familia (oficial ↔ oficial).

enum class Currency(val code: String, val symbol: String, val label: String, val decimals: Int) {
    USD("USD", "$", "Dólar", 2),
    VES("VES", "Bs", "Bolívar", 2),
    COP("COP", "COP", "Peso colombiano", 0),
    EUR("EUR", "€", "Euro", 2),
    BRL("BRL", "R$", "Real", 2),
    MXN("MXN", "MXN", "Peso mexicano", 2),
    USDT("USDT", "₮", "Tether", 2);

    companion object {
        private val _byCode = entries.associateBy { it.code }
        fun from(s: String?): Currency = _byCode[s?.uppercase()] ?: USD

        /** Orden canónico del foco: VES · USD · EUR · COP · BRL · MXN · USDT */
        val focus: List<Currency> = listOf(VES, USD, EUR, COP, BRL, MXN, USDT)

        /** Foco sin USD (para selects donde el dólar no compite). */
        val focusMain: List<Currency> = focus.filter { it != USD }

        /** Orden respetando la preferencia del usuario (v13). */
        fun focusOrder(userOrder: List<String>?): List<Currency> {
            if (userOrder.isNullOrEmpty()) return focus
            val valid = userOrder.mapNotNull { _byCode[it.uppercase()] }.distinct()
            val rest = focus.filter { it !in valid }
            return valid + rest
        }
    }
}

enum class SourceCategory(val label: String) {
    OFFICIAL("Oficial"), MIXED("Promedio"), PARALLEL("Mercado"),
    MANUAL("Manual"), USDT("USDT"), REFERENTIAL("Referencial");
}

enum class Country(val code: String, val label: String, val currency: Currency) {
    VE("VE", "Venezuela", Currency.VES),
    CO("CO", "Colombia", Currency.COP),
    BR("BR", "Brasil", Currency.BRL),
    MX("MX", "México", Currency.MXN),
    US("US", "Global / USD", Currency.USD);

    /** Fuentes protagonistas del país. */
    val featured: List<String>
        get() = when (this) {
            VE -> listOf("ves-bcv", "ves-avg", "usdt-ves")
            CO -> listOf("cop-trm", "cop-market")
            BR -> listOf("brl-br")
            MX -> listOf("mxn-banxico")
            US -> listOf("ves-bcv", "cop-trm", "brl-br", "mxn-banxico")
        }

    val eurSource: String
        get() = when (this) {
            VE -> "eur-ves-oficial"; CO -> "eur-cop"; BR -> "eur-brl"
            else -> "eur-ves-oficial"
        }

    companion object {
        private val _byCode = entries.associateBy { it.code }
        fun from(s: String?): Country = _byCode[s?.uppercase()] ?: VE
    }
}

/** ¿El MERCADO de esta divisa promedia sus tasas? (v60 · criterios del dueño) */
fun marketAverages(c: Currency): Boolean = c == Currency.VES

/** Fuente de tasa: 1 {base} = rate {quote}. */
class RateSource(
    val id: String,
    val currency: Currency,
    val label: String,
    val detail: String,
    val base: Currency,
    val quote: Currency,
    val live: Boolean = true,
    val category: SourceCategory = SourceCategory.OFFICIAL,
) {
    /** Nombre corto sin la dirección ambigua. */
    val shortLabel: String
        get() = if (currency != Currency.EUR) label
        else label.replace(Regex("^a\\s+"), "").replace(Regex("\\s+a\\s+Bs$"), "")

    /** Dirección explícita de la arista: `USD → VES`. */
    val pairCode: String get() = "${base.code} → ${quote.code}"

    companion object {
        val all: List<RateSource> = listOf(
            // VES
            RateSource("ves-bcv", Currency.VES, "Dólar BCV",
                "Oficial · Banco Central de Venezuela", Currency.USD, Currency.VES),
            RateSource("ves-avg", Currency.VES, "Promedio",
                "Promedia las tasas que elijas", Currency.USD, Currency.VES,
                live = false, category = SourceCategory.MIXED),
            RateSource("ves-manual", Currency.VES, "Manual",
                "Tu propia tasa en VES por USD", Currency.USD, Currency.VES,
                live = false, category = SourceCategory.MANUAL),
            // COP
            RateSource("cop-trm", Currency.COP, "TRM", "Superfinanciera",
                Currency.USD, Currency.COP),
            RateSource("cop-market", Currency.COP, "Mercado", "DolarAPI Colombia",
                Currency.USD, Currency.COP, category = SourceCategory.PARALLEL),
            RateSource("cop-avg", Currency.COP, "Promedio", "Promedia TRM y Mercado",
                Currency.USD, Currency.COP, live = false, category = SourceCategory.MIXED),
            RateSource("cop-manual", Currency.COP, "Manual",
                "Tu propia tasa en COP por USD", Currency.USD, Currency.COP,
                live = false, category = SourceCategory.MANUAL),
            // BRL
            RateSource("brl-br", Currency.BRL, "Brasil", "Cotización oficial de Brasil",
                Currency.USD, Currency.BRL),
            RateSource("brl-manual", Currency.BRL, "Manual",
                "Tu propia tasa en BRL por USD", Currency.USD, Currency.BRL,
                live = false, category = SourceCategory.MANUAL),
            // MXN
            RateSource("mxn-banxico", Currency.MXN, "Banxico", "Banco de México",
                Currency.USD, Currency.MXN),
            RateSource("mxn-manual", Currency.MXN, "Manual",
                "Tu propia tasa en MXN por USD", Currency.USD, Currency.MXN,
                live = false, category = SourceCategory.MANUAL),
            // EUR: aristas emparejadas
            RateSource("eur-ves-oficial", Currency.EUR, "Oficial a Bs",
                "EUR Oficial a Bs · Dólar BCV", Currency.EUR, Currency.VES),
            RateSource("eur-cop", Currency.EUR, "a COP", "EUR a COP · DolarAPI Colombia",
                Currency.EUR, Currency.COP),
            RateSource("eur-brl", Currency.EUR, "a BRL", "EUR a BRL · Brasil",
                Currency.EUR, Currency.BRL),
            RateSource("eur-usd", Currency.EUR, "Euro BCE", "Banco Central Europeo",
                Currency.USD, Currency.EUR),
            // USDT
            RateSource("usdt-ves", Currency.USDT, "USDT", "Referencia P2P · mercado local",
                Currency.USDT, Currency.VES, category = SourceCategory.USDT),
            RateSource("usdt-usd", Currency.USDT, "Global", "Precio global del tether",
                Currency.USDT, Currency.USD, category = SourceCategory.USDT),
            RateSource("usdt-manual", Currency.USDT, "Manual",
                "Tu propia tasa en Bs por USDT", Currency.USDT, Currency.VES,
                live = false, category = SourceCategory.MANUAL),
            RateSource("eur-manual", Currency.EUR, "Manual",
                "Tu propia tasa en USD por EUR", Currency.EUR, Currency.USD,
                live = false, category = SourceCategory.MANUAL),
        )

        private val byId = all.associateBy { it.id }
        private val USD_SRC = RateSource("usd", Currency.USD, "Dólar", "Referencia",
            Currency.USD, Currency.USD)

        /** El store RECHAZA ids desconocidos. */
        fun of(id: String?): RateSource? =
            if (id == null) null else byId[id] ?: (if (id == "usd") USD_SRC else null)

        fun sourcesFor(c: Currency): List<RateSource> = all.filter { it.currency == c }

        /** v15 oficiales por defecto (§1.10). */
        val defaultSource: Map<Currency, String> = mapOf(
            Currency.USD to "usd", Currency.VES to "ves-bcv", Currency.COP to "cop-trm",
            Currency.EUR to "eur-ves-oficial", Currency.BRL to "brl-br",
            Currency.MXN to "mxn-banxico", Currency.USDT to "usdt-ves")

        /** ¿El id es válido para esta divisa (con fallback al default)? */
        fun validSourceId(c: Currency, id: String?): String {
            if (id == null) return defaultSource[c]!!
            val s = of(id)
            return if (s != null && s.currency == c) s.id else defaultSource[c]!!
        }
    }
}

/** Nombres cortos del grupo de fuentes en el Conversor (v15). */
val convSourceNames = mapOf(
    "ves-bcv" to "Dólar BCV", "ves-avg" to "Promedio", "ves-manual" to "Manual",
    "cop-trm" to "TRM", "cop-market" to "Mercado", "cop-avg" to "Promedio",
    "cop-manual" to "Manual", "brl-br" to "Real", "brl-manual" to "Manual",
    "mxn-banxico" to "Banxico", "mxn-manual" to "Manual",
    "eur-ves-oficial" to "EUR Oficial", "eur-cop" to "EUR a COP",
    "eur-brl" to "EUR a BRL", "eur-usd" to "Euro BCE",
    "usdt-ves" to "USDT", "usdt-usd" to "Tether global",
    "usdt-manual" to "Manual", "eur-manual" to "Manual",
)

class ConversionPlan(
    val rate: Double,
    val path: List<Currency>,
    val sourceIds: List<String>,
    val direct: Boolean = false,
)

class ReferentialCross(
    val rate: Double,
    val status: RateStatus,
    val fromSource: String,
    val toSource: String,
) {
    val label: String get() = "Oficial Referencial · puente USD"
}

class PairRateOption(
    val category: SourceCategory,
    val rate: Double,
    val fromSourceId: String,
    val toSourceId: String,
    val label: String,
)

class EurResolution(val eurPerUSD: Double, val edge: RateSource, val pairId: String)

/** Contexto de tasas resuelto y motor de conversión. */
class RateContext(
    val rates: Map<String, Double>,
    val selected: Map<Currency, String>,
    val avgPoints: List<String> = listOf("ves-bcv", "usdt-ves"),
    val manualPairs: Map<String, Double> = emptyMap(),
    val entryStatus: Map<String, String> = emptyMap(),
) {
    fun manualPair(from: Currency, to: Currency): Double? {
        if (from == to) return null
        val d = manualPairs["${from.code}/${to.code}"]
        if (d != null && d > 0) return d
        val i = manualPairs["${to.code}/${from.code}"]
        if (i != null && i > 0) return 1 / i
        return null
    }

    fun rate(sourceId: String): Double = rates[sourceId] ?: 0.0
    fun sel(c: Currency): String = selected[c] ?: RateSource.defaultSource[c] ?: ""

    fun activeRate(c: Currency): Double {
        if (c == Currency.USD) return 1.0
        val id = sel(c)
        val def = RateSource.of(id)
        if (def?.category == SourceCategory.MANUAL) return rate(id)
        if (id == "ves-avg") return avgVes()
        return rate(id)
    }

    /** ves-avg derivado local: promedio de los PUNTOS con valor > 0. */
    fun avgVes(): Double {
        val vivos = avgPoints.filter { it != "ves-avg" }
            .map { rate(it) }.filter { it > 0 }
        if (vivos.isEmpty()) return 0.0
        return vivos.average()
    }

    /** cop-avg derivado local: (TRM + Mercado) / 2. */
    fun avgCop(): Double {
        val trm = rate("cop-trm"); val mkt = rate("cop-market")
        val vivos = listOfNotNull(if (trm > 0) trm else null, if (mkt > 0) mkt else null)
        if (vivos.isEmpty()) return 0.0
        return vivos.average()
    }

    fun statusOf(sourceId: String): RateStatus =
        if (entryStatus.containsKey(sourceId)) RateStatus.parse(entryStatus[sourceId])
        else RateStatus.OK

    /** Tasa DERIVADA DEL DÓLAR (Regla 1): unidades de la moneda objetivo por USD. */
    fun usdDerived(sourceId: String): Double? {
        val def = RateSource.of(sourceId) ?: return null
        val r = rate(sourceId)
        if (r <= 0 || !r.isFinite()) return null
        if (def.base == Currency.USD) return r
        if (sourceId == "usdt-ves") return r
        val pair = when (sourceId) {
            "eur-ves-oficial" -> "ves-bcv"
            "eur-cop" -> "cop-trm"
            "eur-brl" -> "brl-br"
            else -> null
        }
        if (pair != null) {
            val q = rate(pair)
            return if (q > 0 && q.isFinite()) q / r else null
        }
        if (sourceId == "eur-manual") return 1 / r
        return null
    }

    /** Cruce OFICIAL-REFERENCIAL (Regla 2). */
    fun referentialCross(from: Currency, to: Currency): ReferentialCross? {
        if (from == to) return null
        val fromU = officialUnitsPerUsd(from)
        val toU = officialUnitsPerUsd(to)
        if (fromU == null || fromU.second <= 0 || toU == null || toU.second <= 0) return null
        return ReferentialCross(
            rate = toU.second / fromU.second,
            status = RateStatus.worst(listOf(fromU.first, toU.first)),
            fromSource = fromU.third,
            toSource = toU.third,
        )
    }

    /** Opciones de tasa referencial del PAR (v59/v60 · Regla 2 bis). */
    fun referentialOptions(from: Currency, to: Currency): List<PairRateOption> {
        if (from == to) return emptyList()
        // Criterio 1: existe tasa directa de API → nada forzado encima.
        val tieneDirectaDeApi = RateSource.all.any { s ->
            s.live && ((s.base == from && s.quote == to) || (s.base == to && s.quote == from))
        }
        if (tieneDirectaDeApi) return emptyList()
        val out = ArrayList<PairRateOption>()
        // 1 · Oficial Referencial
        val off = referentialCross(from, to)
        if (off != null && off.rate > 0) {
            out.add(PairRateOption(SourceCategory.OFFICIAL, off.rate,
                off.fromSource, off.toSource, "Oficial Referencial"))
        }
        // 2 · Mercado Referencial
        val fm = marketUnitsPerUsd(from)
        val tm = marketUnitsPerUsd(to)
        if (fm != null && fm.second > 0 && tm != null && tm.second > 0) {
            out.add(PairRateOption(SourceCategory.PARALLEL, tm.second / fm.second,
                fm.first, tm.first, "Mercado Referencial"))
        }
        // 3 · Promedio Referencial: SOLO cuando AMBOS mercados promedian (v60)
        if (marketAverages(from) && marketAverages(to)) {
            val fa = avgUnitsPerUsd(from)
            val ta = avgUnitsPerUsd(to)
            if (fa != null && fa.second > 0 && ta != null && ta.second > 0) {
                out.add(PairRateOption(SourceCategory.MIXED, ta.second / fa.second,
                    fa.first, ta.first, "Promedio Referencial"))
            }
        }
        return out
    }

    private fun marketUnitsPerUsd(c: Currency): Pair<String, Double>? = when (c) {
        Currency.VES -> nonZero("usdt-ves")
        Currency.COP -> nonZero("cop-market")
        Currency.USDT -> nonZero("usdt-usd")
        else -> null
    }

    private fun avgUnitsPerUsd(c: Currency): Pair<String, Double>? = when (c) {
        Currency.VES -> avgNonZero("ves-avg", avgVes())
        Currency.COP -> avgNonZero("cop-avg", avgCop())
        else -> null
    }

    private fun nonZero(id: String): Pair<String, Double>? {
        val r = rate(id)
        return if (r > 0 && r.isFinite()) id to r else null
    }

    private fun avgNonZero(id: String, v: Double): Pair<String, Double>? =
        if (v > 0 && v.isFinite()) id to v else null

    /** Unidades oficiales por USD + estatus + fuente bancaria (Regla 2.2). */
    private fun officialUnitsPerUsd(c: Currency): Triple<RateStatus, Double, String>? {
        when (c) {
            Currency.USD -> return Triple(RateStatus.OK, 1.0, "usd")
            Currency.USDT -> return null
            else -> {}
        }
        val (r, src) = when (c) {
            Currency.VES -> rate("ves-bcv") to "ves-bcv"
            Currency.COP -> rate("cop-trm") to "cop-trm"
            Currency.BRL -> rate("brl-br") to "brl-br"
            Currency.MXN -> rate("mxn-banxico") to "mxn-banxico"
            Currency.EUR -> {
                val direct = rate("eur-usd")
                if (direct > 0) return Triple(statusOf("eur-usd"), direct, "eur-usd")
                val eur = resolveEur() ?: return null
                if (eur.eurPerUSD <= 0) return null
                return Triple(statusOf(eur.edge.id), eur.eurPerUSD, eur.edge.id)
            }
            else -> return null
        }
        if (r <= 0 || !r.isFinite()) return null
        return Triple(statusOf(src), r, src)
    }

    /** Resuelve EUR → mejores aristas (familia emparejada EUR↔USD). */
    fun resolveEur(): EurResolution? {
        val fallbackOrder = listOf(
            "eur-ves-oficial", "eur-brl", "eur-cop", "eur-usd", "eur-manual")
        val pairSource = mapOf(
            "eur-ves-oficial" to "ves-bcv",
            "eur-cop" to "cop-trm",
            "eur-brl" to "brl-br",
        )
        for (id in listOf(sel(Currency.EUR)) + fallbackOrder) {
            val def = RateSource.of(id) ?: continue
            val r = rate(def.id)
            if (r <= 0) continue
            if (def.base == Currency.USD && def.quote == Currency.EUR)
                return EurResolution(r, def, "usd")
            if (def.base != Currency.EUR) continue
            if (def.quote == Currency.USD)
                return EurResolution(r, def, "usd")
            val pairId = pairSource[def.id] ?: sel(def.quote)
            val pairDef = RateSource.of(pairId) ?: continue
            if (pairDef.base != Currency.USD || pairDef.quote != def.quote) continue
            val q = rate(pairDef.id)
            if (q <= 0) continue
            return EurResolution(q / r, def, pairDef.id)
        }
        return null
    }

    /** Unidades de [c] por 1 USD (recursivo con guard anti-ciclo). */
    fun unitsPerUSD(c: Currency, visited: MutableSet<Currency>? = null): Double? {
        if (c == Currency.USD) return 1.0
        val vis = visited ?: mutableSetOf()
        if (vis.contains(c)) return null
        vis.add(c)
        val mpDirect = manualPair(Currency.USD, c)
        if (mpDirect != null && mpDirect > 0) return mpDirect
        val mpInverse = manualPair(c, Currency.USD)
        if (mpInverse != null && mpInverse > 0) return 1 / mpInverse
        if (c == Currency.EUR) return resolveEur()?.eurPerUSD
        val def = RateSource.of(sel(c)) ?: return null
        val r = rate(def.id)
        if (r <= 0) return null
        if (def.id == "ves-avg") return avgVes().takeIf { it > 0 }
        if (def.base == Currency.USD && def.quote == c) return r
        val quoteU = unitsPerUSD(def.quote, vis) ?: return null
        return quoteU / r
    }

    /** Plan de conversión from → to con ruta legible. */
    fun plan(from: Currency, to: Currency): ConversionPlan? {
        if (from == to) return null
        // 0) Par manual del usuario: manda sobre cualquier arista viva.
        val mp = manualPair(from, to)
        if (mp != null) {
            return ConversionPlan(mp, listOf(from, to), listOf("${from.code}/${to.code}"), true)
        }
        // 1) Arista directa definida por la fuente seleccionada de from/to.
        for (c in listOf(from, to)) {
            val def = RateSource.of(sel(c)) ?: continue
            val r = rate(def.id)
            if (r <= 0) continue
            if (def.base == from && def.quote == to)
                return ConversionPlan(r, listOf(from, to), listOf(def.id), true)
            if (def.base == to && def.quote == from)
                return ConversionPlan(1 / r, listOf(from, to), listOf(def.id), true)
        }
        // 2) Puente EUR VISIBLE con ruta de 4 tramos.
        if (from == Currency.EUR && to != Currency.USD) {
            val eur = resolveEur()
            val tU = unitsPerUSD(to)
            if (eur != null && tU != null && tU > 0) {
                return ConversionPlan(
                    tU / eur.eurPerUSD,
                    if (eur.edge.quote == Currency.USD || eur.edge.quote == to ||
                        eur.edge.base == Currency.USD) listOf(from, Currency.USD, to)
                    else listOf(from, eur.edge.quote, Currency.USD, to),
                    listOf(eur.edge.id, eur.pairId, sel(to)),
                )
            }
        }
        if (to == Currency.EUR && from != Currency.USD) {
            val eur = resolveEur()
            val fU = unitsPerUSD(from)
            if (eur != null && fU != null && fU > 0) {
                return ConversionPlan(
                    eur.eurPerUSD / fU,
                    if (eur.edge.quote == Currency.USD || eur.edge.quote == from ||
                        eur.edge.base == Currency.USD) listOf(from, Currency.USD, to)
                    else listOf(from, Currency.USD, eur.edge.quote, to),
                    listOf(sel(from), eur.pairId, eur.edge.id),
                )
            }
        }
        // 3) Vía dólar (puente invisible para no-EUR).
        val fU = unitsPerUSD(from)
        val tU = unitsPerUSD(to)
        if (fU != null && fU > 0 && tU != null && tU > 0) {
            return ConversionPlan(tU / fU, listOf(from, Currency.USD, to),
                listOf(sel(from), sel(to)))
        }
        return null
    }

    fun convert(amount: Double, from: Currency, to: Currency): Double {
        if (amount <= 0 || from == to) return amount
        val p = plan(from, to) ?: return 0.0
        return amount * p.rate
    }

    fun toUSD(amount: Double, currency: Currency): Double {
        if (currency == Currency.USD) return amount
        val u = unitsPerUSD(currency) ?: return 0.0
        if (u <= 0) return 0.0
        return amount / u
    }

    /** Brecha del mercado vs el Dólar BCV (VES) en %: (USDT/BCV − 1). */
    fun gapPct(): Double? {
        val b = rate("ves-bcv"); val m = rate("usdt-ves")
        if (b <= 0 || m <= 0) return null
        return (m / b - 1) * 100
    }
}
