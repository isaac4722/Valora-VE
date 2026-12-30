/// ─── Hoja «Cálculo Cashea» (v27.3 · v39 rebranding) ───────────────────────
/// Simulador de compra con inicial + cuotas quincenales sin intereses. Es un
/// cálculo de la Lista, no un método de pago: no se procesa ni se cobra nada.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:decimal/decimal.dart';

import '../../core/cachea.dart';
import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../widgets/ui.dart';

Future<void> showCacheaSheet(
  BuildContext context, {
  required WidgetRef ref,
  required double totalInCalc,
  required Currency calcCur,
  required double totalUsd,
  required RateContext ctx,
}) {
  return showVeSheet<void>(
    context: context,
    title: 'Cálculo Cashea',
    builder: (_) => _CacheaSheet(
      totalInCalc: totalInCalc,
      calcCur: calcCur,
      totalUsd: totalUsd,
      ctx: ctx,
    ),
  );
}

class _CacheaSheet extends ConsumerStatefulWidget {
  const _CacheaSheet({
    required this.totalInCalc,
    required this.calcCur,
    required this.totalUsd,
    required this.ctx,
  });

  final double totalInCalc;
  final Currency calcCur;
  final double totalUsd;
  final RateContext ctx;

  @override
  ConsumerState<_CacheaSheet> createState() => _CacheaSheetState();
}

class _CacheaSheetState extends ConsumerState<_CacheaSheet> {
  int _initialPct = 40;
  int _quotas = 3;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // v54 (GF-A2): con la tasa de la divisa de cálculo muerta el total en
    // esa moneda es 0 — la simulación RESPIRA en USD (el resto de la hoja
    // ya pinta el camino hasCalc:false). El aviso de carrito vacío solo
    // cabe cuando no hay nada que simular de verdad.
    final double quoteBasis = widget.totalInCalc > 0
        ? widget.totalInCalc
        : widget.totalUsd;
    final quote = cacheaQuote(
      total: quoteBasis,
      initialPct: _initialPct,
      quotas: _quotas,
    );
    if (quote == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Text(
          'Agrega productos a la lista para simular una compra.',
          style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
        ),
      );
    }

    final double uCalc = widget.ctx.unitsPerUSD(widget.calcCur) ?? 0;
    final double uVes = widget.ctx.unitsPerUSD(Currency.ves) ?? 0;
    // C3 (Fase 4): la inicial y la cuota de Cashea en Decimal — el
    // reparto del total entre cuotas partía residuos binarios por pago
    // (misma exactitud del vuelto y de cartTotals v65); la conversión a la
    // moneda de cálculo solo al salir.
    final totalD = Decimal.parse(widget.totalUsd.toString());
    final initialD =
        (totalD * Decimal.fromInt(_initialPct) / Decimal.fromInt(100))
            .toDecimal();
    final quotaD = ((totalD - initialD) / Decimal.fromInt(_quotas))
        .toDecimal(scaleOnInfinitePrecision: 6);
    final double initialUsd = initialD.toDouble();
    final double quotaUsd = quotaD.toDouble();
    final double totalBs = widget.totalUsd * uVes;
    final bool hasCalc = uCalc > 0;
    final bool hasBs = uVes > 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Simula una compra con inicial y cuotas quincenales sin '
            'intereses. Solo cálculo: no se procesa ningún pago.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'TOTAL DE LA COMPRA',
            style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          // v53 (rebranding v52 que no llegó aquí): la denominación VIAJA
          // con la cifra — un «219,06» desnudo a 30 px no dice en qué
          // moneda está el total de la simulación.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  hasCalc
                      ? fmtMoney(widget.totalInCalc, widget.calcCur)
                      : fmtUSD(widget.totalUsd),
                  style: VeText.displayNum(
                    30,
                    color: scheme.onSurface,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  hasCalc ? widget.calcCur.symbol : 'USD',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (widget.calcCur != Currency.usd && widget.totalUsd > 0)
            Text(
              '≈ ${fmtUSD(widget.totalUsd)}'
              '${widget.calcCur != Currency.ves && hasBs ? ' · ${fmtMoney(totalBs, Currency.ves)}' : ''}',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 12),
          Text(
            'PAGO INICIAL',
            style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final l in kCacheaLevels)
                VeChip(
                  active: _initialPct == l.initialPct && _quotas == l.maxQuotas,
                  onTap: () => setState(() {
                    _initialPct = l.initialPct;
                    _quotas = l.maxQuotas;
                  }),
                  child: Text('${l.name}: ${l.initialPct}%·${l.maxQuotas}c'),
                ),
              for (final p in [20, 25, 30, 40, 50, 60])
                VeChip(
                  active: _initialPct == p,
                  onTap: () => setState(() => _initialPct = p),
                  child: Text('$p%'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Inicial: $_initialPct % · Cuotas: $_quotas (quincenales, sin interés)',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final q in kCacheaQuotas)
                VeChip(
                  active: _quotas == q,
                  onTap: () => setState(() => _quotas = q),
                  child: Text('$q cuotas'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border.all(color: scheme.outlineVariant),
              // v40 (VIS-18): radio 16 — la familia de tarjetas v34; el 14
              // era un huérfano fuera de la escala (8·10·12·16·20).
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // v40 (rescate v38 C-4): el plan COMPLETO en tiles —
                // «Inicial + Cuota i» con la cifra de cada pago (0 % de
                // interés → todas iguales), grid del kit en tokens del
                // app. La hoja scrollea: 12 cuotas caben.
                // C6/A20 (Fase 4): las filas salen del CALENDARIO de
                // CacheaQuote.schedule — UNA fuente de verdad del plan
                // (label + amount). El quote ya vive en la divisa base de
                // la hoja (totalInCalc si la tasa está viva; USD si no):
                // el amount se pinta tal cual en esa divisa.
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final pago in quote.schedule)
                      _CacheaTile(
                        caption: pago.label,
                        value: quoteBasis == widget.totalUsd
                            ? fmtUSD(pago.amount)
                            : fmtMoney(pago.amount, widget.calcCur),
                      ),
                  ],
                ),
                if (hasBs && widget.calcCur != Currency.ves) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Inicial ≈ ${fmtMoney(initialUsd * uVes, Currency.ves)} · '
                    'cuota ≈ ${fmtMoney(quotaUsd * uVes, Currency.ves)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  'Total a pagar: ${hasCalc ? fmtMoney(widget.totalInCalc, widget.calcCur) : fmtUSD(widget.totalUsd)}'
                  ' · ${quote.payments} pagos · 0 % interés',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(LucideIcons.info, size: 13, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Cashea es una marca de terceros. Simulación informativa; '
                  'no garantiza aprobación.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tile del plan Cashea (v40 · rescate v38 C-4): caption 11 + cifra 13.5
/// tabular sobre muted HOJA sin borde — el grid del kit, en tokens del app.
class _CacheaTile extends StatelessWidget {
  const _CacheaTile({required this.caption, required this.value});

  final String caption;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 100,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.ve.colorScheme.muted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            caption,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          // v44 (Goldfish B-5): «110.400,00» a 15 partía el número en el
          // tile de 100 — escala hacia abajo sin perder la cifra entera.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Inter',
                // v54 (GF-B9): 13.5 — cifra de tile dentro del canon
                // (11/13.5/17/30); el 15 era un intermedio sin dueño.
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
