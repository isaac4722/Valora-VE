package ve.valorave.app.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ve.valorave.app.R

// ─── Tema VE (port de ve_theme.dart + theme.dart) — papel plano, hairlines ──

data class VeColors(
    val bg: Color,
    val card: Color,
    val fg: Color,
    val muted: Color,
    val mutedFg: Color,
    val primary: Color,
    val onPrimary: Color,
    val accent: Color,
    val border: Color,
    val destructive: Color,
    val lineStrong: Color,
    val faint: Color,
    val pos: Color,
    val neg: Color,
    val warn: Color,
    val manual: Color,
    val cop: Color,
    val brl: Color,
    val mxn: Color,
    val usdt: Color,
    val posBg: Color,
    val negBg: Color,
    val warnBg: Color,
    val infoBg: Color,
    val isDark: Boolean,
)

val VeLight = VeColors(
    bg = Color(0xFFF7F9FC), card = Color(0xFFFFFFFF), fg = Color(0xFF111827),
    muted = Color(0xFFEEF2F7), mutedFg = Color(0xFF5C6B80),
    primary = Color(0xFF1F4E79), onPrimary = Color(0xFFFFFFFF),
    accent = Color(0xFFE3EAF3), border = Color(0xFFD5DEE9),
    destructive = Color(0xFFB42318), lineStrong = Color(0xFF758AA1),
    faint = Color(0xFF7A879B),
    pos = Color(0xFF0E7A57), neg = Color(0xFFB42318), warn = Color(0xFFB45309),
    manual = Color(0xFF5B4BC4), cop = Color(0xFF5D6B13), brl = Color(0xFF12873C),
    mxn = Color(0xFFB03D90), usdt = Color(0xFF17805F),
    posBg = Color(0xFFE6F4EE), negBg = Color(0xFFFBEAE8),
    warnBg = Color(0xFFFDF1E1), infoBg = Color(0xFFEEEBFB),
    isDark = false,
)

val VeDark = VeColors(
    bg = Color(0xFF0B0F17), card = Color(0xFF111827), fg = Color(0xFFE8EEF6),
    muted = Color(0xFF1B2534), mutedFg = Color(0xFF94A3B8),
    primary = Color(0xFFE8EEF6), onPrimary = Color(0xFF0B0F17),
    accent = Color(0xFF243246), border = Color(0xFF2A3850),
    destructive = Color(0xFFF0705F), lineStrong = Color(0xFF5E7188),
    faint = Color(0xFF7C8AA0),
    pos = Color(0xFF3ECF9A), neg = Color(0xFFF0705F), warn = Color(0xFFF0A560),
    manual = Color(0xFF9D90F2), cop = Color(0xFFB5C65E), brl = Color(0xFF5FCD84),
    mxn = Color(0xFFE391CB), usdt = Color(0xFF3FCB9C),
    posBg = Color(0xFF0F2A21), negBg = Color(0xFF2D1411),
    warnBg = Color(0xFF2B1E0F), infoBg = Color(0xFF1C1840),
    isDark = true,
)

val LocalVeColors = staticCompositionLocalOf { VeLight }

object VeFonts {
    val inter = FontFamily(
        Font(R.font.inter_regular, FontWeight.W400),
        Font(R.font.inter_medium, FontWeight.W500),
        Font(R.font.inter_semibold, FontWeight.W600),
        Font(R.font.inter_bold, FontWeight.W700),
    )
    val grotesk = FontFamily(
        Font(R.font.space_grotesk_medium, FontWeight.W500),
        Font(R.font.space_grotesk_bold, FontWeight.W700),
    )
    val mono = FontFamily(Font(R.font.jetbrains_mono, FontWeight.W400))
}

/** Solo 4 tamaños en toda la app (caption 11 · body 13.5 · title 17 · display 30). */
object VeText {
    val caption = TextStyle(fontFamily = VeFonts.inter, fontSize = 11.sp)
    val body = TextStyle(fontFamily = VeFonts.inter, fontSize = 13.5.sp)
    val title = TextStyle(fontFamily = VeFonts.grotesk, fontSize = 17.sp)
    val display = TextStyle(fontFamily = VeFonts.grotesk, fontSize = 30.sp)

    fun caption(w: FontWeight = FontWeight.W500) = caption.copy(fontWeight = w)
    fun body(w: FontWeight = FontWeight.W400) = body.copy(fontWeight = w)
    fun title(w: FontWeight = FontWeight.W600) = title.copy(fontWeight = w)
    fun display(w: FontWeight = FontWeight.W600) = display.copy(fontWeight = w)
    fun tabularBody(w: FontWeight = FontWeight.W400) = body.copy(fontWeight = w, fontFeatureSettings = "tnum")
    fun tabularTitle(w: FontWeight = FontWeight.W600) = title.copy(fontWeight = w, fontFeatureSettings = "tnum")
    fun tabularDisplay(w: FontWeight = FontWeight.W600) = display.copy(fontWeight = w, fontFeatureSettings = "tnum")
}

object VeShapes {
    // Radio firma del sistema: tarjetas 10, controles 8 (paridad con kVeRadius).
    val card = RoundedCornerShape(10.dp)
    val sheet = RoundedCornerShape(topStart = 20.dp, topEnd = 20.dp)
    val control = RoundedCornerShape(8.dp)
    val key = RoundedCornerShape(10.dp)
    val tile = RoundedCornerShape(10.dp)
}

object VeAnim {
    /** Curva firma kEaseVe = Cubic(0.16, 1, 0.3, 1). */
    val easeVe = androidx.compose.animation.core.CubicBezierEasing(0.16f, 1f, 0.3f, 1f)
}

@Composable
fun veTheme(): VeColors = LocalVeColors.current

@Composable
fun ValoraVeTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    dynamicColor: Boolean = false,
    content: @Composable () -> Unit,
) {
    val ve = if (darkTheme) VeDark else VeLight
    val base = if (darkTheme) darkColorScheme(
        primary = ve.primary, onPrimary = ve.onPrimary,
        background = ve.bg, onBackground = ve.fg,
        surface = ve.bg, onSurface = ve.fg,
        surfaceVariant = ve.muted, onSurfaceVariant = ve.mutedFg,
        outline = ve.border, outlineVariant = ve.border,
        error = ve.destructive, onError = Color.White,
    ) else lightColorScheme(
        primary = ve.primary, onPrimary = ve.onPrimary,
        background = ve.bg, onBackground = ve.fg,
        surface = ve.bg, onSurface = ve.fg,
        surfaceVariant = ve.muted, onSurfaceVariant = ve.mutedFg,
        outline = ve.border, outlineVariant = ve.border,
        error = ve.destructive, onError = Color.White,
    )
    val scheme = if (dynamicColor && android.os.Build.VERSION.SDK_INT >= 31) {
        val context = androidx.compose.ui.platform.LocalContext.current
        val dyn = if (darkTheme)
            androidx.compose.material3.dynamicDarkColorScheme(context)
        else androidx.compose.material3.dynamicLightColorScheme(context)
        // Material You solo en el par primario (dp6): el resto son tokens de marca.
        base.copy(primary = dyn.primary, onPrimary = dyn.onPrimary)
    } else base
    CompositionLocalProvider(LocalVeColors provides ve) {
        MaterialTheme(
            colorScheme = scheme,
            typography = Typography(
                titleLarge = VeText.title(),
                bodyMedium = VeText.body(),
                labelSmall = VeText.caption(),
            ),
            content = content,
        )
    }
}
