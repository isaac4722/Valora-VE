package ve.valorave.app.ui.more

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.navigation.NavHostController
import ve.valorave.app.core.banksForCountry
import ve.valorave.app.ui.theme.veTheme
import androidx.compose.foundation.lazy.items
import ve.valorave.app.ui.kit.BankBadge
import ve.valorave.app.core.Currency
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.core.K_DOC_TYPES_BY_COUNTRY
import ve.valorave.app.core.PayAccount
import ve.valorave.app.core.PayAccountKind
import ve.valorave.app.ui.kit.VeEyebrow
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeChip
import ve.valorave.app.ui.kit.VeEmpty
import ve.valorave.app.ui.kit.VeFlag
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.kit.VeInput
import ve.valorave.app.ui.kit.VeSheet
import ve.valorave.app.ui.theme.VeText
import ve.valorave.app.ui.kit.toast
import ve.valorave.app.ui.kit.statusBarHeight
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.foundation.layout.navigationBarsPadding

// ─── Cuentas de cobro (cuentas_screen.dart + cuentas_pago_movil.dart) ───────
// Estado vacío centrado H y V con guía «ASÍ FUNCIONA» (fix v60).

private val COUNTRY_ORDER = listOf("VE", "CO", "MX", "US", "BR")

@Composable
fun CuentasScreen(nav: NavHostController) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val state by graph.store.state.collectAsStateWithLifecycle()
    val accounts = state.data.accounts
    val context = androidx.compose.ui.platform.LocalContext.current
    var editor by remember { mutableStateOf(false) }

    Column(Modifier.fillMaxWidth()) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).navigationBarsPadding().padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Spacer(Modifier.height(statusBarHeight() + 8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                    .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                    VeIcon("chevronLeft", size = 20.dp, tint = ve.fg)
                }
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text("MÁS", color = ve.mutedFg, style = VeText.caption(FontWeight.W600))
                    Text("Cuentas de cobro", style = VeText.display(FontWeight.W600), color = ve.fg,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
            Text("Guarda una vez y comparte el cobro desde el Conversor. Elige el país de la cuenta: cada uno pide sus propios datos.",
                color = ve.mutedFg, style = VeText.body())

            if (accounts.isEmpty()) {
                // Estado vacío CENTRADO (fix v60) con guía y jerarquía.
                Column(
                    Modifier.fillMaxWidth().fillMaxHeight().padding(vertical = 24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                ) {
                    Box(Modifier.size(64.dp).clip(RoundedCornerShape(32.dp))
                        .background(ve.muted), contentAlignment = Alignment.Center) {
                        VeIcon("landmark", size = 30.dp, tint = ve.faint)
                    }
                    Spacer(Modifier.height(14.dp))
                    Text("Aún no tienes cuentas", style = VeText.title(FontWeight.W600), color = ve.fg)
                    Spacer(Modifier.height(6.dp))
                    Text("Guarda tus datos de cobro una sola vez y comparte el cobro desde el Conversor.",
                        color = ve.mutedFg, style = VeText.body(),
                        modifier = Modifier.padding(horizontal = 24.dp),
                        textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                    Spacer(Modifier.height(18.dp))
                    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
                        .background(ve.card)
                        .border(1.dp, ve.border, RoundedCornerShape(14.dp))
                        .padding(16.dp)) {
                        Text("ASÍ FUNCIONA", color = ve.mutedFg,
                            style = VeText.caption(FontWeight.W700))
                        Spacer(Modifier.height(10.dp))
                        Step("1", "Elige el tipo de cobro",
                            "Pago móvil, transferencia o Zelle — cada país pide sus propios datos.")
                        Step("2", "Guarda los datos de la cuenta",
                            "Banco, documento y teléfono: una sola vez, solo en este teléfono.")
                        Step("3", "Cobra desde el Conversor",
                            "El cobro se arma con tus datos y el monto convertido.")
                    }
                    Spacer(Modifier.height(18.dp))
                    VeBtn("Agregar cuenta", full = true, onClick = { editor = true })
                }
            } else {
                for (country in COUNTRY_ORDER) {
                    val group = accounts.filter { it.country == country }
                    if (group.isEmpty()) continue
                    Row(verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        VeFlag(currencyOfCountry(country), size = 20)
                        Text(countryName(country).uppercase(), color = ve.mutedFg,
                            style = VeText.caption(FontWeight.W700))
                        Box(Modifier.weight(1f).height(1.dp).background(ve.border.copy(alpha = 0.6f)))
                    }
                    for (a in group) {
                        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                            .background(ve.card)
                            .border(1.dp, ve.border, RoundedCornerShape(12.dp))
                            .padding(12.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                BankBadge(a.bank, size = 28, isZelle = a.kind == PayAccountKind.ZELLE)
                                Spacer(Modifier.width(10.dp))
                                Column(Modifier.weight(1f)) {
                                    Text(a.displayLabel, style = VeText.body(FontWeight.W700),
                                        color = ve.fg, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text(a.countryLabel, color = ve.faint, style = VeText.caption())
                                }
                                if (a.isDefault) {
                                    VeIcon("star", size = 16.dp, tint = ve.warn)
                                } else {
                                    Box(Modifier.size(30.dp).clip(RoundedCornerShape(15.dp))
                                        .clickable { graph.store.setDefaultAccount(a.id) },
                                        contentAlignment = Alignment.Center) {
                                        VeIcon("star", size = 15.dp, tint = ve.faint)
                                    }
                                }
                                Box(Modifier.size(30.dp).clip(RoundedCornerShape(15.dp))
                                    .clickable {
                                        val ctx = context
                                        val cm = ctx.getSystemService(android.content.Context.CLIPBOARD_SERVICE)
                                            as android.content.ClipboardManager
                                        cm.setPrimaryClip(android.content.ClipData.newPlainText(
                                            a.displayLabel,
                                            a.displayLabel + "\n" + a.dataLines.joinToString("\n") { (l, v) -> "$l: $v" }))
                                        toast(ctx, "Datos de la cuenta copiados")
                                    }, contentAlignment = Alignment.Center) {
                                    VeIcon("copy", size = 15.dp, tint = ve.faint)
                                }
                                Box(Modifier.size(30.dp).clip(RoundedCornerShape(15.dp))
                                    .clickable { graph.store.removeAccount(a.id) },
                                    contentAlignment = Alignment.Center) {
                                    VeIcon("trash2", size = 15.dp, tint = ve.destructive)
                                }
                            }
                            for ((l, v) in a.dataLines) {
                                Row(Modifier.fillMaxWidth().padding(top = 4.dp)) {
                                    Text("$l:", color = ve.faint, style = VeText.caption(),
                                        modifier = Modifier.width(90.dp))
                                    Text(v, color = ve.fg, style = VeText.body(FontWeight.W500),
                                        modifier = Modifier.weight(1f))
                                }
                            }
                        }
                    }
                }
                VeBtn("Agregar cuenta", full = true, onClick = { editor = true })
                Spacer(Modifier.height(30.dp))
            }
        }
    }

    if (editor) {
        AccountEditorSheet(onDismiss = { editor = false })
    }
}

