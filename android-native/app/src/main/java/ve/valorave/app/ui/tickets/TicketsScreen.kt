package ve.valorave.app.ui.tickets

import android.content.Intent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import androidx.navigation.NavHostController
import ve.valorave.app.core.fmtDate
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.toast
import java.io.File
import ve.valorave.app.ui.lista.ConfirmSheet
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.services.Sharing
import ve.valorave.app.ui.nav.TabBus
import ve.valorave.app.services.TicketFiles
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import ve.valorave.app.ui.kit.bottomInset

// ─── Galería de Tickets (tickets_screen.dart) ───────────────────────────────

@Composable
fun TicketImage(file: File?, modifier: Modifier = Modifier) {
    val bmp = remember(file?.absolutePath) {
        file?.let {
            try { android.graphics.BitmapFactory.decodeStream(it.inputStream()) } catch (_: Exception) { null }
        }
    }
    if (bmp != null) {
        Image(bitmap = bmp.asImageBitmapSafe(), contentDescription = "Ticket",
            contentScale = ContentScale.Crop, modifier = modifier)
    } else {
        Box(modifier.background(Color(0xFF111827)), contentAlignment = Alignment.Center) {
            VeIcon("imageOff", size = 28.dp, tint = Color(0xFF7C8AA0))
        }
    }
}

private fun android.graphics.Bitmap.asImageBitmapSafe(): androidx.compose.ui.graphics.ImageBitmap =
    this.asImageBitmap()

@Composable
fun TicketsScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var attachTo by remember { mutableStateOf(false) }
    var viewer by remember { mutableStateOf<String?>(null) }

    val withTickets = state.data.purchases.filter { it.ticketPhoto != null }
    val purchases = state.data.purchases

    Column(Modifier.fillMaxWidth()) {
        Column(Modifier.weight(1f).bottomInset().padding(horizontal = 20.dp)) {
            Spacer(Modifier.height(statusBarHeight() + 8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                    .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                    VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
                }
                Text("Galería", style = VeText.display(FontWeight.W600), color = ve.fg,
                    modifier = Modifier.weight(1f))
            }
            Spacer(Modifier.height(16.dp))
            if (purchases.isEmpty()) {
                VeEmpty(
                    icon = { VeIcon("ticket", size = 30.dp, tint = ve.faint) },
                    title = "Sin tickets todavía",
                    sub = "Fotografía el recibo al cerrar una compra (Cerrar compra · Foto del ticket) y aparecerá aquí, con su fecha y total.",
                ) {
                    VeBtn("Ir a la lista de compras", onClick = {
                        nav.popBackStack()
                        TabBus.select(2)
                    })
                }
            } else if (withTickets.isEmpty()) {
                VeEmpty(
                    icon = { VeIcon("ticket", size = 30.dp, tint = ve.faint) },
                    title = "Sin tickets todavía",
                    sub = "Fotografía el recibo al cerrar una compra (Cerrar compra · Foto del ticket) y aparecerá aquí, con su fecha y total.",
                ) {
                    VeBtn("Adjuntar a una compra", onClick = { attachTo = true })
                }
            } else {
                LazyVerticalGrid(
                    columns = GridCells.Fixed(2),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    items(withTickets) { p ->
                        Column(Modifier.clip(RoundedCornerShape(12.dp))
                            .background(ve.card)
                            .clickable { viewer = p.id }) {
                            Box(Modifier.fillMaxWidth().aspectRatio(4f / 3f)) {
                                TicketImage(TicketFiles.resolve(context, p.ticketPhoto),
                                    Modifier.fillMaxSize())
                            }
                            Column(Modifier.padding(10.dp)) {
                                Text(p.store?.takeIf { it.isNotBlank() } ?: "Compra",
                                    style = VeText.body(FontWeight.W600), color = ve.fg,
                                    maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text("${fmtDate(p.date)} · ${fmtUSD(p.totalUSD)}",
                                    color = ve.mutedFg, style = VeText.caption())
                            }
                        }
                    }
                    item {
                        Column(Modifier.fillMaxWidth().aspectRatio(0.75f)
                            .clip(RoundedCornerShape(12.dp))
                            .border(1.dp, ve.border, RoundedCornerShape(12.dp))
                            .clickable { attachTo = true },
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center) {
                            VeIcon("camera", size = 24.dp, tint = ve.mutedFg)
                            Text("Foto del ticket", color = ve.mutedFg, style = VeText.caption())
                            VeBtn("Agregar", kind = VeBtnKind.GHOST,
                                onClick = { attachTo = true })
                        }
                    }
                }
                Spacer(Modifier.height(16.dp))
                Text("La foto se comprime al guardarla y queda atada a su compra del historial.",
                    color = ve.faint, style = VeText.caption(), textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth())
            }
        }
    }

    if (attachTo) {
        AttachTicketSheet(onDismiss = { attachTo = false })
    }
    viewer?.let { id ->
        val p = withTickets.firstOrNull { it.id == id }
        if (p != null) {
            TicketViewer(
                title = (p.store?.takeIf { it.isNotBlank() } ?: "Compra") + " · " + fmtDate(p.date),
                file = TicketFiles.resolve(context, p.ticketPhoto),
                totalUSD = p.totalUSD, totalBS = p.totalBS, rate = p.rate,
                onDismiss = { viewer = null },
                onRemove = {
                    store.updatePurchase(p.id, p.copy(ticketPhoto = null))
                    TicketFiles.delete(context, p.ticketPhoto)
                    viewer = null
                })
        }
    }
}

