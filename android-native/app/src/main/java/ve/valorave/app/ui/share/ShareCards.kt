package ve.valorave.app.ui.share

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color as GColor
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.BitmapDrawable
import androidx.core.content.res.ResourcesCompat
import ve.valorave.app.R
import ve.valorave.app.core.fmtNum
import java.io.File
import java.time.LocalDateTime
import ve.valorave.app.core.Currency
import ve.valorave.app.core.PayAccountKind
import ve.valorave.app.core.PayAccount
import ve.valorave.app.ui.share.Qr
import ve.valorave.app.ui.converter.ShareFormat

// ─── Tarjetas PNG para compartir (port de share_card.dart) ──────────────────

object ShareCards {

    private fun inter(context: Context, style: Int): Typeface? =
        ResourcesCompat.getFont(context, style)

    private fun font(context: Context, bold: Boolean): Typeface {
        val id = if (bold) R.font.inter_bold else R.font.inter_regular
        return inter(context, id) ?: Typeface.SANS_SERIF
    }

    private fun grotesk(context: Context): Typeface =
        inter(context, R.font.space_grotesk_bold) ?: Typeface.SANS_SERIF

    private data class Palette(
        val bg: Int = GColor.parseColor("#0B0F17"),
        val card: Int = GColor.parseColor("#111827"),
        val border: Int = GColor.parseColor("#2A3850"),
        val fg: Int = GColor.parseColor("#E8EEF6"),
        val muted: Int = GColor.parseColor("#94A3B8"),
        val primary: Int = GColor.parseColor("#E8EEF6"),
        val pos: Int = GColor.parseColor("#3ECF9A"),
    )

    private fun drawBase(w: Int, h: Int): Pair<Bitmap, Canvas> {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        canvas.drawColor(Palette().bg)
        return bmp to canvas
    }

