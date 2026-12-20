package ve.valorave.app.ui.statement

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color as GColor
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.res.ResourcesCompat
import androidx.navigation.NavHostController
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import ve.valorave.app.R
import ve.valorave.app.core.fmtDate
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.core.storeStats
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.toast
import java.io.File
import java.time.LocalDate
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.K_APP_VERSION
import ve.valorave.app.core.K_MESES
import ve.valorave.app.services.Sharing
import ve.valorave.app.core.StoreStat
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.foundation.layout.navigationBarsPadding

// ─── Constancia mensual (statement_screen + constancia_pdf) ─────────────────

private enum class Scope(val label: String, val months: Int) {
    MENSUAL("Mensual", 1), TRIMESTRAL("Trimestral", 3), ANUAL("Anual", 12)
}

@Composable
fun StatementScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var scopeSel by remember { mutableStateOf(Scope.MENSUAL) }
    var anchor by remember { mutableStateOf(LocalDate.now().withDayOfMonth(1)) }
    var exportSheet by remember { mutableStateOf(false) }

    // Rango del período
    val from = anchor.minusMonths((scopeSel.months - 1).toLong()).withDayOfMonth(1)
    val to = anchor.withDayOfMonth(anchor.lengthOfMonth())
    val purchases = state.data.purchases.filter {
        !it.date.toLocalDate().isBefore(from) && !it.date.toLocalDate().isAfter(to)
    }
    val totalUSD = purchases.sumOf { it.totalUSD }
    // Total Bs ponderado (por la tasa de cada compra)
    val totalBS = purchases.sumOf { it.totalBS }
    val stores = storeStats(purchases).take(6)
    val label = periodLabel(scopeSel, anchor)

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Spacer(Modifier.width(10.dp))
            Text("Constancia", style = VeText.display(FontWeight.W600), color = ve.fg,
                modifier = Modifier.weight(1f))
            Text(scopeSel.label.uppercase(), color = ve.primary,
                style = VeText.caption(FontWeight.W700),
                modifier = Modifier.clickable {
                    scopeSel = Scope.entries[(scopeSel.ordinal + 1) % Scope.entries.size]
                }.padding(6.dp))
        }
        // Navegación del período
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            VeIcon("chevronLeft", size = 18.dp, tint = ve.fg,
                modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable {
                    anchor = anchor.minusMonths(scopeSel.months.toLong())
                }.padding(6.dp))
            Spacer(Modifier.weight(1f))
            Text(label, style = VeText.body(FontWeight.W700), color = ve.fg)
            Spacer(Modifier.weight(1f))
            val canForward = !anchor.withDayOfMonth(anchor.lengthOfMonth()).isAfter(LocalDate.now())
            VeIcon("chevronRight", size = 18.dp,
                tint = if (canForward) ve.fg else ve.faint,
                modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable(enabled = canForward) {
                    anchor = anchor.plusMonths(scopeSel.months.toLong())
                }.padding(6.dp))
        }
        // Documento (preview fiel)
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
            .background(ve.card).border(1.dp, ve.border, RoundedCornerShape(14.dp)).padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(30.dp).clip(RoundedCornerShape(8.dp)).background(GColor.parseColor("#1F4E79").let {
                    androidx.compose.ui.graphics.Color(it)
                }), contentAlignment = Alignment.Center) {
                    Text("V", color = ve.onPrimary, style = VeText.body(FontWeight.W800))
                }
                Spacer(Modifier.width(10.dp))
                Column {
                    Text("ValoraVE", style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text("Constancia de compras", style = VeText.caption(), color = ve.mutedFg)
                }
                Spacer(Modifier.weight(1f))
                Text(scopeSel.label.uppercase(), color = ve.mutedFg,
                    style = VeText.caption(FontWeight.W700))
            }
            Spacer(Modifier.height(16.dp))
            LedgerLine("Compras", "${purchases.size}")
            LedgerLine("Total USD", fmtUSD(totalUSD))
            LedgerLine("Total Bs ponderado", "${fmtNum(totalBS, 2)} Bs")
            Spacer(Modifier.height(10.dp))
            VeEyebrow("Gastos por tienda")
            for (s in stores) {
                LedgerLine(s.store.ifEmpty { "Sin tienda" }, fmtUSD(s.totalUSD))
            }
            Spacer(Modifier.height(14.dp))
            Text("Generado ${fmtDate(java.time.LocalDateTime.now())} · ValoraVE $K_APP_VERSION",
                color = ve.faint, style = VeText.caption())
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            VeBtn("Compartir o guardar…", modifier = Modifier.weight(1f),
                icon = { VeIcon("share2", size = 15.dp, tint = ve.onPrimary) },
                onClick = { exportSheet = true })
            VeBtn("Imprimir", kind = VeBtnKind.SECONDARY,
                modifier = Modifier.weight(1f),
                icon = { VeIcon("printer", size = 15.dp, tint = ve.fg) },
                onClick = { exportSheet = true })
        }
        Spacer(Modifier.height(30.dp))
    }

    if (exportSheet) {
        VeSheet(onDismiss = { exportSheet = false },
            title = "Exportar constancia") {
            for ((title, hint, kindIdx) in listOf(
                Triple("Texto", "Resumen legible para pegar donde quieras", 0),
                Triple("Imagen PNG", "PNG de la constancia (1080×1350, 4:5) para redes o chat", 1),
                Triple("PDF", "Documento A4 con encabezado, tabla y numeración de página", 2),
            )) {
                Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                    .background(ve.muted).clickable {
                        exportSheet = false
                        scope.launch(Dispatchers.IO) {
                            val file = when (title) {
                                "Texto" -> {
                                    val txt = "Constancia ${scopeSel.label} · $label — ValoraVE\n\n" +
                                        "Compras: ${purchases.size}\n" +
                                        "Total USD: ${fmtUSD(totalUSD)}\n" +
                                        "Total Bs ponderado: ${fmtNum(totalBS, 2)} Bs"
                                    Sharing.downloadText(
                                        context, "constancia-valorave.txt", txt)
                                }
                                "Imagen PNG" -> {
                                    val bmp = constanciaBmp(purchases.size, totalUSD, totalBS, stores, label, scopeSel.label)
                                    val dir = File(context.cacheDir, "shared").apply { mkdirs() }
                                    val f = File(dir, "constancia-${scopeSel.name.lowercase()}-valorave.png")
                                    f.outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
                                    f
                                }
                                else -> constanciaPdf(context, purchases.size, totalUSD, stores, label, scopeSel)
                            }
                            withContext(Dispatchers.Main) {
                                file?.let {
                                    Sharing.shareFile(context, it,
                                        if (title == "PDF") "application/pdf" else if (title == "Texto") "text/plain" else "image/png")
                                } ?: toast(context, "No se pudo generar")
                            }
                        }
                    }.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(title, style = VeText.body(FontWeight.W700), color = ve.fg)
                        Text(hint, color = ve.mutedFg, style = VeText.caption())
                    }
                    VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
                }
                Spacer(Modifier.height(8.dp))
            }
        }
    }
}

