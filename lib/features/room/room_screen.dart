/// ─── Sala en vivo · lobby RECONSTRUIDO (v39 · orden del dueño) ─────────────
/// El lobby se reescribe desde cero: las DOS intenciones — UNIRSE y CREAR —
/// son el protagonista y viven en paneles CLARAMENTE DIFERENCIADOS (no son
/// lo mismo y no se parecen):
///
/// · ÚNETE A UNA SALA — composición CENTRADA: las 8 celdas del código son
///   el héroe (escritura directa de teclado, avance automático), tu nombre
///   y el QR del anfitrión debajo. Nada de crear aquí.
/// · CREA TU SALA — FORMULARIO a la izquierda: anfitrión, nombre de la
///   sala, sala pública, PIN de emojis (longitud 3/4, aleatorio o manual)
///   y la búsqueda de salas existentes. Nada de unirse aquí.
///
/// Debajo, la configuración que comparten ambas: CÓMO SE CONECTAN (modos
/// P2P + servidor propio) y SALAS CERCANAS (escucha pública). El flujo de
/// invitación (QR externo, escáner, sala avistada) abre la hoja de unirse.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../room/room_controller.dart';
import '../../room/room_transport.dart';
import '../../services/deep_link.dart' show salaInviteRequest;
import '../../widgets/ui.dart';
import '../scanner/scanner_screen.dart';
import 'code_cells.dart';
import 'join_sheet.dart';
import 'pin_emoji.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';

class RoomScreen extends ConsumerStatefulWidget {
  const RoomScreen({super.key});

  @override
  ConsumerState<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends ConsumerState<RoomScreen> {
  late final TextEditingController _roomNameCtrl;
  late final TextEditingController _hostNameCtrl;
  String? _busyError;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    final room = ref.read(roomControllerProvider);
    _roomNameCtrl = TextEditingController(text: room.roomName);
    _hostNameCtrl = TextEditingController(text: room.myName);
    // Deep link (QR externo escaneado con la cámara): si hay invitación
    // pendiente, abre la hoja de unirse con el contexto de la sala.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final inv = salaInviteRequest
          .value; // v40 (COD-15): pendingInvite era un fallback muerto
      if (inv != null) {
        salaInviteRequest.value = null;
        showJoinSheet(context, invite: inv);
      }
    });
  }

  @override
  void dispose() {
    _roomNameCtrl.dispose();
    _hostNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() => _busyError = null);
    final err = await action();
    if (!mounted) return;
    if (err != null) {
      setState(() => _busyError = err);
      return;
    }
    // En sala: a la Lista (la entrada «Sala en vivo» lleva a la Sala Viva).
    if (ref.read(roomControllerProvider).connected) {
      showToast(
        context,
        'En sala · la lista se sincroniza',
        kind: ToastKind.ok,
      );
      context.go('/lista');
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final busy = room.status == RoomStatus.connecting || _creating;

    return PushScreen(
      title: 'Sala en vivo',
      subtitle: 'Sincroniza la lista P2P — sin internet, sin cuentas',
      child: VeEntry(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (room.connected) _EnSalaRow(room: room),
            if (_busyError != null || room.lastError != null) ...[
              _AvisoPlano(msg: _busyError ?? room.lastError!),
              const SizedBox(height: 10),
            ],
            if (busy && !_creating) ...[
              const _Conectando(),
              const SizedBox(height: 10),
            ],

            // ── 1 · CÓMO SE CONECTAN (v42: SUBE al principio) ──
            // El modo se elige ANTES de crear o unirse: abajo, el usuario
            // llegaba a la acción sin saber que el modo mandaba en el par.
            _ComoSeConectan(room: room),

            // ── 2 · LA DECISIÓN: dos paneles que JAMÁS se confunden ──
            // ÚNETE (centrado, código en celdas) · CREA (formulario).
            const SizedBox(height: 14),
            _UnirsePanel(busy: busy),
            const SizedBox(height: 14),
            _CrearPanel(
              roomNameCtrl: _roomNameCtrl,
              hostNameCtrl: _hostNameCtrl,
              busy: busy,
              creating: _creating,
              onRun: _run,
              onCreating: (v) => setState(() => _creating = v),
            ),
            if (room.mode == RoomMode.servidor) ...[
              const SizedBox(height: 10),
              const _SeccionServidor(),
            ],

            // ── 3 · SALAS CERCANAS (escucha en vivo de las públicas) ──
            const SizedBox(height: 12),
            _SalasCercanas(room: room, busy: busy),
          ],
        ),
      ),
    );
  }
}

