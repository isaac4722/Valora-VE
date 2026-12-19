package ve.valorave.app.services

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import ve.valorave.app.MainActivity
import ve.valorave.app.R

// ─── Port de lib/services/notifications.dart — 5 canales locales ────────────

object NotificationsService {

    const val CH_RATE_ALERTS = "rate_alerts"
    const val CH_PRICE_TARGETS = "price_targets"
    const val CH_REMINDERS = "reminders"
    const val CH_ROOM_ACTIVITY = "room_activity"
    const val CH_DEFAULT = "default"

    const val REMINDER_ID = 1001

    /** Ruta por payload de notificación (v36 F11). */
    fun routeForPayload(payload: String?): String? = when (payload) {
        "valorave-spike", "valorave-daily", "valorave-gap" -> "/tasas"
        "valorave-target", "valorave-threshold", "valorave-reminder" -> "/productos"
        "valorave-test" -> "/ajustes"
        else -> null
    }

    fun init(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        fun channel(id: String, name: String, importance: Int) {
            nm.createNotificationChannel(NotificationChannel(id, name, importance))
        }
        channel(CH_RATE_ALERTS, "Alertas de tasa", NotificationManager.IMPORTANCE_HIGH)
        channel(CH_PRICE_TARGETS, "Metas de precio", NotificationManager.IMPORTANCE_HIGH)
        channel(CH_REMINDERS, "Recordatorios", NotificationManager.IMPORTANCE_DEFAULT)
        channel(CH_ROOM_ACTIVITY, "Sala en vivo", NotificationManager.IMPORTANCE_HIGH)
        channel(CH_DEFAULT, "General", NotificationManager.IMPORTANCE_DEFAULT)
    }

    fun hasPermission(context: Context): Boolean =
        Build.VERSION.SDK_INT < 33 ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    /** show() con tag = 'valorave-<kind>'; id = tag.hashCode(). */
    fun show(
        context: Context,
        channelId: String,
        title: String,
        body: String,
        tag: String,
        silent: Boolean = false,
    ) {
        if (!hasPermission(context)) return
        val intent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = android.net.Uri.parse(routeForPayload(tag)?.let { "valorave://ruta$it" } ?: "valorave://ruta/")
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pi = PendingIntent.getActivity(
            context, tag.hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notif = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.ic_stat_valorave)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(pi)
            .setAutoCancel(true)
            .setSilent(silent)
            .build()
        try {
            NotificationManagerCompat.from(context).notify(tag, tag.hashCode(), notif)
        } catch (_: SecurityException) { }
    }

    /** Recordatorio diario exacto (id fijo 1001). */
    fun showReminder(context: Context) {
        show(context, CH_REMINDERS,
            "¿Ya registraste los precios de hoy?",
            "Un minuto en Productos mantiene tu libro al día (y tus metas de precio útiles).",
            "valorave-reminder")
    }

    fun cancelReminder(context: Context) {
        NotificationManagerCompat.from(context).cancel(REMINDER_ID)
    }
}
