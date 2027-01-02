/// ─── Ajustes (v30 · H-42 · v32 refactor de GUI) ─────────────────────────────
/// Ajustes en UNA pantalla por secciones. v32 (orden del dueño): GUI
/// refactorizada al lenguaje «HOJA» de la app — CADA sección con UN
/// encabezado SOLO (sin dobles rótulos), filas planas del kit (ListItemTile /
/// VeToggle / VeBtn), switches Material fuera, cajas dentro de cajas fuera,
/// separación uniforme y nada encogido.
///
/// Secciones v69 (rediseño total · orden del dueño): la pantalla vuelve a
/// ser SOLO preferencias. Investigación de qué estaba y qué se muda:
/// · Respaldo → «Más» como MÓDULO PROPIO (/respaldo): exportar/importar
///   JSON y la zona de peligro son gestión de DATOS, no preferencias —
///   mismo veredicto que Cuentas (v42).
/// · Acerca de → FUERA: duplicaba a los módulos «Actualizaciones» y
///   «Privacidad y licencias» que ya viven en «Más».
/// Grupos: Básico (País y decimales · Datos y conexión) · Tasas (Tasas y
/// fuentes · Diagnóstico) · Personalización (Apariencia) · Avisos y
/// eventos (Alertas · Repetir eventos).
/// Las subpantallas v27 murieron. Fase 1: las 5 redirecciones legacy
/// `/ajustes/*` se retiraron — la app es una sola hoja desde v30.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
// v53: TextInputFormatter del teléfono VE en vivo (cuentas_pago_movil).
import 'package:flutter/services.dart' show TextInputFormatter;

import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../i18n/lang.dart'
    show applyLanguage, kLanguagePref, setLanguageSetting;
import '../../i18n/strings.g.dart' show t;
import '../../data/board.dart';
import '../../data/history_sync.dart' show completeHistoryBackfill;
import '../../data/store.dart';
import '../../services/sharing.dart';

import '../../widgets/bank_badge.dart';
import '../rates/rate_sheet.dart';
import '../../widgets/share_card.dart'
    show renderAccountPng, showShareFormatSheet;
import '../../widgets/ui.dart';
import '../../core/banks_ve.dart';
import 'app_widgets.dart' show showAppWidgetGallery;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

part 'settings_sections.dart';
part 'settings_alertas.dart';
part 'settings_system.dart';
part 'cuentas_pago_movil.dart';

