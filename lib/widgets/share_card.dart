/// ─── Tarjetas de compartir con identidad ValoraVE (v17.2 · v31) ──────────
/// Imagen DISEÑADA (no captura de pantalla): «de esta divisa a esta divisa
/// es tanto» (conversor) y «cóbrame por pago móvil» (hoja de cobro), con
/// marca, banderas, fecha y fuente.
///
/// CONVENCIÓN v31 (ver services/sharing.dart): las tarjetas se componen a
/// **360 px LÓGICOS** — el papel de teléfono de la app, con SU sistema
/// tipográfico (11 · 13,5 · 17 · 30) — y se rasterizan a pixelRatio 3 →
/// **1080×1080 físicos**. Antes se maquetaban a 1080 lógicos con fontSize
/// 30: el texto quedaba a 30 px en la imagen final (diminuto e
/// inconsistente con la constancia, que sí usa la escala de teléfono).
/// La cifra protagonista lleva FittedBox(scaleDown): números largos nunca
/// rompen la tarjeta. Se comparten desde memoria (captureWidget), sin
/// descargar archivo alguno.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/currencies.dart';
import '../core/fmt.dart';
import '../core/models.dart';
import '../services/sharing.dart' show renderOffstagePng;
import 'ui.dart' show Flag, showVeSheet;
import 'bank_badge.dart';

// Paleta de marca del artefacto exportado (papel azul profundo): compartida
// por las tarjetas y su chip de fecha — una sola identidad.
const Color _bg = Color(0xFF0E1424);
const Color _accent = Color(0xFF6C8CFF);
const Color _ink = Color(0xFFF4F6FB);
const Color _muted = Color(0xFF93A0BE);
const Color _line = Color(0xFF243050);

/// ─── Formatos de imagen (v44 · v50 share-first) ─────────────────────────
/// Compartir es ENVIAR: el estándar de un chat (1:1 · 1080×1080) y el de una
/// pantalla completa de historia (9:16 · 1080×1920) cubren todo lo que el
/// usuario hace con una tarjeta de cobro. Los tamaños de feed (4:5) y
/// publicación (16:9) siguen RESPONDIENDO en el motor (compatibilidad de
/// respaldos y de API) pero ya no se ofrecen en el selector: esto es un
/// generador de tarjetas para compartir, no un publicador a redes.
enum ShareFormat { chat, story, feed, post }

class ShareFormatSpec {
  const ShareFormatSpec({
    required this.format,
    required this.label,
    required this.hint,
    required this.width,
    required this.height,
    required this.targetWidth,
    required this.ratio,
    this.shareStandard = false,
  });
  final ShareFormat format;
  final String label;
  final String hint;
  final double width;
  final double height;
  final int targetWidth;
  final String ratio;

  /// v50: solo los formatos ESTÁNDAR de compartir se ofrecen en el
  /// selector (chat y historia); feed/post quedan como tamaños del motor.
  final bool shareStandard;
}

const List<ShareFormatSpec> kShareFormatSpecs = <ShareFormatSpec>[
  ShareFormatSpec(
    format: ShareFormat.chat,
    label: 'Chat · 1:1',
    hint: 'WhatsApp, Telegram o cualquier chat · 1080×1080',
    width: 360,
    height: 360,
    targetWidth: 1080,
    ratio: '1:1',
    shareStandard: true,
  ),
  ShareFormatSpec(
    format: ShareFormat.story,
    label: 'Historia · 9:16',
    hint: 'Pantalla completa para estados e historias · 1080×1920',
    width: 360,
    height: 640,
    targetWidth: 1080,
    ratio: '9:16',
    shareStandard: true,
  ),
  ShareFormatSpec(
    format: ShareFormat.feed,
    label: 'Feed · 4:5',
    hint: 'Tamaño de galería · 1080×1350',
    width: 360,
    height: 450,
    targetWidth: 1080,
    ratio: '4:5',
  ),
  ShareFormatSpec(
    format: ShareFormat.post,
    label: 'Publicación · 16:9',
    hint: 'Tamaño de vista previa · 1600×900',
    width: 640,
    height: 360,
    targetWidth: 1600,
    ratio: '16:9',
  ),
];

