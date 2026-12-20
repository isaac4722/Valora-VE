package ve.valorave.app.ui.products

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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import ve.valorave.app.core.fold
import ve.valorave.app.core.fmtDate
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtPct
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.core.parseLocaleNum
import ve.valorave.app.core.presentationLabel
import ve.valorave.app.core.totalVariation
import ve.valorave.app.core.priceVariation
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.toast
import java.time.LocalDateTime
import ve.valorave.app.data.AppStore
import ve.valorave.app.core.CartItem
import ve.valorave.app.ui.lista.ConfirmSheet
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.K_TARGET_EPS
import ve.valorave.app.core.Presentation
import ve.valorave.app.core.PriceRecord
import ve.valorave.app.core.Product
import ve.valorave.app.core.ProductCategory
import ve.valorave.app.core.RateModule
import ve.valorave.app.core.RateSource
import ve.valorave.app.ui.nav.ScanRequest
import ve.valorave.app.services.Sharing
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeFlag
import ve.valorave.app.ui.theme.VeFonts
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.kit.VeStepper
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.core.parseCSV
import ve.valorave.app.core.storesInUse
import ve.valorave.app.core.toCSV
import ve.valorave.app.ui.kit.statusBarHeight
import ve.valorave.app.ui.kit.bottomInset
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── Productos (products_screen.dart + product_sheet.dart) ──────────────────

@Composable
fun ProductsScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var q by remember { mutableStateOf("") }
    var chip by remember { mutableStateOf<String?>(null) }
    var page by remember { mutableStateOf(0) }
    var ficha by remember { mutableStateOf<Product?>(null) }
    var newSheet by remember { mutableStateOf(false) }
    var importCsv by remember { mutableStateOf(false) }

    val products = state.data.products
    val categories = products.map { it.category }.distinct()
    val filtered = products.filter { p ->
        (chip == null || (chip == "nodisponibles" && p.isUnavailable) ||
            (chip == "conmeta" && p.targetPrice != null) ||
            chip == p.category.code) &&
            (q.isBlank() || fold(p.name).contains(fold(q)) ||
                (p.barcode ?: "").contains(q))
    }
    val perPage = 20
    val pages = if (filtered.isEmpty()) 0 else (filtered.size + perPage - 1) / perPage
    val shown = filtered.drop(page * perPage).take(perPage)

    Column(Modifier.fillMaxWidth()) {
        LazyColumn(
            Modifier.fillMaxWidth().weight(1f),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(
                start = 20.dp, end = 20.dp, top = statusBarHeight() + 8.dp, bottom = 12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("MÁS".uppercase(), color = ve.mutedFg,
                            style = VeText.caption(FontWeight.W600))
                        Text("Productos", style = VeText.display(FontWeight.W600), color = ve.fg)
                    }
                    Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp)).clickable { importCsv = true },
                        contentAlignment = Alignment.Center) {
                        VeIcon("upload", size = 18.dp, tint = ve.fg)
                    }
                    Spacer(Modifier.width(6.dp))
                    Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp)).clickable {
                        exportProductsCsv(context, store)
                    }, contentAlignment = Alignment.Center) {
                        VeIcon("fileText", size = 18.dp, tint = ve.fg)
                    }
                }
            }
            item {
                // Hero TU LIBRO
                val conMeta = products.count { it.targetPrice != null }
                val sinStock = products.count { it.isUnavailable }
                val tiendas = storesInUse(products, state.data.purchases).size
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text("${products.size}", style = VeText.tabularDisplay(FontWeight.W600), color = ve.fg)
                        Text("productos guardados", color = ve.mutedFg, style = VeText.caption())
                    }
                    Stat("target", "Con meta", conMeta, ve.warn)
                    Stat("package", "Sin stock", sinStock, ve.neg)
                    Stat("store", "Tiendas", tiendas, ve.pos)
                }
            }
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) {
                        VeInput(q, { q = it; page = 0 }, hint = "Buscar producto…")
                    }
                    Spacer(Modifier.width(8.dp))
                    Box(Modifier.size(40.dp).clip(RoundedCornerShape(10.dp)).background(ve.muted)
                        .clickable { nav.navigate("scanner/0") },
                        contentAlignment = Alignment.Center) {
                        VeIcon("scanLine", size = 18.dp, tint = ve.fg)
                    }
                }
            }
            item {
                LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(listOf<String?>(null) + categories.map { it.code } +
                        listOf("nodisponibles", "conmeta")) { c ->
                        val label = when (c) {
                            null -> "Todas"
                            "nodisponibles" -> "No disponibles"
                            "conmeta" -> "Con meta"
                            else -> ProductCategory.from(c).label
                        }
                        VeChip(label, selected = chip == c, onClick = { chip = c; page = 0 })
                    }
                }
            }
            if (products.isEmpty()) {
                item {
                    VeEmpty(
                        icon = { VeIcon("package", size = 30.dp, tint = ve.faint) },
                        title = "Sin productos",
                        sub = "Agrega uno nuevo o importa un CSV con «Nombre» y «Código».")
                }
            } else if (shown.isEmpty()) {
                item {
                    VeEmpty(title = "Sin resultados para «$q».",
                        sub = "Prueba con otra palabra o revisa los filtros.")
                }
            } else {
                item {
                    Text("${filtered.size} productos", color = ve.faint, style = VeText.caption())
                }
                items(shown, key = { it.id }) { p ->
                    ProductRow(p = p, onClick = { ficha = p })
                }
                if (pages > 1) {
                    item {
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            VeBtn("Anterior", kind = VeBtnKind.SECONDARY,
                                enabled = page > 0, onClick = { page-- })
                            Text("Página ${page + 1} de $pages", color = ve.mutedFg,
                                style = VeText.caption(), modifier = Modifier.weight(1f),
                                textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                            VeBtn("Siguiente", kind = VeBtnKind.SECONDARY,
                                enabled = page < pages - 1, onClick = { page++ })
                        }
                    }
                }
                item {
                    Text("Toca un producto para ver su precio por tienda, si está disponible y tu meta.",
                        color = ve.faint, style = VeText.caption())
                }
            }
        }
        Box(Modifier.fillMaxWidth().background(ve.bg).bottomInset().padding(horizontal = 20.dp, vertical = 10.dp)) {
            VeBtn("Agregar producto", full = true,
                icon = { VeIcon("plus", size = 16.dp, tint = ve.onPrimary) },
                onClick = { newSheet = true })
        }
    }

    ficha?.let { p ->
        ProductSheet(product = p, onDismiss = { ficha = null }, nav = nav)
    }
    if (newSheet) {
        NewProductSheet(barcode = null, onDismiss = { newSheet = false })
    }
    if (importCsv) {
        ImportCsvSheet(onDismiss = { importCsv = false })
    }
}

