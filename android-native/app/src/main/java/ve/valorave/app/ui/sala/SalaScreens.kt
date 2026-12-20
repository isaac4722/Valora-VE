package ve.valorave.app.ui.sala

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
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import ve.valorave.app.core.cartTotals
import ve.valorave.app.core.fmtMoney
import ve.valorave.app.data.SettingsStore
import ve.valorave.app.core.fold
import ve.valorave.app.ui.theme.veTheme
import ve.valorave.app.ui.kit.toast
import java.time.LocalDateTime
import ve.valorave.app.core.CartItem
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.ui.share.Qr
import ve.valorave.app.core.RateModule
import ve.valorave.app.core.RateSource
import ve.valorave.app.room.RoomAd
import ve.valorave.app.room.RoomController
import ve.valorave.app.room.RoomInvite
import ve.valorave.app.room.RoomMode
import ve.valorave.app.room.RoomProtocol
import ve.valorave.app.room.RoomRole
import ve.valorave.app.room.RoomStatus
import ve.valorave.app.services.Sharing
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeBtnSize
import ve.valorave.app.ui.kit.VeCard
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.theme.VeFonts
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.kit.VeStepper
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.VeToggle
import ve.valorave.app.core.fmtUSD
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.foundation.layout.navigationBarsPadding

// ─── Hub de la Sala (room_screen.dart) ───────────────────────────────────────

