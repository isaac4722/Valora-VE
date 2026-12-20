package ve.valorave.app.ui.settings

import android.content.Intent
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.foundation.lazy.LazyColumn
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
import androidx.navigation.NavHostController
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import ve.valorave.app.core.fmtNum
import ve.valorave.app.core.fmtRate
import ve.valorave.app.core.parseLocaleNum
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.toast
import java.time.LocalDateTime
import ve.valorave.app.data.AppStore
import ve.valorave.app.ui.rates.AvgPointsSheet
import ve.valorave.app.data.Backup
import ve.valorave.app.data.Board
import ve.valorave.app.ui.lista.ConfirmSheet
import ve.valorave.app.core.Country
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.K_APP_VERSION
import ve.valorave.app.core.K_APP_VERSION_VISIBLE
import ve.valorave.app.ui.rates.ManualRateEditor
import ve.valorave.app.services.NotificationsService
import ve.valorave.app.core.RateModule
import ve.valorave.app.ui.rates.RateSheet
import ve.valorave.app.core.RateSource
import ve.valorave.app.services.Sharing
import ve.valorave.app.core.SourceCategory
import ve.valorave.app.state.ThemeMode
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeBtnSize
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeDivider
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.VeToggle
import ve.valorave.app.services.WorkService
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import ve.valorave.app.ui.kit.navigationBarHeight

// ─── Ajustes (settings_screen.dart + settings_*.dart) ────────────────────────

