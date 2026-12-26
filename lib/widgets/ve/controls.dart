/// ─── Controles «Ve» · Material 3 nativo (v25 «HOJA») ──────────────────────
/// Botones, chips, badges, inputs y selectores del lenguaje «HOJA»:
/// píldoras SIN borde, tinta sólida solo donde importa (primario, chip
/// activo, tecla de keypad), inputs SUBRAYADOS y badges SOLO de texto.
/// Construidos sobre Material 3 PURO (InkWell/Material/TextField/MenuAnchor).
///
/// Medidas v25 (regla del dueño):
///   Btn   sm 36 · md 44 · lg 52 px, píldora 999, primary = tinta sólida
///   IconBtn plano · hover tonal circular · pista ≥44
///   Chip  h 28 · pill 999 · activo = tinta sólida · inactivo tonal muted
///   Badge solo-texto caps 11px w600 + punto opcional (SIN fondo)
///   Toggle 32×18 · Checkbox circular · Stepper sin caja
///   Input 36 SUBRAYADO (reposo 1px · foco 2px tinta)
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme.dart';
import '../../core/ve_theme.dart';

// ─────────────────────────────────────────────────────────────── Botones ───

/// Variante visual de [VeBtn], 1:1 con el `Btn` del prototipo.
enum VeBtnVariant { primary, secondary, ghost, danger }

/// Tamaño de [VeBtn] (sm 36 · md 44 · lg 52 px — v53: el doc decía
/// 28/36/44 y mentía desde v32).
enum VeBtnSize { sm, md, lg }

/// Botón del sistema sobre [_VeRawButton] — Material 3 puro con la piel
/// «HOJA».
///
/// - primary: píldora de TINTA sólida (fg) con texto bg.
/// - secondary: tonal muted SIN borde, hover en `--hover`.
/// - ghost: sin fill; texto fg, hover en `--hover`.
/// - danger: tonal neg 10 % SIN borde con texto neg.
class VeBtn extends StatelessWidget {
  const VeBtn({
    super.key,
    required this.onPressed,
    required this.child,
    this.variant = VeBtnVariant.secondary,
    this.size = VeBtnSize.md,
    this.icon,
    this.iconSize,
    this.expands = false,
    this.enabled = true,
    this.semantic,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final VeBtnVariant variant;
  final VeBtnSize size;

  /// Icono Lucide a la izquierda del texto — MISMO tamaño que su letra (11/13.5/17 según tamaño).
  final IconData? icon;

  /// Tamaño explícito del icono (por defecto se deriva del [size]).
  final double? iconSize;

  /// Ocupa todo el ancho disponible.
  final bool expands;

  final bool enabled;

  /// Etiqueta para lectores de pantalla.
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;
    final bool dark = context.ve.brightness == Brightness.dark;

    final (
      double h,
      double px,
      double fs,
      double isz,
      double gap,
    ) = switch (size) {
      // v28 · tamaños canónicos (VeType): sm 11 · md 13.5 · lg 17; el
      // icono mide IGUAL que su letra (regla del dueño).
      VeBtnSize.sm => (36, 12, 11, 11, 6),
      VeBtnSize.md => (44, 16, 13.5, 13.5, 8),
      VeBtnSize.lg => (52, 18, 17, 17, 8),
    };

    final (
      Color bg,
      Color hoverBg,
      Color pressedBg,
      Color fg,
    ) = switch (variant) {
      VeBtnVariant.primary => (
        scheme.primary,
        _shift(scheme.primary, dark ? 0.10 : -0.08),
        _shift(scheme.primary, dark ? 0.16 : -0.14),
        scheme.background,
      ),
      // Tonal muted SIN borde: el tono es el contorno.
      VeBtnVariant.secondary => (
        scheme.muted,
        scheme.accent,
        scheme.accent,
        scheme.foreground,
      ),
      VeBtnVariant.ghost => (
        Colors.transparent,
        scheme.accent,
        scheme.accent,
        scheme.foreground,
      ),
      // Danger tonal neg 10 % (token negBg) SIN borde, texto neg.
      // v40 (VIS-6): en claro la tinta pura da 4.13:1 sobre negBg —
      // oscurecida 15 % (patrón textInk) sube a ~5.9:1 (AA).
      VeBtnVariant.danger => (
        ink.negBg,
        _shift(ink.negBg, dark ? 0.06 : -0.04),
        _shift(ink.negBg, dark ? 0.10 : -0.08),
        dark ? ink.neg : (Color.lerp(Colors.black, ink.neg, 0.85) ?? ink.neg),
      ),
    };

    final Widget button = _VeRawButton(
      onPressed: enabled ? onPressed : null,
      height: h,
      width: expands ? double.infinity : null,
      // v27.3 · texto centrado en TODOS los botones (antes los no
      // expandidos arrancaban a la izquierda y se veían desiguales).
      mainAxisAlignment: MainAxisAlignment.center,
      backgroundColor: bg,
      hoverBackgroundColor: hoverBg,
      pressedBackgroundColor: pressedBg,
      foregroundColor: fg,
      gap: gap,
      padding: EdgeInsets.symmetric(horizontal: px),
      textStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: fs,
        fontWeight: FontWeight.w600,
        color: fg,
      ),
      radius: 999,
      // v28 · clicable identificable: secundario y ghost llevan hairline de
      // línea (ghost transparente + borde = botón delineado, nunca texto
      // plano); primario y danger son píldoras sólidas de tinta.
      // v42 (Goldfish M-7): el borde pasa a `input` (línea fuerte) — con el
      // borde normal (#E8E8EA) sobre papel #FAFAFA el botón secundario se
      // leía como un fantasma de 1.12:1.
      borderColor:
          variant == VeBtnVariant.secondary || variant == VeBtnVariant.ghost
          ? scheme.input
          : null,
      leading: icon == null ? null : Icon(icon, size: iconSize ?? isz),
      // v42 (Goldfish M-5): la etiqueta se ENCOGE antes que envolver en dos
      // líneas — un botón de acción nunca parte su texto.
      child: child is Text
          ? FittedBox(fit: BoxFit.scaleDown, child: child)
          : child,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: semantic,
      // v57 (Goldfish): el sm (36 visual) era el ÚNICO control del kit sin
      // caja de golpe 44 (piso del producto §9) — caja centrada con el
      // patrón VeChip/VeIconBtn: el visual NO cambia, el golpe sí.
      child: size == VeBtnSize.sm
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? onPressed : null,
              child: SizedBox(
                height: 44,
                width: expands ? double.infinity : null,
                child: Center(
                  widthFactor: expands ? null : 1,
                  child: _TapScaleVe(
                    onTap: enabled ? onPressed : null,
                    child: button,
                  ),
                ),
              ),
            )
          : _TapScaleVe(onTap: enabled ? onPressed : null, child: button),
    );
  }
}

