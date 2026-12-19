package ve.valorave.app.ui.lista

import android.content.Intent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.LinearProgressIndicator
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import androidx.navigation.NavHostController
import ve.valorave.app.core.cartTotals
import ve.valorave.app.core.computeChange
import ve.valorave.app.core.cacheaQuote
import ve.valorave.app.core.fold
import ve.valorave.app.core.fmtCurrency
import ve.valorave.app.core.fmtMoney
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtPct
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.core.parseLocaleNum
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.kit.hapticTick
import ve.valorave.app.ui.kit.toast
import ve.valorave.app.ui.theme.veTheme
import java.io.File
import java.time.LocalDateTime
import ve.valorave.app.data.AppStore
import ve.valorave.app.core.CartItem
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.Presentation
import ve.valorave.app.core.PriceRecord
import ve.valorave.app.core.Product
import ve.valorave.app.core.ProductCategory
import ve.valorave.app.core.Purchase
import ve.valorave.app.core.PurchaseItem
import ve.valorave.app.core.RateContext
import ve.valorave.app.core.RateModule
import ve.valorave.app.core.RateSource
import ve.valorave.app.services.TicketFiles
import ve.valorave.app.ui.kit.VeCard
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeFlag
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.kit.VeStepper
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.VeToggle
import ve.valorave.app.core.fmtDate
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── ItemEditor (item_editor.dart) — botones Quitar/Guardar 50/50 ──────────

class ItemEditorResult(val item: CartItem?, val remove: Boolean)

