package ve.valorave.app.ui.actualizaciones

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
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
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.toast
import ve.valorave.app.services.ApkInstaller
import ve.valorave.app.data.GitHubReleases
import ve.valorave.app.core.K_APP_VERSION
import ve.valorave.app.data.ReleaseInfo
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeBtnSize
import ve.valorave.app.ui.kit.VeCard
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.data.VersionTriple
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.compose.foundation.layout.navigationBarsPadding

// ─── Actualizaciones (actualizaciones_screen.dart) ──────────────────────────

@Composable
fun ActualizacionesScreen(nav: NavHostController) {
    val ve = veTheme()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var releases by remember { mutableStateOf<List<ReleaseInfo>?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var downloading by remember { mutableStateOf<Pair<ReleaseInfo, Int>?>(null) } // release, progreso
    var permDialog by remember { mutableStateOf(false) }

    val installed = VersionTriple.tryParse(K_APP_VERSION)

    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            val r = GitHubReleases.fetchReleases()
            releases = r.releases
            error = r.error
        }
    }

    // Última Release legible con APK
    val latest = releases?.firstOrNull { rel ->
        rel.version != null && rel.adjuntos.any { it.esApk }
    }

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Spacer(Modifier.width(10.dp))
            Column {
                Text("MÁS", color = ve.mutedFg, style = VeText.caption(FontWeight.W600))
                Text("Actualizaciones", style = VeText.display(FontWeight.W600), color = ve.fg)
            }
        }

        // TU VERSIÓN
        VeCard {
            VeEyebrow("Tu versión")
            Text("ValoraVE ${installed?.bonito ?: K_APP_VERSION}", style = VeText.title(FontWeight.W700), color = ve.fg)
            Text("$K_APP_VERSION · instalada desde el canal dev", color = ve.mutedFg, style = VeText.caption())
            Spacer(Modifier.height(8.dp))
            Text("Cada ronda de trabajo termina en un APK firmado publicado en las Releases de GitHub.",
                color = ve.mutedFg, style = VeText.body())
        }

        when {
            releases == null && error == null -> Text("Buscando en GitHub…", color = ve.mutedFg, style = VeText.body())
            error != null -> {
                VeCard {
                    Text("No se pudo comprobar", style = VeText.title(FontWeight.W700), color = ve.fg)
                    Text(error ?: "", color = ve.mutedFg, style = VeText.caption())
                    Spacer(Modifier.height(10.dp))
                    VeBtn("Reintentar", kind = VeBtnKind.SECONDARY, onClick = {
                        error = null
                        scope.launch(Dispatchers.IO) {
                            val r = GitHubReleases.fetchReleases()
                            releases = r.releases
                            error = r.error
                        }
                    })
                }
            }
            releases?.isEmpty() == true -> {
                VeCard {
                    Text("Aún no hay Releases legibles", style = VeText.body(FontWeight.W700), color = ve.fg)
                    Spacer(Modifier.height(10.dp))
                    VeBtn("Ver Releases en GitHub", onClick = {
                        context.startActivity(Intent(Intent.ACTION_VIEW,
                            Uri.parse("https://github.com/isaac4722/Valora-VE/releases"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    })
                }
            }
            else -> {
                if (latest == null || installed == null || !latest.version!!.esPosteriorA(installed)) {
                    VeCard {
                        Text("Estás al día", style = VeText.title(FontWeight.W700), color = ve.fg)
                        Text("La Release más reciente del canal es ${latest?.version?.bonito ?: "—"}, igual o anterior a tu build.",
                            color = ve.mutedFg, style = VeText.body())
                    }
                } else {
                    VeCard {
                        Text("Hay una actualización", style = VeText.title(FontWeight.W800), color = ve.fg)
                        Text("v${latest.version.bonito} · publicada el ${fmtPub(latest)}",
                            color = ve.mutedFg, style = VeText.body())
                        Spacer(Modifier.height(10.dp))
                        VeEyebrow("Qué trae")
                        Text(latest.notas.replace("#", "").replace("*", "")
                            .take(900),
                            color = ve.mutedFg, style = VeText.body())
                        Spacer(Modifier.height(14.dp))
                        VeEyebrow("Descargar e instalar")
                        val abis = listOf(
                            "arm64-v8a" to "Teléfonos modernos · arm64-v8a",
                            "universal" to "Todo-en-uno · universal",
                            "armeabi-v7a" to "Androids viejos · armeabi-v7a",
                            "x86_64" to "Emuladores e Intel · x86_64",
                        )
                        for ((abi, label) in abis) {
                            val asset = latest.adjuntos.firstOrNull { it.abi == abi }
                            if (asset == null) continue
                            Row(Modifier.fillMaxWidth().padding(vertical = 5.dp),
                                verticalAlignment = Alignment.CenterVertically) {
                                Text(label, style = VeText.body(), color = ve.fg,
                                    modifier = Modifier.weight(1f))
                                Text(asset.tamano, color = ve.faint, style = VeText.caption())
                                Spacer(Modifier.width(8.dp))
                                val dl = downloading
                                if (dl != null && dl.first.tag == latest.tag) {
                                    Box(Modifier.width(120.dp)) {
                                        LinearProgressIndicator(
                                            progress = { dl.second / 100f },
                                            modifier = Modifier.fillMaxWidth().height(6.dp),
                                            color = ve.primary, trackColor = ve.muted)
                                        Text("${dl.second}%", color = ve.faint,
                                            style = VeText.caption())
                                    }
                                } else {
                                    VeBtn("Descargar", size = VeBtnSize.SM,
                                        onClick = {
                                            scope.launch(Dispatchers.IO) {
                                                val apk = ApkInstaller.download(
                                                    context, asset.url, asset.nombre) { pct ->
                                                    downloading = latest to pct
                                                }
                                                withContext(Dispatchers.Main) {
                                                    downloading = null
                                                    if (apk == null) {
                                                        toast(context, "No se pudo descargar")
                                                    } else if (ApkInstaller.puedeInstalar(context)) {
                                                        ApkInstaller.instalar(context, apk)
                                                    } else {
                                                        permDialog = true
                                                    }
                                                }
                                            }
                                        })
                                }
                            }
                        }
                        Spacer(Modifier.height(8.dp))
                        VeBtn("Abrir en GitHub", kind = VeBtnKind.GHOST,
                            onClick = {
                                context.startActivity(Intent(Intent.ACTION_VIEW,
                                    Uri.parse(latest.paginaUrl)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            })
                        Text("La consulta es anónima: GitHub solo ve la IP.", color = ve.faint,
                            style = VeText.caption())
                    }
                }
                // Releases recientes
                VeCard {
                    VeEyebrow("Releases recientes")
                    for (r in releases.orEmpty().take(5)) {
                        Row(Modifier.fillMaxWidth().padding(vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(r.version?.bonito ?: r.tag, style = VeText.body(FontWeight.W700), color = ve.fg)
                                Text(r.titulo, color = ve.faint, style = VeText.caption(),
                                    maxLines = 1, overflow = TextOverflow.Ellipsis)
                            }
                            Text("${r.adjuntos.size} APK", color = ve.faint, style = VeText.caption())
                        }
                    }
                }
            }
        }
        Spacer(Modifier.height(40.dp))
    }

    if (permDialog) {
        VeSheet(onDismiss = { permDialog = false },
            title = "Instalar apps desconocidas",
            footer = {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    VeBtn("Después", kind = VeBtnKind.GHOST,
                        modifier = Modifier.weight(1f), onClick = { permDialog = false })
                    VeBtn("Abrir ajustes", modifier = Modifier.weight(1f), onClick = {
                        permDialog = false
                        context.startActivity(Intent(
                            android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:${context.packageName}"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    })
                }
            }) {
            Text("Un permiso, una sola vez", style = VeText.body(FontWeight.W700), color = ve.fg)
            Spacer(Modifier.height(6.dp))
            Text("Android pide autorizar a ValoraVE para instalar APK. Se concede una vez en Ajustes del sistema.",
                color = ve.mutedFg, style = VeText.body())
        }
    }
}

private fun fmtPub(r: ReleaseInfo): String {
    r.publicada ?: return "—"
    return "${r.publicada.dayOfMonth}/${r.publicada.monthValue}/${r.publicada.year}"
}
