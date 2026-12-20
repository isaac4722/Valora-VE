package ve.valorave.app.ui.scanner

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.navigation.NavHostController
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.common.HybridBinarizer
import ve.valorave.app.ui.kit.hapticMedium
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.ui.lista.ScanResult
import ve.valorave.app.ui.kit.VeBtn
import ve.valorave.app.ui.kit.VeBtnKind
import ve.valorave.app.ui.kit.VeIcon
import ve.valorave.app.ui.theme.VeText
import androidx.lifecycle.compose.LocalLifecycleOwner
import ve.valorave.app.ui.kit.statusBarHeight

// ─── Escáner (scanner_screen.dart + roi_scanner.dart) ────────────────────────
// CameraX + ZXing: ventana 72 % ancho × 32 % alto; QR-only o códigos de barras.

@Composable
fun ScannerScreen(nav: NavHostController, qrOnly: Boolean) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    var hasPermission by remember {
        mutableStateOf(ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED)
    }
    var error by remember { mutableStateOf<String?>(null) }
    var torch by remember { mutableStateOf(false) }
    var lastCode by remember { mutableStateOf<String?>(null) }
    var lastAt by remember { mutableStateOf(0L) }
    val camera = remember { mutableStateOf<androidx.camera.core.Camera?>(null) }

    val permLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()) {
        hasPermission = it
        if (!it) error = "permiso"
    }

    fun emit(code: String) {
        val now = System.currentTimeMillis()
        if (code == lastCode && now - lastAt < 800) return
        lastCode = code; lastAt = now
        hapticMedium(context)
        try {
            val tone = android.media.ToneGenerator(android.media.AudioManager.STREAM_NOTIFICATION, 60)
            tone.startTone(android.media.ToneGenerator.TONE_PROP_BEEP, 120)
        } catch (_: Exception) { }
        ScanResult.code.value = code
        nav.popBackStack()
    }

    Box(Modifier.fillMaxSize().background(Color.Black)) {
        if (!hasPermission) {
            Column(Modifier.fillMaxSize().padding(30.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center) {
                VeIcon("scanLine", size = 30.dp, tint = Color.White)
                Spacer(Modifier.height(12.dp))
                Text(if (error == "permiso") "Falta el permiso de cámara" else "La cámara no está disponible",
                    color = Color.White, style = VeText.body(FontWeight.W600),
                    textAlign = TextAlign.Center)
                Spacer(Modifier.height(14.dp))
                VeBtn("Abrir ajustes", onClick = {
                    context.startActivity(android.content.Intent(
                        android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        android.net.Uri.parse("package:${context.packageName}"))
                        .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK))
                })
                Spacer(Modifier.height(8.dp))
                VeBtn("Escribir el código a mano", kind = VeBtnKind.GHOST,
                    onClick = {
                        ScanResult.code.value = "__manual__"
                        nav.popBackStack()
                    })
            }
        } else {
            AndroidView(
                factory = { ctx ->
                    val previewView = PreviewView(ctx)
                    val providerFuture = ProcessCameraProvider.getInstance(ctx)
                    providerFuture.addListener({
                        try {
                            val provider = providerFuture.get()
                            val preview = Preview.Builder().build().also {
                                it.setSurfaceProvider(previewView.surfaceProvider)
                            }
                            val reader = MultiFormatReader().apply {
                                val hints = mapOf(
                                    DecodeHintType.POSSIBLE_FORMATS to
                                        (if (qrOnly) listOf(BarcodeFormat.QR_CODE)
                                        else listOf(BarcodeFormat.EAN_13, BarcodeFormat.EAN_8, BarcodeFormat.CODE_128)),
                                )
                                setHints(hints)
                            }
                            val analysis = ImageAnalysis.Builder()
                                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                                .build()
                            analysis.setAnalyzer(ContextCompat.getMainExecutor(ctx)) { proxy ->
                                decode(proxy, qrOnly) { code ->
                                    if (code != null) emit(code)
                                }
                                proxy.close()
                                reader.reset()
                            }
                            provider.unbindAll()
                            camera.value = provider.bindToLifecycle(
                                lifecycleOwner, CameraSelector.DEFAULT_BACK_CAMERA, preview, analysis)
                        } catch (_: Exception) {
                            error = "camara"
                        }
                    }, ContextCompat.getMainExecutor(ctx))
                    previewView
                },
                modifier = Modifier.fillMaxSize(),
            )
            // Máscara + marco (72 % ancho × 32 % alto)
            Column(Modifier.fillMaxSize()) {
                Box(Modifier.fillMaxWidth().weight(0.34f).background(Color.Black.copy(alpha = 0.55f)))
                Row(Modifier.fillMaxWidth().weight(0.32f)) {
                    Box(Modifier.weight(0.14f).fillMaxSize().background(Color.Black.copy(alpha = 0.55f)))
                    Box(Modifier.weight(0.72f).fillMaxSize())
                    Box(Modifier.weight(0.14f).fillMaxSize().background(Color.Black.copy(alpha = 0.55f)))
                }
                Box(Modifier.fillMaxWidth().weight(0.34f).background(Color.Black.copy(alpha = 0.55f)))
            }
            Text(
                if (qrOnly) "Apunta al QR — solo se lee el recuadro"
                else "Apunta al código de barras — solo se lee el recuadro",
                color = Color.White, style = VeText.body(),
                modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = 130.dp),
                textAlign = TextAlign.Center)
        }

        // Barra superior
        Row(Modifier.fillMaxWidth().padding(top = statusBarHeight() + 12.dp, start = 12.dp, end = 12.dp),
            verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable { nav.popBackStack() }, contentAlignment = Alignment.Center) {
                VeIcon("x", size = 20.dp, tint = Color.White)
            }
            Spacer(Modifier.weight(1f))
            Text(if (qrOnly) "Escanear QR" else "Escanear código",
                color = Color.White, style = VeText.body(FontWeight.W700))
            Spacer(Modifier.weight(1f))
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(20.dp))
                .clickable {
                    torch = !torch
                    camera.value?.cameraControl?.enableTorch(torch)
                }, contentAlignment = Alignment.Center) {
                VeIcon("power", size = 18.dp, tint = if (torch) Color(0xFFF0A560) else Color.White)
            }
        }

        // Escribir a mano
        Box(Modifier.align(Alignment.BottomCenter).padding(bottom = 60.dp)) {
            VeBtn("Escribir el código a mano",
                kind = VeBtnKind.SECONDARY, onClick = {
                    ScanResult.code.value = "__manual__"
                    nav.popBackStack()
                })
        }
    }

    LaunchedEffect(Unit) {
        if (!hasPermission) permLauncher.launch(Manifest.permission.CAMERA)
    }
}

