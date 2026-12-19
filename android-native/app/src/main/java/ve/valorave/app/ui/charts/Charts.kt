package ve.valorave.app.ui.charts

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.foundation.background
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.dp
import ve.valorave.app.ui.theme.veTheme
import androidx.compose.ui.text.font.FontWeight
import ve.valorave.app.ui.theme.VeText

// ─── Gráficos VE (port de widgets/ve/charts.dart) ────────────────────────────

/** Sparkline: línea 1.6px; <2 datos → punteada al 30%. */
@Composable
fun VeSparkline(
    values: List<Double>,
    height: Int = 92,
    tint: Color? = null,
    modifier: Modifier = Modifier,
) {
    val ve = veTheme()
    val color = tint ?: ve.pos
    Canvas(modifier = modifier.fillMaxWidth().height(height.dp)) {
        if (values.size < 2) {
            if (values.size == 1) {
                drawCircle(color, radius = 4f, center = Offset(size.width / 2, size.height / 2))
            }
            return@Canvas
        }
        val min = values.min()
        val max = values.max()
        val range = (max - min).takeIf { it > 0 } ?: 1.0
        val w = size.width
        val h = size.height
        fun px(i: Int) = Offset(
            w * i / (values.size - 1).toFloat(),
            (h * 0.85f - ((values[i] - min) / range * h * 0.7f)).toFloat(),
        )
        val path = Path()
        for (i in values.indices) {
            val p = px(i)
            if (i == 0) path.moveTo(p.x, p.y) else path.lineTo(p.x, p.y)
        }
        drawPath(path, color = color, style = Stroke(
            width = 1.6.dp.toPx(),
            pathEffect = if (values.size < 2)
                PathEffect.dashPathEffect(floatArrayOf(4f, 8f)) else null))
    }
}

/** Barras redondeadas con labels. */
@Composable
fun VeBars(
    bars: List<Pair<String, Double>>,
    height: Int = 130,
    tint: Color? = null,
) {
    val ve = veTheme()
    val color = tint ?: ve.fg
    Column(Modifier.fillMaxWidth()) {
        Canvas(Modifier.fillMaxWidth().height(height.dp)) {
            if (bars.isEmpty()) return@Canvas
            val max = bars.maxOf { it.second }.takeIf { it > 0 } ?: 1.0
            val slot = size.width / bars.size
            val w = if (bars.size <= 6) 26.dp.toPx() else 18.dp.toPx()
            for (i in bars.indices) {
                val h = (bars[i].second / max * size.height * 0.9f).toFloat()
                val left = slot * i + (slot - w) / 2
                drawRoundRect(
                    color = color,
                    topLeft = Offset(left, size.height - h),
                    size = androidx.compose.ui.geometry.Size(w, h),
                    cornerRadius = androidx.compose.ui.geometry.CornerRadius(6.dp.toPx()),
                )
            }
        }
        Row(Modifier.fillMaxWidth()) {
            for ((label, _) in bars) {
                Text(label, modifier = Modifier.weight(1f), color = ve.mutedFg,
                    style = VeText.caption(FontWeight.W600),
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                    maxLines = 1)
            }
        }
    }
}

/** Donut con leyenda. */
@Composable
fun VeDonut(
    slices: List<Triple<String, Double, Color>>,
    size: Int = 130,
) {
    val ve = veTheme()
    Row(verticalAlignment = Alignment.CenterVertically) {
        Canvas(Modifier.size(size.dp)) {
            val total = slices.sumOf { it.second }.takeIf { it > 0 } ?: return@Canvas
            var start = -90f
            val ring = size.dp.toPx() * 0.08f
            val radius = size.dp.toPx() / 2 - ring / 2
            for ((_, v, c) in slices) {
                val sweep = (v / total * 360).toFloat()
                drawArc(
                    color = c,
                    startAngle = start,
                    sweepAngle = sweep,
                    useCenter = false,
                    style = Stroke(width = ring),
                    topLeft = Offset(center.x - radius, center.y - radius),
                    size = androidx.compose.ui.geometry.Size(radius * 2, radius * 2),
                )
                start += sweep
            }
        }
        Spacer(Modifier.width(16.dp))
        Column(verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(6.dp)) {
            for ((label, v, c) in slices) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    androidx.compose.foundation.layout.Box(
                        Modifier.size(9.dp).clip(RoundedCornerShape(2.dp)).background(c))
                    Spacer(Modifier.width(6.dp))
                    Text(label, color = ve.fg, style = VeText.body())
                    Spacer(Modifier.width(8.dp))
                    Text("${v.toInt()}%", color = ve.mutedFg, style = VeText.caption())
                }
            }
        }
    }
}

/** Timeline multi-serie (Inflación/deflación del producto). */
@Composable
fun VeTimelineChart(
    series: List<Pair<String, List<Double>>>,
    labels: List<String>,
    height: Int = 160,
) {
    val ve = veTheme()
    val colors = listOf(ve.fg, ve.warn, ve.pos)
    Column(Modifier.fillMaxWidth()) {
        Canvas(Modifier.fillMaxWidth().height(height.dp)) {
            if (series.isEmpty() || series[0].second.size < 2) return@Canvas
            val all = series.flatMap { it.second }
            val min = all.min()
            val max = all.max()
            val range = (max - min).takeIf { it > 0 } ?: 1.0
            val w = size.width
            val h = size.height
            // Rejilla punteada 25/50/75
            for (frac in listOf(0.25f, 0.5f, 0.75f)) {
                val y = h * frac
                drawLine(ve.border.copy(alpha = 0.5f), Offset(0f, y), Offset(w, y),
                    strokeWidth = 1f,
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(4f, 6f)))
            }
            series.forEachIndexed { si, (_, values) ->
                val color = colors[si % colors.size]
                val path = Path()
                for (i in values.indices) {
                    val x = w * i / (values.size - 1).toFloat()
                    val y = (h * 0.92f - ((values[i] - min) / range * h * 0.82f)).toFloat()
                    if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
                }
                drawPath(path, color = color, style = Stroke(
                    width = 2.dp.toPx(),
                    pathEffect = if (si == 1) PathEffect.dashPathEffect(floatArrayOf(5f, 3f)) else null))
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(10.dp)) {
            series.forEachIndexed { i, (name, _) ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    androidx.compose.foundation.layout.Box(
                        Modifier.size(9.dp).clip(RoundedCornerShape(2.dp)).background(colors[i % colors.size]))
                    Spacer(Modifier.width(4.dp))
                    Text(name, color = ve.mutedFg, style = VeText.caption())
                }
            }
        }
        Spacer(Modifier.height(4.dp))
        Row(Modifier.fillMaxWidth()) {
            for (l in labels) {
                Text(l, modifier = Modifier.weight(1f), color = ve.faint,
                    style = VeText.caption(),
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center, maxLines = 1)
            }
        }
    }
}
