package ve.valorave.app.ui.nav

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import kotlinx.coroutines.launch
import ve.valorave.app.core.fmtDate
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.kit.hapticTick
import ve.valorave.app.ui.kit.topInset
import ve.valorave.app.ui.kit.keyboardInset
import ve.valorave.app.ui.kit.bottomInset
import ve.valorave.app.ui.theme.veTheme
import androidx.compose.ui.platform.LocalContext
import ve.valorave.app.ui.actualizaciones.ActualizacionesScreen
import ve.valorave.app.ui.home.AppWidgetsScreen
import ve.valorave.app.ui.shell.CommandPalette
import ve.valorave.app.ui.converter.ConverterScreen
import ve.valorave.app.core.Country
import ve.valorave.app.ui.more.CuentasScreen
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.history.HistoryScreen
import ve.valorave.app.ui.home.HomeScreen
import ve.valorave.app.ui.legal.LegalScreen
import ve.valorave.app.ui.lista.ListaScreen
import ve.valorave.app.ui.more.MoreScreen
import ve.valorave.app.ui.shell.NotifsCenter
import ve.valorave.app.ui.products.ProductsScreen
import ve.valorave.app.core.RateSource
import ve.valorave.app.ui.rates.RatesScreen
import ve.valorave.app.room.RoomInviteData
import ve.valorave.app.ui.sala.SalaCrearScreen
import ve.valorave.app.ui.sala.SalaHubScreen
import ve.valorave.app.ui.sala.SalaUnirseScreen
import ve.valorave.app.ui.sala.SalaVivaScreen
import ve.valorave.app.ui.scanner.ScannerScreen
import ve.valorave.app.ui.settings.SettingsScreen
import ve.valorave.app.core.SourceCategory
import ve.valorave.app.ui.statement.StatementScreen
import ve.valorave.app.state.ThemeMode
import ve.valorave.app.ui.tickets.TicketsScreen
import ve.valorave.app.ui.theme.ValoraVeTheme
import ve.valorave.app.ui.theme.VeAnim
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.room.RoomInvite
import ve.valorave.app.ui.theme.VeText
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── Raíz de la app: tema + router + shell de 4 pestañas ───────────────────

/** Solicitud de escaneo del shortcut «Escanear». */
object ScanRequest {
    var pending = mutableStateOf(false)
}

/** Bus de pestañas del shell (equivalente al go() de ramas del go_router). */
object TabBus {
    var pending = mutableStateOf<Int?>(null)
    fun select(i: Int) { pending.value = i }
}

