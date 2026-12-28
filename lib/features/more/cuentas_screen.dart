/// ─── Cuentas de cobro (v42 · fuera de Ajustes, en «Más») ───────────────────
/// El dueño pidió sacar Cuentas de Ajustes: es un dato operativo que se
/// consulta al cobrar, no una preferencia de la app. Vive en «Más» junto a
/// Productos/Tickets/Historial (Fase 1: el deep link legacy
/// `/ajustes/cuentas` fue retirado; la ruta canónica es `/cuentas`).
///
/// v60 (orden del dueño · estado vacío): sin cuentas, la pantalla deja de
/// ser una caja alineada a la izquierda en un rincón — el mensaje y la
/// ilustración se CENTRAN vertical y horizontalmente y el estado se
/// ENRIQUECE con pasos de guía jerárquicos (tipo → datos → cobro) y su
/// acción directa.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/providers/providers.dart';

import '../../core/theme.dart';
import '../../data/store.dart';
import '../../widgets/ui.dart';
import '../settings/settings_screen.dart'
    show CuentasPagoMovil, abrirAltaCuenta;

class CuentasScreen extends ConsumerWidget {
  const CuentasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(appStoreProvider);
    final vacio = store.data.accounts.isEmpty;

    // v60: el estado VACÍO ocupa la pantalla completa centrada; con
    // cuentas, la lista de siempre (intro + países + alta).
    return PushScreen(
      title: 'Cuentas de cobro',
      // v60 (módulo «Más»): el camino MÁS ▸ Cuentas en la cabecera.
      module: 'Más',
      child: vacio
          ? _CuentasVacias(store: store)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Text(
                  'Guarda una vez y comparte el cobro desde el Conversor. '
                  'Elige el país de la cuenta: cada uno pide sus propios '
                  'datos.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                const CuentasPagoMovil(),
              ],
            ),
    );
  }
}

/// v60 (orden del dueño · estado vacío enriquecido): la pantalla sin
/// cuentas se centra VERTICAL y HORIZONTALMENTE y guía con una jerarquía
/// clara: medallón + título + tres pasos (1 tipo · 2 datos · 3 cobro) +
/// acción directa. El espacio se aprovecha en lugar de dejarse vacío.
class _CuentasVacias extends StatelessWidget {
  const _CuentasVacias({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget paso(int n, IconData icono, String titulo, String detalle) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: 0.10),
              ),
              child: Text(
                '$n',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(icono, size: 14, color: scheme.primary),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    detalle,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  // Ilustración: medallón del banco con tinte propio.
                  Container(
                    width: 76,
                    height: 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.primary.withValues(alpha: 0.10),
                    ),
                    child: Icon(
                      LucideIcons.landmark,
                      size: 32,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Aún no tienes cuentas',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Guarda tus datos de cobro una sola vez y comparte el '
                    'cobro desde el Conversor.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Guía jerárquica: los tres pasos del cobro.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'ASÍ FUNCIONA',
                          style: VeText.labelCaps(
                            11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        paso(
                          1,
                          LucideIcons.wallet,
                          'Elige el tipo de cobro',
                          'Pago móvil, transferencia o Zelle — cada país pide '
                              'sus propios datos.',
                        ),
                        paso(
                          2,
                          LucideIcons.landmark,
                          'Guarda los datos de la cuenta',
                          'Banco, documento y teléfono: una sola vez, solo en '
                              'este teléfono.',
                        ),
                        paso(
                          3,
                          LucideIcons.share2,
                          'Cobra desde el Conversor',
                          'El cobro se arma con tus datos y el monto '
                              'convertido.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Acción directa: la misma ALTA de Ajustes (una sola
                  // verdad, v60).
                  VeBtn(
                    variant: VeBtnVariant.primary,
                    size: VeBtnSize.md,
                    icon: LucideIcons.plus,
                    onPressed: () => abrirAltaCuenta(context, store),
                    child: const Text('Agregar cuenta'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
