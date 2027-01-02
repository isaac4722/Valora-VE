/// ─── Hoja «Enviar cálculo» (P1 · unificación de países) ─────────────────────
/// UNA sola puerta en el Conversor para CUALQUIER par de divisas: la
/// conversión sola o con la ficha de una cuenta. La ficha se elige por la
/// MONEDA (from | to — chips simétricos, sin prioridad VES: un par
/// USD→COP ofrece cuentas de ambos lados) y el nombre del riel local
/// (Pago Móvil · Pix · SPEI/CLABE · Nequi/Transferencia · Zelle/Cuenta)
/// vive DENTRO de cada tarjeta de cuenta, nunca en el botón exterior.
/// Dato honesto arriba: ValoraVE no envía ni recibe dinero — comparte
/// TEXTO (Copiar) o TARJETA PNG (Enviar, con el formato elegido por
/// showShareFormatSheet). Sin cuentas en la moneda: estado vacío con
/// «Agregar cuenta en [MONEDA]» → /cuentas.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../services/sharing.dart' show sharePng;
import '../../widgets/bank_badge.dart';
import '../../widgets/share_card.dart';
import '../../widgets/ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';

/// Texto plano de la conversión (P1 · una sola pieza): la MISMA línea
/// que Copiar del Conversor y que la hoja comparten — sin duplicar el
/// literal. `precision` es la del Conversor (fmtMoneyPrecise/fmtRatePrecise).
String conversionShareText({
  required double amount,
  required double result,
  required Currency from,
  required Currency to,
  required double rate,
  required int precision,
  required String sourceLabel,
}) =>
    '${fmtMoneyPrecise(amount, from, precision)} ${from.code} = '
    '${fmtMoneyPrecise(result, to, precision)} ${to.code} · '
    '1 ${from.code} = ${fmtRatePrecise(rate, precision)} ${to.code} '
    '($sourceLabel) · ValoraVE';

/// Mensaje de cobro con la ficha de la cuenta: riel local + monto en la
/// moneda elegida + las líneas del tipo (`dataLines`, única fuente de
/// verdad — la fila, la copia, el mensaje y la tarjeta comparten texto).
/// v43: el mensaje dice el RIEL del cobro, no siempre «Pago Móvil».
/// P1: generaliza a pagoMovilMessage (que solo sabía Bs): VE VES queda
/// IDÉNTICO al mensaje de siempre.
String cobroMessage(double monto, Currency moneda, PayAccount a) {
  final buf = StringBuffer(
    '${a.railLabel} · ${fmtNum(monto, decimals: 2)} ${moneda.symbol}',
  );
  for (final (label, value) in a.dataLines) {
    buf.write('\n$label: $value');
  }
  return buf.toString();
}

/// Abre la hoja de «Enviar cálculo» con la conversión YA resuelta.
Future<void> showEnviarCalculoSheet(
  BuildContext context, {
  required WidgetRef ref,
  required Currency from,
  required Currency to,
  required double inputAmount,
  required double resultAmount,
  required double rate,
  required String rateLine,
  required String sourceLabel,
  required DateTime date,
  required int precision,
}) async {
  await showVeSheet<void>(
    context: context,
    title: 'Enviar cálculo',
    builder: (ctx) => _EnviarCalculoSheet(
      from: from,
      to: to,
      inputAmount: inputAmount,
      resultAmount: resultAmount,
      rate: rate,
      rateLine: rateLine,
      sourceLabel: sourceLabel,
      date: date,
      precision: precision,
    ),
  );
}

class _EnviarCalculoSheet extends ConsumerStatefulWidget {
  const _EnviarCalculoSheet({
    required this.from,
    required this.to,
    required this.inputAmount,
    required this.resultAmount,
    required this.rate,
    required this.rateLine,
    required this.sourceLabel,
    required this.date,
    required this.precision,
  });

  final Currency from;
  final Currency to;
  final double inputAmount;
  final double resultAmount;
  final double rate;
  final String rateLine;
  final String sourceLabel;
  final DateTime date;
  final int precision;