@Composable
private fun veTextDisplay() = VeText.display(FontWeight.W600)

@Composable
private fun Stat(icon: String, label: String, n: Int, tone: androidx.compose.ui.graphics.Color) {
    val ve = veTheme()
    Column(horizontalAlignment = Alignment.CenterHorizontally,
        modifier = Modifier.clip(RoundedCornerShape(10.dp)).background(ve.muted).padding(8.dp)) {
        VeIcon(icon, size = 15.dp, tint = tone)
        Text("$n", color = ve.fg, style = VeText.tabularBody(FontWeight.W700))
        Text(label, color = ve.faint, style = VeText.caption(), fontSize = 10.sp)
    }
}

/** Fila del catálogo (clave estable por id para LazyColumn). */
@Composable
private fun ProductRow(p: Product, onClick: () -> Unit) {
    val ve = veTheme()
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
        .background(ve.card)
        .clickable { onClick() }
        .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(p.name, style = VeText.body(FontWeight.W600), color = ve.fg,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            val tiendasN = p.records.mapNotNull { it.store }.distinct().size
            Text("${if (tiendasN > 0) "$tiendasN tiendas · " else ""}" +
                (p.latestRecord?.let { timeAgo(it.date) } ?: "sin registros"),
                color = ve.faint, style = VeText.caption())
        }
        val (badge, toneKey) = statusKey(p)
        val tone = when (toneKey) {
            1 -> ve.neg; 2 -> ve.pos; 3 -> ve.warn; else -> ve.mutedFg
        }
        if (badge != null) {
            Box(Modifier.clip(RoundedCornerShape(7.dp))
                .background(tone.copy(alpha = 0.12f))
                .padding(horizontal = 7.dp, vertical = 3.dp)) {
                Text(badge, color = tone, style = VeText.caption(FontWeight.W700),
                    fontSize = 10.sp)
            }
            Spacer(Modifier.width(8.dp))
        }
        val price = p.latestRecord?.price
        Text(if (price != null && price > 0) fmtUSD(price) else "—",
            color = ve.fg, style = VeText.tabularBody(FontWeight.W700))
    }
}

