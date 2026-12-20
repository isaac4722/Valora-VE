package ve.valorave.app.ui.kit

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ve.valorave.app.core.bankBrandColor
import ve.valorave.app.core.bankBadgeAsset
import ve.valorave.app.core.bankInitials
import ve.valorave.app.ui.theme.veTheme
import android.widget.Toast
import android.content.Context
import ve.valorave.app.R
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.theme.VeShapes
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtPct
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.compose.foundation.layout.imePadding

// ─── Kit VE (port de widgets/ui.dart + ve/controls.dart) ────────────────────

fun toast(context: Context, msg: String) = Toast.makeText(context, msg, Toast.LENGTH_SHORT).show()

fun hapticTick(context: Context) {
    try {
        val vm = context.getSystemService(Context.VIBRATOR_SERVICE) as? android.os.Vibrator
        if (android.os.Build.VERSION.SDK_INT >= 29) {
            vm?.vibrate(android.os.VibrationEffect.createPredefined(
                android.os.VibrationEffect.EFFECT_TICK))
        } else @Suppress("DEPRECATION") vm?.vibrate(10)
    } catch (_: Exception) { }
}

fun hapticMedium(context: Context) {
    try {
        val vm = context.getSystemService(Context.VIBRATOR_SERVICE) as? android.os.Vibrator
        if (android.os.Build.VERSION.SDK_INT >= 29) {
            vm?.vibrate(android.os.VibrationEffect.createPredefined(
                android.os.VibrationEffect.EFFECT_CLICK))
        } else @Suppress("DEPRECATION") vm?.vibrate(25)
    } catch (_: Exception) { }
}

// ─── Botones ────────────────────────────────────────────────────────────────

enum class VeBtnKind { PRIMARY, SECONDARY, GHOST, DANGER }

enum class VeBtnSize { SM, MD, LG }

@Composable
fun VeBtn(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    kind: VeBtnKind = VeBtnKind.PRIMARY,
    size: VeBtnSize = VeBtnSize.MD,
    enabled: Boolean = true,
    icon: (@Composable () -> Unit)? = null,
    iconEnd: (@Composable () -> Unit)? = null,
    full: Boolean = false,
) {
    val ve = veTheme()
    val (bg, fg) = when (kind) {
        VeBtnKind.PRIMARY -> ve.primary to ve.onPrimary
        VeBtnKind.SECONDARY -> ve.card to ve.fg
        VeBtnKind.GHOST -> Color.Transparent to ve.primary
        VeBtnKind.DANGER -> Color.Transparent to ve.destructive
    }
    val hPad = when (size) { VeBtnSize.SM -> 12.dp; else -> 16.dp }
    val vPad = when (size) { VeBtnSize.SM -> 7.dp; VeBtnSize.MD -> 11.dp; VeBtnSize.LG -> 13.dp }
    val fontSize = if (size == VeBtnSize.SM) 12.5.sp else 14.sp
    Row(
        modifier = modifier
            .then(if (full) Modifier.fillMaxWidth() else Modifier)
            .clip(RoundedCornerShape(8.dp))
            .background(if (enabled) bg else ve.muted, RoundedCornerShape(8.dp))
            .then(if (kind == VeBtnKind.SECONDARY) Modifier.border(
                BorderStroke(1.dp, ve.border), RoundedCornerShape(8.dp)) else Modifier)
            .then(if (kind == VeBtnKind.DANGER && enabled) Modifier.border(
                BorderStroke(1.dp, ve.destructive.copy(alpha = 0.4f)), RoundedCornerShape(8.dp)) else Modifier)
            .clickable(enabled = enabled) { onClick() }
            .padding(horizontal = hPad, vertical = vPad),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
        content = {
            if (icon != null) icon()
            if (full) {
                Spacer(Modifier.weight(1f))
                Text(text, color = if (enabled) fg else ve.faint,
                    style = VeText.body(FontWeight.W600), fontSize = fontSize)
                Spacer(Modifier.weight(1f))
            } else {
                Text(text, color = if (enabled) fg else ve.faint,
                    style = VeText.body(FontWeight.W600), fontSize = fontSize)
            }
            if (iconEnd != null) iconEnd()
        }
    )
}

