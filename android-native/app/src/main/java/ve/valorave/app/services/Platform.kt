package ve.valorave.app.services

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.content.FileProvider
import java.io.File
import ve.valorave.app.data.Http

// ─── Port de sharing.dart + ticket_files_vm.dart + photo_compress.dart ──────

object Sharing {

    /** Comparte un archivo (PNG/PDF/CSV) vía FileProvider. */
    fun shareFile(context: Context, file: File, mime: String, title: String = "ValoraVE") {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(Intent.createChooser(intent, title).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        })
    }

    /** Descarga de texto (BOM + directorio público de la app). */
    fun downloadText(context: Context, filename: String, content: String): File? {
        return try {
            val dir = File(context.getExternalFilesDir(null), "ValoraVE")
            dir.mkdirs()
            val file = File(dir, filename)
            file.writeText("﻿$content")
            file
        } catch (_: Exception) { null }
    }
}

object TicketFiles {

    private const val MAX_LEGACY = 12 * 1024 * 1024 // 12 MB

    fun ticketsDir(context: Context): File =
        File(context.filesDir, "tickets").apply { mkdirs() }

    private var seq = 0L

    /** Foto nueva de ticket: t-<microsegundos>-<seq>.jpg */
    fun newTicketFile(context: Context): File {
        seq += 1
        return File(ticketsDir(context), "t-${System.currentTimeMillis() * 1000}-$seq.jpg")
    }

    /** Guarda los bytes y devuelve la ruta RELATIVA guardada. */
    fun saveTicket(context: Context, bytes: ByteArray): String? {
        if (bytes.isEmpty() || bytes.size > MAX_LEGACY) return null
        return try {
            val f = newTicketFile(context)
            f.writeBytes(bytes)
            "tickets/${f.name}"
        } catch (_: Exception) { null }
    }

    /** Resuelve la ruta relativa legítima (^tickets/[A-Za-z0-9._-]+\.jpg$). */
    fun resolve(context: Context, rel: String?): File? {
        if (rel == null) return null
        if (!Regex("^tickets/[A-Za-z0-9._-]+\\.jpg$").matches(rel)) return null
        val f = File(context.filesDir, rel)
        return if (f.exists()) f else null
    }

    fun delete(context: Context, rel: String?) {
        resolve(context, rel)?.delete()
    }

    /** Compresión de tickets viejos (>30 días, JPEG q60 máx 1024, solo si reduce >20 %). */
    fun compressOldTickets(context: Context) {
        val dir = ticketsDir(context)
        val cutoff = System.currentTimeMillis() - 30L * 24 * 3600 * 1000
        val files = dir.listFiles() ?: return
        for (f in files) {
            if (f.lastModified() > cutoff) continue
            try {
                val opts = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
                android.graphics.BitmapFactory.decodeFile(f.absolutePath, opts)
                var scale = 1
                var w = opts.outWidth; var h = opts.outHeight
                while (w / 2 >= 1024 || h / 2 >= 1024) { scale *= 2; w /= 2; h /= 2 }
                val bmp = android.graphics.BitmapFactory.decodeFile(f.absolutePath,
                    android.graphics.BitmapFactory.Options().apply { inSampleSize = scale })
                    ?: continue
                val tmp = File(dir, f.name + ".tmp")
                tmp.outputStream().use { bmp.compress(android.graphics.Bitmap.CompressFormat.JPEG, 60, it) }
                if (tmp.length() in 1 until (f.length() * 4) / 5) {
                    f.delete()
                    tmp.renameTo(f)
                } else {
                    tmp.delete()
                }
                bmp.recycle()
            } catch (_: Exception) { }
        }
    }
}

object ApkInstaller {

    private fun updateDir(context: Context): File =
        File(context.cacheDir, "valora_update").apply { mkdirs() }

    /** ¿Puede instalar apps desconocidas? (Android 8+) */
    fun puedeInstalar(context: Context): Boolean =
        Build.VERSION.SDK_INT < 26 || context.packageManager.canRequestPackageInstalls()

    /** Instala el APK del cache vía FileProvider autoridad .instalador. */
    fun instalar(context: Context, apk: File) {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.instalador", apk)
        val intent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
            data = uri
            putExtra(Intent.EXTRA_RETURN_RESULT, true)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    /** Descarga con progreso al cache del instalador. */
    fun download(context: Context, url: String, filename: String,
                 onProgress: (Int) -> Unit): File? {
        return try {
            val client = Http.client.newBuilder()
                .callTimeout(0, java.util.concurrent.TimeUnit.MILLISECONDS)
                .build()
            val req = okhttp3.Request.Builder().url(url)
                .header("User-Agent", "ValoraVE/18 (Android)")
                .build()
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return null
                val body = resp.body ?: return null
                val total = body.contentLength()
                val file = File(updateDir(context), filename)
                file.outputStream().use { out ->
                    val input = body.byteStream()
                    val buf = ByteArray(64 * 1024)
                    var read: Int
                    var acc = 0L
                    while (input.read(buf).also { read = it } > 0) {
                        out.write(buf, 0, read)
                        acc += read
                        if (total > 0) onProgress(((acc * 100) / total).toInt())
                    }
                }
                file
            }
        } catch (_: Exception) { null }
    }
}
