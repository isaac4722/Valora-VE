package ve.valorave.app.ui.lista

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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import ve.valorave.app.core.cartTotals
import ve.valorave.app.core.findSimilarStore
import ve.valorave.app.core.fmtCurrency
import ve.valorave.app.core.fmtMoney
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtPct
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.core.parseLocaleNum
import ve.valorave.app.core.storeInitials
import ve.valorave.app.core.timeAgo
import ve.valorave.app.ui.kit.hapticTick
import ve.valorave.app.ui.kit.toast
import ve.valorave.app.ui.theme.veTheme
import kotlinx.coroutines.delay
import androidx.compose.ui.platform.LocalContext
import ve.valorave.app.core.CartItem
import ve.valorave.app.core.Country
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.ui.products.NewProductSheet
import ve.valorave.app.core.Presentation
import ve.valorave.app.core.ProductCategory
import ve.valorave.app.core.RateModule
import ve.valorave.app.ui.rates.RateSheet
import ve.valorave.app.core.RateSource
import ve.valorave.app.ui.nav.ScanRequest
import ve.valorave.app.core.SnapshotPoint
import ve.valorave.app.core.SourceCategory
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeCard
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeFlag
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.kit.VeStepper
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.VeTitle
import ve.valorave.app.ui.kit.statusBarHeight
import ve.valorave.app.ui.kit.bottomInset
import androidx.lifecycle.compose.collectAsStateWithLifecycle

/** Resultado del escáner (puente entre pantallas). */
object ScanResult {
    var code = mutableStateOf<String?>(null)
    var manual = mutableStateOf(false)
}