/** Clave semántica del estado: 1 neg · 2 pos · 3 warn · 0 neutral. */
private fun statusKey(p: Product): Pair<String?, Int> {
    val last = p.latestRecord
    return when {
        p.isUnavailable -> "No disponible" to 1
        p.targetPrice != null && last != null ->
            if (last.price <= p.targetPrice!! * (1 - K_TARGET_EPS))
                "Meta OK" to 2
            else if (p.records.size >= 2) {
                val prev = p.records[p.records.size - 2]
                when {
                    last.price > prev.price -> "Sube" to 1
                    last.price < prev.price -> "Baja" to 2
                    else -> "Estable" to 0
                }
            } else "Sin dato" to 0
        else -> null to 0
    }
}

/** CSV de productos: Producto;Código;Categoría;PrecioUSD;… */
fun exportProductsCsv(context: android.content.Context, store: AppStore) {
    val rows = ArrayList<List<String>>()
    rows.add(listOf("Producto", "Código", "Categoría", "PrecioUSD", "PrecioOriginal",
        "Moneda", "Tienda", "Tasa", "Fuente", "Fecha"))
    for (p in store.data.products) {
        for (r in p.records) {
            rows.add(listOf(p.name, p.barcode ?: "", p.category.label,
                fmtNum(r.price, 4), fmtNum(r.originalPrice, 2), r.currency,
                r.store ?: "", fmtNum(r.rate, 4), r.sourceId, fmtDate(r.date)))
        }
    }
    val csv = toCSV(rows, ";")
    val file = Sharing.downloadText(context, "productos-valorave.csv", csv)
    if (file != null) {
        Sharing.shareFile(context, file, "text/csv")
    }
}

@Composable
fun ImportCsvSheet(onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val context = LocalContext.current
    val launcher = androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.GetContent()) { uri ->
        if (uri != null) {
            try {
                val text = context.contentResolver.openInputStream(uri)?.bufferedReader()?.readText() ?: ""
                val rows = parseCSV(text)
                val header = rows.firstOrNull() ?: return@rememberLauncherForActivityResult
                val iCodigo = header.indexOfFirst { fold(it) == "codigo" || fold(it) == "código" }
                val iNombre = header.indexOfFirst {
                    fold(it) in setOf("nombre", "producto", "name")
                }
                val iFecha = header.indexOfFirst { fold(it) == "fecha" }
                var added = 0
                val parsed = rows.drop(1).map { r ->
                    Triple(
                        r.getOrNull(if (iNombre >= 0) iNombre else 0) ?: "",
                        if (iCodigo >= 0) r.getOrNull(iCodigo) ?: "" else "",
                        null as LocalDateTime?,
                    )
                }
                val result = store.importProducts(parsed)
                toast(context, "$result importado(s)")
            } catch (_: Exception) {
                toast(context, "No se pudo leer el CSV")
            }
        }
        onDismiss()
    }
    VeSheet(onDismiss = onDismiss, title = "Importar CSV") {
        Text("Acepta columnas Código, Nombre y Fecha (ISO, dd/mm/aaaa o dd-mmm-aaaa). El dedupe es por código o nombre.",
            color = ve.mutedFg, style = VeText.body())
        Spacer(Modifier.height(12.dp))
        VeBtn("Elegir archivo", full = true, onClick = { launcher.launch("*/*") })
    }
}

// ─── Ficha del producto ─────────────────────────────────────────────────────

