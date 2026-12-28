/// ─── ValoraVE · Sistema de diseño «El Instrumento» (§8 + GUI dp4) ───────────
/// Componentes firma: Stamp, ReadWindow, LedgerRow, RuleDouble, SourceSeal,
/// TrendBadge, PageHeader, StoreAvatar, Flag, AnimatedNumber (odómetro),
/// RateHealthBanner.
/// v41 (VIS-22/VIS-30): ChipTag, SegmentedChips, SectionTitle y SheetHeader
/// retirados — muertos o duplicados del kit Ve (los chips viven en VeChip).
/// (v26: RateTicker retirado con la
/// cinta del Inicio por orden del dueño.)
/// Fase 1b (orden del dueño · UI única): el kit «Ve» (controles ·
/// composición · gráficos, ex lib/widgets/ve/) vive AQUÍ — un solo
/// archivo. Nombres canónicos: BottomActionBar (ex `VeStickyBar`),
/// `AppDropdown<T>` (ex `VeSelect<T>`) y ListItemTile (ex `VeRow`);
/// PageHeader queda sin subtítulos y los widgets muertos salieron.
/// Motion: EASE [0.16,1,0.3,1] · tap 120 / state 200 / layout 300 / entrance
/// 600 ms · TAP .96 · stagger 45 ms cap 350 · reducedMotion del sistema.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart' show GoRouter;

import '../core/currencies.dart';
import '../core/fmt.dart';
import '../core/theme.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:intl/intl.dart';

/// Curva firma del sistema (EASE [0.16, 1, 0.3, 1]) — definida UNA sola vez
/// en core/theme.dart (§8) y re-exportada aquí para no romper a quien ya la
/// importaba desde ui.dart.
export '../core/theme.dart' show kEaseVe;

const Duration kTapDur = Duration(milliseconds: 120);
const Duration kStateDur = Duration(milliseconds: 200);
const Duration kLayoutDur = Duration(milliseconds: 300);
const Duration kEntranceDur = Duration(milliseconds: 600);

/// Botón con escala en tap (TAP .96, 120 ms).
class TapScale extends StatefulWidget {
  const TapScale({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = 0.96,
    this.onLongPress,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// v29 (H-25): pulsación larga — el ⌫ del teclado limpia el campo activo.
  final VoidCallback? onLongPress;

  final double scale;

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null && widget.onLongPress == null
          ? null
          : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: kTapDur,
        curve: kEaseVe,
        child: widget.child,
      ),
    );
  }
}

/// Bandera circular de divisa desde assets internos (offline-first).
/// Cripto (v23.2): USDT no tiene bandera — es una moneda con sello propio,
/// pintada en canvas (₮ teal de Tether), sin depender de fuentes ni assets.
class Flag extends StatelessWidget {
  const Flag(this.code, {super.key, this.size = 20});

  final Currency code;
  final double size;

  static const Map<Currency, String> _assets = {
    Currency.ves: 'assets/flags/ve.png',
    Currency.usd: 'assets/flags/us.png',
    Currency.eur: 'assets/flags/eu.png',
    Currency.cop: 'assets/flags/co.png',
    Currency.brl: 'assets/flags/br.png',
    Currency.mxn: 'assets/flags/mx.png',
  };

  static bool _painted(Currency c) => c == Currency.usdt;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final painted = _painted(code);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: painted
            ? Colors.transparent
            : Theme.of(context).brightness == Brightness.dark
            ? VeColors.mutedDark
            : VeColors.mutedLight,
      ),
      padding: painted ? EdgeInsets.zero : const EdgeInsets.all(1.2),
      child: ClipOval(
        child: painted
            ? CustomPaint(
                size: Size.square(size),
                painter: CryptoFlagPainter(code),
              )
            : Image.asset(
                _assets[code]!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    ColoredBox(color: scheme.outlineVariant),
              ),
      ),
    );
  }
}

/// Sello pintado de cripto (v23.2): ₮ de Tether (teal de marca, glyph blanco
/// de barras). Público para que el gate de tests pueda distinguirlo.
class CryptoFlagPainter extends CustomPainter {
  const CryptoFlagPainter(this.code);

  final Currency code;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final c = Offset(w / 2, h / 2);
    canvas.drawCircle(c, w / 2, Paint()..color = const Color(0xFF26A17B));
    final white = Paint()..color = Colors.white;
    // ₮: barra superior, palo central y barra cruzada (glyph del tether).
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      Radius.circular(w / 2),
    );
    canvas.save();
    canvas.clipPath(Path()..addRRect(rrect));
    final bw = w * 0.56, sx = w * 0.12;
    void bar(double dy, double bh, double bwidth, {double? dx}) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(dx ?? (w - bwidth) / 2, dy, bwidth, bh),
          Radius.circular(bh / 2),
        ),
        white,
      );
    }

    bar(h * 0.24, h * 0.11, bw);
    bar(h * 0.24, h * 0.55, sx, dx: w / 2 - sx / 2);
    bar(h * 0.52, h * 0.10, bw * 0.82);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CryptoFlagPainter old) => old.code != code;
}

/// Sello puntual de estado/fuente v25 «HOJA»: SOLO texto de color (caps)
/// con icono opcional — sin borde ni fondo (regla de 3).
class Stamp extends StatelessWidget {
  const Stamp(this.text, {super.key, this.color, this.icon});

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final Color c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    final Widget? iconWidget = icon == null
        ? null
        : Icon(icon, size: 10, color: c);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconWidget != null) ...[iconWidget, const SizedBox(width: 3)],
          Text(
            text.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ventana de lectura v25 «HOJA»: la cifra héroe asienta DIRECTO en el
/// papel — sin pozo, sin borde, sin fill. Solo aire + Semantics.
class ReadWindow extends StatelessWidget {
  const ReadWindow({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsets padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      // v62 (G6): con etiqueta sintética, la ventana aísla la lectura —
      // TalkBack dice el resumen UNA vez, no resumen + textos crudos
      // («TOTAL DE LA COMPRA», «123,45», «Bs»…) del mismo dato.
      child: semanticLabel == null
          ? child
          : Semantics(
              container: true,
              excludeSemantics: true,
              label: semanticLabel,
              child: child,
            ),
    );
  }
}

/// Renglón «Etiqueta ······ cifra» con puntos contables — SOLO cierre de
/// cuentas (§8). Default `dots: false`: las listas de items NO encienden
/// puntos (contrato: quien necesite filete contable pasa dots: true).
/// Sin puntos, el label ocupa el resto de la fila para que la cifra quede
/// alineada a la derecha igual que con ellos (misma geometría, sin dot-leader).
class LedgerRow extends StatelessWidget {
  const LedgerRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.boldValue = false,
    this.leading,
    this.dots = false,
    this.onTap,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool boldValue;
  final Widget? leading;
  final bool dots;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final row = Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 6)],
        if (dots)
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                // TASK-33 Linear: etiqueta en peso regular — la cifra manda.
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
          )
        else
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                // TASK-33 Linear: etiqueta en peso regular — la cifra manda.
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
        if (dots) ...[
          const SizedBox(width: 6),
          Expanded(
            child: _LedgerDots(
              color: scheme.onSurfaceVariant.withValues(alpha: 0.42),
            ),
          ),
        ],
        const SizedBox(width: 6),
        Text(
          value,
          style: VeText.displayNum(
            13.5,
            color: valueColor ?? scheme.onSurface,
            weight: boldValue ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: row,
    );
  }
}

class _LedgerDots extends StatelessWidget {
  const _LedgerDots({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final int count = (c.maxWidth / 6).floor().clamp(0, 60);
        return Row(
          children: [
            for (int i = 0; i < count; i++)
              Expanded(
                child: Container(
                  height: 1.4,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Doble filete contable (rule-double): cierre de totales. §8 bordes 100 %:
/// filete fuerte = token border sólido · filete débil = token muted sólido.
class RuleDouble extends StatelessWidget {
  const RuleDouble({super.key});

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        Container(
          height: 1,
          color: dark ? VeColors.borderDark : VeColors.borderLight,
        ),
        const SizedBox(height: 2),
        Container(
          height: 1,
          color: dark ? VeColors.mutedDark : VeColors.mutedLight,
        ),
      ],
    );
  }
}

/// Sello de categoría de tasa (v19.0 · orden del dueño): ICONO + PALABRA —
/// la identidad no vive en una rayita de color («AI slop», fuera). Un sello
/// se lee SIN colores y dice QUÉ es la tasa: OFICIAL 🏛 · MERCADO 🛒 ·
/// PROMEDIO ⚖ · MANUAL ✎. El color queda solo como acento suave.
class SourceSeal extends StatelessWidget {
  const SourceSeal(this.cat, {super.key});

  final SourceCategory cat;

  @override
  Widget build(BuildContext context) {
    final VeInk sem = VeColors.of(context);
    final (icon, word, c) = switch (cat) {
      SourceCategory.official => (
        Icons.account_balance_rounded,
        'Oficial',
        sem.pos,
      ),
      SourceCategory.parallel => (Icons.storefront_rounded, 'Mercado', sem.neg),
      SourceCategory.mixed => (Icons.balance_rounded, 'Promedio', sem.warn),
      SourceCategory.manual => (Icons.edit_note_rounded, 'Manual', sem.manual),
      // v2.0: la referencia P2P cripto con sello PROPIO (teal del tema) —
      // no es el «Mercado» tradicional.
      SourceCategory.usdt => (Icons.currency_bitcoin_rounded, 'USDT', sem.usdt),
      // v2.0: cruce sintético por puente USD — verde de lo oficial bancario.
      SourceCategory.referential => (
        Icons.compare_arrows_rounded,
        'Referencial',
        sem.pos,
      ),
    };
    // v34 · código de colores por tipo de tasa (orden del dueño): el sello
    // se queda SOLO en el icono de color — la palabra era la etiqueta
    // secundaria que saturaba las filas; el TIPO lo dice ahora el COLOR del
    // nombre de la tasa. La palabra sigue viva para el lector de pantalla.
    return Semantics(
      label: word,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: Icon(icon, size: 13, color: c),
      ),
    );
  }
}

/// Insignia de tendencia: «+2,1 %» — subida rojo, bajada verde (precios).
class TrendBadge extends StatelessWidget {
  const TrendBadge(this.pct, {super.key, this.dense = false});

  final double pct;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final VeInk sem = VeColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool up = pct > 0;
    final bool flat = pct.abs() < 0.01;
    final Color c = flat ? scheme.onSurfaceVariant : (up ? sem.neg : sem.pos);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          flat ? Icons.remove : (up ? Icons.trending_up : Icons.trending_down),
          size: dense ? 11 : 13.5,
          color: c,
        ),
        const SizedBox(width: 3),
        Text(
          flat ? 'Igual' : fmtPct(pct),
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: dense ? 11 : 13.5,
            fontWeight: FontWeight.w700,
            color: c,
          ),
        ),
      ],
    );
  }
}