@Composable
fun ItemEditor(item: CartItem, onDone: (ItemEditorResult) -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current

    var name by remember { mutableStateOf(item.name) }
    var price by remember { mutableStateOf(if (item.price > 0) fmtNum(item.price, 2) else "") }
    var currency by remember { mutableStateOf(Currency.from(item.currency)) }
    var qty by remember { mutableStateOf(item.quantity) }
    var storeName by remember { mutableStateOf(item.store ?: "") }
    var barcode by remember { mutableStateOf(item.barcode ?: "") }
    var sizeMode by remember { mutableStateOf(if (item.size != null)
        (if (item.sizeUnit == "ml" || item.sizeUnit == "l") 2 else 1) else 0) }
    var sizeVal by remember { mutableStateOf(item.size?.let { fmtNum(it, 0) } ?: "") }
    var sizeUnit by remember { mutableStateOf(item.sizeUnit ?: "g") }

    val isEdit = true
    val stores = state.data.stores
    val suggestions = if (storeName.isBlank()) emptyList()
    else stores.filter { fold(it).contains(fold(storeName)) }.take(6)

    val parsedPrice = parseLocaleNum(price) ?: 0.0
    val parsedSize = parseLocaleNum(sizeVal) ?: 0.0
    val perKg: String? = if (sizeMode > 0 && parsedSize > 0 && parsedPrice > 0) {
        val base = if (sizeMode == 1) {
            if (sizeUnit == "g") parsedPrice / parsedSize * 1000 else parsedPrice / parsedSize
        } else {
            if (sizeUnit == "ml") parsedPrice / parsedSize * 1000 else parsedPrice / parsedSize
        }
        "${fmtNum(parsedPrice, 2)} por ${if (sizeMode == 1) "kg" else "litro"}"
    } else null

    VeSheet(onDismiss = { onDone(ItemEditorResult(null, false)) },
        title = if (isEdit) "Editar ítem" else "Agregar ítem") {
        Text(if (isEdit) "El detalle viaja con el ítem hasta el historial" else "Todo es opcional salvo nombre y precio",
            color = ve.faint, style = VeText.caption())
        Spacer(Modifier.height(12.dp))
        VeInput(name, { name = it }, label = "Producto", hint = "¿Qué estás comprando?")
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Bottom) {
            Box(Modifier.weight(1f)) {
                VeInput(price, { price = it }, label = "Precio unitario", hint = "0,00", keyboardDecimal = true)
            }
            Row(Modifier.clip(RoundedCornerShape(10.dp)).clickable {
                val next = Currency.focusOrder(state.data.settings.currencyOrder)
                    .firstOrNull { it != currency } ?: Currency.USD
                currency = next
            }.padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
                VeFlag(currency, size = 20)
                VeIcon("chevronDown", size = 13.dp, tint = ve.mutedFg)
            }
        }
        Spacer(Modifier.height(10.dp))
        VeEyebrow("Cantidad")
        VeStepper(qty, { qty = it })
        Spacer(Modifier.height(10.dp))
        if (suggestions.isNotEmpty()) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (s in suggestions) {
                    VeChip(s, onClick = { storeName = s })
                }
            }
            Spacer(Modifier.height(8.dp))
        }
        VeInput(storeName, { storeName = it }, label = "Tienda (opcional)", hint = "Tienda")
        Spacer(Modifier.height(10.dp))
        VeInput(barcode, { barcode = it }, label = "Código de barras", hint = "Opcional — o escanéalo")
        Spacer(Modifier.height(12.dp))
        VeEyebrow("Peso / tamaño")
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            VeChip("Sin peso", selected = sizeMode == 0, onClick = { sizeMode = 0 })
            VeChip("Peso (g · kg)", selected = sizeMode == 1, onClick = { sizeMode = 1; sizeUnit = "g" })
            VeChip("Volumen (ml · L)", selected = sizeMode == 2, onClick = { sizeMode = 2; sizeUnit = "ml" })
        }
        if (sizeMode > 0) {
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(Modifier.weight(1f)) {
                    VeInput(sizeVal, { sizeVal = it }, hint = if (sizeMode == 1) "600 (g)" else "500 (ml)",
                        label = "Contenido", keyboardDecimal = true)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    if (sizeMode == 1) {
                        VeChip("g", selected = sizeUnit == "g", onClick = { sizeUnit = "g" })
                        VeChip("kg", selected = sizeUnit == "kg", onClick = { sizeUnit = "kg" })
                    } else {
                        VeChip("ml", selected = sizeUnit == "ml", onClick = { sizeUnit = "ml" })
                        VeChip("l", selected = sizeUnit == "l", onClick = { sizeUnit = "l" })
                    }
                }
            }
            if (perKg != null) {
                Spacer(Modifier.height(6.dp))
                Text("«$perKg» — por unidad de compra", color = ve.mutedFg, style = VeText.caption())
            }
        }
        Spacer(Modifier.height(16.dp))
        // Pie: botones uniformes mitad y mitad (fix v60)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            VeBtn("Quitar", kind = VeBtnKind.DANGER,
                modifier = Modifier.weight(1f),
                icon = { VeIcon("trash2", size = 15.dp, tint = ve.destructive) },
                onClick = { onDone(ItemEditorResult(null, true)) })
            VeBtn("Guardar cambios", modifier = Modifier.weight(1f),
                icon = { VeIcon("check", size = 15.dp, tint = ve.onPrimary) },
                onClick = {
                    if (name.trim().isEmpty() || parsedPrice <= 0) {
                        toast(context, "Escribe nombre y precio válidos (> 0)")
                        return@VeBtn
                    }
                    hapticTick(context)
                    onDone(ItemEditorResult(CartItem(
                        id = item.id, productId = item.productId,
                        name = name.trim(), quantity = qty.coerceIn(1, 999),
                        price = parsedPrice, currency = currency.code,
                        barcode = barcode.trim().takeIf { it.isNotEmpty() },
                        checked = item.checked, checkedBy = item.checkedBy,
                        store = storeName.trim().takeIf { it.isNotEmpty() },
                        size = if (sizeMode > 0 && parsedSize > 0) parsedSize else null,
                        sizeUnit = if (sizeMode > 0 && parsedSize > 0) sizeUnit else null,
                    ), false))
                })
        }
    }
}

// ─── CheckoutModal (checkout_modal.dart) ───────────────────────────────────

