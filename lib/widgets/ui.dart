/// ─── ValoraVE · Sistema de diseño «El Instrumento» (§8 + GUI dp4) ───────────
/// Componentes firma: Stamp, ReadWindow, LedgerRow, RuleDouble, SourceSeal,
/// TrendBadge, PageHeader, EmptyState, CategoryIcon, StatCard,
/// StoreAvatar, Flag, AnimatedNumber (odómetro), LiveDot, RateHealthBanner.
/// v41 (VIS-22/VIS-30): ChipTag, SegmentedChips, SectionTitle y SheetHeader
/// retirados — muertos o duplicados del kit Ve (los chips viven en VeChip).
/// (v26: RateTicker retirado con la
/// cinta del Inicio por orden del dueño.)
/// Motion: EASE [0.16,1,0.3,1] · tap 120 / state 200 / layout 300 / entrance
/// 600 ms · TAP .96 · stagger 45 ms cap 350 · reducedMotion del sistema.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart' show GoRouter;

import '../core/currencies.dart';
import '../core/fmt.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 've/ve.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:intl/intl.dart';

/// Curva firma del sistema (EASE [0.16, 1, 0.3, 1]) — definida UNA sola vez
/// en core/theme.dart (§8) y re-exportada aquí para no romper a quien ya la
/// importaba desde ui.dart.
export '../core/theme.dart' show kEaseVe;

/// Kit «Ve» del prototipo web (TASK-34): controles, composición y gráficos
/// sobre shadcn_ui. Re-exportado aquí para que las pantallas sigan
/// importando un solo archivo (contrato §8: ui.dart es el hub del diseño).
export 've/ve.dart';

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

/// Panel v25 «HOJA»: INVISIBLE — sin superficie, sin borde, sin radio
/// (tarjetas 0). Conserva el ancestro Material transparente para que
/// ListTiles/InkWell internos sigan funcionando.
class VePanelCard extends StatelessWidget {
  const VePanelCard({super.key, required this.child, this.margin});

  final Widget child;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Cabecera de módulo: título + hint + acción.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, this.hint, this.action});

  final String title;
  final String? hint;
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
                if (hint != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    hint!,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Estado vacío: tile de icono + título + pista + CTA.
class EmptyState extends StatelessWidget {
  const EmptyState(
    this.title, {
    super.key,
    required this.icon,
    required this.hint,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    // v25 «HOJA»: directo al papel — sin Card, sin medallón.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      child: Column(
        children: [
          Icon(icon, size: 26, color: scheme.primary),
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
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.arrow_forward, size: 15),
              label: Text(actionLabel!),
            ),
          ],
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
/// existe SkeletonPaper; este tile cubre bloques dentro de una pantalla.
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

/// Estado de ERROR (v17.6 · RECHECK R1-4): tile en tinta neg + pista + CTA
/// de recuperación SIEMPRE visible (un error sin salida no es un estado).
class ErrorState extends StatelessWidget {
  const ErrorState(
    this.title, {
    super.key,
    required this.hint,
    this.actionLabel,
    this.onAction,
    this.icon = Icons.error_outline,
  });

  final String title;
  final String hint;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color neg = VeColors.of(context).neg;
    // v25 «HOJA»: directo al papel — sin Card, sin medallón.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      child: Column(
        children: [
          Icon(icon, size: 28, color: neg),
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

/// Tile de icono de categoría de PRODUCTO con tinta semántica.
/// v17.8: la variante de finanzas (finCat) se retiró con el módulo.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon({super.key, this.cat, this.size = 36});

  final ProductCategory? cat;
  final double size;

  @override
  Widget build(BuildContext context) {
    final VeInk sem = VeColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final (IconData icon, Color color) = switch (cat!) {
      ProductCategory.alimentos => (Icons.lunch_dining_outlined, sem.pos),
      ProductCategory.bebidas => (Icons.local_cafe_outlined, sem.pos),
      ProductCategory.limpieza => (Icons.cleaning_services_outlined, sem.warn),
      ProductCategory.higiene => (Icons.soap_outlined, sem.manual),
      ProductCategory.farmacia => (Icons.medication_outlined, sem.neg),
      ProductCategory.tecnologia => (Icons.smartphone_outlined, sem.manual),
      ProductCategory.otros => (
        Icons.inventory_2_outlined,
        scheme.onSurfaceVariant,
      ),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size * 0.5, color: color),
    );
  }
}

enum StatTone { neutral, pos, neg, warn }

/// Tarjeta de indicador (StatCard).
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.sub,
    this.icon,
    this.tone = StatTone.neutral,
  });

  final String label;
  final String value;
  final String? sub;
  final IconData? icon;
  final StatTone tone;

  @override
  Widget build(BuildContext context) {
    final VeInk sem = VeColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color toneColor = switch (tone) {
      StatTone.pos => sem.pos,
      StatTone.neg => sem.neg,
      StatTone.warn => sem.warn,
      StatTone.neutral => scheme.onSurfaceVariant,
    };
    // v25 «HOJA»: stat DIRECTO al papel — sin tarjeta.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: toneColor),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label.toUpperCase(),
                    style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          // Números largos y nombres libres (p. ej. «Tienda top» del
          // Home): FittedBox scaleDown + 1 línea — patrón §8 (fix
          // overflow/misalignment de tarjetas hermanas).
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: VeText.displayNum(30, color: scheme.onSurface),
            ),
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(
              sub!,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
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

/// LiveDot: pulso del estado «en vivo».
class LiveDot extends StatelessWidget {
  const LiveDot({super.key, this.color, this.size = 7});

  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = color ?? VeColors.of(context).pos;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
  }
}

