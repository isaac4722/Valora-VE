package ve.valorave.app

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import ve.valorave.app.ui.nav.AppGraph
import ve.valorave.app.ui.nav.Graph
import ve.valorave.app.ui.nav.ValoraRoot

class MainActivity : ComponentActivity() {

    /** Deep link pendiente de consumir (QR de sala / notificación). */
    private var pendingLink by mutableStateOf<String?>(null)

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        Graph.init((application as ValoraApp).graph)
        pendingLink = extractLink(intent)
        setContent {
            ValoraRoot(pendingLink = pendingLink, onLinkConsumed = { pendingLink = null })
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        extractLink(intent)?.let { pendingLink = it }
    }

    private fun extractLink(intent: Intent?): String? {
        val data = intent?.data ?: return null
        if (data.scheme != "valorave") return null
        return data.toString()
    }
}
