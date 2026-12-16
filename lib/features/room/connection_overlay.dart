/// ─── Overlay de conexión (v52 · prototipo visual «Sala en vivo») ────────────
/// Cortina a pantalla completa durante UNIRSE / CREAR: el ícono del modo con
/// anillos expandiéndose, el título honesto de la operación y los PASOS con
/// sus tres estados (espera · activo girando · hecho). Si algo falla, la caja
/// de error toma el plano con «Reintentar» — el usuario nunca mira un spinner
/// mudo. Reemplaza la fila «Conectando por…» del lobby v39: es lo que el
/// dueño pidió replicar del prototipo.
library;

import 'package:flutter/material.dart';

import '../../core/theme.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';
import 'package:valorave/room/room_transport.dart';

/// Estado de un paso del overlay.
enum VeStep { wait, active, done, fail }

/// Overlay de conexión sobre [child]. Se construye DENTRO de la pantalla
/// (Stack) — no usa Navigator para no romper el flujo de atrás.
class VeConnOverlay extends StatefulWidget {
  const VeConnOverlay({
    super.key,
    required this.visible,
    required this.mode,
    required this.title,
    required this.steps,
    required this.error,
    this.labels,
    this.onCancel,
    this.onRetry,
  });

  /// true mientras la operación vive (el overlay tapa la pantalla).
  final bool visible;

  /// Modo activo: su ícono e identidad viajan al plano.
  final RoomMode mode;

  /// Título de la operación («Unirme a una sala» · «Crear tu sala»).
  final String title;

  /// Pasos con su estado (índice → estado).
  final List<VeStep> steps;

  /// v53: textos de los pasos EXPLÍCITOS ([kVeConnJoinSteps] ·
  /// [kVeConnCreateSteps]) — null = los de unirse (compatibilidad).
  final List<String>? labels;

  /// Error humano a la vista (null = sin error): caja con Reintentar.
  final String? error;

  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  @override
  State<VeConnOverlay> createState() => _VeConnOverlayState();
}