@Composable
fun AttachTicketSheet(onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var selected by remember { mutableStateOf<String?>(null) }

    var cameraFile by remember { mutableStateOf<File?>(null) }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok ->
        val f = cameraFile
        if (ok && f != null && f.exists() && selected != null) {
            val purchase = state.data.purchases.firstOrNull { it.id == selected }
            if (purchase != null) {
                val bytes = f.readBytes()
                f.delete()
                val rel = TicketFiles.saveTicket(context, bytes)
                if (rel != null) {
                    store.updatePurchase(purchase.id, purchase.copy(ticketPhoto = rel))
                    toast(context, "Ticket adjuntado")
                }
            }
            onDismiss()
        }
    }
    val gallery = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        if (uri != null && selected != null) {
            val purchase = store.data.purchases.firstOrNull { it.id == selected }
            if (purchase != null) {
                try {
                    val bytes = context.contentResolver.openInputStream(uri)?.readBytes()
                    if (bytes != null) {
                        val rel = TicketFiles.saveTicket(context, bytes)
                        if (rel != null) {
                            store.updatePurchase(purchase.id, purchase.copy(ticketPhoto = rel))
                            toast(context, "Ticket adjuntado")
                        }
                    }
                } catch (_: Exception) { }
            }
        }
        onDismiss()
    }

    val candidates = state.data.purchases.filter { it.ticketPhoto == null }.take(12)

    VeSheet(onDismiss = onDismiss, title = "Agregar ticket") {
        VeEyebrow("Compra asociada")
        Spacer(Modifier.height(6.dp))
        Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
            .clickable { selected = "" }
            .background(if (selected == "") ve.accent else ve.muted)
            .padding(horizontal = 10.dp, vertical = 10.dp)) {
            Text("Sin compra (suelta)", style = VeText.body(FontWeight.W600), color = ve.fg)
        }
        for (p in candidates) {
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                .clickable { selected = p.id }
                .background(if (selected == p.id) ve.accent else Color.Transparent)
                .padding(horizontal = 10.dp, vertical = 10.dp)) {
                Text("${p.store ?: "Multitienda"} · ${fmtDate(p.date)} · ${fmtUSD(p.totalUSD)}",
                    style = VeText.body(FontWeight.W600), color = ve.fg, maxLines = 1,
                    overflow = TextOverflow.Ellipsis)
            }
        }
        Spacer(Modifier.height(8.dp))
        Text("Solo se listan compras que aún no tienen ticket.", color = ve.faint,
            style = VeText.caption())
        Spacer(Modifier.height(12.dp))
        VeBtn("Tomar o elegir foto", full = true, enabled = selected != null, onClick = {
            if (selected == "") {
                toast(context, "Elige una compra para guardar la foto")
                return@VeBtn
            }
            val f = File(context.cacheDir, "ticket-camera.jpg")
            cameraFile = f
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", f)
            camera.launch(uri)
        })
        Spacer(Modifier.height(8.dp))
        VeBtn("Elegir de la galería", kind = VeBtnKind.SECONDARY,
            full = true, enabled = selected != null, onClick = {
                if (selected == "") {
                    toast(context, "Elige una compra para guardar la foto")
                    return@VeBtn
                }
                gallery.launch("image/*")
            })
    }
}