@Composable
private fun Step(n: String, title: String, body: String) {
    val ve = veTheme()
    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
        Box(Modifier.size(22.dp).clip(RoundedCornerShape(11.dp)).background(ve.accent),
            contentAlignment = Alignment.Center) {
            Text(n, color = ve.fg, style = VeText.caption(FontWeight.W700))
        }
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(title, style = VeText.body(FontWeight.W700), color = ve.fg)
            Text(body, color = ve.mutedFg, style = VeText.caption())
        }
    }
}

private fun countryName(c: String): String = when (c) {
    "VE" -> "Venezuela"; "CO" -> "Colombia"; "MX" -> "México"
    "US" -> "Estados Unidos"; "BR" -> "Brasil"; else -> c
}

private fun currencyOfCountry(c: String): Currency = when (c) {
    "CO" -> Currency.COP; "MX" -> Currency.MXN; "US" -> Currency.USD
    "BR" -> Currency.BRL; else -> Currency.VES
}

// ─── Alta de cuenta ─────────────────────────────────────────────────────────

@Composable
fun AccountEditorSheet(onDismiss: () -> Unit) {
    val ve = veTheme()
    val graph = remember { Graph.instance }
    val store = graph.store
    val context = androidx.compose.ui.platform.LocalContext.current

    var kind by remember { mutableStateOf(PayAccountKind.PAGO_MOVIL) }
    var country by remember { mutableStateOf("VE") }
    var label by remember { mutableStateOf("") }
    var bank by remember { mutableStateOf("") }
    var accType by remember { mutableStateOf("corriente") }
    var number by remember { mutableStateOf("") }
    var docId by remember { mutableStateOf("") }
    var docType by remember { mutableStateOf("V") }
    var phone by remember { mutableStateOf("") }
    var concept by remember { mutableStateOf("") }
    var holder by remember { mutableStateOf("") }
    var routing by remember { mutableStateOf("") }

    val docTypes = K_DOC_TYPES_BY_COUNTRY[country] ?: emptyList()
    val zelleAllowed = country == "VE" || country == "US"

    VeSheet(onDismiss = onDismiss, title = "Nueva cuenta de cobro",
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                VeBtn("Cancelar", kind = VeBtnKind.GHOST,
                    modifier = Modifier.weight(1f), onClick = onDismiss)
                VeBtn("Guardar", modifier = Modifier.weight(1f), onClick = {
                    val account = PayAccount(
                        id = store.newId(), kind = kind, bank = bank,
                        type = accType, number = number.trim(), docId = docId.trim(),
                        docType = if (docTypes.isNotEmpty()) docType else "",
                        phone = phone.trim(), concept = concept.trim(),
                        label = label.trim(), holderName = holder.trim(),
                        country = country, routing = routing.trim())
                    val missing = account.missingFields
                    if (missing.isNotEmpty()) {
                        toast(context, "Falta ${missing.joinToString(" · ")}.")
                        return@VeBtn
                    }
                    if (!store.addAccount(account)) {
                        toast(context, "No se pudo guardar la cuenta")
                        return@VeBtn
                    }
                    onDismiss()
                })
            }
        }) {
        VeEyebrow("Tipo de cobro")
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            VeChip("Pago Móvil", selected = kind == PayAccountKind.PAGO_MOVIL,
                enabled = country == "VE",
                onClick = { if (country == "VE") kind = PayAccountKind.PAGO_MOVIL })
            VeChip("Transferencia", selected = kind == PayAccountKind.TRANSFERENCIA,
                onClick = { kind = PayAccountKind.TRANSFERENCIA })
            VeChip("Zelle", selected = kind == PayAccountKind.ZELLE, enabled = zelleAllowed,
                onClick = { if (zelleAllowed) kind = PayAccountKind.ZELLE })
        }
        Spacer(Modifier.height(10.dp))
        VeEyebrow("País de la cuenta")
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            for (c in COUNTRY_ORDER) {
                VeChip(c, selected = country == c, onClick = {
                    country = c
                    docType = K_DOC_TYPES_BY_COUNTRY[c]?.firstOrNull() ?: ""
                    if (kind == PayAccountKind.PAGO_MOVIL && c != "VE") {
                        kind = PayAccountKind.TRANSFERENCIA
                    }
                    if (kind == PayAccountKind.ZELLE && !(c == "VE" || c == "US")) {
                        kind = PayAccountKind.TRANSFERENCIA
                    }
                })
            }
        }
        Spacer(Modifier.height(10.dp))
        VeInput(label, { label = it }, label = "Nombre (opcional)", hint = "Cuenta principal")
        Spacer(Modifier.height(10.dp))
        if (kind == PayAccountKind.ZELLE) {
            VeInput(holder, { holder = it }, label = "Titular (nombre completo)", hint = "Titular")
            Spacer(Modifier.height(10.dp))
            VeInput(phone, { phone = it }, label = "Correo o teléfono de EE. UU.", hint = "Zelle")
        } else {
            // Banco (selección simple por chips de los primeros + input)
            VeEyebrow("Banco")
            val banks = banksForCountry(country)
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                .background(ve.muted).clickable {
                    // selector simple: alterna entre la lista
                }.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                if (bank.isNotEmpty()) BankBadge(bank, size = 24)
                Spacer(Modifier.width(8.dp))
                Text(bank.ifEmpty { "Elige el banco" },
                    color = if (bank.isEmpty()) ve.faint else ve.fg, style = VeText.body(),
                    modifier = Modifier.weight(1f))
                VeIcon("chevronDown", size = 14.dp, tint = ve.mutedFg)
            }
            Spacer(Modifier.height(6.dp))
            // Lista compacta de bancos
            var expand by remember { mutableStateOf(false) }
            if (expand) {
                LazyColumn(Modifier.height(240.dp)) {
                    items(banks) { b ->
                        Row(Modifier.fillMaxWidth().clickable { bank = b; expand = false }
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            BankBadge(b, size = 22)
                            Spacer(Modifier.width(10.dp))
                            Text(b, style = VeText.body(), color = ve.fg)
                        }
                    }
                }
            } else {
                Text("Ver bancos", color = ve.primary, style = VeText.caption(FontWeight.W700),
                    modifier = Modifier.padding(vertical = 6.dp).clickable { expand = true })
            }
            Spacer(Modifier.height(8.dp))
            if (kind == PayAccountKind.TRANSFERENCIA) {
                if (country == "US" || country == "BR") {
                    VeInput(routing, { routing = it },
                        label = if (country == "BR") "Agência" else "Routing ABA",
                        hint = if (country == "BR") "Agência" else "Routing", keyboardDecimal = true)
                    Spacer(Modifier.height(10.dp))
                }
                if (country != "US") {
                    VeEyebrow("Tipo")
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        VeChip("Corriente", selected = accType == "corriente",
                            onClick = { accType = "corriente" })
                        VeChip("Ahorro", selected = accType == "ahorro",
                            onClick = { accType = "ahorro" })
                    }
                    Spacer(Modifier.height(10.dp))
                }
                VeInput(number, { number = it },
                    label = if (country == "MX") "CLABE (18 dígitos)" else "Número de cuenta",
                    hint = if (country == "MX") "CLABE" else "Número", keyboardDecimal = true)
                Spacer(Modifier.height(10.dp))
            }
            if (country != "US" && country != "MX" && kind == PayAccountKind.PAGO_MOVIL) {
                VeInput(phone, { phone = it }, label = "Teléfono", hint = "0414-123 4567",
                    keyboardDecimal = true)
                Spacer(Modifier.height(10.dp))
            }
            if (docTypes.isNotEmpty()) {
                VeEyebrow("Tipo de documento")
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    for (t in docTypes) {
                        VeChip(t, selected = docType == t, onClick = { docType = t })
                    }
                }
                Spacer(Modifier.height(8.dp))
                VeInput(docId, { docId = it },
                    label = if (country == "MX") "RFC" else when (docType) {
                        "CPF", "CNPJ", "CC", "CE", "NIT", "TI", "PA" -> "Documento"
                        else -> "Cédula"
                    },
                    hint = "Documento")
                Spacer(Modifier.height(10.dp))
            } else if (country == "MX") {
                VeInput(docId, { docId = it }, label = "RFC", hint = "RFC")
                Spacer(Modifier.height(10.dp))
            }
            if (kind == PayAccountKind.PAGO_MOVIL && country == "VE") {
                VeInput(concept, { concept = it }, label = "Concepto (opcional)", hint = "Concepto")
            }
        }
        Text("Datos sensibles: viven solo en este teléfono.", color = ve.faint,
            style = VeText.caption())
    }
}