@Composable
fun CheckoutModal(nav: NavHostController, onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val cart = state.data.cart

    var multiStore by remember { mutableStateOf(cart.any { it.store != null }) }
    var paidAmount by remember { mutableStateOf("") }
    var paidCurrency by remember {
        mutableStateOf(Currency.from(cart.firstOrNull()?.currency ?: state.data.settings.calcCurrency))
    }
    var notes by remember { mutableStateOf("") }
    var ticketPath by remember { mutableStateOf<String?>(null) }
    var people by remember { mutableStateOf(2) }
    var tipPct by remember { mutableStateOf(0) }
    var tipIncluded by remember { mutableStateOf(true) }
    var links by remember { mutableStateOf(mapOf<String, Boolean>()) } // productId → vincular
    var showChange by remember { mutableStateOf(false) }
    var showSplit by remember { mutableStateOf(false) }
    var extraPays by remember { mutableStateOf(listOf<Pair<Currency, String>>()) }

    val ctx = remember(state) { store.contextOf(RateModule.FINANCE) }
    val totals = remember(cart) { cartTotals(cart) { c -> ctx.unitsPerUSD(c) ?: 0.0 } }
    val totalUSD = totals.totalUSD
    val totalInCalc = if (state.data.settings.calcCurrency == "USD") totalUSD
        else totalUSD * (ctx.unitsPerUSD(Currency.from(state.data.settings.calcCurrency)) ?: 0.0)
    val vesRate = ctx.unitsPerUSD(Currency.VES) ?: 0.0
    val calcCur = Currency.from(state.data.settings.calcCurrency)

    // Productos similares («YA EN TU LIBRO»)
    val matches = remember(cart) {
        cart.mapNotNull { item ->
            val p = store.data.products.firstOrNull { prod ->
                prod.id == item.productId
            } ?: store.findSimilarProduct(item.name, item.barcode, item.store)
            if (p != null) item.id to p else null
        }.toMap()
    }

    // Cámara para la foto del ticket
    var cameraFile by remember { mutableStateOf<File?>(null) }
    val cameraLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.TakePicture()) { ok ->
        val f = cameraFile
        if (ok && f != null && f.exists()) {
            try {
                val opts = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
                android.graphics.BitmapFactory.decodeFile(f.absolutePath, opts)
                var scale = 1
                var w = opts.outWidth; var h = opts.outHeight
                while (w / 2 >= 1024 || h / 2 >= 1024) { scale *= 2; w /= 2; h /= 2 }
                val bmp = android.graphics.BitmapFactory.decodeFile(f.absolutePath,
                    android.graphics.BitmapFactory.Options().apply { inSampleSize = scale })
                val out = File(f.parentFile, "t-${System.currentTimeMillis()}.jpg")
                out.outputStream().use { bmp.compress(android.graphics.Bitmap.CompressFormat.JPEG, 72, it) }
                bmp.recycle()
                f.delete()
                val rel = TicketFiles.saveTicket(context,
                    out.readBytes())
                out.delete()
                if (rel != null) ticketPath = rel else toast(context, "La foto pesa más de 12 MB")
            } catch (_: Exception) { toast(context, "No se pudo tomar la foto") }
        }
    }
    val pickImage = rememberLauncherForActivityResult(
        ActivityResultContracts.GetContent()) { uri ->
        if (uri != null) {
            try {
                val bytes = context.contentResolver.openInputStream(uri)?.readBytes() ?: return@rememberLauncherForActivityResult
                val opts = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
                android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
                var scale = 1
                var w = opts.outWidth; var h = opts.outHeight
                while (w / 2 >= 1024 || h / 2 >= 1024) { scale *= 2; w /= 2; h /= 2 }
                val bmp = android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size,
                    android.graphics.BitmapFactory.Options().apply { inSampleSize = scale })
                val out = File(context.cacheDir, "ticket-tmp.jpg")
                out.outputStream().use { bmp.compress(android.graphics.Bitmap.CompressFormat.JPEG, 72, it) }
                bmp.recycle()
                val rel = TicketFiles.saveTicket(context, out.readBytes())
                out.delete()
                if (rel != null) ticketPath = rel else toast(context, "La foto pesa más de 12 MB")
            } catch (_: Exception) { toast(context, "No se pudo tomar la foto") }
        }
    }

    fun takePhoto() {
        val f = File(context.cacheDir, "ticket-camera.jpg")
        cameraFile = f
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", f)
        cameraLauncher.launch(uri)
    }

    fun save() {
        val byStore = cart.groupBy { it.store ?: "" }
        val items = cart.map { item ->
            val usd = ctx.toUSD(item.price * item.quantity, Currency.from(item.currency))
            PurchaseItem(
                name = item.name, quantity = item.quantity,
                priceUSD = if (item.currency == "USD") item.price else usd / item.quantity,
                originalPrice = item.price, currency = item.currency,
                productId = item.productId,
                store = if (multiStore) item.store else null,
                size = item.size, sizeUnit = item.sizeUnit,
            )
        }
        val paidNum = parseLocaleNum(paidAmount)
        val paidUSD = if (paidNum != null && paidNum > 0)
            ctx.toUSD(paidNum, paidCurrency) else null
        val purchase = Purchase(
            id = "", date = LocalDateTime.now(),
            store = if (multiStore) null else (cart.firstOrNull()?.store?.takeIf { it.isNotBlank() }),
            items = items, totalUSD = totalUSD, totalBS = totalUSD * vesRate,
            rate = vesRate, rateSourceId = ctx.sel(Currency.VES),
            paidTotal = paidNum, paidCurrency = if (paidNum != null && paidNum > 0) paidCurrency.code else null,
            paidTotalUSD = paidUSD, ticketPhoto = ticketPath,
            notes = notes.trim().takeIf { it.isNotEmpty() },
        )
        store.addPurchase(purchase)
        // Libro: vincular o crear
        for (item in cart) {
            val match = matches[item.id]
            if (match != null) {
                val link = links[item.id] ?: false
                if (link) {
                    val usd = ctx.toUSD(item.price, Currency.from(item.currency))
                    store.recordPurchaseItemOnProduct(match.id,
                        PurchaseItem(item.name, item.quantity, usd, item.price, item.currency),
                        item.store)
                }
            } else if (item.productId != null) {
                val usd = ctx.toUSD(item.price, Currency.from(item.currency))
                store.recordPurchaseItemOnProduct(item.productId!!,
                    PurchaseItem(item.name, item.quantity, usd, item.price, item.currency), item.store)
            }
        }
        store.clearCart()
        hapticTick(context)
        toast(context, "Compra guardada en el historial")
        onDismiss()
    }

    VeSheet(onDismiss = onDismiss, title = "Finalizar compra",
        footer = {
            VeBtn("Guardar compra", full = true,
                icon = { VeIcon("wallet", size = 16.dp, tint = ve.onPrimary) },
                onClick = { save() })
        }) {
        Text("${cart.size} ítem" + (if (cart.size == 1) "" else "s") + " · ${totals.units} unidades · ${cart.map { it.currency }.distinct().size} moneda" +
            if (cart.map { it.currency }.distinct().size == 1) "" else "s",
            color = ve.mutedFg, style = VeText.caption())
        Spacer(Modifier.height(8.dp))
        Text(if (totalInCalc > 0) fmtCurrency(totalInCalc, calcCur) else "sin tasa",
            style = VeText.tabularDisplay(FontWeight.W700), color = ve.fg)
        if (calcCur != Currency.USD && totalUSD > 0) {
            Text("Total USD: ${fmtUSD(totalUSD)}", color = ve.mutedFg, style = VeText.body())
        }
        Spacer(Modifier.height(12.dp))
        // Desglose por tienda
        val byStore = cart.groupBy { it.store ?: "" }
        VeEyebrow("Desglose por tienda")
        Spacer(Modifier.height(6.dp))
        for ((st, items) in byStore) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                VeIcon("store", size = 15.dp, tint = ve.mutedFg)
                Spacer(Modifier.width(6.dp))
                Text(st.ifEmpty { "Sin tienda" }, style = VeText.body(FontWeight.W700), color = ve.fg,
                    modifier = Modifier.weight(1f))
            }
            for (i in items) {
                Row(Modifier.fillMaxWidth().padding(start = 12.dp, top = 2.dp, bottom = 2.dp)) {
                    Text("${i.quantity} × ${i.name}", color = ve.mutedFg, style = VeText.caption(),
                        modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    val usd = ctx.toUSD(i.price * i.quantity, Currency.from(i.currency))
                    Text(if (usd > 0) fmtUSD(usd) else "sin tasa",
                        color = ve.fg, style = VeText.tabularBody(FontWeight.W600))
                }
            }
            val sub = items.sumOf { ctx.toUSD(it.price * it.quantity, Currency.from(it.currency)) }
            Text("Subtotal: ${fmtUSD(sub)}", color = ve.mutedFg, style = VeText.caption())
            Spacer(Modifier.height(6.dp))
        }
        // YA EN TU LIBRO
        if (matches.isNotEmpty()) {
            VeEyebrow("Ya en tu libro")
            Spacer(Modifier.height(6.dp))
            for ((itemId, p) in matches) {
                val item = cart.firstOrNull { it.id == itemId } ?: continue
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("«${item.name}» ya existe en ${p.records.lastOrNull()?.store ?: "tu catálogo"}",
                        color = ve.mutedFg, style = VeText.caption(), modifier = Modifier.weight(1f))
                    VeChip("Vincular", selected = links[itemId] ?: false,
                        onClick = { links = links + (itemId to !(links[itemId] ?: false)) })
                    Spacer(Modifier.width(6.dp))
                    VeChip("Crear nuevo", selected = !(links[itemId] ?: false),
                        onClick = { links = links - itemId })
                }
            }
            Spacer(Modifier.height(10.dp))
        }
        // Varias tiendas
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("Varias tiendas", style = VeText.body(FontWeight.W700), color = ve.fg)
                Text(if (multiStore) "Cada ítem se asigna a su tienda." else "Una sola tienda para toda la compra.",
                    color = ve.mutedFg, style = VeText.caption())
            }
            VeToggle(multiStore, { multiStore = it })
        }
        Spacer(Modifier.height(12.dp))
        // MONTO PAGADO
        VeEyebrow("Monto pagado (opcional)")
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Bottom) {
            Box(Modifier.weight(1f)) {
                VeInput(paidAmount, { paidAmount = it }, hint = "Total: ${fmtUSD(totalUSD)}",
                    keyboardDecimal = true)
            }
            Row(Modifier.clip(RoundedCornerShape(10.dp)).clickable {
                val next = Currency.focusOrder(state.data.settings.currencyOrder)
                    .firstOrNull { it != paidCurrency } ?: Currency.USD
                paidCurrency = next
            }.padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
                VeFlag(paidCurrency, size = 20)
                VeIcon("chevronDown", size = 13.dp, tint = ve.mutedFg)
            }
        }
        Spacer(Modifier.height(12.dp))
        // CALCULADORA DE VUELTO
        VeEyebrow("Calculadora de vuelto")
        Spacer(Modifier.height(6.dp))
        val paidNum = parseLocaleNum(paidAmount)
        val result = if (paidNum != null && paidNum > 0 && totalInCalc > 0) {
            val paidUsd = ctx.toUSD(paidNum, paidCurrency)
            val totalBs = totalUSD * vesRate
            computeChange(totalBs, paidUsd, 0.0, vesRate)
        } else null
        if (result != null) {
            if (result.change > 0) {
                Text("Vuelto: ${fmtNum(result.change)} Bs", color = ve.pos,
                    style = VeText.tabularBody(FontWeight.W700))
            } else if (result.missing > 0) {
                Text("Faltan: ${fmtNum(result.missing)} Bs", color = ve.neg,
                    style = VeText.tabularBody(FontWeight.W700))
            }
        }
        // DIVIDIR LA CUENTA
        Spacer(Modifier.height(12.dp))
        VeEyebrow("Dividir la cuenta")
        Spacer(Modifier.height(6.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("PERSONAS", color = ve.mutedFg, style = VeText.caption(FontWeight.W700),
                modifier = Modifier.weight(1f))
            VeStepper(people, { people = it.coerceIn(1, 50) }, min = 1, max = 50)
        }
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            for (t in listOf(0, 5, 10, 15, 20)) {
                VeChip("$t %", selected = tipPct == t, onClick = { tipPct = t })
            }
        }
        Spacer(Modifier.height(6.dp))
        val shareBase = if (tipIncluded) totalInCalc else totalInCalc * (1 + tipPct / 100.0)
        val each = if (people > 0) shareBase / people else 0.0
        Text("Cada quien: ${fmtCurrency(each, calcCur)}" +
            (if (calcCur != Currency.USD) " · ≈ ${fmtUSD(each)} c/u" else ""),
            color = ve.fg, style = VeText.tabularBody(FontWeight.W700))
        Spacer(Modifier.height(6.dp))
        VeBtn("Copiar reparto", kind = VeBtnKind.SECONDARY, onClick = {
            val cm = context.getSystemService(android.content.Context.CLIPBOARD_SERVICE)
                as android.content.ClipboardManager
            cm.setPrimaryClip(android.content.ClipData.newPlainText("Reparto",
                "Reparto ValoraVE · ${fmtDate(LocalDateTime.now())}\n" +
                    "Total: ${fmtCurrency(totalInCalc, calcCur)} (${fmtUSD(totalUSD)})\n" +
                    "Propina: $tipPct % — ${if (tipIncluded) "ya incluida en el total" else "se añade al total"}\n" +
                    "$people personas → ${fmtCurrency(each, calcCur)} c/u"))
            toast(context, "Reparto copiado")
        })
        Spacer(Modifier.height(12.dp))
        // Nota
        VeInput(notes, { notes = it }, label = "Nota o descripción (opcional)", hint = "Nota")
        Spacer(Modifier.height(12.dp))
        // Foto del ticket
        if (ticketPath == null) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Tomar foto", kind = VeBtnKind.SECONDARY,
                    modifier = Modifier.weight(1f),
                    icon = { VeIcon("camera", size = 16.dp, tint = ve.fg) },
                    onClick = { takePhoto() })
                VeBtn("Galería", kind = VeBtnKind.SECONDARY,
                    modifier = Modifier.weight(1f),
                    icon = { VeIcon("imageOff", size = 16.dp, tint = ve.fg) },
                    onClick = { pickImage.launch("image/*") })
            }
        } else {
            Row(verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                    .background(ve.posBg).padding(horizontal = 12.dp, vertical = 10.dp)) {
                VeIcon("check", size = 15.dp, tint = ve.pos)
                Spacer(Modifier.width(8.dp))
                Text("Ticket adjunto (~200 KB)", color = ve.pos,
                    style = VeText.body(FontWeight.W700), modifier = Modifier.weight(1f))
                Text("Quitar", color = ve.destructive, style = VeText.caption(FontWeight.W700),
                    modifier = Modifier.clickable { ticketPath = null })
            }
        }
    }
}

