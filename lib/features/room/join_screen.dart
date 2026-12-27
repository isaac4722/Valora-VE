/// ─── Unirse a una sala (v52 · prototipo visual «Sala en vivo») ────────────────
/// La puerta de ENTRADA con el flujo del prototipo: nombre + las 8 celdas del
/// código como HÉROE + la línea «Vía: [modo]» que abre la hoja de modos + la
/// barra inferior con la pista honesta y el botón ÚNICO.
///
/// Orden del dueño (v52): el ESCANEO de QR solo LLENA el contexto de la sala
/// (identidad · modo · IP) en esta pantalla — NUNCA entra automático ni abre
/// hojas extra; el código de 8 se escribe a mano y se pulsa «Unirme».
/// El deep link externo (cámara del sistema) cae aquí igual.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../room/room_controller.dart';
import '../../room/room_transport.dart'
    show RoomAd, RoomMode, RoomModeX, RoomProtocol, RoomStatus, SalaInvite;
import '../../services/deep_link.dart'
    show SalaInviteRequest, salaInviteRequest;
import '../../widgets/ui.dart';
import '../../features/scanner/scanner_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';

import 'code_cells.dart';
import 'connection_overlay.dart';
import 'pin_emoji.dart';

/// Payload de contexto para la ruta (QR · sala avistada · deep link).
class JoinContext {
  const JoinContext({this.invite, this.ad});

  final SalaInvite? invite;
  final RoomAd? ad;
}