/// ─── UNIRSE (v39): composición CENTRADA — el código es el héroe ────────────
/// 8 celdas de escritura directa + nombre + QR del anfitrión. El panel NO
/// sabe nada de crear salas: una intención, un panel.
class _UnirsePanel extends ConsumerStatefulWidget {
  const _UnirsePanel({required this.busy});

  final bool busy;

  @override
  ConsumerState<_UnirsePanel> createState() => _UnirsePanelState();
}

class _UnirsePanelState extends ConsumerState<_UnirsePanel> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  String _pin = '';
  bool _askPin = false;
  bool _pinError = false;
  String? _error;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: ref.read(roomControllerProvider).myName,
    );
    _codeCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  bool get _canTry =>
      !_connecting &&
      _nameCtrl.text.trim().isNotEmpty &&
      RoomProtocol.isValidCode(_codeCtrl.text) &&
      (!_askPin || isValidPin(_pin));

  Future<void> _connect() async {
    final room = ref.read(roomControllerProvider);
    FocusScope.of(context).unfocus();
    setState(() => _connecting = true);
    final err = await room.join(
      name: _nameCtrl.text,
      code: _codeCtrl.text,
      pin: _pin,
    );
    if (!mounted) return;
    setState(() => _connecting = false);
    if (err == null) return; // el router lleva a la Lista
    // PIN incorrecto: vuelve a pedirlo con el error a la vista.
    if (err.contains('PIN')) {
      setState(() {
        _error = err;
        _askPin = true;
        _pinError = true;
        _pin = '';
      });
      return;
    }
    setState(() => _error = err);
  }

  Future<void> _scanQr() async {
    final raw = await ScannerScreen.scan(context, qr: true);
    if (!mounted) return;
    if (raw == null || raw == '__manual__') return;
    final invite = SalaInvite.tryParse(raw);
    if (invite == null) {
      showToast(context, 'Ese QR no es de una sala', kind: ToastKind.warn);
      return;
    }
    await showJoinSheet(context, invite: invite);
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final scheme = context.ve.colorScheme;

    return KeyedSubtree(
      key: const Key('lobby-unirse'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: scheme.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            // Distintivo ÚNETE: icono en círculo + rótulo, TODO centrado.
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.muted,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                LucideIcons.logIn,
                size: 20,
                color: scheme.foreground,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'ÚNETE A UNA SALA',
              style: VeText.labelCaps(
                11,
                color: scheme.foreground,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tienes el código de 8 caracteres del anfitrión',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                height: 1.35,
                color: scheme.mutedForeground,
              ),
            ),
            const SizedBox(height: 16),
            // Tu nombre en la sala.
            VeInput(
              controller: _nameCtrl,
              placeholder: 'Tu nombre en la sala',
              onChanged: (_) => setState(() {}),
              semantic: 'Tu nombre en la sala',
            ),
            const SizedBox(height: 14),
            // EL HÉROE: las 8 celdas — teclado directo, avance automático.
            CodeCells(
              controller: _codeCtrl,
              autofocus: false,
              // v40 (VIS-15): el error de PIN marca el TECLADO de emojis,
              // no las celdas del código (que era CORRECTO: la sala respondió).
              error: false,
              onChanged: (_) => setState(() {}),
              semantic: 'Código de la sala, 8 caracteres',
            ),
            const SizedBox(height: 8),
            Text(
              'Escribe las 8 letras y números que te dio el anfitrión',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                color: scheme.mutedForeground,
              ),
            ),
            const SizedBox(height: 12),
            // PIN de emojis: aparece cuando la sala lo pide.
            if (_askPin) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'PIN DE EMOJIS',
                  style: VeText.labelCaps(
                    11,
                    color: scheme.mutedForeground,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              PinEmojiPad(
                entered: _pin,
                onChanged: (v) => setState(() {
                  _pin = v;
                  _pinError = false;
                }),
                error: _pinError,
              ),
              const SizedBox(height: 8),
            ],
            // Estado: conectando / error.
            if (_connecting) ...[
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
              const SizedBox(height: 10),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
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
              ),
            // Acción principal: UNA, a todo lo ancho.
            VeBtn(
              variant: VeBtnVariant.primary,
              size: VeBtnSize.lg,
              expands: true,
              icon: LucideIcons.logIn,
              enabled: _canTry && !widget.busy,
              onPressed: _canTry && !widget.busy ? _connect : null,
              child: Text('Unirme por ${room.modeLabel}'),
            ),
            const SizedBox(height: 8),
            // La otra puerta de entrada: el QR del anfitrión.
            VeBtn(
              variant: VeBtnVariant.ghost,
              size: VeBtnSize.sm,
              icon: LucideIcons.scanLine,
              enabled: !widget.busy && !_connecting,
              onPressed: _scanQr,
              child: const Text('Prefiero escanear el QR'),
            ),
          ],
        ),
      ),
    );
  }
}

