/// ─── Hoja de unirse por INVITACIÓN (v39 · reconstruida) ────────────────────
/// La puerta de ENTRADA cuando hay contexto de invitación: QR escaneado
/// dentro de la app, deep link del QR externo (valorave://sala?…) o una
/// sala avistada en el escaneo. El código NUNCA viene en la invitación
/// (v36/F12: el QR lleva la identidad pública, no la credencial): se
/// escribe a mano en las 8 CELDAS de teclado directo. Si la sala pide
/// PIN de emojis, aparece el teclado de emojis.
///
/// La entrada MANUAL por código vive en el panel ÚNETE del lobby; esta
/// hoja es solo el flujo con invitación.
library;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../room/room_transport.dart'
    show RoomAd, RoomProtocol, SalaInvite;
import '../../widgets/ve/ve.dart';
import 'code_cells.dart';
import 'pin_emoji.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';

/// Abre la hoja de unirse. [invite] aporta la identidad de la sala (QR);
/// [ad] entra al marcar una sala avistada (marca el host/puerto para el
/// dial directo). En NINGÚN caso se prellena el código: se escribe a mano.
Future<void> showJoinSheet(
  BuildContext context, {
  SalaInvite? invite,
  RoomAd? ad,
}) {
  return showVeSheet<void>(
    context: context,
    title: 'Unirse a una sala',
    builder: (_) => _JoinSheet(invite: invite, ad: ad),
  );
}

class _JoinSheet extends ConsumerStatefulWidget {
  const _JoinSheet({this.invite, this.ad});

  final SalaInvite? invite;
  final RoomAd? ad;

  @override
  ConsumerState<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends ConsumerState<_JoinSheet> {
  late final TextEditingController _nameCtrl;

  /// El código se ESCRIBE a mano en las celdas. Nace vacío aunque venga
  /// de un QR o de una sala avistada — nunca se autocompleta (v36/F12 y
  /// v39: nada de «auto-colocación» del código).
  late final TextEditingController _codeCtrl;
  String _pin = '';
  bool _askPin = false; // pide el teclado de emojis
  bool _pinError = false;
  String? _busyError;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    final room = ref.read(roomControllerProvider);
    _nameCtrl = TextEditingController(text: room.myName);
    _codeCtrl = TextEditingController();
    _askPin = widget.invite?.hasPin ?? false;
    // v42 (Goldfish H-3): ya NO se muta el modo del controlador al abrir la
    // hoja — el modo viaja como argumento a join(). Antes abrir una
    // invitación cambiaba el lobby (y una sala viva) por efecto lateral.
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final room = ref.read(roomControllerProvider);
    FocusScope.of(context).unfocus();
    setState(() => _connecting = true);
    final err = await room.join(
      name: _nameCtrl.text,
      code: _codeCtrl.text,
      ad: widget.ad,
      // v40 (COD-1): la identidad pública del QR/deep link LLEGA al join —
      // antes se descartaba y NINGÚN transporte encontraba la sala.
      roomId: widget.invite?.roomId,
      // v42 (Goldfish M-10): el modo de la invitación manda sobre el del
      // lobby; si el QR no lo trae, se usa el selector del lobby.
      mode: widget.invite?.mode ?? widget.ad?.mode,
      // v42 (Goldfish M-11): la IP:puerto del QR evita el broadcast.
      host: widget.invite?.host,
      port: widget.invite?.port == 0 ? null : widget.invite?.port,
      pin: _pin,
    );
    if (!mounted) return;
    setState(() => _connecting = false);
    if (err == null) {
      Navigator.of(context).pop();
      return;
    }
    // PIN incorrecto: vuelve a pedirlo con el error a la vista.
    if (err.contains('PIN')) {
      setState(() {
        _busyError = err;
        _askPin = true;
        _pinError = true;
        _pin = '';
      });
      return;
    }
    setState(() => _busyError = err);
  }