/** Decodifica el frame YUV con ZXing (o QR para invitaciones). */
private fun decode(proxy: ImageProxy, qrOnly: Boolean, onCode: (String?) -> Unit) {
    try {
        val plane = proxy.planes[0]
        val buffer = plane.buffer
        val bytes = ByteArray(buffer.remaining())
        buffer.get(bytes)
        val width = proxy.width
        val height = proxy.height
        // ROI central 72% × 32%
        val roiW = (width * 0.72).toInt()
        val roiH = (height * 0.32).toInt()
        val left = (width - roiW) / 2
        val top = (height - roiH) / 2
        val source = PlanarYUVLuminanceSource(
            bytes, width, height, left, top, roiW, roiH, false)
        val bitmap = BinaryBitmap(HybridBinarizer(source))
        val reader = MultiFormatReader().apply {
            setHints(mapOf(DecodeHintType.POSSIBLE_FORMATS to
                (if (qrOnly) listOf(BarcodeFormat.QR_CODE)
                else listOf(BarcodeFormat.EAN_13, BarcodeFormat.EAN_8, BarcodeFormat.CODE_128))))
        }
        val result = try { reader.decodeWithState(bitmap) } catch (_: Exception) { null }
        onCode(result?.text)
    } catch (_: Exception) {
        onCode(null)
    }
}