class _VeConnOverlayState extends State<VeConnOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rings = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    // v53: los anillos solo respiran con la operación VIVA — visible y
    // sin error (antes el ticker corría aunque la cortina estuviera
    // guardada: frames gastados en toda la visita a Unirse/Crear).
    if (widget.visible && widget.error == null) _rings.repeat();
  }

  @override
  void didUpdateWidget(covariant VeConnOverlay old) {
    super.didUpdateWidget(old);
    final running = widget.visible && widget.error == null;
    if (running && !_rings.isAnimating) {
      _rings.repeat();
    } else if (!running && _rings.isAnimating) {
      _rings.stop();
    }
  }

  @override
  void dispose() {
    _rings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final ink = VeColors.of(context);
    final reduce = MediaQuery.of(context).disableAnimations;

    // v53 (bug latente): el hijo del AnimatedSwitcher NO puede ser un
    // Positioned — el switcher lo envuelve en FadeTransition y el
    // Positioned pierde a su Stack (ParentData error la PRIMERA vez que
    // la cortina se mostraba; ningún test/golden la había pintado).
    // El Positioned.fill vive AHORA en la raíz: el padre es el Stack de
    // la pantalla, como corresponde.
    return Positioned.fill(
      child: AnimatedSwitcher(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
        switchInCurve: kEaseVe,
        child: widget.visible
            // v54 (GF-B5): la cortina es MODAL para TalkBack — scope propio
            // (el lector ya no pasea el formulario oculto detrás) y el
            // título anuncia sus cambios (liveRegion).
            ? Semantics(
                container: true,
                scopesRoute: true,
                explicitChildNodes: true,
                child: DecoratedBox(
                  key: const ValueKey('conn-on'),
                  // Cortina: el plano de la pantalla se ve atenuado detrás.
                  decoration: BoxDecoration(
                    color: scheme.background.withValues(alpha: 0.92),
                  ),
                  child: SafeArea(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 330),
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: scheme.card,
                            border: Border.all(color: scheme.border),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Ícono del modo con anillos expandiéndose.
                              Center(
                                child: SizedBox(
                                  width: 78,
                                  height: 78,
                                  child: AnimatedBuilder(
                                    animation: _rings,
                                    builder: (_, _) => CustomPaint(
                                      painter: _RingsPainter(
                                        progress: reduce ? 0.0 : _rings.value,
                                        color: scheme.primary,
                                      ),
                                      child: Center(
                                        child: Icon(
                                          _iconOf(widget.mode),
                                          size: 30,
                                          color: scheme.foreground,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Center(
                                // v54 (GF-B5): el cambio de paso se ANUNCIA.
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    widget.title,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: scheme.foreground,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Center(
                                child: Text(
                                  'Conectando por ${widget.mode.label}',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13.5,
                                    color: scheme.mutedForeground,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              // Los pasos, uno por línea.
                              for (var i = 0; i < widget.steps.length; i++) ...[
                                _StepRow(
                                  label:
                                      (widget.labels ??
                                      _stepsFor(widget.steps.length))[i],
                                  state: widget.steps[i],
                                ),
                                if (i < widget.steps.length - 1)
                                  const SizedBox(height: 10),
                              ],
                              // Caja de error honesta (con reintentar).
                              if (widget.error != null) ...[
                                const SizedBox(height: 14),
                                // v54 (GF-B5): el error se ANUNCIA en vivo.
                                Semantics(
                                  liveRegion: true,
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: ink.neg.withValues(alpha: 0.06),
                                      border: Border.all(
                                        color: ink.neg.withValues(alpha: 0.35),
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              LucideIcons.triangleAlert,
                                              size: 17,
                                              color: ink.neg,
                                            ),
                                            const SizedBox(width: 7),
                                            Text(
                                              'No se pudo conectar',
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: ink.neg,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          widget.error!,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 13.5,
                                            height: 1.45,
                                            color: scheme.mutedForeground,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              // Cancelar — o Reintentar si la operación falló
                              // (la caja de error viaja en [error]; v53 la
                              // pantalla FINALLY la usa: «Reintentar» era
                              // código muerto que nadie alcanzaba).
                              TextButton(
                                onPressed: widget.error != null
                                    ? widget.onRetry
                                    : widget.onCancel,
                                child: Text(
                                  widget.error != null
                                      ? 'Reintentar'
                                      : 'Cancelar',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : const SizedBox.shrink(key: ValueKey('conn-off')),
      ),
    );
  }
}

/// Pasos por operación (los textos del prototipo, es-VE).
/// v53: el overlay recibe los textos EXPLÍCITOS del caller — antes los
/// adivinaba por la LONGITUD de la lista de estados y, como ambas miden
/// 3, el creador veía los pasos del invitado («Buscando al anfitrión» en
/// pantalla de crear) y `_kCreateSteps` era código muerto.
const List<String> kVeConnJoinSteps = [
  'Buscando al anfitrión',
  'Sincronizando la lista',
  'En la sala',
];
const List<String> kVeConnCreateSteps = [
  'Generando el código',
  'Abriendo el canal',
  'Esperando invitados',
];

/// Textos por defecto (compatibilidad): los pasos de UNIRSE.
List<String> _stepsFor(int n) =>
    n == kVeConnJoinSteps.length ? kVeConnJoinSteps : kVeConnCreateSteps;

IconData _iconOf(RoomMode m) => switch (m) {
  RoomMode.cerca => LucideIcons.radioTower,
  RoomMode.wifi => LucideIcons.router,
  RoomMode.bt => LucideIcons.bluetooth,
  RoomMode.servidor => LucideIcons.server,
};

/// Anillos expandiéndose alrededor del ícono (el radar del prototipo,
/// versión contenido): cada anillo nace en el centro y se desvanece.
class _RingsPainter extends CustomPainter {
  _RingsPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (var ring = 0; ring < 3; ring++) {
      final t = (progress + ring / 3) % 1.0;
      final radius = 12 + t * (size.shortestSide / 2 - 8);
      final opacity = (1 - t) * 0.5;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) => true;
}

/// Fila de un paso: punto (espera) · anillo girando (activo) · check
/// (hecho) · neg (falló).
class _StepRow extends StatelessWidget {
  const _StepRow({required this.label, required this.state});

  final String label;
  final VeStep state;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final ink = VeColors.of(context);
    return Row(
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child: switch (state) {
            VeStep.wait => Center(
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: scheme.border,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            VeStep.active => const Padding(
              padding: EdgeInsets.all(1.5),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            VeStep.done => Icon(LucideIcons.check, size: 17, color: ink.pos),
            VeStep.fail => Icon(LucideIcons.x, size: 17, color: ink.neg),
          },
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: state == VeStep.active
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: state == VeStep.wait
                  ? scheme.mutedForeground
                  : scheme.foreground,
            ),
          ),
        ),
      ],
    );
  }
}