/// Cabecera de módulo: título + acción. SIN subtítulos (Fase 1b · orden
/// del dueño): la jerarquía la pone el título, no una segunda línea.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // §8: display en SpaceGrotesk (los números siguen tabulares).
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: scheme.onSurface,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Estado de CARGA (v17.6 · RECHECK R1-4/R2-6): spinner + título + pista.
///
/// REGLA DURA: la carga NUNCA lleva icono wifi-off — ese icono es de
/// [OfflineState]. «Buscando tasas…» con señal cortada era exactamente el
/// combo mentiroso que el dueño prohibió. Para skeletons de layout completo
/// de carga; este tile cubre bloques dentro de una pantalla.
class LoadingState extends StatelessWidget {
  const LoadingState(
    this.title, {
    super.key,
    this.hint,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? hint;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    // v25 «HOJA»: directo al papel — sin Card.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      child: Column(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            GhostButton(actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

/// Estado OFFLINE (v17.6 · RECHECK R1-4/R2-6): cloud_off + copy honesto
/// es-VE + salidas reales (reintentar · tasa manual). Solo este estado dice
/// «sin conexión»; carga y datos guardados jamás lo mencionan.
class OfflineState extends StatelessWidget {
  const OfflineState(
    this.title, {
    super.key,
    required this.hint,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.icon = Icons.cloud_off,
  });

  final String title;
  final String hint;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    // v25 «HOJA»: directo al papel — sin Card, sin medallón.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      child: Column(
        children: [
          Icon(icon, size: 28, color: scheme.onSurfaceVariant),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: scheme.onSurfaceVariant,
            ),
          ),
          if ((actionLabel != null && onAction != null) ||
              (secondaryLabel != null && onSecondary != null)) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (actionLabel != null && onAction != null) ...[
                  GhostButton(actionLabel!, onPressed: onAction),
                  if (secondaryLabel != null && onSecondary != null)
                    const SizedBox(width: 8),
                ],
                if (secondaryLabel != null && onSecondary != null)
                  GhostButton(secondaryLabel!, onPressed: onSecondary),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Avatar de tienda con iniciales y tinta estable (hash del nombre).
class StoreAvatar extends StatelessWidget {
  const StoreAvatar(this.name, {super.key, this.size = 34});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final VeInk sem = VeColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Color> inks = [
      sem.pos,
      sem.cop,
      sem.manual,
      sem.brl,
      sem.mxn,
      sem.warn,
    ];
    final Color ink = inks[name.hashCode.abs() % inks.length];
    final String initials = name
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      // v25 «HOJA»: avatar sin borde (solo el disco tenue con iniciales).
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: VeText.displayNum(
          size * 0.36,
          color: ink,
          weight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// AnimatedNumber: odómetro (§8 — sin setState por frame del dígitos):
/// interpola el valor mostrado con un AnimationController.
class AnimatedNumber extends StatefulWidget {
  const AnimatedNumber(
    this.value, {
    super.key,
    required this.style,
    this.decimals,
    this.prefix,
    this.suffix,
    this.duration = kStateDur,
  });

  final double value;
  final TextStyle style;
  final int? decimals;
  final String? prefix;
  final String? suffix;
  final Duration duration;

  @override
  State<AnimatedNumber> createState() => _AnimatedNumberState();
}

class _AnimatedNumberState extends State<AnimatedNumber>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late Animation<double> _anim = AlwaysStoppedAnimation(widget.value);
  double _from = 0, _to = 0;

  @override
  void initState() {
    super.initState();
    _from = _to = widget.value;
  }

  @override
  void didUpdateWidget(covariant AnimatedNumber old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _from = _to;
      _to = widget.value;
      // v62 (G10): reduced motion del sistema — la cifra salta directa al
      // valor nuevo (mismo resultado final, sin odómetro).
      if (MediaQuery.disableAnimationsOf(context)) {
        _anim = AlwaysStoppedAnimation(_to);
        return;
      }
      _anim = Tween<double>(
        begin: _from,
        end: _to,
      ).animate(CurvedAnimation(parent: _ctrl, curve: kEaseVe));
      _ctrl
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final v = _anim.value;
        final dec = widget.decimals ?? 2;
        final text =
            '${widget.prefix ?? ''}${fmtNum(v, decimals: dec)}${widget.suffix ?? ''}';
        return Text(
          text,
          style: widget.style.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
      },
    );
  }
}

/// Tinta semántica de la categoría de una tasa (v36). El NOMBRE se pinta
/// con el color de su tipo en todos los selectores: verde oficial · rojo
/// mercado · naranja promedio · morado manual.
extension SourceCategoryInkX on SourceCategory {
  Color ink(BuildContext context) {
    final sem = VeColors.of(context);
    return switch (this) {
      SourceCategory.official => sem.pos,
      SourceCategory.mixed => sem.warn,
      SourceCategory.parallel => sem.neg,
      SourceCategory.manual => sem.manual,
      SourceCategory.usdt => sem.usdt,
      SourceCategory.referential => sem.pos,
    };
  }

  /// Tinta para TEXTO sobre el tinte de su propio color: en claro la tinta
  /// pura queda por debajo de AA; oscurecer 15 % mantiene el matiz y sube
  /// el contraste a ≥ 4.9:1. En oscuro la tinta ya cumple.
  Color textInk(BuildContext context) {
    final base = ink(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return dark ? base : (Color.lerp(Colors.black, base, 0.85) ?? base);
  }

  /// Tono equivalente para `VeBadge` (Historial y otras filas).
  VeTone get tone => switch (this) {
    SourceCategory.official => VeTone.pos,
    SourceCategory.mixed => VeTone.warn,
    SourceCategory.parallel => VeTone.neg,
    SourceCategory.manual => VeTone.info,
    SourceCategory.usdt => VeTone.neutral,
    SourceCategory.referential => VeTone.pos,
  };
}

/// Píldora de fuente con SourceSeal + etiqueta (RateBadge).
class RateBadge extends StatelessWidget {
  const RateBadge({
    super.key,
    required this.sourceId,
    this.trailing,
    this.onTap,
    this.selected = false,
  });

  final String sourceId;
  final String? trailing;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final s = RateSource.of(sourceId);
    final label = s?.label ?? sourceId;
    final scheme = Theme.of(context).colorScheme;
    final ink = s?.category.ink(context) ?? scheme.onSurface;
    final textInk = s?.category.textInk(context) ?? scheme.onSurface;
    final Widget pill = Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? ink.withValues(alpha: 0.14)
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(999),
            // Borde SIEMPRE (transparente sin selección): la píldora no
            // crece 2 px al activarse y no reacomoda el Wrap.
            border: Border.all(color: selected ? ink : Colors.transparent),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (s != null) ...[
                SourceSeal(s.category),
                const SizedBox(width: 6),
              ],
              // Flexible: en pantallas angostas el nombre achica con ellipsis y
              // la cifra NUNCA se sale del pill.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: textInk,
                    ),
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 6),
                Text(
                  trailing!,
                  style: VeText.displayNum(
                    13.5,
                    color: textInk,
                    weight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    // v57 (Goldfish): la píldora medía ~30 px de golpe (padding vertical 7
    // sobre texto 13.5) — caja de golpe 44 centrada (patrón VeChip /
    // VeIconBtn); el visual NO cambia. Solo con onTap: la píldora pasiva no
    // reserva aire.
    return onTap == null
        ? pill
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: 44,
              child: Center(widthFactor: 1, child: pill),
            ),
          );
  }
}

/// Pills horizontales de fuentes (SourcePills).
class SourcePills extends StatelessWidget {
  const SourcePills({
    super.key,
    required this.sources,
    required this.value,
    required this.onChanged,
  });

  final List<String> sources;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final id in sources)
          RateBadge(
            sourceId: id,
            selected: id == value,
            onTap: () => onChanged(id),
          ),
      ],
    );
  }
}

/// Selector de moneda (v20 · orden del dueño): el trigger es la píldora de
/// siempre [Bandera][CÓDIGO][chevron], pero abre una HOJA «Ve» con filas
/// al estilo del selector de tasas (RateTile): bandera grande, nombre en
/// negrita, símbolo en mono a la derecha y una línea honesta de detalle
/// (código + cuántas fuentes de tasa reales tiene la divisa). La fila
/// activa lleva borde + check. UNA sola forma de elegir moneda en toda la
/// app (conversor, lista, productos, checkout).
class CurrencySelect extends StatelessWidget {
  const CurrencySelect({
    super.key,
    required this.value,
    required this.onChanged,
    this.withUsd = true,
  });

  final Currency value;
  final ValueChanged<Currency> onChanged;
  final bool withUsd;

  @override
  Widget build(BuildContext context) {
    // Material transparente: el trigger vive en contexts sin Material
    // cerca (cards, sheets) y el InkWell lo exige para el splash.
    // v47 (B-1): Semantics(button) con nombre real + golpe 44 — era píldora
    // de ~35 px sin rol: la ÚNICA forma de elegir moneda en toda la app.
    return Semantics(
      button: true,
      label: 'Moneda ${value.code}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            final picked = await showCurrencySheet(
              context,
              value: value,
              withUsd: withUsd,
            );
            if (picked != null && picked != value) onChanged(picked);
          },
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 44,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            // v25 «HOJA»: trigger tonal muted SIN borde (como un botón
            // secundario de la hoja).
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flag(value, size: 18),
                const SizedBox(width: 6),
                // Flexible + ellipsis: en espacios ajustados (fila del panel
                // de presupuesto) la pill encoge sin desbordar.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value.code,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.expand_more,
                  size: 15,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fila de divisa de la hoja: [Bandera 22][Nombre + código·fuentes]
/// [Símbolo mono (+ check si activa)] — espejo visual del RateTile de
/// tasas para que TODA selección de la app se vea igual.
class _CurrencyTile extends StatelessWidget {
  const _CurrencyTile({
    required this.currency,
    required this.selected,
    required this.onTap,
  });

  final Currency currency;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fuentes = RateSource.sourcesFor(currency).length;

    // v25 «HOJA»: fila plana SIN caja — seleccionada = tinta plena + check.
    // v47 (B-1): rol botón + estado selected anunciado (la activa era solo
    // visual: tinta + check) — patrón RateBadge/VeChip del propio kit.
    return Semantics(
      button: true,
      selected: selected,
      label: currency.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Flag(currency, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currency.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        fuentes > 0
                            ? '${currency.code} · $fuentes '
                                  '${fuentes == 1 ? 'fuente' : 'fuentes'} de tasa'
                            : currency.code,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  currency.symbol,
                  style: VeText.displayNum(
                    17,
                    weight: FontWeight.w700,
                    color: selected
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                if (selected)
                  Icon(Icons.check_rounded, size: 14, color: scheme.onSurface)
                else
                  const SizedBox(width: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hoja de selección de divisa (v20): la ÚNICA forma de elegir moneda de
/// la app. Devuelve la divisa elegida (null si se descarta).
Future<Currency?> showCurrencySheet(
  BuildContext context, {
  required Currency value,
  bool withUsd = true,
}) async {
  final options = CurrencyX.focusOrder(null)
      .where((c) => withUsd || c != Currency.usd)
      .toList();

  return showVeSheet<Currency>(
    context: context,
    title: 'Elegir moneda',
    builder: (ctx) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, c) in options.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: Theme.of(ctx).colorScheme.outlineVariant,
              ),
            _CurrencyTile(
              currency: c,
              selected: c == value,
              onTap: () => Navigator.of(ctx).pop(c),
            ),
          ],
          const SizedBox(height: 6),
        ],
      ),
    ),
  );
}

/// ─── Pantalla completa EMPUJADA (v19 → TASK-35 p4: cabecera «Ve») ───────────
/// Envoltorio para rutas push (Sala, Sala Viva, Tickets…): respeta el notch
/// ARRIBA (SafeArea de la cabecera) y ABAJO (SafeArea del cuerpo), botón de
/// vuelta en lenguaje Ve (icon-btn 32), título + subtítulo y acción a la
/// derecha. Fin del contenido pegado al borde o escondido tras la barra de
/// navegación de Android.
///
/// v60 (módulo «Más»): [module] pinta el CAMINO del módulo padre sobre el
/// título (MÁS ▸ Tickets) — la pantalla empujada declara su lugar en la
/// jerarquía de un vistazo.
class PushScreen extends StatelessWidget {
  const PushScreen({
    super.key,
    required this.title,
    this.subtitle,
    this.module,
    required this.child,
    this.action,
  });

  final String title;
  final String? subtitle;

  /// v60: módulo padre de la pantalla (p. ej. «Más») — pinta el camino
  /// MÓDULO ▸ PANTALLA sobre el título.
  final String? module;

  /// Cuerpo scrolleable (típicamente un ListView sin Scaffold propio).
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Iconos de la barra de estado según el tema (la cabecera ya no es
      // un AppBar Material que lo resuelva solo).
      value: scheme.brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: scheme.surfaceContainerLowest,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SafeArea(
              bottom: false,
              child: Container(
                height: 56,
                padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
                decoration: BoxDecoration(
                  // v25 «HOJA»: hairline al 65 % bajo la cabecera.
                  border: Border(
                    bottom: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.65),
                    ),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    VeIconBtn(
                      icon: LucideIcons.chevronLeft,
                      label: 'Volver',
                      // v32 (orden del dueño): el ATRÁS se ve — 40 visual /
                      // 20 de glifo, centrado en su caja de 44 de golpe.
                      size: 40,
                      iconSize: 20,
                      // v20 (orden del dueño): SIEMPRE hay vuelta — si no hay
                      // stack (deep link, atajo de widget), cae a Inicio.
                      onTap: () {
                        final go = GoRouter.of(context);
                        if (go.canPop()) {
                          go.pop();
                        } else {
                          go.go('/');
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // v60 (módulo «Más»): el camino del módulo padre
                          // sobre el título — MÁS ▸ Tickets — declara la
                          // jerarquía de la pantalla a primer golpe.
                          if (module != null) ...<Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  module!.toUpperCase(),
                                  style: VeText.labelCaps(
                                    10,
                                    color: scheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Icon(
                                  LucideIcons.chevronRight,
                                  size: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  title,
                                  style: VeText.labelCaps(
                                    10,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                          ],
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              title,
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          if (subtitle != null)
                            // v61 (Goldfish): el subtítulo de la Sala es
                            // estado VIVO («En vivo · modo · N personas») y
                            // cambiaba sin que TalkBack se enterara. liveRegion
                            // anuncia el cambio; los subtítulos estáticos de
                            // otras pantallas nunca cambian → sin ruido.
                            Semantics(
                              liveRegion: true,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  subtitle!,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (action != null) ...<Widget>[
                      const SizedBox(width: 8),
                      action!,
                    ],
                  ],
                ),
              ),
            ),
            // SafeArea inferior: el contenido NUNCA queda tras la barra de
            // navegación de Android (el teclado sigue respetándose via scaffold).
            Expanded(child: SafeArea(top: false, child: child)),
          ],
        ),
      ),
    );
  }
}