@Composable
fun SettingsScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val state by store.state.collectAsStateWithLifecycle()
    val themeMode by graph.theme.mode.collectAsStateWithLifecycle()
    val dynamicColor by graph.theme.dynamicColor.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val s = state.data.settings

    var manualEdit by remember { mutableStateOf<Currency?>(null) }
    var avgEdit by remember { mutableStateOf(false) }
    var newRate by remember { mutableStateOf(false) }
    var targetEdit by remember { mutableStateOf(false) }
    var sseEdit by remember { mutableStateOf(false) }
    var sseUrl by remember { mutableStateOf(s.sseUrl) }
    var diagnostico by remember { mutableStateOf<List<Pair<String, String>>?>(null) }
    var importMerge by remember { mutableStateOf(false) }
    var confirmReset by remember { mutableStateOf(false) }
    var moduleSheet by remember { mutableStateOf<RateModule?>(null) }

    LazyColumn(
        Modifier.fillMaxWidth(),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(
            start = 20.dp, end = 20.dp, top = statusBarHeight() + 8.dp,
            bottom = navigationBarHeight() + 24.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text("MÁS", color = ve.mutedFg, style = VeText.caption(FontWeight.W600))
                Text("Ajustes", style = VeText.display(FontWeight.W600), color = ve.fg)
            }
        }

        }
        item {
        Group("Básico", "Tasas y fuentes") {
            // Fuente por divisa del foco
            for (c in Currency.focus.filter { it != Currency.USD }) {
                val srcId = store.sourceFor(c)
                val src = RateSource.of(srcId)
                VeDivider()
                Row(Modifier.fillMaxWidth().clickable {
                    // Cambia la fuente global de la divisa (hoja plana)
                    nextSource(store, c)
                }.padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(c.code, color = ve.fg, style = VeText.body(FontWeight.W700))
                    Spacer(Modifier.width(8.dp))
                    Text("Activa: ${src?.shortLabel ?: srcId}",
                        color = RateSheet.toneOf(src?.category),
                        style = VeText.body(FontWeight.W800), modifier = Modifier.weight(1f))
                    VeIcon("chevronDown", size = 14.dp, tint = ve.mutedFg)
                }
            }
            VeDivider()
            Row(Modifier.fillMaxWidth().clickable { moduleSheet = RateModule.CONVERTER }
                .padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Fuente por módulo", color = ve.fg, style = VeText.body(FontWeight.W600),
                    modifier = Modifier.weight(1f))
                VeIcon("tune", size = 15.dp, tint = ve.mutedFg)
            }
            VeDivider()
            Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("Refresco automático de tasas", style = VeText.body(FontWeight.W600), color = ve.fg)
                    Text("Consulta las tasas al abrir la app", color = ve.faint, style = VeText.caption())
                }
                VeToggle(s.autoRefresh, { store.setAutoRefresh(it) })
            }
            VeDivider()
            Row(Modifier.fillMaxWidth().clickable { avgEdit = true }.padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Text("Puntos del Promedio", style = VeText.body(FontWeight.W600),
                    color = ve.fg, modifier = Modifier.weight(1f))
                Text(s.avgPoints.size.toString(), color = ve.faint, style = VeText.caption())
                VeIcon("pencil", size = 14.dp, tint = ve.mutedFg)
            }
            // Tasas manuales
            for (cur in listOf(Currency.VES, Currency.COP, Currency.BRL, Currency.MXN)) {
                val id = "${cur.code.lowercase()}-manual"
                val v = state.data.manualRates[id]
                VeDivider()
                Row(Modifier.fillMaxWidth().clickable { manualEdit = cur }
                    .padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Tasa manual ${cur.code}", style = VeText.body(FontWeight.W600),
                        color = ve.fg, modifier = Modifier.weight(1f))
                    Text(if (v != null && v > 0) "1 USD = ${fmtRate(v)} ${cur.code}" else "sin definir",
                        color = ve.faint, style = VeText.caption())
                    VeIcon("pencil", size = 14.dp, tint = ve.mutedFg)
                }
            }
            // Tus tasas
            VeDivider()
            Row(Modifier.fillMaxWidth().clickable { newRate = true }.padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Text("Tus tasas", style = VeText.body(FontWeight.W600), color = ve.fg,
                    modifier = Modifier.weight(1f))
                VeIcon("plus", size = 15.dp, tint = ve.mutedFg)
            }
            for (r in state.data.customRates) {
                Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(r.name, color = RateSheet.toneOf(SourceCategory.MANUAL),
                        style = VeText.body(FontWeight.W700), modifier = Modifier.weight(1f))
                    Text("${fmtNum(r.bsPerUsd, 2)} Bs", color = ve.fg,
                        style = VeText.tabularBody(FontWeight.W600))
                    Spacer(Modifier.width(10.dp))
                    Box(Modifier.size(30.dp).clip(RoundedCornerShape(15.dp))
                        .clickable { store.removeCustomRate(r.id) }, contentAlignment = Alignment.Center) {
                        VeIcon("trash2", size = 14.dp, tint = ve.faint)
                    }
                }
            }
            Text("También aparecen en Tasas, junto al Dólar BCV y la referencia USDT.",
                color = ve.faint, style = VeText.caption())
        }
        }
        item {
        Group("Alertas", "Alertas") {
            val alerts = graph.alerts
            var perm by remember { mutableStateOf(
                NotificationsService.hasPermission(context)) }
            val permLauncher = androidx.activity.compose.rememberLauncherForActivityResult(
                androidx.activity.result.contract.ActivityResultContracts.RequestPermission()) {
                perm = it
            }
            Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Permiso de notificaciones", style = VeText.body(FontWeight.W600),
                    color = ve.fg, modifier = Modifier.weight(1f))
                Text(if (perm) "concedido" else "sin permiso", color = ve.faint, style = VeText.caption())
                if (!perm) {
                    VeBtn("Activar", kind = VeBtnKind.SECONDARY,
                        size = VeBtnSize.SM,
                        onClick = {
                            permLauncher.launch(android.Manifest.permission.POST_NOTIFICATIONS)
                        })
                }
            }
            VeDivider()
            ToggleRow("Picos de tasa",
                "Avisa cuando una tasa vigilada se mueva fuerte. 30 min entre avisos.",
                s.spikeAlerts) {
                store.setSpikeAlerts(it)
                if (it && !perm) permLauncher.launch(android.Manifest.permission.POST_NOTIFICATIONS)
            }
            if (s.spikeAlerts) {
                Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    for ((k, v) in listOf("Baja" to 3.0, "Media" to 2.0, "Alta" to 1.0)) {
                        VeChip("$k (${v.toString().replace(".", ",")} %)", selected = s.spikeThreshold == v,
                            onClick = { store.setSpikeThreshold(v) })
                    }
                }
            }
            VeDivider()
            ToggleRow("Meta de tasa del Dólar BCV",
                if (s.targetBcv != null) "Meta: ${fmtRate(s.targetBcv)} Bs/USD"
                else "Apagada. Avisa una vez al cruzar el precio.", s.targetBcv != null) { on ->
                if (on) targetEdit = true else store.setTargetBcv(null)
            }
            VeDivider()
            ToggleRow("Recordatorio diario de precios",
                "", alerts.reminderEnabled) { on ->
                alerts.reminderEnabled = on
                if (on) WorkService.scheduleDailyReminder(context)
            }
            if (alerts.reminderEnabled) {
                Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    for (h in listOf(7, 8, 9, 12, 19, 21)) {
                        VeChip("$h:00", selected = alerts.reminderHour == h,
                            onClick = {
                                alerts.reminderHour = h
                                WorkService.scheduleDailyReminder(context)
                            })
                    }
                }
            }
            VeDivider()
            SliderRow("Brecha Dólar BCV ↔ USDT >", alerts.gapThreshold, 5.0, 50.0) {
                alerts.setThreshold("gap", it)
            }
            SliderRow("Cambio diario >", alerts.dailyThreshold, 1.0, 15.0) {
                alerts.setThreshold("daily", it)
            }
            SliderRow("Subida de producto >", alerts.productRiseThreshold, 5.0, 50.0) {
                alerts.setThreshold("product", it)
            }
        }
        }
        item {
        Group("Diagnóstico", "Diagnóstico de fuentes") {
            VeBtn("Ejecutar diagnóstico", kind = VeBtnKind.SECONDARY,
                onClick = {
                    scope.launch(Dispatchers.IO) {
                        val regions = listOf(
                            "VE" to Board.veBlock(),
                            "CO" to Board.coBlock(),
                            "MX" to Board.mxBlock(),
                            "BR" to Board.brBlock(),
                            "EU" to Board.eurBlock(),
                            "CR" to Board.cryptoBlock(),
                        )
                        val result = regions.map { (code, block) ->
                            code to (if (block.sources.isEmpty()) "Sin respuesta" else "OK · ${block.sources.size} fuentes · ${block.providers.joinToString(" · ")}")
                        }
                        withContext(Dispatchers.Main) { diagnostico = result }
                    }
                })
            diagnostico?.let { list ->
                for ((code, status) in list) {
                    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                        Text(code, color = ve.fg, style = VeText.body(FontWeight.W700),
                            modifier = Modifier.width(38.dp))
                        Text(status, color = if (status.startsWith("OK")) ve.pos else ve.neg,
                            style = VeText.caption(), modifier = Modifier.weight(1f))
                    }
                }
            }
        }
        }
        item {
        Group("País y decimales", "País y decimales") {
            Text("Tu tablero está en ${Country.from(s.country).label}.",
                color = ve.mutedFg, style = VeText.body())
            Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (c in Country.entries) {
                    VeChip(c.code, selected = s.country == c.code,
                        onClick = { store.setCountry(c) })
                }
            }
            VeDivider()
            ToggleRow("Aplicar la precisión en toda la app",
                "Apagado, toda la app muestra cifras redondeadas (2 decimales). Encendido, usa la escala de abajo.",
                s.precisionGlobal) { store.setPrecisionGlobal(it) }
            Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for ((label, v) in listOf("2 decimales" to 2, "3 decimales" to 3,
                    "4 decimales" to 4, "Completo" to 6)) {
                    VeChip(label, selected = s.precision == v, onClick = { store.setPrecision(v) })
                }
            }
            Text("La escala se aplica fuera del conversor… El conversor tiene su propia píldora Redondeo/Preciso y no se toca desde aquí.",
                color = ve.faint, style = VeText.caption())
        }
        }
        item {
        Group("Datos y conexión", "Datos y conexión") {
            ToggleRow("No consultar tasas automáticamente",
                "", s.offlineMode) { store.setOfflineMode(it) }
            VeDivider()
            VeEyebrow("Intervalo de consulta de tasas")
            Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for ((label, m) in listOf("Cada minuto (en vivo)" to 1, "Cada 5 minutos" to 5,
                    "Cada 15 minutos" to 15, "Cada 30 minutos" to 30, "Cada hora" to 60)) {
                    if (m in listOf(1, 15, 60)) {
                        VeChip(label, selected = s.pollMinutes == m, onClick = { store.setPollMinutes(m) })
                    }
                }
            }
            VeDivider()
            Row(Modifier.fillMaxWidth().clickable { sseEdit = true }.padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically) {
                val connected by graph.poller.sseConnected.collectAsStateWithLifecycle()
                Box(Modifier.size(8.dp).clip(RoundedCornerShape(4.dp))
                    .background(if (connected) ve.pos else ve.faint))
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text("Actualización en vivo (opcional)", style = VeText.body(FontWeight.W600), color = ve.fg)
                    Text(if (s.sseUrl.isEmpty()) "Sin servidor" else s.sseUrl,
                        color = ve.faint, style = VeText.caption(), maxLines = 1)
                }
                VeBtn(if (s.sseUrl.isEmpty()) "Agregar" else "Editar",
                    kind = VeBtnKind.SECONDARY, size = VeBtnSize.SM,
                    onClick = { sseEdit = true })
            }
            VeDivider()
            Row(Modifier.fillMaxWidth().clickable { nav.navigate("widgets") }
                .padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Agregar un widget de Android", style = VeText.body(FontWeight.W600),
                    color = ve.fg, modifier = Modifier.weight(1f))
                VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
            }
            Text("Las tasas se guardan en tu teléfono y siguen disponibles sin conexión.",
                color = ve.faint, style = VeText.caption())
        }
        }
        item {
        Group("Personalización", "Apariencia") {
            VeEyebrow("Tema")
            Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for ((label, m) in listOf("Claro" to ThemeMode.LIGHT, "Grafito" to ThemeMode.DARK,
                    "Sistema" to ThemeMode.SYSTEM)) {
                    VeChip(label, selected = themeMode == m, onClick = { graph.theme.setMode(m) })
                }
            }
            VeDivider()
            ToggleRow("Color dinámico del sistema (Material You)",
                "Android 12 o superior tiñe botones y selección.", dynamicColor) {
                graph.theme.setDynamicColor(it)
            }
            VeDivider()
            VeEyebrow("Tarjeta principal del Inicio")
            Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for ((label, k) in listOf("Tasa" to "tasa", "Tu mes" to "mes", "Actividad" to "actividad")) {
                    VeChip(label, selected = s.homeCard == k, onClick = { store.setHomeCard(k) })
                }
            }
            Text("Las otras dos tarjetas siguen abajo, en el mismo orden.",
                color = ve.faint, style = VeText.caption())
        }
        }
        item {
        Group("Datos y eventos", "Respaldo") {
            VeBtn("Exportar respaldo JSON", full = true, onClick = {
                scope.launch(Dispatchers.IO) {
                    val raw = Backup.exportBackupJson(store.data)
                    val file = Sharing.downloadText(
                        context, "backup-valorave-${java.time.LocalDate.now()}.json", raw)
                    withContext(Dispatchers.Main) {
                        if (file != null) {
                            Sharing.shareFile(context, file, "application/json")
                        }
                    }
                }
            })
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                val importLauncher = rememberLauncherForActivityResult(
                    ActivityResultContracts.GetContent()) { uri ->
                    if (uri != null) {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val raw = context.contentResolver.openInputStream(uri)
                                    ?.bufferedReader()?.readText() ?: ""
                                val result = Backup.importBackup(store.data, raw, importMerge)
                                withContext(Dispatchers.Main) {
                                    if (result.ok) {
                                        store.replaceAll(result.data!!)
                                        val c = result.counts!!
                                        toast(context, (if (importMerge) "Fusión: " else "Reemplazo: ") +
                                            "${c["products"]} productos, ${c["purchases"]} compras")
                                    } else {
                                        toast(context, result.error ?: "Estructura no válida")
                                    }
                                }
                            } catch (_: Exception) {
                                withContext(Dispatchers.Main) {
                                    toast(context, "No se pudo leer el respaldo")
                                }
                            }
                        }
                    }
                }
                VeBtn("Reemplazar", kind = VeBtnKind.SECONDARY,
                    modifier = Modifier.weight(1f), onClick = {
                        importMerge = false
                        importLauncher.launch("application/json") })
                VeBtn("Fusionar", kind = VeBtnKind.SECONDARY,
                    modifier = Modifier.weight(1f), onClick = {
                        importMerge = true
                        importLauncher.launch("application/json") })
            }
            Text("Fusionar suma por id y no toca tu lista ni tus ajustes. Reemplazar conserva el tablero vivo.",
                color = ve.faint, style = VeText.caption())
            // Zona de peligro
            VeDivider()
            VeBtn("Borrar todos mis datos", kind = VeBtnKind.DANGER,
                onClick = { confirmReset = true })
        }
        }
        item {
        Group("Acerca de", "Acerca de") {
            Row(Modifier.fillMaxWidth().clickable { nav.navigate("actualizaciones") }
                .padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("Buscar actualizaciones", style = VeText.body(FontWeight.W600), color = ve.fg)
                    Text("APK de cada ronda en GitHub Releases.", color = ve.faint, style = VeText.caption())
                }
                VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
            }
            VeDivider()
            Row(Modifier.fillMaxWidth().clickable { nav.navigate("legal") }
                .padding(vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Licencias y privacidad", style = VeText.body(FontWeight.W600),
                    color = ve.fg, modifier = Modifier.weight(1f))
                VeIcon("chevronRight", size = 15.dp, tint = ve.faint)
            }
            VeDivider()
            Row(Modifier.fillMaxWidth().padding(vertical = 10.dp)) {
                Column(Modifier.weight(1f)) {
                    Text("Acerca de ValoraVE", style = VeText.body(FontWeight.W600), color = ve.fg)
                    Text("ValoraVE $K_APP_VERSION (visible $K_APP_VERSION_VISIBLE) · es-VE · offline-first",
                        color = ve.faint, style = VeText.caption())
                }
            }
            Text("ValoraVE es un libro de precios y divisas de Venezuela: todo lo que guardas vive en este teléfono.",
                color = ve.faint, style = VeText.caption())
        }
        }
    }

    // ── Sheets ──
    manualEdit?.let { cur ->
        ManualRateEditor(cur, onDone = { manualEdit = null })
    }
    if (avgEdit) {
        AvgPointsSheet(onDismiss = { avgEdit = false })
    }
    if (newRate) {
        NewCustomRateSheet(onDismiss = { newRate = false })
    }
    if (targetEdit) {
        TargetBcvSheet(onDismiss = { targetEdit = false })
    }
    if (sseEdit) {
        SseUrlSheet(initial = sseUrl, onDismiss = { sseEdit = false }, onSave = {
            sseUrl = it
            store.setSseUrl(it)
            sseEdit = false
        })
    }
    moduleSheet?.let { mod ->
        RateSheet(nav, Currency.USD, Currency.VES, mod) { moduleSheet = null }
    }
    if (confirmReset) {
        ConfirmSheet(
            title = "¿Borrar todo?",
            body = "Se borran productos, compras, lista y plantillas. El tablero de tasas se conserva.",
            confirm = "Borrar todo", cancel = "Cancelar",
            onDismiss = { confirmReset = false },
            onConfirm = {
                store.resetAll()
                confirmReset = false
            })
    }
}