@Composable
fun SalaHubScreen(nav: NavHostController) {
    val ve = veTheme()
    val context = LocalContext.current
    val graph = remember { Graph.instance }
    val roomState by RoomController.state.collectAsStateWithLifecycle()

    // Si ya hay sala activa → directo a la sala viva
    LaunchedEffect(roomState.status) {
        if (roomState.status == RoomStatus.CONNECTED) {
            nav.navigate("sala_viva") { launchSingleTop = true }
        }
    }

    var ads by remember { mutableStateOf<List<RoomAd>>(emptyList()) }
    var scanning by remember { mutableStateOf(false) }

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Spacer(Modifier.width(10.dp))
            Text("Sala en vivo", style = VeText.display(FontWeight.W600), color = ve.fg)
        }
        Text("Lista compartida en tiempo real, con tu propia tecnología: Nearby, Wi-Fi, Bluetooth o tu servidor.",
            color = ve.mutedFg, style = VeText.body())

        // MODO DE CONEXIÓN
        VeCard {
            VeEyebrow("Modo de conexión")
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (m in RoomMode.entries) {
                    VeChip(m.label, selected = roomState.mode == m)
                }
            }
            Spacer(Modifier.height(6.dp))
            Text(RoomMode.byId(roomState.mode.id).hint, color = ve.faint, style = VeText.caption())
        }

        // Puertas
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Box(Modifier.weight(1f).clip(RoundedCornerShape(14.dp))
                .background(ve.card).border(1.dp, ve.border, RoundedCornerShape(14.dp))
                .clickable { nav.navigate("sala_unirse") }.padding(16.dp)) {
                Column {
                    VeIcon("link", size = 22.dp, tint = ve.primary)
                    Spacer(Modifier.height(8.dp))
                    Text("Unirme a una sala", style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text("Con el código o el QR del anfitrión", color = ve.mutedFg, style = VeText.caption())
                }
            }
            Box(Modifier.weight(1f).clip(RoundedCornerShape(14.dp))
                .background(ve.card).border(1.dp, ve.border, RoundedCornerShape(14.dp))
                .clickable { nav.navigate("sala_crear") }.padding(16.dp)) {
                Column {
                    VeIcon("radioTower", size = 22.dp, tint = ve.primary)
                    Spacer(Modifier.height(8.dp))
                    Text("Crear una sala", style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text("Tu teléfono es la sala", color = ve.mutedFg, style = VeText.caption())
                }
            }
        }

        // SALAS CERCANAS
        VeCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                VeEyebrow("Salas cercanas", modifier = Modifier.weight(1f))
                VeBtn(if (scanning) "Detener" else "Escuchar", size = VeBtnSize.SM,
                    kind = VeBtnKind.SECONDARY,
                    onClick = {
                        scanning = !scanning
                        if (scanning) {
                            RoomController.startScan(context) { ad ->
                                ads = (listOf(ad) + ads.filter {
                                    it.roomId != ad.roomId
                                }).take(8)
                            }
                        } else {
                            RoomController.stopScan()
                        }
                    })
            }
            if (!scanning) {
                Spacer(Modifier.height(8.dp))
                Text("Escucha las salas públicas cercanas por Wi-Fi y Nearby.",
                    color = ve.faint, style = VeText.caption())
            }
            if (ads.isEmpty() && scanning) {
                Spacer(Modifier.height(8.dp))
                Text("Buscando salas…", color = ve.faint, style = VeText.caption())
            }
            for (ad in ads) {
                Row(Modifier.fillMaxWidth().padding(top = 8.dp).clip(RoundedCornerShape(10.dp))
                    .background(ve.muted).clickable {
                        scanning = false
                        RoomController.stopScan()
                        nav.navigate("sala_unirse")
                    }.padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    VeIcon("radioTower", size = 16.dp, tint = ve.pos)
                    Spacer(Modifier.width(10.dp))
                    Column(Modifier.weight(1f)) {
                        Text(ad.name.ifEmpty { "Sala" }, style = VeText.body(FontWeight.W700), color = ve.fg)
                        Text("De ${ad.host.ifEmpty { "anfitrión" }} · vía ${ad.via}",
                            color = ve.faint, style = VeText.caption())
                    }
                    if (ad.pin) Text("PIN", color = ve.warn, style = VeText.caption(FontWeight.W700))
                }
            }
        }

        // TU SERVIDOR (port del diálogo «TU SERVIDOR (SOCKET.IO)» de room_screen)
        VeCard {
            VeEyebrow("Tu servidor (socket.io)")
            Spacer(Modifier.height(4.dp))
            Text("El servidor solo TRANSPORTA: la lista, los roles y la verificación viven en el teléfono del anfitrión.",
                color = ve.faint, style = VeText.caption())
            Spacer(Modifier.height(10.dp))
            var sAddr by remember { mutableStateOf(SettingsStore.liveServerAddr(context)) }
            var sToken by remember { mutableStateOf(SettingsStore.liveServerToken(context)) }
            var saved by remember { mutableStateOf(false) }
            VeInput(sAddr, { sAddr = it }, label = "URL del servidor",
                hint = "http://192.168.1.20:3000")
            Spacer(Modifier.height(8.dp))
            VeInput(sToken, { sToken = it }, label = "Token (opcional)",
                hint = "Token (opcional)")
            Spacer(Modifier.height(12.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                VeBtn("Guardar", size = VeBtnSize.SM,
                    onClick = {
                        SettingsStore.setLiveServer(context, sAddr, sToken)
                        saved = true
                    })
                Spacer(Modifier.width(10.dp))
                if (saved) {
                    Text("Guardado", color = ve.pos, style = VeText.caption(FontWeight.W600))
                }
            }
        }
        Spacer(Modifier.height(40.dp))
    }
}

// ─── Crear sala (create_screen.dart) ────────────────────────────────────────