class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key, this.ctx});

  /// Contexto de invitación (QR escaneado, sala avistada, deep link).
  final JoinContext? ctx;

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;

  /// Contexto de la sala (QR/deep link/avistada): solo LLENA — jamás conecta
  /// solo (orden del dueño v52).
  SalaInvite? _invite;
  RoomAd? _ad;
  String _pin = '';
  bool _askPin = false;
  bool _pinError = false;

  /// Máquina del overlay: idle (nada) · dialing (join en vuelo) · ok ·
  /// fail (caja de error + Reintentar — v53).
  _ConnPhase _phase = _ConnPhase.idle;
  String? _error;
  RoomMode? _modeOverride;

  /// v53: generación del intento en vuelo — un «Cancelar»/guardián corta
  /// y un `join()` tardío que responde después ya NO toca la UI (el
  /// overlay podía quedarse eterno justo en el caso que el guardián
  /// venía a curar: el transporte mudo jamás devolvía el Future).
  int _attemptGen = 0;

  /// v53: el status de la sala en la ÚLTIMA notificación — con un
  /// ChangeNotifierProvider prev y next son la MISMA instancia mutada,
  /// así que la transición connecting→disconnected se rastrea aquí.
  RoomStatus _lastRoomStatus = RoomStatus.disconnected;

  @override
  void initState() {
    super.initState();
    final room = ref.read(roomControllerProvider);
    _nameCtrl = TextEditingController(text: room.myName);
    _codeCtrl = TextEditingController();
    // v53 (P0): el padre ESCUCHA el código — las celdas escriben en el
    // controller y sin este listener «Unirme» no se habilitaba al teclear
    // (el estado solo se evaluaba en rebuilds ajenos).
    _codeCtrl.addListener(_onCodeChanged);
    _invite = widget.ctx?.invite;
    _ad = widget.ctx?.ad;
    _askPin = _invite?.hasPin ?? false;
    // v52: el deep link externo (QR con la cámara del sistema) cae AQUÍ —
    // llena el contexto y NADA más: ni auto-entrada ni hoja extra.
    _consume(salaInviteRequest.value);
    salaInviteRequest.addListener(_onDeepLink);
  }

  void _onCodeChanged() {
    // Cada tecla de las 8 celdas reevalúa _canTry/_hint/hasCode.
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    salaInviteRequest.removeListener(_onDeepLink);
    _codeCtrl.removeListener(_onCodeChanged);
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _onDeepLink() => _consume(salaInviteRequest.value);

  /// v54 (GF-A8): consume la invitación pendiente — una invitación
  /// EXPIRADA se limpia sin llenar el formulario (contexto fantasma).
  void _consume(SalaInviteRequest? req) {
    if (req == null) return;
    salaInviteRequest.value = null;
    if (req.expired) return;
    final inv = req.invite;
    setState(() {
      _invite = inv;
      _ad = null;
      if (inv.hasPin) {
        _askPin = true;
      }
    });
  }

  RoomMode get _mode =>
      _modeOverride ??
      _invite?.mode ??
      _ad?.mode ??
      ref.read(roomControllerProvider).mode;

  bool get _busy => _phase == _ConnPhase.dialing;

  /// El overlay vive mientras dialing O en fallo (la caja de error con
  /// Reintentar es parte de la cortina — v53).
  bool get _overlayUp =>
      _phase == _ConnPhase.dialing || _phase == _ConnPhase.fail;

  bool get _canTry =>
      !_busy &&
      _nameCtrl.text.trim().length >= 2 &&
      RoomProtocol.isValidCode(_codeCtrl.text) &&
      (!_askPin || isValidPin(_pin));

  String get _hint {
    if (_nameCtrl.text.trim().length < 2) {
      return 'Escribe tu nombre para continuar';
    }
    if (!RoomProtocol.isValidCode(_codeCtrl.text)) {
      return 'Completa el código de 8 caracteres';
    }
    if (_askPin && !isValidPin(_pin)) {
      // v54 (GF-B4): la pista no pierde el dato — «faltan» a secas no
      // decía cuántos llevabas ni cuántos son.
      return _pin.characters.isEmpty
          ? 'Marca el PIN de emojis (son 3 o 4)'
          : 'Marca el PIN de emojis (llevas ${_pin.characters.length} · son 3 o 4)';
    }
    return '';
  }

  Future<void> _scanQr() async {
    final raw = await ScannerScreen.scan(context, qr: true);
    if (!mounted || raw == null || raw == '__manual__') return;
    final invite = SalaInvite.tryParse(raw);
    if (invite == null) {
      showToast(context, 'Ese QR no es de una sala', kind: ToastKind.warn);
      return;
    }
    // v52 (orden del dueño): escanear SOLO LLENA el contexto — el código se
    // escribe a mano y «Unirme» lo conecta. Sin auto-entrada.
    setState(() {
      _invite = invite;
      _ad = null;
      if (invite.hasPin) _askPin = true;
    });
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
    final err = await room.join(
      name: _nameCtrl.text,
      code: _codeCtrl.text,
      pin: _pin,
      // La sala avistada lleva identidad + host/puerto/endpoint — viaja
      // COMPLETA (el controlador saca todo de ella).
      ad: _ad,
      // v40 (COD-1): la identidad pública del QR llega al join.
      roomId: _invite?.roomId,
      // v53 (P1): la VÍA elegida en esta pantalla MANDA — antes el botón
      // decía «Unirme por WiFi» y el dial salía por el modo del QR o del
      // hub (el override solo vivía en el rótulo).
      mode: _modeOverride ?? _invite?.mode ?? _ad?.mode,
      // v42 (M-11): la IP:puerto del QR/deep link evita el broadcast.
      host: _invite?.host.isNotEmpty == true ? _invite!.host : null,
      port: _invite?.port == 0 ? null : _invite?.port,
    );
    if (!mounted || gen != _attemptGen) return; // v53: intento ya cortado
    if (err == null) {
      // Éxito: a la Lista (la entrada «Sala en vivo» lleva a la Sala Viva).
      setState(() => _phase = _ConnPhase.ok);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      showToast(
        context,
        'En sala · la lista se sincroniza',
        kind: ToastKind.ok,
      );
      context.go('/lista');
      return;
    }
    // PIN incorrecto: vuelve a pedirlo con el error a la vista (v39) —
    // cortina abajo para tocar el pad de emojis.
    if (err.contains('PIN')) {
      setState(() {
        _phase = _ConnPhase.idle;
        _error = err;
        _askPin = true;
        _pinError = true;
        _pin = '';
      });
      return;
    }
    // v53: el resto de fallos vive EN el overlay (caja honesta con
    // «Reintentar» — la pieza del prototipo que nadie alcanzaba).
    setState(() {
      _phase = _ConnPhase.fail;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    // v53: si el GUARDIÁN del «conectando» corta (transporte mudo), el
    // controlador baja a disconnected pero el Future del join puede no
    // volver NUNCA — la pantalla se corta sola al oírlo y muestra el error
    // honesto con Reintentar (antes: cortina eterna de «Uniendo…»).
    ref.listen(roomControllerProvider, (_, next) {
      final was = _lastRoomStatus;
      _lastRoomStatus = next.status;
      if (_phase != _ConnPhase.dialing) return;
      if (was == RoomStatus.connecting &&
          next.status == RoomStatus.disconnected) {
        setState(() {
          _phase = _ConnPhase.fail;
          _error =
              next.lastError ?? 'La conexión se cortó. Vuelve a intentarlo.';
        });
      }
    });
    final scheme = context.ve.colorScheme;
    final mode = _mode;
    final inviteLabel = _invite?.roomName.isNotEmpty == true
        ? _invite!.roomName
        : (_ad?.label ?? '');

    return Stack(
      children: [
        PushScreen(
          title: 'Unirse a una sala',
          child: VeEntry(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      // ── Tu nombre ──
                      _NameField(
                        controller: _nameCtrl,
                        // v53 (P0): el padre reevalúa _canTry/_hint al
                        // teclear — antes onChanged era un no-op y el
                        // botón «Unirme» se quedaba gris para siempre.
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),

                      // ── El HÉROE: las 8 celdas del código ──
                      _CodeCard(
                        controller: _codeCtrl,
                        hasCode: _codeCtrl.text.isNotEmpty,
                        onClear: () {
                          setState(() => _codeCtrl.clear());
                        },
                      ),
                      const SizedBox(height: 14),

                      // ── Contexto de la invitación (QR/deep link/avistada):
                      // SOLO llena — el código sigue siendo a mano ──
                      if (_invite != null || _ad != null) ...[
                        _InviteContextChip(
                          label: inviteLabel,
                          host: _invite?.hostName ?? _ad?.hostName ?? '',
                          mode: mode,
                          onClear: () => setState(() {
                            _invite = null;
                            _ad = null;
                            // v53: quitar el contexto también suelta el
                            // requisito de PIN que traía — el pad se iba
                            // pero el botón seguía gris sin razón visible.
                            _askPin = false;
                            _pin = '';
                            _pinError = false;
                          }),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // ── Vía: la línea del modo (abre la hoja) ──
                      _ModeLine(
                        mode: mode,
                        onTap: () async {
                          final picked = await showModeSheetPicker(context);
                          if (picked != null && picked != mode) {
                            setState(() => _modeOverride = picked);
                          }
                        },
                      ),

                      // ── Extras por modo: URL del servidor · nota BT ──
                      if (mode == RoomMode.servidor) ...[
                        const SizedBox(height: 10),
                        _ServerUrlField(room: room),
                      ],
                      if (mode == RoomMode.bt) ...[
                        const SizedBox(height: 10),
                        _BtNote(),
                      ],

                      // ── PIN de emojis (si la sala lo pide) ──
                      if (_askPin) ...[
                        const SizedBox(height: 14),
                        VeEyebrow(child: const Text('PIN DE EMOJIS')),
                        const SizedBox(height: 8),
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

                      // ── La otra puerta: el QR del anfitrión ──
                      const SizedBox(height: 6),
                      Center(
                        child: VeBtn(
                          variant: VeBtnVariant.ghost,
                          size: VeBtnSize.sm,
                          icon: LucideIcons.scanLine,
                          enabled: !_busy,
                          onPressed: _busy ? null : _scanQr,
                          child: const Text('Prefiero escanear el QR'),
                        ),
                      ),

                      // ── Error a la vista (fuera del overlay) ──
                      // v53: con la cortina de fallo arriba, el error ya
                      // vive EN ella — pintarlo dos veces es ruido.
                      if (_error != null && _phase != _ConnPhase.fail) ...[
                        const SizedBox(height: 12),
                        _ErrorRow(msg: _error!),
                      ],
                    ],
                  ),
                ),
                // ── Barra inferior: pista honesta + botón ÚNICO ──
                // v62 (G1): persiste con el teclado — es la ÚNICA salida
                // (y para TalkBack el botón no se desmonta del foco).
                VeStickyBar(
                  persistWithKeyboard: true,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_hint.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Semantics(
                              // v62 (G5): la pista cambia al teclear —
                              // TalkBack la anuncia.
                              liveRegion: true,
                              child: Text(
                                _hint,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  color: scheme.mutedForeground,
                                ),
                              ),
                            ),
                          ),
                        VeBtn(
                          variant: VeBtnVariant.primary,
                          size: VeBtnSize.lg,
                          expands: true,
                          icon: LucideIcons.logIn,
                          enabled: _canTry,
                          onPressed: _canTry ? _attempt : null,
                          child: Text('Unirme por ${mode.label}'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        // v52: overlay de conexión (pasos honestos + reintentar).
        VeConnOverlay(
          visible: _overlayUp,
          mode: mode,
          title: inviteLabel.isNotEmpty
              ? 'Uniendo a «$inviteLabel»'
              : 'Buscando la sala',
          steps: switch (_phase) {
            _ConnPhase.dialing => const [
              VeStep.active,
              VeStep.wait,
              VeStep.wait,
            ],
            _ConnPhase.ok => const [VeStep.done, VeStep.done, VeStep.done],
            _ConnPhase.fail => const [VeStep.fail, VeStep.wait, VeStep.wait],
            _ConnPhase.idle => const [VeStep.wait, VeStep.wait, VeStep.wait],
          },
          error: _phase == _ConnPhase.fail ? _error : null,
          onRetry: _phase == _ConnPhase.fail ? _attempt : null,
          onCancel: () {
            // v53: Cancelar de VERDAD corta la cortina — antes solo
            // llamaba leave() y el Future vivo mantenía el overlay
            // clavado hasta que el transporte respondiera.
            _attemptGen++;
            ref.read(roomControllerProvider).leave();
            setState(() => _phase = _ConnPhase.idle);
          },
        ),
      ],
    );
  }
}

enum _ConnPhase { idle, dialing, ok, fail }

/// Abre la hoja de modos y devuelve el elegido (null = cerró sin elegir).
Future<RoomMode?> showModeSheetPicker(BuildContext context) async {
  return showModalBottomSheet<RoomMode>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // v63 (G-B4): la hoja iba a ras del borde físico — la última fila de
    // modo y la nota de seguridad quedaban bajo la zona de gesto (única
    // hoja viva fuera del chrome showVeSheet).
    useSafeArea: true,
    builder: (_) => const _ModeSheetPicker(),
  );
}

/// Puente: la hoja de modos del kit Ve envuelta en showModalBottomSheet para
/// poder DEVOLVER el modo elegido como valor del diálogo.
class _ModeSheetPicker extends StatelessWidget {
  const _ModeSheetPicker();

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: _ModeSheetBodyPublic(
          onChanged: (m) => Navigator.of(context).pop(m),
        ),
      ),
    );
  }
}

/// Cuerpo público de la hoja de modos (comparte filas con mode_sheet.dart).
class _ModeSheetBodyPublic extends StatelessWidget {
  const _ModeSheetBodyPublic({required this.onChanged});

  final ValueChanged<RoomMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        Text(
          'Modo de conexión',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: scheme.foreground,
          ),
        ),
        const SizedBox(height: 12),
        for (final m in RoomMode.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _ModeRowPublic(mode: m, onTap: () => onChanged(m)),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(LucideIcons.shieldCheck, size: 16, color: scheme.foreground),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'En Cerca, WiFi y Bluetooth los datos viajan directo entre '
                'teléfonos (P2P). Nada pasa por servidores ni requiere '
                'cuentas.',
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
      ],
    );
  }
}