private fun nextSource(store: AppStore, c: Currency) {
    val sources = RateSource.sourcesFor(c)
    val current = store.sourceFor(c)
    val idx = sources.indexOfFirst { it.id == current }
    val next = sources[(idx + 1) % sources.size]
    store.setRateSource(c, next.id)
}

@Composable
private fun Group(section: String, title: String, content: @Composable androidx.compose.foundation.layout.ColumnScope.() -> Unit) {
    val ve = veTheme()
    Row(verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier.fillMaxWidth().padding(top = 6.dp)) {
        Box(Modifier.size(34.dp).clip(RoundedCornerShape(9.dp)).background(ve.muted),
            contentAlignment = Alignment.Center) {
            VeIcon("settings2", size = 16.dp, tint = ve.fg)
        }
        Spacer(Modifier.width(10.dp))
        Text(title, style = VeText.title(FontWeight.W600), color = ve.fg)
    }
    Spacer(Modifier.height(8.dp))
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
        .background(ve.card)
        .border(1.dp, ve.border, RoundedCornerShape(14.dp))
        .padding(16.dp), content = content)
}

@Composable
private fun ToggleRow(title: String, sub: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    val ve = veTheme()
    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(title, style = VeText.body(FontWeight.W600), color = ve.fg)
            if (sub.isNotEmpty()) Text(sub, color = ve.faint, style = VeText.caption())
        }
        VeToggle(checked, onChange)
    }
}

