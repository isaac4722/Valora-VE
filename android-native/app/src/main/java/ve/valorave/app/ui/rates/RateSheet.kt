package ve.valorave.app.ui.rates

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import ve.valorave.app.core.fmtRate
import ve.valorave.app.core.parseLocaleNum
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.core.ConversionPlan
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.data.HistPoint
import ve.valorave.app.core.PairRateOption
import ve.valorave.app.core.RateContext
import ve.valorave.app.core.RateEntry
import ve.valorave.app.core.RateModule
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.SourceCategory
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeFlag
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.core.moduleRateKey
import ve.valorave.app.ui.kit.toast
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── Selector de fuente de tasa (port de rate_sheet.dart · criterios v60) ────
// · Selector activo: SOLO nombre + fecha (el sello)
// · Menú: SOLO bandera + nombre — sin cálculos ni cifras
// · «Seguir usando la global» DENTRO del selector (última fila)
// · Pares sin arista directa: referenciales por puente USD + Manual del par
// · Sin promedios forzados sobre tasa directa (Criterio 1 v60)

object RateSheet {
    data class Ctx(val ctx: RateContext, val selFrom: String, val selTo: String)

    /** ¿La fuente tiene serie histórica remota? */
    fun hasSeries(sourceId: String): Boolean = sourceId in setOf(
        "ves-bcv", "eur-ves-oficial", "cop-trm", "cop-market", "brl-br",
        "mxn-banxico", "eur-usd")

    @Composable
    fun toneOf(category: SourceCategory?): Color {
        val ve = veTheme()
        return when (category) {
            SourceCategory.OFFICIAL -> ve.pos
            SourceCategory.PARALLEL -> ve.neg
            SourceCategory.MIXED -> ve.warn
            SourceCategory.MANUAL -> ve.manual
            SourceCategory.USDT -> ve.usdt
            else -> ve.fg
        }
    }

    /** Nombre corto de la fuente del par (v36 F6: sin dirección ambigua). */
    fun sourceNameFor(from: Currency, to: Currency, selFrom: String, selTo: String,
                      plan: ConversionPlan?, ctx: RateContext): String {
        // Manual del par manda
        ctx.manualPair(from, to)?.let { return "Manual del par" }
        if (plan?.direct == true && plan.sourceIds.size == 1) {
            val id = plan.sourceIds[0]
            if (id.contains("/")) return "Manual del par"
            return RateSource.of(id)?.shortLabel ?: "Referencial"
        }
        // Referencial del par (sin arista directa)
        return when {
            selFrom == "ves-avg" && from == Currency.VES -> "Promedio Referencial"
            selTo == "ves-avg" && to == Currency.VES -> "Promedio Referencial"
            else -> "Referencial"
        }
    }
}