/// ─── Campo de monto con formato es-VE EN VIVO (v19, orden del dueño) ───────
/// Mientras escribes, los miles se separan con puntos («1000» → «1.000», un
/// millón → «1.000.000») y la COMA es el único separador decimal (punto
/// tecleado se interpreta como decimal — hábito EN — y se normaliza a coma).
/// El controlador queda SIEMPRE con el texto ya formateado y el cursor en su
/// sitio lógico. [onChanged] entrega el número parseado SOLO con entrada del
/// usuario (los setText programáticos del controlador re-formatean pero no
/// disparan el callback — así dos MoneyField pueden sincronizarse sin bucles).
/// Un solo campo de monto para TODA la app: conversor, presupuesto, vuelto,
/// precios, metas, sueldo y tasas manuales.
class MoneyField extends StatefulWidget {
  const MoneyField({
    super.key,
    this.controller,
    this.initialText,
    this.onChanged,
    this.hintText,
    this.labelText,
    this.style,
    this.textAlign = TextAlign.left,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.maxDecimals = 4,
    this.decoration,
    this.onSubmitted,
    this.textInputAction,
    this.suffix,
    this.readOnly = false,
    this.onTap,
  });

  /// Controlador externo (opcional): si no se pasa, se crea uno interno.
  final TextEditingController? controller;

  /// Texto inicial (p. ej. el valor guardado) — SOLO se aplica al crear el
  /// controlador interno o la primera vez que se monta.
  final String? initialText;
  final ValueChanged<double>? onChanged;
  final String? hintText;
  final String? labelText;
  final TextStyle? style;
  final TextAlign textAlign;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final int maxDecimals;
  final InputDecoration? decoration;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final Widget? suffix;

  /// v24.1 (patrón calculadora §9.2): campo de SOLO LECTURA — el teclado
  /// del sistema jamás aparece (en el teléfono el IME comprimía TODO el
  /// layout: «si yo subo todo sube»). La única vía de entrada es el
  /// VeKeypad, como en una calculadora de verdad.
  final bool readOnly;

  /// Toque sobre el campo (p. ej. cambiar el lado activo del conversor).
  final VoidCallback? onTap;

  @override
  State<MoneyField> createState() => _MoneyFieldState();
}

class _MoneyFieldState extends State<MoneyField> {
  TextEditingController? _own;
  TextEditingController get _ctrl =>
      widget.controller ?? (_own ??= TextEditingController());

  /// Guard anti-recursión: el re-formateo dispara el listener del propio
  /// controlador; sin esto el cursor baila.
  bool _formatting = false;

  /// Último texto formateado aceptado (la referencia del MODO BORRADO: el
  /// texto nuevo debe ser SUBSECUENCIA de este para contar como borrado).
  String _last = '';

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _own = TextEditingController(
        text: _format(_canon(widget.initialText ?? '')),
      );
      _last = _own!.text;
    } else {
      _last = _ctrl.text;
    }
    _ctrl.addListener(_onCtrl);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onCtrl);
    _own?.dispose();
    super.dispose();
  }

  /// Canon del texto: SOLO dígitos y UNA coma decimal. Detección del
  /// separador decimal en dos pasadas (por el ÚLTIMO separador):
  /// · coma al final → coma decimal y los puntos son MIL ES-VE
  ///   («40.000,00» → 40000,00 — crítico para setText programáticos);
  /// · punto al final → decimal, SALVO el patrón de miles clásico
  ///   («1.000» sin coma y 3+ dígitos tras el punto = mil, no 1,0).
  ///   v19.6 (bug del dueño): teclear el 5.º dígito sobre «4.000» deja
  ///   «4.0000» — el punto NO puede volverse decimal ahí: es el separador
  ///   de miles a medio grupo (antes: «4,0000» = 4, y 40 mil se volvía 4).
  ///   Regla: sin coma en el texto, el punto es decimal SOLO con 1-2
  ///   dígitos detrás, o cuando lo de adelante es puro cero («0.0001»,
  ///   hábito EN de las tasas chiquitas).
  ///
  /// v29 (V-3 · MODO BORRADO, bug del dueño): cuando [borrado] es true el
  /// texto nuevo SOLO quitó caracteres del formato propio — la intención
  /// de edición se conserva y los puntos siguen siendo MIL ES-VE (borrar un
  /// dígito de «1.000» deja «1.00», que NO es 1 coma 00: es 100). La coma,
  /// si sobrevivió al borrado, sigue siendo la decimal.
  String _canon(String raw, {bool borrado = false}) {
    final clean = raw.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (clean.isEmpty) return '';
    final lastComma = clean.lastIndexOf(',');
    final lastDot = clean.lastIndexOf('.');
    String decSep;
    if (borrado) {
      // Modo borrado: la coma (si existe) es la decimal; los puntos son
      // separadores de miles que caen solos — jamás se re-interpretan.
      decSep = lastComma >= 0 ? ',' : '';
    } else if (lastComma > lastDot) {
      decSep = ',';
    } else if (lastDot > lastComma) {
      final digitsAfter = clean.length - lastDot - 1;
      // Miles: 3+ dígitos tras el punto y algo antes que NO sea cero
      // (cero inicial = decimal explícito: «0.0001» es una tasa, no 1).
      final intPart = clean
          .substring(0, lastDot)
          .replaceAll(RegExp(r'[^0-9]'), '');
      final intIsZero = RegExp(r'^0*$').hasMatch(intPart);
      final isThousands =
          lastDot > 0 && lastComma < 0 && digitsAfter >= 3 && !intIsZero;
      decSep = isThousands ? '' : '.';
    } else {
      decSep = '';
    }
    final sb = StringBuffer();
    var dec = false;
    for (final ch in clean.split('')) {
      final isDigit = ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39;
      if (isDigit) {
        sb.write(ch);
      } else if (!dec && decSep.isNotEmpty && ch == decSep) {
        if (sb.isEmpty) sb.write('0'); // «,5» → «0,5»
        sb.write(',');
        dec = true;
      }
    }
    var canon = sb.toString();
    final comma = canon.indexOf(',');
    if (comma >= 0 && canon.length - comma - 1 > widget.maxDecimals) {
      canon = canon.substring(0, comma + 1 + widget.maxDecimals);
    }
    return canon;
  }

  /// Canon → texto con puntos de miles: «1234567,5» → «1.234.567,5».
  String _format(String canon) {
    final parts = canon.split(',');
    final digits = parts[0].replaceAll(RegExp(r'^0+(?=[0-9])'), '');
    final sb = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      sb.write(digits[i]);
      final rest = digits.length - 1 - i;
      if (rest > 0 && rest % 3 == 0) sb.write('.');
    }
    var out = sb.toString();
    if (parts.length > 1) out = '$out,${parts[1]}';
    return out;
  }

  /// Caracteres con valor (dígitos + coma) antes del offset — para restaurar
  /// el cursor en su posición lógica tras el re-formateo.
  static int _valueCharsBefore(String s, int offset) {
    var n = 0;
    for (var i = 0; i < offset && i < s.length; i++) {
      final c = s[i];
      final isDigit = c.codeUnitAt(0) >= 0x30 && c.codeUnitAt(0) <= 0x39;
      if (isDigit || c == ',') n++;
    }
    return n;
  }

  static int _offsetAfter(String s, int valueChars) {
    var n = 0;
    for (var i = 0; i < s.length; i++) {
      if (n >= valueChars) return i;
      final c = s[i];
      final isDigit = c.codeUnitAt(0) >= 0x30 && c.codeUnitAt(0) <= 0x39;
      if (isDigit || c == ',') n++;
    }
    return s.length;
  }

  /// ¿Es [ nueva] una SUBSECUENCIA de [vieja]? (mismos caracteres, en el
  /// mismo orden, con alguno(s) de menos — el perfil exacto de un borrado).
  /// R-29c: un REPLACE completo (pegar «3.5» sobre «1.000,5») NO lo es y
  /// cae al canon normal — el hábito EN «3.5 = 3,5» vive.
  static bool _esSubsecuencia(String nueva, String vieja) {
    if (nueva.length >= vieja.length) return false;
    var j = 0;
    for (var i = 0; i < vieja.length && j < nueva.length; i++) {
      if (vieja[i] == nueva[j]) j++;
    }
    return j == nueva.length;
  }

  /// Re-formatea el texto del controlador (sea edición del usuario o
  /// setText programático). El cursor se conserva en su posición lógica; en
  /// cambios programáticos (sin selección válida) va al final.
  void _onCtrl() {
    if (_formatting) return;
    _formatting = true;
    try {
      final old = _ctrl.text;
      final selection = _ctrl.selection;
      // v29 (V-3): MODO BORRADO — el texto nuevo es SUBSECUENCIA del
      // formato propio (solo se quitaron caracteres). R-29c: REPLACE
      // completos más cortos NO son borrado y siguen el canon normal.
      final borrado = _esSubsecuencia(old, _last);
      final formatted = _format(_canon(old, borrado: borrado));
      final keep = selection.isValid && selection.baseOffset <= old.length
          ? _valueCharsBefore(old, selection.baseOffset)
          : _valueCharsBefore(old, old.length);
      _ctrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(
          offset: _offsetAfter(formatted, keep).clamp(0, formatted.length),
        ),
      );
      _last = formatted;
    } finally {
      _formatting = false;
    }
  }

  /// Entrada del USUARIO (TextField.onChanged): re-formatea (ya lo hizo el
  /// listener) y emite el número. Los setText externos NO pasan por aquí.
  void _onUserInput(String _) {
    widget.onChanged?.call(parseLocaleNum(_ctrl.text) ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      // v24.1: en readOnly el cursor solo se muestra si hay onTap —
      // feedback del lado ACTIVO sin abrir el teclado del sistema.
      showCursor: widget.readOnly ? true : null,
      onTap: widget.onTap,
      textAlign: widget.textAlign,
      style: widget.style,
      textInputAction: widget.textInputAction,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      onChanged: _onUserInput,
      onSubmitted: widget.onSubmitted == null
          ? null
          : (v) => widget.onSubmitted!(v),
      decoration:
          widget.decoration ??
          InputDecoration(
            hintText: widget.hintText,
            labelText: widget.labelText,
            suffix: widget.suffix,
          ),
    );
  }
}

/// ─── VeKeypad (v25 «HOJA») ────────────────────────────────────────────────
/// Teclado numérico propio del conversor: 0-9 · «,» decimal es-VE · ⌫.
/// Tecla = CUADRADO TONAL (muted) radius 16 SIN borde, h 50, cifras Space
/// Grotesk tabulares 30. Háptica sutil (`selectionClick`) y `Semantics`
/// por tecla. «⌫» y «,» en tinta muted — son herramientas, no datos (§5).
///
/// v29 (H-25 · orden del dueño): el teclado es la ÚNICA vía de entrada del
/// Conversor — «⌫» con PULSACIÓN LARGA limpia el campo activo (convención
/// de calculadora, háptico propio y Semantics propio).
/// v54 (GF-B3): la tecla CRECE con el escalado del sistema (a 1,5× el
/// dígito de 30 partía la caja fija de 50 — a11y 1.4.4, mismo patrón del
/// fix B-8 v53 en VeInput).
class VeKeypad extends StatelessWidget {
  const VeKeypad({super.key, required this.onKey, this.onClear});

  /// Tecla pulsada: '0'…'9' · ',' · '⌫'.
  final ValueChanged<String> onKey;

  /// v29 (H-25): pulsación LARGA de «⌫» — limpia el campo activo.
  final VoidCallback? onClear;

