/// ─── Entrada del código de sala (v39 · orden del dueño) ────────────────────
/// 8 CELDAS con avance automático sobre UN solo TextField real: escritura
/// DIRECTA de teclado (letras mayúsculas A-Z y números 0-9), pegar
/// soportado, mayúsculas automáticas. Nada de selectores «candado» ni
/// ruedas de rotación de letras. La celda activa lleva el acento y el
/// cursor late; al completar los 8 caracteres [onCompleted] dispara.
///
/// El TextField vive TRANSPARENTE sobre las celdas: es quien de verdad
/// captura el teclado (accesibilidad y método de entrada intactos);
/// tocar cualquier celda le pide el foco.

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
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _focus.dispose();
    super.dispose();
  }

  void _onText() {
    setState(() {});
    final t = widget.controller.text;
    widget.onChanged?.call(t);
    if (t.length == RoomProtocol.codeLength) widget.onCompleted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final code = widget.controller.text;
    final active = code.length;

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
                    LengthLimitingTextInputFormatter(
                      RoomProtocol.codeLength,
                    ),
                  ],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
            ),
            // Las 8 celdas visibles: avance automático (una sola fuente).
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < RoomProtocol.codeLength; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 36,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == active && _focus.hasFocus
                          ? scheme.accent.withValues(alpha: 0.10)
                          : scheme.muted,
                      // La celda ACTIVA lleva borde de TINTA a 2 px (v40
                      // VIS-5: el «acento» --hover daba 1.14:1 — foco
                      // invisible, WCAG 2.4.7); error, neg.
                      border: i == active && _focus.hasFocus
                          ? Border.all(color: scheme.primary, width: 2)
                          : (widget.error
                                ? Border.all(color: VeColors.of(context).neg)
                                : (i == active
                                      ? Border.all(color: scheme.border)
                                      : null)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      i < code.length ? code[i] : '',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: scheme.foreground,
                      ),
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