@Composable
fun RateSheet(
    nav: NavHostController,
    from: Currency,
    to: Currency,
    module: RateModule,
    onDismiss: () -> Unit,
) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val ctx = remember(state) { store.contextOf(module) }

    // ¿El par tiene arista directa en el catálogo (Criterio 1)?
    val hasDirectEdge = RateSource.all.any { s ->
        s.live && ((s.base == from && s.quote == to) || (s.base == to && s.quote == from))
    }
    val manualPair = ctx.manualPair(from, to)
    // Opciones referenciales (Criterio 2/3/4: sin promedio COP↔VES).
    val referentials: List<PairRateOption> = if (hasDirectEdge || manualPair != null)
        emptyList() else ctx.referentialOptions(from, to)

    // Familia elegible del par: la divisa no-USD (o quote).
    val familyCurrency = when {
        to != Currency.USD -> to
        from != Currency.USD -> from
        else -> to
    }
    val familySources = RateSource.sourcesFor(familyCurrency)
    val selectedId = ctx.sel(familyCurrency)

    // ¿Override del módulo? → «Seguir usando la global»
    val key = moduleRateKey(module.code, familyCurrency.code)
    val hasOverride = state.data.settings.rateSourcesByModule.containsKey(key)

    VeSheet(onDismiss = onDismiss, title = "Fuente de tasa · ${familyCurrency.label}") {
        if (manualPair != null || referentials.isNotEmpty() || !hasDirectEdge) {
            // ── Hoja referencial del PAR ──
            VeEyebrow("Tasa de ${from.code} → ${to.code}")
            Spacer(Modifier.height(8.dp))
            LazyColumn(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                // Opciones referenciales: SOLO tipo + bandera del destino
                items(referentials) { opt ->
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                            .clickable {
                                // Elegir el tipo: fuentes de AMBAS patas
                                store.setModuleRateSource(module, from, opt.fromSourceId)
                                store.setModuleRateSource(module, to, opt.toSourceId)
                                onDismiss()
                            }
                            .padding(horizontal = 10.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        VeFlag(to, size = 22)
                        Spacer(Modifier.width(12.dp))
                        Text(opt.label, style = VeText.body(FontWeight.W800),
                            color = RateSheet.toneOf(opt.category), modifier = Modifier.weight(1f))
                        if (opt.fromSourceId == ctx.sel(from) && opt.toSourceId == ctx.sel(to)) {
                            VeIcon("check", size = 16.dp, tint = ve.primary)
                        }
                    }
                }
                // Manual del par
                item {
                    ManualPairRow(nav, from, to, active = manualPair != null, onDismiss = onDismiss)
                }
                if (hasOverride) {
                    item {
                        SeguirGlobalRow(onClick = {
                            store.setModuleRateSource(module, from, null)
                            store.setModuleRateSource(module, to, null)
                            onDismiss()
                        })
                    }
                }
            }
        } else {
            // ── Hoja plana: SOLO bandera + nombre (v60) ──
            var openManual by remember { mutableStateOf(false) }
            var openAvg by remember { mutableStateOf(false) }
            LazyColumn(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                items(familySources) { s ->
                    val selected = s.id == selectedId
                    val sinValor = (ctx.rate(s.id) ?: 0.0) <= 0
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                            .clickable {
                                if (s.id == "ves-avg" && sinValor) {
                                    openAvg = true
                                } else if (s.category == SourceCategory.MANUAL && sinValor) {
                                    openManual = true
                                }
                                if (!(s.id == "ves-avg" && sinValor) &&
                                    !(s.category == SourceCategory.MANUAL && sinValor)) {
                                    store.setModuleRateSource(module, familyCurrency, s.id)
                                    onDismiss()
                                }
                            }
                            .padding(horizontal = 10.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        VeFlag(s.quote, size = 22)
                        Spacer(Modifier.width(12.dp))
                        Text(s.shortLabel, style = VeText.body(FontWeight.W800),
                            color = RateSheet.toneOf(s.category), modifier = Modifier.weight(1f))
                        if ((s.category == SourceCategory.MANUAL || s.id == "ves-avg")) {
                            VeIcon("pencil", size = 14.dp, tint = ve.mutedFg)
                            Spacer(Modifier.width(8.dp))
                        }
                        if (selected) VeIcon("check", size = 16.dp, tint = ve.primary)
                    }
                }
                if (hasOverride) {
                    item {
                        SeguirGlobalRow(onClick = {
                            store.setModuleRateSource(module, familyCurrency, null)
                            onDismiss()
                        })
                    }
                }
            }
            if (openManual) {
                ManualRateEditor(familyCurrency, onDone = {
                    openManual = false
                }, onSaved = {
                    store.setModuleRateSource(module, familyCurrency, selectedId)
                    onDismiss()
                })
            }
            if (openAvg) {
                AvgPointsSheet(onDismiss = { openAvg = false })
            }
        }
    }
}

@Composable
private fun SeguirGlobalRow(onClick: () -> Unit) {
    val ve = veTheme()
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
            .clickable { onClick() }
            .padding(horizontal = 10.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        VeIcon("restore", size = 16.dp, tint = ve.mutedFg)
        Spacer(Modifier.width(12.dp))
        Text("Seguir usando la global", style = VeText.body(FontWeight.W600), color = ve.fg,
            modifier = Modifier.weight(1f))
        VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
    }
}