@Composable
fun SalaCrearScreen(nav: NavHostController) {
    val ve = veTheme()
    val context = LocalContext.current
    val graph = remember { Graph.instance }
    var name by remember { mutableStateOf(graph.store.data.settings.let { "Compra del sábado" }) }
    var hostName by remember { mutableStateOf("Comprador") }
    var isPublic by remember { mutableStateOf(true) }
    var askPin by remember { mutableStateOf(false) }
    var pinLen by remember { mutableStateOf(3) }
    var manualPin by remember { mutableStateOf(false) }
    var pin by remember { mutableStateOf("") }
    var mode by remember { mutableStateOf(RoomMode.CERCA) }

    val randomPin = remember(pinLen, manualPin) {
        if (!manualPin) RoomProtocol.PIN_EMOJIS.shuffled().take(pinLen)
            .joinToString("") else ""
    }
    val effectivePin = if (askPin) (if (manualPin) pin else randomPin) else null

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Spacer(Modifier.height(statusBarHeight() + 8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
            }
            Spacer(Modifier.width(10.dp))
            Text("Crear una sala", style = VeText.display(FontWeight.W600), color = ve.fg)
        }

        VeCard {
            VeEyebrow("Tu nombre")
            VeInput(hostName, { hostName = it }, hint = "Comprador")
            Spacer(Modifier.height(10.dp))
            VeEyebrow("Nombre de la sala")
            VeInput(name, { name = it }, hint = "Compra del sábado")
        }

        VeCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("Sala pública", style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text("Aparece en Salas cercanas al escuchar",
                        color = ve.mutedFg, style = VeText.caption())
                }
                VeToggle(isPublic, { isPublic = it })
            }
            Spacer(Modifier.height(10.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("Pedir PIN de emojis (opcional)", style = VeText.body(FontWeight.W700), color = ve.fg)
                    Text("Solo entra quien vea la pantalla", color = ve.mutedFg, style = VeText.caption())
                }
                VeToggle(askPin, { askPin = it })
            }
            if (askPin) {
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    VeChip("3 emojis", selected = pinLen == 3 && !manualPin,
                        onClick = { pinLen = 3; manualPin = false })
                    VeChip("4 emojis", selected = pinLen == 4 && !manualPin,
                        onClick = { pinLen = 4; manualPin = false })
                    VeChip("Manual", selected = manualPin, onClick = { manualPin = true })
                    VeIcon("refreshCw", size = 16.dp, tint = ve.mutedFg,
                        modifier = Modifier.padding(6.dp).clickable {
                            // regenerar: cambiar semilla
                            pin = pin + ""
                            randomPin
                        })
                }
                Spacer(Modifier.height(10.dp))
                Text(if (manualPin) "Marca el PIN manual (3 o 4):" else "Tu PIN:",
                    color = ve.mutedFg, style = VeText.caption())
                Spacer(Modifier.height(6.dp))
                if (manualPin) {
                    LazyVerticalGrid(
                        columns = GridCells.Fixed(6),
                        modifier = Modifier.height(120.dp),
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        items(RoomProtocol.PIN_EMOJIS) { e ->
                            Box(Modifier.size(44.dp).clip(RoundedCornerShape(10.dp))
                                .background(if (pin.contains(e)) ve.accent else ve.muted)
                                .clickable {
                                    pin = if (pin.contains(e)) pin.replace(e, "") else pin + e
                                },
                                contentAlignment = Alignment.Center) {
                                Text(e, fontSize = 22.sp)
                            }
                        }
                    }
                } else {
                    Text(randomPin, fontSize = 34.sp, style = VeText.display())
                }
            }
        }

        VeCard {
            VeEyebrow("Vía")
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (m in RoomMode.entries) {
                    VeChip(m.label, selected = mode == m, onClick = { mode = m })
                }
            }
            if (mode == RoomMode.SERVIDOR) {
                // Port del _ServerUrlCreate de create_screen.dart
                Spacer(Modifier.height(10.dp))
                var sAddr by remember { mutableStateOf(SettingsStore.liveServerAddr(context)) }
                VeInput(sAddr, {
                    sAddr = it
                    SettingsStore.setLiveServer(context, sAddr, SettingsStore.liveServerToken(context))
                }, label = "URL del servidor socket.io", hint = "http://192.168.1.20:3000")
            }
        }

        VeBtn("Crear por ${mode.label}", full = true, onClick = {
            RoomController.create(context, name, hostName, isPublic,
                if (askPin) effectivePin else null, mode)
            toast(context, "Sala creada — comparte el código")
            nav.navigate("sala_viva")
        })
        Spacer(Modifier.height(40.dp))
    }
}

// ─── Unirse a una sala (join_screen.dart) ───────────────────────────────────