class _ModeRowPublic extends StatelessWidget {
  const _ModeRowPublic({required this.mode, required this.onTap});

  final RoomMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      button: true,
      label: 'Modo ${mode.label}',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(color: scheme.border),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.muted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    switch (mode) {
                      RoomMode.cerca => LucideIcons.radioTower,
                      RoomMode.wifi => LucideIcons.router,
                      RoomMode.bt => LucideIcons.bluetooth,
                      RoomMode.servidor => LucideIcons.server,
                    },
                    size: 19,
                    color: scheme.foreground,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.label,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.foreground,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        mode.tech,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 11,
                          color: scheme.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        mode.hint,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          height: 1.4,
                          color: scheme.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 11),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 17,
                    color: scheme.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Piezas privadas de la pantalla ─────────────────────────────────────────

class _NameField extends StatelessWidget {
  const _NameField({required this.controller, this.onChanged});

  final TextEditingController controller;

  /// v53: el padre reacciona al texto (habilita «Unirme» al escribir).
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VeEyebrow(child: const Text('TU NOMBRE')),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 10, bottom: 12),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: scheme.muted,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: ValueListenableBuilder(
                  valueListenable: controller,
                  builder: (_, value, _) => Text(
                    value.text.trim().isEmpty
                        ? '?'
                        : value.text.trim().characters.first.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.foreground,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: VeInput(
                controller: controller,
                label: 'Tu nombre (comprador)',
                semantic: 'Tu nombre en la sala',
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    required this.controller,
    required this.hasCode,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasCode;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      key: const Key('join-code-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.card,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: VeEyebrow(child: Text('CÓDIGO DE LA SALA')),
              ),
              if (hasCode)
                VeIconBtn(
                  icon: LucideIcons.x,
                  size: 32,
                  iconSize: 15,
                  onTap: onClear,
                  label: 'Borrar código',
                )
              else
                Icon(LucideIcons.logIn, size: 17, color: scheme.primary),
            ],
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (_, _, _) => CodeCells(
              controller: controller,
              autofocus: false,
              error: false,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Escribe las 8 letras y números que te dio el anfitrión',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: scheme.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteContextChip extends StatelessWidget {
  const _InviteContextChip({
    required this.label,
    required this.host,
    required this.mode,
    required this.onClear,
  });

  final String label;
  final String host;
  final RoomMode mode;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      key: const Key('join-invite-context'),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.06),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.qrCode, size: 15, color: scheme.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label.isEmpty
                  ? 'Sala avistada cerca'
                  : (host.isEmpty ? 'Sala «$label»' : 'Sala «$label» de $host'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: scheme.foreground,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'vía ${mode.label}',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: scheme.mutedForeground,
            ),
          ),
          VeIconBtn(
            icon: LucideIcons.x,
            size: 32,
            iconSize: 14,
            onTap: onClear,
            label: 'Quitar el contexto de la sala',
          ),
        ],
      ),
    );
  }
}

