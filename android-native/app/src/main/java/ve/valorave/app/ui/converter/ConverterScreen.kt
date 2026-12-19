package ve.valorave.app.ui.converter

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.layout.aspectRatio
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
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import kotlinx.coroutines.launch
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtRate
import ve.valorave.app.core.parseLocaleNum
import ve.valorave.app.ui.kit.hapticTick
import ve.valorave.app.ui.theme.veTheme
import java.time.LocalDate
import ve.valorave.app.core.ConversionPlan
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.data.HistPoint
import ve.valorave.app.data.HistoryApi
import ve.valorave.app.core.RateModule
import ve.valorave.app.ui.rates.RateSheet
import ve.valorave.app.core.RateSource
import ve.valorave.app.ui.share.ShareCards
import ve.valorave.app.services.Sharing
import ve.valorave.app.core.SourceCategory
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeCard
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeFlag
import ve.valorave.app.ui.theme.VeFonts
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.VeTitle
import ve.valorave.app.core.fmtDate
import ve.valorave.app.core.fmtNumFull
import ve.valorave.app.ui.rates.sourceLabelFor
import ve.valorave.app.ui.kit.toast
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle

// ─── Conversor (port de converter_screen.dart) ──────────────────────────────

private enum class DateMode(val label: String) { HOY("Hoy"), AYER("Ayer"), FECHA("Fecha") }

