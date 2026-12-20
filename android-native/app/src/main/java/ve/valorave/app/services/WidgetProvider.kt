package ve.valorave.app.services

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews
import ve.valorave.app.R
import ve.valorave.app.core.fmtNum
import ve.valorave.app.data.SettingsStore
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter

// ─── Widget Dólar BCV 4×1 (port del BcvWidgetProvider Flutter) ──────────────

class BcvWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val v = SettingsStore.widgetValues(context)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_bcv)
            views.setTextViewText(R.id.widget_rate, v.rate)
            views.setTextViewText(R.id.widget_usdt, "USDT ${v.usdt}")
            views.setTextViewText(R.id.widget_updated, v.updated)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    companion object {
        /** Actualiza todos los widgets con la última tasa. */
        fun updateAll(context: Context, bcv: Double?, usdt: Double?) {
            val rate = if (bcv != null && bcv > 0) fmtNum(bcv, 2) else "—"
            val usdtS = if (usdt != null && usdt > 0) fmtNum(usdt, 2) else "—"
            val updated = LocalDateTime.now().format(DateTimeFormatter.ofPattern("H:mm"))
            SettingsStore.setWidgetValues(context, rate, usdtS, updated)
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, BcvWidgetProvider::class.java))
            if (ids.isNotEmpty()) {
                for (id in ids) {
                    val views = RemoteViews(context.packageName, R.layout.widget_bcv)
                    views.setTextViewText(R.id.widget_rate, rate)
                    views.setTextViewText(R.id.widget_usdt, "USDT $usdtS")
                    views.setTextViewText(R.id.widget_updated, updated)
                    mgr.updateAppWidget(id, views)
                }
            }
        }
    }
}

object WidgetService {
    /** Se llama tras cada fetch OK (mismo contrato que el Flutter). */
    fun updateBcv(context: Context, bcv: Double?, usdt: Double?) {
        BcvWidgetProvider.updateAll(context, bcv, usdt)
    }
}