/// Ajustes en UNA pantalla (v30 · H-42) con la GUI v34 reescrita: cada
/// sección vive en su PROPIA TARJETA delineada con encabezado de icono +
/// título — jerarquía de un vistazo, tamaños uniformes y cero bloques
/// planos fundidos (orden del dueño). v69 (rediseño total): SOLO
/// preferencias — Respaldo y Acerca de viven en «Más».
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // v69 (orden del dueño · «títulos o headers del mismo tamaño y
            // lugar originalmente»): Ajustes vuelve al VeTitle de 30 px
            // naciendo al ras del tope, como TODAS las pantallas del shell —
            // el camino MÁS ▸ del v60 (eyebrow sobre el título) desplazaba
            // el título ~19 px más abajo que Lista/Conversor y los headers
            // saltaban al cambiar de pestaña.
            VeTitle(child: Text(t.ajustes.titulo)),
            // ── v69 (rediseño total): la jerarquía sigue el ORDEN de uso
            // real: primero lo que define cómo funciona la app todos los
            // días (país · conexión), después las tasas y su salud,
            // después la piel, y al final los avisos. Lo que NO es
            // preferencia (Respaldo · Acerca de) ya no vive aquí.
            _AjustesGrupo(t.ajustes.grupoBasico),
            // ── v34: cada sección en su tarjeta — el índice le dice al
            // ojo dónde empieza y dónde termina cada grupo.
            // 1 · País y decimales: el foco del tablero y la escala.
            _AjustesSeccion(
              icono: LucideIcons.globe,
              titulo: t.ajustes.paisDecimales,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Pais(store: store),
                  const SizedBox(height: 8),
                  _Precision(store: store),
                ],
              ),
            ),
            // P1 · idioma de la app: la preferencia persiste en prefs
            // ('valorave.language') — el AppData de 16 claves NO se toca
            // (regla protegida del repo).
            _AjustesSeccion(
              icono: LucideIcons.languages,
              titulo: t.idioma.titulo,
              child: _FilaIdioma(store: store),
            ),
            // 2 · Datos y conexión: offline, intervalo, en vivo, widgets.
            _AjustesSeccion(
              icono: LucideIcons.wifi,
              titulo: t.ajustes.datosConexion,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DatosConexion(store: store),
                  const _AppWidgetsRow(),
                ],
              ),
            ),
            _AjustesGrupo(t.ajustes.grupoTasas),
            // 3 · Tasas y fuentes: monedas por módulo, manuales y propias.
            _AjustesSeccion(
              icono: LucideIcons.arrowLeftRight,
              titulo: t.ajustes.tasasFuentes,
              child: _Monedas(store: store),
            ),
            // 4 · Diagnóstico: salud de las fuentes, a pedido.
            _AjustesSeccion(
              icono: LucideIcons.activity,
              titulo: t.ajustes.diagnostico,
              child: const _Diagnostico(),
            ),
            const _AjustesGrupo('PERSONALIZACIÓN'),
            // 5 · Apariencia: tema y Material You.
            _AjustesSeccion(
              icono: LucideIcons.palette,
              titulo: t.ajustes.apariencia,
              child: const _Apariencia(),
            ),
            const _AjustesGrupo('AVISOS Y EVENTOS'),
            // 6 · Alertas: permiso + picos + metas + recordatorio.
            _AjustesSeccion(
              icono: LucideIcons.bell,
              titulo: t.ajustes.alertas,
              child: _Alertas(store: store),
            ),
            // 7 · Repetir eventos (v36/F10 · v55 sin bienvenida/tutorial):
            // avisos y estado de la sala — todo local, sin cuentas.
            _AjustesSeccion(
              icono: LucideIcons.rotateCcw,
              titulo: t.ajustes.repetirEventos,
              child: _ReplayEventos(store: store),
            ),
            // v69 (rediseño): pie de mudanza — quien busque el respaldo o
            // lo de «acerca de» llega a «Más» sin dar vueltas.
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'El respaldo de tus datos, las actualizaciones y la '
                'privacidad viven en «Más». Todo lo que guardas sigue en '
                'este teléfono.',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.45,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rótulo de grupo de Ajustes (v36/F10 · v69): Básico · Tasas ·
/// Personalización · Avisos y eventos. Separa las tarjetas sin añadir otra
/// caja.
class _AjustesGrupo extends StatelessWidget {
  const _AjustesGrupo(this.titulo);

  final String titulo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Text(
        titulo,
        style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
      ),
    );
  }
}

/// Tarjeta de sección de Ajustes (v34 · reescritura de la GUI): icono en
/// tile tintado + título 17, contenido dentro de una caja delineada
/// (superficie + hairline + radio 16) — la misma piel de las tarjetas del
/// Inicio. Cada sección respira separada de las demás. v59 (orden del
/// dueño): sin pista — los headers no llevan subtítulo en la app.
class _AjustesSeccion extends StatelessWidget {
  const _AjustesSeccion({
    required this.icono,
    required this.titulo,
    required this.child,
  });

  final IconData icono;
  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border.all(color: context.ve.colorScheme.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    // v40 (VIS-10): tile PLANO muted como Más/Inicio — el
                    // gradiente diagonal era el único decorativo del app
                    // (§8: sin gradientes; los demás son semánticos del
                    // tipo de tasa, orden del dueño).
                    color: context.ve.colorScheme.muted,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icono, size: 17, color: scheme.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    titulo,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// v32 · Fila plana de INTERRUPTOR del kit — sustituye a los
/// SwitchListTile de Material: título 13.5 w600, sub 11 muda con altura
/// cómoda y el VeToggle de la app a la derecha, centrado. Sin cajas.
class _FilaSwitch extends StatelessWidget {
  const _FilaSwitch({
    required this.titulo,
    required this.value,
    required this.onChanged,
    this.sub,
  });

  final String titulo;
  final String? sub;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                if (sub != null && sub!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub!,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      height: 1.35,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          // v62 (G4): el interruptor se NOMBRA — TalkBack decía «desactivado,
          // interruptor» sin saber qué apaga (WCAG 4.1.2; el label ya existía
          // en el kit y el checkout lo usaba).
          VeToggle(value: value, onChanged: onChanged, label: titulo),
        ],
      ),
    );
  }
}

