/// ─── Proveedores Riverpod de ValoraVE (patrón CalculaYa) ───────────────────
/// Flutter Riverpod 3 con notifiers manuales (sin codegen): el estado de la
/// app vive aquí. `main()` crea lo que hidrata antes del primer frame
/// (store Hive, prefs, tema, notificaciones) y lo inyecta con overrides;
/// lo demás (poller de tasas, Sala Viva, alertas) nace solo bajo demanda.
///
/// Fase 1e (orden del dueño · consolidación de estado): UNA sola capa de
/// estado. Relación de capas de abajo hacia arriba:
///   1. core/models.dart — dominio puro (fromJson tolerante, kDataVersion).
///   2. data/store.dart — AppStore: persistencia offline-first, 3 cajas
///      JSON en Hive (valorave.data · valorave.snapshots · valorave.notifs).
///   3. lib/providers/ — ESTE directorio: controladores ChangeNotifier
///      (app_state.dart: ThemeController · RatesPoller) + su DI Riverpod
///      (store · rates · room · services · shared_prefs).
///   4. Pantallas — consumen `ref.watch(...)`; jamás tocan Hive directo.
///
/// Consumo en pantallas (igual que CalculaYa):
///   class MiPantalla extends ConsumerWidget {
///     Widget build(BuildContext context, WidgetRef ref) {
///       final store = ref.watch(appStoreProvider);
library;

export 'rates_provider.dart';
export 'room_provider.dart';
export 'services_provider.dart';
export 'shared_prefs_provider.dart';
export 'store_provider.dart';