// ─── CacheaSheet (cachea_sheet.dart) ────────────────────────────────────────

@Composable
fun CacheaSheet(totalUSD: Double, calcCurrency: Currency, ctx: RateContext, onDismiss: () -> Unit) {
    val ve = veTheme()
    var initialPct by remember { mutableStateOf(60) }
    var quotas by remember { mutableStateOf(3) }
    val totalInCalc = if (calcCurrency == Currency.USD) totalUSD
        else totalUSD * (ctx.unitsPerUSD(calcCurrency) ?: 0.0)
    val quote = cacheaQuote(totalInCalc, initialPct, quotas)

    VeSheet(onDismiss = onDismiss, title = "Cálculo Cashea") {
        Text("Simula una compra con inicial y cuotas quincenales sin intereses. Solo cálculo: no se procesa ningún pago.",
            color = ve.mutedFg, style = VeText.caption())
        Spacer(Modifier.height(12.dp))
        if (quote == null) {
            VeEmpty(title = "Agrega productos a la lista para simular una compra.")
        } else {
            VeEyebrow("Total de la compra")
            Text(fmtCurrency(quote.total, calcCurrency), style = VeText.tabularDisplay(FontWeight.W700),
                color = ve.fg)
            Spacer(Modifier.height(12.dp))
            VeEyebrow("Pago inicial")
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (t in listOf(60, 50, 40, 30, 25, 20)) {
                    VeChip("$t %", selected = initialPct == t, onClick = { initialPct = t })
                }
            }
            Spacer(Modifier.height(10.dp))
            VeEyebrow("Cuotas (quincenales)")
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (q in listOf(3, 6, 9, 12)) {
                    VeChip("$q cuotas", selected = quotas == q, onClick = { quotas = q })
                }
            }
            Spacer(Modifier.height(10.dp))
            Text("Inicial: $initialPct % · Cuotas: $quotas (quincenales, sin interés)",
                color = ve.mutedFg, style = VeText.body())
            Spacer(Modifier.height(10.dp))
            for (pay in quote.schedule) {
                Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
                    Text(pay.label, color = ve.fg, style = VeText.body(),
                        modifier = Modifier.weight(1f))
                    Text(fmtCurrency(pay.amount, calcCurrency), color = ve.fg,
                        style = VeText.tabularBody(FontWeight.W600))
                }
            }
            Spacer(Modifier.height(10.dp))
            Text("Total a pagar: ${fmtCurrency(quote.total, calcCurrency)} · ${quote.payments} pagos · 0 % interés",
                color = ve.fg, style = VeText.body(FontWeight.W700))
            Spacer(Modifier.height(8.dp))
            Text("Cashea es una marca de terceros. Simulación informativa; no garantiza aprobación.",
                color = ve.faint, style = VeText.caption())
        }
    }
}