@Composable
fun ListaScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current

    var name by remember { mutableStateOf("") }
    var price by remember { mutableStateOf("") }
    var qty by remember { mutableStateOf("1") }
    var storeName by remember { mutableStateOf("") }
    var calcCurrency by remember(state.data.settings.calcCurrency) {
        mutableStateOf(Currency.from(state.data.settings.calcCurrency))
    }
    var showRateSheet by remember { mutableStateOf(false) }
    var showBudget by remember { mutableStateOf(false) }
    var showCheckout by remember { mutableStateOf(false) }
    var showCashea by remember { mutableStateOf(false) }
    var showVaciar by remember { mutableStateOf(false) }
    var showMisProductos by remember { mutableStateOf(false) }
    var showCodigo by remember { mutableStateOf(false) }
    var editItem by remember { mutableStateOf<String?>(null) }
    var newProductSheet by remember { mutableStateOf<String?>(null) }
    var notFound by remember { mutableStateOf<String?>(null) }

    val ctx = remember(state) { store.contextOf(RateModule.CALCULATOR) }
    val cart = state.data.cart
    val totals = remember(cart, state.data.board) {
        cartTotals(cart) { c -> ctx.unitsPerUSD(c) ?: 0.0 }
    }
    val totalInCalc = if (calcCurrency == Currency.USD) totals.totalUSD
        else (ctx.unitsPerUSD(calcCurrency) ?: 0.0) * totals.totalUSD

    fun addItem() {
        val p = parseLocaleNum(price) ?: 0.0
        val n = name.trim()
        if (n.isEmpty() || p <= 0) {
            toast(context, "Escribe nombre y precio válidos (> 0)")
            return
        }
        store.addToCart(CartItem(
            id = "", name = n, quantity = (parseLocaleNum(qty) ?: 1.0).toInt().coerceIn(1, 999),
            price = p, currency = calcCurrency.code.takeIf { it != Currency.USD.code } ?: "USD",
            store = storeName.trim().takeIf { it.isNotEmpty() }))
        hapticTick(context)
        toast(context, "$n · ${fmtCurrency(p, calcCurrency)} agregado")
        name = ""; price = ""; qty = "1"
    }


    val countryCode = state.data.settings.country

    Column(Modifier.fillMaxWidth()) {
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Spacer(Modifier.height(statusBarHeight()))
            VeTitle("Lista de compras")

            // ── Héroe de cálculo ──
            VeCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        VeEyebrow("Cálculo de la lista")
                        Spacer(Modifier.height(4.dp))
                        Row(verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.clickable { showRateSheet = true }) {
                            val srcId = store.sourceFor(calcCurrency, RateModule.CALCULATOR)
                            val src = RateSource.of(srcId)
                            Text(src?.shortLabel ?: srcId,
                                color = RateSheet.toneOf(src?.category),
                                style = VeText.body(FontWeight.W800))
                            VeIcon("chevronDown", size = 14.dp, tint = ve.mutedFg)
                            Spacer(Modifier.width(6.dp))
                            val entry = state.data.board.sources[srcId]
                            Text(when {
                                src?.category == SourceCategory.MANUAL -> "tu tasa manual"
                                entry == null -> if (state.data.board.isEmpty) "sin tasa" else "sin fecha aún"
                                else -> timeAgo(entry.updatedAt)
                            }, color = ve.faint, style = VeText.caption())
                        }
                    }
                    Row(
                        Modifier.clip(RoundedCornerShape(8.dp)).clickable {
                            val next = Currency.focusOrder(state.data.settings.currencyOrder)
                                .firstOrNull { it != Currency.USD } ?: Currency.VES
                            calcCurrency = next
                            store.setCalcCurrency(next.code)
                        }.padding(6.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        VeFlag(calcCurrency, size = 20)
                        VeIcon("chevronDown", size = 13.dp, tint = ve.mutedFg)
                    }
                }
                Spacer(Modifier.height(10.dp))
                Box(Modifier.fillMaxWidth().height(1.dp).background(ve.border.copy(alpha = 0.65f)))
                Spacer(Modifier.height(10.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    VeEyebrow("Total de la compra", modifier = Modifier.weight(1f))
                    Stamp("si ${cart.size == 1} ${cart.size} ítem${if (cart.size == 1) "" else "s"}")
                }
                Spacer(Modifier.height(4.dp))
                Text(if (totalInCalc > 0) fmtNum(totalInCalc) else "sin tasa",
                    style = VeText.tabularDisplay(FontWeight.W600), color = ve.fg)
                if (calcCurrency != Currency.USD && totals.totalUSD > 0) {
                    Text("≈ ${fmtUSD(totals.totalUSD)}", color = ve.mutedFg, style = VeText.body())
                }
            }

            // ── Zona de captura ──
            VeCard {
                VeEyebrow("Agregar producto")
                Spacer(Modifier.height(10.dp))
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(Modifier.weight(1f)) {
                        VeInput(name, { name = it }, label = "Qué", hint = "Producto")
                    }
                    Box(Modifier.size(40.dp).clip(RoundedCornerShape(10.dp))
                        .background(ve.muted)
                        .clickable {
                            ScanRequest.pending.value = false
                            nav.navigate("scanner/0")
                        },
                        contentAlignment = Alignment.Center) {
                        VeIcon("scanLine", size = 18.dp, tint = ve.fg)
                    }
                }
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Bottom) {
                    Box(Modifier.width(86.dp)) {
                        VeInput(qty, { qty = it }, label = "Cuánto", hint = "Cant.", keyboardDecimal = true)
                    }
                    Box(Modifier.weight(1f)) {
                        VeInput(price, { price = it }, label = "", hint = "Precio", keyboardDecimal = true)
                    }
                    Row(
                        Modifier.clip(RoundedCornerShape(10.dp)).clickable {
                            val next = Currency.focusOrder(state.data.settings.currencyOrder)
                                .firstOrNull { it != calcCurrency } ?: Currency.USD
                            calcCurrency = next
                            store.setCalcCurrency(next.code)
                        }.padding(6.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        VeFlag(calcCurrency, size = 20)
                        VeIcon("chevronDown", size = 13.dp, tint = ve.mutedFg)
                    }
                }
                Spacer(Modifier.height(10.dp))
                val suggestion = findSimilarStore(storeName, state.data.stores)
                if (storeName.isNotBlank() && suggestion != null && suggestion != storeName.trim()) {
                    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp))
                        .background(ve.warnBg.copy(alpha = 0.6f))
                        .clickable { storeName = suggestion }
                        .padding(horizontal = 10.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        VeIcon("sparkles", size = 13.dp, tint = ve.warn)
                        Spacer(Modifier.width(6.dp))
                        Text("¿Quizá quisiste «$suggestion»?", color = ve.warn,
                            style = VeText.caption())
                    }
                    Spacer(Modifier.height(8.dp))
                }
                VeInput(storeName, { storeName = it }, label = "Dónde", hint = "Tienda (opcional)")
                Spacer(Modifier.height(12.dp))
                VeBtn("Agregar a la lista", full = true,
                    icon = { VeIcon("plus", size = 15.dp, tint = ve.onPrimary) },
                    onClick = { addItem() })
            }

            // ── Tope de gasto ──
            BudgetCard(store, ctx, totals.totalUSD, onOpen = { showBudget = true })

            // ── Lista de ítems ──
            if (cart.isEmpty()) {
                VeEmpty(
                    icon = { VeIcon("shoppingCart", size = 30.dp, tint = ve.faint) },
                    title = "Lista vacía",
                    sub = "Escribe el producto, escanea su código o elige de tu libro de precios.",
                ) {
                    VeBtn("Elegir de mis productos", onClick = { showMisProductos = true })
                }
            } else {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    VeEyebrow("En la lista", modifier = Modifier.weight(1f))
                    Text("Vaciar", color = ve.destructive, style = VeText.caption(FontWeight.W700),
                        modifier = Modifier.clickable { showVaciar = true })
                }
                for (item in cart) {
                    CartRow(item = item, onEdit = { editItem = item.id },
                        onQty = { q -> store.updateCartItem(item.id,
                            item.copy(quantity = q.coerceIn(1, 999))) },
                        onChecked = { c -> store.updateCartItem(item.id, item.copy(checked = c, checkedBy = if (c) "Yo" else null)) })
                }
                val noRateCurrencies = cart.map { it.currency }.distinct()
                    .filter { (ctx.unitsPerUSD(Currency.from(it)) ?: 0.0) <= 0 && it != "USD" }
                for (c in noRateCurrencies) {
                    val n = cart.count { it.currency == c }
                    Text("Sin tasa viva para $c: ${if (n == 1) "$n ítem no suma" else "$n ítems no suman"} al total.",
                        color = ve.warn, style = VeText.caption())
                }
            }
            Spacer(Modifier.height(24.dp))
        }

        // ── Barra inferior ──
        if (cart.isNotEmpty()) {
            Row(
                Modifier.fillMaxWidth().background(ve.bg)
                    .bottomInset()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (countryCode == "VE") {
                    VeBtn("Cálculo Cashea", kind = VeBtnKind.SECONDARY,
                        modifier = Modifier.weight(1f),
                        icon = { VeIcon("calculator", size = 15.dp, tint = ve.fg) },
                        onClick = { showCashea = true })
                }
                VeBtn("Cerrar compra", modifier = Modifier.weight(1f),
                    icon = { VeIcon("wallet", size = 15.dp, tint = ve.onPrimary) },
                    onClick = { showCheckout = true })
            }
        }
    }

    if (showRateSheet) {
        RateSheet(nav, Currency.USD, calcCurrency,
            RateModule.CALCULATOR) { showRateSheet = false }
    }
    if (showBudget) {
        BudgetSheet(onDismiss = { showBudget = false })
    }
    if (showCheckout) {
        CheckoutModal(nav, onDismiss = { showCheckout = false })
    }
    if (showCashea) {
        CacheaSheet(totals.totalUSD, calcCurrency, ctx, onDismiss = { showCashea = false })
    }
    if (showVaciar) {
        ConfirmSheet(title = "¿Vaciar la lista?",
            body = if (cart.size == 1) "Se quita el único ítem de la lista."
            else "Se quitan los ${cart.size} ítems de la lista.",
            confirm = "Vaciar", cancel = "Conservar",
            onDismiss = { showVaciar = false }) {
            store.clearCart()
            showVaciar = false
        }
    }
    if (showMisProductos) {
        MisProductosSheet(onDismiss = { showMisProductos = false }, onPick = { p ->
            showMisProductos = false
            val latest = p.latestRecord
            if (latest == null || latest.price <= 0) {
                toast(context, "Regístrale el precio primero")
            } else {
                store.addToCart(CartItem(id = "", productId = p.id, name = p.name,
                    quantity = 1, price = latest.price, currency = "USD",
                    barcode = p.barcode,
                    size = if (p.size > 1) p.size else null,
                    sizeUnit = p.sizeUnit))
                toast(context, "${p.name} agregado")
            }
        })
    }
    if (showCodigo) {
        CodigoAManoSheet(onDismiss = { showCodigo = false }, onSearch = { code ->
            showCodigo = false
            ScanResult.code.value = code
        })
    }
    if (editItem != null) {
        val item = cart.firstOrNull { it.id == editItem }
        if (item != null) {
            ItemEditor(item = item, onDone = { result ->
                if (result.remove) store.removeFromCart(item.id)
                else if (result.item != null) store.updateCartItem(item.id, result.item!!)
                editItem = null
            })
        } else editItem = null
    }
    if (newProductSheet != null) {
        NewProductSheet(barcode = newProductSheet,
            onDismiss = { newProductSheet = null })
    }

    // Atajo «Escanear» (shortcut / deep link) → abre el escáner una sola vez.
    LaunchedEffect(ScanRequest.pending.value) {
        if (ScanRequest.pending.value) {
            ScanRequest.pending.value = false
            nav.navigate("scanner/0")
        }
    }

    // Código escaneado (o «a mano») → producto, carrito o alta
    val scanned = ScanResult.code.value
    LaunchedEffect(scanned) {
        val code = scanned ?: return@LaunchedEffect
        ScanResult.code.value = null
        if (code == "__manual__") {
            showCodigo = true
        } else {
            val inCart = state.data.cart.firstOrNull { it.barcode == code }
            if (inCart != null) {
                store.updateCartItem(inCart.id, inCart.copy(quantity = inCart.quantity + 1))
                toast(context, "${inCart.name} ya está en tu lista — sumé 1")
            } else {
                val prod = state.data.products.firstOrNull { it.barcode == code }
                val latest = prod?.latestRecord
                if (prod != null && latest != null && latest.price > 0) {
                    store.addToCart(CartItem(id = "", productId = prod.id, name = prod.name,
                        quantity = 1, price = latest.price, currency = "USD",
                        barcode = prod.barcode,
                        size = if (prod.size > 1) prod.size else null,
                        sizeUnit = prod.sizeUnit))
                    toast(context, "${prod.name} · ${fmtUSD(latest.price)} agregado")
                } else {
                    notFound = code
                }
            }
        }
    }
    notFound?.let { code ->
        VeSheet(onDismiss = { notFound = null }, title = "Código no registrado",
            footer = {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    VeBtn("Repetir escaneo", kind = VeBtnKind.SECONDARY,
                        modifier = Modifier.weight(1f), onClick = {
                            notFound = null
                            nav.navigate("scanner/0")
                        })
                    VeBtn("Agregar manualmente", modifier = Modifier.weight(1f), onClick = {
                        notFound = null
                        newProductSheet = code
                    })
                }
            }) {
            Text("El código $code no está en tu libro ni en la lista.",
                color = ve.mutedFg, style = VeText.body())
        }
    }
}