// ─── Tarjetas / grupos / eyebrows ────────────────────────────────────────────

@Composable
fun VeCard(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val ve = veTheme()
    Column(
        modifier = modifier
            .clip(VeShapes.card)
            .background(ve.card)
            .border(BorderStroke(1.dp, ve.border), VeShapes.card)
            .padding(16.dp),
    ) { content() }
}

@Composable
fun VeGroup(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val ve = veTheme()
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(VeShapes.card)
            .background(ve.card)
            .border(BorderStroke(1.dp, ve.border), VeShapes.card),
    ) { content() }
}

@Composable
fun VeRow(
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null,
    verticalPadding: androidx.compose.ui.unit.Dp = 13.dp,
    content: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit,
) {
    val ve = veTheme()
    Row(
        modifier = modifier
            .fillMaxWidth()
            .then(if (onClick != null) Modifier.clickable { onClick() } else Modifier)
            .padding(horizontal = 16.dp, vertical = verticalPadding),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

@Composable
fun VeDivider(modifier: Modifier = Modifier) {
    val ve = veTheme()
    Box(modifier.fillMaxWidth().height(1.dp).background(ve.border.copy(alpha = 0.65f)))
}

@Composable
fun VeEyebrow(text: String, modifier: Modifier = Modifier, hint: String? = null) {
    val ve = veTheme()
    if (hint != null) {
        Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(text.uppercase(), color = ve.mutedFg,
                style = VeText.caption(FontWeight.W600),
                letterSpacing = 0.84.sp)
            Spacer(Modifier.weight(1f))
            Text(hint, color = ve.faint, style = VeText.caption())
        }
    } else {
        Text(text.uppercase(), color = ve.mutedFg, style = VeText.caption(FontWeight.W600),
            letterSpacing = 0.84.sp, modifier = modifier)
    }
}

@Composable
fun VeTitle(text: String, modifier: Modifier = Modifier) {
    val ve = veTheme()
    Text(text, style = VeText.display(FontWeight.W600), color = ve.fg, modifier = modifier)
}

@Composable
fun VeEmpty(
    icon: (@Composable () -> Unit)? = null,
    title: String,
    sub: String? = null,
    modifier: Modifier = Modifier,
    action: (@Composable () -> Unit)? = null,
) {
    val ve = veTheme()
    Column(
        modifier = modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 36.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        if (icon != null) { Box(Modifier.padding(bottom = 14.dp)) { icon() } }
        Text(title, style = VeText.title(FontWeight.W600), color = ve.fg,
            textAlign = TextAlign.Center)
        if (sub != null) {
            Spacer(Modifier.height(6.dp))
            Text(sub, style = VeText.body(), color = ve.mutedFg, textAlign = TextAlign.Center)
        }
        if (action != null) { Spacer(Modifier.height(16.dp)); action() }
    }
}

// ─── Chips / sellos / badges ────────────────────────────────────────────────

@Composable
fun VeChip(
    text: String,
    selected: Boolean = false,
    onClick: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
    tone: Color? = null,
    enabled: Boolean = true,
) {
    val ve = veTheme()
    val tint = tone ?: ve.primary
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .background(
                when {
                    selected -> tint
                    else -> ve.muted
                }
            )
            .then(if (!selected) Modifier.border(BorderStroke(1.dp, ve.border), RoundedCornerShape(10.dp)) else Modifier)
            .then(if (onClick != null && enabled) Modifier.clickable { onClick() } else Modifier)
            .padding(horizontal = 12.dp, vertical = 8.dp),
    ) {
        Text(text, color = if (selected) {
            if (tone == ve.primary) ve.onPrimary else Color.White
        } else if (enabled) ve.fg else ve.faint,
            style = VeText.body(FontWeight.W600), fontSize = 12.5.sp)
    }
}