/// Botón Material 3 crudo con la piel exacta del prototipo: fondo animado
/// por estado (reposo → hover → pressed), tinta del texto fija y CERO
/// píxeles reservados — el control mide exactamente `height`. Ocupa el
/// lugar del ShadButton.raw de la era shadcn con la misma superficie.
class _VeRawButton extends StatefulWidget {
  const _VeRawButton({
    required this.onPressed,
    required this.height,
    required this.backgroundColor,
    required this.hoverBackgroundColor,
    required this.pressedBackgroundColor,
    required this.foregroundColor,
    this.width,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.padding = EdgeInsets.zero,
    this.gap = 0,
    this.textStyle,
    this.radius = 999,
    this.borderColor,
    this.leading,
    required this.child,
  });

  final VoidCallback? onPressed;
  final double height;
  final double? width;
  final Color backgroundColor;
  final Color hoverBackgroundColor;
  final Color pressedBackgroundColor;
  final Color foregroundColor;
  final MainAxisAlignment mainAxisAlignment;
  final EdgeInsets padding;
  final double gap;
  final TextStyle? textStyle;
  final double radius;

  /// Borde visible opcional (v27.3: solo botones secundarios).
  final Color? borderColor;
  final Widget? leading;
  final Widget child;

  @override
  State<_VeRawButton> createState() => _VeRawButtonState();
}