@Composable
private fun SliderRow(label: String, value: Double, min: Double, max: Double, onChange: (Double) -> Unit) {
    val ve = veTheme()
    var v by remember(value) { mutableStateOf(value) }
    Column(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
        Text("$label ${fmtNum(v, 0)} %", style = VeText.body(FontWeight.W600), color = ve.fg)
        androidx.compose.foundation.layout.Column {
            androidx.compose.material3.Slider(
                value = v.toFloat(),
                onValueChange = { v = it.toDouble(); onChange(v) },
                valueRange = min.toFloat()..max.toFloat(),
                steps = ((max - min).toInt() - 1).coerceAtLeast(0),
            )
        }
    }
}

// ─── Sheets de Ajustes ──────────────────────────────────────────────────────

@Composable
fun NewCustomRateSheet(onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val context = LocalContext.current
    var name by remember { mutableStateOf("") }
    var value by remember { mutableStateOf("") }

    VeSheet(onDismiss = onDismiss, title = "Nueva tasa tuya",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    modifier = Modifier.weight(1f), onClick = onDismiss)
                VeBtn("Guardar", modifier = Modifier.weight(1f), onClick = {
                    val v = parseLocaleNum(value) ?: 0.0
                    when {
                        name.trim().isEmpty() || name.trim().length > 18 ->
                            toast(context, "Escribe un nombre de hasta 18 caracteres.")
                        v <= 0 -> toast(context, "Escribe un valor mayor que 0.")
                        else -> {
                            if (!store.addCustomRate(name.trim(), v)) {
                                val n = store.data.customRates.size
                                toast(context, if (n >= 8) "Ya tienes $n tasas: retira una para agregar otra."
                                else "Ya tienes una tasa con ese nombre.")
                            } else onDismiss()
                        }
                    }
                })
            }
        }) {
        Text("Zelle, Efectivo, Binance… Aparecen en Tasas con sus brechas frente al Dólar BCV.",
            color = ve.mutedFg, style = VeText.body())
        Spacer(Modifier.height(12.dp))
        VeInput(name, { name = it }, label = "Nombre", hint = "Zelle")
        Spacer(Modifier.height(8.dp))
        VeInput(value, { value = it }, label = "Bs por USD", hint = "0,00", keyboardDecimal = true)
        Spacer(Modifier.height(8.dp))
        Text("También aparecen en Tasas, junto al Dólar BCV y la referencia USDT.",
            color = ve.faint, style = VeText.caption())
    }
}