// ─── Tope de gasto (budget) ─────────────────────────────────────────────────

@Composable
fun BudgetCard(store: AppStore, ctx: RateContext, totalUsd: Double, onOpen: () -> Unit) {
    val ve = veTheme()
    val state by store.state.collectAsStateWithLifecycle()
    val b = state.data.budget
    if (b.amount <= 0) {
        VeCard(modifier = Modifier.fillMaxWidth()) {
            Row(verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth().clickable { onOpen() }) {
                VeIcon("target", size = 18.dp, tint = ve.warn)
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    VeEyebrow("Tope de gasto del mes")
                    Text("¿Cuánto puedes gastar este mes?", color = ve.fg, style = VeText.body())
                }
                VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
            }
        }
    } else {
        val cur = Currency.from(b.currency)
        val u = ctx.unitsPerUSD(cur) ?: 0.0
        val budgetUsd = if (u > 0) b.amount / u else 0.0
        val pct = if (budgetUsd > 0) totalUsd / budgetUsd else 0.0
        val over = totalUsd > budgetUsd
        val diffB = (budgetUsd - totalUsd) * u
        val alertPct = state.data.settings.topeAlertPct
        VeCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                VeEyebrow("Tope de gasto del mes", modifier = Modifier.weight(1f))
                Text("Quitar", color = ve.destructive, style = VeText.caption(FontWeight.W700),
                    modifier = Modifier.clickable { store.setBudget(0.0, b.currency) })
            }
            Spacer(Modifier.height(8.dp))
            LinearProgressIndicator(
                progress = { pct.toFloat().coerceIn(0f, 1f) },
                modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)),
                color = when {
                    over -> ve.neg
                    pct * 100 >= alertPct -> ve.warn
                    else -> ve.pos
                },
                trackColor = ve.muted)
            Spacer(Modifier.height(6.dp))
            Text(if (!over) "Te quedan ${fmtCurrency(kotlin.math.abs(diffB), cur)} de ${fmtCurrency(b.amount, cur)}"
            else "Excedido ${fmtCurrency(kotlin.math.abs(diffB), cur)} de ${fmtCurrency(b.amount, cur)}",
                color = if (over) ve.neg else ve.fg, style = VeText.body(FontWeight.W600))
            Text("${fmtPct(pct * 100)} · Avisar al $alertPct %",
                color = ve.mutedFg, style = VeText.caption())
            val checkedCount = state.data.cart.count { it.checked }
            if (checkedCount > 0) {
                Text("Marcados: $checkedCount ítems", color = ve.pos, style = VeText.caption())
            }
            if (!over && pct * 100 >= alertPct) {
                Spacer(Modifier.height(4.dp))
                Text("Vas al ${fmtPct(pct * 100)} de tu tope — te acercas al límite.",
                    color = ve.warn, style = VeText.caption())
            }
        }
    }
}