@Composable
fun SalaUnirseScreen(nav: NavHostController) {
    val ve = veTheme()
    val context = LocalContext.current
    val roomState by RoomController.state.collectAsStateWithLifecycle()
    var name by remember { mutableStateOf("Comprador") }
    var code by remember { mutableStateOf("") }
    var mode by remember { mutableStateOf(RoomMode.CERCA) }
    var askPin by remember { mutableStateOf(false) }
    var pin by remember { mutableStateOf("") }
    var showQr by remember { mutableStateOf(false) }

    // Invitación por deep link/QR: precarga el contexto
    val invite = RoomInvite.current
    LaunchedEffect(invite) {
        invite?.let {
            mode = RoomMode.byId(it.mode)
            askPin = it.pin
        }
    }

    // Redirige al entrar
    LaunchedEffect(roomState.status) {
        if (roomState.status == RoomStatus.CONNECTED) {
            toast(context, "En sala · la lista se sincroniza")
            nav.navigate("sala_viva") { launchSingleTop = true }
        }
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
            Text("Unirme a una sala", style = VeText.display(FontWeight.W600), color = ve.fg)
        }

        if (invite != null) {
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                .background(ve.infoBg).padding(10.dp),
                verticalAlignment = Alignment.CenterVertically) {
                VeIcon("qrCode", size = 16.dp, tint = ve.primary)
                Spacer(Modifier.width(10.dp))
                Text("Sala avistada: ${invite.name.ifEmpty { "Sala" }} de ${invite.host.ifEmpty { "anfitrión" }}",
                    color = ve.fg, style = VeText.caption())
            }
        }

        VeCard {
            VeEyebrow("Tu nombre")
            VeInput(name, { name = it }, hint = "Comprador")
        }

        VeCard {
            VeEyebrow("Código de la sala")
            Spacer(Modifier.height(8.dp))
            // 8 celdas: dos grupos de 4
            CodeCells(code) { code = it }
            if (code.length == 8 && !askPin) {
                // el PIN se decide al conectar si el host lo pide; por ahora botón
            }
        }

        VeCard {
            VeEyebrow("Vía")
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (m in RoomMode.entries) {
                    VeChip(m.label, selected = mode == m, onClick = { mode = m })
                }
            }
            if (mode == RoomMode.SERVIDOR) {
                // Port del _ServerUrlJoin de join_screen.dart
                Spacer(Modifier.height(10.dp))
                var sAddr by remember { mutableStateOf(SettingsStore.liveServerAddr(context)) }
                VeInput(sAddr, {
                    sAddr = it
                    SettingsStore.setLiveServer(context, sAddr, SettingsStore.liveServerToken(context))
                }, label = "URL del servidor socket.io", hint = "http://192.168.1.20:3000")
            }
        }

        if (askPin) {
            VeCard {
                VeEyebrow("PIN de emojis")
                Text("Marca el PIN de emojis (son 3 o 4)", color = ve.mutedFg, style = VeText.caption())
                Text("llevas ${pin.length}", color = ve.faint, style = VeText.caption())
                Spacer(Modifier.height(6.dp))
                LazyVerticalGrid(
                    columns = GridCells.Fixed(6),
                    modifier = Modifier.height(190.dp),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    items(RoomProtocol.PIN_EMOJIS) { e ->
                        Box(Modifier.size(44.dp).clip(RoundedCornerShape(10.dp))
                            .background(if (pin.contains(e)) ve.accent else ve.muted)
                            .clickable {
                                pin = if (pin.contains(e)) pin.replace(e, "") else pin + e
                            },
                            contentAlignment = Alignment.Center) {
                            Text(e, fontSize = 22.sp)
                        }
                    }
                }
                VeBtn("No tengo PIN", kind = VeBtnKind.GHOST,
                    onClick = { askPin = false; pin = "" })
            }
        }

        VeBtn("Unirme por ${mode.label}", full = true,
            enabled = code.length == 8,
            onClick = {
                RoomInvite.current = null
                RoomController.join(context, code, pin.takeIf { it.isNotEmpty() },
                    name, mode, if (invite != null) RoomAd(
                        roomId = invite.roomId, name = invite.name, host = invite.host,
                        addr = invite.addr, isPublic = true, via = invite.mode) else null)
            })
        VeBtn("Prefiero escanear el QR", kind = VeBtnKind.SECONDARY,
            full = true, onClick = { nav.navigate("scanner/1") })
        Spacer(Modifier.height(40.dp))
    }

    // Error
    if (roomState.status == RoomStatus.ERROR) {
        val reason = roomState.error
        ConnectionOverlay(step = roomState.connectStep, error = RoomProtocol.errorMessage(reason),
            onRetry = {
                RoomController.disconnect()
            }, onCancel = {
                RoomController.disconnect()
                nav.popBackStack()
            })
    } else if (roomState.status == RoomStatus.CONNECTING) {
        ConnectionOverlay(step = roomState.connectStep, error = null,
            onRetry = {}, onCancel = {
                RoomController.disconnect()
                nav.popBackStack()
            })
    }
}