@Composable
private fun ManualPairRow(nav: NavHostController, from: Currency, to: Currency,
                          active: Boolean, onDismiss: () -> Unit) {
    val ve = veTheme()
    var editor by remember { mutableStateOf(false) }
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
            .clickable { editor = true }
            .padding(horizontal = 10.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        VeFlag(to, size = 22)
        Spacer(Modifier.width(12.dp))
        Text("Manual del par", style = VeText.body(FontWeight.W800), color = ve.manual,
            modifier = Modifier.weight(1f))
        if (active) VeIcon("check", size = 16.dp, tint = ve.primary)
    }
    if (editor) {
        ManualPairEditor(from, to, onDone = {
            onDismiss()
        })
    }
}

/** Editor del par manual: "1 {X} = ? {Y}". */
@Composable
fun ManualPairEditor(from: Currency, to: Currency, onDone: () -> Unit) {
    val ve = veTheme()
    val context = androidx.compose.ui.platform.LocalContext.current
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val current = state.data.manualPairRates["${from.code}/${to.code}"]
        ?: state.data.manualPairRates["${to.code}/${from.code}"]?.let { 1 / it }
    var value by remember { mutableStateOf(if (current != null && current > 0) fmtRate(current) else "") }

    VeSheet(onDismiss = onDone, title = "Tasa manual del par",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    onClick = onDone, modifier = Modifier.weight(1f))
                VeBtn("Guardar", enabled = (parseLocaleNum(value) ?: 0.0) > 0,
                    onClick = {
                        val v = parseLocaleNum(value) ?: 0.0
                        if (v > 0) {
                            store.setManualPairRate(from, to, v)
                            toast(
                                context,
                                "Tasa guardada: 1 ${from.code} = ${fmtRate(v)} ${to.code}")
                        }
                        onDone()
                    }, modifier = Modifier.weight(1f))
            }
        }) {
        Text("Escribe cuánto vale 1 ${from.code} en ${to.code}.", color = ve.mutedFg, style = VeText.body())
        Spacer(Modifier.height(12.dp))
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("1 ${from.code} =", style = VeText.title(FontWeight.W700), color = ve.fg)
            VeInput(value, { value = it }, hint = "0,00", keyboardDecimal = true,
                textStyle = VeText.title(FontWeight.W600), modifier = Modifier.weight(1f))
            Text(to.code, style = VeText.title(FontWeight.W700), color = ve.fg)
        }
        Spacer(Modifier.height(10.dp))
        Text("Se usa para este par y para su inverso (${from.code} ↔ ${to.code}). Las demás conversiones siguen su fuente.",
            color = ve.faint, style = VeText.caption())
    }
}

/** Editor de tasas manuales (diálogo): "Tasa manual {CUR}". */
@Composable
fun ManualRateEditor(currency: Currency, onDone: () -> Unit, onSaved: () -> Unit = {}) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val sourceId = "${currency.code.lowercase()}-manual"
    val current = state.data.manualRates[sourceId]
    var value by remember { mutableStateOf(if (current != null && current > 0) fmtRate(current) else "") }

    VeSheet(onDismiss = onDone, title = "Tasa manual ${currency.code}",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                if (current != null && current > 0) {
                    VeBtn("Limpiar", kind = VeBtnKind.GHOST,
                        onClick = {
                            store.setManualRate(sourceId, 0.0)
                            onDone()
                        })
                }
                VeBtn("Guardar", enabled = (parseLocaleNum(value) ?: 0.0) > 0,
                    onClick = {
                        val v = parseLocaleNum(value) ?: 0.0
                        if (v > 0) {
                            store.setManualRate(sourceId, v)
                            onSaved()
                        }
                        onDone()
                    })
            }
        }) {
        Text("1 USD = ? ${currency.code}", color = ve.mutedFg, style = VeText.body())
        Spacer(Modifier.height(12.dp))
        VeInput(value, { value = it }, hint = "1 USD = ? ${currency.code}",
            keyboardDecimal = true, textStyle = VeText.title(FontWeight.W600),
            suffix = { Text(currency.code, color = ve.faint, style = VeText.body()) })
        Spacer(Modifier.height(10.dp))
        Text("Tu tasa vive solo en este teléfono y entra al cálculo al momento. No necesita conexión.",
            color = ve.faint, style = VeText.caption())
    }
}

