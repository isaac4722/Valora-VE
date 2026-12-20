package ve.valorave.app.ui.home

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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import kotlinx.coroutines.launch
import ve.valorave.app.core.fmtCurrency
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtPct
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.core.saludo
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.theme.veTheme
import java.time.LocalDate
import java.time.LocalDateTime
import ve.valorave.app.core.Country
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.K_MESES
import ve.valorave.app.core.RateEntry
import ve.valorave.app.core.RateSource
import ve.valorave.app.core.SnapshotPoint
import ve.valorave.app.core.SourceCategory
import ve.valorave.app.ui.nav.TabBus
import ve.valorave.app.state.ThemeMode
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeCard
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.core.fmtDate
import androidx.lifecycle.compose.collectAsStateWithLifecycle

@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(nav: NavHostController, onOpenPalette: () -> Unit, onOpenNotifs: () -> Unit) {
    val graph = remember { Graph.instance }
    val ve = veTheme()
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val poller = graph.poller
    val loading by poller.loading.collectAsStateWithLifecycle()
    val themeMode by graph.theme.mode.collectAsStateWithLifecycle()

    val country = Country.from(state.data.settings.country)
    val currency = country.currency
    val sourceId = store.sourceFor(currency)
    val source = RateSource.of(sourceId)
    val entry = state.data.board.sources[sourceId]
    val ctx = remember(state) { store.contextOf() }
    val rate = ctx.activeRate(currency)

    fun toneFor(s: RateSource?): Color = when (s?.category) {
        SourceCategory.OFFICIAL -> ve.pos
        SourceCategory.PARALLEL -> ve.neg
        SourceCategory.MIXED -> ve.warn
        SourceCategory.MANUAL -> ve.manual
        SourceCategory.USDT -> ve.usdt
        else -> ve.fg
    }

    // vs ayer (snapshot del día anterior de la fuente protagonista)
    val today = SnapshotPoint.dayKey(LocalDate.now())
    val yesterday = SnapshotPoint.dayKey(LocalDate.now().minusDays(1))
    val series = state.snapshots.filter { it.sourceId == sourceId }.sortedBy { it.day }
    val todayP = series.firstOrNull { it.day == today }
    val yestP = series.firstOrNull { it.day == yesterday }
    val pctAyer = if (todayP != null && yestP != null && yestP.rate > 0)
        (todayP.rate / yestP.rate - 1) * 100 else null

    val unread = state.notifs.any { !it.read }
    val now = LocalDateTime.now()
    val mes = K_MESES[now.monthValue - 1]
    val monthPurchases = state.data.purchases.filter {
        it.date.year == now.year && it.date.monthValue == now.monthValue
    }
    val spent = monthPurchases.sumOf { it.paidUSD }
    val topStore = monthPurchases.groupBy { it.store ?: "" }
        .maxByOrNull { it.value.sumOf { p -> p.totalUSD } }?.key

    fun storeAvatar(name: String?): String =
        if (name.isNullOrBlank()) "?" else name.trim().take(1).uppercase()

    val tuMes: @Composable () -> Unit = {
        VeCard {
            VeEyebrow("Tu mes", hint = "Lo que llevas gastado en $mes.")
            Spacer(Modifier.height(8.dp))
            if (monthPurchases.isEmpty()) {
                VeEmpty(
                    icon = { VeIcon("receiptText", size = 30.dp, tint = ve.faint) },
                    title = "Sin compras este mes",
                    sub = "Cierra una compra en Lista y el resumen se llena solo.",
                ) {
                    VeBtn("Hacer una compra", kind = VeBtnKind.GHOST,
                        onClick = { TabBus.select(2) })
                }
            } else {
                Text(fmtUSD(spent), style = VeText.tabularDisplay(FontWeight.W600), color = ve.fg)
                Spacer(Modifier.height(4.dp))
                val n = monthPurchases.size
                Text("${if (n == 1) "1 compra" else "$n compras"}" +
                    (topStore?.takeIf { it.isNotEmpty() }?.let { " · $it" } ?: ""),
                    color = ve.mutedFg, style = VeText.body())
                val budget = state.data.budget
                if (budget.amount > 0) {
                    Spacer(Modifier.height(12.dp))
                    val u = ctx.unitsPerUSD(Currency.from(budget.currency)) ?: 0.0
                    val budgetUsd = if (u > 0) budget.amount / u else 0.0
                    val pct = if (budgetUsd > 0) spent / budgetUsd else 0.0
                    LinearProgressIndicator(
                        progress = { pct.toFloat().coerceIn(0f, 1f) },
                        modifier = Modifier.fillMaxWidth().height(4.dp).clip(CircleShape),
                        color = ve.fg, trackColor = ve.muted)
                    Spacer(Modifier.height(6.dp))
                    Text("Presupuesto: ${fmtCurrency(budget.amount, Currency.from(budget.currency))}",
                        color = ve.mutedFg, style = VeText.caption())
                }
            }
        }
    }

    val actividad: @Composable () -> Unit = {
        VeCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                VeEyebrow("Actividad reciente", modifier = Modifier.weight(1f),
                    hint = "Lo último que guardaste en tu libro.")
            }
            Spacer(Modifier.height(8.dp))
            if (state.data.purchases.isEmpty()) {
                VeEmpty(title = "Aún no hay movimientos",
                    sub = "Tus compras cerradas aparecen aquí, con su tasa y su tienda.") {
                    VeBtn("Ir al historial", onClick = { nav.navigate("historial") })
                }
            } else {
                for (p in state.data.purchases.take(3)) {
                    Row(
                        Modifier.fillMaxWidth().padding(vertical = 8.dp)
                            .clickable { nav.navigate("historial") },
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(Modifier.size(30.dp).clip(CircleShape).background(ve.muted),
                            contentAlignment = Alignment.Center) {
                            Text(storeAvatar(p.store), color = ve.mutedFg,
                                style = VeText.body(FontWeight.W700))
                        }
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(p.store?.takeIf { it.isNotBlank() } ?: "Compra",
                                style = VeText.body(FontWeight.W600), color = ve.fg)
                            Text("${fmtDate(p.date)} · ${p.items.size} artículo" +
                                if (p.items.size == 1) "" else "s",
                                color = ve.mutedFg, style = VeText.caption())
                        }
                        Text(fmtUSD(p.totalUSD), color = ve.fg,
                            style = VeText.tabularBody(FontWeight.W700))
                    }
                }
                VeBtn("Ver historial", kind = VeBtnKind.GHOST,
                    onClick = { nav.navigate("historial") })
            }
        }
    }

    androidx.compose.material3.pulltorefresh.PullToRefreshBox(
        isRefreshing = loading,
        onRefresh = { graph.scope.launch { poller.retryNow() } },
    ) {
    Column(
        Modifier.fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        // ── Cabecera ──
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(saludo(), style = VeText.display(FontWeight.W600), color = ve.fg,
                modifier = Modifier.weight(1f))
            Box(Modifier.clip(CircleShape).size(40.dp).clickable { onOpenNotifs() },
                contentAlignment = Alignment.Center) {
                VeIcon("bell", size = 18.dp, tint = ve.fg)
                if (unread) {
                    Box(Modifier.align(Alignment.TopEnd).padding(6.dp).size(8.dp)
                        .clip(CircleShape).background(ve.neg))
                }
            }
            Spacer(Modifier.width(6.dp))
            Box(Modifier.clip(CircleShape).size(40.dp).clickable {
                graph.theme.setMode(if (themeMode == ThemeMode.DARK)
                    ThemeMode.LIGHT
                else ThemeMode.DARK)
            }, contentAlignment = Alignment.Center) {
                VeIcon(if (ve.isDark) "moon" else "sun", size = 18.dp, tint = ve.fg)
            }
            Spacer(Modifier.width(6.dp))
            Box(Modifier.clip(CircleShape).size(40.dp).clickable { nav.navigate("ajustes") },
                contentAlignment = Alignment.Center) {
                VeIcon("settings", size = 18.dp, tint = ve.fg)
            }
        }

        // ── Tarjetas según homeCard (la elegida primero) ──
        val hero: @Composable () -> Unit = {
            VeCard {
                if (entry == null || rate <= 0) {
                    VeEyebrow("Tasa del día")
                    Spacer(Modifier.height(10.dp))
                    Text(if (loading) "Buscando tasas…" else "Sin tasa todavía",
                        style = VeText.display(FontWeight.W600), color = ve.fg)
                    Spacer(Modifier.height(6.dp))
                    Text(
                        if (!Graph.instance.connectivity.online.value)
                            "Sin red. Pega una tasa manual y sigue trabajando."
                        else "Cuando llegue el tablero, la cifra aparece aquí.",
                        color = ve.mutedFg, style = VeText.body())
                    Spacer(Modifier.height(14.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        VeBtn("Reintentar", enabled = !loading, onClick = {
                            graph.scope.launch { poller.retryNow() }
                        })
                        VeBtn("Tasa manual", kind = VeBtnKind.GHOST,
                            onClick = { nav.navigate("ajustes") })
                    }
                } else {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(source?.label ?: "", color = toneFor(source),
                            style = VeText.title(FontWeight.W800), modifier = Modifier.weight(1f))
                        if (loading) {
                            androidx.compose.material3.CircularProgressIndicator(
                                modifier = Modifier.size(14.dp), strokeWidth = 2.dp,
                                color = ve.mutedFg)
                        } else {
                            Text(entry.fetchedAtText, color = ve.faint, style = VeText.caption())
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text("1 USD", style = VeText.title(FontWeight.W600), color = ve.fg)
                        Spacer(Modifier.width(8.dp))
                        Text("=", style = VeText.display(FontWeight.W600), color = ve.primary)
                        Spacer(Modifier.width(8.dp))
                        Text(fmtNum(rate), color = ve.fg,
                            style = VeText.tabularDisplay(FontWeight.W600),
                            maxLines = 1, modifier = Modifier.weight(1f, fill = false))
                        Spacer(Modifier.width(6.dp))
                        Text("Bs", style = VeText.title(FontWeight.W800), color = ve.fg)
                    }
                    Spacer(Modifier.height(6.dp))
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("VS", color = ve.faint, style = VeText.caption(FontWeight.W700))
                        if (pctAyer != null) {
                            val up = pctAyer > 0
                            Text("${fmtPct(pctAyer)} · ayer", color = if (up) ve.neg else ve.pos,
                                style = VeText.body(FontWeight.W600))
                        } else {
                            Text("sin dato del día anterior", color = ve.faint, style = VeText.caption())
                        }
                    }
                    Spacer(Modifier.height(14.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        VeBtn("Convertir", onClick = { TabBus.select(1) })
                        VeBtn("Ver tasas", kind = VeBtnKind.SECONDARY,
                            onClick = { nav.navigate("tasas") })
                    }
                }
            }
        }

        when (state.data.settings.homeCard) {
            "mes" -> { tuMes(); hero(); actividad() }
            "actividad" -> { actividad(); hero(); tuMes() }
            else -> { hero(); tuMes(); actividad() }
        }

        // ── Acciones rápidas ──
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            data class QA(val icon: String, val label: String, val go: () -> Unit)
            val actions = listOf(
                QA("arrowLeftRight", "Convertir") { TabBus.select(1) },
                QA("shoppingCart", "Lista") { TabBus.select(2) },
                QA("package", "Precios") { nav.navigate("productos") },
                QA("landmark", "Cuentas") { nav.navigate("cuentas") },
            )
            for (a in actions) {
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Box(Modifier.size(46.dp).clip(CircleShape)
                        .border(1.dp, ve.border, CircleShape)
                        .clickable { a.go() }, contentAlignment = Alignment.Center) {
                        VeIcon(a.icon, size = 17.dp, tint = ve.fg)
                    }
                    Spacer(Modifier.height(5.dp))
                    Text(a.label, style = VeText.caption(FontWeight.W600), color = ve.fg)
                }
            }
        }
        Spacer(Modifier.height(20.dp))
    }
    }
}

private val RateEntry.fetchedAtText: String
    get() = timeAgo(this.updatedAt)