@Composable
fun BudgetSheet(onDismiss: () -> Unit) {
    val ve = veTheme()
    val bctx = androidx.compose.ui.platform.LocalContext.current
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    var amount by remember {
        mutableStateOf(if (state.data.budget.amount > 0) fmtNum(state.data.budget.amount, 2) else "")
    }
    var currency by remember { mutableStateOf(Currency.from(state.data.budget.currency)) }

    val chips = when (currency) {
        Currency.VES -> listOf(500, 1000, 2000, 5000)
        Currency.COP -> listOf(50000, 100000, 200000, 500000)
        Currency.MXN -> listOf(300, 500, 1000, 2000)
        Currency.BRL -> listOf(100, 250, 500, 1000)
        else -> listOf(30, 60, 100, 200)
    }
    val alertPct = state.data.settings.topeAlertPct

    VeSheet(onDismiss = onDismiss, title = "Tope de gasto del mes",
        footer = {
            VeBtn("Fijar tope", full = true, onClick = {
                val v = parseLocaleNum(amount) ?: 0.0
                if (v <= 0) {
                    toast(bctx, "Ingresa un monto mayor que 0")
                    return@VeBtn
                }
                store.setBudget(v, currency.code)
                onDismiss()
            })
        }) {
        VeInput(amount, { amount = it }, label = "Monto del tope", hint = "Cuánto puedes gastar",
            keyboardDecimal = true)
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            VeFlag(currency, size = 20)
            VeIcon("chevronDown", size = 13.dp, tint = ve.mutedFg)
            Spacer(Modifier.weight(1f))
            for (c in Currency.focusOrder(state.data.settings.currencyOrder).filter { it != Currency.USD }) {
                VeChip(c.code, selected = currency == c, onClick = { currency = c })
            }
        }
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            for (v in chips) {
                VeChip(fmtNum(v.toDouble(), 0), onClick = { amount = v.toString() })
            }
        }
        Spacer(Modifier.height(12.dp))
        VeEyebrow("Avisar al")
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            for (p in listOf(80, 85, 90, 95)) {
                VeChip("$p %", selected = alertPct == p, onClick = { store.setTopeAlertPct(p) })
            }
        }
    }
}