  @override
  ConsumerState<_EnviarCalculoSheet> createState() =>
      _EnviarCalculoSheetState();
}

class _EnviarCalculoSheetState extends ConsumerState<_EnviarCalculoSheet> {
  /// ¿La ficha de cuenta viaja con el cálculo? (P1: selector de
  /// contenido — Solo cálculo | Incluir ficha de cuenta.)
  bool _conFicha = false;

  /// Moneda de la ficha (chips from | to). Default: la del RESULTADO (el
  /// cobro natural del par) — sin prioridad VES: el usuario conmuta al
  /// otro lado con un toque.
  late Currency _moneda = widget.to;

  @override
  Widget build(BuildContext context) {
    final store = ref.read(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    final textoSolo = conversionShareText(
      amount: widget.inputAmount,
      result: widget.resultAmount,
      from: widget.from,
      to: widget.to,
      rate: widget.rate,
      precision: widget.precision,
      sourceLabel: widget.sourceLabel,
    );

    // Ficha: cuentas de la moneda elegida (a.currency == moneda.code).
    final cuentas = store.data.accounts
        .where((a) => a.currency == _moneda.code)
        .toList();
    final seleccion = _conFicha ? _moneda : null;
    final montoFicha = _moneda == widget.to
        ? widget.resultAmount
        : widget.inputAmount;
    final mensaje = _conFicha
        ? (cuentas.isEmpty ? null : cobroMessage(montoFicha, _moneda, cuentas[_sel]))
        : textoSolo;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Descriptor fijo y honesto (P1): la app NO mueve dinero.
          Text(
            'Comparte esta conversión sola o con los datos de una cuenta. '
            'ValoraVE no envía ni recibe dinero.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          // Selector de contenido: Solo cálculo | Incluir ficha de cuenta.
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              VeChip(
                active: !_conFicha,
                onTap: () => setState(() => _conFicha = false),
                child: const Text('Solo cálculo'),
              ),
              VeChip(
                active: _conFicha,
                onTap: () => setState(() => _conFicha = true),
                child: const Text('Incluir ficha de cuenta'),
              ),
            ],
          ),
          if (seleccion != null) ...[
            const SizedBox(height: 10),
            // Chips simétricos de la moneda de la ficha: from | to (sin
            // prioridad VES — el par manda; pares de una sola divisa no
            // duplican el chip).
            if (widget.from != widget.to)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final m in [widget.from, widget.to])
                    VeChip(
                      active: m == _moneda,
                      onTap: () => setState(() {
                        _moneda = m;
                        _sel = 0;
                      }),
                      child: Text('${m.code.toUpperCase()} · ${m.symbol}'),
                    ),
                ],
              ),
            const SizedBox(height: 10),
            if (cuentas.isEmpty)
              _SinCuentas(moneda: _moneda)
            else
              ..._tarjetasCuenta(cuentas, scheme),
          ],
          // Vista previa del contenido EXACTO que sale (texto plano de
          // Copiar; la tarjeta PNG lleva las mismas líneas).
          if (mensaje != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                mensaje,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Botones finales claros (P1): Enviar = tarjeta PNG (formato por
          // showShareFormatSheet) · Copiar = texto plano del contenido
          // seleccionado. Ambos a todo lo ancho, como mandan los pies.
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: 'Enviar cálculo como tarjeta',
                  child: VeBtn(
                    size: VeBtnSize.lg,
                    variant: VeBtnVariant.primary,
                    icon: LucideIcons.send,
                    expands: true,
                    onPressed:
                        (_conFicha && cuentas.isEmpty)
                            ? null
                            : _enviar,
                    child: const Text('Enviar'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  label: 'Copiar el cálculo como texto',
                  child: VeBtn(
                    size: VeBtnSize.lg,
                    variant: VeBtnVariant.secondary,
                    icon: LucideIcons.copy,
                    expands: true,
                    onPressed:
                        (_conFicha && cuentas.isEmpty)
                            ? null
                            : () => copiarAlPortapapeles(
                              context,
                              mensaje ?? textoSolo,
                              'Cálculo copiado',
                            ),
                    child: const Text('Copiar'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int _sel = 0;

  /// Las tarjetas de cuenta (P1): el nombre del RIEL local vive DENTRO de
  /// cada tarjeta — con su insignia, su alias y sus líneas del tipo.
  List<Widget> _tarjetasCuenta(List<PayAccount> cuentas, ColorScheme scheme) {
    final out = <Widget>[];
    for (final (i, a) in cuentas.indexed) {
      final activa = i == _sel.clamp(0, cuentas.length - 1);
      out.add(
        Padding(
          padding: EdgeInsets.only(bottom: i == cuentas.length - 1 ? 0 : 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _sel = i),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: activa
                    ? scheme.surfaceContainerLow
                    : scheme.surface,
                border: Border.all(
                  color: activa ? scheme.primary : scheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (a.kind == PayAccountKind.zelle)
                        ZelleBadge(size: 20)
                      else if (a.bank.trim().isNotEmpty)
                        BankBadge(bank: a.bank, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          a.displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // El RIEL local, dentro de la tarjeta (nunca afuera).
                  Text(
                    a.railLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final (label, value) in a.dataLines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '$label: $value',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return out;
  }

  /// Enviar = tarjeta PNG con el formato elegido: la conversión sola
  /// (ConversionShareCard) o con la ficha (PagoMovilShareCard). Sin
  /// archivo: la imagen viaja por el share nativo (v28/v29).
  Future<void> _enviar() async {
    final store = ref.read(appStoreProvider);
    final cuentas = store.data.accounts
        .where((a) => a.currency == _moneda.code)
        .toList();
    final format = await showShareFormatSheet(context);
    if (format == null || !mounted) return;
    final Uint8List? png = _conFicha
        ? await renderPagoMovilPng(
            context,
            monto: _moneda == widget.to
                ? widget.resultAmount
                : widget.inputAmount,
            moneda: _moneda,
            account: cuentas[_sel.clamp(0, cuentas.length - 1)],
            format: format,
          )
        : await renderConversionPng(
            context,
            from: widget.from,
            to: widget.to,
            inputAmount: widget.inputAmount,
            resultAmount: widget.resultAmount,
            rateLine: widget.rateLine,
            sourceLabel: widget.sourceLabel,
            date: widget.date,
            format: format,
          );
    if (png == null) {
      if (mounted) {
        showToast(context, 'No pude generar la tarjeta', kind: ToastKind.warn);
      }
      return;
    }
    try {
      await sharePng(png, 'valorave-calculo-${format.name}.png');
    } catch (_) {
      // El share nativo falla (escritorio/pruebas): el cálculo no se
      // pierde — el texto queda en el portapapeles como plan B honesto.
      if (mounted) {
        final texto = _conFicha
            ? cobroMessage(
                _moneda == widget.to
                    ? widget.resultAmount
                    : widget.inputAmount,
                _moneda,
                cuentas[_sel.clamp(0, cuentas.length - 1)],
              )
            : conversionShareText(
                amount: widget.inputAmount,
                result: widget.resultAmount,
                from: widget.from,
                to: widget.to,
                rate: widget.rate,
                precision: widget.precision,
                sourceLabel: widget.sourceLabel,
              );
        copiarAlPortapapeles(context, texto, 'No se pudo compartir; copiado');
      }
    }
  }
}

/// Estado vacío de la ficha (P1): sin cuentas en ESA moneda — un solo
/// destino claro: /cuentas (módulo propio de «Más» desde v42).
class _SinCuentas extends StatelessWidget {
  const _SinCuentas({required this.moneda});
  final Currency moneda;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.landmark,
            size: 28,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(
            'Sin cuentas en ${moneda.code.toUpperCase()}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Guarda una cuenta de esa moneda una vez y el cobro sale solo.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          VeBtn(
            variant: VeBtnVariant.primary,
            onPressed: () {
              Navigator.of(context).pop();
              context.go('/cuentas');
            },
            child: Text('Agregar cuenta en ${moneda.code.toUpperCase()}'),
          ),
        ],
      ),
    );
  }
}
