/// ─── Cuentas de cobro (v42 · fuera de Ajustes, en «Más») ───────────────────
/// El dueño pidió sacar Cuentas de Ajustes: es un dato operativo que se
/// consulta al cobrar, no una preferencia de la app. Vive en «Más» junto a
/// Productos/Tickets/Historial y conserva el deep link `/ajustes/cuentas`
/// (redirige aquí) para no romper atajos viejos.
library;

import 'package:flutter/material.dart';

import '../../widgets/ui.dart';
import '../settings/settings_screen.dart' show CuentasPagoMovil;

class CuentasScreen extends StatelessWidget {
  const CuentasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PushScreen(
      title: 'Cuentas de cobro',
      subtitle: 'Tus datos para cobrar o transferir, por país',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Text(
            'Guarda una vez y comparte el cobro desde el Conversor. Elige el '
            'país de la cuenta: cada uno pide sus propios datos.',
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          const CuentasPagoMovil(),
        ],
      ),
    );
  }
}
