/// ─── PIN de emojis (v19.8 · v39: 3 o 4 emojis, aleatorio o manual) ────────
/// La sala puede pedir un PIN de 3 o 4 EMOJIS para unirse (verificación
/// 2FA opcional, orden del dueño): no es criptografía, es el candado de la
/// puerta — evita que cualquiera que esté cerca (o que aviste la sala en el
/// escaneo) entre por error o de gratis. Los emojis se dicen EN PERSONA (el
/// anfitrión los muestra en su pantalla).
///
/// v39: el anfitrión elige la LONGITUD (3 o 4) y el MODO de generación —
/// ALEATORIO (dado) o SELECCIÓN MANUAL (los marca él mismo en el teclado
/// de emojis [PinPickPad]).
///
/// Formato: String de 3 o 4 emojis exactos, en orden: '🍏🌵⚡' / '🍏🌵⚡⭐'.
/// Viaja en el payload del `hello` y se valida contra el del anfitrión.

library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/ve/ve.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';

/// Paleta fija de 12 (los mismos para todos: reconocibles, distinguibles
/// entre sí y sin pares confusos).
const List<String> kPinEmojis = <String>[
  '🍎', // manzana roja
  '🍌', // banano
  '🌵', // cactus
  '🐳', // ballena
  '⚡', // rayo
  '🔥', // fuego
  '🌙', // luna
  '⭐', // estrella
  '🍕', // pizza
  '🎧', // audífonos
  '🚀', // cohete
  '🦋', // mariposa
];

/// Longitud MÍNIMA del PIN (v39: 3 o 4 — el anfitrión elige).
const int kPinMinLength = 3;

/// Longitud MÁXIMA del PIN.
const int kPinMaxLength = 4;

/// Genera un PIN aleatorio de [length] emojis (seam inyectable para tests).
/// Sin repetir: saca de la polla sin devolver.
String generatePinEmoji({
  int length = kPinMaxLength,
  int Function(int max)? nextInt,
}) {
  assert(length >= kPinMinLength && length <= kPinMaxLength);
  // v40 (COD-10): RNG SEGURO por defecto — el de reloj era predecible (y en
  // web, con precisión de milisegundos, elegía siempre el mismo emoji).
  final rnd = nextInt ?? (int max) => Random.secure().nextInt(max);
  final pool = [...kPinEmojis];
  final out = <String>[];
  for (var i = 0; i < length; i++) {
    out.add(pool.removeAt(rnd(pool.length)));
  }
  return out.join();
}

/// ¿Es un PIN válido? (3 o 4 emojis de la paleta — copia exacta del
/// anfitrión).
bool isValidPin(String pin) {
  final chars = pin.characters.toList();
  return (chars.length == kPinMinLength || chars.length == kPinMaxLength) &&
      chars.every(kPinEmojis.contains);
}

/// Tarjeta del ANFITRIÓN: su PIN en grande + regenerar + explicación.
/// Se muestra al crear la sala con PIN y dentro de la Sala Viva.
class PinShowCard extends StatelessWidget {
  const PinShowCard({
    super.key,
    required this.pin,
    this.onRegenerate,
    this.compact = false,
  });

  final String pin;

  /// Solo en el lobby (antes de crear): cambia el PIN generado.
  final VoidCallback? onRegenerate;

