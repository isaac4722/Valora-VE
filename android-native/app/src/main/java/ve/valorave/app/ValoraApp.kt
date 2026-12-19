package ve.valorave.app

import android.app.Application
import kotlinx.coroutines.launch
import ve.valorave.app.ui.nav.AppGraph
import ve.valorave.app.data.AppStore
import ve.valorave.app.state.ConnectivityService
import ve.valorave.app.services.NotificationsService
import ve.valorave.app.state.RatesPoller
import ve.valorave.app.state.ThemeController
import ve.valorave.app.services.WorkService

class ValoraApp : Application() {

    lateinit var graph: AppGraph
        private set

    override fun onCreate() {
        super.onCreate()
        // Offline-first: el store hidrata ANTES del primer frame.
        val store = AppStore.get(this)
        store.hydrate()
        graph = AppGraph.build(this)
        // Servicios tolerantes: si fallan, la app arranca igual.
        try { NotificationsService.init(this) } catch (_: Exception) { }
        try { WorkService.init(this) } catch (_: Exception) { }
        // Primer refresco + ciclo (no bloquea el arranque).
        graph.poller.start()
        graph.scope.launch { graph.poller.refreshNow() }
        graph.scope.launch { graph.poller.startAuto() }
    }
}

