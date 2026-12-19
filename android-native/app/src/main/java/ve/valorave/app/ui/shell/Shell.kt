package ve.valorave.app.ui.shell

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.fillMaxSize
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
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import ve.valorave.app.core.fold
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.core.fmtDate
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.NotifKind
import ve.valorave.app.ui.nav.TabBus
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.kit.statusBarHeight
import ve.valorave.app.ui.theme.VeText
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── Paleta de comandos (⌘K) — port de command_palette.dart ──────────────────

private data class Cmd(val title: String, val sub: String, val icon: String, val tab: Int? = null, val route: String? = null)

@Composable
fun CommandPalette(nav: NavHostController, onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    var query by remember { mutableStateOf("") }
    var selected by remember { mutableStateOf(0) }

    data class Group(val name: String, val cmds: List<Cmd>)

    val q = fold(query.trim())
    val groups = buildList {
        val modules = listOf(
            Cmd("Inicio", "Tasas del día y resumen", "home", tab = 0),
            Cmd("Conversor", "Conversor con fecha histórica", "arrowLeftRight", tab = 1),
            Cmd("Lista", "Lista de compras y vuelto", "shoppingCart", tab = 2),
            Cmd("Productos", "Catálogo y metas de precio", "package", route = "productos"),
            Cmd("Historial", "Compras como asientos", "history", route = "historial"),
            Cmd("Tickets", "Fotos de tus recibos", "ticket", route = "tickets"),
            Cmd("Tasas", "Cotización completa y tus tasas", "globe", route = "tasas"),
            Cmd("Cuentas", "Datos de cobro y Pago Móvil", "landmark", route = "cuentas"),
            Cmd("Ajustes", "País, tasas y apariencia", "settings", route = "ajustes"),
            Cmd("Más", "Todos los módulos de la app", "layoutGrid", tab = 3),
        )
        val filteredModules = modules.filter {
            q.isEmpty() || fold(it.title).contains(q) || fold(it.sub).contains(q)
        }.take(8)
        if (filteredModules.isNotEmpty()) add(Group("Módulos", filteredModules))
        if (q.isNotEmpty()) {
            val prods = state.data.products.filter {
                fold(it.name).contains(q)
            }.take(8).map { p ->
                Cmd(p.name,
                    if (p.records.isEmpty()) "Catálogo · sin precio aún"
                    else "Catálogo · ${fmtUSD(p.latestRecord?.price ?: 0.0)}",
                    "package", route = "productos")
            }
            if (prods.isNotEmpty()) add(Group("Productos", prods))
            val compras = state.data.purchases.filter {
                fold(it.store ?: "").contains(q) ||
                    it.items.any { i -> fold(i.name).contains(q) }
            }.take(8).map { p ->
                Cmd(p.store?.takeIf { it.isNotBlank() } ?: "Compra multitienda",
                    "${fmtDate(p.date)} · ${fmtUSD(p.totalUSD)}", "receipt", route = "historial")
            }
            if (compras.isNotEmpty()) add(Group("Compras", compras))
        }
    }
    val flat = groups.flatMap { it.cmds }

    Box(
        Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.35f))
            .clickable(
                interactionSource = remember { androidx.compose.foundation.interaction.MutableInteractionSource() },
                indication = null,
            ) { onDismiss() }
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.TopCenter,
    ) {
    Column(
        Modifier
            .fillMaxWidth()
            .padding(top = statusBarHeight() + 12.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(ve.bg)
            .border(1.dp, ve.border, RoundedCornerShape(16.dp))
            .clickable(
                interactionSource = remember { androidx.compose.foundation.interaction.MutableInteractionSource() },
                indication = null,
            ) {}
            .padding(14.dp),
    ) {
        // Input protagonista
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                .background(ve.muted).padding(horizontal = 12.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            VeIcon("search", size = 18.dp, tint = ve.mutedFg)
            Spacer(Modifier.width(10.dp))
            Box(Modifier.weight(1f)) {
                if (query.isEmpty()) {
                    Text("Busca pantallas, acciones o productos…", color = ve.faint, style = VeText.body())
                }
                BasicTextField(
                    value = query,
                    onValueChange = { query = it; selected = 0 },
                    singleLine = true,
                    textStyle = VeText.body().copy(color = ve.fg),
                    cursorBrush = Brush.verticalGradient(listOf(ve.primary, ve.primary)),
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
        Spacer(Modifier.height(10.dp))
        if (flat.isEmpty()) {
            Column(Modifier.fillMaxWidth().padding(vertical = 30.dp),
                horizontalAlignment = Alignment.CenterHorizontally) {
                VeIcon("searchX", size = 30.dp, tint = ve.faint)
                Spacer(Modifier.height(10.dp))
                Text("Sin resultados para «${query.trim()}»", color = ve.fg,
                    style = VeText.body(FontWeight.W600))
            }
        } else {
            LazyColumn(Modifier.weight(1f, fill = false), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                for (g in groups) {
                    item {
                        VeEyebrow(g.name, modifier = Modifier.padding(top = 8.dp, bottom = 6.dp))
                    }
                    items(g.cmds) { c ->
                        val idx = flat.indexOf(c)
                        val marked = idx == selected
                        Row(
                            Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                                .background(if (marked) ve.accent else Color.Transparent)
                                .clickable { run(c, nav); onDismiss() }
                                .padding(horizontal = 10.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            VeIcon(c.icon, size = 16.dp, tint = ve.fg)
                            Spacer(Modifier.width(10.dp))
                            Column(Modifier.weight(1f)) {
                                Text(c.title, style = VeText.body(FontWeight.W600), color = ve.fg)
                                Text(c.sub, style = VeText.caption(), color = ve.mutedFg)
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(8.dp))
            Text("${flat.size} resultado" + if (flat.size == 1) "" else "s",
                color = ve.faint, style = VeText.caption(),
                modifier = Modifier.align(Alignment.CenterHorizontally))
        }
    }
    }
}

private fun run(c: Cmd, nav: NavHostController) {
    c.tab?.let { TabBus.select(it) }
    c.route?.let { nav.navigate(it) }
}

// ─── Centro de notificaciones (notifs_center.dart) ──────────────────────────

@Composable
fun NotifsCenter(nav: NavHostController, onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val notifs = state.notifs
    val unread = notifs.count { !it.read }

    VeSheet(onDismiss = onDismiss, title = "Alertas · ${notifs.size}") {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            if (unread > 0) {
                VeBtn("Leídos", kind = VeBtnKind.GHOST,
                    onClick = { graph.store.markAllRead() })
            }
            VeBtn("Limpiar", kind = VeBtnKind.GHOST,
                enabled = notifs.isNotEmpty(), onClick = { graph.store.clearNotifications() })
        }
        Spacer(Modifier.height(12.dp))
        if (notifs.isEmpty()) {
            Column(Modifier.fillMaxWidth().padding(vertical = 30.dp),
                horizontalAlignment = Alignment.CenterHorizontally) {
                VeIcon("sparkles", size = 30.dp, tint = ve.faint)
                Spacer(Modifier.height(10.dp))
                Text("Todo tranquilo", style = VeText.title(FontWeight.W600), color = ve.fg)
                Spacer(Modifier.height(6.dp))
                Text("Aquí van llegando los avisos de picos de tasa, tus metas, la brecha y los recordatorios.",
                    color = ve.mutedFg, style = VeText.body(),
                    modifier = Modifier.padding(horizontal = 20.dp),
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center)
            }
        } else {
            LazyColumn(Modifier.height(420.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                items(notifs) { n ->
                    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                        .background(ve.card)
                        .clickable { graph.store.markRead(n.id) }
                        .padding(12.dp)) {
                        Text(n.title, color = if (!n.read) ve.fg else ve.mutedFg,
                            style = VeText.body(if (!n.read) FontWeight.W600 else FontWeight.W500))
                        Spacer(Modifier.height(3.dp))
                        Text(n.body, color = ve.mutedFg, style = VeText.body(), maxLines = 2)
                        Spacer(Modifier.height(6.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            val (icon, tone) = kindMeta(n.kind)
                            VeIcon(icon, size = 12.dp, tint = tone)
                            Spacer(Modifier.width(5.dp))
                            Text(kindLabel(n.kind).uppercase(), color = tone,
                                style = VeText.caption(FontWeight.W700), fontSize = 10.sp)
                            Spacer(Modifier.width(8.dp))
                            Text(timeAgo(n.at), color = ve.faint, style = VeText.caption())
                            if (!n.read) {
                                Spacer(Modifier.width(6.dp))
                                Box(Modifier.size(6.dp).clip(RoundedCornerShape(3.dp)).background(ve.primary))
                            }
                        }
                    }
                }
            }
        }
        Spacer(Modifier.height(12.dp))
        VeBtn("Configurar alertas", full = true, onClick = {
            onDismiss()
            nav.navigate("ajustes")
        })
    }
}

@androidx.compose.runtime.Composable
private fun kindMeta(k: NotifKind): Pair<String, Color> {
    val ve = veTheme()
    return when (k) {
        NotifKind.SPIKE -> "zap" to ve.warn
        NotifKind.TARGET -> "crosshair" to ve.primary
        NotifKind.THRESHOLD -> "trendingUp" to ve.primary
        NotifKind.GAP -> "arrowLeftRight" to ve.warn
        NotifKind.DAILY -> "calendarDays" to ve.pos
        NotifKind.REMINDER -> "alarmClock" to ve.mutedFg
        NotifKind.BCV -> "landmark" to ve.pos
        NotifKind.TEST -> "flaskConicalFallback()" to ve.primary
        NotifKind.INFO -> "info" to ve.mutedFg
    }
}

private fun flaskConicalFallback(): String = "settings2"

private fun kindLabel(k: NotifKind): String = when (k) {
    NotifKind.SPIKE -> "pico"
    NotifKind.TARGET -> "meta de tasa"
    NotifKind.THRESHOLD -> "umbral"
    NotifKind.GAP -> "brecha"
    NotifKind.DAILY -> "cambio diario"
    NotifKind.REMINDER -> "recordatorio"
    NotifKind.BCV -> "Dólar BCV"
    NotifKind.TEST -> "prueba"
    NotifKind.INFO -> "aviso"
}