@Composable
fun TicketViewer(
    title: String,
    file: File?,
    totalUSD: Double,
    totalBS: Double,
    rate: Double,
    onDismiss: () -> Unit,
    onRemove: () -> Unit,
) {
    val ve = veTheme()
    val context = LocalContext.current
    var confirm by remember { mutableStateOf(false) }

    Box(Modifier.fillMaxSize().background(Color(0xFF05070C))) {
        Column(Modifier.fillMaxSize()) {
            Spacer(Modifier.height(40.dp))
            Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(38.dp).clip(RoundedCornerShape(19.dp)).clickable { onDismiss() },
                    contentAlignment = Alignment.Center) {
                    VeIcon("x", size = 18.dp, tint = Color.White)
                }
                Spacer(Modifier.width(10.dp))
                Text(title, color = Color(0xFFE8EEF6), style = VeText.body(FontWeight.W600),
                    modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                Box(Modifier.size(38.dp).clip(RoundedCornerShape(19.dp)).clickable {
                    file?.let {
                        Sharing.shareFile(context, it, "image/jpeg")
                    }
                }, contentAlignment = Alignment.Center) {
                    VeIcon("share2", size = 18.dp, tint = Color.White)
                }
                Spacer(Modifier.width(6.dp))
                Box(Modifier.size(38.dp).clip(RoundedCornerShape(19.dp)).clickable { confirm = true },
                    contentAlignment = Alignment.Center) {
                    VeIcon("trash2", size = 18.dp, tint = Color(0xFFF0705F))
                }
            }
            Box(Modifier.weight(1f).fillMaxWidth().padding(16.dp),
                contentAlignment = Alignment.Center) {
                if (file != null) {
                    TicketImage(file, Modifier.fillMaxSize())
                } else {
                    Text("Esta foto ya no está disponible.", color = Color(0xFF7C8AA0),
                        style = VeText.body())
                }
            }
            Box(Modifier.fillMaxWidth().background(Color(0xFF0B0F17)).padding(16.dp)) {
                Column {
                    VeEyebrow("Total pagado")
                    Text("${fmtUSD(totalUSD)} · Bs ${fmtNum(totalBS, 2)} · 1 USD = ${fmtNum(rate, 2)}",
                        color = Color(0xFFE8EEF6), style = VeText.tabularBody(FontWeight.W700))
                    Text("Zoom con dos dedos hasta 8× · la compra vive en Historial",
                        color = Color(0xFF7C8AA0), style = VeText.caption())
                }
            }
        }
    }
    if (confirm) {
        ConfirmSheet(
            title = "¿Quitar la foto del ticket?",
            body = "La compra y sus montos se quedan intactos; solo se quita la foto del recibo.",
            confirm = "Quitar foto", cancel = "Cancelar",
            onDismiss = { confirm = false },
            onConfirm = {
                confirm = false
                onRemove()
                toast(context, "Foto quitada. La compra sigue intacta.")
            })
    }
}
