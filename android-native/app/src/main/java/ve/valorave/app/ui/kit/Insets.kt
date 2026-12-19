package ve.valorave.app.ui.kit

import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

// ─── Insets del sistema ───────────────────────────────────────────────────────
// El port dibuja de borde a borde (enableEdgeToEdge). CADA pantalla respeta el
// notch (status bar) y la barra de navegación: nada de alturas fijas — los
// insets reales del dispositivo mandan.

/** Relleno superior por la barra de estado / notch. */
@Composable
fun Modifier.topInset(): Modifier = windowInsetsPadding(WindowInsets.statusBars)

/** Relleno inferior por la barra de navegación (gestos o botones). */
@Composable
fun Modifier.bottomInset(): Modifier = windowInsetsPadding(WindowInsets.navigationBars)

/** Relleno del teclado en pantalla (IME). */
fun Modifier.keyboardInset(): Modifier = imePadding()

/** Altura de la barra de estado para usar dentro de un Spacer. */
@Composable
fun statusBarHeight(): Dp = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()

/** Altura de la barra de navegación para usar dentro de un Spacer. */
@Composable
fun navigationBarHeight(): Dp = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
