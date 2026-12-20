package ve.valorave.app.ui.history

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
import androidx.compose.foundation.lazy.LazyRow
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
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import ve.valorave.app.core.fold
import ve.valorave.app.core.fmtDate
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.ui.theme.veTheme
import java.time.LocalDate
import ve.valorave.app.data.AppStore
import ve.valorave.app.ui.lista.ConfirmSheet
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.Purchase
import ve.valorave.app.core.RateSource
import ve.valorave.app.services.Sharing
import ve.valorave.app.ui.nav.TabBus
import ve.valorave.app.services.TicketFiles
import ve.valorave.app.ui.tickets.TicketImage
import ve.valorave.app.ui.tickets.TicketViewer
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.core.toCSV
import ve.valorave.app.ui.kit.statusBarHeight
import ve.valorave.app.ui.kit.bottomInset
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── Historial (history_screen.dart + export_sheet.dart) ────────────────────

@Composable
fun HistoryScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = androidx.compose.ui.platform.LocalContext.current

    var period by remember { mutableStateOf(0) } // 0 todo · 7 · 30 · 90 · 365
    var q by remember { mutableStateOf("") }
    var storeChip by remember { mutableStateOf<String?>(null) }
    var page by remember { mutableStateOf(0) }
    var ficha by remember { mutableStateOf<Purchase?>(null) }
    var exportSheet by remember { mutableStateOf<String?>(null) } // "compras" | "movimientos"

    val days = when (period) { 1 -> 7; 2 -> 30; 3 -> 90; 4 -> 365; else -> 0 }
    val purchases = state.data.purchases.filter { p ->
        (days == 0 || java.time.Duration.between(p.date, LocalDateTimeNow()).toDays() <= days) &&
            (storeChip == null || (p.store ?: "").trim() == storeChip ||
                p.items.any { (it.store ?: "").trim() == storeChip }) &&
            (q.isBlank() || fold(p.store ?: "").contains(fold(q)) ||
                fold(p.notes ?: "").contains(fold(q)) ||
                p.items.any { fold(it.name).contains(fold(q)) || fold(it.store ?: "").contains(fold(q)) })
    }
    val stores = state.data.purchases.flatMap { p ->
        listOf(p.store ?: "") + p.items.mapNotNull { it.store }
    }.filter { it.isNotBlank() }.distinct().take(8)

    Column(Modifier.fillMaxWidth()) {
    LazyColumn(
        Modifier.fillMaxWidth().weight(1f),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(
            start = 20.dp, end = 20.dp, top = statusBarHeight() + 8.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("MÁS", color = ve.mutedFg, style = VeText.caption(FontWeight.W600))
                    Text("Historial", style = VeText.display(FontWeight.W600), color = ve.fg)
                }
                Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                    .clickable { nav.navigate("tickets") }, contentAlignment = Alignment.Center) {
                    VeIcon("ticket", size = 18.dp, tint = ve.fg)
                }
                Spacer(Modifier.width(6.dp))
                Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                    .clickable { nav.navigate("constancia") }, contentAlignment = Alignment.Center) {
                    VeIcon("printer", size = 18.dp, tint = ve.fg)
                }
            }
        }
        item {
            LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                items(listOf("Todo", "7 días", "30 días", "90 días", "1 año")) { label ->
                    val idx = listOf("Todo", "7 días", "30 días", "90 días", "1 año").indexOf(label)
                    VeChip(label, selected = period == idx, onClick = { period = idx; page = 0 })
                }
            }
        }
        item {
            VeInput(q, { q = it; page = 0 }, hint = "Buscar por producto, tienda o nota")
            if (stores.isNotEmpty()) {
                Spacer(Modifier.height(6.dp))
                LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(listOf("Todas") + stores) { s ->
                        val v = if (s == "Todas") null else s
                        VeChip(s, selected = storeChip == v, onClick = { storeChip = v; page = 0 })
                    }
                }
            }
        }
        if (purchases.isEmpty()) {
            item {
                VeEmpty(title = "Sin compras",
                    sub = "No hay compras con este filtro. Cierra una compra desde Lista.") {
                    VeBtn("Ir a Lista", onClick = {
                        nav.popBackStack()
                        TabBus.select(2)
                    })
                }
            }
        } else {
            val perPage = 20
            val pages = (purchases.size + perPage - 1) / perPage
            val shown = purchases.drop(page * perPage).take(perPage)
            items(shown, key = { it.id }) { p ->
                val multi = p.items.mapNotNull { it.store }.distinct().size > 1 && p.store == null
                Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                    .background(ve.card).clickable { ficha = p }
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(if (multi) "Compra multitienda"
                            else (p.store?.takeIf { it.isNotBlank() } ?: "Sin tienda"),
                            style = VeText.body(FontWeight.W600), color = ve.fg,
                            maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text("${fmtDate(p.date)} · ${p.items.size} ítems" +
                            (if (p.ticketPhoto != null) " · con ticket" else ""),
                            color = ve.faint, style = VeText.caption())
                    }
                    Text(fmtUSD(p.totalUSD), color = ve.fg,
                        style = VeText.tabularBody(FontWeight.W700))
                    if (p.ticketPhoto != null) {
                        Spacer(Modifier.width(6.dp))
                        Box(Modifier.clip(RoundedCornerShape(7.dp))
                            .background(ve.posBg).padding(horizontal = 6.dp, vertical = 3.dp)) {
                            Text("Ticket", color = ve.pos,
                                style = VeText.caption(FontWeight.W700), fontSize = 10.sp)
                        }
                    } else if (p.rateSourceId != null) {
                        Spacer(Modifier.width(6.dp))
                        Text(RateSource.of(p.rateSourceId)?.shortLabel ?: "",
                            color = ve.faint, style = VeText.caption())
                    }
                }
            }
            if (pages > 1) {
                item {
                    Row(verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        VeBtn("Anterior", kind = VeBtnKind.SECONDARY,
                            enabled = page > 0, onClick = { page-- })
                        Text("Página ${page + 1} de $pages · 20 por página",
                            color = ve.mutedFg, style = VeText.caption(),
                            modifier = Modifier.weight(1f),
                            textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                        VeBtn("Siguiente", kind = VeBtnKind.SECONDARY,
                            enabled = page < pages - 1, onClick = { page++ })
                    }
                }
            }
        }
    }
        // Barra inferior: CSV compras / CSV movimientos (md uniformes, fix v60)
        Row(Modifier.fillMaxWidth().background(ve.bg)
            .bottomInset()
            .padding(horizontal = 20.dp, vertical = 10.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            VeBtn("CSV compras", modifier = Modifier.weight(1f),
                onClick = { exportSheet = "compras" })
            VeBtn("CSV movimientos", modifier = Modifier.weight(1f),
                onClick = { exportSheet = "movimientos" })
        }
    }

    ficha?.let { p ->
        PurchaseSheet(purchase = p, onDismiss = { ficha = null })
    }
    exportSheet?.let { kind ->
        ExportSheet(
            title = if (kind == "compras") "Compras" else "Movimientos de precios",
            subtitle = if (kind == "compras")
                "${state.data.purchases.size} compra(s) guardada(s)"
            else "Cada ítem de cada compra con su moneda original",
            hint = if (kind == "compras") "Una fila por compra: tienda, montos y tasa"
            else "Una fila por ítem con su precio y moneda original",
            onDismiss = { exportSheet = null },
            onExport = {
                exportSheet = null
                val file = if (kind == "compras")
                    exportComprasCsv(context, store)
                else exportMovimientosCsv(context, store)
                file?.let {
                    Sharing.shareFile(context, it, "text/csv")
                }
            })
    }
}

