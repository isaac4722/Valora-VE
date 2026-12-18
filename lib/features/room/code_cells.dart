/// ─── Entrada del código de sala (v39 · v52: piel del prototipo visual) ─────
/// 8 CELDAS con avance automático sobre UN solo TextField real: escritura
/// DIRECTA de teclado (letras mayúsculas A-Z y números 0-9), pegar
/// soportado, mayúsculas automáticas. Nada de selectores «candado» ni
/// ruedas de rotación de letras. La celda activa lleva el acento y el
/// cursor late; al completar los 8 caracteres [onCompleted] dispara.
///
/// El TextField vive TRANSPARENTE sobre las celdas: es quien de verdad
/// captura el teclado (accesibilidad y método de entrada intactos);
/// tocar cualquier celda le pide el foco.
///
/// v52 (orden del dueño · prototipo «Sala en vivo»): DOS grupos de 4 (el
/// código se dice «XXXX-XXXX»), celdas de 44 con mono 17, la llena lleva
/// hairline fuerte y las 8 completas encienden la fila completa (pop) —
/// la misma gramática del código grande de la Sala Viva.

library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../room/room_transport.dart' show RoomProtocol;

import 'package:valorave/core/ve_theme.dart';

/// Formatea a MAYÚSCULAS mientras se escribe (v36/F12): el código es
/// alfanumérico A-Z 0-9 y la base de caracteres es UNA — sin
/// transformaciones sorpresa entre lo tecleado y lo enviado.
class _UpperFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.toUpperCase();
    return TextEditingValue(
      text: text,
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}

class CodeCells extends StatefulWidget {
  const CodeCells({
    super.key,
    required this.controller,
    this.onChanged,
    this.onCompleted,
    this.autofocus = false,
    this.error = false,
    this.semantic = 'Código de la sala, 8 caracteres',
  });

  /// El texto ES el código (compartido con quien orquesta el flujo).
  final TextEditingController controller;

  final ValueChanged<String>? onChanged;

  /// Se dispara al llegar a los 8 caracteres exactos.
  final VoidCallback? onCompleted;

  final bool autofocus;

  /// Borde neg cuando el intento falló.
  final bool error;

  final String semantic;

  @override
  State<CodeCells> createState() => _CodeCellsState();
}

class _CodeCellsState extends State<CodeCells> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _focus.removeListener(_onFocus);
    _focus.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  void _onText() {
    setState(() {});
    final t = widget.controller.text;
    widget.onChanged?.call(t);
    if (t.length == RoomProtocol.codeLength) widget.onCompleted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    final active = code.length;
    final done = code.length == RoomProtocol.codeLength;

    return Semantics(
      label: widget.semantic,
      textField: true,
      child: GestureDetector(
        onTap: () {
          // Tocar CUALQUIER celda enfoca el campo real (teclado directo).
          _focus.requestFocus();
        },
        child: Stack(
          children: [
            // El campo real: invisible, pero dueño del teclado.
            Opacity(
              opacity: 0,
              child: SizedBox(
                height: 1,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                    _UpperFormatter(),
                    LengthLimitingTextInputFormatter(RoomProtocol.codeLength),
                  ],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
            ),
            // Las 8 celdas visibles: DOS grupos de 4 (v52 — el código se
            // dice «XXXX-XXXX»), avance automático sobre UNA fuente. Las
            // celdas son FLEXIBLES: caben de 390 a tablet sin desbordar.
            Row(
              children: [
                Expanded(child: _group(context, 0, code, active, done)),
                const SizedBox(width: 10),
                Expanded(child: _group(context, 4, code, active, done)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Un grupo de 4 celdas flexibles (2×4 a 390; en tablet respiran más).
  Widget _group(
    BuildContext context,
    int start,
    String code,
    int active,
    bool done,
  ) {
    return Row(
      children: [
        for (var i = start; i < start + 4; i++) ...[
          if (i > start) const SizedBox(width: 6),
          Expanded(child: _cell(context, i, code, active, done)),
        ],
      ],
    );
  }

  Widget _cell(
    BuildContext context,
    int i,
    String code,
    int active,
    bool done,
  ) {
    final scheme = context.ve.colorScheme;
    final filled = i < code.length;
    final isActive = i == active;
    final ink = VeColors.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      curve: kEaseVe,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // v52: la fila completa encendida al terminar (piel del prototipo).
        color: widget.error
            ? ink.neg.withValues(alpha: 0.06)
            : done
            ? ink.pos.withValues(alpha: 0.07)
            : (isActive && _focus.hasFocus
                  ? scheme.primary.withValues(alpha: 0.06)
                  : scheme.muted),
        // La celda ACTIVA lleva borde de TINTA a 2 px (v40 VIS-5: el
        // «acento» --hover daba 1.14:1 — foco invisible, WCAG 2.4.7);
        // error, neg; completa, positivo tenue.
        // v54 (GF-B6): «completa» al 55 % (~2.2:1) y «llena» al 35 % quedaban
        // bajo el 3:1 del 1.4.11 — TINTA PLENA en ambos (mismo patrón de la
        // celda activa); el relleno tenue del fondo ya distingue el estado.
        // v57 (Goldfish): el REPOSO de la celda vacía también es frontera
        // única del campo (1.21:1 con `border` sobre su fill `muted`) —
        // `input` (line-strong, 3.16:1 sobre muted claro / 3.08:1 oscuro),
        // el mismo apuntado que GF-B1 v56 dio al buscador de salas.
        border: Border.all(
          width: isActive && _focus.hasFocus ? 2 : 1,
          color: widget.error
              ? ink.neg
              : done
              ? ink.pos
              : (isActive && _focus.hasFocus
                    ? scheme.primary
                    : (filled ? scheme.foreground : scheme.input)),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        filled ? code[i] : '',
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: scheme.foreground,
        ),
      ),
    );
  }
}
