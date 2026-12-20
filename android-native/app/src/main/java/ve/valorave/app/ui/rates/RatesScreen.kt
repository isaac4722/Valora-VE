package ve.valorave.app.ui.rates

import androidx.compose.foundation.background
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtRate
import ve.valorave.app.core.timeAgo
import ve.valorave.app.data.snapshotSeries
import ve.valorave.app.ui.theme.veTheme
import java.time.LocalDate
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.converter.CurrencyPickerSheet
import ve.valorave.app.core.CustomRate
import ve.valorave.app.ui.kit.GapChip
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.RateEntry
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.SourceCategory
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeCard
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeFlag
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.charts.VeSparkline
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.foundation.layout.navigationBarsPadding

// ─── Tasas (port de rates_screen.dart) ──────────────────────────────────────

@Composable
fun RatesScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val ctx = remember(state) { store.contextOf() }

    var from by remember { mutableStateOf(Currency.USD) }
    var to by remember { mutableStateOf(Currency.VES) }
    var pickFrom by remember { mutableStateOf(false) }
    var pickTo by remember { mutableStateOf(false) }
    var manualPair by remember { mutableStateOf(false) }

    val plan = ctx.plan(from, to)
    val manualPairRate = ctx.manualPair(from, to)

    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState())
            .navigationBarsPadding().padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.clip(RoundedCornerShape(20.dp)).size(40.dp)
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Text("Tasas", style = VeText.display(FontWeight.W600), color = ve.fg,
                modifier = Modifier.weight(1f))
            Box(Modifier.clip(RoundedCornerShape(20.dp)).size(40.dp)
                .clickable { nav.navigate("ajustes") }, contentAlignment = Alignment.Center) {
                VeIcon("settings2", size = 20.dp, tint = ve.fg)
            }
        }

        // ── Héroe CUALQUIER PAR ──
        VeCard {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                PairSelect("DE", from) { pickFrom = true }
                Spacer(Modifier.width(8.dp))
                Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp)).clickable {
                    val f = from; from = to; to = f
                }, contentAlignment = Alignment.Center) {
                    VeIcon("arrowLeftRight", size = 16.dp, tint = ve.mutedFg)
                }
                Spacer(Modifier.width(8.dp))
                PairSelect("A", to) { pickTo = true }
            }
            Spacer(Modifier.height(14.dp))
            if (from == to) {
                Text("Elige dos divisas distintas para fijar una tasa",
                    color = ve.mutedFg, style = VeText.body())
            } else {
                val rateText = when {
                    manualPairRate != null -> fmtRate(manualPairRate)
                    plan != null -> fmtRate(plan.rate)
                    else -> "—"
                }
                Text("1 ${from.code} =", style = VeText.title(FontWeight.W600), color = ve.mutedFg)
                Text("$rateText ${to.code}", style = VeText.tabularDisplay(FontWeight.W600),
                    color = ve.fg)
                Spacer(Modifier.height(6.dp))
                Text(
                    when {
                        manualPairRate != null -> "Tasa manual tuya · el inverso se calcula solo"
                        plan?.direct == true -> "Tasa directa de la fuente"
                        plan != null -> "Tasa cruzada por USD · el inverso se calcula solo"
                        else -> "Sin tasa para este par"
                    },
                    color = ve.mutedFg, style = VeText.body())
                Spacer(Modifier.height(14.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    VeBtn(
                        if (manualPairRate != null) "Editar tasa manual" else "Fijar tasa manual",
                        kind = VeBtnKind.SECONDARY,
                        icon = { VeIcon("pencil", size = 15.dp, tint = ve.fg) },
                        onClick = { manualPair = true })
                    if (manualPairRate != null) {
                        VeBtn("Quitar", kind = VeBtnKind.GHOST,
                            onClick = { store.setManualPairRate(from, to, 0.0) })
                    }
                }
            }
        }

        // ── Tus tasas de par ──
        if (state.data.manualPairRates.isNotEmpty()) {
            VeCard {
                VeEyebrow("Tus tasas de par", hint = "Las que fijaste a mano")
                Spacer(Modifier.height(8.dp))
                for ((k, v) in state.data.manualPairRates) {
                    val parts = k.split("/")
                    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Text("1 ${parts.getOrNull(0)} = ${fmtRate(v)} ${parts.getOrNull(1)}",
                            color = ve.fg, style = VeText.tabularBody(FontWeight.W600),
                            modifier = Modifier.weight(1f))
                        Box(Modifier.clip(RoundedCornerShape(18.dp)).size(34.dp)
                            .clickable {
                                val a = Currency.from(parts.getOrNull(0))
                                val b = Currency.from(parts.getOrNull(1))
                                store.setManualPairRate(a, b, 0.0)
                            }, contentAlignment = Alignment.Center) {
                            VeIcon("trash2", size = 15.dp, tint = ve.destructive)
                        }
                    }
                }
            }
        }

        // ── Cotización principal ──
        val board = state.data.board
        if (board.isEmpty) {
            VeCard {
                Text("Cotización principal",
                    style = VeText.title(FontWeight.W600), color = ve.fg)
                Spacer(Modifier.height(8.dp))
                val offline = state.data.settings.offlineMode
                Text(if (offline) "Modo sin conexión activo" else "Sin conexión · sin tasas guardadas todavía",
                    color = ve.fg, style = VeText.body(FontWeight.W600))
                Text(if (offline) "Todo corre en tu teléfono. Pega una tasa o desactiva el modo sin conexión."
                else "Todo lo demás funciona igual: pega una tasa o espera la red.",
                    color = ve.mutedFg, style = VeText.body())
                Spacer(Modifier.height(12.dp))
                VeBtn("Configurar fuentes", kind = VeBtnKind.GHOST,
                    onClick = { nav.navigate("ajustes") })
            }
        } else {
            // USD · Dólar
            VeCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    VeFlag(Currency.USD, size = 22)
                    Spacer(Modifier.width(10.dp))
                    Column(Modifier.weight(1f)) {
                        Text("USD · Dólar", style = VeText.title(FontWeight.W800), color = ve.fg)
                        Text("Cuánto vale 1 USD. Toca una fila para usarla.",
                            color = ve.mutedFg, style = ve_valorave_caption())
                    }
                }
                Spacer(Modifier.height(10.dp))
                for (s in RateSource.sourcesFor(Currency.VES)) {
                    val entry = board.sources[s.id]
                    if (entry == null && s.category != SourceCategory.MANUAL) continue
                    RateTile(s = s, entry = entry, rate = ctx.rate(s.id), active = ctx.sel(Currency.VES) == s.id,
                        onClick = { store.setRateSource(Currency.VES, s.id) })
                }
                Spacer(Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    VeFlag(Currency.EUR, size = 22)
                    Spacer(Modifier.width(10.dp))
                    Column(Modifier.weight(1f)) {
                        Text("EUR · Euro", style = VeText.title(FontWeight.W800), color = ve.fg)
                        Text("Cuánto vale 1 EUR, arista por arista.",
                            color = ve.mutedFg, style = ve_valorave_caption())
                    }
                }
                Spacer(Modifier.height(10.dp))
                for (s in RateSource.sourcesFor(Currency.EUR)) {
                    val entry = board.sources[s.id]
                    if (entry == null && s.category != SourceCategory.MANUAL) continue
                    RateTile(s = s, entry = entry, rate = ctx.rate(s.id), active = ctx.sel(Currency.EUR) == s.id,
                        onClick = { store.setRateSource(Currency.EUR, s.id) })
                }
                Spacer(Modifier.height(14.dp))
                VeBtn("Configurar fuentes", kind = VeBtnKind.GHOST,
                    onClick = { nav.navigate("ajustes") })
            }

            // Tus tasas (customRates)
            if (state.data.customRates.isNotEmpty()) {
                VeCard {
                    VeEyebrow("Tus tasas",
                        hint = "Tasas propias con nombre; tocar las aplica.")
                    Spacer(Modifier.height(8.dp))
                    for (r in state.data.customRates) {
                        val active = ctx.sel(Currency.VES) == "ves-manual" &&
                            state.data.manualRates["ves-manual"] == r.bsPerUsd
                        Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                            .clickable { store.applyCustomRate(r) }
                            .padding(horizontal = 10.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            Text(r.name, color = RateSheet.toneOf(SourceCategory.MANUAL),
                                style = VeText.body(FontWeight.W800), modifier = Modifier.weight(1f))
                            if (active) VeIcon("check", size = 15.dp, tint = ve.primary)
                            val bcv = ctx.rate("ves-bcv")
                            if (bcv > 0) GapChip(r.bsPerUsd / bcv - 1)
                            Spacer(Modifier.width(8.dp))
                            Text("${fmtNum(r.bsPerUsd, 2)} Bs", color = ve.fg,
                                style = VeText.tabularBody(FontWeight.W700))
                        }
                    }
                }
            }

            // ── Últimos 7 días (ves-bcv) ──
            val week = snapshotSeries(state.snapshots, "ves-bcv", 7)
            if (week.size >= 2) {
                VeCard {
                    VeEyebrow("Últimos 7 días")
                    Spacer(Modifier.height(8.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        val last = week.last()
                        Text("Hoy ${fmtRate(last.rate)}", color = ve.fg,
                            style = VeText.tabularTitle(FontWeight.W700), modifier = Modifier.weight(1f))
                    }
                    VeSparkline(week.map { it.rate })
                    Spacer(Modifier.height(4.dp))
                    Row(Modifier.fillMaxWidth()) {
                        for (p in week.takeLast(7)) {
                            val d = try { LocalDate.parse(p.day) } catch (_: Exception) { null }
                            Text(d?.dayOfWeek?.toString()?.take(2)?.uppercase() ?: "",
                                modifier = Modifier.weight(1f), color = ve.faint,
                                style = VeText.caption(),
                                textAlign = TextAlign.Center, maxLines = 1)
                        }
                    }
                }
            }

            // ── Proveedores ──
            if (board.providers.isNotEmpty() || board.degraded.isNotEmpty()) {
                Text(
                    (if (board.providers.isNotEmpty())
                        "Responden: ${board.providers.joinToString(" · ")}" else "") +
                        (if (board.degraded.isNotEmpty())
                            (if (board.providers.isNotEmpty()) " · " else "") +
                                "Sin respuesta: ${board.degraded.joinToString(" · ").take(120)}" else ""),
                    color = ve.faint, style = ve_valorave_caption())
            }
        }
        Spacer(Modifier.height(40.dp))
    }

    if (pickFrom) {
        CurrencyPickerSheet(onDismiss = { pickFrom = false }) { c ->
            pickFrom = false
            if (c == to) to = from
            from = c
        }
    }
    if (pickTo) {
        CurrencyPickerSheet(onDismiss = { pickTo = false }) { c ->
            pickTo = false
            if (c == from) from = to
            to = c
        }
    }
    if (manualPair) {
        ManualPairEditor(from, to, onDone = { manualPair = false })
    }
}