  bool get _canTry =>
      !_connecting &&
      _nameCtrl.text.trim().isNotEmpty &&
      RoomProtocol.isValidCode(_codeCtrl.text) &&
      (!_askPin || isValidPin(_pin)); // 3 o 4 emojis (v39)

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final scheme = context.ve.colorScheme;
    final inv = widget.invite;
    final ad = widget.ad;
    final isPrefilled = inv != null || ad != null;
    final invLabel = inv?.roomName.isNotEmpty == true
        ? inv!.roomName
        : (ad?.label ?? '');
    final invHost = inv?.hostName.isNotEmpty == true
        ? inv!.hostName
        : (ad?.hostName ?? '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Contexto de la invitación (QR/escáner): sala + anfitrión.
        if (isPrefilled) ...[
          Row(
            children: [
              Icon(LucideIcons.qrCode, size: 14, color: scheme.foreground),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  invLabel.isNotEmpty
                      ? (invHost.isNotEmpty
                            ? 'Sala «$invLabel» de $invHost'
                            : 'Sala «$invLabel»')
                      : 'Sala avistada cerca',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: scheme.foreground,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],

        // ── Tu nombre ──
        VeEyebrow(child: const Text('TU NOMBRE')),
        VeInput(
          controller: _nameCtrl,
          autofocus: true,
          placeholder: 'Tu nombre en la sala',
          onChanged: (_) => setState(() {}),
          semantic: 'Tu nombre en la sala',
        ),

        // ── Código de la sala: 8 celdas, teclado directo ──
        const SizedBox(height: 16),
        VeEyebrow(child: const Text('CÓDIGO DE LA SALA')),
        Text(
          'Escribe los 8 caracteres que te dio el anfitrión. El QR no los '
          'trae.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11.5,
            height: 1.35,
            color: scheme.mutedForeground,
          ),
        ),
        const SizedBox(height: 10),
        CodeCells(
          controller: _codeCtrl,
          autofocus: false,
          // v40 (VIS-15): el error de PIN marca el TECLADO de emojis, no
          // las celdas del código (que era CORRECTO: la sala respondió).
          error: false,
          onChanged: (_) => setState(() {}),
          semantic: 'Código de la sala, 8 caracteres',
        ),

        // ── PIN de emojis (si la sala lo pide) ──
        const SizedBox(height: 16),
        VeEyebrow(child: const Text('PIN DE EMOJIS (SI LA SALA LO PIDE)')),
        if (!_askPin)
          Text(
            'Si el anfitrión pidió PIN, te lo pedirá al conectar.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: scheme.mutedForeground,
            ),
          )
        else ...[
          PinEmojiPad(
            entered: _pin,
            onChanged: (v) => setState(() {
              _pin = v;
              _pinError = false;
            }),
            error: _pinError,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: VeBtn(
              variant: VeBtnVariant.ghost,
              size: VeBtnSize.sm,
              onPressed: _pin.isEmpty
                  ? null
                  : () => setState(() {
                      _askPin = false;
                      _pin = '';
                      _pinError = false;
                    }),
              child: const Text('No tengo PIN'),
            ),
          ),
        ],

        // ── Estado: conectando / error ──
        if (_connecting) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Conectando por ${room.modeLabel}…',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.foreground,
                  ),
                ),
              ),
              VeBtn(
                variant: VeBtnVariant.ghost,
                size: VeBtnSize.sm,
                onPressed: () => room.leave(),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ],
        if (_busyError != null) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.circleAlert,
                size: 15,
                color: VeColors.of(context).neg,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _busyError!,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: VeColors.of(context).neg,
                  ),
                ),
              ),
            ],
          ),
        ],

        // ── Acción principal (pie de la hoja) ──
        const SizedBox(height: 16),
        VeBtn(
          variant: VeBtnVariant.primary,
          size: VeBtnSize.lg,
          expands: true,
          icon: LucideIcons.logIn,
          enabled: _canTry,
          onPressed: _canTry ? _connect : null,
          child: Text(
            _askPin && !isValidPin(_pin)
                ? 'Marca el PIN (3 o 4 emojis)'
                : 'Unirme por ${room.modeLabel}',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Al unirte, la lista del anfitrión reemplaza la tuya aquí.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            color: scheme.mutedForeground,
          ),
        ),
      ],
    );
  }
}
