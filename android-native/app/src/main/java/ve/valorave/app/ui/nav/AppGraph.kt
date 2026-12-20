package ve.valorave.app.ui.nav

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import ve.valorave.app.services.AlertEngine
import ve.valorave.app.data.AppStore
import ve.valorave.app.state.ConnectivityService
import ve.valorave.app.state.RatesPoller
import ve.valorave.app.state.ThemeController

/** Grafo de servicios de la sesión (paridad de los providers Riverpod). */
class AppGraph(
    val store: AppStore,
    val theme: ThemeController,
    val connectivity: ConnectivityService,
    val poller: RatesPoller,
    val scope: CoroutineScope,
) {
    val alerts: AlertEngine get() = poller.alerts

    companion object {
        fun build(context: android.content.Context): AppGraph {
            val store = AppStore.get(context)
            val theme = ThemeController(context.applicationContext)
            theme.load()
            val connectivity = ConnectivityService(context)
            try { connectivity.init() } catch (_: Exception) { }
            val poller = RatesPoller(store, context.applicationContext, connectivity)
            return AppGraph(store, theme, connectivity, poller,
                CoroutineScope(SupervisorJob() + Dispatchers.Main))
        }
    }
}


/** Acceso global al grafo de la sesión (paridad de los providers). */
object Graph {
    lateinit var instance: AppGraph
        private set

    fun init(g: AppGraph) {
        instance = g
    }
}
