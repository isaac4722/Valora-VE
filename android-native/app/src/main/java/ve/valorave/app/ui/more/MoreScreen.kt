package ve.valorave.app.ui.more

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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.K_APP_VERSION
import ve.valorave.app.ui.nav.TabBus
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.theme.VeText

// ─── Más (more_screen.dart) — encabezado prominente del módulo (fix v60) ───

@Composable
fun MoreScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsState()

    data class Item(val icon: String, val title: String, val sub: String, val tab: Int? = null, val route: String? = null)

    val items = listOf(
        Item("package", "Productos", "Tu libro de precios por tienda y tus metas.", route = "productos"),
        Item("receipt", "Tickets", "Las fotos de tus recibos, en orden.", route = "tickets"),
        Item("history", "Historial", "Tus compras cerradas, con su tasa y su tienda.", route = "historial"),
        Item("wallet", "Cuentas", "Tus datos de cobro por país: VE · CO · MX · US · BR.", route = "cuentas"),
        Item("settings", "Ajustes", "Tasas, conexión, apariencia y datos.", route = "ajustes"),
        Item("download", "Actualizaciones", "La versión nueva, descargada desde GitHub.", route = "actualizaciones"),
        Item("gavel", "Privacidad y licencias", "Qué vive en tu teléfono y qué no.", route = "legal"),
    )

    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Spacer(Modifier.height(44.dp))
        // Encabezado prominente del módulo «Más» (fix v60): tarjeta héroe
        // con título display y descripción — no un indicador sutil.
        Column(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp))
                .background(ve.primary).padding(20.dp),
        ) {
            Text("MÁS", color = ve.onPrimary.copy(alpha = 0.7f),
                style = VeText.caption(FontWeight.W700))
            Spacer(Modifier.height(4.dp))
            Text("Todos los módulos", color = ve.onPrimary,
                style = VeText.display(FontWeight.W600))
            Spacer(Modifier.height(6.dp))
            Text("Tu libro, tus recibos, tus cuentas y los ajustes de la app.",
                color = ve.onPrimary.copy(alpha = 0.85f), style = VeText.body())
        }
        Spacer(Modifier.height(6.dp))
        for (item in items) {
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                    .background(ve.card)
                    .border(1.dp, ve.border, RoundedCornerShape(12.dp))
                    .clickable {
                        item.tab?.let { TabBus.select(it) }
                        item.route?.let { nav.navigate(it) }
                    }
                    .padding(horizontal = 14.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(38.dp).clip(RoundedCornerShape(10.dp))
                    .background(ve.muted), contentAlignment = Alignment.Center) {
                    VeIcon(item.icon, size = 18.dp, tint = ve.fg)
                }
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(item.title, style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text(item.sub, style = VeText.caption(), color = ve.mutedFg)
                }
                VeIcon("chevronRight", size = 16.dp, tint = ve.faint)
            }
        }
        Box(Modifier.fillMaxWidth().padding(vertical = 14.dp), contentAlignment = Alignment.Center) {
            Text("ValoraVE $K_APP_VERSION", color = ve.faint, style = VeText.caption())
        }
        Spacer(Modifier.height(20.dp))
    }
}