  static const List<List<String>> _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    [',', '0', '⌫'],
  ];

  String _semantics(String k) => switch (k) {
    // v51 (B-6): con el cursor vivo (v50) el borrado es ANTES del cursor,
    // no «el último» a ciegas.
    '⌫' => 'Borrar el dígito anterior al cursor',
    ',' => 'Coma decimal',
    _ => k,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final quiet = scheme.onSurfaceVariant;
    // v54 (GF-B3): la caja de la tecla escala con el textScaler — el
    // dígito de 30 px nunca supera su caja (la base 50 se mide con el
    // MISMO escalador que la cifra).
    final double keyH = MediaQuery.textScalerOf(context)
        .scale(50)
        .clamp(50.0, 90.0);
    Widget key(String k) {
      final isTool = k == '⌫' || k == ',';
      final esBackspace = k == '⌫';
      return Semantics(
        button: true,
        label: esBackspace && onClear != null
            ? 'Borrar el dígito anterior al cursor; mantén pulsado para limpiar el campo'
            : _semantics(k),
        child: TapScale(
          onTap: () {
            HapticFeedback.selectionClick();
            onKey(k);
          },
          // v29 (H-25): ⌫ largo = limpiar el campo activo.
          onLongPress: esBackspace && onClear != null
              ? () {
                  HapticFeedback.mediumImpact();
                  onClear!();
                }
              : null,
          child: Container(
            // v25 «HOJA»: tecla tonal SIN borde — h 50 (acortada en v36,
            // el doc decía 56 sin dueño), radio 16; escala con el
            // textScaler (GF-B3 v54).
            height: keyH,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              k,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                // v40 (VIS-12): 30 — su propio doc dice «cifras… 30»
                // (§9 canónico); 28 era un intermedio sin dueño.
                fontSize: 30,
                // v41 (DEPS-4): w700 — SpaceGrotesk declara 500/700; el w600
                // renderizaba Bold en silencio (matching hacia arriba).
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isTool ? quiet : scheme.onSurface,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      spacing: 6,
      children: [
        for (final row in _rows)
          Row(
            spacing: 6,
            children: [for (final k in row) Expanded(child: key(k))],
          ),
      ],
    );
  }
}

/// ─── GapChip (v23 · GUI simple · comparativa CalculaYa) ─────────────────────
/// Brecha porcentual de una tasa propia contra el Dólar BCV:
/// «+12,4 % vs Dólar BCV» (v51: el doc acompañaba al render).
/// Texto tabular 11 px; tinta warn cuando la prima supera el 5 %,
/// neutral si no (§5: el color SOLO significa). Recibe la brecha ya
/// calculada; null/nan → el chip NO se pinta (sin BCV no hay brecha
/// honesta, jamás un «NaN»).
class GapChip extends StatelessWidget {
  const GapChip({super.key, this.gapPct});

  /// Brecha en % ((bsPerUsd / bcv - 1) * 100); null la oculta.
  final double? gapPct;

  @override
  Widget build(BuildContext context) {
    final g = gapPct;
    if (g == null || g.isNaN || !g.isFinite) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;
    final hot = g.abs() > 5;
    final sign = g >= 0 ? '+' : '−';
    // v25 «HOJA»: SOLO texto de color — sin fondo ni borde.
    return Text(
      '$sign${fmtNum(g.abs(), decimals: 1)} % vs Dólar BCV',
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: hot ? ink.warn : scheme.onSurfaceVariant,
      ),
    );
  }
}

/// Banner de salud de tasas (§9 ui-bits). Tres causas, tres copys:
/// · SIN RED (v17.8, señal viva de connectivity_plus): calmado — las
///   tasas guardadas siguen siendo la verdad y la red vuelve sola.
/// · TASAS VIEJAS (>15 min con red): aviso con reintentar.
/// · TODO DEL SNAPSHOT (v2.0 §5.1): ninguna API respondió en vivo y el
///   tablero se sirve del último valor guardado — banner honesto con la
///   fecha del último ciclo vivo.
class RateHealthBanner extends StatelessWidget {
  const RateHealthBanner({
    super.key,
    required this.stale,
    this.offline = false,
    this.onRetry,
    this.snapshotDate,
  });

  final bool stale;
  final bool offline;
  final VoidCallback? onRetry;

  /// v2.0: fecha del último ciclo vivo (fetchedAt) cuando TODO el tablero
  /// viene de snapshot — «Sin respuesta de API · usando último snapshot
  /// del [fecha]».
  final DateTime? snapshotDate;

  @override
  Widget build(BuildContext context) {
    final bool snapshotMode = snapshotDate != null;
    if (!stale && !offline && !snapshotMode) return const SizedBox.shrink();
    final VeInk sem = VeColors.of(context);
    final bool netDown = offline && stale;
    final String fecha = snapshotDate != null ? fmtDate(snapshotDate!) : '';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      // v25 «HOJA»: banner tonal PLANO — fill suave, sin borde.
      decoration: BoxDecoration(
        // v45 (Goldfish): tokens §8 con su fondo tenue de fábrica — el
        // blend warn al 9 % dejaba el texto claro a 4.46:1 (AA 4.5).
        color: netDown ? sem.infoBg : sem.warnBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            netDown
                ? Icons.wifi_off
                : (snapshotMode ? Icons.history_rounded : Icons.hourglass_top),
            size: 14,
            color: netDown ? sem.manual : sem.warn,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              // v68 (GF-B13 · Goldfish): el banner aparece y cambia de
              // mensaje EN VIVO para TalkBack (WCAG 4.1.3) — es el aviso de
              // honestidad de datos (§5) y no se oía. Solo el texto (el
              // ícono duplicaría la lectura).
              liveRegion: true,
              child: Text(
                netDown
                    ? 'Sin conexión — tasas guardadas a la vista'
                    : snapshotMode
                    ? 'Sin respuesta de API · usando el último snapshot del $fecha'
                    : 'Las tasas no se actualizan desde hace más de 15 min',
                style: TextStyle(
                  fontSize: 13.5,
                  color: netDown ? sem.manual : sem.warn,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (!netDown && onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                // v41 (VIS-21): el reintento es el CTA de recuperación de
                // TODA la app — caja de golpe 44×44 (el fondo del botón es
                // transparente: el visual sigue siendo el texto).
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Reintentar', style: TextStyle(fontSize: 13.5)),
            ),
        ],
      ),
    );
  }
}

// (v26 · orden del dueño) RateTicker — la cinta de cotizaciones del
// Inicio — SE RETIRÓ: las tasas ya viven en la sección Cotización y el
// papel gana ese alto para el contenido. Sus ajustes (modo/tamaño/
// velocidad) y los campos del modelo viajaron con ella.

/// Dueño del ciclo de vida de controllers/notifiers de una hoja o diálogo
/// (v68 · GF-A1 Goldfish): el dispose corre cuando la RUTA se desmonta de
/// verdad (al terminar la animación de salida), no cuando el future de
/// showDialog/showVeSheet resuelve en el pop — que es ANTES, y el TextField
/// se reconstruía cada frame con un controller ya muerto («used after
/// being disposed» en debug; oyentes perdidos en release). Es el molde de
/// _RecordEditDialog (v67 GF-A2b) para hojas con builder+footer separados,
/// donde un único StatefulWidget no puede abarcar ambos: el contenido es
/// dueño del ciclo de vida y los hijos se desmontan antes del dispose del
/// padre (orden garantizado del framework).
class VeDisposeOwner extends StatefulWidget {
  const VeDisposeOwner({
    super.key,
    required this.onDispose,
    required this.child,
  });

  /// Se invoca UNA sola vez, al desmontarse la ruta que monta este widget.
  final VoidCallback onDispose;

  final Widget child;

  @override
  State<VeDisposeOwner> createState() => _VeDisposeOwnerState();
}

class _VeDisposeOwnerState extends State<VeDisposeOwner> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// ─── Tintas semánticas por divisa / categoría (CONTRATO §8) ────────────────
/// CONTRATO PARA FEATURE-AGENT: `currencyInk(Currency)` y
/// `categoryInk(String)` son helpers PURos sin BuildContext — devuelven la
/// tinta canónica CLARA de cada divisa/categoría de fuente. Sirven para
/// colorea dots/badges/datos donde ya existe contexto de tema o para PDFs
/// con tema fijo claro. Para tinta con tema oscuro usa VeColors.of(context).

/// Tinta firma por divisa (§8): VES azul · USD rojo · EUR violeta ·
/// COP oliva · BRL verde · MXN magenta · USDT teal.
Color currencyInk(Currency c) => switch (c) {
  Currency.ves => Color(0xFF2563EB),
  Currency.usd => Color(0xFFCF4437),
  Currency.eur => Color(0xFF6E5BB8),
  Currency.cop => Color(0xFF5D6B13),
  Currency.brl => Color(0xFF12873C),
  Currency.mxn => Color(0xFFB03D90),
  Currency.usdt => VeColors.usdtLight,
};

/// Tinta por categoría de fuente de tasa (código string del enum
/// SourceCategory: 'official' | 'mixed' | 'parallel' | 'manual').
/// Tolerante: código desconocido → neutro (mutedFg claro).
Color categoryInk(String sourceCategory) => switch (sourceCategory) {
  'official' => VeColors.posLight,
  'mixed' => VeColors.warnLight,
  'parallel' => VeColors.negLight,
  'manual' => VeColors.manualLight,
  _ => VeColors.mutedFgLight,
};

/// Marca de la app: tile azul-noche con la «V» blanca en SpaceGrotesk bold.
/// Tamaños fijados por §8 (header 24×24 radius 6).
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 24, this.radius = 6});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF22354E),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        'V',
        style: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: size * 0.58,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          height: 1.0,
        ),
      ),
    );
  }
}

/// Copia al portapapeles con toast unificado (v17.5).
/// v21.2: clic de selección — la copia se siente confirmada en la mano.
void copiarAlPortapapeles(BuildContext context, String text, String aviso) {
  HapticFeedback.selectionClick();
  Clipboard.setData(ClipboardData(text: text));
  showToast(context, aviso, kind: ToastKind.ok);
}

/// Tipos del aviso unificado (v17.5 · sugerencia del modelo de apoyo:
/// «banners/snackbars unificados»): un solo lenguaje de feedback efímero
/// para TODA la app — cero SnackBars crudos sueltos con estilos distintos.
enum ToastKind { info, ok, warn, error }

/// Aviso unificado «toast-papel»: flotante, esquina 12, superficie de tinta
/// invertida, icono semántico por tipo y acción opcional. Siempre reemplaza
/// al aviso anterior (hideCurrentSnackBar) para no encolar ruido.
void showToast(
  BuildContext context,
  String msg, {
  ToastKind kind = ToastKind.info,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  // El toast vive sobre superficie INVERTIDA (fg): en claro es tinta oscura
  // → usamos las semánticas dark; en grafito es superficie clara → claras.
  // v40 (VIS-1): fgDark/fgLight son «el fg DEL tema oscuro/claro», no
  // «tinta oscura/clara» — la versión anterior pintaba el toast del color
  // del papel (1.05:1) y el icono info + la acción a 1.00:1: invisibles.
  final bool inv = Theme.of(context).brightness == Brightness.light;
  final VeInk sem = inv ? const VeInk.dark() : const VeInk.light();
  final Color infoInk = inv ? VeColors.primaryDark : VeColors.primaryLight;
  final (IconData icon, Color ink) = switch (kind) {
    ToastKind.info => (Icons.info_outline_rounded, infoInk),
    ToastKind.ok => (Icons.check_circle_outline, sem.pos),
    ToastKind.warn => (Icons.warning_amber_rounded, sem.warn),
    ToastKind.error => (Icons.error_outline, sem.neg),
  };
  final Color toastBg = inv ? VeColors.fgLight : VeColors.fgDark;
  final Color toastFg = inv ? VeColors.fgDark : VeColors.fgLight;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        elevation: 0,
        backgroundColor: toastBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(icon, size: 17, color: ink),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                msg,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: toastFg,
                ),
              ),
            ),
            // Acción integrada (SnackBarAction no permite tinta propia en este
            // Flutter): TextButton con la tinta de info sobre el fondo invertido.
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: infoInk,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  // v41 (VIS-21): la acción del toast («Ver historial»…) es
                  // salida única del aviso — golpe 44×44, visual intacto.
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(actionLabel),
              ),
          ],
        ),
      ),
    );
}

/// Etiqueta de divisa (v17.5 · sugerencia «USD vs Bs indistinguibles»):
/// píldora caps con tinta por divisa — USD con tinta primaria (protagonista),
/// Bs neutra, el resto con la semántica VeInk (COP oliva · BRL verde ·
/// MXN magenta · EUR violeta). El color NUNCA dice oficial/paralelo (eso es
/// de datos); solo identifica la divisa junto a la cifra.
class CurrencyTag extends StatelessWidget {
  const CurrencyTag(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final VeInk sem = VeColors.of(context);
    final String c = code.toUpperCase();
    final (Color ink, String label) = switch (c) {
      'USD' => (scheme.primary, 'USD'),
      'VES' => (scheme.onSurfaceVariant, 'Bs'),
      'COP' => (sem.cop, 'COP'),
      'BRL' => (
        // v40 (VIS-17): 11 px w800 pide 4.5:1 — en claro la tinta pura da
        // 4.42:1; oscurecida 15 % (patrón textInk) cumple con holgura.
        Theme.of(context).brightness == Brightness.dark
            ? sem.brl
            : Color.lerp(Colors.black, sem.brl, 0.85) ?? sem.brl,
        'BRL',
      ),
      'MXN' => (sem.mxn, 'MXN'),
      'EUR' => (sem.manual, 'EUR'),
      _ => (scheme.onSurfaceVariant, c),
    };
    // v25 «HOJA»: etiqueta SOLO texto de color — sin píldora.
    return Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: ink,
      ),
    );
  }
}

