package ve.valorave.app.ui.legal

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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.compose.foundation.layout.navigationBarsPadding

// ─── Legal (legal_screen.dart) ───────────────────────────────────────────────

@Composable
fun LegalScreen(nav: NavHostController) {
    val ve = veTheme()
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState())
            .navigationBarsPadding().padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Spacer(Modifier.height(8.dp))
            Column {
                Text("MÁS", color = ve.mutedFg, style = VeText.caption(FontWeight.W600))
                Text("Licencias y privacidad", style = VeText.display(FontWeight.W600), color = ve.fg)
            }
        }

        Section("Privacidad") {
            P("ValoraVE no tiene cuentas de usuario ni telemetría. Todo lo que guardas —productos, compras, tasas manuales, cuentas de cobro— vive en este teléfono.")
            P("El respaldo JSON es local: Ajustes → Respaldo. Los datos de cobro jamás salen del teléfono (allowBackup=false).")
            P("Las tasas se consultan a fuentes públicas: ve.dolarapi.com, rates.dolarvzla.com, co/mx/br.dolarapi.com, api.frankfurter.dev, api.coingecko.com, datos.gov.co, economia.awesomeapi.com.br, p2p.binance.com y el worker público de CalculaYa. Las consultas son anónimas: sin cookies, sin registro, sin identificación.")
        }

        Section("Sala en vivo") {
            P("La Sala Viva funciona por Wi-Fi local, Bluetooth, Nearby (Google) o un relay socket.io propio configurable. Solo se comparte el código de la sala y los ítems de la lista — nunca tus datos de cobro ni tu historial.")
            P("El token del relay vive en este teléfono y no sale de él.")
        }

        Section("Licencias") {
            P("El código de la app es propietario del proyecto ValoraVE.")
            P("Tipografías Inter y Space Grotesk: SIL Open Font License 1.1.")
            P("Los plugins de la versión Flutter (pub.dev) publican bajo licencias BSD/MIT. Este port nativo usa: Jetpack Compose, OkHttp, Socket.IO (MIT), ZXing (Apache 2.0), CameraX y WorkManager (Apache 2.0).")
        }
        Spacer(Modifier.height(40.dp))
    }
}

@Composable
private fun Section(title: String, content: @Composable androidx.compose.foundation.layout.ColumnScope.() -> Unit) {
    val ve = veTheme()
    Text(title, style = VeText.title(FontWeight.W600), color = ve.fg)
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
            .background(ve.card)
            .border(1.dp, ve.border, RoundedCornerShape(14.dp))
            .padding(16.dp),
        content = content,
    )
}

@Composable
private fun P(text: String) {
    val ve = veTheme()
    Text(text, style = VeText.body(), color = ve.mutedFg,
        modifier = Modifier.padding(vertical = 4.dp))
}