/** Puntos del Promedio (ves-avg). */
@Composable
fun AvgPointsSheet(onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val ctx = remember(state) { store.contextOf() }
    val points = state.data.settings.avgPoints
    var selected by remember(points) { mutableStateOf(points.toSet()) }

    val candidates = listOf("ves-bcv", "usdt-ves", "ves-manual").filter {
        RateSource.of(it) != null
    }

    VeSheet(onDismiss = onDismiss, title = "Puntos del Promedio",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    onClick = onDismiss, modifier = Modifier.weight(1f))
                VeBtn("Guardar", enabled = selected.isNotEmpty(),
                    onClick = {
                        store.setAvgPoints(selected.toList())
                        onDismiss()
                    }, modifier = Modifier.weight(1f))
            }
        }) {
        Text("Elige qué tasas promedia tu Promedio — se recalcula al momento con los puntos que tengas vivos.",
            color = ve.mutedFg, style = VeText.body())
        Spacer(Modifier.height(12.dp))
        for (id in candidates) {
            val s = RateSource.of(id)!!
            val checked = id in selected
            val rate = ctx.rate(id)
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                    .clickable {
                        selected = if (checked) selected - id else selected + id
                    }
                    .padding(horizontal = 10.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                VeIcon(if (checked) "check" else "chevronRight", size = 15.dp,
                    tint = if (checked) RateSheet.toneOf(s.category) else ve.faint)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(s.shortLabel, style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text("1 ${s.base.code} → ${s.quote.code}" + if (rate > 0) " · ${fmtRate(rate)}" else " · Sin valor ahora",
                        color = ve.faint, style = VeText.caption())
                }
            }
        }
    }
}

/** Sello del selector: nombre + tinta + sello de frescura. */
@Composable
fun sourceLabelFor(
    from: Currency,
    to: Currency,
    plan: ConversionPlan?,
    ctx: RateContext,
    histPoint: HistPoint?,
    isHoy: Boolean,
    isManual: Boolean,
): Triple<String, Color, String> {
    val name = RateSheet.sourceNameFor(from, to, ctx.sel(from), ctx.sel(to), plan, ctx)
    val tone = when {
        isManual || name == "Manual del par" -> RateSheet.toneOf(SourceCategory.MANUAL)
        name.contains("Mercado") -> RateSheet.toneOf(SourceCategory.PARALLEL)
        name.contains("Promedio") -> RateSheet.toneOf(SourceCategory.MIXED)
        name.contains("Referencial") -> RateSheet.toneOf(SourceCategory.OFFICIAL)
        else -> {
            val id = plan?.sourceIds?.firstOrNull()?.let { RateSource.of(it) }
            RateSheet.toneOf(id?.category)
        }
    }
    val seal = when {
        !isHoy -> histPoint?.let { "tasa del ${it.date}" } ?: "sin datos ese día"
        isManual -> "tu tasa manual"
        plan == null -> "sin tasa"
        else -> {
            val entryId = plan.sourceIds.firstOrNull()
            if (entryId != null && entryId.contains("/")) "tu tasa manual"
            else {
                val entry = entryId?.let { Graph.instance.store.board.sources[it] }
                    ?: Graph.instance.store.data.manualRates.entries.firstOrNull { it.key == entryId }
                        ?.let { RateEntry(rate = it.value, updatedAt = java.time.LocalDateTime.now()) }
                entry?.let { timeAgo(it.updatedAt) } ?: "sin fecha aún"
            }
        }
    }
    return Triple(name, tone, seal)
}
