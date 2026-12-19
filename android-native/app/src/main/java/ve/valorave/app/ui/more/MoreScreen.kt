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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.nav.TabBus
import ve.valorave.app.core.K_APP_VERSION_VISIBLE
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.statusBarHeight
import ve.valorave.app.ui.theme.VeText

// ─── Más (more_screen.dart) — hub de módulos, paridad visual con Flutter ─────

private data class ModuleItem(val icon: String, val title: String, val body: String, val route: String)

@Composable
fun MoreScreen(nav: NavHostController) {
    val ve = veTheme()
    val modules = listOf(
        ModuleItem("package", "Productos", "Tu libro de precios por tienda y tus metas.", "productos"),
        ModuleItem("receipt", "Tickets", "Las fotos de tus recibos, en orden.", "tickets"),
        ModuleItem("history", "Historial", "Tus compras cerradas, con su tasa y su tienda.", "historial"),
        ModuleItem("wallet", "Cuentas", "Tus datos de cobro por país: VE · CO · MX · US · BR.", "cuentas"),
        ModuleItem("settings", "Ajustes", "Tasas, conexión, apariencia y datos.", "ajustes"),
        ModuleItem("download", "Actualizaciones", "La versión nueva, descargada desde GitHub.", "actualizaciones"),
        ModuleItem("gavel", "Privacidad y licencias", "Qué vive en tu teléfono y qué no.", "legal"),
    )

    LazyColumn(
        Modifier.fillMaxWidth(),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(
            start = 16.dp, end = 16.dp,
            top = statusBarHeight() + 8.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        item {
            Text("Más", style = VeText.display(FontWeight.W600), color = ve.fg,
                modifier = Modifier.padding(bottom = 6.dp))
        }
        items(modules.size) { i ->
            val item = modules[i]
            Row(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(10.dp))
                    .clickable {
                        TabBus.select(3)
                        nav.navigate(item.route)
                    }
                    .padding(horizontal = 12.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(34.dp).clip(RoundedCornerShape(9.dp))
                    .background(ve.muted), contentAlignment = Alignment.Center) {
                    VeIcon(item.icon, size = 16.dp, tint = ve.fg)
                }
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(item.title, style = VeText.body(FontWeight.W600), color = ve.fg)
                    Text(item.body, style = VeText.caption(), color = ve.mutedFg,
                        maxLines = 1)
                }
                VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
            }
            if (i < modules.lastIndex) {
                Box(Modifier.fillMaxWidth().height(1.dp)
                    .background(ve.border.copy(alpha = 0.65f)))
            }
        }
        item {
            Box(Modifier.fillMaxWidth().padding(top = 18.dp), contentAlignment = Alignment.Center) {
                Row(
                    Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .border(1.dp, ve.border, RoundedCornerShape(999.dp))
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(7.dp),
                ) {
                    Box(Modifier.size(6.dp).clip(CircleShape).background(ve.mutedFg))
                    Text("ValoraVE $K_APP_VERSION_VISIBLE", color = ve.mutedFg,
                        style = VeText.caption(FontWeight.W600))
                }
            }
        }
    }
}