@Composable
private fun Stamp(text: String) {
    val ve = veTheme()
    Box(Modifier.clip(RoundedCornerShape(7.dp)).background(ve.muted)
        .padding(horizontal = 7.dp, vertical = 3.dp)) {
        Text(text.uppercase(), color = ve.mutedFg,
            style = VeText.caption(FontWeight.W700), fontSize = 10.sp)
    }
}

// ─── Fila del carrito ──────────────────────────────────────────────────────

@Composable
private fun CartRow(item: CartItem, onEdit: () -> Unit,
                    onQty: (Int) -> Unit, onChecked: (Boolean) -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val ctx = remember(state) { graph.store.contextOf(RateModule.CALCULATOR) }
    val c = Currency.from(item.currency)
    val line = item.price * item.quantity
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
            .background(ve.card)
            .clickable { onEdit() }
            .padding(horizontal = 10.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(22.dp).clip(RoundedCornerShape(6.dp))
            .background(if (item.checked) ve.pos else ve.muted)
            .clickable { onChecked(!item.checked) },
            contentAlignment = Alignment.Center) {
            if (item.checked) VeIcon("check", size = 14.dp, tint = ve.onPrimary)
        }
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(item.name, color = if (item.checked) ve.faint else ve.fg,
                style = VeText.body(FontWeight.W600),
                textDecoration = if (item.checked) TextDecoration.LineThrough else null,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            val sub = buildString {
                append(fmtMoney(item.price, c))
                append(" c/u")
                item.store?.let { append(" · $it") }
                item.size?.let { s ->
                    append(" · ${fmtNum(s, 0)} ${item.sizeUnit ?: ""}")
                }
                item.checkedBy?.let { append(" · marcó $it") }
            }
            Text(sub, color = ve.faint, style = VeText.caption(), maxLines = 1,
                overflow = TextOverflow.Ellipsis)
        }
        Spacer(Modifier.width(8.dp))
        VeStepper(item.quantity, onQty)
        Spacer(Modifier.width(10.dp))
        Text(fmtMoney(line, c), color = ve.fg,
            style = VeText.tabularBody(FontWeight.W700))
    }
}