@Composable
fun Stamp(text: String, tone: Color, modifier: Modifier = Modifier, bgTone: Color? = null) {
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(7.dp))
            .background(bgTone ?: tone.copy(alpha = 0.12f))
            .padding(horizontal = 7.dp, vertical = 3.dp),
    ) {
        Text(text.uppercase(), color = tone, style = VeText.caption(FontWeight.W700),
            fontSize = 10.sp, letterSpacing = 0.5.sp)
    }
}

@Composable
fun VeBadge(text: String, tone: Color) = Stamp(text, tone)

@Composable
fun GapChip(gapPct: Double, modifier: Modifier = Modifier) {
    val ve = veTheme()
    val big = Math.abs(gapPct) > 5
    Stamp("+${fmtNum(gapPct, 1)} %",
        if (big) ve.warn else ve.mutedFg, modifier = modifier)
}

// ─── Toggle / stepper ───────────────────────────────────────────────────────

@Composable
fun VeToggle(checked: Boolean, onChange: (Boolean) -> Unit, modifier: Modifier = Modifier) {
    val ve = veTheme()
    Switch(
        checked = checked,
        onCheckedChange = onChange,
        modifier = modifier,
        colors = SwitchDefaults.colors(
            checkedTrackColor = ve.primary,
            checkedThumbColor = ve.onPrimary,
            uncheckedTrackColor = ve.muted,
            uncheckedThumbColor = ve.mutedFg,
            uncheckedBorderColor = ve.border,
        ),
    )
}

@Composable
fun VeStepper(
    value: Int,
    onChange: (Int) -> Unit,
    min: Int = 1,
    max: Int = 999,
    modifier: Modifier = Modifier,
) {
    val ve = veTheme()
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .background(ve.muted)
            .border(BorderStroke(1.dp, ve.border), RoundedCornerShape(10.dp)),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.clip(CircleShape).clickable { if (value > min) onChange(value - 1) }
                .padding(horizontal = 12.dp, vertical = 8.dp)
        ) { Text("−", color = if (value > min) ve.fg else ve.faint, style = VeText.title(FontWeight.W600)) }
        Text("$value", color = ve.fg, style = VeText.body(FontWeight.W600).copy(fontFeatureSettings = "tnum"),
            modifier = Modifier.padding(horizontal = 6.dp),
            textAlign = TextAlign.Center)
        Box(
            Modifier.clip(CircleShape).clickable { if (value < max) onChange(value + 1) }
                .padding(horizontal = 12.dp, vertical = 8.dp)
        ) { Text("+", color = if (value < max) ve.fg else ve.faint, style = VeText.title(FontWeight.W600)) }
    }
}