ShareFormatSpec shareFormatSpec(ShareFormat f) =>
    kShareFormatSpecs.firstWhere((s) => s.format == f);

Future<ShareFormat?> showShareFormatSheet(BuildContext context) {
  return showVeSheet<ShareFormat>(
    context: context,
    // v50 (orden del dueño): hablar de COMPARTIR, no de publicar — el
    // selector ofrece los tamaños estándar de envío y nada más.
    title: 'Compartir como imagen',
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final f in kShareFormatSpecs.where((s) => s.shareStandard))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _FormatOption(spec: f),
          ),
      ],
    ),
  );
}

class _FormatOption extends StatelessWidget {
  const _FormatOption({required this.spec});
  final ShareFormatSpec spec;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: '${spec.label}. ${spec.hint}',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).pop(spec.format),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              _RatioThumb(ratio: spec.ratio),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.label,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      spec.hint,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatioThumb extends StatelessWidget {
  const _RatioThumb({required this.ratio});
  final String ratio;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (double w, double h) = switch (ratio) {
      '1:1' => (30.0, 30.0),
      '9:16' => (18.0, 32.0),
      '4:5' => (24.0, 30.0),
      _ => (32.0, 18.0),
    };
    return Container(
      width: 44,
      height: 40,
      alignment: Alignment.center,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.10),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// Tarjeta de CUENTA + DATOS (v44 · v50): la MISMA Visual de Cuenta que la
/// tarjeta de cobro con monto — mismo marco ReadWindow, misma marca con
/// fecha, mismo encabezado de tipo, las mismas filas de datos y el mismo
/// pie. La única diferencia: el héroe es la identidad de la cuenta y el
/// QR (escanearlo copia los datos), no la cifra. Orden del dueño v50:
/// «que las tarjetas de compartir una cuenta sea igual con las de monto
/// incluido, es decir misma Visual de Cuenta».
class AccountShareCard extends StatelessWidget {
  const AccountShareCard({
    super.key,
    required this.account,
    this.width = 360,
    this.height = 360,
    this.showQr = true,
  });
  final PayAccount account;
  final double width;
  final double height;
  final bool showQr;

  String get _text => [
    'ValoraVE · ${account.countryLabel}',
    account.displayLabel,
    for (final (k, v) in account.dataLines) '$k: $v',
  ].join('\n');

  String _fecha() {
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final d = DateTime.now();
    return '${d.day} ${meses[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final rows = account.dataLines;
    // Papel 1:1 (chat/post de 360 lógicos): todo respira un punto menos
    // para que las MISMAS piezas de la tarjeta de cobro quepan sin recorte.
    final bool compact = height <= 360;
    return Container(
      width: width,
      height: height,
      color: _bg,
      // Marco fino interior: mismo tratamiento de borde firma (ReadWindow)
      // que la tarjeta de cobro con monto.
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _line),
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          compact ? 14 : 20,
          24,
          compact ? 14 : 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Marca arriba + fecha — igual que la tarjeta de cobro.
            Row(
              children: [
                const Text.rich(
                  TextSpan(
                    text: 'Valora',
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                    children: [
                      TextSpan(
                        text: ' VE',
                        style: TextStyle(color: _accent),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _DateChip(text: _fecha()),
              ],
            ),
            const Spacer(),
            // Encabezado del tipo — el MISMO estilo del rótulo de la
            // tarjeta de cobro («COBRO POR PAGO MÓVIL» allí).
            Text(
              'DATOS PARA COBRARTE',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _muted,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            // Héroe: la insignia del banco y la identidad de la cuenta.
            Row(
              children: [
                if (account.kind == PayAccountKind.zelle)
                  ZelleBadge(size: compact ? 38 : 44)
                else
                  BankBadge(bank: account.bank, size: compact ? 38 : 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          account.displayLabel,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontSize: compact ? 22.0 : 30.0,
                            height: 1.05,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ),
                      Text(
                        account.kind.label.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _muted,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 8 : 12),
            Container(height: 2, width: 48, color: _accent),
            SizedBox(height: compact ? 8 : 10),
            // Las líneas EXACTAS del tipo — MISMA fila de la tarjeta de
            // cobro: rótulo a la izquierda, valor a la derecha con
            // FittedBox (la única fuente sigue siendo `dataLines`).
            for (final (label, value) in rows) ...[
              Row(
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 5 : 6),
            ],
            const Spacer(),
            // QR en su caja blanca — el héroe escaneable de la cuenta.
            if (showQr)
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: QrImageView(
                    data: _text,
                    // v53 (medición real): la carta chat SOLO tiene 4,9 px
                    // de holgura con 3 filas — un QR de 76 la desborda en
                    // 9,1 px (verificado con renderAccountPng chat). El
                    // espacio para un QR grande exige rediseñar la carta:
                    // queda registrado como ESC-6 para el dueño.
                    size: compact ? 62.0 : 82.0,
                    padding: EdgeInsets.zero,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF0E1424),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF0E1424),
                    ),
                  ),
                ),
              ),
            if (showQr) const SizedBox(height: 6),
            Container(height: 0.5, color: _line),
            const SizedBox(height: 10),
            // Pie — el MISMO hairline de la tarjeta de cobro; el QR solo
            // se promete cuando viaja dentro.
            Row(
              children: [
                if (showQr) ...[
                  const Icon(Icons.bolt_rounded, size: 11, color: _accent),
                  const SizedBox(width: 5),
                ],
                Expanded(
                  child: Text(
                    showQr
                        ? 'Escanea el QR para copiar los datos'
                        : 'Tasas y precios, también sin conexión',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ),
                const Text(
                  'ValoraVE',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de conversión compartible (v31 · chat 1:1 — el papel lo manda
/// el spec del formato).
class ConversionShareCard extends StatelessWidget {
  const ConversionShareCard({
    super.key,
    required this.from,
    required this.to,
    required this.inputAmount,
    required this.resultAmount,
    required this.rateLine,
    required this.sourceLabel,
    required this.date,
    this.width = 360,
    this.height = 360,
  });

  final Currency from;
  final Currency to;
  final double inputAmount;
  final double resultAmount;

  /// «1 USD = 362,45 Bs» (ya formateado por el caller con fmt).
  final String rateLine;

  /// «Dólar BCV» / «USDT» (v51: el doc aún ejemplificaba con el par
  /// retirado; solo el nombre de la tasa, sin etiqueta de tipo).
  final String sourceLabel;

  final DateTime date;

  /// Papel lógico (convención v31: 360 → 1080 px finales). v45: el alto
  /// y el ancho VENEN del spec del formato — antes el parámetro era
  /// muerto y feed/post salían siempre 1:1.
  final double width;

  /// Alto lógico: 360 chat · 450 feed · 360 post (v44/v45).
  final double height;

  String _fecha() {
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return '${date.day} ${meses[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: _bg,
      // Marco fino interior: tratamiento de borde firma (ReadWindow).
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _line),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Marca arriba: Valora + VE en acento, fecha a la derecha.
            Row(
              children: [
                const Text.rich(
                  TextSpan(
                    text: 'Valora',
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                    children: [
                      TextSpan(
                        text: ' VE',
                        style: TextStyle(color: _accent),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _DateChip(text: _fecha()),
              ],
            ),
            const Spacer(),
            // Ruta de divisas: bandera origen → bandera destino.
            Row(
              children: [
                Flag(from, size: 14),
                const SizedBox(width: 5),
                Text(
                  from.code,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.east_rounded, size: 14, color: _accent),
                const SizedBox(width: 6),
                Text(
                  to.code,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
                const SizedBox(width: 5),
                Flag(to, size: 14),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'POR ${fmtNum(inputAmount, decimals: 2)} ${from.code}',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _muted,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            // Cifra héroe: el resultado, protagonista absoluto.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                fmtMoney(resultAmount, to),
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 30,
                  height: 1.04,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(height: 2, width: 48, color: _accent),
            const SizedBox(height: 10),
            Text(
              rateLine,
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Fuente: $sourceLabel',
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
            const Spacer(),
            // Pie: regla + promesa de marca.
            Container(height: 0.5, color: _line),
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(Icons.bolt_rounded, size: 11, color: _accent),
                SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Tasas y precios, también sin conexión',
                    style: TextStyle(
                      fontSize: 11,
                      color: _muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  'ValoraVE',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip de fecha del marco (borde hairline, texto atenuado).
class _DateChip extends StatelessWidget {
  const _DateChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _line, width: 0.5),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          color: _muted,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// ─── Tarjeta de HISTORIA (v42 · 9:16) ───────────────────────────────────────
/// Formato para WhatsApp Status / IG Stories: 360×640 lógicos → 1080×1920
/// px. El cuadrado de chat se letterboxea en las historias; este formato
/// ocupa la pantalla completa y deja la cifra en el centro seguro.
class StoryConversionShareCard extends StatelessWidget {
  const StoryConversionShareCard({
    super.key,
    required this.from,
    required this.to,
    required this.inputAmount,
    required this.resultAmount,
    required this.rateLine,
    required this.sourceLabel,
    required this.date,
  });

  final Currency from;
  final Currency to;
  final double inputAmount;
  final double resultAmount;
  final String rateLine;
  final String sourceLabel;
  final DateTime date;

  static const double _w = 360;
  static const double _h = 640;

  @override
  Widget build(BuildContext context) {
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return Container(
      width: _w,
      height: _h,
      color: _bg,
      padding: const EdgeInsets.all(10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _line),
        ),
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text.rich(
                  TextSpan(
                    text: 'Valora',
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                    children: [
                      TextSpan(
                        text: ' VE',
                        style: TextStyle(color: _accent),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _DateChip(
                  text: '${date.day} ${meses[date.month - 1]} ${date.year}',
                ),
              ],
            ),
            const Spacer(),
            Text(
              'CONVERSIÓN',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _muted,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Flag(from, size: 22),
                const SizedBox(width: 8),
                Text(
                  from.code,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(Icons.east_rounded, size: 18, color: _accent),
                const SizedBox(width: 10),
                Text(
                  to.code,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
                const SizedBox(width: 8),
                Flag(to, size: 22),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'POR ${fmtNum(inputAmount, decimals: 2)} ${from.code}',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _muted,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                fmtMoney(resultAmount, to),
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 30,
                  height: 1.02,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Container(height: 2, width: 56, color: _accent),
            const SizedBox(height: 14),
            Text(
              rateLine,
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Fuente: $sourceLabel',
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
            const Spacer(),
            Container(height: 0.5, color: _line),
            const SizedBox(height: 12),
            const Text(
              'cuánto vale tu dinero · ValoraVE',
              style: TextStyle(fontSize: 11, color: _muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// ─── Tarjeta de Pago Móvil (v29 · H-29, orden del dueño) ──────────────────
/// El cobro comparte como IMAGEN de marca (regla global v28: Compartir es
/// solo archivos): 360 lógico → PNG 1080×1080 (convención v31), misma
/// paleta y marco de [ConversionShareCard] — marca arriba, cifra
/// protagonista con FittedBox, las líneas de la cuenta activa y pie con
/// hairline.
class PagoMovilShareCard extends StatelessWidget {
  const PagoMovilShareCard({
    super.key,
    required this.monto,
    required this.moneda,
    required this.account,
    this.width = 360,
    this.height = 360,
  });

  /// Cifra a cobrar (P1: en la moneda de la ficha — antes `montoBs`).
  final double monto;

  /// Moneda del cobro (de la ficha elegida en la hoja Enviar cálculo).
  final Currency moneda;

  /// Cuenta de cobro activa.
  final PayAccount account;

  /// Papel lógico (convención v31: 360 → 1080 px finales). v45: del spec
  /// del formato — antes el parámetro era muerto y el Pago Móvil salía
  /// siempre 1:1 aunque el dueño eligiera Historia 9:16.
  final double width;
  final double height;

  String _fecha() {
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final d = DateTime.now();
    return '${d.day} ${meses[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    // Las líneas EXACTAS del tipo de la cuenta (v30 · H-43): `dataLines` es
    // la única fuente — fila, copia, mensaje y esta tarjeta comparten
    // texto.
    final rows = <(String, String)>[
      for (final (label, value) in account.dataLines) (label, value),
    ];

    return Container(
      width: width,
      height: height,
      color: _bg,
      // Marco fino interior: tratamiento de borde firma (ReadWindow).
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _line),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Marca arriba: Valora + VE en acento, fecha a la derecha.
            Row(
              children: [
                const Text.rich(
                  TextSpan(
                    text: 'Valora',
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                    children: [
                      TextSpan(
                        text: ' VE',
                        style: TextStyle(color: _accent),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _DateChip(text: _fecha()),
              ],
            ),
            const Spacer(),
            // v53: la insignia del banco VIAJA con el cobro — la tarjeta de
            // la cuenta ya la llevaba en su héroe y «la misma Visual de
            // Cuenta» (orden del dueño v50) es bidireccional.
            // P1: el rótulo dice el RIEL local de la cuenta (Pago Móvil ·
            // Pix · SPEI/CLABE · Nequi/Transferencia · Zelle/Cuenta) —
            // y la insignia + rótulo viven en UNA fila (el Expanded sin
            // Row aplanaba la pareja a hijos de la columna).
            Row(
              children: [
                if (account.kind == PayAccountKind.zelle)
                  ZelleBadge(size: 34)
                else if (account.bank.trim().isNotEmpty)
                  BankBadge(bank: account.bank, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'COBRO POR ${account.railLabel.toUpperCase()}',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _muted,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // Cifra protagonista: el monto en la MONEDA de la ficha,
            // símbolo tras el número (VES queda «1.234,50 Bs» como
            // siempre).
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${fmtMoney(monto, moneda)} ${moneda.symbol}',
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 30,
                  height: 1.04,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(height: 2, width: 48, color: _accent),
            const SizedBox(height: 10),
            // Las líneas de la cuenta activa — patrón recibo: rótulo a la
            // izquierda, valor a la derecha con FittedBox (una línea por
            // dato: la transferencia con fecha planificada llega a 5 filas
            // y la tarjeta cuadrada NUNCA desborda).
            for (final (label, value) in rows) ...[
              Row(
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            const Spacer(),
            // Pie: hairline + promesa de marca.
            Container(height: 0.5, color: _line),
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(Icons.bolt_rounded, size: 11, color: _accent),
                SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Tasas y precios, también sin conexión',
                    style: TextStyle(
                      fontSize: 11,
                      color: _muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  'ValoraVE',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Rasteriza [builder] offstage a PNG 1080 px de ancho (convención v31:
/// maquetado a 360 lógico × 3). No descarga ni escribe archivo: los bytes
/// viven en memoria y viajan por share/cache.
///
/// v31: UNA sola tubería — delega en [renderOffstagePng] (boundary a
/// prueba de key compuesto, frames acotados, overlay siempre retirado).
/// Antes eran dos mecanismos gemelos que podían divergir.
Future<Uint8List?> renderSharePng(
  BuildContext context,
  WidgetBuilder builder, {
  int targetWidth = 1080,
  double width = 360,
  double? height,
}) => renderOffstagePng(
  context,
  Builder(builder: builder),
  targetWidth: targetWidth,
  width: width,
  height: height,
);

/// Convierte el resultado del conversor con la tarjeta de marca.
Future<Uint8List?> renderConversionSharePng(
  BuildContext context, {
  required Currency from,
  required Currency to,
  required double inputAmount,
  required double resultAmount,
  required String rateLine,
  required String sourceLabel,
  required DateTime date,
}) => renderSharePng(
  context,
  (_) => ConversionShareCard(
    from: from,
    to: to,
    inputAmount: inputAmount,
    resultAmount: resultAmount,
    rateLine: rateLine,
    sourceLabel: sourceLabel,
    date: date,
  ),
);

/// Variante 9:16 para estados/historias (v42): 1080×1920 px.
Future<Uint8List?> renderConversionStoryPng(
  BuildContext context, {
  required Currency from,
  required Currency to,
  required double inputAmount,
  required double resultAmount,
  required String rateLine,
  required String sourceLabel,
  required DateTime date,
}) => renderSharePng(
  context,
  (_) => StoryConversionShareCard(
    from: from,
    to: to,
    inputAmount: inputAmount,
    resultAmount: resultAmount,
    rateLine: rateLine,
    sourceLabel: sourceLabel,
    date: date,
  ),
  width: 360,
  height: 640,
);

/// Rasteriza la tarjeta de Pago Móvil offstage a PNG 1080×1080 (misma
/// tubería de [renderConversionSharePng]: sin archivo, desde memoria).
/// P1: la cifra viaja en la moneda de la ficha (antes solo Bs).
Future<Uint8List?> renderPagoMovilSharePng(
  BuildContext context, {
  required double monto,
  required Currency moneda,
  required PayAccount account,
}) => renderSharePng(
  context,
  (_) => PagoMovilShareCard(
    monto: monto,
    moneda: moneda,
    account: account,
  ),
);

/// Rasteriza la tarjeta de CUENTA + DATOS (v44).
Future<Uint8List?> renderAccountPng(
  BuildContext context, {
  required PayAccount account,
  ShareFormat format = ShareFormat.chat,
}) {
  final spec = shareFormatSpec(format);
  return renderSharePng(
    context,
    (_) => AccountShareCard(
      account: account,
      width: spec.width,
      height: spec.height,
      showQr: format != ShareFormat.post,
    ),
    width: spec.width,
    height: spec.height,
    targetWidth: spec.targetWidth,
  );
}

/// Motor unificado: elige la maqueta y el papel por formato (v44 · v45).
/// v45 (Goldfish): antes el parámetro [format] se descartaba y los 4
/// formatos salían 1:1 en silencio; ahora Historia usa su maqueta 9:16
/// propia (v42) y los demás re-maquetan la tarjeta al spec del formato
/// (chat 1:1 · feed 4:5 · post 16:9) con su targetWidth real.
Future<Uint8List?> renderConversionPng(
  BuildContext context, {
  required Currency from,
  required Currency to,
  required double inputAmount,
  required double resultAmount,
  required String rateLine,
  required String sourceLabel,
  required DateTime date,
  ShareFormat format = ShareFormat.chat,
}) {
  final spec = shareFormatSpec(format);
  return renderSharePng(
    context,
    (_) => switch (format) {
      ShareFormat.story => StoryConversionShareCard(
        from: from,
        to: to,
        inputAmount: inputAmount,
        resultAmount: resultAmount,
        rateLine: rateLine,
        sourceLabel: sourceLabel,
        date: date,
      ),
      _ => ConversionShareCard(
        from: from,
        to: to,
        inputAmount: inputAmount,
        resultAmount: resultAmount,
        rateLine: rateLine,
        sourceLabel: sourceLabel,
        date: date,
        width: spec.width,
        height: spec.height,
      ),
    },
    width: spec.width,
    height: spec.height,
    targetWidth: spec.targetWidth,
  );
}

/// Rasteriza la tarjeta de Pago Móvil en el formato pedido (v44 · v45):
/// el papel y el targetWidth vienen del spec — antes salía siempre 1:1.
Future<Uint8List?> renderPagoMovilPng(
  BuildContext context, {
  required double monto,
  required Currency moneda,
  required PayAccount account,
  ShareFormat format = ShareFormat.chat,
}) {
  final spec = shareFormatSpec(format);
  return renderSharePng(
    context,
    (_) => PagoMovilShareCard(
      monto: monto,
      moneda: moneda,
      account: account,
      width: spec.width,
      height: spec.height,
    ),
    width: spec.width,
    height: spec.height,
    targetWidth: spec.targetWidth,
  );
}
