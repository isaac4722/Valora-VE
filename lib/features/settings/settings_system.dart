/// ─── Ajustes · repetir eventos (parte de settings_screen.dart) ─────────
/// v36 (F10): eventos ya ocurridos que el usuario puede repetir — avisos
/// leídos y estado de la sala. Todo local. v55: sin bienvenida ni tutorial
/// (retirados por orden del dueño). v69 (rediseño de Ajustes): el panel de
/// respaldo que vivía aquí se mudó a su módulo propio — Fase 3 lo consolida
/// en respaldo_screen.dart (features/settings/, archivo autosuficiente).
part of 'settings_screen.dart';

/// v36 (F10): eventos ya ocurridos que el usuario puede repetir — avisos
/// leídos y estado de la sala. Todo local. v55: sin bienvenida ni tutorial
/// (retirados por orden del dueño).
class _ReplayEventos extends ConsumerWidget {
  const _ReplayEventos({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return VeGroup(
      semantic: 'Repetir eventos y reactivar avisos',
      children: [
        ListItemTile(
          label: const Text('Marcar avisos como no leídos'),
          sub: const Text(
            'Vuelve a ver los avisos del centro de notificaciones.',
          ),
          showChevron: true,
          semantic: 'Marcar avisos como no leídos',
          onTap: () {
            store.markAllUnread();
            showToast(
              context,
              'Avisos marcados como no leídos',
              kind: ToastKind.ok,
            );
          },
        ),
        ListItemTile(
          label: const Text('Reiniciar estado de la sala'),
          sub: const Text(
            'Sale de la sala y vuelve a mostrar el lobby de conexión.',
          ),
          showChevron: true,
          semantic: 'Reiniciar estado de la sala',
          onTap: () async {
            await ref.read(roomControllerProvider).leave();
            if (!context.mounted) return;
            showToast(context, 'Sala reiniciada', kind: ToastKind.ok);
          },
        ),
      ],
    );
  }
}