@Composable
fun ValoraRoot(pendingLink: String?, onLinkConsumed: () -> Unit) {
    val graph = remember { Graph.instance }
    val themeMode by graph.theme.mode.collectAsStateWithLifecycle()
    val dynamic by graph.theme.dynamicColor.collectAsStateWithLifecycle()
    val dark = when (themeMode) {
        ThemeMode.LIGHT -> false
        ThemeMode.DARK -> true
        ThemeMode.SYSTEM -> androidx.compose.foundation.isSystemInDarkTheme()
    }
    ValoraVeTheme(darkTheme = dark, dynamicColor = dynamic) {
        val nav = rememberNavController()
        LaunchedEffect(pendingLink) {
            val link = pendingLink ?: return@LaunchedEffect
            onLinkConsumed()
            if (link.startsWith("valorave://sala")) {
                val uri = android.net.Uri.parse(link)
                RoomInvite.current = RoomInviteData(
                    roomId = uri.getQueryParameter("r") ?: "",
                    name = uri.getQueryParameter("n") ?: "",
                    host = uri.getQueryParameter("h") ?: "",
                    mode = uri.getQueryParameter("m") ?: "",
                    addr = uri.getQueryParameter("a") ?: "",
                    pin = uri.getQueryParameter("p")?.let { it == "1" } ?: false,
                )
                nav.navigate("sala_unirse")
            } else if (link.startsWith("valorave://ruta")) {
                val path = link.removePrefix("valorave://ruta").substringBefore("?")
                when (path) {
                    "/conversor" -> TabBus.select(1)
                    "/lista" -> {
                        if (link.contains("scan=1")) ScanRequest.pending.value = true
                        TabBus.select(2)
                    }
                    "/tasas" -> nav.navigate("tasas")
                    "/productos" -> nav.navigate("productos")
                    else -> TabBus.select(0)
                }
            }
        }
        NavHost(
            navController = nav,
            startDestination = "shell",
            enterTransition = {
                fadeIn(tween(220, easing = VeAnim.easeVe)) +
                    slideInHorizontally(tween(260, easing = VeAnim.easeVe)) { it / 4 }
            },
            exitTransition = { fadeOut(tween(160)) },
            popEnterTransition = { fadeIn(tween(220, easing = VeAnim.easeVe)) },
            popExitTransition = {
                fadeOut(tween(160)) +
                    slideOutHorizontally(tween(260, easing = VeAnim.easeVe)) { it / 4 }
            },
        ) {
            composable("shell") { ShellScaffold(nav) }
            composable("tasas") { RatesScreen(nav) }
            composable("cuentas") { CuentasScreen(nav) }
            composable("legal") { LegalScreen(nav) }
            composable("actualizaciones") { ActualizacionesScreen(nav) }
            composable("tickets") { TicketsScreen(nav) }
            composable("widgets") { AppWidgetsScreen(nav) }
            composable("constancia") { StatementScreen(nav) }
            composable("productos") { ProductsScreen(nav) }
            composable("historial") { HistoryScreen(nav) }
            composable("ajustes") { SettingsScreen(nav) }
            composable("sala") { SalaHubScreen(nav) }
            composable("sala_crear") { SalaCrearScreen(nav) }
            composable("sala_unirse") { SalaUnirseScreen(nav) }
            composable("sala_viva") { SalaVivaScreen(nav) }
            composable("scanner/{qr}") { back ->
                val qr = back.arguments?.getString("qr") == "1"
                ScannerScreen(nav, qrOnly = qr)
            }
        }
    }
}

// ─── Shell: banner de salud + cuerpo + barra inferior de 4 pestañas ─────────

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ShellScaffold(nav: NavHostController) {
    val graph = remember { Graph.instance }
    val ve = veTheme()
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val poller = graph.poller
    val online by graph.connectivity.online.collectAsStateWithLifecycle()
    val context = androidx.compose.ui.platform.LocalContext.current
    val scope = rememberCoroutineScope()

    var showPalette by remember { mutableStateOf(false) }
    var showNotifs by remember { mutableStateOf(false) }
    var tab by rememberSaveable { mutableStateOf(0) }
    val stateHolder = rememberSaveableStateHolder()

    Column(
        Modifier
            .fillMaxSize()
            .background(ve.bg)
            .topInset()           // SafeArea real (status bar viva)
            .padding(top = 8.dp)   // respiro del ListView (fromLTRB 16,8,…)
            .keyboardInset(),
    ) {
        // ── Banner de salud ──
        val manualActive = RateSource.of(
            store.sourceFor(Country.from(store.settings.country).currency))
            ?.category == SourceCategory.MANUAL
        val boardEmpty = state.data.board.isEmpty
        val allSnapshot = state.data.board.allFromSnapshot && !boardEmpty
        val stale = poller.rateStale && online
        if (!store.settings.offlineMode && !manualActive) {
            when {
                !online -> HealthBanner(
                    icon = "wifiOff", tone = ve.manual, bg = ve.infoBg,
                    text = "Sin conexión — tasas guardadas a la vista")
                allSnapshot -> HealthBanner(
                    icon = "hourglass", tone = ve.warn, bg = ve.warnBg,
                    text = "Sin respuesta de API · usando el último snapshot del ${
                        state.data.board.lastUpdate?.let { fmtDate(it) } ?: ""}")
                stale -> HealthBanner(
                    icon = "hourglass", tone = ve.warn, bg = ve.warnBg,
                    text = "Las tasas no se actualizan desde hace más de 15 min",
                    action = "Reintentar") {
                    scope.launch { poller.retryNow() }
                }
            }
        }
        // ── Cuerpo (IndexedStack equivalente) ──
        Box(Modifier.weight(1f)) {
            stateHolder.SaveableStateProvider(tab) {
                when (tab) {
                    0 -> HomeScreen(nav, onOpenPalette = { showPalette = true },
                        onOpenNotifs = { showNotifs = true })
                    1 -> ConverterScreen(nav)
                    2 -> ListaScreen(nav)
                    else -> MoreScreen(nav)
                }
            }
        }
        // ── Barra inferior ──
        val imeVisible = WindowInsets.isImeVisible
        AnimatedVisibility(
            visible = !imeVisible,
            enter = slideInVertically(tween(120)) { it } + fadeIn(tween(120)),
            exit = slideOutVertically(tween(120)) { it } + fadeOut(tween(120)),
        ) {
            val cartCount = state.data.cart.size
            BottomTabBar(selected = tab, onSelect = { i ->
                hapticTick(context)
                tab = i
            }, cartBadge = if (cartCount > 0) (if (cartCount > 9) "9+" else "$cartCount") else null)
        }
    }

    // Selección de pestaña pedida desde otras pantallas (TabBus).
    androidx.compose.runtime.LaunchedEffect(TabBus.pending.value) {
        TabBus.pending.value?.let { tab = it; TabBus.pending.value = null }
    }

    if (showPalette) {
        CommandPalette(nav, onDismiss = { showPalette = false })
    }
    if (showNotifs) {
        NotifsCenter(nav, onDismiss = { showNotifs = false })
    }
}