    private fun roundRect(canvas: Canvas, left: Float, top: Float, right: Float,
                          bottom: Float, r: Float, fill: Int, stroke: Int? = null) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = fill }
        canvas.drawRoundRect(left, top, right, bottom, r, r, paint)
        if (stroke != null) {
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 3f
            paint.color = stroke
            canvas.drawRoundRect(left, top, right, bottom, r, r, paint)
        }
    }

    private fun text(canvas: Canvas, s: String, x: Float, y: Float, size: Float,
                     color: Int, typeface: Typeface, align: Paint.Align = Paint.Align.LEFT,
                     spacing: Float? = null) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            this.textSize = size
            this.typeface = typeface
            textAlign = align
            letterSpacing = spacing ?: 0f
        }
        canvas.drawText(s, x, y, paint)
    }

    /** Guarda a cache/shared y devuelve el archivo. */
    private fun save(context: Context, bmp: Bitmap, name: String): File {
        val dir = File(context.cacheDir, "shared").apply { mkdirs() }
        val f = File(dir, name)
        f.outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        return f
    }

    /** Tarjeta del conversor. */
    fun conversionCard(
        context: Context, from: Currency, to: Currency, amount: Double,
        result: String, rate: Double, fuente: String, fmt: ShareFormat,
    ): File? {
        val (bmp, canvas) = drawBase(fmt.w, fmt.h)
        val p = Palette()
        val m = fmt.w * 0.09f
        // Tarjeta central
        val cardH = fmt.h * 0.52f
        val top = (fmt.h - cardH) / 2
        roundRect(canvas, m, top, fmt.w - m, top + cardH, 44f, p.card, p.border)
        // Marca
        val r = fmt.w * 0.045f
        roundRect(canvas, m + 40f, top + 44f, m + 40f + r * 2, top + 44f + r * 2, r * 0.34f,
            GColor.parseColor("#1F4E79"))
        text(canvas, "V", m + 40f + r, top + 44f + r + r * 0.34f, r * 1.2f, GColor.WHITE,
            grotesk(context), Paint.Align.CENTER)
        text(canvas, "ValoraVE", m + 60f + r * 2, top + 52f + r, fmt.w * 0.038f, p.fg,
            font(context, true))
        // Cifra principal
        val big = "${fmtNum(amount, 2)} ${from.symbol}"
        text(canvas, big, m + 40f, top + cardH * 0.42f, fmt.w * 0.072f, p.fg, grotesk(context))
        text(canvas, "=", m + 40f, top + cardH * 0.62f, fmt.w * 0.06f, p.muted, grotesk(context))
        val res = "$result ${to.symbol}"
        text(canvas, res, m + 40f, top + cardH * 0.84f, fmt.w * 0.078f, p.pos, grotesk(context))
        // Fuente + tasa
        text(canvas, "1 ${from.code} = ${fmtNum(rate, if (rate >= 100) 2 else 4)} ${to.code} · $fuente",
            m + 40f, top + cardH - 40f, fmt.w * 0.028f, p.muted, font(context, false))
        // Pie
        text(canvas, "valora · tus números en Venezuela", fmt.w / 2f, fmt.h - m,
            fmt.w * 0.026f, p.muted, font(context, false), Paint.Align.CENTER)
        val name = "conversion-valorave-${if (fmt.h > fmt.w) "historia" else "chat"}.png"
        return save(context, bmp, name)
    }

    /** Tarjeta de datos de cobro (DATOS PARA COBRARTE + QR). */
    fun pagoMovilCard(context: Context, account: PayAccount, montoBs: Double, square: Boolean): File? {
        val size = 1080
        val (bmp, canvas) = drawBase(size, size)
        val p = Palette()
        val m = 72f
        roundRect(canvas, m, m, size - m, size - m, 44f, p.card, p.border)
        text(canvas, "DATOS PARA COBRARTE", m + 44f, m + 96f, 34f, p.muted,
            font(context, true), spacing = 0.08f)
        text(canvas, "${fmtNum(montoBs, 2)} Bs", m + 44f, m + 200f, 76f, p.fg, grotesk(context))
        var y = m + 280f
        for ((l, v) in account.dataLines) {
            text(canvas, "$l:", m + 44f, y, 34f, p.muted, font(context, false))
            text(canvas, v, m + 44f, y + 46f, 40f, p.fg, font(context, true))
            y += 110f
        }
        // QR con los datos (ZXing)
        val qrData = pagoQrPayload(account, montoBs)
        try {
            val qr = Qr.bitmap(qrData, 420)
            qr?.let {
                canvas.drawBitmap(it, null,
                    android.graphics.RectF(size - 72f - 380f - 72f, size - 72f - 380f - 60f,
                        size - 72f - 72f, size - 72f - 60f), null)
            }
        } catch (_: Exception) { }
        text(canvas, "Escanea el QR para copiar los datos", m + 44f, size - m - 60f, 28f,
            p.muted, font(context, false))
        text(canvas, "ValoraVE", size - m - 44f, m + 96f, 34f, p.muted,
            font(context, true), Paint.Align.RIGHT)
        return save(context, bmp, "cuenta-valorave-1080.png")
    }

    private fun pagoQrPayload(account: PayAccount, montoBs: Double): String =
        pagoMovilMessageOf(account, montoBs)

    private fun pagoMovilMessageOf(account: PayAccount, montoBs: Double): String {
        val titulo = if (account.kind == PayAccountKind.TRANSFERENCIA) "Transferencia" else "Pago Móvil"
        val lines = account.dataLines.joinToString("\n") { (l, v) -> "$l: $v" }
        return "$titulo · ${fmtNum(montoBs, 2)} Bs" + if (lines.isEmpty()) "" else "\n$lines"
    }
}

/** QR con ZXing (port de qr_flutter). */
object Qr {
    fun bitmap(content: String, size: Int): Bitmap? {
        return try {
            val hints = mapOf(
                com.google.zxing.EncodeHintType.MARGIN to 1,
                com.google.zxing.EncodeHintType.CHARACTER_SET to "UTF-8",
            )
            val matrix = com.google.zxing.qrcode.QRCodeWriter()
                .encode(content, com.google.zxing.BarcodeFormat.QR_CODE, size, size, hints)
            val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            for (x in 0 until size) {
                for (y in 0 until size) {
                    bmp.setPixel(x, y, if (matrix[x, y]) GColor.BLACK else GColor.WHITE)
                }
            }
            bmp
        } catch (_: Exception) { null }
    }
}