// ─── Celdas del código (code_cells.dart) ────────────────────────────────────

@Composable
fun CodeCells(code: String, onCode: (String) -> Unit) {
    val ve = veTheme()
    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            for (i in 0 until 4) {
                Cell(code.getOrNull(i)?.toString() ?: "", i == code.length) { c ->
                    if (code.length < 8) onCode(code + c)
                }
            }
        }
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            for (i in 4 until 8) {
                Cell(code.getOrNull(i)?.toString() ?: "", i == code.length) { c ->
                    if (code.length < 8) onCode(code + c)
                }
            }
        }
        Spacer(Modifier.height(8.dp))
        if (code.isNotEmpty()) {
            Text("Borrar", color = ve.destructive, style = VeText.caption(FontWeight.W700),
                modifier = Modifier.clickable { onCode(code.dropLast(1)) })
        }
        // Entrada oculta por teclado no disponible: botones 0-9 A-Z compactos
        Spacer(Modifier.height(6.dp))
        LazyVerticalGrid(
            columns = GridCells.Fixed(7),
            modifier = Modifier.height(170.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            items(RoomProtocol.CODE_ALPHABET.toList()) { ch ->
                Box(Modifier.size(38.dp).clip(RoundedCornerShape(10.dp))
                    .background(ve.muted).clickable { onCode(code + ch) },
                    contentAlignment = Alignment.Center) {
                    Text("$ch", color = ve.fg, style = VeText.body(FontWeight.W700))
                }
            }
        }
    }
}

@Composable
private fun Cell(char: String, focused: Boolean, onChar: (String) -> Unit) {
    val ve = veTheme()
    Box(Modifier.size(44.dp).clip(RoundedCornerShape(10.dp))
        .background(ve.muted)
        .border(1.dp, if (focused) ve.primary else ve.border, RoundedCornerShape(10.dp))
        .clickable { onChar(char) },
        contentAlignment = Alignment.Center) {
        if (char.isEmpty()) {
            if (focused) Box(Modifier.size(2.dp).height(20.dp).width(2.dp)) {}
        } else {
            Text(char, style = VeText.title(FontWeight.W700), color = ve.fg,
                fontFamily = VeFonts.mono)
        }
    }
}

// ─── Cortina de conexión (connection_overlay.dart) ──────────────────────────

@Composable
fun ConnectionOverlay(step: String, error: String?, onRetry: () -> Unit, onCancel: () -> Unit) {
    val ve = veTheme()
    Box(Modifier.fillMaxWidth().height(420.dp).clip(RoundedCornerShape(20.dp))
        .background(ve.bg.copy(alpha = 0.98f)).padding(24.dp),
        contentAlignment = Alignment.Center) {
        Column(horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            for (i in 0 until 2) {
                Box(Modifier.size((54 + i * 14).dp)
                    .clip(CircleShape)
                    .border(1.dp, ve.border.copy(alpha = 0.5f - i * 0.2f), CircleShape))
            }
            Spacer(Modifier.height(6.dp))
            if (error != null) {
                Text(error, color = ve.neg, style = VeText.body(FontWeight.W700),
                    textAlign = TextAlign.Center)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    VeBtn("Reintentar", onClick = onRetry)
                    VeBtn("Cancelar", kind = VeBtnKind.GHOST, onClick = onCancel)
                }
            } else {
                Text("Conectando…", color = ve.fg, style = VeText.body(FontWeight.W600))
                Text(step, color = ve.mutedFg, style = VeText.caption(), textAlign = TextAlign.Center)
            }
        }
    }
}

// ─── Sala Viva (sala_viva.dart) ─────────────────────────────────────────────