@Composable
fun ProductSheet(product: Product, onDismiss: () -> Unit, nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var p by remember(product.id) { mutableStateOf(product) }
    var editRecord by remember { mutableStateOf<String?>(null) }
    var showDelete by remember { mutableStateOf(false) }

    val latest = p.latestRecord
    val target = p.targetPrice

    VeSheet(onDismiss = onDismiss, title = "Ficha del producto",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Eliminar", kind = VeBtnKind.DANGER,
                    modifier = Modifier.weight(1f),
                    icon = { VeIcon("trash2", size = 15.dp, tint = ve.destructive) },
                    onClick = { showDelete = true })
                VeBtn("Agregar a la lista", modifier = Modifier.weight(1f),
                    onClick = {
                        val price = p.latestRecord?.price ?: 0.0
                        if (price <= 0) {
                            toast(context, "Regístrale el precio primero")
                        } else {
                            store.addToCart(CartItem(
                                id = "", productId = p.id, name = p.name, quantity = 1,
                                price = price, currency = "USD", barcode = p.barcode,
                                size = if (p.size > 1) p.size else null, sizeUnit = p.sizeUnit))
                            toast(context, "${p.name} agregado a la lista")
                            onDismiss()
                        }
                    })
            }
        }) {
        // Cabecera
        Text(p.category.label.uppercase(), color = ve.mutedFg,
            style = VeText.caption(FontWeight.W700))
        Spacer(Modifier.height(2.dp))
        var nameEdit by remember { mutableStateOf(p.name) }
        VeInput(nameEdit, { nameEdit = it }, hint = "Nombre del producto")
        p.barcode?.let {
            Spacer(Modifier.height(4.dp))
            Text(it, style = VeFonts.mono.let { f ->
                VeText.body().copy(fontFamily = f) }, color = ve.faint)
        }
        Text(presentationLabel(p), color = ve.faint, style = VeText.caption())
        Spacer(Modifier.height(8.dp))
        if (nameEdit.trim() != p.name) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Guardar cambios", onClick = {
                    p = p.copy(name = nameEdit.trim())
                    store.updateProduct(p.id, p)
                })
                VeBtn("Descartar", kind = VeBtnKind.GHOST,
                    onClick = { nameEdit = p.name })
            }
        }
        Spacer(Modifier.height(12.dp))
        // Precio vigente
        VeEyebrow("Precio vigente")
        if (latest != null) {
            Text(fmtUSD(latest.price), style = VeText.tabularDisplay(FontWeight.W700), color = ve.fg)
            val prev = p.records.getOrNull(p.records.indexOf(latest) - 1)
            if (prev != null && prev.price > 0) {
                Text(fmtPct(priceVariation(prev.price, latest.price)),
                    color = if (latest.price > prev.price) ve.neg else ve.pos,
                    style = VeText.body(FontWeight.W600))
            }
            Text("${timeAgo(latest.date)} · ${latest.store ?: "Sin tienda"} · pagó ${fmtNum(latest.originalPrice, 2)} ${latest.currency}",
                color = ve.mutedFg, style = VeText.caption())
        } else {
            Text("Sin registros aún", color = ve.mutedFg, style = VeText.body())
        }
        Spacer(Modifier.height(12.dp))
        // Registrar precio
        var price by remember { mutableStateOf("") }
        var pstore by remember { mutableStateOf("") }
        VeEyebrow("Registrar precio")
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(Modifier.weight(1f)) {
                VeInput(price, { price = it }, hint = "Precio que pagaste (USD)", keyboardDecimal = true)
            }
        }
        Spacer(Modifier.height(8.dp))
        VeInput(pstore, { pstore = it }, hint = "Tienda (opcional)")
        Spacer(Modifier.height(8.dp))
        Text("Se registra con fecha de hoy · ${fmtDate(LocalDateTime.now())}",
            color = ve.faint, style = VeText.caption())
        Spacer(Modifier.height(8.dp))
        VeBtn("Registrar precio", full = true, onClick = {
            val v = parseLocaleNum(price) ?: 0.0
            if (v <= 0) {
                toast(context, "Precio inválido: debe ser mayor que 0")
                return@VeBtn
            }
            val ctx = store.contextOf(RateModule.FINANCE)
            val prevPrice = p.latestRecord?.price
            store.addRecord(p.id, PriceRecord(
                id = "", price = v, originalPrice = v ?: 0.0, currency = "USD", quantity = 1,
                store = pstore.trim().takeIf { it.isNotEmpty() },
                rate = ctx.unitsPerUSD(Currency.VES) ?: 0.0,
                sourceId = ctx.sel(Currency.VES), date = LocalDateTime.now()))
            p = store.data.products.first { it.id == p.id }
            // Aviso de subida + meta
            if (prevPrice != null && prevPrice > 0) {
                graph.alerts.checkProductRise(store, p.id, p.name, prevPrice, v, pstore.trim())
            }
            if (target != null && v < target * (1 - K_TARGET_EPS)) {
                toast(context, "¡Bajo tu meta! El precio quedó por debajo de ${fmtUSD(target)}")
            }
            price = ""; pstore = ""
        })
        Spacer(Modifier.height(12.dp))
        // Ajustes del producto
        VeEyebrow("Ajustes del producto")
        Spacer(Modifier.height(8.dp))
        var targetText by remember { mutableStateOf(target?.let { fmtNum(it, 2) } ?: "") }
        VeInput(targetText, { targetText = it }, label = "Meta de precio (USD)",
            hint = "Meta", keyboardDecimal = true)
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            VeBtn(if (target != null) "Quitar meta" else "Fijar meta",
                kind = VeBtnKind.SECONDARY,
                onClick = {
                    val v = parseLocaleNum(targetText)
                    store.setTarget(p.id, v?.takeIf { it > 0 })
                    p = store.data.products.first { it.id == p.id }
                })
            VeBtn(if (p.isUnavailable) "Marcar disponible" else "Marcar no disponible",
                kind = VeBtnKind.SECONDARY,
                onClick = {
                    store.setUnavailable(p.id, !p.isUnavailable)
                    p = store.data.products.first { it.id == p.id }
                })
        }
        Spacer(Modifier.height(12.dp))
        // Historial de registros
        VeEyebrow("Historial de registros")
        for (r in p.records.takeLast(30).reversed()) {
            Row(Modifier.fillMaxWidth().padding(vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(fmtUSD(r.price), color = ve.fg,
                        style = VeText.tabularBody(FontWeight.W600))
                    Text("${fmtDate(r.date)} · ${r.store ?: "Sin tienda"}",
                        color = ve.faint, style = VeText.caption())
                }
                Text("✎", color = ve.mutedFg, style = VeText.body(),
                    modifier = Modifier.clickable { editRecord = r.id })
                Spacer(Modifier.width(12.dp))
                Text("🗑", color = ve.destructive, style = VeText.body(),
                    modifier = Modifier.clickable {
                        store.deleteRecord(p.id, r.id)
                        p = store.data.products.first { it.id == p.id }
                    })
            }
        }
    }

    if (showDelete) {
        ConfirmSheet(
            title = "Eliminar producto",
            body = "Se elimina «${p.name}» con sus ${p.records.size} registro(s) y se quita de la lista de compras.",
            confirm = "Eliminar", cancel = "Cancelar",
            onDismiss = { showDelete = false },
            onConfirm = {
                store.deleteProduct(p.id)
                showDelete = false
                onDismiss()
            })
    }
}

