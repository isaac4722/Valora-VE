/// ─── Respaldo (v69 · fuera de Ajustes, en «Más») ────────────────────────
/// El dueño pidió el REDISEÑO TOTAL de Ajustes: investigar qué queda y qué
/// se muda a «Más» como módulo independiente. El respaldo (exportar /
/// importar JSON + zona de peligro) es gestión de DATOS, no una
/// preferencia — mismo veredicto que Cuentas (v42): módulo propio del hub
/// «Más», con el panel que vivía en Ajustes (RespaldoPanel) intacto.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';

import '../../widgets/ui.dart';
import '../settings/settings_screen.dart' show RespaldoPanel;

class RespaldoScreen extends ConsumerWidget {
  const RespaldoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(appStoreProvider);

    // v60: PushScreen — notch/barras respetadas + botón atrás visible.
    // v69 (módulo «Más»): el camino MÁS ▸ Respaldo en la cabecera.
    return PushScreen(
      title: 'Respaldo',
      module: 'Más',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Text(
            'Todo lo que guardas vive en este teléfono: respáldalo en un '
            'JSON completo (listas, productos y preferencias) o recupéralo '
            'desde un archivo. La zona de peligro reinicia de verdad.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          RespaldoPanel(store: store),
        ],
      ),
    );
  }
}