@Composable
fun TargetBcvSheet(onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    var value by remember {
        mutableStateOf(store.data.settings.targetBcv?.let { fmtNum(it, 2) } ?: "")
    }
    VeSheet(onDismiss = onDismiss, title = "Meta Dólar BCV (Bs por USD)",
        footer = {
            VeBtn("Guardar", full = true, onClick = {
                val v = parseLocaleNum(value)
                store.setTargetBcv(v?.takeIf { it > 0 })
                onDismiss()
            })
        }) {
        VeInput(value, { value = it }, hint = "Meta (Bs por USD)", keyboardDecimal = true)
    }
}

@Composable
fun SseUrlSheet(initial: String, onDismiss: () -> Unit, onSave: (String) -> Unit) {
    val ve = veTheme()
    var url by remember { mutableStateOf(initial) }
    VeSheet(onDismiss = onDismiss, title = "Servidor SSE en vivo",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    modifier = Modifier.weight(1f), onClick = onDismiss)
                VeBtn("Guardar", modifier = Modifier.weight(1f), onClick = {
                    onSave(url)
                })
            }
        }) {
        VeInput(url, { url = it }, hint = "https://tu-despliegue.valorave.app",
            label = "URL base del despliegue web")
        Spacer(Modifier.height(8.dp))
        Text("Se consulta /api/rates/stream.", color = ve.faint, style = VeText.caption())
    }
}