private fun periodLabel(scope: Scope, anchor: LocalDate): String {
    val from = anchor.minusMonths((scope.months - 1).toLong()).withDayOfMonth(1)
    val f = "${K_MESES[from.monthValue - 1].take(3)} ${from.year}"
    return if (scope.months == 1) f else "$f — ${K_MESES[anchor.monthValue - 1].take(3)} ${anchor.year}"
}

@Composable
private fun LedgerLine(left: String, right: String) {
    val ve = veTheme()
    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(left, color = ve.fg, style = VeText.body(), modifier = Modifier.weight(0.55f, fill = false))
        Box(Modifier.weight(1f).padding(horizontal = 6.dp).height(1.dp)
            .background(ve.border.copy(alpha = 0.7f)))
        Text(right, color = ve.fg, style = VeText.tabularBody(FontWeight.W700))
    }
}

private fun font(context: android.content.Context, bold: Boolean): Typeface =
    ResourcesCompat.getFont(context, if (bold) R.font.inter_bold else R.font.inter_regular) ?: Typeface.SANS_SERIF

private fun constanciaBmp(n: Int, totalUSD: Double, totalBS: Double,
                          stores: List<StoreStat>,
                          label: String, scope: String): Bitmap {
    val w = 1080; val h = 1350
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    c.drawColor(GColor.parseColor("#F7F9FC"))
    val fg = GColor.parseColor("#111827")
    val muted = GColor.parseColor("#5C6B80")
    fun text(s: String, x: Float, y: Float, size: Float, color: Int, bold: Boolean,
             align: Paint.Align = Paint.Align.LEFT) {
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color; this.textSize = size
            typeface = Typeface.create(Typeface.SANS_SERIF, if (bold) Typeface.BOLD else Typeface.NORMAL)
            textAlign = align
        }
        c.drawText(s, x, y, p)
    }
    // marca
    text("ValoraVE · Constancia de compras", 72f, 120f, 44f, fg, true)
    text("CONSTANCIA · ${scope.uppercase()}", 72f, 170f, 30f, muted, false)
    text("Período: $label", 72f, 240f, 36f, fg, false)
    var y = 380f
    fun line(l: String, r: String) {
        text(l, 72f, y, 38f, fg, false)
        text(r, w - 72f, y, 38f, fg, true, Paint.Align.RIGHT)
        y += 80f
    }
    line("Compras", "$n")
    line("Total USD", fmtUSD(totalUSD))
    line("Total Bs ponderado", "${fmtNum(totalBS, 2)} Bs")
    y += 40f
    text("Gastos por tienda", 72f, y, 36f, fg, true); y += 70f
    for (s in stores) {
        line(s.store.ifEmpty { "Sin tienda" }, fmtUSD(s.totalUSD))
    }
    text("Generado ${fmtDate(java.time.LocalDateTime.now())} · ValoraVE $K_APP_VERSION",
        72f, h - 60f, 28f, muted, false)
    return bmp
}