/// ─── CREAR (v39): FORMULARIO — tu teléfono es la sala ──────────────────────
/// Anfitrión · nombre · pública · PIN (3/4, aleatorio o manual) · crear ·
/// buscar salas existentes. El panel NO sabe nada de unirse.
typedef _RoomAction = Future<void> Function(Future<String?> Function() action);

class _CrearPanel extends ConsumerStatefulWidget {
  const _CrearPanel({
    required this.roomNameCtrl,
    required this.hostNameCtrl,
    required this.busy,
    required this.creating,
    required this.onRun,
    required this.onCreating,
  });

  final TextEditingController roomNameCtrl;
  final TextEditingController hostNameCtrl;
  final bool busy;
  final bool creating;
  final _RoomAction onRun;
  final ValueChanged<bool> onCreating;

  @override
  ConsumerState<_CrearPanel> createState() => _CrearPanelState();
}

class _CrearPanelState extends ConsumerState<_CrearPanel> {
  late final TextEditingController _searchCtrl;

  /// El escaneo se arranca UNA vez por búsqueda: cada arranque limpia la
  /// lista y la repuebla; reiniciarlo en cada tecla dejaría la búsqueda
  /// en blanco siempre. Se resetea al vaciar el campo.
  bool _scanKicked = false;

  // ── PIN de emojis (v39): longitud (3 o 4) y modo (aleatorio o manual).
  int _pinLen = kPinMaxLength;
  bool _pinManual = false;
  String _manualPin = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Genera/renueva el PIN respetando la longitud elegida.
  void _regenPin() {
    ref.read(roomControllerProvider).setPin(generatePinEmoji(length: _pinLen));
    _manualPin = '';
  }

  /// Cambia la longitud: regenera (aleatorio) o pisa lo manual.
  /// v40 (COD-19): el PIN del controlador SIEMPRE queda sincronizado con
  /// la longitud del chip — nunca «chip de 3 · sala que exige PIN de 4».
  void _setPinLen(int len) {
    setState(() {
      _pinLen = len;
      _manualPin = '';
      if (ref.read(roomControllerProvider).hasPin) _regenPin();
    });
  }

  /// Modo manual: al completar la longitud, fija el PIN del controlador.
  void _onManualPin(String v) {
    setState(() => _manualPin = v);
    if (v.characters.length == _pinLen) {
      ref.read(roomControllerProvider).setPin(v);
    }
  }

  /// Nombre/código/anfitrión sin tildes ni mayúsculas: «mercado» encuentra
  /// «Mercado del barrio» y «ANITA» encuentra a «Anita».
  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n');