private fun ve_valorave_caption() = VeText.caption()

@Composable
private fun PairSelect(label: String, c: Currency, modifier: Modifier = Modifier, onPick: () -> Unit) {
    val ve = veTheme()
    Column(
        modifier.clip(RoundedCornerShape(10.dp))
            .background(ve.muted).clickable { onPick() }
            .padding(horizontal = 12.dp, vertical = 10.dp),
    ) {
        Text(label, color = ve.faint, style = VeText.caption(FontWeight.W700))
        Spacer(Modifier.height(4.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            VeFlag(c, size = 20)
            Spacer(Modifier.width(6.dp))
            Text(c.code, style = VeText.body(FontWeight.W700), color = ve.fg)
        }
    }
}

@Composable
private fun RateTile(
    s: RateSource,
    entry: RateEntry?,
    rate: Double,
    active: Boolean,
    onClick: () -> Unit,
) {
    val ve = veTheme()
    var edit by remember { mutableStateOf(false) }
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
            .clickable {
                if (s.category == SourceCategory.MANUAL && rate <= 0) {
                    edit = true
                } else onClick()
            }
            .padding(horizontal = 10.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        VeFlag(s.quote, size = 22)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(s.shortLabel, color = RateSheet.toneOf(s.category),
                style = VeText.body(FontWeight.W800))
            Text(
                when {
                    s.category == SourceCategory.MANUAL && rate <= 0 -> "Fija tu tasa con el lápiz"
                    entry == null && rate > 0 -> "Tu tasa manual"
                    entry != null -> s.pairCode + " · " + timeAgo(entry.updatedAt)
                    else -> "Sin tasa aún para esta fuente"
                },
                color = ve.faint, style = VeText.caption(),
                maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (rate > 0) {
            Text(if (s.currency == Currency.EUR) fmtRate(rate) else fmtRate(rate),
                color = ve.fg, style = VeText.tabularBody(FontWeight.W700))
        } else {
            Text("—", color = ve.faint, style = VeText.tabularBody(FontWeight.W700))
        }
        Spacer(Modifier.width(8.dp))
        if ((s.category == SourceCategory.MANUAL || s.id == "ves-avg")) {
            VeIcon("pencil", size = 14.dp, tint = ve.mutedFg)
        }
        if (active) VeIcon("check", size = 16.dp, tint = ve.primary)
    }
    if (edit) {
        ManualRateEditor(s.currency, onDone = { edit = false }, onSaved = {
            store0().setRateSource(s.currency, s.id)
            edit = false
        })
    }
}

private fun store0() = Graph.instance.store
