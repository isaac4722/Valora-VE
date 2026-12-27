/// ─── Crear una sala (v52 · prototipo visual «Sala en vivo») ─────────────────
/// El formulario del anfitrión con el flujo del prototipo: nombre + sala +
/// interruptores (pública · PIN de emojis con su vista previa) + la línea
/// «Vía: [modo]» + barra inferior con pista y botón ÚNICO. Al crear, el
/// overlay de conexión acompaña los pasos y la Sala Viva abre sola.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../room/room_controller.dart';
import '../../room/room_transport.dart' show RoomMode, RoomModeX, RoomStatus;
import '../../widgets/ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';

import 'connection_overlay.dart';
import 'join_screen.dart' show showModeSheetPicker;
import 'pin_emoji.dart';

class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({super.key});

  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _roomCtrl;

  bool _isPublic = true;
  bool _usePin = false;
  int _pinLen = kPinMaxLength;
  bool _pinManual = false;
  String _manualPin = '';
  RoomMode? _modeOverride;

  _ConnPhase _phase = _ConnPhase.idle;
  String? _error;

  /// v53: generación del intento (cortes de UI ignoran creates tardíos) y
  /// el status de la sala en la última notificación (la transición
  /// connecting→disconnected corta el overlay si el transporte mudo no
  /// devuelve NUNCA — el guardián ya bajó el controlador).
  int _attemptGen = 0;
  RoomStatus _lastRoomStatus = RoomStatus.disconnected;

  @override
  void initState() {
    super.initState();
    final room = ref.read(roomControllerProvider);
    _nameCtrl = TextEditingController(text: room.myName);
    _roomCtrl = TextEditingController(text: room.roomName);
    if (room.hasPin) {
      _usePin = true;
      _pinLen = room.pinEmoji.characters.length;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _roomCtrl.dispose();
    super.dispose();
  }

  RoomMode get _mode => _modeOverride ?? ref.read(roomControllerProvider).mode;

  bool get _busy => _phase == _ConnPhase.dialing;

  /// v53: la cortina también cubre el FALLO (caja con Reintentar).
  bool get _overlayUp =>
      _phase == _ConnPhase.dialing || _phase == _ConnPhase.fail;

  bool get _canTry =>
      !_busy &&
      _nameCtrl.text.trim().length >= 2 &&
      (!_usePin || isValidPin(_currentPin));

  String get _currentPin => _pinManual ? _manualPin : _previewPin;

  /// PIN en vista previa: regenera SOLO cuando cambia la longitud o se
  /// pide otro — vive en el estado para no cambiar en cada build.
  String _previewPin = '';

  void _regenPin() {
    final room = ref.read(roomControllerProvider);
    _previewPin = generatePinEmoji(length: _pinLen);
    _manualPin = '';
    room.setPin(_previewPin);
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    // v53: mismo guardián de UI que Unirse — si el controlador cae a
    // disconnected mientras la cortina está arriba, la pantalla se corta
    // sola con el error honesto (el Future del create puede no volver).
    ref.listen(roomControllerProvider, (_, next) {
      final was = _lastRoomStatus;
      _lastRoomStatus = next.status;
      if (_phase != _ConnPhase.dialing) return;
      if (was == RoomStatus.connecting &&
          next.status == RoomStatus.disconnected) {
        setState(() {
          _phase = _ConnPhase.fail;
          _error =
              next.lastError ?? 'La creación se cortó. Vuelve a intentarlo.';
        });
      }
    });
    final scheme = context.ve.colorScheme;
    final mode = _mode;

    return Stack(
      children: [
        PushScreen(
          title: 'Crear una sala',
          child: VeEntry(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      // ── Tu nombre + el nombre de la sala ──
                      _LabeledInput(
                        label: 'TU NOMBRE',
                        child: VeInput(
                          controller: _nameCtrl,
                          label: 'Tu nombre (anfitrión)',
                          semantic: 'Tu nombre en la sala',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _LabeledInput(
                        label: 'NOMBRE DE LA SALA',
                        child: VeInput(
                          controller: _roomCtrl,
                          // v54 (GF-B10): el RÓTULO dice el campo y el
                          // PLACEHOLDER es el ejemplo (el flotante de
                          // Material persiste y «Compra del sábado» se
                          // leía como el nombre del campo).
                          label: 'Nombre de la sala',
                          placeholder: 'Compra del sábado',
                          semantic: 'Nombre de la sala (opcional)',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // ── Interruptores: pública · PIN ──
                      _SwitchesCard(
                        isPublic: _isPublic,
                        usePin: _usePin,
                        pinLen: _pinLen,
                        pinManual: _pinManual,
                        manualPin: _manualPin,
                        previewPin: _previewPin,
                        onPublic: (v) => setState(() => _isPublic = v),
                        onPin: (v) {
                          if (v && _previewPin.isEmpty && _manualPin.isEmpty) {
                            _regenPin();
                          }
                          setState(() {
                            _usePin = v;
                            if (!v) {
                              ref.read(roomControllerProvider).setPin('');
                              _previewPin = '';
                              _manualPin = '';
                            }
                          });
                        },
                        onPinLen: (len) => setState(() {
                          _pinLen = len;
                          _manualPin = '';
                          if (_usePin) _regenPin();
                        }),
                        onPinMode: (manual) => setState(() {
                          _pinManual = manual;
                          _manualPin = '';
                          if (!manual && _usePin) _regenPin();
                        }),
                        onManualPin: (v) => setState(() {
                          _manualPin = v;
                          if (v.characters.length == _pinLen) {
                            ref.read(roomControllerProvider).setPin(v);
                          }
                        }),
                        onRegen: () => setState(() => _regenPin()),
                      ),
                      const SizedBox(height: 14),

                      // ── Vía: la línea del modo (abre la hoja) ──
                      _CreateModeLine(
                        mode: mode,
                        onTap: () async {
                          final picked = await showModeSheetPicker(context);
                          if (picked != null && picked != mode) {
                            setState(() => _modeOverride = picked);
                          }
                        },
                      ),

                      // ── Extras por modo ──
                      if (mode == RoomMode.servidor) ...[
                        const SizedBox(height: 10),
                        _LabeledInput(
                          label: 'TU SERVIDOR (SOCKET.IO)',
                          child: _ServerUrlCreate(room: room),
                        ),
                      ],
                      if (mode == RoomMode.bt) ...[
                        const SizedBox(height: 10),
                        _BtNoteCreate(),
                      ],

                      // v53: con la cortina de fallo arriba, el error ya
                      // vive EN ella (nada de pintarlo dos veces).
                      if (_error != null && _phase != _ConnPhase.fail) ...[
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
                                _error!,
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
                    ],
                  ),
                ),
                // ── Barra inferior: pista honesta + botón ÚNICO ──
                // v62 (G1): persiste con el teclado — es la ÚNICA salida.
                VeStickyBar(
                  persistWithKeyboard: true,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_nameCtrl.text.trim().length < 2)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Escribe tu nombre para continuar',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                color: scheme.mutedForeground,
                              ),
                            ),
                          ),
                        VeBtn(
                          variant: VeBtnVariant.primary,
                          size: VeBtnSize.lg,
                          expands: true,
                          icon: LucideIcons.plus,
                          enabled: _canTry,
                          onPressed: _canTry ? _attempt : null,
                          child: Text('Crear por ${mode.label}'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        // v52: overlay de conexión con los pasos del creador (v53: los
        // textos EXPLÍCITOS — antes el adivino por longitud elegía
        // SIEMPRE los del invitado y «Generando el código» jamás se veía).
        VeConnOverlay(
          visible: _overlayUp,
          mode: mode,
          title: 'Preparando tu sala',
          labels: kVeConnCreateSteps,
          steps: switch (_phase) {
            _ConnPhase.dialing => const [
              VeStep.done,
              VeStep.active,
              VeStep.wait,
            ],
            _ConnPhase.ok => const [VeStep.done, VeStep.done, VeStep.active],
            _ConnPhase.fail => const [VeStep.done, VeStep.fail, VeStep.wait],
            _ConnPhase.idle => const [VeStep.wait, VeStep.wait, VeStep.wait],
          },
          error: _phase == _ConnPhase.fail ? _error : null,
          onRetry: _phase == _ConnPhase.fail ? _attempt : null,
          onCancel: () {
            // v53: Cancelar corta de verdad (gen++) — el Future vivo no
            // mantiene la cortina clavada.
            _attemptGen++;
            ref.read(roomControllerProvider).leave();
            setState(() => _phase = _ConnPhase.idle);
          },
        ),
      ],
    );
  }

  Future<void> _attempt() async {
    if (_busy) return;
    final room = ref.read(roomControllerProvider);
    final gen = ++_attemptGen;
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = _ConnPhase.dialing;
      _error = null;
    });
    final err = await room.create(
      name: _nameCtrl.text,
      roomName: _roomCtrl.text,
      isPublic: _isPublic,
      mode: _mode,
      pin: _usePin ? _currentPin : '',
    );
    if (!mounted || gen != _attemptGen) return; // v53: intento ya cortado
    if (err == null) {
      setState(() => _phase = _ConnPhase.ok);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      showToast(
        context,
        'Sala creada — comparte el código',
        kind: ToastKind.ok,
      );
      context.go('/sala-viva');
      return;
    }
    // v53: el fallo vive EN la cortina — caja honesta con Reintentar.
    setState(() {
      _phase = _ConnPhase.fail;
      _error = err;
    });
  }
}

enum _ConnPhase { idle, dialing, ok, fail }

// ─── Piezas privadas de la pantalla ─────────────────────────────────────────

/// Campo de URL del servidor con SU controller (crear controllers en build
/// pierde el cursor en cada rebuild).
class _ServerUrlCreate extends StatefulWidget {
  const _ServerUrlCreate({required this.room});

  final RoomController room;

  @override
  State<_ServerUrlCreate> createState() => _ServerUrlCreateState();
}

class _ServerUrlCreateState extends State<_ServerUrlCreate> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.room.serverAddress);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return VeInput(
      controller: _ctrl,
      label: 'URL del servidor socket.io',
      placeholder: 'http://192.168.1.20:3000',
      keyboardType: TextInputType.url,
      onChanged: widget.room.setServerAddress,
      semantic: 'URL del servidor',
    );
  }
}