  List<RoomAd> get _matches {
    final q = _norm(_searchCtrl.text.trim());
    if (q.isEmpty) return const <RoomAd>[];
    return ref
        .read(roomControllerProvider)
        .foundRooms
        .where(
          (ad) =>
              _norm(ad.roomName).contains(q) ||
              ad.roomId.toLowerCase().contains(q) ||
              _norm(ad.hostName).contains(q),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final scheme = context.ve.colorScheme;
    final matches = _matches;
    return KeyedSubtree(
      // Ancla de tests: la búsqueda y sus resultados viven SOLO en el
      // panel CREAR.
      key: const Key('lobby-crear'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: scheme.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Distintivo CREA: encabezado de FORMULARIO, a la izquierda —
            // nada que ver con el panel centrado de ÚNETE.
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: scheme.foreground,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    LucideIcons.plus,
                    size: 18,
                    color: scheme.background,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CREA TU SALA',
                        style: VeText.labelCaps(
                          11,
                          color: scheme.foreground,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tu teléfono es la sala: comparte el código de 8 '
                        'caracteres.',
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
              ],
            ),
            const SizedBox(height: 14),
            VeInput(
              controller: widget.hostNameCtrl,
              placeholder: '¿Cómo te ven en la sala?',
              onChanged: room.setMyName,
              semantic: 'Tu nombre como anfitrión',
            ),
            const SizedBox(height: 8),
            VeInput(
              controller: widget.roomNameCtrl,
              placeholder: 'Nombre de la sala (opcional)',
              onChanged: room.setRoomName,
              semantic: 'Nombre de la sala',
            ),
            const SizedBox(height: 12),
            // Sala pública.
            _ToggleRow(
              label: 'Sala pública',
              sub: room.isPublic
                  ? 'Aparece en el escaneo de salas cercanas'
                  : 'Solo entra quien tenga el código',
              value: room.isPublic,
              onChanged: room.setPublic,
            ),
            const SizedBox(height: 10),
            // ── PIN de emojis (2FA opcional): el candado de la puerta.
            _ToggleRow(
              label: 'Pedir PIN de emojis (opcional)',
              sub: 'Quien se une marca los emojis que le muestres en persona',
              value: room.hasPin,
              onChanged: (v) {
                setState(() {
                  _manualPin = '';
                  if (v) {
                    room.setPin(
                      isValidPin(room.pinEmoji)
                          ? room.pinEmoji
                          : generatePinEmoji(length: _pinLen),
                    );
                  } else {
                    room.setPin('');
                  }
                });
              },
            ),
            if (room.hasPin) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LONGITUD',
                          style: VeText.labelCaps(
                            11,
                            color: scheme.mutedForeground,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final n in const [3, 4])
                              VeChip(
                                active: _pinLen == n,
                                onTap: () => _setPinLen(n),
                                child: Text('$n emojis'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GENERACIÓN',
                          style: VeText.labelCaps(
                            11,
                            color: scheme.mutedForeground,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            VeChip(
                              active: !_pinManual,
                              onTap: () {
                                setState(() => _pinManual = false);
                                _regenPin();
                              },
                              child: const Text('Aleatorio'),
                            ),
                            VeChip(
                              active: _pinManual,
                              onTap: () => setState(() {
                                _pinManual = true;
                                _manualPin = '';
                              }),
                              child: const Text('Elegir yo'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_pinManual) ...[
                PinPickPad(
                  length: _pinLen,
                  entered: _manualPin,
                  onChanged: _onManualPin,
                ),
                Text(
                  _manualPin.characters.length < _pinLen
                      ? 'Marca ${_pinLen - _manualPin.characters.length} '
                            '${_pinLen - _manualPin.characters.length == 1 ? 'emoji' : 'emojis'} más'
                      : 'PIN listo: muéstralo en persona a quien invites.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    height: 1.4,
                    color: scheme.mutedForeground,
                  ),
                ),
              ] else
                PinShowCard(pin: room.pinEmoji, onRegenerate: _regenPin),
            ],
            const SizedBox(height: 14),
            VeBtn(
              variant: VeBtnVariant.primary,
              size: VeBtnSize.lg,
              expands: true,
              icon: LucideIcons.plus,
              enabled: !widget.busy,
              onPressed: widget.busy
                  ? null
                  : () {
                      widget.onCreating(true);
                      widget
                          .onRun(
                            () => room.create(
                              name: widget.hostNameCtrl.text,
                              roomName: widget.roomNameCtrl.text,
                              isPublic: room.isPublic,
                              pin: room.pinEmoji,
                            ),
                          )
                          .whenComplete(() => widget.onCreating(false));
                    },
              child: Text('Crear por ${room.modeLabel}'),
            ),
            // ── Buscar sala: antes de crear una nueva, mira si ya existe.
            const SizedBox(height: 12),
            VeInput(
              controller: _searchCtrl,
              enabled: !widget.busy,
              placeholder: 'Buscar sala por nombre o código',
              semantic: 'Buscar sala',
              onChanged: (v) {
                setState(() {});
                // Escribir ya escucha: sin tocar el botón de Salas
                // cercanas, una sola vez por búsqueda.
                final hayTexto = v.trim().isNotEmpty;
                if (hayTexto &&
                    !_scanKicked &&
                    !room.scanning &&
                    !widget.busy) {
                  _scanKicked = true;
                  room.startScan();
                } else if (!hayTexto) {
                  _scanKicked = false;
                }
              },
            ),
            if (_searchCtrl.text.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              if (matches.isEmpty)
                Text(
                  room.scanning
                      ? 'Nada todavía. Las salas públicas van apareciendo '
                            'mientras escucha.'
                      : 'Sin salas con ese nombre ahora mismo. Puedes crearla '
                            'con el botón de arriba.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    height: 1.4,
                    color: scheme.mutedForeground,
                  ),
                )
              else
                VeGroup(
                  children: [
                    for (final ad in matches)
                      _RoomAdTile(
                        ad: ad,
                        busy: widget.busy,
                        onTap: () => showJoinSheet(
                          context,
                          invite: SalaInvite(
                            roomId: ad.roomId,
                            mode: ad.mode,
                            roomName: ad.roomName,
                            hostName: ad.hostName,
                          ),
                          ad: ad,
                        ),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Fila etiqueta + subtítulo + interruptor Ve (patrón Ajustes).
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.sub,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      label: label,
      toggled: value,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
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
          const SizedBox(width: 12),
          VeToggle(value: value, onChanged: onChanged, label: label),
        ],
      ),
    );
  }
}

/// Banner cuando YA hay sala activa: directo a la Sala Viva.
class _EnSalaRow extends StatelessWidget {
  const _EnSalaRow({required this.room});

  final RoomController room;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final title = room.roomName.isNotEmpty
        ? room.roomName
        : 'Sala ${room.code}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        // v46 (COD-B7): la card de sala activa empuja a la Sala Viva — botón.
        child: Semantics(
          button: true,
          label: title,
          child: InkWell(
            onTap: () => context.push('/sala-viva'),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  const VeBadge(
                    tone: VeTone.pos,
                    dot: true,
                    child: Text('En sala'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$title · ${room.visibleMembers.length} en la sala',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.foreground,
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 15,
                    color: scheme.mutedForeground,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Aviso plano (v25 «HOJA»): icono + texto en neg, sin fill ni borde.
class _AvisoPlano extends StatelessWidget {
  const _AvisoPlano({required this.msg});

  final String msg;

  @override
  Widget build(BuildContext context) {
    final sem = VeColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(LucideIcons.circleAlert, size: 15, color: sem.neg),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            msg,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: sem.neg,
            ),
          ),
        ),
      ],
    );
  }
}

/// Conectando… con cancelar (como el resto de la app, en Ve).
class _Conectando extends ConsumerWidget {
  const _Conectando();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(roomControllerProvider);
    final scheme = context.ve.colorScheme;
    return Row(
      children: [
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Conectando por ${live.modeLabel}…',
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
          onPressed: () => live.leave(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

/// CÓMO SE CONECTAN: un modo por fila — cada uno con SU tecnología; la
/// activa lleva el check a la derecha. Configuración COMPARTIDA por unirse
/// y crear (vive bajo los dos paneles).
class _ComoSeConectan extends StatelessWidget {
  const _ComoSeConectan({required this.room});

  final RoomController room;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CÓMO SE CONECTAN',
            style: VeText.labelCaps(11, color: scheme.mutedForeground),
          ),
          const SizedBox(height: 4),
          Text(
            'Tres modos sin internet y el servidor propio — cada uno con su '
            'tecnología.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              height: 1.4,
              color: scheme.mutedForeground,
            ),
          ),
          const SizedBox(height: 10),
          VeGroup(
            semantic: 'Modos de conexión',
            children: [
              for (final m in RoomMode.values)
                VeRow(
                  label: Text(m.label),
                  // tech·hint es LARGO (verificación visual 390: a 1 línea
                  // quedaba «Sin configurar…» «el Hot…»). 3 líneas
                  // explícitas: el texto completo cabe y respira.
                  sub: Text('${m.tech} · ${m.hint}'),
                  onTap: () => room.setMode(m),
                  // v47 (B-2): la fila del modo activo se anuncia selected.
                  selected: room.mode == m,
                  right: room.mode == m
                      ? Icon(
                          LucideIcons.check,
                          size: 15,
                          color: scheme.foreground,
                        )
                      : Icon(
                          switch (m) {
                            RoomMode.cerca => LucideIcons.radioTower,
                            RoomMode.wifi => LucideIcons.router,
                            RoomMode.bt => LucideIcons.bluetooth,
                            RoomMode.servidor => LucideIcons.server,
                          },
                          size: 15,
                          color: scheme.mutedForeground,
                        ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Fila de una sala avistada (escaneo o búsqueda): modo · nombre · código
/// y anfitrión. Tap → hoja de unirse prellenada (pregunta nombre y PIN).
class _RoomAdTile extends StatelessWidget {
  const _RoomAdTile({
    required this.ad,
    required this.busy,
    required this.onTap,
  });

  final RoomAd ad;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return VeRow(
      label: Text(ad.label),
      sub: Text('anfitrión ${ad.hostName}'),
      showChevron: true,
      semantic: 'Sala ${ad.label}',
      onTap: busy ? null : onTap,
      right: Icon(
        switch (ad.mode) {
          RoomMode.cerca => LucideIcons.radioTower,
          RoomMode.wifi => LucideIcons.router,
          RoomMode.bt => LucideIcons.bluetooth,
          RoomMode.servidor => LucideIcons.server,
        },
        size: 15,
        color: scheme.mutedForeground,
      ),
    );
  }
}

/// SALAS CERCANAS: sección propia de escucha — las públicas del modo
/// activo aparecen al tocar «Escuchar».
class _SalasCercanas extends ConsumerStatefulWidget {
  const _SalasCercanas({required this.room, required this.busy});

  final RoomController room;
  final bool busy;

  @override
  ConsumerState<_SalasCercanas> createState() => _SalasCercanasState();
}

class _SalasCercanasState extends ConsumerState<_SalasCercanas> {
  @override
  void dispose() {
    // Al salir del lobby, el escaneo muere (no gasta batería de regalo).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.room.stopScan();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final scheme = context.ve.colorScheme;
    return KeyedSubtree(
      key: const Key('lobby-cercanas'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: scheme.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'SALAS CERCANAS',
                    style: VeText.labelCaps(11, color: scheme.mutedForeground),
                  ),
                ),
                VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  icon: room.scanning
                      ? LucideIcons.circleStop
                      : LucideIcons.radar,
                  enabled: !widget.busy,
                  onPressed: widget.busy
                      ? null
                      : () =>
                            room.scanning ? room.stopScan() : room.startScan(),
                  child: Text(room.scanning ? 'Parar' : 'Escuchar'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Salas públicas por ${room.modeLabel}. ${room.mode.hint}',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                height: 1.4,
                color: scheme.mutedForeground,
              ),
            ),
            const SizedBox(height: 10),
            if (room.scanning && room.foundRooms.isEmpty)
              Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Buscando…',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      color: scheme.mutedForeground,
                    ),
                  ),
                ],
              )
            else if (!room.scanning && room.foundRooms.isEmpty)
              Text(
                'Toca «Escuchar» para ver las salas públicas cerca.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: scheme.mutedForeground,
                ),
              )
            else
              VeGroup(
                children: [
                  for (final ad in room.foundRooms)
                    _RoomAdTile(
                      ad: ad,
                      busy: widget.busy,
                      onTap: () => showJoinSheet(
                        context,
                        invite: SalaInvite(
                          roomId: ad.roomId,
                          mode: ad.mode,
                          roomName: ad.roomName,
                          hostName: ad.hostName,
                        ),
                        ad: ad,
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

/// ─── Servidor propio (v19 · devuelto por orden del dueño) ──────────────────
/// Config del relay socket.io del usuario: URL host:puerto, token opcional,
/// probar conexión y guía mínima del server.js de referencia. El modo NO se
/// elimina: quien tenga su servidor lo usa con o sin internet.
class _SeccionServidor extends ConsumerStatefulWidget {
  const _SeccionServidor();

  @override
  ConsumerState<_SeccionServidor> createState() => _SeccionServidorState();
}

class _SeccionServidorState extends ConsumerState<_SeccionServidor> {
  late final TextEditingController _addr;
  late final TextEditingController _token;
  String? _probeMsg;
  bool _probing = false;
  bool _guide = false;

  @override
  void initState() {
    super.initState();
    final room = ref.read(roomControllerProvider);
    _addr = TextEditingController(text: room.serverAddress);
    _token = TextEditingController(text: room.serverToken);
  }

  @override
  void dispose() {
    _addr.dispose();
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final ink = VeColors.of(context);
    final room = ref.watch(roomControllerProvider);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TU SERVIDOR (SOCKET.IO)',
            style: VeText.labelCaps(11, color: scheme.mutedForeground),
          ),
          const SizedBox(height: 4),
          Text(
            'El servidor solo TRANSPORTA: la lista, los roles y la '
            'verificación viven en el teléfono del anfitrión.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              height: 1.4,
              color: scheme.mutedForeground,
            ),
          ),
          const SizedBox(height: 10),
          VeInput(
            controller: _addr,
            placeholder: 'http://192.168.1.20:3000',
            keyboardType: TextInputType.url,
            onChanged: room.setServerAddress,
            semantic: 'URL del servidor',
          ),
          const SizedBox(height: 8),
          VeInput(
            controller: _token,
            placeholder: 'Token (opcional)',
            onChanged: room.setServerToken,
            semantic: 'Token del servidor',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              VeBtn(
                variant: VeBtnVariant.secondary,
                icon: _probing ? null : LucideIcons.plugZap,
                enabled: !_probing,
                onPressed: _probing
                    ? null
                    : () async {
                        setState(() => _probing = true);
                        final msg = await room.probeServer();
                        if (!mounted) return;
                        setState(() {
                          _probing = false;
                          _probeMsg = msg ?? 'Conexión OK';
                        });
                      },
                child: _probing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Probar conexión'),
              ),
              VeBtn(
                variant: VeBtnVariant.ghost,
                onPressed: () => setState(() => _guide = !_guide),
                child: Text(
                  _guide ? 'Ocultar guía' : '¿Cómo monto mi servidor?',
                ),
              ),
            ],
          ),
          if (_probeMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _probeMsg!,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _probeMsg == 'Conexión OK' ? ink.pos : ink.neg,
                ),
              ),
            ),
          if (_guide) ...[
            const SizedBox(height: 10),
            Text(
              '1. Instala Node.js o Bun y ejecuta: npm i socket.io\n'
              '2. Server mínimo: usa el del repo (server/lista-sync, relay '
              'lista-sync puro) o escribe uno que al recibir `create_room`/'
              '`join_room` meta el socket al room y responda '
              '{ok: true, id: socket.id}; reenvía `room_event` a los demás '
              'del room (añadiendo from: socket.id) y `room_event_to` solo '
              'al destino.\n'
              '3. Abre la URL aquí y prueba la conexión. También puedes usar '
              'el modo WiFi local con este teléfono como servidor.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                height: 1.5,
                color: scheme.mutedForeground,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