private fun constanciaPdf(context: android.content.Context, n: Int, totalUSD: Double,
                          stores: List<StoreStat>,
                          label: String, scope: Scope): File? {
    return try {
        val doc = PdfDocument()
        val pageInfo = PdfDocument.PageInfo.Builder(595, 842, 1).create()
        val page = doc.startPage(pageInfo)
        val c = page.canvas
        val fg = GColor.parseColor("#111827")
        val muted = GColor.parseColor("#5C6B80")
        fun text(s: String, x: Float, y: Float, size: Float, color: Int, bold: Boolean) {
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color; this.textSize = size
                typeface = Typeface.create(Typeface.SANS_SERIF, if (bold) Typeface.BOLD else Typeface.NORMAL)
            }
            c.drawText(s, x, y, p)
        }
        // header
        c.drawRoundRect(44f, 44f, 84f, 84f, 10f, 10f,
            Paint().apply { color = GColor.parseColor("#1F4E79") })
        text("V", 58f, 74f, 28f, GColor.WHITE, true)
        text("ValoraVE", 98f, 64f, 20f, fg, true)
        text("CONSTANCIA · ${scope.name.uppercase()}", 98f, 84f, 12f, muted, false)
        // cuerpo
        text("Constancia de compras", 44f, 140f, 24f, fg, true)
        text("Período: $label", 44f, 164f, 14f, muted, false)
        var y = 210f
        fun box(x: Float, w: Float, t: String, v: String) {
            c.drawRoundRect(x, y, x + w, y + 64f, 6f, 6f,
                Paint().apply { color = GColor.parseColor("#F4F6FB") })
            text(t, x + 12f, y + 24f, 11f, muted, false)
            text(v, x + 12f, y + 50f, 18f, fg, true)
        }
        val bw = (595 - 88 - 24f) / 3
        box(44f, bw, "COMPRAS", "$n")
        box(44f + bw + 12f, bw, "TOTAL USD", fmtUSD(totalUSD))
        box(44f + (bw + 12f) * 2, bw, "TOTAL BS", "—")
        y += 100f
        text("Gastos por tienda", 44f, y, 16f, fg, true); y += 26f
        val line = Paint().apply { color = GColor.parseColor("#D5DEE9"); strokeWidth = 1f }
        for (s in stores) {
            c.drawLine(44f, y - 4f, 551f, y - 4f, line)
            text(s.store.ifEmpty { "Sin tienda" }, 44f, y + 14f, 12f, fg, false)
            text(fmtUSD(s.totalUSD), 447f, y + 14f, 12f, fg, true)
            y += 30f
        }
        if (stores.isEmpty()) text("Sin compras en este período.", 44f, y + 4f, 12f, muted, false)
        // footer
        c.drawLine(44f, 790f, 551f, 790f, line)
        text("Generado ${fmtDate(java.time.LocalDateTime.now())} · ValoraVE $K_APP_VERSION",
            44f, 808f, 10f, muted, false)
        text("Página 1", 500f, 808f, 10f, muted, false)
        doc.finishPage(page)
        val f = File(context.cacheDir, "constancia-valorave.pdf")
        f.outputStream().use { doc.writeTo(it) }
        doc.close()
        // mover a cache/shared para compartir
        val dir = File(context.cacheDir, "shared").apply { mkdirs() }
        val out = File(dir, "constancia-valorave.pdf")
        out.writeBytes(f.readBytes())
        out
    } catch (_: Exception) { null }
}