@Composable
private fun HealthBanner(
    icon: String,
    tone: Color,
    bg: Color,
    text: String,
    action: String? = null,
    onAction: () -> Unit = {},
) {
    val ve = veTheme()
    Row(
        Modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp, vertical = 4.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(bg)
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        VeIcon(icon, size = 16.dp, tint = tone)
        Spacer(Modifier.size(8.dp))
        Text(text, color = tone, style = VeText.body(FontWeight.W500), modifier = Modifier.weight(1f))
        if (action != null) {
            Text(action.uppercase(), color = tone, style = VeText.caption(FontWeight.W700),
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable { onAction() }
                    .padding(horizontal = 10.dp, vertical = 8.dp))
        }
    }
}

@Composable
fun BottomTabBar(selected: Int, onSelect: (Int) -> Unit, cartBadge: String? = null) {
    val ve = veTheme()
    Column(
        Modifier
            .fillMaxWidth()
            .background(ve.bg)
            .bottomInset(),
    ) {
        Box(
            Modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(ve.border.copy(alpha = 0.65f))
        )
        Row(
            Modifier
                .fillMaxWidth()
                .height(64.dp)
                .padding(horizontal = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val tabs = listOf(
                Triple(0, "home", "Inicio"),
                Triple(1, "arrowLeftRight", "Conversor"),
                Triple(2, "shoppingCart", "Lista"),
                Triple(3, "layoutGrid", "Más"),
            )
            for ((idx, icon, label) in tabs) {
                val active = idx == selected
                Column(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .clickable { onSelect(idx) }
                        .padding(top = 8.dp, bottom = 4.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Box {
                        VeIcon(icon, size = 22.dp,
                            tint = if (active) ve.fg else ve.mutedFg)
                        if (idx == 2 && cartBadge != null) {
                            Box(
                                Modifier
                                    .align(Alignment.TopEnd)
                                    .padding(start = 14.dp)
                                    .size(width = 16.dp, height = 16.dp)
                                    .clip(CircleShape)
                                    .background(ve.primary),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(cartBadge, color = ve.onPrimary,
                                    style = VeText.caption(FontWeight.W700), fontSize = 9.sp)
                            }
                        }
                    }
                    Spacer(Modifier.height(3.dp))
                    Text(label, color = if (active) ve.fg else ve.mutedFg,
                        style = VeText.caption(if (active) FontWeight.W700 else FontWeight.W500),
                        fontSize = 11.sp)
                }
            }
        }
    }
}