/// Genera un color estable a partir de un hash (para gráficas/tiendas).
Color tintOf(String key, List<Color> palette) =>
    palette[key.hashCode.abs() % palette.length];

/// Paleta de 8 tintes para gráficas (var(--chart-1..8) del web).
List<Color> chartPalette(BuildContext context) {
  final VeInk sem = VeColors.of(context);
  return [
    Theme.of(context).colorScheme.primary,
    sem.pos,
    sem.neg,
    sem.warn,
    sem.manual,
    sem.cop,
    sem.brl,
    sem.mxn,
  ];
}

/// Helper: formatea moneda según el código string del modelo.
String fmtMoneyCode(double v, String code) =>
    fmtCurrency(v, CurrencyX.from(code));

/// math importado para usos futuros (proporciones de donut).
double clamp01(double v) => math.min(1, math.max(0, v));

/// Fecha corta local (intl para robustez en meses raros).
String fmtMesAno(DateTime d) => DateFormat.MMMM('es').format(d).substring(0, 3);

// ═══════════════════════════════════════════════════════════════════════════
// dp6 · Componentes adoptados del motor v17 «Consolidación nativa» (GUI dp6,
// decisión del dueño: el actual manda, se integra lo que faltaba). Adaptados
// a los tokens de ESTA rama (VeText/VeColors/SourceSeal) — sin segundas
// bibliotecas. Botones (Primary/Ghost), Paginator y CategoryLegend.
// ═══════════════════════════════════════════════════════════════════════════

/// Botón primario de la casa v25 «HOJA»: píldora de tinta sólida h44
/// (radius 999). Unifica el FilledButton crudo que quedaba suelto.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.text, {super.key, this.onPressed, this.icon});

  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: const StadiumBorder(),
      ),
      icon: icon != null ? Icon(icon, size: 18) : null,
      label: Text(text),
    );
  }
}

/// Botón fantasma v25 «HOJA»: SOLO texto (h44, píldora al hover) — acción
/// secundaria visible sin competir con el primario. [ink] tiñe el texto
/// (para acciones destructivas/alerta).
class GhostButton extends StatelessWidget {
  const GhostButton(
    this.text, {
    super.key,
    this.onPressed,
    this.icon,
    this.ink,
  });

  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: ink ?? scheme.onSurface,
        // v25 «HOJA»: ghost SIN borde y SIN fill.
        backgroundColor: Colors.transparent,
        side: BorderSide.none,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: const StadiumBorder(),
      ),
      icon: icon != null ? Icon(icon, size: 18) : null,
      label: Text(text),
    );
  }
}

/// Paginador accesible (Anterior · «Página X de Y» liveRegion · Siguiente).
/// Se oculta solo si hay una página o menos.
class Paginator extends StatelessWidget {
  const Paginator({
    super.key,
    required this.page,
    required this.totalPages,
    required this.onPage,
  });

  final int page; // 1-based
  final int totalPages;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (totalPages <= 1) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Página anterior',
            onPressed: page > 1 ? () => onPage(page - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            // craft: dismiss F6 el tooltip vive dos líneas arriba, en el mismo constructor
            style: IconButton.styleFrom(foregroundColor: scheme.primary),
          ),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Página $page de $totalPages',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Página siguiente',
            onPressed: page < totalPages ? () => onPage(page + 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            // craft: dismiss F6 el tooltip vive dos líneas arriba, en el mismo constructor
            style: IconButton.styleFrom(foregroundColor: scheme.primary),
          ),
        ],
      ),
    );
  }
}

/// Leyenda de categorías de tasa (v34 · código de colores del dueño): el
/// COLOR del nombre dice qué tipo de tasa es — verde oficial · rojo
/// mercado · naranja promedio · morado manual (v51: «paralelo» era el
/// nombre viejo de la categoría Mercado). Cada opción vive en
/// su PROPIA fila separada por hairlines (hallazgo del dueño: sin
/// separación las opciones se fundían). Usada en Bienvenida y Ajustes.
class CategoryLegend extends StatelessWidget {
  const CategoryLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final VeInk ink = VeColors.of(context);
    final rows = <(SourceCategory, String, String, Color)>[
      (
        SourceCategory.official,
        'Oficial',
        'Dólar BCV · TRM · Banxico · Real · EUR Oficial',
        ink.pos,
      ),
      (SourceCategory.parallel, 'Mercado', 'USDT VES · COP mercado', ink.neg),
      (SourceCategory.mixed, 'Promedio', 'Entre oficial y mercado', ink.warn),
      (SourceCategory.manual, 'Manual', 'Tu propia tasa', ink.manual),
    ];
    return Semantics(
      label:
          'Leyenda de colores de tasas: verde oficial, rojo mercado, '
          'naranja promedio, morado manual',
      child: Column(
        children: [
          for (final (cat, label, detail, c) in rows) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  // Muestra del COLOR: punto grande de la tinta de la
                  // categoría — exactamente como se pinta el nombre.
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: cat.textInk(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      detail,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (cat != SourceCategory.manual)
              Divider(
                height: 1,
                thickness: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.65),
              ),
          ],
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// ── Kit «Ve» · controles (Material 3 nativo, v25 «HOJA») (ex lib/widgets/ve/ · Fase 1b: kit fusionado) ────────────────────────
// ────────────────────────────────────────────────────────────────────────────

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
                    // (trigger del AppDropdown) son legales; textos e iconos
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

/// Opción de [AppDropdown] (valor + etiqueta visible).
class AppDropdownItem<T> {
  const AppDropdownItem({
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
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder,
    this.semantic,
  });

  final T? value;
  final List<AppDropdownItem<T>> options;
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
      // único trigger del kit sin rol: VeBtn/VeChip/ListItemTile/VeSegmented/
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

// ────────────────────────────────────────────────────────────────────────────
// ── Kit «Ve» · composición (rows, sheets y hairlines, v25 «HOJA») (ex lib/widgets/ve/ · Fase 1b: kit fusionado) ────────────────────────
// ────────────────────────────────────────────────────────────────────────────

/// Hairline firma de la hoja (línea al 65 % de alpha).
BorderSide veHairline(BuildContext context) {
  final border = context.ve.colorScheme.border;
  return BorderSide(color: border.withValues(alpha: 0.65));
}

// ──────────────────────────────────────────────────────────────── Card ─────

/// «Tarjeta» (v42, evolución de la v25 «HOJA»): UNA sola piel para todos
/// los casos — superficie + hairline + radio del sistema (kVeRadius). La
/// jerarquía interna la pone el contenido; si es interactiva, lleva además
/// InkWell con el asiento táctil 0.985. Antes la no-interactiva pintaba
/// «aire» y las secciones flotaban como texto sobre el papel.
class VeCard extends StatefulWidget {
  const VeCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.clip = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool clip;

  @override
  State<VeCard> createState() => _VeCardState();
}

class _VeCardState extends State<VeCard> {
  bool _press = false;

  @override
  Widget build(BuildContext context) {
    final bool interactive = widget.onTap != null;

    Widget content = Padding(padding: widget.padding, child: widget.child);

    // v43 (Goldfish G-12): UNA sola piel — la tarjeta interactiva también
    // pinta superficie + hairline; la no-interactiva no lleva InkWell.
    final scheme = context.ve.colorScheme;
    Widget card = Container(
      clipBehavior: widget.clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: scheme.card,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(kVeRadius),
      ),
      child: interactive
          ? Material(type: MaterialType.transparency, child: content)
          : content,
    );

    if (!interactive) return card;

    return Semantics(
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _press = true),
          onTapUp: (_) => setState(() => _press = false),
          onTapCancel: () => setState(() => _press = false),
          child: AnimatedScale(
            // v21.1: presión táctil — el bloque se asienta 1.5 % al tocar
            // con la curva firma. Respeta disableAnimations.
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            scale: _press && !MediaQuery.disableAnimationsOf(context)
                ? 0.985
                : 1.0,
            child: card,
          ),
        ),
      ),
    );
  }
}

/// Grupo de filas divididas (Group + Row del prototipo) v25 «HOJA»:
/// contenedor transparente con hairlines entre hijos y filas de mínimo 52 px
class VeGroup extends StatelessWidget {
  const VeGroup({super.key, required this.children, this.semantic});

  final List<Widget> children;
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      label: semantic,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: scheme.border.withValues(alpha: 0.65),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Fila de lista v25 «HOJA»: transparente (sin hover-fill), ≥52 px, tap con
/// InkWell; `danger` en tinta negativa.
class ListItemTile extends StatefulWidget {
  const ListItemTile({
    super.key,
    required this.label,
    this.sub,
    this.right,
    this.onTap,
    this.danger = false,
    this.showChevron = false,
    this.semantic,
    this.selected,
  });

  final Widget label;
  final Widget? sub;
  final Widget? right;
  final VoidCallback? onTap;
  final bool danger;
  final bool showChevron;
  final String? semantic;

  /// Estado de selección (v47 B-2): filas-radio del repo (modos de conexión,
  /// rangos de gobierno, compra asociada) — TalkBack oye «selected» como en
  /// VeChip/RateBadge. null = fila que no es selección.
  final bool? selected;

  @override
  State<ListItemTile> createState() => _ListItemTileState();
}

class _ListItemTileState extends State<ListItemTile> {
  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;

    final content = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              DefaultTextStyle(
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: widget.danger ? ink.neg : scheme.foreground,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: widget.label,
                ),
              ),
              if (widget.sub != null) ...[
                const SizedBox(height: 2),
                DefaultTextStyle(
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    height: 1.35,
                    color: scheme.mutedForeground,
                  ),
                  // v32 (orden del dueño): el sub LARGO ENVUELVE a varias
                  // líneas — FittedBox.scaleDown lo encogía hasta texto
                  // microscópico (modos de Sala, filas de Ajustes). El
                  // texto se lee COMPLETO, a su tamaño real.
                  child: widget.sub!,
                ),
              ],
            ],
          ),
        ),
        if (widget.right != null) ...[
          const SizedBox(width: 12),
          DefaultTextStyle(
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: scheme.mutedForeground,
            ),
            child: widget.right!,
          ),
        ],
        if (widget.showChevron) ...[
          const SizedBox(width: 8),
          Icon(
            LucideIcons.chevronRight,
            size: 14,
            color: scheme.mutedForeground,
          ),
        ],
      ],
    );

    final row = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: content,
    );

    if (widget.onTap == null) {
      return Semantics(label: widget.semantic, child: row);
    }
    return Semantics(
      label: widget.semantic,
      button: true,
      // v47 (B-2): el estado de selección se anuncia (null no toca el nodo).
      selected: widget.selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: widget.onTap, child: row),
      ),
    );
  }
}

// ──────────────────────────────────────────────────── Jerarquía texto ──────

/// Rótulo de sección en mayúsculas (eyebrow): 11 px w600 tracking .08em,
/// con slot `right` para acciones de encabezado.
class VeEyebrow extends StatelessWidget {
  const VeEyebrow({
    super.key,
    required this.child,
    this.right,
    // v22.0 (GUI clara · orden del dueño): línea de explicación bajo el
    // eyebrow — cada sección de Inicio dice en una frase qué ofrece, sin
    // adivinar. Muda (12 px, muted): jerarquía sin ruido.
    this.hint,
    // v36 (Goldfish m3): aire superior configurable. En páginas planas son
    // 24 px; dentro de una tarjeta que ya tiene padding, 0 evita el aire
    // muerto de 38 px arriba vs 14 px abajo.
    this.top = 24,
  });

  final Widget child;
  final Widget? right;

  /// Explicación de una línea para la sección (opcional).
  final String? hint;

  /// Aire superior (px).
  final double top;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: DefaultTextStyle(
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.84,
                    color: scheme.mutedForeground,
                  ),
                  child: child,
                ),
              ),
              ?right,
            ],
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                hint!,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  height: 1.35,
                  color: scheme.mutedForeground,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Título de página del prototipo: eyebrow opcional arriba, 22 px Space
/// Grotesk semibold tracking -0.02em, acciones a la derecha.
class VeTitle extends StatelessWidget {
  const VeTitle({
    super.key,
    required this.child,
    this.sub,
    this.right,
    this.leading,
  });

  final Widget child;

  /// Subtítulo DEBAJO del título (v20 · orden del dueño): antes se pintaba
  /// ENCIMA en caps y leía como «texto arriba del header». Ahora es un
  /// subtítulo de verdad, mudo, bajo el número grande.
  final Widget? sub;
  final Widget? right;