// ─── Nuevo producto ────────────────────────────────────────────────────────

@Composable
fun NewProductSheet(barcode: String?, onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current

    var name by remember { mutableStateOf("") }
    var code by remember { mutableStateOf(barcode ?: "") }
    var category by remember { mutableStateOf(ProductCategory.OTROS) }
    var presentation by remember { mutableStateOf(Presentation.UNIT) }
    var sizeText by remember { mutableStateOf("") }
    var price by remember { mutableStateOf("") }
    var pstore by remember { mutableStateOf("") }
    var priceCurrency by remember { mutableStateOf(Currency.USD) }

    val dup = code.takeIf { it.isNotBlank() }?.let { c ->
        state.data.products.firstOrNull { (it.barcode ?: "") == c }
    }

    VeSheet(onDismiss = onDismiss, title = "Nuevo producto",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    modifier = Modifier.weight(1f), onClick = onDismiss)
                VeBtn("Crear producto", modifier = Modifier.weight(1f), onClick = {
                    if (name.trim().isEmpty()) {
                        toast(context, "El nombre es obligatorio")
                        return@VeBtn
                    }
                    val v = parseLocaleNum(price)
                    val ctx = store.contextOf(RateModule.FINANCE)
                    if (v != null && v > 0 && priceCurrency != Currency.USD &&
                        (ctx.unitsPerUSD(priceCurrency) ?: 0.0) <= 0) {
                        toast(context, "Sin tasa activa para ${priceCurrency.code} — usa USD")
                        return@VeBtn
                    }
                    if (v != null && v <= 0) {
                        toast(context, "Precio inválido: debe ser mayor que 0")
                        return@VeBtn
                    }
                    val usd = if (v == null) null else ctx.toUSD(v, priceCurrency)
                    val size = parseLocaleNum(sizeText)
                    store.addProduct(Product(
                        id = "", name = name.trim(),
                        barcode = code.takeIf { it.isNotBlank() },
                        category = category, presentation = presentation,
                        size = size?.takeIf { it > 1 } ?: 1.0,
                        sizeUnit = when (presentation) {
                            Presentation.WEIGHT -> "g"
                            Presentation.VOLUME -> "ml"
                            else -> null
                        },
                        createdAt = LocalDateTime.now(), records = emptyList()),
                        usd?.let {
                            PriceRecord(id = "", price = it, originalPrice = v ?: 0.0,
                                currency = priceCurrency.code, quantity = 1,
                                store = pstore.takeIf { it.isNotBlank() },
                                rate = ctx.unitsPerUSD(Currency.VES) ?: 0.0,
                                sourceId = ctx.sel(Currency.VES), date = LocalDateTime.now())
                        })
                    toast(context, "${name.trim()} creado")
                    onDismiss()
                })
            }
        }) {
        VeEyebrow("Lo básico")
        Spacer(Modifier.height(6.dp))
        VeInput(name, { name = it }, hint = "p. ej. Pasta larga 500 g")
        Spacer(Modifier.height(8.dp))
        VeInput(code, { code = it }, label = "Código de barras", hint = "Opcional")
        if (dup != null) {
            Text("Ese código ya está en el libro como «${dup.name}»", color = ve.warn,
                style = VeText.caption())
        }
        Spacer(Modifier.height(12.dp))
        VeEyebrow("Categoría y presentación")
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            VeChip("Unidad", selected = presentation == Presentation.UNIT,
                onClick = { presentation = Presentation.UNIT })
            VeChip("Peso", selected = presentation == Presentation.WEIGHT,
                onClick = { presentation = Presentation.WEIGHT })
            VeChip("Volumen", selected = presentation == Presentation.VOLUME,
                onClick = { presentation = Presentation.VOLUME })
            VeChip("Paquete", selected = presentation == Presentation.PACK,
                onClick = { presentation = Presentation.PACK })
        }
        if (presentation == Presentation.WEIGHT || presentation == Presentation.VOLUME) {
            Spacer(Modifier.height(6.dp))
            VeInput(sizeText, { sizeText = it }, hint = "Tamaño (g / ml)", keyboardDecimal = true)
        }
        Spacer(Modifier.height(6.dp))
        LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            items(ProductCategory.entries) { c ->
                VeChip(c.label, selected = category == c, onClick = { category = c })
            }
        }
        Spacer(Modifier.height(12.dp))
        VeEyebrow("Primer precio (opcional · fecha de hoy)")
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Bottom) {
            Box(Modifier.weight(1f)) {
                VeInput(price, { price = it }, hint = "Precio que pagaste", keyboardDecimal = true)
            }
            Row(Modifier.clip(RoundedCornerShape(10.dp)).clickable {
                val next = Currency.focusOrder(state.data.settings.currencyOrder)
                    .firstOrNull { it != priceCurrency } ?: Currency.USD
                priceCurrency = next
            }.padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
                VeFlag(priceCurrency, size = 20)
                VeIcon("chevronDown", size = 13.dp, tint = ve.mutedFg)
            }
        }
        Spacer(Modifier.height(8.dp))
        VeInput(pstore, { pstore = it }, hint = "Tienda (opcional)")
        Spacer(Modifier.height(6.dp))
        Text("Si no registras precio, igual se crea: lo agregas después desde su ficha.",
            color = ve.faint, style = VeText.caption())
    }
}