  /// En Sala Viva: sin botones, solo consulta.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return VeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.lock, size: 13, color: scheme.foreground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'PIN DE LA SALA',
                  style: VeText.labelCaps(
                    11,
                    color: scheme.mutedForeground,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              if (onRegenerate != null)
                VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  icon: LucideIcons.dice5,
                  onPressed: onRegenerate,
                  child: const Text('Cambiar'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // v39: tantas celdas como emojis tenga el PIN (3 o 4).
              for (final e in pin.characters.take(kPinMaxLength))
                Container(
                  width: 48,
                  height: 48,
                  // v25 «HOJA»: tecla TONAL sin borde (regla de 3).
                  decoration: BoxDecoration(
                    color: scheme.muted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(e, style: const TextStyle(fontSize: 30)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            compact
                ? 'Quien quiera unirse debe marcar estos emojis en este '
                      'orden. Muéstraselos en persona.'
                : 'Quien escanee el QR o tenga el código también necesitará '
                      'estos emojis en este orden. Dáselos en persona a '
                      'quien invites.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              height: 1.45,
              color: scheme.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Teclado de emojis del INVITADO: marca los emojis del PIN. Estilo
/// emparejamiento de Google: fichas de 44 px + rejilla de 6 columnas con
/// teclas de 36 px. v39: acepta 3 o 4 (el largo lo sabe el anfitrión).
class PinEmojiPad extends StatelessWidget {
  const PinEmojiPad({
    super.key,
    required this.entered,
    required this.onChanged,
    this.error = false,
  });

  /// Lo marcado hasta ahora (String de emojis, crece al tocar).
  final String entered;

  final ValueChanged<String> onChanged;

  /// Rojo cuando el intento falló (se limpia al volver a tocar).
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;
    final chars = entered.characters.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fichas del progreso (huecos de 44 px, como el prototipo).
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < kPinMaxLength; i++)
              Container(
                width: 44,
                height: 44,
                // v25 «HOJA»: slot TONAL sin borde — el error se dice con
                // tonal neg (10 %), como el botón danger del sistema.
                decoration: BoxDecoration(
                  color: error
                      ? ink.neg.withValues(alpha: 0.10)
                      : (i < chars.length ? scheme.accent : scheme.muted),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  i < chars.length ? chars[i] : '',
                  style: const TextStyle(fontSize: 30),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        // Teclado: 6 columnas × 2 filas (12 emojis), teclas ≥44 px
        // (v40 VIS-7: con aspecto 1.35 medían ~33-37 — bajo el piso del
        // producto §9; es la ÚNICA vía de entrada del PIN).
        GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 1,
          padding: EdgeInsets.zero,
          children: [
            for (final e in kPinEmojis)
              // v47 (B-8): las teclas son BOTONES con su glifo como nombre —
              // antes TalkBack leía el emoji como texto suelto; con el PIN
              // lleno se anuncian deshabilitadas (antes: tap muerto).
              Semantics(
                button: true,
                label: e,
                enabled: chars.length < kPinMaxLength,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    if (chars.length >= kPinMaxLength) return;
                    onChanged(entered + e);
                  },
                  child: Container(
                    // v25 «HOJA»: tecla TONAL sin borde (regla de 3).
                    decoration: BoxDecoration(
                      color: scheme.muted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(e, style: const TextStyle(fontSize: 17)),
                  ),
                ),
              ),
          ],
        ),
        // Borrar / limpiar (ghost sm a la derecha, como el prototipo).
        Align(
          alignment: Alignment.centerRight,
          child: VeBtn(
            variant: VeBtnVariant.ghost,
            size: VeBtnSize.sm,
            icon: LucideIcons.delete,
            enabled: entered.isNotEmpty,
            onPressed: entered.isEmpty
                ? null
                : () => onChanged(
                    entered.characters
                        .toList()
                        .sublist(0, chars.length - 1)
                        .join(),
                  ),
            child: const Text('Borrar'),
          ),
        ),
      ],
    );
  }
}

/// ─── Teclado del ANFITRIÓN (v39): selección MANUAL del PIN ──────────────────
/// El anfitrión marca él mismo los 3 o 4 emojis de su PIN, en orden. Mismo
/// lenguaje del teclado del invitado, pero con meta propia: la fila de
/// celdas se llena a medida y «Borrar» pisa el último. El PIN se confirma
/// por fuera (con «Fijar PIN» del lobby) — este pad solo construye el
/// string.
class PinPickPad extends StatelessWidget {
  const PinPickPad({
    super.key,
    required this.length,
    required this.entered,
    required this.onChanged,
  });

  /// Longitud elegida por el anfitrión (3 o 4).
  final int length;

  /// Lo marcado hasta ahora.
  final String entered;

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final chars = entered.characters.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < length; i++)
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  // La celda ACTIVA lleva tinte; las vacías, tonal muted.
                  color: i < chars.length ? scheme.accent : scheme.muted,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  i < chars.length ? chars[i] : '',
                  style: const TextStyle(fontSize: 30),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 1, // v40 (VIS-7): teclas ≥44, no ~33-37
          padding: EdgeInsets.zero,
          children: [
            for (final e in kPinEmojis)
              // v47 (B-8): mismo contrato del teclado del invitado — botón
              // con nombre y deshabilitado cuando el PIN del anfitrión está
              // lleno (el toque se ignoraba en silencio).
              Semantics(
                button: true,
                label: e,
                enabled: chars.length < length,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    if (chars.length >= length) return;
                    onChanged(entered + e);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.muted,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(e, style: const TextStyle(fontSize: 17)),
                  ),
                ),
              ),
          ],
        ),
        Align(
          alignment: Alignment.centerRight,
          child: VeBtn(
            variant: VeBtnVariant.ghost,
            size: VeBtnSize.sm,
            icon: LucideIcons.delete,
            enabled: entered.isNotEmpty,
            onPressed: entered.isEmpty
                ? null
                : () => onChanged(
                    entered.characters
                        .toList()
                        .sublist(0, chars.length - 1)
                        .join(),
                  ),
            child: const Text('Borrar'),
          ),
        ),
      ],
    );
  }
}