@Composable
fun ConverterScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    val conv = state.data.converter
    val from = Currency.from(conv.from)
    val to = Currency.from(conv.to)
    val precise = conv.precision >= 6

    // Driver: qué lado edita el usuario (por defecto 'from')
    var driver by remember { mutableStateOf(true) }
    var amountFrom by remember { mutableStateOf("1") }
    var amountTo by remember { mutableStateOf("") }
    var mode by remember { mutableStateOf(DateMode.HOY) }
    var histDate by remember { mutableStateOf<LocalDate?>(null) }
    var histPoint by remember { mutableStateOf<HistPoint?>(null) }
    var loadingHist by remember { mutableStateOf(false) }
    var showCalendar by remember { mutableStateOf(false) }
    var showSource by remember { mutableStateOf(false) }
    var showShare by remember { mutableStateOf(false) }
    var showPagoMovil by remember { mutableStateOf(false) }

    // Puntos del promedio + pares manuales + fijos para histórico
    fun planNow(): Pair<ConversionPlan?, RateSheet.Ctx> {
        val ctx = store.contextOf(RateModule.CONVERTER)
        return ctx.plan(from, to) to RateSheet.Ctx(ctx, ctx.sel(from), ctx.sel(to))
    }

    // Etiqueta del selector + tasa (hoist: la usan el selector y el compartir)
    val (plan, selCtx) = planNow()
    val sel = selCtx
    val isManualPair = sel.ctx.manualPair(from, to) != null
    val srcLabel = sourceLabelFor(from, to, plan, sel.ctx, histPoint, mode == DateMode.HOY, isManualPair)

    // Tasa histórica: para VES usa la fuente seleccionada con serie.
    fun rateFor(date: LocalDate?): Double? {
        if (date == null) return planNow().first?.rate
        histPoint?.let { return it.rate }
        return null
    }

    fun effectiveRate(): Double? {
        val r = if (mode == DateMode.HOY) planNow().first?.rate else rateFor(histDate ?: LocalDate.now())
        return r?.takeIf { it > 0 && it.isFinite() }
    }

    // Cálculo del pasivo según el driver
    val rate = effectiveRate()
    fun recompute() {
        val amt = parseLocaleNum(if (driver) amountFrom else amountTo) ?: 0.0
        if (rate == null) {
            if (driver) amountTo = "" else amountFrom = ""
            return
        }
        if (driver) {
            amountTo = if (amt <= 0) "" else formatResult(amt * rate, precise)
        } else {
            amountFrom = if (amt <= 0) "" else formatResult(amt / rate, precise)
        }
    }
    LaunchedEffect(amountFrom, amountTo, driver, rate, precise) { recompute() }

    // Carga del histórico al cambiar de fecha
    LaunchedEffect(mode, histDate) {
        if (mode == DateMode.HOY) { histPoint = null; return@LaunchedEffect }
        val date = when (mode) {
            DateMode.AYER -> LocalDate.now().minusDays(1)
            else -> histDate ?: LocalDate.now()
        }
        if (mode == DateMode.AYER) histDate = date
        loadingHist = true
        val src = store.sourceFor(if (from == Currency.USD) to else from, RateModule.CONVERTER)
        val sourceId = if (RateSheet.hasSeries(src)) src else when {
            to == Currency.VES -> "ves-bcv"
            to == Currency.COP -> "cop-trm"
            to == Currency.BRL -> "brl-br"
            to == Currency.MXN -> "mxn-banxico"
            to == Currency.EUR -> "eur-usd"
            from == Currency.VES -> "ves-bcv"
            from == Currency.COP -> "cop-trm"
            from == Currency.BRL -> "brl-br"
            from == Currency.MXN -> "mxn-banxico"
            else -> "eur-usd"
        }
        histPoint = try {
            HistoryApi.rateOn(sourceId, date.toString(), HistoryApi.localPointFor(state.snapshots))
        } catch (_: Exception) { null }
        loadingHist = false
    }

    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Spacer(Modifier.height(statusBarHeight()))
        Row(verticalAlignment = Alignment.CenterVertically) {
            VeTitle("Conversor", modifier = Modifier.weight(1f))
            VeChip(if (precise) "Preciso" else "Redondeo", selected = precise,
                onClick = {
                    store.setConverterPrecision(if (precise) 2 else 6)
                })
        }

        // ── FECHA DE LA TASA ──
        VeEyebrow("Fecha de la tasa")
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            DateMode.entries.forEach { m ->
                VeChip(m.label, selected = mode == m, onClick = {
                    if (m == DateMode.FECHA && mode != DateMode.FECHA) showCalendar = true
                    mode = m
                })
            }
        }
        if (mode != DateMode.HOY) {
            Spacer(Modifier.height(2.dp))
            if (loadingHist) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    androidx.compose.material3.CircularProgressIndicator(
                        Modifier.size(14.dp), strokeWidth = 2.dp, color = ve.mutedFg)
                    Text("Buscando tasas…", color = ve.mutedFg, style = VeText.body())
                }
            } else if (histPoint == null) {
                Text("Sin datos ese día. Elige otro en el calendario.",
                    color = ve.warn, style = VeText.body())
                VeBtn("Hoy", kind = VeBtnKind.GHOST, onClick = { mode = DateMode.HOY })
            } else {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    VeIcon("history", size = 15.dp, tint = ve.warn)
                    Text("Tasa del ${histDate?.let { d -> fmtDate(d) } ?: ""}",
                        color = ve.warn, style = VeText.body(FontWeight.W600))
                    VeBtn("Hoy", kind = VeBtnKind.GHOST, onClick = { mode = DateMode.HOY })
                }
            }
        }

        // ── Selector de tasa ──
        Column(
            Modifier.fillMaxWidth()
                .clip(RoundedCornerShape(12.dp))
                .border(1.dp, ve.border, RoundedCornerShape(12.dp))
                .clickable { showSource = true }
                .padding(horizontal = 14.dp, vertical = 12.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Tasa:", color = ve.mutedFg, style = VeText.caption(FontWeight.W700))
                Spacer(Modifier.width(8.dp))
                Text(srcLabel.first, color = srcLabel.second, style = VeText.title(FontWeight.W800),
                    modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                VeIcon("chevronDown", size = 16.dp, tint = ve.mutedFg)
            }
            Spacer(Modifier.height(4.dp))
            Text(srcLabel.third, color = ve.faint, style = VeText.caption())
        }

        // ── Campos gemelos ──
        ConverterField(
            currency = from, active = driver, value = amountFrom, hint = "Monto",
            onSelectCurrency = { c ->
                if (c != to) store.setConverterPair(c.code, to.code)
                driver = true
                amountTo = ""
            },
            onTap = {
                if (!driver) {
                    driver = true
                    amountTo = ""
                }
            },
        )
        // Swap
        Box(Modifier.fillMaxWidth().padding(vertical = 2.dp), contentAlignment = Alignment.Center) {
            Box(Modifier.fillMaxWidth().height(1.dp).align(Alignment.CenterStart).background(ve.border.copy(alpha = 0.65f)))
            Box(Modifier.size(44.dp).clip(RoundedCornerShape(22.dp))
                .border(1.dp, ve.border, RoundedCornerShape(22.dp))
                .background(ve.bg)
                .clickable {
                    hapticTick(context)
                    store.setConverterPair(to.code, from.code)
                    // el valor mostrado se vuelve el nuevo monto
                    if (driver) amountFrom = amountTo else amountTo = amountFrom
                    driver = !driver
                },
                contentAlignment = Alignment.Center) {
                VeIcon("swapVert", size = 20.dp, tint = ve.fg)
            }
        }
        ConverterField(
            currency = to, active = !driver, value = amountTo, hint = "Monto",
            onSelectCurrency = { c ->
                if (c != from) store.setConverterPair(from.code, c.code)
                driver = false
                amountFrom = ""
            },
            onTap = {
                if (driver) {
                    driver = false
                    amountFrom = ""
                }
            },
        )

        // ── Piso de acciones ──
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            val amt = parseLocaleNum(if (driver) amountFrom else amountTo) ?: 0.0
            val result = if (driver) amountTo else amountFrom
            val hasResult = result.isNotEmpty()
            ActionCircle("share2", "Compartir resultado", enabled = hasResult) { showShare = true }
            ActionCircle("copy", "Copiar resultado", enabled = hasResult) {
                val a = parseLocaleNum(amountFrom) ?: 0.0
                val r = parseLocaleNum(amountTo) ?: 0.0
                val fuente = srcLabel.first
                val txt = "${fmtNum(a, 2)} ${from.code} = ${result} ${to.code} · " +
                    "1 ${from.code} = ${fmtRate(rate ?: 0.0)} ${to.code} ($fuente) · ValoraVE"
                val cm = context.getSystemService(android.content.Context.CLIPBOARD_SERVICE)
                        as android.content.ClipboardManager
                cm.setPrimaryClip(android.content.ClipData.newPlainText("ValoraVE", txt))
                toast(context, "Resultado copiado")
            }
            if (to == Currency.VES || from == Currency.VES) {
                Spacer(Modifier.weight(1f))
                VeBtn("Pago Móvil",
                    icon = { VeIcon("smartphone", size = 15.dp, tint = ve.onPrimary) },
                    enabled = hasResult, onClick = { showPagoMovil = true })
            }
        }
        Spacer(Modifier.height(24.dp))
    }

    // ── Teclado propio (piso fijo) ──
    Box(Modifier.fillMaxWidth().background(ve.bg).padding(horizontal = 20.dp)) {
        VeKeypad { key ->
            hapticTick(context)
            val active = if (driver) amountFrom else amountTo
            val next = when (key) {
                "⌫" -> active.dropLast(1)
                "CLEAR" -> ""
                "," -> if (active.contains(',')) active else active + ","
                else -> active + key
            }
            if (driver) amountFrom = next else amountTo = next
        }
    }

    if (showCalendar) {
        CalendarSheet(onDismiss = { showCalendar = false }) { d ->
            histDate = d
            mode = DateMode.FECHA
            showCalendar = false
        }
    }
    if (showSource) {
        RateSheet(nav = nav, from = from, to = to, module = RateModule.CONVERTER,
            onDismiss = { showSource = false })
    }
    if (showShare) {
        ShareFormatSheet(onDismiss = { showShare = false }) { fmt ->
            showShare = false
            val amt = parseLocaleNum(amountFrom) ?: 0.0
            val res = amountTo
            scope.launch {
                try {
                    val card = ShareCards.conversionCard(
                        context, from, to, amt, res, rate ?: 0.0, srcLabel.first, fmt)
                    card?.let {
                        Sharing.shareFile(context, it, "image/png")
                    }
                } catch (_: Exception) {
                    toast(context, "No pude generar la tarjeta")
                }
            }
        }
    }
    if (showPagoMovil) {
        PagoMovilSheet(nav, onDismiss = { showPagoMovil = false },
            montoBs = parseLocaleNum(amountTo)?.takeIf { to == Currency.VES }
                ?: parseLocaleNum(amountFrom)?.let { if (rate != null) it * rate else null })
    }
}