  /// Acción al inicio (botón atrás de rutas sin tab: Historial).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        // v69 (orden del dueño · «títulos o headers del mismo tamaño y
        // lugar originalmente»): el título se ANCLA AL TOPE de la fila —
        // antes la alineación .end lo bajaba hasta el fondo de las acciones
        // (leading/right): el título de Productos/Historial nacía ~14 px
        // más abajo que el de Lista y los headers saltaban al cambiar de
        // pestaña. Con .start el texto grande SIEMPRE nace al ras (las
        // acciones cuelgan alineadas arriba, mismas alturas del kit).
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DefaultTextStyle(
                  style: VeText.displayNum(
                    30,
                    color: scheme.foreground,
                    weight: FontWeight.w600,
                  ).copyWith(height: 1.2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: child,
                  ),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 4),
                  DefaultTextStyle(
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.mutedForeground,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: sub!,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (right != null) ...[const SizedBox(width: 12), right!],
        ],
      ),
    );
  }
}

/// Entrada de pantalla (anim-in del prototipo): fade + 6 px hacia arriba en
/// 180 ms al montar la ruta.
class VeEntry extends StatelessWidget {
  const VeEntry({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // v62 (G10): reduced motion del sistema — entrada directa, sin fade
    // ni desplazamiento.
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 6 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────── Sheet ─────

/// Sheet del prototipo: bottom-sheet en móvil y modal centrado en escritorio
/// (≥ 700 px), con la MISMA cromática exacta: cabecera 48 px (título + ✕),
/// cuerpo scrollable y pie opcional con área segura.
///
/// TECHO (TASK-35 · p3, como el `max-h-[88dvh]` del prototipo): la hoja
/// completa JAMÁS supera el 88 % de la altura ÚTIL (bajo la barra de
/// estado) — el cuerpo scrollea dentro de ese límite y nada «sube sin
/// techo» por encima del notch.
///
/// Construido sobre `showModalBottomSheet` (móvil) y `showDialog` (escritorio).
Future<T?> showVeSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  Widget? footer,
  Widget? trailing,
  bool wide = false,
  bool dismissible = true,
}) {
  final bool desktop = MediaQuery.sizeOf(context).width >= 700;
  final shad = context.ve;
  final barrier = shad.brightness == Brightness.dark
      ? Colors.black.withValues(alpha: 0.55)
      : Colors.black.withValues(alpha: 0.40);
  // TECHO (v24 fix): se calcula con el MediaQuery del CONTEXTO QUE ABRE —
  // el modal bottom sheet con useSafeArea expone un MediaQuery sin padding
  // y el 88 % «útil» se inflaría sobre la barra de estado.
  final double ceiling =
      ((MediaQuery.sizeOf(context).height -
                  MediaQuery.paddingOf(context).top -
                  MediaQuery.viewInsetsOf(context).bottom) *
              0.88)
          .clamp(120.0, double.infinity);

  if (desktop) {
    return showDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      barrierColor: barrier,
      // El overlay del PopupRoute posiciona al hijo ARRIBA-IZQUIERDA si
      // nadie lo alinea (bug visto en runtime): el modal se centra aquí y
      // el chrome se auto-limita con su maxWidth + techo.
      builder: (context) => Center(
        child: _VeSheetChrome(
          title: title,
          footer: footer,
          trailing: trailing,
          wide: wide,
          dismissible: dismissible,
          ceiling: ceiling,
          body: builder(context),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: barrier,
    isDismissible: dismissible,
    enableDrag: false,
    // v42 (Goldfish H-1): el modal NO reserva el teclado por sí solo — sin
    // este Padding los campos y el pie quedaban detrás del IME.
    showDragHandle: false,
    builder: (context) {
      final double kb = MediaQuery.viewInsetsOf(context).bottom;
      // v42 (Goldfish R-1): el techo se RECALCULA con el teclado abierto —
      // si no, la hoja medía 0.88·H + IME y recortaba título y primeros campos.
      final double liveCeiling = (ceiling - kb).clamp(120.0, double.infinity);
      return Padding(
        padding: EdgeInsets.only(bottom: kb),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: double.infinity,
            child: _VeSheetChrome(
              title: title,
              footer: footer,
              trailing: trailing,
              wide: wide,
              dismissible: dismissible,
              ceiling: liveCeiling,
              body: builder(context),
              bottomSheet: true,
            ),
          ),
        ),
      );
    },
  );
}

/// Hoja de MEDIA PANTALLA arrastrable (v20 · orden del dueño): los menús
/// contextuales de producto/ítem NACEN a la mitad («suban y que den a la
/// mitad») y solo cubren todo si el usuario las SUBE deslizando el
/// contenido hacia arriba — snap en 0.5 y 0.95, nunca de golpe.
///
/// En escritorio (≥700) mantiene el modal centrado de [showVeSheet]: la
/// media pantalla arrastrable es un patrón de teléfono.
Future<T?> showVeHalfSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  Widget? footer,
  Widget? trailing,
  bool wide = false,
  bool dismissible = true,
}) {
  final bool desktop = MediaQuery.sizeOf(context).width >= 700;
  if (desktop) {
    return showVeSheet<T>(
      context: context,
      title: title,
      builder: builder,
      footer: footer,
      trailing: trailing,
      wide: wide,
      dismissible: dismissible,
    );
  }
  final shad = context.ve;
  final barrier = shad.brightness == Brightness.dark
      ? Colors.black.withValues(alpha: 0.55)
      : Colors.black.withValues(alpha: 0.40);

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: barrier,
    isDismissible: dismissible,
    enableDrag: true,
    // v42 (Goldfish H-2): sin el asa duplicada del tema (48 px muertos).
    showDragHandle: false,
    builder: (context) {
      final double kb = MediaQuery.viewInsetsOf(context).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: kb),
        child: DraggableScrollableSheet(
          expand: false,
          // Nace a la mitad; mínimo utilizable 0.30; techo casi total.
          initialChildSize: 0.5,
          minChildSize: 0.30,
          maxChildSize: 0.95,
          snap: true,
          snapSizes: const [0.5, 0.95],
          builder: (context, scrollController) => _VeHalfChrome(
            title: title,
            footer: footer,
            trailing: trailing,
            wide: wide,
            dismissible: dismissible,
            scrollController: scrollController,
            body: builder(context),
          ),
        ),
      );
    },
  );
}

/// Chrome de la hoja a media pantalla: asa de arrastre + cabecera del
/// sistema + cuerpo que scrollea CON el controlador de la hoja (subir el
/// scroll expande la hoja) + pie pegado.
class _VeHalfChrome extends StatelessWidget {
  const _VeHalfChrome({
    required this.title,
    required this.body,
    required this.footer,
    required this.wide,
    required this.dismissible,
    required this.scrollController,
    this.trailing,
  });

  final String title;
  final Widget body;
  final Widget? footer;
  final Widget? trailing;
  final bool wide;
  final bool dismissible;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final double maxW = wide ? 576 : 448;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Asa de arrastre (señal nativa de hoja deslizable).
              Container(
                height: 18,
                alignment: Alignment.center,
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.mutedForeground.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Container(
                height: 48,
                padding: const EdgeInsets.only(left: 16, right: 8),
                decoration: BoxDecoration(
                  border: Border(bottom: veHairline(context)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.foreground,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                    if (dismissible)
                      // v23.3 (pez 2-a P1-1): caja de golpe ≥44 — visual
                      // 32 (mismo icono 15), pista 44×44 centrada.
                      const _VeSheetCloseBtn(),
                  ],
                ),
              ),
              // Cuerpo: el MISMO controlador de la hoja — al llegar al
              // tope del contenido, seguir subiendo EXPANDE la hoja.
              // v60 (orden del dueño · modal de edición): el teclado ya
              // lo reserva el Padding exterior de showVeHalfSheet — esta
              // segunda franja (16 + IME) dejaba un hueco muerto entre
              // los campos y los botones del pie (Quitar / Guardar
              // cambios) cada vez que se editaba con el teclado abierto.
              Flexible(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  child: body,
                ),
              ),
              if (footer != null)
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  decoration: BoxDecoration(
                    border: Border(top: veHairline(context)),
                  ),
                  child: SafeArea(
                    top: false,
                    minimum: const EdgeInsets.only(bottom: 4),
                    child: Row(children: [Expanded(child: footer!)]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cromática compartida del sheet (cabecera · cuerpo · pie).
class _VeSheetChrome extends StatelessWidget {
  const _VeSheetChrome({
    required this.title,
    required this.body,
    required this.footer,
    required this.wide,
    required this.dismissible,
    this.trailing,
    this.bottomSheet = false,
    this.ceiling,
  });

  final String title;
  final Widget body;
  final Widget? footer;

  /// Acción compacta junto al título (antes del ✕): p. ej. «Leídas ·
  /// Limpiar» del centro de avisos.
  final Widget? trailing;

  /// Techo ya resuelto por quien abre (MediaQuery del contexto REAL — el
  /// modal bottom sheet con useSafeArea expone su MediaQuery sin padding).
  final double? ceiling;

  final bool wide;
  final bool dismissible;
  final bool bottomSheet;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final double maxW = wide ? 576 : 448;
    // Techo del prototipo (Sheet · max-h-[88dvh]): altura ÚTIL (bajo la
    // barra de estado) por 0.88 — móvil y escritorio.
    final mq = MediaQuery.of(context);
    final double ceiling =
        this.ceiling ?? (mq.size.height - mq.padding.top) * 0.88;

    Widget chrome = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: ceiling),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: scheme.card,
          // v25 «HOJA»: hojas radio 20, sin borde — solo el scrim separa.
          borderRadius: bottomSheet
              ? const BorderRadius.vertical(top: Radius.circular(20))
              : BorderRadius.circular(20),
        ),
        child: Material(
          // Ancestro Material transparente: los cuerpos de la app mezclan
          // controles con widgets Material propios (MoneyField, TextField
          // de nombre, PopupMenu de divisas…) que lo exigen.
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 48,
                padding: const EdgeInsets.only(left: 16, right: 8),
                decoration: BoxDecoration(
                  border: Border(bottom: veHairline(context)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.foreground,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                    if (dismissible)
                      // v23.3 (pez 2-a P1-1): caja de golpe ≥44 — visual
                      // 32 (mismo icono 15), pista 44×44 centrada.
                      const _VeSheetCloseBtn(),
                  ],
                ),
              ),
              // El cuerpo ocupa lo que sobre bajo el techo y scrollea —
              // JAMÁS empuja la cabecera sobre la barra de estado.
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: body,
                ),
              ),
              if (footer != null)
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  decoration: BoxDecoration(
                    border: Border(top: veHairline(context)),
                  ),
                  child: SafeArea(
                    top: false,
                    minimum: const EdgeInsets.only(bottom: 4),
                    child: Row(children: [Expanded(child: footer!)]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (!bottomSheet) {
      chrome = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: chrome,
      );
    }
    return chrome;
  }
}

// ─────────────────────────────────────────────────────────── StickyBar ─────