// ─── ConfirmSheet / MisProductos / Código a mano ────────────────────────────

@Composable
fun ConfirmSheet(title: String, body: String, confirm: String, cancel: String,
                 onDismiss: () -> Unit, onConfirm: () -> Unit) {
    val ve = veTheme()
    VeSheet(onDismiss = onDismiss, title = title,
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn(cancel, kind = VeBtnKind.GHOST,
                    modifier = Modifier.weight(1f), onClick = onDismiss)
                VeBtn(confirm, modifier = Modifier.weight(1f), onClick = onConfirm)
            }
        }) {
        Text(body, color = ve.mutedFg, style = VeText.body())
    }
}

@Composable
fun MisProductosSheet(onDismiss: () -> Unit, onPick: (Product) -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    var q by remember { mutableStateOf("") }
    val filtered = if (q.isBlank()) state.data.products
        else state.data.products.filter { fold(it.name).contains(fold(q)) }

    VeSheet(onDismiss = onDismiss, title = "Mis productos") {
        if (state.data.products.isEmpty()) {
            VeEmpty(title = "Sin coincidencias", sub = "Prueba otra palabra.")
        } else {
            VeInput(q, { q = it }, hint = "Filtrar…")
            Spacer(Modifier.height(10.dp))
            LazyColumn(Modifier.height(420.dp)) {
                items(filtered) { p ->
                    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                        .clickable { onPick(p) }
                        .padding(horizontal = 8.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(p.name, style = VeText.body(FontWeight.W600), color = ve.fg)
                            Text(p.category.label, color = ve.faint,
                                style = VeText.caption())
                        }
                        val latest = p.latestRecord
                        if (latest != null && latest.price > 0) {
                            Text(fmtUSD(latest.price), color = ve.fg,
                                style = VeText.tabularBody(FontWeight.W700))
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun CodigoAManoSheet(onDismiss: () -> Unit, onSearch: (String) -> Unit) {
    var code by remember { mutableStateOf("") }
    VeSheet(onDismiss = onDismiss, title = "Código a mano",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    modifier = Modifier.weight(1f), onClick = onDismiss)
                VeBtn("Buscar", modifier = Modifier.weight(1f), enabled = code.isNotEmpty(),
                    onClick = { onSearch(code.trim()) })
            }
        }) {
        VeInput(code, { code = it }, hint = "Código de barras")
    }
}