// ─── Inputs ──────────────────────────────────────────────────────────────────

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VeInput(
    value: String,
    onValueChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    label: String? = null,
    hint: String = "",
    keyboardDecimal: Boolean = false,
    enabled: Boolean = true,
    textStyle: TextStyle = VeText.body(),
    suffix: (@Composable () -> Unit)? = null,
    onImeDone: (() -> Unit)? = null,
) {
    val ve = veTheme()
    Column(modifier) {
        if (label != null) {
            Text(label.uppercase(), color = ve.mutedFg, style = VeText.caption(FontWeight.W600),
                letterSpacing = 0.84.sp, modifier = Modifier.padding(start = 4.dp, bottom = 5.dp))
        }
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(10.dp))
                .background(if (enabled) ve.muted else ve.muted.copy(alpha = 0.5f))
                .border(BorderStroke(1.dp, ve.border), RoundedCornerShape(10.dp))
                .padding(horizontal = 12.dp, vertical = 10.dp),
        ) {
            BasicTextField(
                value = value,
                onValueChange = onValueChange,
                singleLine = true,
                textStyle = textStyle.copy(color = if (enabled) ve.fg else ve.faint),
                keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(
                    keyboardType = if (keyboardDecimal)
                        androidx.compose.ui.text.input.KeyboardType.Decimal
                    else androidx.compose.ui.text.input.KeyboardType.Text,
                    imeAction = if (onImeDone != null)
                        androidx.compose.ui.text.input.ImeAction.Done
                    else androidx.compose.ui.text.input.ImeAction.Next,
                ),
                keyboardActions = androidx.compose.foundation.text.KeyboardActions(
                    onDone = { onImeDone?.invoke() }
                ),
                cursorBrush = Brush.verticalGradient(listOf(ve.primary, ve.primary)),
                decorationBox = { inner ->
                    if (value.isEmpty()) {
                        androidx.compose.foundation.layout.Box(Modifier.fillMaxWidth()) {
                            Text(hint, color = ve.faint, style = textStyle)
                        }
                    }
                    inner()
                },
                modifier = Modifier.weight(1f),
            )
            if (suffix != null) { Spacer(Modifier.width(8.dp)); suffix() }
        }
    }
}

// ─── Banderas ───────────────────────────────────────────────────────────────

fun flagRes(c: Currency): Int = when (c) {
    Currency.USD -> R.drawable.flag_us
    Currency.VES -> R.drawable.flag_ve
    Currency.COP -> R.drawable.flag_co
    Currency.EUR -> R.drawable.flag_eu
    Currency.BRL -> R.drawable.flag_br
    Currency.MXN -> R.drawable.flag_mx
    Currency.USDT -> R.drawable.flag_eu
}

@Composable
fun VeFlag(c: Currency, size: Int = 22, shape: RoundedCornerShape = RoundedCornerShape(5.dp)) {
    androidx.compose.foundation.Image(
        painter = painterResource(flagRes(c)),
        contentDescription = c.code,
        modifier = Modifier.size(size.dp).clip(shape),
    )
}

// ─── BankBadge ───────────────────────────────────────────────────────────────

@Composable
fun BankBadge(bank: String, size: Int = 28, isZelle: Boolean = false) {
    val ve = veTheme()
    val asset = if (isZelle) "bank_zelle" else bankBadgeAsset(bank)
    val color = if (isZelle) 0xFF6D1EDB.toInt() else bankBrandColor(bank)
    val ctx = LocalContext.current
    val resId = remember(asset) {
        asset?.let { a ->
            ctx.resources.getIdentifier(a, "drawable", ctx.packageName).takeIf { it != 0 }
        }
    }
    Box(
        Modifier.size(size.dp).clip(RoundedCornerShape(size * 0.24f))
            .background(Color(0xFFFFFFFF))
            .border(BorderStroke(1.dp, ve.border.copy(alpha = 0.5f)),
                RoundedCornerShape(size * 0.24f)),
        contentAlignment = Alignment.Center,
    ) {
        if (resId != null) {
            androidx.compose.foundation.Image(
                painter = painterResource(resId),
                contentDescription = bank,
                modifier = Modifier.size((size * 0.72f).dp),
            )
        } else {
            Text(bankInitials(if (isZelle) "Zelle" else bank),
                color = Color(color).copy(alpha = 0.85f),
                style = VeText.body(FontWeight.W700), fontSize = (size * 0.4f).sp,
                maxLines = 1)
        }
    }
}