/// Barra pegada al fondo del viewport (StickyBar del prototipo): fondo
/// casi opaco + borde superior. Colocar como último hijo de un Stack
/// sobre el contenido scrollable.
///
/// v25 «HOJA»: papel SÓLIDO (puede tapar contenido al scrollear) + hairline
/// superior al 65 % — la única separación contra la hoja.
///
/// v59 (orden del dueño · espacio en blanco): con el TECLADO ABIERTO la
/// barra se OCULTA — resizeToAvoidBottomInset reencuadraba todo el cuerpo,
/// la barra subía pegada al teclado y entre la lista y los botones quedaba
/// una franja de papel muerto que «se desplazaba» al teclear. Sin teclado,
/// la barra vuelve a su sitio.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({
    super.key,
    required this.children,
    this.persistWithKeyboard = false,
  });

  final List<Widget> children;

  /// v62 (G1): Unirme/Crear llevan el ÚNICO botón de salida en esta barra —
  /// ocultarla con el IME abierto desmontaba el CTA de debajo del foco y
  /// obligaba a cerrar el teclado para pulsar. Lista/Historial/Productos
  /// conservan el comportamiento del orden v59 (default false).
  final bool persistWithKeyboard;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;

    // Teclado abierto (IME en pantalla): nada de barra — el cuerpo entero
    // respira y no queda espacio en blanco junto a los botones. v62 (G1):
    // salvo las pantallas que dependen de esta barra para salir.
    if (!persistWithKeyboard && MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: scheme.background,
        border: Border(top: veHairline(context)),
      ),
      child: SafeArea(
        top: false,
        // v32 (orden del dueño): SIN franja vacía bajo los botones — la
        // barra abraza a la barra de tabs (el respiro inferior lo da la
        // propia barra de tabs con su SafeArea). Antes: mínimo 8 + padding
        // 12 = ~20 px de papel muerto entre los botones y las tabs.
        minimum: EdgeInsets.zero,
        child: Padding(
          // v69 (orden del dueño · «un espacio leve de separación»): tras
          // el pegado absoluto del v64 el dueño pidió UN RESPIRO — 6 px
          // leves bajo los botones, lejos de la banda muerta original
          // (~20-34 px de papel). Con el teclado abierto la barra se
          // esconde (arriba) y el respiro lo sostiene el propio cuerpo
          // scrolleable de la pantalla (padding inferior ≥ 24 del
          // ListView): el contenido NUNCA queda pegado al IME al
          // desplazarse escribiendo.
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Row(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: children[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────── Empty ─────

/// Estado vacío v25 «HOJA»: SIN borde punteado y SIN medallón — icono
/// desnudo en muted, título, subtítulo y acción opcional centrada. La
/// ausencia se anuncia con aire y tinta, no con una caja.
class VeEmpty extends StatelessWidget {
  const VeEmpty({
    super.key,
    required this.title,
    this.sub,
    this.action,
    this.icon,
  });

  final String title;
  final String? sub;
  final Widget? action;

  /// Icono (Lucide en toda la app: receiptText, images, shoppingCart…).
  /// Sin icono el título queda solo, como siempre.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 18),
      child: Column(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 22, color: scheme.mutedForeground),
            const SizedBox(height: 14),
          ],
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: scheme.foreground,
            ),
            textAlign: TextAlign.center,
          ),
          if (sub != null) ...[
            const SizedBox(height: 5),
            Text(
              sub!,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                height: 1.5,
                color: scheme.mutedForeground,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────── Ambiente ─────

/// Fondo ambiental del prototipo (app-ambient + app-dots): dos radiales
/// tenues (pos arriba-derecha 7 %, warn a la izquierda 6 %) y una rejilla de
/// puntos `--line` de 22 px que se desvanece al 72 % de la altura.
///
/// Pintado UNA sola vez (RepaintBoundary + shouldRepaint false) — costo
/// trivial incluso en pantallas grandes.
/// Fondo ambiental v25 «HOJA»: FUERA. La pantalla es papel plano — el
/// scaffold ya pinta el fondo; esta pieza queda como no-op transparente
/// para no romper a quien la monta (main_shell).
class VeAmbient extends StatelessWidget {
  const VeAmbient({super.key, this.dots = true});

  final bool dots;

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

// ───────────────────────────────────────────────── Flash de número ────────

/// Flash del prototipo (anim-flash): cuando [value] cambia, el fondo del
/// hijo destella en pos/18 % y se disuelve en 900 ms. Para cifras de tasas.
class VeFlash extends StatefulWidget {
  const VeFlash({super.key, required this.value, required this.child});

  /// Valor vigilado: cada cambio dispara el flash.
  final Object value;
  final Widget child;

  @override
  State<VeFlash> createState() => _VeFlashState();
}

class _VeFlashState extends State<VeFlash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(covariant VeFlash old) {
    super.didUpdateWidget(old);
    // v62 (G10): con reduced motion el destello no corre (hijo directo).
    if (old.value != widget.value && !MediaQuery.disableAnimationsOf(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // v62 (G10): reduced motion del sistema — sin destello, el hijo directo.
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final shad = context.ve;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;
    final bool dark = shad.brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          color: _c.isAnimating
              ? ink.pos.withValues(alpha: (dark ? 0.14 : 0.18) * (1 - _c.value))
              : null,
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}

// ─────────────────────────────────────────────────── Cifra tabular ─────────

/// Texto numérico tabular del prototipo (clase .num): Inter con tnum —
/// para montos y contadores que no deben bailar de ancho.
class VeNum extends StatelessWidget {
  const VeNum(this.data, {super.key, this.style, this.semanticsLabel});

  final String data;
  final TextStyle? style;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      label: semanticsLabel ?? data,
      child: Text(
        data,
        style:
            (style ??
                    TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      color: scheme.foreground,
                    ))
                .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
  }
}

/// ✕ de la hoja (v23.3 P1-1: visual 32 · v47 B-10: el GOLPE es la caja 44
/// completa — el Center respira DENTRO del InkWell, la «pista 44×44» del
/// comentario viejo estaba fuera del tappable): ghost Material puro —
/// tinta muted que sube a fg y fondo accent al hover.
class _VeSheetCloseBtn extends StatefulWidget {
  const _VeSheetCloseBtn();

  @override
  State<_VeSheetCloseBtn> createState() => _VeSheetCloseBtnState();
}

class _VeSheetCloseBtnState extends State<_VeSheetCloseBtn> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return SizedBox(
      width: 44,
      height: 44,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Material(
          color: _hover ? scheme.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          clipBehavior: Clip.antiAlias,
          // v44 (Goldfish B-4): sin etiqueta TalkBack lo anunciaba
          // «sin nombre» — mismo contrato que VeIconBtn.
          child: Semantics(
            button: true,
            label: 'Cerrar',
            child: Tooltip(
              message: 'Cerrar',
              child: InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                // v47 (B-10): el tappable PINTA 44×44 (patrón B-5 v46 en la
                // celda del calendario) — el hit real ya no es 32×32.
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Icon(
                      LucideIcons.x,
                      size: 15,
                      color: _hover
                          ? scheme.foreground
                          : scheme.mutedForeground,
                    ),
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

// ────────────────────────────────────────────────────────────────────────────
// ── Kit «Ve» · gráficos (fl_chart) (ex lib/widgets/ve/ · Fase 1b: kit fusionado) ────────────────────────
// ────────────────────────────────────────────────────────────────────────────

/// Tono de serie.
enum VeChartTone { pos, neg, warn, info, fg, muted }

/// Resuelve el color de un tono con el tema activo.
Color _toneColor(BuildContext context, VeChartTone tone) {
  final scheme = context.ve.colorScheme;
  final VeInk ink = Theme.of(context).extension<VeInk>()!;
  return switch (tone) {
    VeChartTone.pos => ink.pos,
    VeChartTone.neg => ink.neg,
    VeChartTone.warn => ink.warn,
    VeChartTone.info => ink.manual,
    VeChartTone.fg => scheme.foreground,
    VeChartTone.muted => scheme.mutedForeground,
  };
}

// ─────────────────────────────────────────────────────────── Sparkline ─────

/// Sparkline del prototipo (ui.tsx): polyline 1.6 px sin relleno; sin datos,
/// línea punteada tenue (estado 30 % de opacidad).
class VeSparkline extends StatelessWidget {
  const VeSparkline({
    super.key,
    required this.data,
    this.tone = VeChartTone.pos,
    this.height = 32,
    this.semantic,
  });

  final List<double> data;
  final VeChartTone tone;
  final double height;

  /// Rótulo para TalkBack (v46 · COD-A4): sus hermanos VeBars y
  /// VeTimelineChart lo declaran; el sparkline seguía mudo en la ficha
  /// de producto (el envoltorio v45 B-2 solo cubrió la línea de tasas).
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final Color color = _toneColor(context, tone);

    return Semantics(
      label: semantic ?? 'Gráfico de tendencia',
      child: _body(color),
    );
  }

  Widget _body(Color color) {
    if (data.length < 2) {
      // Estado vacío honesto: línea punteada al 40 % de la altura.
      return SizedBox(
        height: height,
        width: double.infinity,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: 1,
            minX: 0,
            maxX: 1,
            gridData: const FlGridData(show: false),
            titlesData: const FlTitlesData(show: false),
            borderData: FlBorderData(show: false),
            lineTouchData: const LineTouchData(enabled: false),
            lineBarsData: [
              LineChartBarData(
                spots: const [FlSpot(0, 0.6), FlSpot(1, 0.6)],
                barWidth: 1.2,
                color: color.withValues(alpha: 0.3),
                dashArray: const [4, 4],
                dotData: const FlDotData(show: false),
              ),
            ],
          ),
        ),
      );
    }

    final min = data.reduce(math.min);
    final max = data.reduce(math.max);
    final rng = (max - min) == 0 ? 1.0 : (max - min);
    // 15 % de aire vertical para que la línea no pegue en los bordes.
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LineChart(
        LineChartData(
          minY: min - rng * 0.15,
          maxY: max + rng * 0.15,
          minX: 0,
          maxX: (data.length - 1).toDouble(),
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < data.length; i++)
                  FlSpot(i.toDouble(), data[i]),
              ],
              isCurved: false,
              barWidth: 1.6,
              color: color,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────── Barras ───────

/// Barras del prototipo: redondeadas arriba (4), tope 26 de ancho, etiqueta
/// de la categoría abajo y tooltip al tocar la barra.
class VeBars extends StatelessWidget {
  const VeBars({
    super.key,
    required this.labels,
    required this.data,
    this.tone = VeChartTone.fg,
    this.height = 120,
    this.formatValue,
    this.semantic,
  });

  final List<String> labels;
  final List<double> data;
  final VeChartTone tone;
  final double height;

  /// Formato del valor (tooltip y semántica).
  final String Function(double v)? formatValue;

  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final Color color = _toneColor(context, tone);
    final max = math.max(1.0, data.isEmpty ? 1 : data.reduce(math.max));
    // v63 (G-B6): «quitar animaciones» — sin odómetro, el gráfico nace en
    // su valor final (mismo criterio de G10 en AnimatedNumber).
    final bool quiet = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: semantic ?? 'Gráfico de barras',
      child: SizedBox(
        height: height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: quiet ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 450),
          curve: kEaseVe,
          builder: (context, t, _) => BarChart(
            BarChartData(
              maxY: max.toDouble(),
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 20,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= labels.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              color: scheme.mutedForeground,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => scheme.background,
                  tooltipBorder: BorderSide(color: scheme.border),
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final i = group.x;
                    if (i < 0 || i >= labels.length) return null;
                    return BarTooltipItem(
                      '${labels[i]}  '
                      '${formatValue?.call(data[i]) ?? data[i]}',
                      TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: scheme.foreground,
                      ),
                    );
                  },
                ),
              ),
              barGroups: [
                for (var i = 0; i < data.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: data[i] <= 0 ? 2.0 : math.max(3.0, data[i] * t),
                        // v24.1: con pocas barras (la serie de 7 días arranca
                        // con 2-3 días) el ancho fijo 26 hacía vigas negras;
                        // el ancho acompaña a la cantidad de datos.
                        width: data.length <= 3 ? 18 : 26,
                        color: color.withValues(alpha: 0.8),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Donut ───────

/// Donut del prototipo (charts.tsx): anillo 68 %, ciclo
/// warn→pos→neg→fg→info→muted con separaciones de superficie y leyenda a la
/// derecha con cuadritos 9×9 y porcentaje tabular.
class VeDonut extends StatelessWidget {
  const VeDonut({
    super.key,
    required this.labels,
    required this.data,
    this.size = 132,
    this.formatValue,
    this.semantic,
  });

  final List<String> labels;
  final List<double> data;
  final double size;

  /// Formato del valor de leyenda (por defecto: porcentaje).
  final String Function(double v)? formatValue;

  final String? semantic;

  static const List<VeChartTone> _cycle = [
    VeChartTone.warn,
    VeChartTone.pos,
    VeChartTone.neg,
    VeChartTone.fg,
    VeChartTone.info,
    VeChartTone.muted,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final total = data.fold<double>(0, (a, b) => a + b);
    // v63 (G-B6): «quitar animaciones» — sin tween, nace completa.
    final bool quiet = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: semantic ?? 'Gráfico de categorías',
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: quiet ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 500),
            curve: kEaseVe,
            builder: (context, t, _) => SizedBox(
              width: size,
              height: size,
              child: PieChart(
                PieChartData(
                  sectionsSpace: data.length > 1 ? 2 : 0,
                  centerSpaceRadius: size * 0.34,
                  startDegreeOffset: -90,
                  sections: [
                    for (var i = 0; i < data.length; i++)
                      PieChartSectionData(
                        value: math.max(0.0, data[i] * t),
                        color: _toneColor(context, _cycle[i % _cycle.length]),
                        radius: size * 0.16,
                        showTitle: false,
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < labels.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: _toneColor(
                              context,
                              _cycle[i % _cycle.length],
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                color: scheme.mutedForeground,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          formatValue?.call(data[i]) ??
                              '${total > 0 ? (data[i] / total * 100).toStringAsFixed(0) : 0} %',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            fontWeight: FontWeight.w500,
                            color: scheme.foreground,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────── Timeline multi-serie ────────

/// Punto temporal de una serie [VeTimelineSeries].
class VeTimelinePoint {
  const VeTimelinePoint(this.t, this.v);

  final DateTime t;
  final double v;
}

/// Una serie temporal del [VeTimelineChart].
///
/// El grosor, el punteado y el formato del tooltip son propios. El eje Y es
/// COMPARTIDO entre series (todas las series de la app viven en la misma
/// unidad — Bs o USD — y el eje único dice la verdad de las proporciones;
/// la normalización por serie de la era syncfusion era un truco del pintor).
class VeTimelineSeries {
  const VeTimelineSeries({
    required this.name,
    required this.points,
    required this.color,
    this.area = false,
    this.dashed = false,
    this.dashPattern = const <double>[5, 3],
    this.width = 2,
    this.format,
  });

  final String name;
  final List<VeTimelinePoint> points;
  final Color color;

  /// Relleno degradado 28 % → 0 bajo la línea (serie protagonista).
  final bool area;

  /// Línea PUNTEADA (proyección / serie secundaria — jamás sólida si es
  /// derivada: el dueño exige distinguirlas a la vista).
  final bool dashed;
  final List<double> dashPattern;
  final double width;

  /// Formato del valor en el tooltip (null → sin fila en el tooltip).
  final String Function(double)? format;
}

/// Gráfico de líneas/área temporal MULTI-SERIE sobre fl_chart (v24 — la
/// librería de CalculaYa; antes syncfusion hasta v20.4, luego CustomPainter).
///
/// · Rejilla punteada al 25/50/75 % (línea `--border`).
/// · Eje X con etiquetas [xLabel] en 0/⅓/⅔/1 y eje Y opcional [yLabel].
/// · Al tocar/arrastrar: indicador de fl_chart + chip de valores encima
///   (o [tooltipBuilder] para un chip a medida — el TipBox del extinto
///   Análisis fue su primer usuario).
/// · [onScrub] avisa la fecha bajo el dedo (null al soltar) — la pantalla
///   de brecha sincroniza su panel de día con esto.
/// · [legend] pinta la leyenda abajo (punto de color + nombre).
class VeTimelineChart extends StatefulWidget {
  const VeTimelineChart({
    super.key,
    required this.series,
    this.height = 200,
    this.margin = const EdgeInsets.fromLTRB(6, 10, 6, 0),
    this.legend = false,
    required this.xLabel,
    this.yLabel,
    this.onScrub,
    this.tooltipBuilder,
    this.semantic,
  });

  final List<VeTimelineSeries> series;
  final double height;
  final EdgeInsetsGeometry margin;
  final bool legend;

  /// Etiqueta del eje X (y del chip), p. ej. `DateFormat('dd/MM').format`.
  final String Function(DateTime t) xLabel;

  /// Etiqueta del eje Y (null = sin eje).
  final String Function(double v)? yLabel;

  /// Fecha bajo el dedo (null = soltado / fuera).
  final void Function(DateTime? t)? onScrub;

  /// Chip a medida; por defecto superficie + borde fuerte (estilo prototipo).
  final Widget Function(DateTime t, List<(String, String)> rows)?
  tooltipBuilder;

  final String? semantic;

  @override
  State<VeTimelineChart> createState() => _VeTimelineChartState();
}

class _VeTimelineChartState extends State<VeTimelineChart> {
  /// Fracción 0..1 del toque sobre el ancho del plot (null = soltado).
  double? _x;

  bool get _hasData => widget.series.any((s) => s.points.length >= 2);

  (double, double)? _timeBounds() {
    double? lo, hi;
    for (final s in widget.series) {
      for (final p in s.points) {
        final ms = p.t.millisecondsSinceEpoch.toDouble();
        if (lo == null || ms < lo) lo = ms;
        if (hi == null || ms > hi) hi = ms;
      }
    }
    if (lo == null || hi == null || lo == hi) return null;
    return (lo, hi);
  }

  (double, double)? _valueBounds() {
    double? lo, hi;
    for (final s in widget.series) {
      for (final p in s.points) {
        if (lo == null || p.v < lo) lo = p.v;
        if (hi == null || p.v > hi) hi = p.v;
      }
    }
    if (lo == null || hi == null) return null;
    return (lo, hi);
  }

  void _scrubTo(double x) {
    final b = _timeBounds();
    if (b == null) return;
    setState(() => _x = x.clamp(0.0, 1.0).toDouble());
    widget.onScrub?.call(
      DateTime.fromMillisecondsSinceEpoch((b.$1 + (b.$2 - b.$1) * _x!).round()),
    );
  }

  void _release() {
    if (_x == null) return;
    setState(() => _x = null);
    widget.onScrub?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    final shad = context.ve;
    final scheme = shad.colorScheme;
    final bool dark = shad.brightness == Brightness.dark;
    final crossInk = dark ? VeColors.faintDark : VeColors.faintLight;

    if (!_hasData) return SizedBox(height: widget.height);
    final tb = _timeBounds();
    final vb = _valueBounds();
    if (tb == null || vb == null) return SizedBox(height: widget.height);

    final minX = tb.$1;
    final maxX = tb.$2;
    final rngY = (vb.$2 - vb.$1) == 0 ? 1.0 : (vb.$2 - vb.$1);
    final minY = vb.$1 - rngY * 0.06;
    final maxY = vb.$2 + rngY * 0.06;

    final chip = _x == null ? null : _buildTooltip(context);

    return Semantics(
      label: widget.semantic ?? 'Gráfico de evolución',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: widget.margin,
              child: SizedBox(
                height: widget.height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: LineChart(
                        LineChartData(
                          minX: minX,
                          maxX: maxX,
                          minY: minY,
                          maxY: maxY,
                          // v24.1: la rejilla de títulos se ancla en minX —
                          // así los 4 rótulos del eje X caen EXACTOS en las
                          // anclas (sin múltiplos de época de por medio).
                          baselineX: minX,
                          clipData: const FlClipData.all(),
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval: (maxY - minY) / 4,
                            checkToShowHorizontalLine: (v) =>
                                (v - minY).abs() > 0.001 &&
                                (maxY - v).abs() > 0.001,
                            getDrawingHorizontalLine: (v) => FlLine(
                              color: scheme.border,
                              strokeWidth: 1,
                              dashArray: const [3, 3],
                            ),
                          ),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            leftTitles: widget.yLabel == null
                                ? const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  )
                                : AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 36,
                                      interval: (maxY - minY) / 2,
                                      getTitlesWidget: (value, meta) => Text(
                                        widget.yLabel!(value),
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: scheme.mutedForeground,
                                        ),
                                      ),
                                    ),
                                  ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 18,
                                interval: (maxX - minX) / 3,
                                // v24.1: CUATRO ANCLAS EXACTAS — los múltiplos
                                // del intervalo no calzan con los extremos del
                                // rango y fabricaban solapes al borde derecho
                                // («19/11 24/11» pegados). Fuera de ancla →
                                // nada; en borde → fitInside lo mete dentro.
                                getTitlesWidget: (value, meta) {
                                  final paso = (maxX - minX) / 3;
                                  final esAncla = <double>[
                                    minX,
                                    minX + paso,
                                    minX + 2 * paso,
                                    maxX,
                                  ].any((a) => (a - value).abs() < paso / 8);
                                  if (!esAncla) return const SizedBox.shrink();
                                  return SideTitleWidget(
                                    meta: meta,
                                    fitInside:
                                        SideTitleFitInsideData.fromTitleMeta(
                                          meta,
                                        ),
                                    child: Text(
                                      widget.xLabel(
                                        DateTime.fromMillisecondsSinceEpoch(
                                          value.round(),
                                        ),
                                      ),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 11,
                                        color: scheme.mutedForeground,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          lineBarsData: [
                            for (final s in widget.series)
                              if (s.points.isNotEmpty)
                                LineChartBarData(
                                  spots: [
                                    for (final p in s.points)
                                      FlSpot(
                                        p.t.millisecondsSinceEpoch.toDouble(),
                                        p.v,
                                      ),
                                  ],
                                  isCurved: false,
                                  barWidth: s.width,
                                  color: s.color,
                                  dashArray: s.dashed
                                      ? [
                                          for (final d in s.dashPattern)
                                            d.toInt(),
                                        ]
                                      : null,
                                  dotData: const FlDotData(show: false),
                                  belowBarData: s.area
                                      ? BarAreaData(
                                          show: true,
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              s.color.withValues(alpha: 0.28),
                                              s.color.withValues(alpha: 0),
                                            ],
                                          ),
                                        )
                                      : BarAreaData(show: false),
                                ),
                          ],
                          lineTouchData: LineTouchData(
                            touchSpotThreshold: 24,
                            // El chip es NUESTRO (TipBox/_ChartChip): el
                            // tooltip interno apagado, el indicador de
                            // fl_chart hace de crosshair.
                            touchTooltipData: const LineTouchTooltipData(
                              getTooltipItems: defaultLineTooltipNoItems,
                            ),
                            getTouchedSpotIndicator: (bar, spots) => spots.map((
                              spot,
                            ) {
                              return TouchedSpotIndicatorData(
                                FlLine(
                                  color: crossInk,
                                  strokeWidth: 1,
                                  dashArray: const [3, 3],
                                ),
                                FlDotData(
                                  show: true,
                                  getDotPainter: (spot, percent, bar, index) =>
                                      FlDotCirclePainter(
                                        radius: 3,
                                        color: scheme.background,
                                        strokeWidth: 2,
                                        strokeColor:
                                            bar.color ?? scheme.foreground,
                                      ),
                                ),
                              );
                            }).toList(),
                            touchCallback: (event, response) {
                              final spots = response?.lineBarSpots;
                              final end =
                                  event is FlPointerExitEvent ||
                                  event is FlPanEndEvent ||
                                  event is FlPanCancelEvent;
                              if (spots == null || spots.isEmpty) {
                                if (end) _release();
                                return;
                              }
                              final spot = spots.first;
                              final frac = (spot.x - minX) / (maxX - minX);
                              if (end) {
                                _scrubTo(frac);
                                _release();
                              } else {
                                _scrubTo(frac);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    ?chip,
                  ],
                ),
              ),
            ),
            if (widget.legend) _Legend(series: widget.series),
          ],
        ),
      ),
    );
  }

  Widget _buildTooltip(BuildContext context) {
    final bounds = _timeBounds();
    if (bounds == null || _x == null) return const SizedBox.shrink();
    final t = DateTime.fromMillisecondsSinceEpoch(
      (bounds.$1 + (bounds.$2 - bounds.$1) * _x!).round(),
    );
    final rows = <(String, String)>[];
    for (final s in widget.series) {
      final fmt = s.format;
      if (fmt == null || s.points.isEmpty) continue;
      final p = _nearest(s.points, t);
      rows.add((s.name, fmt(p.v)));
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    final defaultChip = _ChartChip(
      text: rows.length == 1
          ? '${widget.xLabel(t)}  ${rows.first.$2}'
          : [
              widget.xLabel(t),
              ...rows.map((r) => '${r.$1}  ${r.$2}'),
            ].join('\n'),
    );
    final built = widget.tooltipBuilder?.call(t, rows) ?? defaultChip;
    return Align(
      alignment: Alignment(-1 + 2 * _x!.clamp(0.1, 0.9).toDouble(), -1),
      child: Padding(padding: const EdgeInsets.only(top: 2), child: built),
    );
  }
}

/// Punto de una serie más cercano a [t] (por milisegundos).
VeTimelinePoint _nearest(List<VeTimelinePoint> pts, DateTime t) {
  final ms = t.millisecondsSinceEpoch;
  var best = pts.first;
  var bestD = (best.t.millisecondsSinceEpoch - ms).abs();
  for (final p in pts) {
    final d = (p.t.millisecondsSinceEpoch - ms).abs();
    if (d < bestD) {
      best = p;
      bestD = d;
    }
  }
  return best;
}

/// Leyenda del prototipo: punto de color 8 px + nombre en 10 muted.
class _Legend extends StatelessWidget {
  const _Legend({required this.series});

  final List<VeTimelineSeries> series;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 14,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        children: [
          for (final s in series)
            if (s.points.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: s.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    s.name,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      color: scheme.mutedForeground,
                    ),
                  ),
                ],
              ),
        ],
      ),
    );
  }
}

/// Chip de valor del gráfico v25 «HOJA»: píldora de TINTA invertida (como
/// el snackbar) con texto del papel — sin borde, sin sombra.
class _ChartChip extends StatelessWidget {
  const _ChartChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.foreground,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: scheme.background,
        ),
      ),
    );
  }
}

/// Sin tooltip interno: el chip lo pinta la app (TipBox/_ChartChip).
List<LineTooltipItem?> defaultLineTooltipNoItems(
  List<LineBarSpot> touchedSpots,
) => List<LineTooltipItem?>.filled(touchedSpots.length, null);