@Composable
fun SalaVivaScreen(nav: NavHostController) {
    val ve = veTheme()
    val context = LocalContext.current
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val roomState by RoomController.state.collectAsStateWithLifecycle()
    var showQr by remember { mutableStateOf(false) }
    var showLeave by remember { mutableStateOf(false) }

    val ctx = remember(state) { graph.store.contextOf(RateModule.CALCULATOR) }
    val totals = remember(state.data.cart) {
        cartTotals(state.data.cart) { c -> ctx.unitsPerUSD(c) ?: 0.0 }
    }

    LaunchedEffect(roomState.status) {
        if (roomState.status == RoomStatus.DISCONNECTED) {
            nav.popBackStack("sala", inclusive = false)
        }
    }

    Column(Modifier.fillMaxWidth()) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Spacer(Modifier.height(statusBarHeight() + 8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                    .clickable { showLeave = true }, contentAlignment = Alignment.Center) {
                    VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
                }
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text("SALA EN VIVO", color = ve.mutedFg, style = VeText.caption(FontWeight.W700))
                    Text("Sala activa · ${roomState.roomName.ifEmpty { "Compra" }}",
                        style = VeText.title(FontWeight.W700), color = ve.fg,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }

            if (roomState.isHost) {
                VeCard {
                    VeEyebrow("Código de la sala")
                    Spacer(Modifier.height(6.dp))
                    Text("${roomState.code.take(4)}–${roomState.code.takeLast(4)}",
                        style = VeText.display(FontWeight.W600).copy(fontFamily = VeFonts.mono),
                        color = ve.fg)
                    Spacer(Modifier.height(8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Box(Modifier.clip(RoundedCornerShape(7.dp))
                            .background(if (true) ve.accent else ve.muted)
                            .padding(horizontal = 8.dp, vertical = 3.dp)) {
                            Text("Pública · visible al escuchar", color = ve.fg,
                                style = VeText.caption())
                        }
                    }
                    if (roomState.pin != null) {
                        Text("PIN de emojis: ${roomState.pin}", color = ve.warn,
                            style = VeText.body())
                    }
                    Spacer(Modifier.height(10.dp))
                    Text("Muéstraselo en persona:", color = ve.mutedFg, style = VeText.caption())
                    Spacer(Modifier.height(6.dp))
                    VeBtn(if (showQr) "Ocultar el QR" else "Mostrar el QR para unirse",
                        kind = VeBtnKind.SECONDARY,
                        onClick = { showQr = !showQr })
                    if (showQr) {
                        Spacer(Modifier.height(12.dp))
                        val link = "valorave://sala?r=${roomState.roomId}&n=${roomState.roomName}" +
                            "&h=${roomState.members.firstOrNull()?.name ?: ""}&m=${roomState.mode.id}" +
                            (if (roomState.pin != null) "&p=1" else "") +
                            (if (roomState.hostIp.isNotEmpty()) "&a=${roomState.hostIp}" else "")
                        val qr = remember(link) { Qr.bitmap(link, 420) }
                        qr?.let { bmp ->
                            Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                                .background(ve.fg).padding(10.dp),
                                contentAlignment = Alignment.Center) {
                                androidx.compose.foundation.Image(
                                    bitmap = bmp.asImageBitmapCompat(),
                                    contentDescription = "QR de la sala",
                                    modifier = Modifier.size(220.dp))
                            }
                        }
                        Spacer(Modifier.height(8.dp))
                        VeBtn("Guardar PNG", kind = VeBtnKind.GHOST,
                            onClick = {
                                val dir = java.io.File(context.cacheDir, "shared").apply { mkdirs() }
                                val f = java.io.File(dir, "sala-${roomState.code}.png")
                                f.outputStream().use {
                                    (qr ?: return@VeBtn).compress(
                                        android.graphics.Bitmap.CompressFormat.PNG, 100, it)
                                }
                                Sharing.shareFile(context, f, "image/png")
                            })
                    }
                    if (roomState.hostIp.isNotEmpty()) {
                        Spacer(Modifier.height(8.dp))
                        Text("Este teléfono es la sala: comparte la red y entra desde ${roomState.hostIp}.",
                            color = ve.faint, style = VeText.caption())
                    }
                }
            } else {
                VeCard {
                    VeEyebrow("Conectado a la sala de")
                    Text(roomState.members.firstOrNull { it.role == RoomRole.HOST }?.name ?: "",
                        style = VeText.title(FontWeight.W700), color = ve.fg)
                    Text("Código ${roomState.code.take(4)}-${roomState.code.takeLast(4)}",
                        color = ve.mutedFg, style = VeText.caption(),
                        fontFamily = VeFonts.mono)
                }
            }

            // PERSONAS
            VeCard {
                VeEyebrow("Personas")
                Spacer(Modifier.height(6.dp))
                for (m in roomState.members) {
                    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(30.dp).clip(CircleShape).background(ve.muted),
                            contentAlignment = Alignment.Center) {
                            Text(m.name.take(1).uppercase(), color = ve.mutedFg,
                                style = VeText.body(FontWeight.W700))
                        }
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(if (m.id == roomState.me) "Tú" else m.name,
                                style = VeText.body(FontWeight.W600), color = ve.fg)
                            Text(m.role.label, color = ve.faint, style = VeText.caption())
                        }
                        Text("escribe…", color = ve.faint, style = VeText.caption())
                    }
                }
            }

            // LISTA COMPARTIDA
            VeCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    VeEyebrow("Lista compartida", modifier = Modifier.weight(1f))
                    Text("Sincronizado", color = ve.pos, style = VeText.caption(FontWeight.W700))
                }
                Spacer(Modifier.height(8.dp))
                var nuevo by remember { mutableStateOf("") }
                VeInput(nuevo, { nuevo = it }, hint = "Añadir artículo compartido…",
                    onImeDone = {
                        if (nuevo.isNotBlank()) {
                            RoomController.localItemAdd(
                                CartItem(id = "", name = nuevo.trim(),
                                    quantity = 1, price = 0.0, currency = "USD"))
                            nuevo = ""
                        }
                    })
                Spacer(Modifier.height(10.dp))
                if (state.data.cart.isEmpty()) {
                    VeEmpty(title = "La lista está vacía",
                        sub = "Cada uno suma lo que hace falta — se ve en todos los teléfonos.")
                }
                for (item in state.data.cart) {
                    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(22.dp).clip(RoundedCornerShape(6.dp))
                            .background(if (item.checked) ve.pos else ve.muted)
                            .clickable {
                                RoomController.localItemUpdate(item.id,
                                    org.json.JSONObject().put("checked", !item.checked)
                                        .put("checkedBy", if (!item.checked) "Yo" else null))
                            }, contentAlignment = Alignment.Center) {
                            if (item.checked) VeIcon("check", size = 14.dp, tint = ve.onPrimary)
                        }
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(item.name, style = VeText.body(FontWeight.W600), color = ve.fg)
                            if (item.price > 0) {
                                Text(fmtMoney(item.price, Currency.from(item.currency)) + " c/u",
                                    color = ve.faint, style = VeText.caption())
                            }
                        }
                        Text("×${item.quantity}", color = ve.fg, style = VeText.body())
                        Spacer(Modifier.width(8.dp))
                        Box(Modifier.size(30.dp).clip(CircleShape)
                            .clickable { RoomController.localItemRemove(item.id) },
                            contentAlignment = Alignment.Center) {
                            VeIcon("trash2", size = 14.dp, tint = ve.faint)
                        }
                    }
                }
                if (state.data.cart.isNotEmpty()) {
                    Spacer(Modifier.height(8.dp))
                    Text("≈ ${fmtUSD(totals.totalUSD)}",
                        style = VeText.tabularTitle(FontWeight.W700), color = ve.fg)
                    VeBtn("Vaciar la lista", kind = VeBtnKind.DANGER,
                        onClick = { RoomController.localListClear() })
                }
            }
            Spacer(Modifier.height(40.dp))
        }
    }

    if (showLeave) {
        VeSheet(onDismiss = { showLeave = false }, title = "Salir de la sala") {
            if (roomState.isHost) {
                VeBtn("Cerrar sala", full = true, kind = VeBtnKind.DANGER,
                    onClick = {
                        RoomController.closeRoom("closed")
                        showLeave = false
                        nav.popBackStack("sala", inclusive = true)
                    })
                Spacer(Modifier.height(8.dp))
                Text("Al cerrar, los invitados vuelven a su lobby.", color = ve.mutedFg,
                    style = VeText.caption())
            } else {
                VeBtn("Salir de la sala", full = true, kind = VeBtnKind.DANGER,
                    onClick = {
                        RoomController.disconnect()
                        showLeave = false
                        nav.popBackStack("sala", inclusive = true)
                    })
            }
        }
    }
}

private fun android.graphics.Bitmap.asImageBitmapCompat() =
    this.asImageBitmap()