// ─── Hojas (sheets) ──────────────────────────────────────────────────────────

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VeSheet(
    onDismiss: () -> Unit,
    title: String,
    footer: (@Composable () -> Unit)? = null,
    content: @Composable androidx.compose.foundation.layout.ColumnScope.() -> Unit,
) {
    val ve = veTheme()
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = false)
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        shape = VeShapes.sheet,
        containerColor = ve.bg,
        dragHandle = {
            Box(Modifier.padding(top = 10.dp, bottom = 4.dp)
                .size(width = 44.dp, height = 4.dp)
                .clip(RoundedCornerShape(2.dp)).background(ve.lineStrong.copy(alpha = 0.4f)))
        },
    ) {
        Column(Modifier.fillMaxWidth()) {
            Row(
                Modifier.fillMaxWidth().padding(start = 20.dp, end = 8.dp, bottom = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(title, style = VeText.title(FontWeight.W600), color = ve.fg,
                    modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                Box(Modifier.clip(CircleShape).size(36.dp).clickable { onDismiss() },
                    contentAlignment = Alignment.Center) {
                    Text("✕", color = ve.mutedFg, style = VeText.body(FontWeight.W500))
                }
            }
            Column(
                // v1.20: scrollable + imePadding — los formularios largos nunca
                // quedan tapados por el teclado (paridad con useSafeArea).
                Modifier
                    .fillMaxWidth()
                    .weight(1f, fill = false)
                    .verticalScroll(rememberScrollState())
                    .imePadding()
                    .padding(horizontal = 20.dp),
                content = content,
            )
            if (footer != null) {
                Box(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp)) { footer() }
            } else {
                Spacer(Modifier.height(20.dp))
            }
        }
    }
}

// ─── PushScreen (pantallas apiladas) ────────────────────────────────────────

@Composable
fun PushScreen(
    module: String,
    title: String,
    onBack: (() -> Unit)? = null,
    actions: (@Composable () -> Unit)? = null,
    content: @Composable () -> Unit,
) {
    val ve = veTheme()
    Column(Modifier.fillMaxWidth()) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(
            Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (onBack != null) {
                Box(Modifier.clip(CircleShape).size(40.dp).clickable { onBack() },
                    contentAlignment = Alignment.Center) {
                    Text("‹", color = ve.fg, style = VeText.display(FontWeight.W500))
                }
                Spacer(Modifier.width(8.dp))
            }
            Column(Modifier.weight(1f)) {
                Text(module.uppercase(), color = ve.mutedFg,
                    style = VeText.caption(FontWeight.W600), letterSpacing = 0.84.sp)
                Text(title, style = VeText.display(FontWeight.W600), color = ve.fg,
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            if (actions != null) actions()
        }
        Column(
            Modifier.fillMaxWidth().weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            content()
            Spacer(Modifier.height(40.dp))
        }
    }
}

// ─── LedgerRow (línea punteada tipo recibo) ─────────────────────────────────

@Composable
fun LedgerRow(left: String, right: String, modifier: Modifier = Modifier,
              leftStyle: TextStyle = VeText.body(), rightStyle: TextStyle = VeText.body(FontWeight.W600),
              leftColor: Color? = null, rightColor: Color? = null) {
    val ve = veTheme()
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(left, color = leftColor ?: ve.fg, style = leftStyle,
            maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(0.62f, fill = false))
        Box(Modifier.weight(1f).padding(horizontal = 6.dp).height(1.dp)
            .background(ve.border.copy(alpha = 0.7f)))
        Text(right, color = rightColor ?: ve.fg, style = rightStyle,
            textAlign = TextAlign.End)
    }
}

// ─── Indicador de tendencia ────────────────────────────────────────────────

@Composable
fun TrendBadge(pct: Double, suffix: String = "ayer") {
    val ve = veTheme()
    val up = pct > 0
    val tone = when { up -> ve.neg; pct < 0 -> ve.pos; else -> ve.mutedFg }
    Text("${fmtPct(pct)} · $suffix",
        color = tone, style = VeText.body(FontWeight.W600).copy(fontFeatureSettings = "tnum"))
}

@Composable
fun StrikethableText(text: String, strike: Boolean, modifier: Modifier = Modifier,
                     style: TextStyle = VeText.body(FontWeight.W500), color: Color) {
    Text(text, modifier = modifier, style = if (strike) style.copy(
        textDecoration = TextDecoration.LineThrough) else style, color = color)
}