/// Precisión decimal (v27 · REA CalculaYa): 2, 3 o 4 decimales. La API
/// publica 4; el usuario elige cuántos ver en tasas y resultados. v32: fila
/// plana — chips a lo ancho y nota muda, sin caja.
class _Precision extends ConsumerWidget {
  const _Precision({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // v59 (orden del dueño · precisión general): el toggle decide si la
        // escala elegida se aplica a TODA la app. APAGADO (default) el
        // sistema pinta REDONDEO — la píldora Redondeo/Preciso es cosa del
        // conversor y solo le afecta a él.
        _FilaSwitch(
          titulo: 'Aplicar la precisión en toda la app',
          sub:
              'Apagado, toda la app muestra cifras redondeadas '
              '(2 decimales). Encendido, usa la escala de abajo.',
          value: store.settings.precisionGlobal,
          onChanged: (v) => store.setPrecisionGlobal(v),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final d in const [2, 3, 4, 6]) ...[
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: d == 6 ? 0 : 6),
                  child: VeChip(
                    // v40 (A-6 de v38, nunca aterrizado): el «Preciso» del
                    // conversor son TODOS los decimales (6) — sin este chip,
                    // Ajustes no marcaba NINGUNO tras usar «Preciso».
                    // v41 (VIS-22): migrado de ChipTag al gemelo del kit
                    // (golpe 44 + Semantics).
                    active: store.settings.precision == d,
                    onTap: () => store.setPrecision(d),
                    child: Text(d == 6 ? 'Completo' : '$d decimales'),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'La escala se aplica fuera del conversor cuando el interruptor '
          'está encendido; por defecto la app queda en redondeo. El '
          'conversor tiene su propia píldora Redondeo/Preciso y no se toca '
          'desde aquí.',
          style: TextStyle(
            fontSize: 11,
            height: 1.35,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _AppWidgetsRow extends ConsumerWidget {
  const _AppWidgetsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    if (kIsWeb) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        // v32: fila plana del kit — icono · título · chevron, sin caja.
        // v46 (COD-B7): botón para TalkBack (abre la galería de widgets).
        Semantics(
          button: true,
          label: 'Abrir la galería de App Widgets',
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showAppWidgetGallery(context),
            child: Container(
              // v67 (GF-B4): fila de una sola línea a ~38 px de golpe —
              // bajo el piso 44 del producto (§9). Molde G9/v62: el alto
              // sube sin cambiar la fila visual.
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.layoutGrid,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Agregar un widget de Android',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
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
        ),
      ],
    );
  }
}

/// Datos y conexión (v17.2 · v32 GUI plana): modo offline total + cada
/// cuánto se consultan las APIs + el empujón SSE opcional. Todo vive en
/// Settings (store) y el poller lo lee en vivo. Switches del kit.
class _DatosConexion extends ConsumerWidget {
  const _DatosConexion({required this.store});
  final AppStore store;

  static const _intervalos = <int, String>{
    1: 'Cada minuto (en vivo)',
    5: 'Cada 5 minutos',
    15: 'Cada 15 minutos',
    30: 'Cada 30 minutos',
    60: 'Cada hora (ahorro máximo)',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final s = store.settings;
    final poller = ref.watch(ratesPollerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FilaSwitch(
          titulo: 'No consultar tasas automáticamente',
          sub: s.offlineMode
              ? 'Encendido: la app no consulta ninguna API. Todo sale '
                    'de tu libro y tus tasas manuales.'
              : 'Apagado: la app consulta las tasas según el intervalo '
                    'de abajo.',
          value: s.offlineMode,
          onChanged: (v) {
            store.setOfflineMode(v);
            if (v) {
              poller.stopAuto(); // offline total: sin más consultas
            } else {
              poller.markActive(); // reanuda el ciclo ya
              poller.refreshNow();
            }
          },
        ),
        if (!s.offlineMode) ...[
          const SizedBox(height: 6),
          Text(
            'Intervalo de consulta de tasas',
            style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in _intervalos.entries)
                VeChip(
                  // v41 (VIS-22): del kit (golpe 44 + Semantics).
                  active: s.pollMinutes == e.key,
                  onTap: () {
                    store.setPollMinutes(e.key);
                    poller.markActive(); // reprograma el ciclo
                  },
                  child: Text(e.value),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        // SSE en vivo (17.7): fila plana con LED de estado honesto.
        // v46 (COD-B7): botón para TalkBack (abre/edita la URL del
        // servidor) — sin botón muerto en modo offline (GF final).
        Semantics(
          button: !s.offlineMode,
          label:
              'Actualización en vivo (SSE) · ${s.sseUrl.isEmpty ? 'agregar' : 'editar'}',
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: s.offlineMode ? null : () => _askSseUrl(context, store),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Tooltip(
                    message: s.sseUrl.isEmpty
                        ? 'Sin servidor configurado'
                        : (poller.sseConnected
                              ? 'Conectado en vivo'
                              : 'Sin conexión; sigue el ciclo normal'),
                    child: Semantics(
                      label: s.sseUrl.isEmpty
                          ? 'Estado: sin servidor configurado'
                          : (poller.sseConnected
                                ? 'Estado: conectado en vivo'
                                : 'Estado: sin conexión'),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: s.sseUrl.isEmpty
                              ? scheme.outlineVariant
                              : (poller.sseConnected
                                    ? VeColors.of(context).pos
                                    : VeColors.of(context).warn),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Actualización en vivo (opcional)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.sseUrl.isEmpty
                              ? 'Apagado. Si tienes un servidor ValoraVE, pega '
                                    'su URL: las tasas llegan al instante.'
                              : '${s.sseUrl} · ${poller.sseConnected ? 'conexión activa' : 'sin conexión; el ciclo normal sigue'}',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    s.sseUrl.isEmpty ? 'Agregar' : 'Editar',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Las tasas se guardan en tu teléfono y siguen disponibles sin conexión.',
          style: TextStyle(
            fontSize: 11,
            height: 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        // UNIDAD 2 · botón manual del backfill masivo: completa el libro
        // hasta 365 días (solo días que falten) para que el calendario
        // histórico del Conversor funcione sin conexión. El mismo trabajo
        // corre solo cada semana con la app cerrada (kBackfillTask).
        _FilaBackfillHistorico(store: store),
      ],
    );
  }

  /// Diálogo de URL del servidor SSE (17.7): vacío = desactivar. El poller
  /// detecta el cambio de settings solo (listener del store).
  Future<void> _askSseUrl(BuildContext context, AppStore store) async {
    final ctrl = TextEditingController(text: store.settings.sseUrl);
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Servidor SSE en vivo'),
        // v68 (GF-A6 · Goldfish FINAL): el dispose corre cuando la RUTA se
        // desmonta de verdad (VeDisposeOwner), no en el pop — el TextField
        // vivo durante la animación de salida se reconstruía con un
        // controller ya muerto (molde _RecordEditDialog v67).
        content: VeDisposeOwner(
          onDispose: ctrl.dispose,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: 'https://tu-despliegue.valorave.app',
                  labelText: 'URL base del despliegue web',
                ),
                // v65 (G-B5 · Goldfish): Enter confirma con la URL escrita —
                // el botón «Guardar» no era alcanzable por teclado.
                onSubmitted: (_) => Navigator.of(ctx).pop(ctrl.text.trim()),
              ),
              const SizedBox(height: 10),
              const Text(
                'La app se suscribe a /api/rates/stream de ese servidor. Si falla '
                'o lo dejas vacío, el ciclo de consulta normal sigue igual.',
                style: TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (url != null) store.setSseUrl(url);
    // v68 (GF-A6): sin dispose aquí — el future resuelve en el pop y la
    // ruta aún no se desmonta; el controller lo dispone VeDisposeOwner.
  }
}

/// UNIDAD 2 · «Completar histórico offline» (Ajustes · Datos y conexión):/// corre el backfill masivo A MANO — descarga las series remotas hasta 365
/// días insertando SOLO los días que falten (lo mismo que el cron semanal
/// kBackfillTask con la app cerrada). Sin notificaciones: el aviso del
/// resultado sale por el toast, honesto («X días añadidos» o «ya
/// completo»), incluida la degradación sin red o proveedores caídos.
class _FilaBackfillHistorico extends StatefulWidget {
  const _FilaBackfillHistorico({required this.store});
  final AppStore store;

  @override
  State<_FilaBackfillHistorico> createState() => _FilaBackfillHistoricoState();
}

class _FilaBackfillHistoricoState extends State<_FilaBackfillHistorico> {
  bool _busy = false;

  Future<void> _completar() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final agregados = await completeHistoryBackfill(widget.store);
      if (!mounted) return;
      final total = agregados.values.fold<int>(0, (a, b) => a + b);
      if (total > 0) {
        showToast(context, 'Histórico completado: $total día(s) añadidos');
      } else if (widget.store.settings.offlineMode) {
        showToast(
          context,
          'Modo offline activo: no se consulta ninguna API',
          kind: ToastKind.warn,
        );
      } else {
        showToast(
          context,
          'Histórico ya completo — sin días nuevos que bajar',
          kind: ToastKind.warn,
        );
      }
    } catch (_) {
      // Degradación honesta (disco o proveedores caídos): nada se pierde,
      // el libro sigue con lo local y el cron semanal reintenta.
      if (mounted) {
        showToast(
          context,
          'No se pudo completar el histórico — reintenta con conexión',
          kind: ToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final offline = widget.store.settings.offlineMode;
    return Semantics(
      button: !offline,
      label: 'Completar histórico offline',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: offline || _busy ? null : _completar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 18,
                color: offline ? scheme.outlineVariant : scheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Completar histórico offline',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      offline
                          ? 'Requiere conexión: apaga el modo offline para '
                                'bajar las series.'
                          : 'Baja las series históricas (hasta 365 días) de '
                                'las fuentes con histórico remoto — solo los '
                                'días que falten.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Text(
                  'Completar',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: offline ? scheme.outlineVariant : scheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// P1 · selector ÚNICO de idioma (reutilizable): fila plana de Ajustes
/// que abre la hoja con las 4 opciones (sistema · es · en · pt). La
/// preferencia persiste en SharedPreferences ('valorave.language') y la
/// aplica [setLanguageSetting] — pieza única que escribe la clave (el
/// idioma es preferencia de UI: el AppData de 16 claves no se toca).
class _FilaIdioma extends StatelessWidget {
  const _FilaIdioma({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 'system' | 'es' | 'en' | 'pt' (ausente → sistema).
    final value = store.prefs?.getString(kLanguagePref) ?? 'system';
    final current = switch (value) {
      'es' => 'Español',
      'en' => 'English',
      'pt' => 'Português',
      _ => t.idioma.sistema,
    };
    return Semantics(
      button: true,
      label: '${t.idioma.titulo}: $current',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => showIdiomaSheet(context, store),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(
                LucideIcons.languages,
                size: 18,
                color: scheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.idioma.titulo,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$current · ${t.idioma.sub}',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La hoja del selector: sistema + los tres idiomas de la app, con su
/// marca en el activo y persistencia inmediata (sin botón de guardar —
/// como el resto de las hojas de preferencias de Ajustes).
Future<void> showIdiomaSheet(BuildContext context, AppStore store) async {
  final value = store.prefs?.getString(kLanguagePref) ?? 'system';
  await showVeSheet<void>(
    context: context,
    title: t.idioma.hoja,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        _OpcionIdioma(
          // Los nombres de idioma van en SU idioma (convención i18n).
          titulo: t.idioma.sistema,
          sub: t.idioma.sistemaSub,
          activa: value == 'system',
          icono: LucideIcons.smartphone,
          alElegir: () => _elegirIdioma(context, store, 'system'),
        ),
        _OpcionIdioma(
          titulo: 'Español',
          sub: 'Español (Venezuela) — idioma base de la app.',
          activa: value == 'es',
          icono: null,
          alElegir: () => _elegirIdioma(context, store, 'es'),
        ),
        _OpcionIdioma(
          titulo: 'English',
          sub: 'English — follows the app in English.',
          activa: value == 'en',
          icono: null,
          alElegir: () => _elegirIdioma(context, store, 'en'),
        ),
        _OpcionIdioma(
          titulo: 'Português',
          sub: 'Português — alinhado con BRL / Pix.',
          activa: value == 'pt',
          icono: null,
          alElegir: () => _elegirIdioma(context, store, 'pt'),
        ),
      ],
    ),
  );
}

Future<void> _elegirIdioma(
  BuildContext context,
  AppStore store,
  String value,
) async {
  final prefs = store.prefs;
  if (prefs != null) {
    await setLanguageSetting(value, prefs);
  } else {
    // Sin prefs (host de pruebas): aplica al runtime sin persistir.
    await applyLanguage(value);
  }
  if (context.mounted) {
    Navigator.of(context).pop();
    showToast(context, t.idioma.aplicado);
  }
}

class _OpcionIdioma extends StatelessWidget {
  const _OpcionIdioma({
    required this.titulo,
    required this.sub,
    required this.activa,
    required this.alElegir,
    this.icono,
  });

  final String titulo;
  final String sub;
  final bool activa;
  final VoidCallback alElegir;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: alElegir,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            if (icono != null) ...[
              Icon(icono, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (activa)
              Icon(LucideIcons.check, size: 16, color: scheme.primary),
          ],
        ),
      ),
    );
  }
}