private fun LocalDateTimeNow(): java.time.LocalDateTime = java.time.LocalDateTime.now()

/** CSV compras: Fecha;Tienda;TotalUSD;TotalBs;Tasa;Fuente;Pagado;Ítems */
fun exportComprasCsv(context: android.content.Context, store: AppStore): java.io.File? {
    val rows = ArrayList<List<String>>()
    rows.add(listOf("Fecha", "Tienda", "TotalUSD", "TotalBs", "Tasa", "Fuente", "Pagado", "Ítems"))
    for (p in store.data.purchases) {
        rows.add(listOf(
            fmtDate(p.date),
            p.store ?: "",
            fmtNum(p.totalUSD, 2), fmtNum(p.totalBS, 2), fmtNum(p.rate, 4),
            p.rateSourceId ?: "", fmtNum(p.paidUSD, 2),
            p.items.joinToString(" · ") { "${it.quantity} × ${it.name}" }))
    }
    return Sharing.downloadText(
        context, "compras-valorave.csv", toCSV(rows, ";"))
}

/** CSV movimientos: Fecha;Producto;Cantidad;PrecioUSD;PrecioOriginal;Moneda;Tienda */
fun exportMovimientosCsv(context: android.content.Context, store: AppStore): java.io.File? {
    val rows = ArrayList<List<String>>()
    rows.add(listOf("Fecha", "Producto", "Cantidad", "PrecioUSD", "PrecioOriginal", "Moneda", "Tienda"))
    for (p in store.data.purchases) {
        for (i in p.items) {
            rows.add(listOf(
                fmtDate(p.date), i.name, "${i.quantity}",
                fmtNum(i.priceUSD, 4), fmtNum(i.originalPrice, 2), i.currency,
                i.store ?: p.store ?: ""))
        }
    }
    return Sharing.downloadText(
        context, "movimientos-precios-valorave.csv", toCSV(rows, ";"))
}

