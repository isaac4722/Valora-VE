package ve.valorave.app.ui.converter

import android.content.Intent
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
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import kotlinx.coroutines.launch
import ve.valorave.app.core.fmtNum
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.BankBadge
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.PayAccount
import ve.valorave.app.core.PayAccountKind
import ve.valorave.app.ui.share.ShareCards
import ve.valorave.app.services.Sharing
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.toast
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── Pago Móvil (port de pago_movil_sheet.dart) ─────────────────────────────

/** Mensaje de cobro: única fuente de verdad = dataLines. */
fun pagoMovilMessage(account: PayAccount, montoBs: Double): String {
    val titulo = if (account.kind == PayAccountKind.TRANSFERENCIA) "Transferencia" else "Pago Móvil"
    val lines = account.dataLines.joinToString("\n") { (l, v) -> "$l: $v" }
    return "$titulo · ${fmtNum(montoBs, 2)} Bs" + if (lines.isEmpty()) "" else "\n$lines"
}

@Composable
fun PagoMovilSheet(nav: NavHostController, onDismiss: () -> Unit, montoBs: Double?) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val accounts = state.data.accounts.filter { it.cobraEnBs }
    var selectedId by remember { mutableStateOf(accounts.firstOrNull { it.isDefault }?.id ?: accounts.firstOrNull()?.id) }
    val account = accounts.firstOrNull { it.id == selectedId }

    VeSheet(onDismiss = onDismiss, title = "Pago Móvil") {
        if (accounts.isEmpty()) {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp)) {
                VeIcon("smartphone", size = 30.dp, tint = ve.faint)
                Text("Agrega tu cuenta y el mensaje sale solo", color = ve.fg,
                    style = VeText.title(FontWeight.W600))
                Text("Guarda tu pago móvil o tu transferencia una vez; después el Conversor arma el cobro por ti.",
                    color = ve.mutedFg, style = VeText.body())
                VeBtn("Ir a Ajustes", full = true, onClick = {
                    onDismiss()
                    nav.navigate("ajustes")
                })
            }
        } else if (account != null) {
            if (montoBs != null && montoBs > 0) {
                Text("${fmtNum(montoBs, 2)} Bs", style = VeText.tabularDisplay(FontWeight.W700),
                    color = ve.fg, modifier = Modifier.align(Alignment.CenterHorizontally))
                Spacer(Modifier.height(12.dp))
            }
            if (accounts.size > 1) {
                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    itemsIndexed(accounts) { _, a ->
                        val sel = a.id == selectedId
                        Row(
                            Modifier.clip(RoundedCornerShape(10.dp))
                                .background(if (sel) ve.accent else ve.muted)
                                .border(1.dp, if (sel) ve.primary else ve.border, RoundedCornerShape(10.dp))
                                .clickable { selectedId = a.id }
                                .padding(horizontal = 10.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            BankBadge(a.bank, size = 16)
                            Text(a.displayLabel, style = VeText.caption(FontWeight.W600), color = ve.fg)
                        }
                    }
                }
                Spacer(Modifier.height(12.dp))
            }
            // Preview del mensaje
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                    .background(ve.muted).padding(14.dp),
            ) {
                Text(pagoMovilMessage(account, montoBs ?: 0.0), color = ve.fg,
                    style = VeText.tabularBody(), modifier = Modifier.verticalScroll(rememberScrollState()))
            }
            Spacer(Modifier.height(10.dp))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                VeIcon("info", size = 14.dp, tint = ve.warn)
                Text("Compartes tus datos de cobro con quien reciba el mensaje.",
                    color = ve.warn, style = VeText.caption())
            }
            Spacer(Modifier.height(14.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Compartir", modifier = Modifier.weight(1f), onClick = {
                    scope.launch {
                        try {
                            val card = ShareCards.pagoMovilCard(
                                context, account, montoBs ?: 0.0, square = true)
                            card?.let {
                                Sharing.shareFile(context, it, "image/png")
                            } ?: toast(context, "No se pudo compartir; mensaje copiado")
                        } catch (_: Exception) {
                            copyMsg(context, account, montoBs ?: 0.0)
                        }
                    }
                })
                VeBtn("Copiar", kind = VeBtnKind.SECONDARY,
                    modifier = Modifier.weight(1f), onClick = { copyMsg(context, account, montoBs ?: 0.0) })
            }
        }
    }
}

private fun copyMsg(context: android.content.Context, account: PayAccount, montoBs: Double) {
    val cm = context.getSystemService(android.content.Context.CLIPBOARD_SERVICE) as android.content.ClipboardManager
    cm.setPrimaryClip(android.content.ClipData.newPlainText("Pago Móvil",
        pagoMovilMessage(account, montoBs)))
    toast(context, "Mensaje de cobro copiado")
}

// ─── Hoja de formato de imagen (export_sheet) ───────────────────────────────

data class ShareFormat(val label: String, val hint: String, val w: Int, val h: Int)

@Composable
fun ShareFormatSheet(onDismiss: () -> Unit, onPick: (ShareFormat) -> Unit) {
    val ve = veTheme()
    val formats = listOf(
        ShareFormat("Chat · 1:1", "WhatsApp, Telegram o cualquier chat · 1080×1080", 1080, 1080),
        ShareFormat("Historia · 9:16", "Pantalla completa para estados e historias · 1080×1920", 1080, 1920),
    )
    VeSheet(onDismiss = onDismiss, title = "Compartir como imagen") {
        for (f in formats) {
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                    .background(ve.card)
                    .border(1.dp, ve.border, RoundedCornerShape(12.dp))
                    .clickable { onPick(f) }
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                VeIcon("share2", size = 18.dp, tint = ve.fg)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(f.label, style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text(f.hint, color = ve.mutedFg, style = VeText.caption())
                }
                VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
            }
        }
    }
}