class _VeRawButtonState extends State<_VeRawButton> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final Color bg = !enabled
        ? widget.backgroundColor
        : _down
        ? widget.pressedBackgroundColor
        : _hover
        ? widget.hoverBackgroundColor
        : widget.backgroundColor;
    final BorderRadius r = BorderRadius.circular(widget.radius);
    return MouseRegion(
      onEnter: enabled ? (_) => setState(() => _hover = true) : null,
      onExit: enabled ? (_) => setState(() => _hover = false) : null,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: r,
          side: widget.borderColor == null
              ? BorderSide.none
              : BorderSide(color: widget.borderColor!),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onPressed,
          onHighlightChanged: enabled ? (v) => setState(() => _down = v) : null,
          borderRadius: r,
          child: Opacity(
            opacity: enabled ? 1 : 0.6,
            child: SizedBox(
              height: widget.height,
              width: widget.width,
              child: Padding(
                padding: widget.padding,
                child: Row(
                  mainAxisSize: widget.width == null
                      ? MainAxisSize.min
                      : MainAxisSize.max,
                  mainAxisAlignment: widget.mainAxisAlignment,
                  children: [
                    if (widget.leading != null) ...[
                      // La tinta del icono es la del TEXTO del botón (como
                      // la era shadcn): IconTheme.merge tiñe los Icon sin
                      // color propio — sin esto, el icono caía al negro del
                      // IconTheme de la app y desaparecía sobre el primario.
                      IconTheme.merge(
                        data: IconThemeData(color: widget.foregroundColor),
                        child: widget.leading!,
                      ),
                      SizedBox(width: widget.gap),
                    ],
                    // v25 · fix overflow 320: el hijo va SIEMPRE en
                    // Flexible(loose) — da al contenido un máximo ACOTADO
                    // (lo que resta del ancho). Hijos con Expanded interno
                    // (trigger del VeSelect) son legales; textos e iconos
                    // miden lo suyo sin forced stretch y JAMÁS desbordan la
                    // píldora (un Text apretado envuelve, no rebosa).
                    Flexible(
                      fit: FlexFit.loose,
                      child: DefaultTextStyle(
                        style:
                            widget.textStyle ??
                            TextStyle(color: widget.foregroundColor),
                        child: widget.child,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Escala 0.98 al presionar (active:scale del prototipo) sin robar el gesto.
class _TapScaleVe extends StatefulWidget {
  const _TapScaleVe({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_TapScaleVe> createState() => _TapScaleVeState();
}

class _TapScaleVeState extends State<_TapScaleVe> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: widget.onTap == null
          ? null
          : (_) => setState(() => _down = true),
      onPointerUp: widget.onTap == null
          ? null
          : (_) => setState(() => _down = false),
      onPointerCancel: widget.onTap == null
          ? null
          : (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.98 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Aclara (t>0) u oscurece (t<0) — SOLO estados hover/pressed.
Color _shift(Color c, double t) =>
    t >= 0 ? Color.lerp(c, Colors.white, t)! : Color.lerp(c, Colors.black, -t)!;

/// Botón de icono PLANO v25 «HOJA»: sin borde, hover tonal circular y
/// punto rojo opcional de notificación. Pista ≥44 garantizada por el
/// envoltorio de golpe.
class VeIconBtn extends StatelessWidget {
  const VeIconBtn({
    super.key,
    required this.icon,
    required this.onTap,
    required this.label,
    // v32 (orden del dueño): el icono se VE más grande — 36 visual / 17 de
    // glifo (antes 32/16: se leía pequeño junto a inputs de 44 px). La
    // pista de golpe sigue garantizada en ≥44.
    this.size = 36,
    this.iconSize = 17,
    this.dot = false,
    this.dotLabel,
    this.danger = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String label;
  final double size;
  final double iconSize;

  /// Punto de notificación (esquina superior derecha).
  final bool dot;

  /// v63 (G-B9): etiqueta SEMÁNTICA cuando el punto está vivo — sin esto
  /// TalkBack decía el mismo «Avisos» con y sin pendientes. REEMPLAZA al
  /// label (la frase completa se oye una vez); null = igual que siempre.
  final String? dotLabel;

  /// Tinta destructiva para el icono.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;

    final String etiqueta = dotLabel ?? label;

    Widget core = Semantics(
      button: true,
      label: etiqueta,
      child: _TapScaleVe(
        onTap: onTap,
        child: Tooltip(
          message: etiqueta,
          waitDuration: const Duration(milliseconds: 450),
          child: _VeRawButton(
            onPressed: onTap,
            width: size,
            height: size,
            padding: EdgeInsets.zero,
            // v34 · fix del interruptor de tema (hallazgo del dueño): el
            // Row interno empaquetaba el icono a la IZQUIERDA cuando el
            // ancho está forzado (width: size) — el glifo quedaba pegado al
            // borde con aire muerto a la derecha y se leía descentrado en
            // ambos modos. Centrado explícito del eje principal.
            mainAxisAlignment: MainAxisAlignment.center,
            backgroundColor: Colors.transparent,
            hoverBackgroundColor: scheme.accent,
            pressedBackgroundColor: scheme.accent,
            foregroundColor: danger ? ink.neg : scheme.foreground,
            radius: 999,
            child: Stack(
              // v28 · icono PERFECTAMENTE centrado en su caja de acción
              // (antes el Stack alineaba topStart y el icono quedaba arriba).
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: iconSize),
                if (dot)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: ink.neg,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    // v23.3 (pez 2-a P1-1): caja de golpe ≥44 — el visual sigue siendo
    // `size` (32 por defecto) pero el dedo tiene 44×44 de pista: la caja
    // exterior crece y el margen también dispara el tap (GestureDetector
    // opaco por fuera, botón por dentro — la arena elige al ganador y
    // onTap corre UNA vez).
    final double hit = size < 44 ? 44 : size;
    if (onTap == null) {
      return SizedBox(
        width: hit,
        height: hit,
        child: Center(child: core),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: hit,
        height: hit,
        child: Center(child: core),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────── Chips ──────

/// Chip pill v25 «HOJA» (h 28 visual · radius 999): filtros de categoría,
/// montos rápidos del conversor, acciones de encabezado. ACTIVO = píldora
/// de tinta sólida; inactivo = tonal muted SIN borde. Sin borde discontinuo
/// (`dashed` se aplana al mismo tonal). Pista de toque ≥44: el wrapper
/// centra la píldora de 28 en una caja de golpe de 44 de alto.
class VeChip extends StatelessWidget {
  const VeChip({
    super.key,
    required this.child,
    this.onTap,
    this.active = false,
    this.selected,
    this.dashed = false,
    this.expands = false,
    this.icon,
    this.dense = false,
    this.hitBox = 44,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool active;

  /// Estado de SELECCIÓN anunciado a TalkBack (v45 Goldfish): cuando el
  /// chip es un selector real (Dólar BCV/USDT, niveles Cashea), el visual
  /// depende de [active] pero la semántica debe decir «selected».
  /// Null = hereda [active] (beneficio para todos los chips activos:
  /// TalkBack ahora siempre sabe si el chip está seleccionado).
  final bool? selected;
  final bool dashed;

  /// Ocupa todo el ancho disponible (fila de chips al mismo ancho — REQ 6
  /// v18.0: «±10 % · ±100» alineados sin Wrap que los reordene).
  final bool expands;

  /// Icono opcional antes del texto (v23.2: fichas de secciones del
  /// Conversor). 13 px, mismo color del texto — no cambia el alto 28.
  final IconData? icon;

  /// Padding horizontal 6 en vez de 12 (v23.2: filas de fichas expandidas
  /// del piso de teclado — 7 slots por línea no dan para 24 px de aire).
  final bool dense;

  /// Alto de la caja de golpe (v42): 44 por defecto (AA táctil); 36 en
  /// filas densas donde el aire extra lee como un renglón vacío.
  final double hitBox;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final bool dark = context.ve.brightness == Brightness.dark;

    final Color fg = active ? scheme.background : scheme.foreground;
    final Widget content = icon == null
        ? _chipText(context, fg)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: fg),
              const SizedBox(width: 5),
              Flexible(child: _chipText(context, fg)),
            ],
          );

    final Widget button = _VeRawButton(
      onPressed: onTap,
      height: 28,
      width: expands ? double.infinity : null,
      // v27.3 · texto centrado en TODOS los botones (antes los no
      // expandidos arrancaban a la izquierda y se veían desiguales).
      mainAxisAlignment: MainAxisAlignment.center,
      padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 12),
      // v25 «HOJA»: activo = tinta sólida · inactivo = tonal muted (sin
      // borde, sin discontinuo).
      backgroundColor: active ? scheme.primary : scheme.muted,
      hoverBackgroundColor: active
          ? _shift(scheme.primary, dark ? 0.10 : -0.08)
          : scheme.accent,
      pressedBackgroundColor: active
          ? _shift(scheme.primary, dark ? 0.16 : -0.14)
          : scheme.accent,
      foregroundColor: fg,
      radius: 999,
      textStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: fg,
      ),
      child: content,
    );

    // Pista de toque ≥44 (v23.3, patrón VeIconBtn): caja de golpe centrada
    // — el visual sigue siendo la píldora de 28.
    // v25.2 (fix Wrap): SIN `expands`, el Center debe ENCOGERSE al ancho de
    // la píldora (`widthFactor: 1`) — con widthFactor null, Center se
    // expandía al ancho entrante del Wrap (358) y CADA chip ocupaba su
    // propia fila centrada (la fila de fechas se apilaba verticalmente).
    final double hit = hitBox;
    return Semantics(
      button: onTap != null,
      // v45 Goldfish: «selected» explícito en los chips-selección (el
      // estándar del kit ya lo declara: VeSegmented hace lo propio).
      selected: selected ?? active,
      child: SizedBox(
        width: expands ? double.infinity : null,
        height: hit,
        child: Center(
          widthFactor: expands ? null : 1,
          child: onTap == null
              ? button
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: _TapScaleVe(onTap: onTap, child: button),
                ),
        ),
      ),
    );
  }

  Widget _chipText(BuildContext context, Color fg) => DefaultTextStyle(
    style: TextStyle(
      fontFamily: 'Inter',
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
      color: fg,
    ),
    // v65 (G-B4 · Goldfish): el texto se ENCOGE antes que romper la
    // píldora de 28 px con Dynamic Type alto (molde FittedBox del
    // VeKeypad, GF-B3 v54).
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  );
}

// ────────────────────────────────────────────────────────────── Badge ──────

/// Tono semántico de [VeBadge] (fondo tenue + texto del tono).
enum VeTone { neutral, pos, neg, warn, info }

/// Badge v25 «HOJA»: SOLO texto de color — caps 11 px w600 mayúsculas
/// del tono y punto pulsante opcional. SIN fondo, SIN borde (regla de 3).
class VeBadge extends StatelessWidget {
  const VeBadge({
    super.key,
    required this.child,
    this.tone = VeTone.neutral,
    this.dot = false,
  });

  final Widget child;
  final VeTone tone;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;

    final Color fg = switch (tone) {
      VeTone.neutral => scheme.mutedForeground,
      VeTone.pos => ink.pos,
      VeTone.neg => ink.neg,
      VeTone.warn => ink.warn,
      VeTone.info => ink.manual,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: DefaultTextStyle(
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          color: fg,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot) ...[
              VePulseDot(color: fg, size: 4),
              const SizedBox(width: 6),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Punto que pulsa (anim-pulse 1.8 s · 1 → 0.35 → 1).
class VePulseDot extends StatefulWidget {
  const VePulseDot({super.key, required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  State<VePulseDot> createState() => _VePulseDotState();
}

class _VePulseDotState extends State<VePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // v62 (G10): «quitar animaciones» del sistema — punto FIJO (opaco) en
    // vez de un latido infinito (contrato propio del kit, ui.dart).
    if (MediaQuery.disableAnimationsOf(context)) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      );
    }
    return FadeTransition(
      opacity: Tween<double>(
        begin: 1,
        end: 0.35,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────── Toggle ─────

/// Switch compacto 32×18 del prototipo, Flutter puro (v24): pista tinta al
/// activar, pista `--line-strong` al reposo, pulgada de fondo siempre.
class VeToggle extends StatelessWidget {
  const VeToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;

    // v40 (VIS-4): golpe de 44×44 — el visual sigue siendo el 32×18 EXACTO
    // del prototipo, pero la caja de toque cumple el estándar del producto
    // (§9): en Ajustes/sala/checkout el switch es la única cosa tocable de
    // su fila y 18 px de alto quedaban bajo el piso (WCAG 2.5.8 pide 24).
    // v40 (VIS-13): pista de reposo con mutedForeground (la línea fuerte
    // daba 1.42:1 — el estado «apagado» era casi invisible, WCAG 1.4.11).
    final Widget toggle = Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              width: 32,
              height: 18,
              decoration: BoxDecoration(
                color: value ? scheme.primary : scheme.mutedForeground,
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: scheme.background,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return label == null ? toggle : Semantics(label: label, child: toggle);
  }
}

// ──────────────────────────────────────────────────────────── Checkbox ─────

/// Checkbox 18 px v25 «HOJA»: CIRCULAR (controles 999) y SIN borde —
/// tonal muted al reposo, tinta sólida al marcar, con la animación pop del
/// check en tinta invertida.
class VeCheckbox extends StatelessWidget {
  const VeCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
  });

  final bool value;
  final VoidCallback? onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;

    // v40 (VIS-3): golpe de 44×44 (el patrón v23.3 de VeIconBtn/VeChip) —
    // marcar ítems de la Lista es la ACCIÓN principal y la casilla medía
    // 18×18, bajo el piso del producto (§9). El visual sigue siendo 18.
    // v40 (VIS-13): reposo con mutedForeground (la línea fuerte daba
    // 1.48:1 sobre la tarjeta — WCAG 1.4.11 pide 3:1).
    // v63 (G-B3): el parámetro `label` era MUERTO — nunca llegaba al árbol
    // semántico y TalkBack leía «desactivado, casilla» sin saber qué marca
    // (Lista y Sala). Con label: la casilla se anuncia con su ítem.
    return Semantics(
      label: label,
      checked: value,
      enabled: onChanged != null,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Material(
            color: value ? scheme.primary : scheme.mutedForeground,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onChanged,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 18,
                height: 18,
                child: Center(
                  // Marcado: check en tinta invertida sobre la píldora de tinta.
                  // El pop vive en _PopCheck (solo en la transición a marcado).
                  child: _PopCheck(
                    color: value ? scheme.background : Colors.transparent,
                    size: 12,
                    checked: value,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Check con animación pop (scale 0.4 → 1.15 → 1, 220 ms).
class _PopCheck extends StatefulWidget {
  const _PopCheck({
    required this.color,
    required this.size,
    this.checked = true,
  });

  final Color color;
  final double size;

  /// v23.3 (pez 2-b P2-5): el pop se dispara solo al MARCAR — antes cada
  /// rebuild del padre re-animaba (mismo patrón de guard que VeFlash).
  final bool checked;

  @override
  State<_PopCheck> createState() => _PopCheckState();
}

class _PopCheckState extends State<_PopCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  @override
  void didUpdateWidget(covariant _PopCheck old) {
    super.didUpdateWidget(old);
    // v23.3: solo en la transición a marcado — un rebuild cualquiera no
    // re-anima.
    if (widget.checked && !old.checked) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _c,
      curve: const Cubic(0.34, 1.56, 0.64, 1),
    );
    return ScaleTransition(
      scale: Tween<double>(begin: 0.4, end: 1).animate(curved),
      child: Icon(LucideIcons.check, size: widget.size, color: widget.color),
    );
  }
}

// ────────────────────────────────────────────────────────── Segmented ──────

/// Segmento del [VeSegmented].
/// v53: [semantic] es la etiqueta HABLADA — p. ej. el tipo de documento
/// VE «V» se anuncia como «Venezolano», no como la letra suelta.
class VeSegment<T> {
  const VeSegment({required this.value, required this.label, this.semantic});
  final T value;
  final String label;

  /// Etiqueta para lectores de pantalla (null = [label]).
  final String? semantic;
}

/// Control segmentado v25 «HOJA»: contenedor transparente y la pastilla
/// activa — píldora de TINTA sólida — se DESLIZA entre segmentos
/// (AnimatedAlign). Cero borde, cero sombra.
///
/// v29 (H-44 · bug de píldora): la fórmula anterior
/// `Alignment(-1 + 2·(i+0.5)/n)` dejaba la píldora DESPLAZADA respecto de su
/// casilla (alineaba el punto (x+1)/2 de la píldora con el mismo punto del
/// contenedor; con píldora del ancho de UNA casilla eso no coincide con
/// ninguna casilla salvo la central). La geometría correcta alinea el BORDE
/// IZQUIERDO de la píldora con el borde izquierdo de su casilla:
/// `Alignment(2i/(n−1) − 1, 0)` (n=1 → Alignment(0,0)).
class VeSegmented<T> extends StatelessWidget {
  const VeSegmented({
    super.key,
    required this.value,
    required this.onChanged,
    required this.segments,
    this.height = 32,
  });

  final T value;
  final ValueChanged<T> onChanged;
  final List<VeSegment<T>> segments;

  /// Alto del control (v29 · H-22: los segmentos de FECHA del Conversor son
  /// de 44 px; el resto de la app conserva 32).
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final int active = segments.indexWhere((s) => s.value == value);
    // H-44: alineación de casilla exacta; n=1 → la píldora es el control.
    final Alignment pillAlign = segments.length == 1
        ? Alignment.center
        : Alignment(2 * active / (segments.length - 1) - 1, 0);

    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      child: LayoutBuilder(
        builder: (context, c) {
          final double w = c.maxWidth / segments.length;
          return Stack(
            children: [
              if (active >= 0)
                AnimatedAlign(
                  duration: const Duration(milliseconds: 220),
                  curve: kEaseVe,
                  alignment: pillAlign,
                  child: Container(
                    width: w,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      // v25 «HOJA»: segmento activo = píldora de tinta.
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              Row(
                children: [
                  for (var i = 0; i < segments.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        // v21.2: clic de selección al cambiar de segmento —
                        // el gesto táctil confirma sin ruido (no-op en web).
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onChanged(segments[i].value);
                        },
                        child: Center(
                          child: Semantics(
                            button: true,
                            selected: i == active,
                            // v53: el segmento puede traer SU etiqueta
                            // hablada (letras sueltas como «V» dicen qué es
                            // el control sin obligar a mirar la pantalla).
                            label: segments[i].semantic ?? segments[i].label,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 150),
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: i == active
                                      ? scheme.background
                                      : scheme.mutedForeground,
                                ),
                                child: Text(segments[i].label, maxLines: 1),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────── Stepper ──────

/// Stepper compacto v25 «HOJA»: − valor + SIN caja y SIN separadores
/// dibujados — solo iconos y cifra tabular sobre el papel (h 36).
class VeStepper extends StatelessWidget {
  const VeStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 99,
    this.semantic,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;

    Widget side(IconData i, VoidCallback? onTap) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      // v71 (GF-B16): los ± eran ANÓNIMOS para TalkBack — las acciones de
      // tap se fusionaban en el nodo (doble toque ejecutaba el último y el
      // − quedaba inalcanzable) y sin rol ni nombre (WCAG 4.1.2). Botones
      // nombrados: mismo molde que VeSegmented (Semantics(button) fusionada
      // con el tap). Un punto del kit cubre Lista, editor de ítems y usos
      // futuros. Cero píxeles.
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: i == LucideIcons.minus
            ? (semantic == null ? 'Quitar una' : 'Quitar una de $semantic')
            : (semantic == null ? 'Agregar una' : 'Agregar una a $semantic'),
        child: SizedBox(
          // v23.3 (pez 2-a P1-1): pista de 36 — el stepper vive en filas
          // densas (carrito 2 líneas) donde 44 engordaría la fila; 36 es
          // AA holgado (24) manteniendo la densidad de la Lista.
          width: 36,
          height: double.infinity,
          child: Icon(
            i,
            size: 14,
            color: onTap == null
                ? scheme.mutedForeground.withValues(alpha: 0.4)
                : scheme.foreground,
          ),
        ),
      ),
    );

    return Semantics(
      label: semantic,
      child: SizedBox(
        height: 36,
        // v25 «HOJA»: stepper SIN caja (ni clip — no hay superficie que
        // recortar).
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            side(
              LucideIcons.minus,
              value <= min ? null : () => onChanged(value - 1),
            ),
            SizedBox(
              width: 36,
              child: Center(
                // v65 (G-B4 · Goldfish): el valor se ENCOGE antes que
                // desbordar la caja fija de 36 (999 a textScale ≥ 1,5
                // rompía la fila — molde del VeKeypad, GF-B3 v54).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$value',
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 13.5,
                      // v41 (DEPS-4): w700 — SpaceGrotesk declara 500/700; el
                      // w600 renderizaba Bold en silencio (matching arriba).
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: scheme.foreground,
                    ),
                  ),
                ),
              ),
            ),
            side(
              LucideIcons.plus,
              value >= max ? null : () => onChanged(value + 1),
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────── Input ──────

/// Campo de texto 36 px v25 «HOJA» sobre `TextField` de Material 3:
/// SUBRAYADO — sin fill ni caja; reposo línea 1 px, foco línea 2 px tinta.
///
/// v52 (orden del dueño): [label] — etiqueta FLOTANTE que se mantiene a la
/// vista DESPUÉS de escribir (el placeholder desaparecía y los campos de
/// «Agregar producto» quedaban mudos). Patrón Material clásico sobre el
/// subrayado: reposo la etiqueta hace de hint; al escribir (o enfocar)
/// sube a un rótulo 11 encima de la línea y NUNCA se va. Con label el
/// campo mide 56 px (aloja el rótulo flotado); sin label queda el 36 px
/// histórico — ninguna pantalla existente cambia.
class VeInput extends StatelessWidget {
  const VeInput({
    super.key,
    this.controller,
    this.placeholder,
    this.label,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.enabled = true,
    this.textAlign = TextAlign.start,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.autofocus = false,
    this.style,
    this.semantic,
    this.textInputAction,
  });

  final TextEditingController? controller;
  final String? placeholder;

  /// v52: etiqueta flotante persistente (se ve reposo y también con el
  /// campo lleno) — responde a «¿qué era este campo?» después de teclear.
  final String? label;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool enabled;
  final TextAlign textAlign;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final bool autofocus;
  final TextStyle? style;
  final String? semantic;

  /// Acción del IME (v46 · COD-B8): «Siguiente» en formularios encadenados
  /// (el default «Listo» solo cerraba el teclado y el usuario volvía a
  /// tocar el campo siguiente). El caller decide; con onSubmitted y sin
  /// acción explícita el kit propone next.
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final bool dark = context.ve.brightness == Brightness.dark;

    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      autofocus: autofocus,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      textAlign: textAlign,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction:
          textInputAction ??
          (onSubmitted != null ? TextInputAction.next : TextInputAction.done),
      cursorColor: scheme.primary,
      style:
          style ??
          TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            color: scheme.foreground,
          ),
      decoration: _decoration(
        scheme,
        dark: dark,
        label: label,
        placeholder: placeholder,
      ),
    );
    return Semantics(
      label: semantic,
      textField: true,
      child: SizedBox(
        // v53 (a11y · WCAG 1.4.4): con etiqueta, la caja CRECE con el
        // escalado de texto del sistema — antes los 56 fijos recortaban el
        // rótulo flotado con escala ≥1,5 (texto 200 % imposible).
        height:
            (label == null ? 36.0 : 56.0) *
            math.max(1, MediaQuery.textScalerOf(context).scale(13.5) / 13.5),
        // v52: con etiqueta el campo se pega al FONDO de su caja de 56 —
        // el subrayado queda al ras del borde y alinea con los controles
        // vecinos de 44 (p. ej. la píldora de moneda en la captura de
        // producto); con Center flotaba 3 px.
        child: label == null
            ? Center(child: field)
            : Align(alignment: Alignment.bottomCenter, child: field),
      ),
    );
  }

  /// Decoración compartida del campo (v52: extraída para no duplicar la
  /// pila entre la variante 36 y la etiquetada de 56).
  InputDecoration _decoration(
    VeScheme scheme, {
    required bool dark,
    required String? label,
    required String? placeholder,
  }) {
    return InputDecoration(
      // v52: etiqueta flotante — Material la anima sola del puesto de
      // hint (13.5) al rótulo pequeño (11) encima de la línea.
      labelText: label,
      labelStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13.5,
        color: scheme.mutedForeground,
      ),
      // v40 (VIS-9) aplicado al rótulo flotado: 11 w600 sobre
      // mutedForeground pasa AA (4.83:1/5.71:1) — la etiqueta que QUEDA a
      // la vista no puede bajar de AA.
      floatingLabelStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: scheme.mutedForeground,
      ),
      hintText: placeholder,
      // v40 (VIS-9): el placeholder es una instrucción REAL de entrada
      // (WCAG 1.4.3) — faint daba 2.56:1/2.92:1; con mutedForeground pasa
      // AA (4.83:1/5.71:1).
      hintStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13.5,
        color: scheme.mutedForeground,
      ),
      // v25 «HOJA»: input subrayado — línea 1 px en reposo, 2 px de tinta
      // al foco. Sin fill.
      border: UnderlineInputBorder(
        borderSide: BorderSide(
          color: dark ? VeColors.lineStrongDark : VeColors.lineStrongLight,
        ),
      ),
      enabledBorder: UnderlineInputBorder(
        // v56 (Goldfish 1.4.11): la línea de reposo era `border` (~1.4:1) —
        // el token de controles vivos (`input` = line-strong) es el que el
        // propio doc del tema prometía y pasa el 3:1.
        borderSide: BorderSide(color: scheme.input),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      // Sin etiqueta: el 36 px histórico SIN reservas del decorator.
      // Con etiqueta: isDense reserva el puesto del rótulo flotado —
      // isCollapsed lo SUPERPONÍA con el texto (hallazgo del gate v52).
      isCollapsed: label == null,
      isDense: label == null,
      contentPadding: label == null
          ? const EdgeInsets.symmetric(horizontal: 2, vertical: 9)
          : const EdgeInsets.fromLTRB(2, 22, 2, 12),
      // maxLength NO muestra contador (contrato de la era shadcn).
      counterText: '',
    );
  }
}

/// Rótulo + control + ayuda (Field del prototipo): eyebrow, campo, hint.
class VeField extends StatelessWidget {
  const VeField({
    super.key,
    required this.label,
    required this.child,
    this.hint,
  });

  final String label;
  final Widget child;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.84,
            color: scheme.mutedForeground,
          ),
        ),
        const SizedBox(height: 6),
        child,
        if (hint != null) ...[
          const SizedBox(height: 4),
          Text(
            hint!,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: scheme.mutedForeground,
            ),
          ),
        ],
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────── Select ─────

/// Opción de [VeSelect] (valor + etiqueta visible).
class VeSelectOption<T> {
  const VeSelectOption({
    required this.value,
    required this.label,
    this.leading,
  });

  final T value;
  final String label;

  /// Icono/insignia opcional a la izquierda (v27.1: logos de banco).
  final Widget? leading;
}

/// Select sobre `MenuAnchor` de Material 3 v25 «HOJA» (36 px · trigger
/// subrayado). Menú popover radio 20, sin borde, sin sombra — controlado
/// por `value`, sin trucos de remount.
class VeSelect<T> extends StatelessWidget {
  const VeSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder,
    this.semantic,
  });

  final T? value;
  final List<VeSelectOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String? placeholder;
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;

    String? selectedLabel;
    Widget? selectedLeading;
    for (final o in options) {
      if (o.value == value) {
        selectedLabel = o.label;
        selectedLeading = o.leading;
      }
    }

    Widget triggerRow(
      String text, {
      bool isPlaceholder = false,
      Widget? leading,
    }) => Row(
      children: [
        if (leading != null) ...[leading, const SizedBox(width: 8)],
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                color: isPlaceholder
                    ? scheme.mutedForeground
                    : scheme.foreground,
              ),
            ),
          ),
        ),
        Icon(LucideIcons.chevronDown, size: 14, color: scheme.mutedForeground),
      ],
    );

    return Semantics(
      // v49 (B-1): el trigger del selector abre/cierra el menú — sin el rol
      // `button` TalkBack lo anunciaba como texto plano sin acción (era el
      // único trigger del kit sin rol: VeBtn/VeChip/VeRow/VeSegmented/
      // CurrencySelect/RateBadge ya lo declaran).
      button: true,
      label: semantic,
      child: MenuAnchor(
        alignmentOffset: const Offset(0, 4),
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(scheme.popover),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 4),
          ),
        ),
        menuChildren: [
          for (final o in options)
            MenuItemButton(
              onPressed: () => onChanged?.call(o.value),
              child: Row(
                children: [
                  if (o.leading != null) ...[
                    o.leading!,
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        o.label,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          color: scheme.foreground,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        builder: (context, controller, child) => Container(
          // v25 «HOJA»: trigger subrayado (línea 1 px bajo el control).
          // v57 (Goldfish): la línea de reposo es la ÚNICA frontera del
          // trigger y era el 4.º sitio que GF-B1 v56 dejó atrás — `input`
          // (line-strong, ≥3:1) en vez de `border` (1.36:1 claro), mismo
          // apuntado que VeInput.
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.input, width: 1)),
          ),
          child: _VeRawButton(
            onPressed: () {
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
            height: 36,
            width: double.infinity,
            backgroundColor: Colors.transparent,
            hoverBackgroundColor: scheme.accent,
            pressedBackgroundColor: scheme.accent,
            foregroundColor: scheme.foreground,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            radius: 999,
            child: selectedLabel == null
                ? triggerRow(placeholder ?? 'Elegir…', isPlaceholder: true)
                : triggerRow(selectedLabel, leading: selectedLeading),
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────── kbd ──────

/// Tecla de atajo (kbd) v25 «HOJA»: SOLO texto — JetBrains Mono 11 px en
/// muted, sin caja ni borde.
class VeKbd extends StatelessWidget {
  const VeKbd({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontVariations: const [FontVariation('wght', 500)],
          fontSize: 11,
          color: scheme.mutedForeground,
        ),
      ),
    );
  }
}