/// LiveBadge: píldora «en vivo» del header.
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key, required this.live, this.label});

  final bool live;
  final String? label;

  @override
  Widget build(BuildContext context) {
    if (!live) return const SizedBox.shrink();
    final VeInk sem = VeColors.of(context);
    // v25 «HOJA»: badge solo-texto + punto — sin fondo ni borde.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LiveDot(color: sem.pos, size: 5),
          const SizedBox(width: 5),
          Text(
            label ?? 'en vivo',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: sem.pos,
            ),
          ),
        ],
      ),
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

/// ─── Encabezado de módulo (v60 · orden del dueño · módulo «Más») ────────────
/// Componente visual DESTACADO que identifica de forma inequívoca la
/// pantalla actual dentro de la jerarquía de navegación: el CAMINO del
/// módulo padre (eyebrow con icono · MÁS ▸ Pantalla) + el título GRANDE de
/// la sección activa. Un indicador sutil no basta: la jerarquía se lee a
/// primer golpe, sin adivinar.
class VeModuleHeader extends StatelessWidget {
  const VeModuleHeader({
    super.key,
    required this.module,
    required this.title,
    this.moduleIcon,
    this.leading,
    this.right,
  });

  /// Nombre del módulo padre («Más»).
  final String module;

  /// Título de la pantalla actual (la sección activa).
  final String title;

  /// Icono del módulo padre (p. ej. layoutGrid para «Más»).
  final IconData? moduleIcon;

  /// Acción al inicio (botón atrás de las pantallas con stack).
  final Widget? leading;

  /// Acciones a la derecha del título.
  final Widget? right;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          if (leading != null) ...<Widget>[leading!, const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // El CAMINO: módulo ▸ pantalla activa.
                Row(
                  children: <Widget>[
                    if (moduleIcon != null) ...<Widget>[
                      Icon(moduleIcon, size: 13, color: scheme.primary),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      module.toUpperCase(),
                      style: VeText.labelCaps(11, color: scheme.primary),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: VeText.labelCaps(
                            11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // El título GRANDE de la sección activa.
                Text(
                  title,
                  style: VeText.displayNum(
                    30,
                    color: scheme.onSurface,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (right != null) ...<Widget>[const SizedBox(width: 8), right!],
        ],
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

/// Skeleton de papel: altura exacta anti-CLS (skeleton-paper).
class SkeletonPaper extends StatelessWidget {
  const SkeletonPaper({super.key, this.height = 84});

  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      margin: const EdgeInsets.only(bottom: 10),
      // v25 «HOJA»: sin borde — solo el bloque tenue del papel.
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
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
// bibliotecas. Botones (Primary/Ghost), MiniRateCard, SectionCard,
// Paginator, Settle y CategoryLegend.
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

/// Tarjeta compacta de tasa (grid 2-col de «Divisas del foco»): bandera +
/// etiqueta arriba, cifra displayNum abajo, tinte por categoría de fuente.
class MiniRateCard extends StatelessWidget {
  const MiniRateCard({
    super.key,
    required this.label,
    required this.value,
    this.ink,
    this.leading,
    this.onTap,
  });

  final String label;
  final String value;
  final Color? ink;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // v25 «HOJA»: sin tarjeta — label + cifra directos al papel.
    // v67 (GF-B8): con onTap es un disparador — TalkBack lo lee como botón
    // con el label (mismo rol que CurrencySelect v47 B-1 y RateBadge).
    return Semantics(
      button: onTap != null,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 5)],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: VeText.displayNum(17, color: ink ?? scheme.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de sección con rótulo técnico y acciones a la derecha: reemplaza
/// la pareja Card + rótulo manual cuando el bloque vive en un borde.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.actions = const [],
  });

  final String? title;
  final EdgeInsets padding;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // v25 «HOJA»: sección transparente — eyebrow + contenido.
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null || actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  if (title != null)
                    Expanded(
                      child: Text(
                        title!,
                        style: VeText.labelCaps(11, color: scheme.primary),
                      ),
                    ),
                  ...actions,
                ],
              ),
            ),
          child,
        ],
      ),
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

/// Cifra que «se asienta»: 4 px de subida + fade 220 ms al montar. Para el
/// momento en que el número clave aparece ya resuelto (sin odómetro largo).
class Settle extends StatefulWidget {
  const Settle({super.key, required this.child});

  final Widget child;

  @override
  State<Settle> createState() => _SettleState();
}

class _SettleState extends State<Settle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // v63 (G-B6): el dibujo respeta «quitar animaciones» — mismo molde de
    // VeEntry en compose.dart (hijo directo, sin tween).
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, 4 * (1 - Curves.easeOutCubic.transform(_c.value))),
        child: Opacity(opacity: _c.value, child: child),
      ),
      child: widget.child,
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
