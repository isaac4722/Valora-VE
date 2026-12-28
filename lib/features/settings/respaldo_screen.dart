/// ─── Respaldo (v69 · módulo de «Más» · Fase 3: vive en settings/) ──────────
/// El respaldo es gestión de DATOS, no una preferencia (veredicto v69,
/// mismo que Cuentas v42): la RUTA es /respaldo desde el hub «Más», pero su
/// CÓDIGO vive aquí — Fase 3 (orden del dueño): la configuración de respaldo
/// se UNIFICA en features/settings/ en un archivo propio y autosuficiente
/// (antes el panel viajaba como `part` de settings_screen.dart y la pantalla
/// vivía en features/more/ con un import cruzado).
///
/// Qué se conserva (orden del dueño · Fase 3):
/// · Exportar/importar JSON con los DOS modos: Reemplazar (sustitución
///   completa, conserva el tablero vivo) y Fusionar (unión por id).
/// · Respaldo semanal automático en disco con retención de 4 archivos
///   (workmanager · solo nativo; en web no hay filesystem).
/// · Zona de peligro: borrar todos los datos.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/providers/providers.dart';

import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/backup.dart';
import '../../data/store.dart';
import '../../services/sharing.dart';
import '../../services/ticket_files.dart';
import '../../widgets/export_sheet.dart';
import '../../widgets/ui.dart';

/// Pantalla /respaldo (hub «Más»): intro honesta + panel completo.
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
          // Fase 3: el respaldo semanal automático (retención 4) es parte
          // del contrato del módulo — en nativo se dice aquí, donde el
          // usuario busca sus respaldos; en web no existe filesystem.
          if (!kIsWeb) ...[
            const SizedBox(height: 8),
            Text(
              'Además, cada semana la app guarda un respaldo automático en '
              'su carpeta de documentos y conserva los 4 más recientes.',
              style: TextStyle(
                fontSize: 11,
                height: 1.45,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 14),
          RespaldoPanel(store: store),
        ],
      ),
    );
  }
}

