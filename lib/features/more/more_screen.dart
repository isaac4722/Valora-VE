/// ─── Más (v30 · H-41 · v36: Historial) ─────────────────────────────────────
/// El hub de lo que no vive en la barra: SOLO los módulos autónomos —
/// Productos · Tickets · Historial · Cuentas · Respaldo (v69) · Ajustes ·
/// Actualizaciones · Privacidad y licencias. Sala en vivo y Cuentas viven
/// en sus sitios (Lista · Más — Análisis se retiró en v55) y Escanear vive
/// donde se usa (captura de Lista y ficha de Productos). Sin buscador:
/// módulos no lo necesitan.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme.dart';
import '../../core/ve_theme.dart';
import '../../core/version.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final modules = const <_ModuleItem>[
      _ModuleItem(
        icon: LucideIcons.package,
        title: 'Productos',
        body: 'Tu libro de precios por tienda y tus metas.',
        route: '/productos',
      ),
      _ModuleItem(
        icon: LucideIcons.receipt,
        title: 'Tickets',
        body: 'Las fotos de tus recibos, en orden.',
        route: '/tickets',
      ),
      // v36 (F3): el Historial de compras vive aquí — antes estaba en la
      // Lista y en el atajo de Inicio; la ruta y su estado se conservan.
      _ModuleItem(
        icon: LucideIcons.history,
        title: 'Historial',
        body: 'Tus compras cerradas, con su tasa y su tienda.',
        route: '/historial',
      ),
      _ModuleItem(
        icon: LucideIcons.wallet,
        title: 'Cuentas',
        body: 'Tus datos de cobro por país: VE · CO · MX · US · BR.',
        route: '/cuentas',
      ),
      // v69 (rediseño de Ajustes · orden del dueño): el respaldo se muda
      // del interior de Ajustes a MÓDULO PROPIO — exportar/importar
      // JSON y la zona de peligro son gestión de datos, no preferencias.
      _ModuleItem(
        icon: LucideIcons.databaseBackup,
        title: 'Respaldo',
        body: 'Tus datos en un JSON: exportar, importar, reiniciar.',
        route: '/respaldo',
      ),
      _ModuleItem(
        icon: LucideIcons.settings,
        title: 'Ajustes',
        body: 'País, tasas, conexión y apariencia.',
        route: '/ajustes',
      ),
      _ModuleItem(
        icon: LucideIcons.download,
        title: 'Actualizaciones',
        body: 'La versión nueva, descargada desde GitHub.',
        route: '/actualizaciones',
      ),
      _ModuleItem(
        icon: LucideIcons.gavel,
        title: 'Privacidad y licencias',
        body: 'Qué vive en tu teléfono y qué no.',
        route: '/legal',
      ),
    ];

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              'Más',
              style: VeText.displayNum(
                30,
                color: scheme.onSurface,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            for (final item in modules)
              _ModuleRow(item: item, last: modules.last == item),
            const SizedBox(height: 18),
            Center(
              // v40 (rescate v38 C-1): píldora de versión con punto de
              // vida — hairline radio 999 + dot neutro + labelCaps(11)
              // (antes era texto suelto: la única pantalla de cierre sin
              // la piel del sistema).
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: context.ve.colorScheme.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: context.ve.colorScheme.mutedForeground,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'ValoraVE $kAppVersionVisible',
                      style: VeText.labelCaps(
                        11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleItem {
  const _ModuleItem({
    required this.icon,
    required this.title,
    required this.body,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String body;
  final String route;
}

class _ModuleRow extends StatelessWidget {
  const _ModuleRow({required this.item, required this.last});

  final _ModuleItem item;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // v46 (COD-B7): la fila de módulo abre su ruta — botón para TalkBack.
    return Semantics(
      button: true,
      label: item.title,
      child: InkWell(
        onTap: () {
          // Pestañas del shell: cambio de rama (go); el resto se apila (push).
          const branches = {'/ajustes', '/productos'};
          if (branches.contains(item.route)) {
            context.go(item.route);
          } else {
            context.push(item.route);
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: last
                ? null
                : Border(
                    bottom: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.55),
                    ),
                  ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context.ve.colorScheme.muted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  item.icon,
                  size: 18,
                  color: context.ve.colorScheme.foreground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        item.body,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 17,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