class _ModeLine extends StatelessWidget {
  const _ModeLine({required this.mode, required this.onTap});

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
            key: const Key('join-mode-line'),
            // v71 (GF-B18): la fila entera es el golpe y medía ~38-41 px
            // (padding 11 + contenido 17-19) — bajo el piso 44 (§9). Molde
            // G9/v62: minHeight 44 + centroLeft — el visual no cambia.
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.centerLeft,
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

/// Campo de URL del servidor con SU controller (crear controllers en build
/// pierde el cursor en cada rebuild).
class _ServerUrlField extends StatefulWidget {
  const _ServerUrlField({required this.room});

  final RoomController room;

  @override
  State<_ServerUrlField> createState() => _ServerUrlFieldState();
}

class _ServerUrlFieldState extends State<_ServerUrlField> {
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

class _BtNote extends StatelessWidget {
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
              // v72 (GF-C20): «Ajustes del sistema» — la tarjeta decía
              // «Ajustes» a secas y apuntaba al tab de la APP, donde no hay
              // ninguna sección Bluetooth: el emparejamiento SPP es del
              // sistema Android y se sigue FUERA de la app.
              'Empareja primero los teléfonos en Ajustes del sistema → '
              'Bluetooth. Luego únete aquí.',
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

class _ErrorRow extends StatelessWidget {
  const _ErrorRow({required this.msg});

  final String msg;

  @override
  Widget build(BuildContext context) {
    final ink = VeColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(LucideIcons.circleAlert, size: 15, color: ink.neg),
        const SizedBox(width: 6),
        Expanded(
          // v61 (Goldfish): el error es dinámico — TalkBack lo anuncia.
          child: Semantics(
            liveRegion: true,
            child: Text(
              msg,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: ink.neg,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