class _LabeledInput extends StatelessWidget {
  const _LabeledInput({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VeEyebrow(child: Text(label)),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _CreateModeLine extends StatelessWidget {
  const _CreateModeLine({required this.mode, required this.onTap});

  final RoomMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      button: true,
      label: 'Vía ${mode.label}. Toca para cambiar el modo',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            key: const Key('create-mode-line'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: scheme.muted,
              border: Border.all(color: scheme.border),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Text(
                  'Vía',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: scheme.mutedForeground,
                  ),
                ),
                const SizedBox(width: 9),
                Icon(
                  switch (mode) {
                    RoomMode.cerca => LucideIcons.radioTower,
                    RoomMode.wifi => LucideIcons.router,
                    RoomMode.bt => LucideIcons.bluetooth,
                    RoomMode.servidor => LucideIcons.server,
                  },
                  size: 15,
                  color: scheme.foreground,
                ),
                const SizedBox(width: 6),
                // Flexible: en el modo más largo («WiFi o Hotspot») el
                // nombre cede antes que empujar fuera (hallazgo del gate).
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      mode.label,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.foreground,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'toca para cambiar',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: scheme.mutedForeground,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  LucideIcons.chevronDown,
                  size: 16,
                  color: scheme.mutedForeground,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BtNoteCreate extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: scheme.muted,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.info, size: 15, color: scheme.mutedForeground),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              // v72 (GF-C20): «Ajustes del sistema» — gemelo del fix en
              // Unirme: «Ajustes» a secas apuntaba al tab de la APP, donde
              // no hay sección Bluetooth; el emparejamiento es del sistema.
              'Empareja los teléfonos en Ajustes del sistema → Bluetooth '
              'antes de crear la sala.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                height: 1.45,
                color: scheme.mutedForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interruptores del creador: sala pública + PIN de emojis con su vista
/// previa (aleatoria o manual, 3 o 4 — v39).
class _SwitchesCard extends StatelessWidget {
  const _SwitchesCard({
    required this.isPublic,
    required this.usePin,
    required this.pinLen,
    required this.pinManual,
    required this.manualPin,
    required this.previewPin,
    required this.onPublic,
    required this.onPin,
    required this.onPinLen,
    required this.onPinMode,
    required this.onManualPin,
    required this.onRegen,
  });

  final bool isPublic;
  final bool usePin;
  final int pinLen;
  final bool pinManual;
  final String manualPin;
  final String previewPin;
  final ValueChanged<bool> onPublic;
  final ValueChanged<bool> onPin;
  final ValueChanged<int> onPinLen;
  final ValueChanged<bool> onPinMode;
  final ValueChanged<String> onManualPin;
  final VoidCallback onRegen;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final shownPin = pinManual ? manualPin : previewPin;
    return Container(
      key: const Key('create-switches'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 6, 14, 14),
      decoration: BoxDecoration(
        color: scheme.card,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Sala pública ──
          _SwitchRow(
            icon: LucideIcons.eye,
            title: 'Sala pública',
            // v53 (terminología del dueño): escuchar es la palabra — el
            // «escaneo» es el QR, no la búsqueda de salas.
            desc: 'Aparece en Salas cercanas al escuchar',
            value: isPublic,
            onChanged: onPublic,
          ),
          Divider(height: 1, color: scheme.border),
          // ── PIN de emojis ──
          _SwitchRow(
            icon: LucideIcons.lock,
            title: 'Pedir PIN de emojis (opcional)',
            desc: 'Quien se une marca los emojis que le muestres en persona',
            value: usePin,
            onChanged: onPin,
          ),
          if (usePin) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Longitud (3 o 4) + generación (aleatoria o manual).
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final len in const [3, 4])
                        _LenChip(
                          label: '$len emojis',
                          selected: pinLen == len,
                          onTap: () => onPinLen(len),
                        ),
                      _LenChip(
                        label: pinManual ? 'Manual' : 'Aleatorio',
                        // v71 (GF-B21): el chip del modo nacía con
                        // selected: false FIJO — TalkBack oía «Manual,
                        // botón» sin saber que el modo manual ESTÁ activo
                        // (los chips de longitud 3/4 sí anuncian su
                        // selected). El chip refleja el modo vigente
                        // (molde VeChip selected, v45).
                        selected: true,
                        onTap: () => onPinMode(!pinManual),
                      ),
                      if (!pinManual)
                        VeIconBtn(
                          icon: LucideIcons.refreshCw,
                          size: 32,
                          iconSize: 14,
                          onTap: onRegen,
                          label: 'Generar otro PIN',
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // La vista previa: los emojis en sus casillas.
                  if (!pinManual) ...[
                    Row(
                      children: [
                        for (final e in shownPin.characters)
                          Container(
                            width: 42,
                            height: 42,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: scheme.muted,
                              border: Border.all(color: scheme.border),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              e,
                              style: const TextStyle(fontSize: 17),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Muéstralos en persona a quien se una; deberá marcarlos '
                      'para entrar.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        height: 1.4,
                        color: scheme.mutedForeground,
                      ),
                    ),
                  ] else
                    PinPickPad(
                      length: pinLen,
                      entered: manualPin,
                      onChanged: onManualPin,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.desc,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String desc;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    // v52 (prototipo del dueño · SwitchTile): TODA la fila enciende el
    // interruptor — tocar el título también cuenta (golpe 44 real).
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8, left: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: scheme.foreground),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.foreground,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      desc,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        height: 1.35,
                        color: scheme.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              VeToggle(value: value, onChanged: onChanged, label: title),
            ],
          ),
        ),
      ),
    );
  }
}

class _LenChip extends StatelessWidget {
  const _LenChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? scheme.foreground : scheme.muted,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            // v53 (golpe 44): la píldora VISUAL sigue en 32 pero viaja
            // centrada en una pista de 44 — igual que VeChip/VeIconBtn del
            // kit; las teclas del flujo de PIN tenían 32 reales.
            height: 44,
            child: Center(
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? scheme.background : scheme.foreground,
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