private fun formatResult(v: Double, precise: Boolean): String =
    if (precise) fmtNumFull(v) else fmtNum(v, 2)

@Composable
private fun ConverterField(
    currency: Currency,
    active: Boolean,
    value: String,
    hint: String,
    onSelectCurrency: (Currency) -> Unit,
    onTap: () -> Unit,
) {
    val ve = veTheme()
    var picker by remember { mutableStateOf(false) }
    Row(
        Modifier.fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .then(if (active) Modifier
                .border(1.5.dp, ve.primary, RoundedCornerShape(12.dp))
                .background(ve.accent.copy(alpha = 0.35f))
            else Modifier)
            .clickable { onTap() }
            .padding(horizontal = 12.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.clip(RoundedCornerShape(8.dp))
            .clickable { picker = true }
            .padding(4.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                VeFlag(currency, size = 22)
                VeIcon("chevronDown", size = 13.dp, tint = ve.mutedFg)
            }
        }
        Spacer(Modifier.width(8.dp))
        Text(currency.symbol, style = VeText.title(FontWeight.W700), color = ve.fg)
        Spacer(Modifier.weight(1f))
        Text(value.ifEmpty { hint }, color = if (value.isEmpty()) ve.faint else ve.fg,
            style = VeText.tabularDisplay(if (value.isEmpty()) FontWeight.W400 else FontWeight.W600),
            maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
    if (picker) {
        CurrencyPickerSheet(onDismiss = { picker = false }) { c ->
            picker = false
            onSelectCurrency(c)
        }
    }
}

@Composable
fun CurrencyPickerSheet(onDismiss: () -> Unit, onPick: (Currency) -> Unit) {
    val ve = veTheme()
    VeSheet(onDismiss = onDismiss, title = "Divisa") {
        Currency.focusMain.forEach { c ->
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                    .clickable { onPick(c) }.padding(horizontal = 8.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                VeFlag(c, size = 22)
                Spacer(Modifier.width(12.dp))
                Text(c.label, style = VeText.body(FontWeight.W600), color = ve.fg,
                    modifier = Modifier.weight(1f))
                Text(c.code, color = ve.faint, style = VeText.caption())
            }
        }
    }
}

@Composable
private fun ActionCircle(icon: String, desc: String, enabled: Boolean, onClick: () -> Unit) {
    val ve = veTheme()
    Box(Modifier.size(44.dp).clip(RoundedCornerShape(22.dp))
        .border(1.dp, if (enabled) ve.border else ve.border.copy(alpha = 0.4f), RoundedCornerShape(22.dp))
        .clickable(enabled = enabled) { onClick() },
        contentAlignment = Alignment.Center) {
        VeIcon(icon, size = 18.dp, tint = if (enabled) ve.fg else ve.faint)
    }
}

// ─── Teclado propio (VeKeypad) ──────────────────────────────────────────────

@Composable
fun VeKeypad(onKey: (String) -> Unit) {
    val ve = veTheme()
    val rows = listOf(
        listOf("1", "2", "3"),
        listOf("4", "5", "6"),
        listOf("7", "8", "9"),
        listOf(",", "0", "⌫"),
    )
    Column(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
        for (row in rows) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                for (key in row) {
                    val isBack = key == "⌫"
                    val isComma = key == ","
                    Box(
                        Modifier.weight(1f).height(50.dp)
                            .clip(RoundedCornerShape(16.dp))
                            .background(ve.muted)
                            .combinedClickableLong(
                                onClick = { onKey(key) },
                                onLongClick = {
                                    // pulsación larga de ⌫ limpia el campo activo
                                    if (isBack) onKey("CLEAR")
                                }
                            ),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(key, color = if (isBack || isComma) ve.mutedFg else ve.fg,
                            style = if (key.length == 1 && key[0].isDigit())
                                VeText.title(FontWeight.W700).copy(fontFamily = VeFonts.grotesk)
                            else VeText.title(FontWeight.W500),
                            fontSize = 26.sp)
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
private fun Modifier.combinedClickableLong(onClick: () -> Unit, onLongClick: () -> Unit): Modifier =
    this.combinedClickable(onClick = onClick, onLongClick = onLongClick)

// ─── Hoja del calendario histórico ────────────────────────────────────────

@Composable
fun CalendarSheet(onDismiss: () -> Unit, onPick: (LocalDate) -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    var month by remember { mutableStateOf(LocalDate.now().withDayOfMonth(1)) }

    val days = remember(state.snapshots, month) {
        val map = HashMap<LocalDate, Boolean>() // true = tasa propia ese día
        for (p in state.snapshots.filter { it.sourceId == "ves-bcv" || it.sourceId == "usdt-ves" }) {
            try {
                val d = LocalDate.parse(p.day)
                map[d] = true
            } catch (_: Exception) { }
        }
        map
    }
    val diasSemana = listOf("L", "M", "X", "J", "V", "S", "D")

    VeSheet(onDismiss = onDismiss, title = "Elegir fecha de la tasa",
        footer = {
            Column {
                Text("Rellenos: día con tasa propia. Contorneados: usan la última tasa anterior (findes y feriados).",
                    color = ve.faint, style = VeText.caption())
            }
        }) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            VeIcon("chevronLeft", size = 18.dp, tint = ve.fg,
                modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable { month = month.minusMonths(1) }.padding(6.dp))
            Spacer(Modifier.weight(1f))
            Text("${month.month.name.lowercase().replaceFirstChar { it.uppercase() }} ${month.year}",
                style = VeText.body(FontWeight.W700), color = ve.fg)
            Spacer(Modifier.weight(1f))
            VeIcon("chevronRight", size = 18.dp, tint = ve.fg,
                modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable { month = month.plusMonths(1) }.padding(6.dp))
        }
        Spacer(Modifier.height(10.dp))
        Row(Modifier.fillMaxWidth()) {
            for (d in diasSemana) {
                Text(d, modifier = Modifier.weight(1f), textAlign = TextAlign.Center,
                    color = ve.faint, style = VeText.caption(FontWeight.W700))
            }
        }
        Spacer(Modifier.height(6.dp))
        val first = month.dayOfWeek.value % 7 // lunes=0
        val len = month.lengthOfMonth()
        val today = LocalDate.now()
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            var day = 1 - first
            while (day <= len) {
                Row(Modifier.fillMaxWidth()) {
                    for (i in 0 until 7) {
                        val d = day
                        Box(Modifier.weight(1f).aspectRatio(1f), contentAlignment = Alignment.Center) {
                            if (d in 1..len) {
                                val date = month.withDayOfMonth(d)
                                val own = days[date] == true
                                val future = date.isAfter(today)
                                val selected = date == today
                                Box(Modifier.fillMaxWidth(0.94f).aspectRatio(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .then(
                                        if (own && !future) {
                                            if (selected) Modifier.background(ve.primary)
                                            else Modifier.border(1.dp, ve.faint.copy(alpha = 0.3f), RoundedCornerShape(10.dp))
                                        } else Modifier
                                    )
                                    .then(if (!own && !future) Modifier.border(1.dp, ve.border.copy(alpha = 0.4f), RoundedCornerShape(10.dp)) else Modifier)
                                    .clickable(enabled = !future) { onPick(date) },
                                    contentAlignment = Alignment.Center) {
                                    Text("$d", color = when {
                                        future -> ve.faint
                                        own && selected -> ve.onPrimary
                                        else -> ve.fg
                                    }, style = VeText.body(FontWeight.W700))
                                }
                            }
                        }
                        day++
                    }
                }
            }
        }
    }
}