// ─── Hoja de exportación (export_sheet.dart) ────────────────────────────────

@Composable
fun ExportSheet(title: String, subtitle: String, hint: String,
                onDismiss: () -> Unit, onExport: () -> Unit) {
    val ve = veTheme()
    VeSheet(onDismiss = onDismiss, title = "Exportar") {
        Row(verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                .background(ve.card)
                .clickable { onExport() }
                .padding(14.dp)) {
            VeIcon("fileText", size = 18.dp, tint = ve.fg)
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(title, style = VeText.body(FontWeight.W700), color = ve.fg)
                Text(subtitle, color = ve.mutedFg, style = VeText.caption())
                Text(hint, color = ve.faint, style = VeText.caption())
            }
            VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
        }
        Spacer(Modifier.height(10.dp))
        Text("El texto jamás abre el diálogo de compartir: los archivos CSV se comparten o se guardan en el dispositivo.",
            color = ve.faint, style = VeText.caption())
    }
}

// ─── Ficha de la compra ─────────────────────────────────────────────────────

@Composable
fun PurchaseSheet(purchase: Purchase, onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val context = androidx.compose.ui.platform.LocalContext.current
    var edit by remember { mutableStateOf(false) }
    var confirmDelete by remember { mutableStateOf(false) }
    var viewer by remember { mutableStateOf(false) }

    val ticketFile = purchase.ticketPhoto?.let {
        TicketFiles.resolve(context, it)
    }

    VeSheet(onDismiss = onDismiss,
        title = purchase.store?.takeIf { it.isNotBlank() } ?: "Compra multitienda",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Eliminar", kind = VeBtnKind.DANGER,
                    modifier = Modifier.weight(1f),
                    onClick = { confirmDelete = true })
                VeBtn("Editar", modifier = Modifier.weight(1f),
                    onClick = { edit = true })
            }
        }) {
        Text(fmtDate(purchase.date).uppercase(), color = ve.mutedFg,
            style = VeText.caption(FontWeight.W700))
        Spacer(Modifier.height(6.dp))
        Text(fmtUSD(purchase.totalUSD), style = VeText.tabularDisplay(FontWeight.W700), color = ve.fg)
        Text("Bs ${fmtNum(purchase.totalBS, 2)} · tasa ${fmtNum(purchase.rate, 4)}",
            color = ve.mutedFg, style = VeText.body())
        Spacer(Modifier.height(8.dp))
        Box(Modifier.clip(RoundedCornerShape(7.dp)).background(ve.muted)
            .padding(horizontal = 7.dp, vertical = 3.dp)) {
            Text("${purchase.items.size} ítems", color = ve.mutedFg,
                style = VeText.caption(FontWeight.W700))
        }
        Spacer(Modifier.height(12.dp))
        val byStore = purchase.items.groupBy { it.store ?: "" }
        for ((st, items) in byStore) {
            if (purchase.store == null && st.isNotEmpty()) {
                VeEyebrow(st)
            } else if (purchase.store == null) {
                VeEyebrow("Sin asignar")
            }
            for (i in items) {
                Row(Modifier.fillMaxWidth().padding(vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Text("${i.quantity} × ${i.name}" +
                        (i.size?.let { " · ${fmtNum(it, 0)} ${i.sizeUnit ?: ""}" } ?: ""),
                        color = ve.mutedFg, style = VeText.caption(),
                        modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(fmtUSD(i.priceUSD * i.quantity), color = ve.fg,
                        style = VeText.tabularBody(FontWeight.W600))
                }
            }
        }
        purchase.notes?.let {
            Spacer(Modifier.height(10.dp))
            VeEyebrow("Notas")
            Text(it, color = ve.mutedFg, style = VeText.body())
        }
        if (ticketFile != null) {
            Spacer(Modifier.height(12.dp))
            VeEyebrow("Ticket")
            Spacer(Modifier.height(6.dp))
            Box(Modifier.fillMaxWidth().height(120.dp)
                .clip(RoundedCornerShape(10.dp)).background(ve.muted)
                .clickable { viewer = true },
                contentAlignment = Alignment.Center) {
                TicketImage(file = ticketFile, modifier = Modifier.fillMaxWidth())
            }
            Text("Ver con zoom", color = ve.primary, style = VeText.caption(FontWeight.W700),
                modifier = Modifier.padding(top = 6.dp).clickable { viewer = true })
        }
    }

    if (edit) {
        EditPurchaseSheet(purchase, onDismiss = { edit = false })
    }
    if (confirmDelete) {
        ConfirmSheet(
            title = "Eliminar compra",
            body = "Se quita el asiento del historial. Los productos registrados no se tocan.",
            confirm = "Eliminar", cancel = "Cancelar",
            onDismiss = { confirmDelete = false },
            onConfirm = {
                store.deletePurchase(purchase.id)
                confirmDelete = false
                onDismiss()
            })
    }
    if (viewer) {
        TicketViewer(
            title = (purchase.store ?: "Compra") + " · " + fmtDate(purchase.date),
            file = ticketFile, totalUSD = purchase.totalUSD, totalBS = purchase.totalBS,
            rate = purchase.rate, onDismiss = { viewer = false },
            onRemove = {
                store.updatePurchase(purchase.id, purchase.copy(ticketPhoto = null))
                TicketFiles.delete(
                    context, purchase.ticketPhoto)
                viewer = false
            })
    }
}

@Composable
private fun EditPurchaseSheet(purchase: Purchase, onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    var storeName by remember { mutableStateOf(purchase.store ?: "") }
    var notes by remember { mutableStateOf(purchase.notes ?: "") }

    VeSheet(onDismiss = onDismiss, title = "Editar compra",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    modifier = Modifier.weight(1f), onClick = onDismiss)
                VeBtn("Guardar", modifier = Modifier.weight(1f), onClick = {
                    store.updatePurchase(purchase.id, purchase.copy(
                        store = storeName.trim().takeIf { it.isNotEmpty() },
                        notes = notes.trim().takeIf { it.isNotEmpty() }))
                    onDismiss()
                })
            }
        }) {
        VeInput(storeName, { storeName = it }, label = "Tienda", hint = "Nombre de la tienda")
        Spacer(Modifier.height(10.dp))
        VeInput(notes, { notes = it }, label = "Notas", hint = "Una nota para ti")
    }
}
