package ve.valorave.app.ui.home

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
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
import androidx.compose.runtime.setValue
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.services.BcvWidgetProvider
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.toast
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.foundation.layout.navigationBarsPadding

// ─── App Widgets (app_widgets.dart) — vista previa + pin del widget ──────────

@Composable
fun AppWidgetsScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var manualDialog by androidx.compose.runtime.remember { androidx.compose.runtime.mutableStateOf(false) }

    val bcv = state.data.board.sources["ves-bcv"]
    val usdt = state.data.board.sources["usdt-ves"]

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Spacer(Modifier.width(10.dp))
            Text("App Widgets", style = VeText.display(FontWeight.W600), color = ve.fg)
        }
        Text("Los widgets de ValoraVE viven en tu pantalla de inicio de Android, no aquí adentro. Míralos tal como quedan y añádelos en un toque.",
            color = ve.mutedFg, style = VeText.body())

        // Preview fiel del widget nativo
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp))
            .background(Color(0xFF111827))
            .border(1.dp, Color(0xFF2A3850), RoundedCornerShape(18.dp))
            .padding(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("DÓLAR BCV · USD", color = Color(0xFF94A3B8),
                        style = VeText.caption(FontWeight.W700), fontSize = 10.sp,
                        letterSpacing = 1.1.sp)
                    Spacer(Modifier.height(2.dp))
                    Text(if (bcv != null) fmtNum(bcv.rate, 2) else "—",
                        color = Color(0xFFE8EEF6), style = VeText.display(FontWeight.W700),
                        fontSize = 30.sp)
                }
                Column(horizontalAlignment = Alignment.End) {
                    Text(bcv?.let { timeAgo(it.updatedAt) } ?: "—",
                        color = Color(0xFF7C8AA0), style = VeText.caption(), fontSize = 11.sp)
                    Text("USDT ${usdt?.let { fmtNum(it.rate, 2) } ?: "—"}",
                        color = Color(0xFF3FCB9C), style = VeText.caption(FontWeight.W700), fontSize = 11.sp)
                }
            }
        }
        Text("El dólar oficial, con la referencia USDT al lado.",
            color = ve.mutedFg, style = VeText.body())
        VeBtn("Agregar", full = true, onClick = {
            try {
                if (Build.VERSION.SDK_INT >= 26) {
                    val mgr = context.getSystemService(android.content.Context.APPWIDGET_SERVICE)
                            as AppWidgetManager
                    val provider = ComponentName(context, BcvWidgetProvider::class.java)
                    if (mgr.isRequestPinAppWidgetSupported) {
                        mgr.requestPinAppWidget(provider, null, null)
                        toast(context,
                            "Mira tu pantalla de inicio: el launcher pide confirmar el widget.")
                    } else {
                        manualDialog = true
                    }
                } else {
                    manualDialog = true
                }
            } catch (_: Exception) {
                manualDialog = true
            }
        })
        Text("Se estiran: mantén presionado el widget en tu pantalla de inicio y arrastra el marco de 2×1 a 4×2, y el contenido se recompone solo.",
            color = ve.faint, style = VeText.caption())
        VeBtn("Listo", full = true, onClick = { nav.popBackStack() })
        Spacer(Modifier.height(40.dp))
    }

    if (manualDialog) {
        VeSheet(onDismiss = { manualDialog = false }, title = "Agregar a mano",
            footer = {
                VeBtn("Listo", full = true, onClick = { manualDialog = false })
            }) {
            Text("Tu pantalla de inicio no deja agregar widgets desde la app. Los pasos de siempre:",
                color = ve.fg, style = VeText.body())
            Spacer(Modifier.height(8.dp))
            for (step in listOf(
                "1. Mantén presionado un espacio vacío de tu pantalla de inicio.",
                "2. Toca «Widgets».",
                "3. Busca ValoraVE y elige Dólar BCV.")) {
                Text(step, color = ve.mutedFg, style = VeText.body())
            }
        }
    }
}
