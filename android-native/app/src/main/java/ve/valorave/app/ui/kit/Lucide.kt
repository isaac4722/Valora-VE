package ve.valorave.app.ui.kit

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

// ─── Iconografía Lucide (trazo 2, 24×24) para el port VE ────────────────────
// Cada icono = lista de paths SVG (círculos convertidos a arcos).

private fun circlePath(cx: Double, cy: Double, r: Double): String =
    "M${cx - r} $cy a $r $r 0 1 0 ${2 * r} 0 a $r $r 0 1 0 ${-2 * r} 0"

object Lucide {
    val paths: Map<String, List<String>> = mapOf(
        "home" to listOf("m3 9 9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z", "M9 22V12h6v10"),
        "arrowLeftRight" to listOf("M8 3 4 7l4 4", "M4 7h16", "m16 21 4-4-4-4", "M20 17H4"),
        "shoppingCart" to listOf(
            "M2 3h2l2.4 12.2a2 2 0 0 0 2 1.6h9.7a2 2 0 0 0 2-1.6L21 7H6",
            circlePath(8.0, 21.0, 1.5), circlePath(19.0, 21.0, 1.5)),
        "layoutGrid" to listOf("M3 3h7v7H3z", "M14 3h7v7h-7z", "M14 14h7v7h-7z", "M3 14h7v7H3z"),
        "bell" to listOf("M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9", "M10.3 21a1.94 1.94 0 0 0 3.4 0"),
        "sun" to listOf(circlePath(12.0, 12.0, 4.0), "M12 2v2", "M12 20v2",
            "m4.93 4.93 1.41 1.41", "m17.66 17.66 1.41 1.41", "M2 12h2", "M20 12h2",
            "m6.34 17.66-1.41 1.41", "m19.07 4.93-1.41 1.41"),
        "moon" to listOf("M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z"),
        "settings2" to listOf("M20 7h-9", "M14 17H5", circlePath(17.0, 17.0, 3.0), circlePath(7.0, 7.0, 3.0)),
        "settings" to listOf(
            "M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z",
            circlePath(12.0, 12.0, 3.0)),
        "landmark" to listOf("M3 22h18", "M6 18v-7", "M10 18v-7", "M14 18v-7", "M18 18v-7", "m2 9 10-7 10 7"),
        "package" to listOf("m7.5 4.27 9 5.15",
            "M21 8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16Z",
            "m3.3 7 8.7 5 8.7-5", "M12 22V12"),
        "receipt" to listOf("M4 2v20l2-1 2 1 2-1 2 1 2-1 2 1 2-1V2l-2 1-2-1-2 1-2-1-2 1-2-1Z",
            "M16 8h-6a2 2 0 1 0 0 4h4a2 2 0 1 1 0 4H6"),
        "receiptText" to listOf("M4 2v20l2-1 2 1 2-1 2 1 2-1 2 1 2-1V2l-2 1-2-1-2 1-2-1-2 1-2-1Z",
            "M14 8H8", "M16 12H8", "M13 16H8"),
        "history" to listOf("M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8", "M3 3v5h5", "M12 7v5l4 2"),
        "wallet" to listOf("M19 3v18", "M13 7h8", "M13 17h8",
            "M3 5a2 2 0 0 1 2-2h14v4H5a2 2 0 0 1-2-2z",
            "M3 19a2 2 0 0 1 2-2h14v4H5a2 2 0 0 1-2-2z"),
        "gavel" to listOf("m14 13-7.5 7.5c-.83.83-2.17.83-3 0 0 0 0 0 0 0a2.12 2.12 0 0 1 0-3L11 10",
            "m16 16 6-6", "m8 8 6-6", "m9 7 8 8", "m21 11-8-8"),
        "download" to listOf("M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4", "m7 10 5 5 5-5", "M12 15V3"),
        "upload" to listOf("M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4", "m17 8-5-5-5 5", "M12 3v12"),
        "calculator" to listOf("M4 2h16a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2z",
            "M8 6h8", "M16 14v.01", "M12 14v.01", "M8 14v.01", "M16 18v.01", "M12 18v.01", "M8 18v.01"),
        "camera" to listOf("M14.5 4h-5L7 7H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2h-3l-2.5-3z",
            circlePath(12.0, 13.0, 3.0)),
        "imageOff" to listOf("m2 2 20 20", "M9 5h10a2 2 0 0 1 2 2v10", "M5 5a2 2 0 0 0-2 2v13h13",
            "M9 10h.01", "M15.5 13.5 19 17"),
        "chevronDown" to listOf("m6 9 6 6 6-6"),
        "chevronUp" to listOf("m18 15-6-6-6 6"),
        "chevronRight" to listOf("m9 18 6-6-6-6"),
        "chevronLeft" to listOf("m15 18-6-6 6-6"),
        "swapVert" to listOf("M7 20V4", "m3 8 4-4 4 4", "M17 4v16", "m13 16 4 4 4-4"),
        "copy" to listOf("M8 8h14v14H8z", "M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"),
        "share2" to listOf(circlePath(18.0, 5.0, 3.0), circlePath(6.0, 12.0, 3.0), circlePath(18.0, 19.0, 3.0),
            "M8.59 13.51l6.83 3.98", "M15.41 6.51l-6.82 3.98"),
        "check" to listOf("M20 6 9 17l-5-5"),
        "x" to listOf("M18 6 6 18", "m6 6 12 12"),
        "plus" to listOf("M5 12h14", "M12 5v14"),
        "minus" to listOf("M5 12h14"),
        "trash2" to listOf("M3 6h18", "M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6",
            "M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2", "M10 11v6", "M14 11v6"),
        "pencil" to listOf("M17 3a2.85 2.83 0 1 1 4 4L7.5 20.5 2 22l1.5-5.5Z", "m15 5 4 4"),
        "refreshCw" to listOf("M3 12a9 9 0 0 1 9-9 9.75 9.75 0 0 1 6.74 2.74L21 8", "M21 3v5h-5",
            "M21 12a9 9 0 0 1-9 9 9.75 9.75 0 0 1-6.74-2.74L3 16", "M8 16H3v5"),
        "search" to listOf(circlePath(11.0, 11.0, 8.0), "m21 21-4.3-4.3"),
        "searchX" to listOf(circlePath(11.0, 11.0, 8.0), "m21 21-4.3-4.3", "m8.5 8.5 5 5", "m13.5 8.5-5 5"),
        "store" to listOf("m2 7 4.41-4.41A2 2 0 0 1 7.83 2h8.34a2 2 0 0 1 1.42.59L22 7",
            "M4 12v8a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-8", "M15 22v-4a2 2 0 0 0-2-2h-2a2 2 0 0 0-2 2v4",
            "M2 7h20"),
        "scanLine" to listOf("M3 7V5a2 2 0 0 1 2-2h2", "M17 3h2a2 2 0 0 1 2 2v2",
            "M21 17v2a2 2 0 0 1-2 2h-2", "M7 21H5a2 2 0 0 1-2-2v-2", "M7 12h10"),
        "qrCode" to listOf("M3 3h7v7H3z", "M14 3h7v7h-7z", "M14 14h7v7h-7z", "M3 14h7v7H3z"),
        "smartphone" to listOf("M5 2h14a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2z",
            "M12 18h.01"),
        "zap" to listOf("M13 2 3 14h9l-1 8 10-12h-9l1-8z"),
        "trendingUp" to listOf("M16 7h6v6", "m22 7-8.5 8.5-5-5L2 17"),
        "crosshair" to listOf(circlePath(12.0, 12.0, 10.0), "M22 12h-4", "M6 12H2", "M12 6V2", "M12 22v-4"),
        "calendarDays" to listOf("M8 2v4", "M16 2v4",
            "M3 4h18a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z",
            "M3 10h18", "M8 14h.01", "M12 14h.01", "M16 14h.01", "M8 18h.01", "M12 18h.01", "M16 18h.01"),
        "alarmClock" to listOf(circlePath(12.0, 13.0, 8.0), "M12 9v4l2 2", "M5 3 2 6", "m22 6-3-3",
            "M6.38 17.7 5 21", "M17.64 17.7 19 21"),
        "info" to listOf(circlePath(12.0, 12.0, 10.0), "M12 16v-4", "M12 8h.01"),
        "wifiOff" to listOf("M12 20h.01", "M5 12.859a10 10 0 0 1 5.17-2.69", "M19 12.859a10 10 0 0 0-2.007-1.523",
            "M2 8.82a15 15 0 0 1 4.177-2.643", "M22 8.82a15 15 0 0 0-11.288-3.764", "m2 2 20 20"),
        "hourglassTop" to listOf("M5 22h14", "M5 2h14",
            "M17 22v-4.172a2 2 0 0 0-.586-1.414L12 12l-4.414 4.414A2 2 0 0 0 7 17.828V22",
            "M7 2v4.172a2 2 0 0 0 .586 1.414L12 12l4.414-4.414A2 2 0 0 0 17 6.172V2"),
        "globe" to listOf(circlePath(12.0, 12.0, 10.0),
            "M12 2a14.5 14.5 0 0 0 0 20 14.5 14.5 0 0 0 0-20", "M2 12h20"),
        "coins" to listOf(circlePath(8.0, 8.0, 6.0), "M18.09 10.37A6 6 0 1 1 10.34 18",
            "M7 6h1v4", "m16.71 13.88.7.71-2.82 2.82"),
        "banknote" to listOf("M2 6h20v12H2z", circlePath(12.0, 12.0, 2.0), "M6 12h.01", "M18 12h.01"),
        "printer" to listOf(
            "M6 18H4a2 2 0 0 1-2-2v-5a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v5a2 2 0 0 1-2 2h-2",
            "M6 9V3a1 1 0 0 1 1-1h10a1 1 0 0 1 1 1v6", "M6 14h12v8H6z"),
        "star" to listOf("m12 2 3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01L12 2z"),
        "radioTower" to listOf("M4.9 16.1C1 12.2 1 5.8 4.9 1.9", "M7.8 4.7a6.14 6.14 0 0 0-.8 7.5",
            circlePath(12.0, 12.0, 2.0), "M16.2 4.8c2 2 2.26 5.11.8 7.47",
            "M19.1 1.9a10 10 0 0 1 0 14.1", "M9.5 18.5 12 22l2.5-3.5", "M8 22h8"),
        "users" to listOf("M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2", circlePath(9.0, 7.0, 4.0),
            "M22 21v-2a4 4 0 0 0-3-3.87", "M16 3.13a4 4 0 0 1 0 7.75"),
        "filter" to listOf("M22 3H2l8 9.46V19l4 2v-8.54L22 3z"),
        "externalLink" to listOf("M15 3h6v6", "M10 14 21 3", "M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"),
        "shieldCheck" to listOf(
            "M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1 1 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z",
            "m9 12 2 2 4-4"),
        "flame" to listOf("M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z"),
        "clock" to listOf(circlePath(12.0, 12.0, 10.0), "M12 6v6l4 2"),
        "eye" to listOf(
            "M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0",
            circlePath(12.0, 12.0, 3.0)),
        "tag" to listOf(
            "M12.586 2.586A2 2 0 0 0 11.172 2H4a2 2 0 0 0-2 2v7.172a2 2 0 0 0 .586 1.414l8.704 8.704a2.426 2.426 0 0 0 3.42 0l6.58-6.58a2.426 2.426 0 0 0 0-3.42z",
            "M7.5 7.5h.01"),
        "ticket" to listOf("M2 9a3 3 0 0 1 0 6v2a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-2a3 3 0 0 1 0-6V7a2 2 0 0 0-2-2H4a2 2 0 0 0-2 2Z",
            "M13 5v2", "M13 17v2", "M13 11v2"),
        "percent" to listOf("M19 5 5 19", circlePath(6.5, 6.5, 2.5), circlePath(17.5, 17.5, 2.5)),
        "target" to listOf(circlePath(12.0, 12.0, 10.0), circlePath(12.0, 12.0, 6.0), circlePath(12.0, 12.0, 2.0)),
        "power" to listOf("M18.36 6.64a9 9 0 1 1-12.73 0", "M12 2v10"),
        "wifi" to listOf("M5 13a10 10 0 0 1 14 0", "M8.5 16.5a5 5 0 0 1 7 0",
            "M2 8.82a15 15 0 0 1 20 0", "M12 20h.01"),
        "send" to listOf("m22 2-7 20-4-9-9-4Z", "M22 2 11 13"),
        "user" to listOf("M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2", circlePath(12.0, 7.0, 4.0)),
        "barcode" to listOf("M3 5v14", "M6.5 5v14", "M10.5 5v14", "M13 5v14", "M17 5v14", "M20 5v14"),
        "layers" to listOf(
            "m12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83Z",
            "m22 17.65-9.17 4.16a2 2 0 0 1-1.66 0L2 17.65",
            "m22 12.65-9.17 4.16a2 2 0 0 1-1.66 0L2 12.65"),
        "messageCircle" to listOf("M7.9 20A9 9 0 1 0 4 16.1L2 22Z"),
        "fileText" to listOf("M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z",
            "M14 2v4a2 2 0 0 0 2 2h4", "M10 9H8", "M16 13H8", "M16 17H8"),
        "restore" to listOf("M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8", "M3 3v5h5"),
        "sparkles" to listOf("M12 3l1.9 5.8L19.7 11l-5.8 1.9L12 19l-1.9-6.1L4.3 11l5.8-1.9z",
            "M5 19v.01", "M19 5v.01"),
        "link" to listOf("M9 17H7A5 5 0 0 1 7 7h2", "M15 7h2a5 5 0 1 1 0 10h-2",
            "M8 12h8"),
        "arrowUpDown" to listOf("m3 16 4 4 4-4", "M7 20V4", "m21 8-4-4-4 4", "M17 4v16"),
        "eyeOff" to listOf("M9.88 9.88a3 3 0 1 0 4.24 4.24", "M10.73 5.08A10.43 10.43 0 0 1 12 5c7 0 10 7 10 7a13.16 13.16 0 0 1-1.67 2.68", "M6.61 6.61A13.526 13.526 0 0 0 2 12s3 7 10 7a9.74 9.74 0 0 0 5.39-1.61", "m2 2 20 20"),
        "hourglass" to listOf("M5 22h14", "M5 2h14", "M17 22v-4.172a2 2 0 0 0-.586-1.414L12 12l-4.414 4.414A2 2 0 0 0 7 17.828V22", "M7 2v4.172a2 2 0 0 0 .586 1.414L12 12l4.414-4.414A2 2 0 0 0 17 6.172V2"),
    )

    fun has(name: String): Boolean = paths.containsKey(name)
}

@Composable
fun VeIcon(
    name: String,
    size: Dp = 22.dp,
    tint: Color,
    strokeWidth: Float = 2f,
    modifier: Modifier = Modifier,
    contentDesc: String? = name,
) {
    val paths = Lucide.paths[name] ?: Lucide.paths["info"] ?: return
    val parsed: List<Path> = remember(name) {
        paths.mapNotNull {
            try { PathParser().parsePathString(it).toPath() } catch (_: Exception) { null }
        }
    }
    val pxPerDp = androidx.compose.ui.platform.LocalDensity.current.density
    Canvas(
        modifier
            .size(size)
            .semantics { contentDesc?.let { contentDescription = it } },
    ) {
        val scale = this.size.width / 24f
        scale(scale, pivot = Offset.Zero) {
            for (p in parsed) {
                drawPath(
                    path = p,
                    color = tint,
                    style = Stroke(
                        width = strokeWidth,
                        cap = StrokeCap.Round,
                        join = StrokeJoin.Round,
                    ),
                )
            }
        }
    }
}