/// Ancla respaldo: export/import (replace|merge) + zona peligro. v69
/// (rediseño de Ajustes): el panel es PÚBLICO — ya no vive en Ajustes sino
/// como MÓDULO PROPIO de «Más» (/respaldo), porque exportar/importar/
/// reiniciar DATOS no es una preferencia (mismo veredicto que Cuentas,
/// v42). Fase 3: consolidado aquí con su pantalla.
class RespaldoPanel extends StatelessWidget {
  const RespaldoPanel({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = VeColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: VeBtn(
            variant: VeBtnVariant.primary,
            icon: LucideIcons.share,
            onPressed: () => showExportSheet(
              context,
              ExportSpec(
                title: 'Respaldo de tus datos',
                subtitle: 'JSON completo: listas, productos y preferencias',
                formats: [
                  ExportFormat(
                    icon: Icons.data_object,
                    label: 'JSON',
                    hint: 'Todo tu historial en un archivo',
                    // v28 · JSON = TEXTO: se copia o se guarda; jamás abre
                    // el share nativo.
                    kind: ExportKind.texto,
                    run: (mode) async {
                      final name =
                          'backup-valorave-${SnapshotPoint.dayKey(DateTime.now())}.json';
                      // v20.4: las fotos-archivo viajan en el bloque
                      // ticketFiles (el JSON de estado queda como siempre;
                      // las fotos no se pierden).
                      final text = exportBackupJson(
                        store.data,
                        ticketFiles: await collectTicketFiles(store.data),
                      );
                      if (mode == ExportMode.guardar) {
                        final path = await downloadText(text, fileName: name);
                        return path == null
                            ? 'No se pudo guardar el respaldo.'
                            : 'Guardado en: $path';
                      }
                      return copiarTexto(text, 'Respaldo copiado');
                    },
                  ),
                ],
              ),
            ),
            child: const Text('Exportar respaldo JSON'),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: VeBtn(
                variant: VeBtnVariant.secondary,
                onPressed: () => _import(context, merge: false),
                child: const Text('Reemplazar'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: VeBtn(
                variant: VeBtnVariant.secondary,
                onPressed: () => _import(context, merge: true),
                child: const Text('Fusionar'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Fusionar suma por id y no toca tu lista ni tus ajustes. '
          'Reemplazar conserva el tablero vivo.',
          style: TextStyle(
            fontSize: 11,
            height: 1.4,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        // ── Zona de peligro (v32: tinta negativa sobre el papel, sin caja).
        Text(
          'Zona de peligro',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: ink.neg,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: VeBtn(
            variant: VeBtnVariant.secondary,
            icon: LucideIcons.trash2,
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('¿Borrar todo?'),
                  content: const Text(
                    'Se borran productos, compras, lista y plantillas. El '
                    'tablero de tasas se conserva.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: ink.neg),
                      onPressed: () {
                        store.resetAll();
                        Navigator.pop(ctx);
                      },
                      child: const Text('Borrar todo'),
                    ),
                  ],
                ),
              );
            },
            child: Text(
              'Borrar todos mis datos',
              style: TextStyle(color: ink.neg),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _import(BuildContext context, {required bool merge}) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked.isEmpty) return;
    final raw = await picked.single.readAsBytes().then(
      (b) => utf8.decode(b, allowMalformed: true),
    );
    final result = importBackup(store.data, raw, merge: merge);
    if (!result.ok) {
      if (context.mounted) {
        showToast(
          context,
          result.error ?? 'Archivo de respaldo inválido',
          kind: ToastKind.error,
        );
      }
      return;
    }
    // v57 (Goldfish): UNA sola verdad (§1.4) — importBackup ya fusiona o ya
    // construye el replace (manualPairRates/customRates/accounts por
    // CONSTRUCCIÓN, no por copia manual); la UI ya NO recomputa nada. Antes
    // el merge corría DOS veces por import (dedupe O(records²) doble) y el
    // replace reconstruido a mano era la familia COD-1 esperando su próximo
    // bug (el fix v44 tocó backup.dart y esta copia quedó alineada de suerte).
    final data = result.data;
    if (data == null) return;
    final c = result.counts ?? const <String, int>{};
    int cnt(String k) => c[k] ?? 0;
    String plural(int n, String one, String many) =>
        '$n ${n == 1 ? one : many}';

    // v20.4: restaurar las fotos-archivo del bloque ticketFiles si viene.
    final tfRaw = (jsonDecode(raw) as Map)['ticketFiles'];
    if (tfRaw is Map && tfRaw.isNotEmpty) {
      await restoreTicketFiles(Map<String, dynamic>.from(tfRaw));
    }
    store.replaceAll(data);
    if (context.mounted) {
      if (merge) {
        // v23.3: tasas propias y cuentas solo cuando entraron (toast corto).
        final extra = [
          if (cnt('customRates') > 0)
            plural(cnt('customRates'), 'tasa', 'tasas'),
          if (cnt('accounts') > 0) plural(cnt('accounts'), 'cuenta', 'cuentas'),
        ].join(', ');
        showToast(
          context,
          'Fusión: ${plural(cnt('products'), 'producto nuevo', 'productos nuevos')}, '
          '${plural(cnt('records'), 'registro', 'registros')}, '
          '${plural(cnt('transactions'), 'movimiento', 'movimientos')}, '
          '${plural(cnt('purchases'), 'compra', 'compras')}'
          '${extra.isEmpty ? '' : ', $extra'}',
          kind: ToastKind.ok,
        );
      } else {
        showToast(
          context,
          'Reemplazo: ${plural(cnt('products'), 'producto', 'productos')}, '
          '${plural(cnt('purchases'), 'compra', 'compras')}',
          kind: ToastKind.ok,
        );
      }
    }
  }
}
