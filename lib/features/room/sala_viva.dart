/// ─── Sala Viva (v39 · v52: piel del prototipo «Sala en vivo») ────────────────
/// La sala EN VIVO con la composición del prototipo del dueño:
/// · LA SALA — el HÉROE del anfitrión: «CÓDIGO DE LA SALA» con copiar y
///   compartir, el código GRANDE «XXXX-XXXX», las chips de meta (pública ·
///   PIN), los emojis del PIN y el QR desplegable con su PNG. El invitado
///   ve «Conectado a la sala de» con el anfitrión y el código.
/// · PERSONAS — una fila por miembro con su rango; el propietario gobierna
///   desde la hoja por persona (rango · expulsar).
/// · LISTA COMPARTIDA — el sello «Sincronizado/Sincronizando…», el progreso
///   n/m, los renglones con checkbox y el alta rápida compartida.
/// · SALIR — una sola decisión al pie; el dueño con co-propietario ENTREGA
///   la sala al salir (no cae), sin él la cierra, el invitado solo sale.
///
/// Si la conexión se cae del todo, vuelve sola a la Lista — nunca un limbo.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme.dart';
import '../../room/room_controller.dart';
import '../../room/room_transport.dart';
import '../../widgets/ui.dart';
import '../../services/sharing.dart' show captureWidget, sharePng;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';
import 'package:valorave/core/models.dart';

const String kSalaVivaRoute = '/sala-viva';

class SalaVivaScreen extends ConsumerStatefulWidget {
  const SalaVivaScreen({super.key});

  @override
  ConsumerState<SalaVivaScreen> createState() => _SalaVivaScreenState();
}

class _SalaVivaScreenState extends ConsumerState<SalaVivaScreen> {
  RoomController? _watched;
  final _qrKey = GlobalKey();

  void _onRoomChanged() {
    if (!mounted) return;
    final room = _watched;
    if (room == null) return;
    // v70: solo el DESCONECTO real devuelve a la Lista. El ERROR ya no
    // rebota — se queda en la sala con el mensaje honesto y el
    // «Reintentar conexión» (nunca un limbo: siempre hay algo que leer
    // y qué hacer).
    if (room.status == RoomStatus.disconnected) {
      // La sala se cerró de verdad: vuelve a la Lista.
      // v71 (GF-A4): las hojas/diálogos abiertos (gobierno de persona,
      // Opciones, «¿Cerrar tu sala?», renombrar) montan en el root
      // navigator y `go()` no las toca — quedaban flotando sobre la Lista
      // con botones que actuaban sobre un controlador muerto (no-ops
      // silenciosos de kickMember/renameRoom). Se cierran ANTES de
      // navegar: en un desconecto real no hay nada que salvar.
      final nav = Navigator.of(context, rootNavigator: true);
      while (nav.canPop()) {
        nav.pop();
      }
      context.go('/lista');
    }
  }

  @override
  void initState() {
    super.initState();
    final room = ref.read(roomControllerProvider);
    // v70: sin sala SOLO si está desconectado — con un intento fallido
    // (error) la pantalla se abre y muestra el fallo + Reintentar.
    if (room.status == RoomStatus.disconnected) {
      // Sin sala: nada que ver aquí.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/lista');
      });
      return;
    }
    // La conexión puede caerse mientras estamos dentro.
    _watched = room;
    room.addListener(_onRoomChanged);
  }

  @override
  void dispose() {
    _watched?.removeListener(_onRoomChanged);
    super.dispose();
  }

  /// v39: la salida del PROPIETARIO no es cerrar — si hay co-propietario,
  /// la sala se ENTREGA y sigue viva. Sin co-propietario, se cierra para
  /// todos. El invitado solo sale.
  Future<void> _confirmLeave() async {
    final room = ref.read(roomControllerProvider);
    final isHostWithHeir = room.isHost && room.hasCoprop;
    final heir = room.firstCoprop;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          isHostWithHeir
              ? '¿Salir y entregar la sala?'
              : (room.isHost ? '¿Cerrar tu sala?' : '¿Salir de la sala?'),
        ),
        content: Text(
          isHostWithHeir
              ? '${heir?.name ?? 'El co-propietario'} se queda como '
                    'anfitrión y la sala sigue en vivo con todo lo '
                    'sincronizado.'
              : (room.isHost
                    ? 'Todos los invitados vuelven a su lista con lo '
                          'último sincronizado.'
                    : 'El anfitrión y el resto siguen en la sala.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Quedarme'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              isHostWithHeir
                  ? 'Entregar y salir'
                  : (room.isHost ? 'Cerrar sala' : 'Salir'),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // v54 (GF-A4): el anfitrión SIN co-propietario no «sale» — CIERRA la
    // sala (§6: cierre explícito para todos). leave() nunca difunde
    // room_closed y los invitados acababan leyendo «Se perdió al
    // anfitrión» tras una caída de socket (el diálogo ya decía
    // «¿Cerrar tu sala?»).
    final ctrl = ref.read(roomControllerProvider);
    // Goldfish final v54: closeRoom tiene guard interno (!canAdmin ||
    // !connected) — con el enlace ya caído sería un no-op silencioso; el
    // fallback leave() limpia igual (el cierre explícito ya no viaja).
    if (ctrl.isHost && !ctrl.hasCoprop && ctrl.connected) {
      await ctrl.closeRoom();
    } else {
      await ctrl.leave();
    }
    if (mounted) context.go('/lista');
  }

  Future<void> _renameDialog() async {
    final room = ref.read(roomControllerProvider);
    final c = TextEditingController(text: room.roomName);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Renombrar sala'),
        // v68 (GF-A1 · Goldfish): el dispose corre cuando la RUTA se
        // desmonta de verdad (VeDisposeOwner), no en el pop — antes se
        // disponía durante la animación de salida (molde _RecordEditDialog,
        // v67 GF-A2b).
        content: VeDisposeOwner(
          onDispose: c.dispose,
          child: TextField(
            controller: c,
            maxLength: 32,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Nombre de la sala',
              counterText: '',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(c.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await room.renameRoom(name);
    }
  }

  /// Menú de la sala (el «more» del prototipo): copiar · QR · renombrar ·
  /// salir.
  Future<void> _openMore() async {
    final room = ref.read(roomControllerProvider);
    await showVeSheet<void>(
      context: context,
      title: 'Opciones de la sala',
      builder: (_) => _MoreSheet(
        room: room,
        onRename: room.canAdmin ? _renameDialog : null,
        onLeave: _confirmLeave,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final members = room.visibleMembers;
    final title = room.roomName.isNotEmpty
        ? room.roomName
        : (room.code.isNotEmpty ? 'Sala ${room.code}' : 'Sala en vivo');

    return PushScreen(
      title: title,
      // v70: el subtítulo dice la VERDAD por estado — `!connected`
      // pintaba «Conectando…» también en error/desconectado.
      subtitle: switch (room.status) {
        RoomStatus.connected =>
          'En vivo · ${room.modeLabel} · ${members.length} '
              '${members.length == 1 ? 'persona' : 'personas'}',
        RoomStatus.connecting => 'Conectando por ${room.modeLabel}…',
        // v71 (GF-B20): el subtítulo vive en el FittedBox(maxLines: 1) de
        // la cabecera — un lastError largo («El código no corresponde…»)
        // se escalaba a ~5 px ilegible para caber en una línea. El mensaje
        // completo ya vive en el _AvisoPlano del cuerpo (liveRegion); el
        // subtítulo nombra el ESTADO y el detalle queda a la vista.
        RoomStatus.error => 'Error de conexión',
        RoomStatus.disconnected => 'Desconectado',
      },
      action: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: VeIconBtn(
          icon: LucideIcons.moreHorizontal,
          size: 40,
          iconSize: 18,
          onTap: _openMore,
          label: 'Opciones de la sala',
        ),
      ),
      child: VeEntry(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (room.lastError != null) _AvisoPlano(msg: room.lastError!),
            // v70: el carrusel «Conectando…» SOLO durante la conexión REAL —
            // `!connected` lo mantenía pintado en error/desconectado y la
            // pantalla mentía sobre el estado de la sala.
            if (room.status == RoomStatus.connecting) ...[
              const _Conectando(),
              const SizedBox(height: 12),
            ],
            // v70: el error es honesto y ACCIONABLE — mensaje + reintentar
            // sin re-tipear nada (el hub ya no cuelga, pero si algo falla
            // se ve y se repite).
            if (room.status == RoomStatus.error) ...[
              if (room.lastError == null)
                const _AvisoPlano(msg: 'No se pudo conectar'),
              if (room.canRetryLastJoin) ...[
                const SizedBox(height: 4),
                VeBtn(
                  variant: VeBtnVariant.secondary,
                  icon: LucideIcons.refreshCw,
                  onPressed: () =>
                      ref.read(roomControllerProvider).retryLastJoin(),
                  child: const Text('Reintentar conexión'),
                ),
              ],
              const SizedBox(height: 12),
            ],
            if (room.isViewer) const _AvisoVisualizador(),

            // ── LA SALA: el héroe del código (o del anfitrión) ─────────
            room.isHost
                ? _HostHero(room: room, qrKey: _qrKey)
                : _GuestHero(room: room),

            const SizedBox(height: 14),

            // ── PERSONAS: rangos y gobierno del propietario ─────────────
            _PersonasCard(room: room, members: members),

            const SizedBox(height: 14),

            // ── LISTA COMPARTIDA: progreso + renglones + alta rápida ────
            _ListaCompartida(room: room),

            const SizedBox(height: 14),

            // ── SALIR: UNA decisión, UN botón ──────────────────────────
            if (room.isHost && room.hasCoprop) ...[
              Row(
                children: [
                  Icon(
                    LucideIcons.info,
                    size: 13,
                    color: context.ve.colorScheme.mutedForeground,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Al salir, ${room.firstCoprop?.name ?? 'el co-propietario'} '
                      'queda como anfitrión y la sala sigue en vivo.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        height: 1.4,
                        color: context.ve.colorScheme.mutedForeground,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              VeBtn(
                variant: VeBtnVariant.secondary,
                size: VeBtnSize.lg,
                expands: true,
                icon: LucideIcons.keyRound,
                onPressed: _confirmLeave,
                child: const Text('Entregar la sala y salir'),
              ),
            ] else
              VeBtn(
                variant: VeBtnVariant.danger,
                size: VeBtnSize.lg,
                expands: true,
                icon: LucideIcons.doorOpen,
                onPressed: _confirmLeave,
                child: Text(room.isHost ? 'Cerrar sala' : 'Salir de la sala'),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── HÉROE DEL ANFITRIÓN: el código de la sala ──────────────────────────────

class _HostHero extends StatelessWidget {
  const _HostHero({required this.room, required this.qrKey});

  final RoomController room;
  final GlobalKey qrKey;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      key: const Key('sala-heroe-host'),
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
              _CopyBtn(get: () => room.code),
            ],
          ),
          const SizedBox(height: 10),
          // El código GRANDE en dos bloques con su raya.
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Text(
                    room.code.length >= 4 ? room.code.substring(0, 4) : '—',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                      color: scheme.foreground,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      '–',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: scheme.mutedForeground,
                      ),
                    ),
                  ),
                  Text(
                    room.code.length >= 8 ? room.code.substring(4) : '—',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                      color: scheme.foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 11),
          // Meta de la sala: pública/privada · PIN.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              VeChip(
                icon: room.isPublic ? LucideIcons.eye : LucideIcons.eyeOff,
                active: room.isPublic,
                child: Text(
                  // v53 (terminología del dueño): la palabra es ESCUCHAR.
                  room.isPublic
                      ? 'Pública · visible al escuchar'
                      : 'Privada · solo con código',
                ),
              ),
              VeChip(
                icon: LucideIcons.lock,
                active: room.hasPin,
                child: Text(room.hasPin ? 'PIN de emojis' : 'Sin PIN'),
              ),
            ],
          ),
          // El PIN a la vista de quien YA está dentro.
          if (room.hasPin) ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Text(
                  'Muéstraselo en persona:',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.mutedForeground,
                  ),
                ),
                const SizedBox(width: 8),
                for (final e in room.pinEmoji.characters)
                  Container(
                    width: 38,
                    height: 38,
                    margin: const EdgeInsets.only(right: 7),
                    decoration: BoxDecoration(
                      color: scheme.muted,
                      border: Border.all(color: scheme.border),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Text(e, style: const TextStyle(fontSize: 17)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          _QrSection(room: room, qrKey: qrKey),
          // Nota LAN: en los modos sin internet, este teléfono ES la sala.
          if (room.lanAddress.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.wifi, size: 13, color: scheme.mutedForeground),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Este teléfono es la sala: comparte la red y entra desde '
                    '${room.lanAddress}.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      height: 1.45,
                      color: scheme.mutedForeground,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Botón de copiar con su confirmación visual (check 1,2 s).
class _CopyBtn extends StatefulWidget {
  const _CopyBtn({required this.get});

  final String Function() get;

  @override
  State<_CopyBtn> createState() => _CopyBtnState();
}

class _CopyBtnState extends State<_CopyBtn> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return VeIconBtn(
      icon: _done ? LucideIcons.check : LucideIcons.copy,
      size: 36,
      iconSize: 16,
      onTap: () {
        Clipboard.setData(ClipboardData(text: widget.get()));
        showToast(context, 'Copiado', kind: ToastKind.ok);
        setState(() => _done = true);
        Future<void>.delayed(const Duration(milliseconds: 1200)).then((_) {
          if (mounted) setState(() => _done = false);
        });
      },
      label: 'Copiar',
    );
  }
}

/// QR desplegable del héroe: la fila que lo abre/cierra + el tile + PNG.
class _QrSection extends StatefulWidget {
  const _QrSection({required this.room, required this.qrKey});

  final RoomController room;
  final GlobalKey qrKey;

  @override
  State<_QrSection> createState() => _QrSectionState();
}

class _QrSectionState extends State<_QrSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final room = widget.room;
    return Column(
      children: [
        Semantics(
          button: true,
          label: _open ? 'Ocultar el QR' : 'Mostrar el QR para unirse',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _open = !_open),
              borderRadius: BorderRadius.circular(12),
              // v71 (GF-B18): la fila entera es el golpe y medía ~39 px
              // (padding 11 + contenido 17-19) — bajo el piso 44 del
              // producto (§9). Molde G9/v62 (GF-B4/B5 v67): minHeight 44
              // + centro — el visual no cambia, el golpe sube.
              child: Container(
                alignment: Alignment.centerLeft,
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 11,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.qrCode,
                        size: 17,
                        color: scheme.mutedForeground,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _open ? 'Ocultar el QR' : 'Mostrar el QR para unirse',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.foreground,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _open ? .5 : 0,
                        duration: const Duration(milliseconds: 200),
                        curve: kEaseVe,
                        child: Icon(
                          LucideIcons.chevronDown,
                          size: 16,
                          color: scheme.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 300),
          curve: kEaseVe,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Column(
                  children: [
                    const SizedBox(height: 4),
                    if (room.roomId.isNotEmpty)
                      Semantics(
                        label: 'Código QR para invitar a la sala',
                        image: true,
                        child: RepaintBoundary(
                          key: widget.qrKey,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              // v40 (VIS-2): el tile SIEMPRE claro — el QR
                              // viaja con módulos oscuros sobre superficie
                              // clara en ambos brillos.
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.white
                                  : scheme.muted,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: QrImageView(
                              // v36/F12: el QR NO lleva el código. Solo la
                              // identidad pública (roomId), nombre,
                              // anfitrión, modo y si pide PIN.
                              data:
                                  'valorave://sala?r=${Uri.encodeComponent(room.roomId)}'
                                  '&n=${Uri.encodeComponent(room.roomName)}'
                                  '&h=${Uri.encodeComponent(room.myName)}'
                                  '&m=${room.mode.id}'
                                  '&p=${room.hasPin ? 1 : 0}'
                                  '&a=${Uri.encodeComponent(room.lanAddress)}',
                              version: QrVersions.auto,
                              size: 196,
                              backgroundColor: Colors.transparent,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 9),
                    Text(
                      'Escanéalo desde «Unirme → Prefiero escanear el QR» · '
                      'funciona sin internet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: scheme.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: VeBtn(
                        variant: VeBtnVariant.secondary,
                        size: VeBtnSize.sm,
                        icon: LucideIcons.download,
                        onPressed: () async {
                          final png = await captureWidget(
                            widget.qrKey,
                            targetWidth: 1080,
                          );
                          if (png is Uint8List && context.mounted) {
                            await sharePng(png, 'sala-${room.code}.png');
                          }
                        },
                        child: const Text('Guardar PNG'),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

// ─── HÉROE DEL INVITADO: a la sala de quién ─────────────────────────────────

class _GuestHero extends StatelessWidget {
  const _GuestHero({required this.room});

  final RoomController room;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final host = room.visibleMembers.where((m) => m.id == 'host').firstOrNull;
    final hostName = host?.name.isNotEmpty == true ? host!.name : 'Anfitrión';
    return Container(
      key: const Key('sala-heroe-invitado'),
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
          const VeEyebrow(child: Text('CONECTADO A LA SALA DE')),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.muted,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  hostName.characters.first.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.foreground,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hostName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.foreground,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Anfitrión · ${room.modeLabel}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: scheme.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // El código en mono, para tenerlo a mano.
              // v70: el pill SOLO con código — vacío dibujaba una pastilla
              // hueca junto a «Anfitrión» (bug Cerca: welcome sin código).
              if (room.code.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.muted,
                    border: Border.all(color: scheme.border),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    room.code,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      letterSpacing: 0.6,
                      color: scheme.foreground,
                    ),
                  ),
                ),
            ],
          ),
          if (room.code.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: _CopyBtn(get: () => room.code),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── PERSONAS: rangos + gobierno del propietario ────────────────────────────

class _PersonasCard extends StatelessWidget {
  const _PersonasCard({required this.room, required this.members});

  final RoomController room;
  final List<RoomMember> members;

  Future<void> _openGobierno(BuildContext context, RoomMember m) {
    return showVeSheet<void>(
      context: context,
      title: m.name,
      builder: (_) => _HojaGobierno(room: room, m: m),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      key: const Key('sala-personas'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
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
              const Expanded(child: VeEyebrow(child: Text('PERSONAS'))),
              VeChip(icon: LucideIcons.users, child: Text('${members.length}')),
            ],
          ),
          for (final m in members)
            _FilaMiembro(
              room: room,
              m: m,
              isMe: m.id == room.myId,
              onOpen: () => _openGobierno(context, m),
            ),
        ],
      ),
    );
  }
}

class _FilaMiembro extends StatelessWidget {
  const _FilaMiembro({
    required this.room,
    required this.m,
    required this.isMe,
    required this.onOpen,
  });

  final RoomController room;
  final RoomMember m;
  final bool isMe;
  final VoidCallback onOpen;

  static const _roleLabel = {
    'host': 'Anfitrión',
    'coprop': 'Co-propietario',
    'editor': 'Editor',
    'viewer': 'Visualizador',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final isHostRow = m.id == 'host';
    // El propietario gobierna a los demás; a sí mismo y al anfitrión no.
    final canManage = room.canAdmin && !isHostRow && m.id != room.myId;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        button: canManage,
        label: canManage ? 'Abrir el gobierno de ${m.name}' : m.name,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: canManage ? onOpen : null,
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: scheme.muted,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  m.name.isEmpty ? '?' : m.name.characters.first.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.foreground,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              m.name,
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: scheme.foreground,
                              ),
                            ),
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 6),
                          _MiniChip(label: 'Tú', scheme: scheme),
                        ],
                        if (isHostRow) ...[
                          const SizedBox(width: 6),
                          _MiniChip(
                            label: 'Anfitrión',
                            scheme: scheme,
                            solid: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      m.typing ? 'escribe…' : (_roleLabel[m.role] ?? 'Editor'),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontStyle: m.typing ? FontStyle.italic : null,
                        color: scheme.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              if (canManage)
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: scheme.mutedForeground,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mini chip «Tú»/«Anfitrión» (el lenguaje del prototipo).
class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.scheme,
    this.solid = false,
  });

  final String label;
  final VeScheme scheme;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: solid ? scheme.foreground : scheme.muted,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: solid ? scheme.background : scheme.foreground,
        ),
      ),
    );
  }
}

/// Hoja de gobierno de UNA persona (v39): rango (editor · visualizador ·
/// co-propietario) o expulsión. Solo la abre el propietario.
class _HojaGobierno extends StatelessWidget {
  const _HojaGobierno({required this.room, required this.m});

  final RoomController room;
  final RoomMember m;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'RANGO EN LA SALA',
          style: VeText.labelCaps(
            11,
            color: scheme.mutedForeground,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'El rango dice qué puede tocar. El co-propietario es el segundo '
          'al mando: lleva la sala si te desconectas.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            height: 1.4,
            color: scheme.mutedForeground,
          ),
        ),
        const SizedBox(height: 10),
        VeGroup(
          children: [
            _OpcionRango(
              icono: LucideIcons.penLine,
              titulo: 'Editor',
              sub: 'Agrega, marca y edita la lista',
              activo: m.role == 'editor',
              onTap: () {
                room.setMemberRole(m.id, 'editor');
                Navigator.of(context).pop();
              },
            ),
            _OpcionRango(
              icono: LucideIcons.eye,
              titulo: 'Visualizador',
              sub: 'Solo ve la lista en vivo',
              activo: m.role == 'viewer',
              onTap: () {
                room.setMemberRole(m.id, 'viewer');
                Navigator.of(context).pop();
              },
            ),
            _OpcionRango(
              icono: LucideIcons.shieldCheck,
              titulo: 'Co-propietario',
              sub: 'Edita y hereda la sala si te desconectas',
              activo: m.role == 'coprop',
              onTap: () {
                room.setMemberRole(m.id, 'coprop');
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Expulsión: solo sale esta persona; el resto sigue.
        SizedBox(
          width: double.infinity,
          child: VeBtn(
            variant: VeBtnVariant.danger,
            icon: LucideIcons.userMinus,
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: Text('¿Expulsar a ${m.name}?'),
                  content: const Text(
                    'Solo sale esta persona; el resto de la sala sigue.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Expulsar'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await room.kickMember(m.id);
                if (context.mounted) Navigator.of(context).pop();
              }
            },
            child: const Text('Expulsar de la sala'),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(LucideIcons.info, size: 12, color: scheme.mutedForeground),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'La expulsión es inmediata; ${m.name} puede volver a unirse '
                'con el código y el PIN.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  height: 1.35,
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

/// Opción de rango dentro de la hoja de gobierno.
class _OpcionRango extends StatelessWidget {
  const _OpcionRango({
    required this.icono,
    required this.titulo,
    required this.sub,
    required this.activo,
    required this.onTap,
  });

  final IconData icono;
  final String titulo;
  final String sub;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return VeRow(
      label: Text(titulo),
      sub: Text(sub),
      showChevron: false,
      semantic: 'Rango $titulo',
      onTap: onTap,
      // v47 (B-2): la fila-radio anuncia su estado activo.
      selected: activo,
      right: activo
          ? Icon(LucideIcons.check, size: 16, color: scheme.foreground)
          : Icon(icono, size: 15, color: scheme.mutedForeground),
    );
  }
}

// ─── LISTA COMPARTIDA: sello · progreso · renglones · alta rápida ────────────

class _ListaCompartida extends ConsumerStatefulWidget {
  const _ListaCompartida({required this.room});

  final RoomController room;

  @override
  ConsumerState<_ListaCompartida> createState() => _ListaCompartidaState();
}

class _ListaCompartidaState extends ConsumerState<_ListaCompartida> {
  final _addCtrl = TextEditingController();

  @override
  void dispose() {
    _addCtrl.dispose();
    super.dispose();
  }

  /// v71 (GF-A5): el enlace está caído (error o guardián) o la sala está
  /// aún conectando — las mutaciones son LOCALES. Para el invitado, al
  /// reconectar/cuajar la sala vuelve a la lista del anfitrión (§6: el que
  /// se une pierde su lista previa); para el ANFITRIÓN no hay pérdida (su
  /// lista es la autoridad — matiz del Goldfish FINAL). No se bloquea: se
  /// AVISA — honesto y accionable.
  /// v72 (GF-A11): la cláusula es POR ESTADO y POR ROL — durante
  /// `connecting` el enlace NO está caído y el mensaje antiguo mentía justo
  /// en el estado que la v70 hizo honesto de primera clase: para el
  /// invitado el matiz cierto es que al cuajar la sala vuelve a la lista
  /// del anfitrión; para el ANFITRIÓN en connecting no hay cláusula (su
  /// lista es la autoridad y se difunde al conectar: no hay pérdida que
  /// decir).
  String? _clausulaEnlace(RoomController room) {
    final invitado = !room.isHost;
    if (room.status == RoomStatus.connecting) {
      return invitado
          ? 'Conectando…: tus cambios por ahora son locales — al conectar '
                'la sala vuelve a la lista del anfitrión'
          : null;
    }
    return invitado
        ? 'El enlace está caído: tus cambios son locales y al reconectar '
              'la sala vuelve a la lista del anfitrión'
        : 'El enlace está caído: tus cambios son locales';
  }

  /// v72 (GF-A11): dice la cláusula de estado (toast warn) cuando existe —
  /// el caller decide dónde; la alta rápida la FUSIONA con su confirmación.
  void _decirClausula(String? clausula) {
    if (clausula != null) {
      showToast(context, clausula, kind: ToastKind.warn);
    }
  }

  /// v71 (GF-A5): la puerta ÚNICA de mutación de la lista compartida —
  /// el visualizador no muta; sin enlace conectado AVISA y deja el cambio
  /// local. Devuelve (bloquea, cláusula): bloquea SOLO el visualizador
  /// conectado; la cláusula (null = mutación limpia) es la advertencia de
  /// estado que el caller DEBE decir. v72 (GF-A11): como recordatorio —
  /// dos SnackBars seguidos NO funcionan (el hideCurrentSnackBar del
  /// segundo borra el aviso antes de leerse).
  (bool, String?) _puertaMutacion(RoomController room) {
    if (room.connected && room.isViewer) {
      return (
        true,
        'Eres visualizador: puedes VER la lista, pero no modificarla',
      );
    }
    if (!room.connected && room.status != RoomStatus.disconnected) {
      return (false, _clausulaEnlace(room));
    }
    return (false, null);
  }

  void _quickAdd() {
    final room = ref.read(roomControllerProvider);
    final (bloquea, clausula) = _puertaMutacion(room);
    if (bloquea) {
      _decirClausula(clausula);
      return;
    }
    final name = _addCtrl.text.trim();
    if (name.isEmpty) return;
    HapticFeedback.lightImpact();
    ref
        .read(appStoreProvider)
        .addToCart(
          CartItem(id: '', name: name, quantity: 1, price: 0, currency: 'USD'),
        );
    _addCtrl.clear();
    // v72 (GF-A11): con cláusula de estado, UN SOLO toast la fusiona con
    // la confirmación — antes el toast de éxito reemplazaba al aviso
    // (hideCurrentSnackBar) y la advertencia era invisible en el alta
    // rápida. Sin cláusula, la confirmación de siempre.
    showToast(
      context,
      clausula == null
          ? '«$name» en la lista · ponle precio en la Lista'
          : '$clausula · «$name» en la lista',
      kind: clausula == null ? ToastKind.ok : ToastKind.warn,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(appStoreProvider);
    final scheme = context.ve.colorScheme;
    final ink = VeColors.of(context);
    final items = store.cart;
    final done = items.where((i) => i.checked).length;
    final room = widget.room;
    // v53: el sello dice la VERDAD — sincronizando cuando el enlace no
    // está conectado; verde solo cuando todo fluye (antes pintaba
    // «Sincronizado» fijo con el enlace caído). v55: sin outbox — la cola
    // offline se retiró; el sello solo mira el enlace.
    // v70: el sello también dice la verdad por estado — «Sincronizando…»
    // SOLO mientras conecta; con el enlace caído (error/desconectado)
    // dice «Enlace caído» en neg. Antes `!connected` mantenía el ámbar
    // eterno aunque la conexión ya hubiese muerto.
    final syncing = room.status == RoomStatus.connecting;
    final linkDown =
        room.status == RoomStatus.error ||
        room.status == RoomStatus.disconnected;

    return Container(
      key: const Key('sala-lista'),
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
              const Expanded(child: VeEyebrow(child: Text('LISTA COMPARTIDA'))),
              // Sello de sincronía: verde con check cuando fluye · ámbar
              // «Sincronizando…» mientras el enlace está caído.
              Semantics(
                label: linkDown
                    ? 'Enlace caído'
                    : syncing
                    ? 'Sincronizando la lista'
                    : 'Lista sincronizada',
                // v62 (G5): el sello cambia (Sincronizado ↔ Sincronizando…)
                // — TalkBack lo anuncia (patrón B5 de v61).
                liveRegion: true,
                child: Row(
                  children: [
                    Icon(
                      linkDown
                          ? LucideIcons.triangleAlert
                          : syncing
                          ? LucideIcons.cloudUpload
                          : LucideIcons.check,
                      size: 13,
                      color: linkDown
                          ? ink.neg
                          : syncing
                          ? ink.warn
                          : ink.pos,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      linkDown
                          ? 'Enlace caído'
                          : syncing
                          ? 'Sincronizando…'
                          : 'Sincronizado',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: linkDown
                            ? ink.neg
                            : syncing
                            ? ink.warn
                            : ink.pos,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '$done/${items.length}',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    color: scheme.mutedForeground,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: items.isEmpty ? 0 : done / items.length,
                      minHeight: 3,
                      backgroundColor: scheme.muted,
                      color: scheme.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ],
          // Los renglones compartidos.
          for (final item in items)
            _SalaItemRow(
              item: item,
              viewOnly: room.connected && room.isViewer,
              // v71 (GF-A5): la puerta única — visualizador no muta; con
              // el enlace caído/conectando avisa (los cambios son locales
              // y la sala vuelve a la lista del anfitrión — v72 GF-A11).
              onChecked: (v) {
                final (bloquea, clausula) = _puertaMutacion(room);
                if (bloquea) {
                  _decirClausula(clausula);
                  return;
                }
                _decirClausula(clausula);
                ref
                    .read(appStoreProvider)
                    .updateCartItem(
                      item.id,
                      item.copyWith(
                        checked: v,
                        checkedBy: v ? (room.myName) : null,
                        clearCheckedBy: !v,
                      ),
                    );
              },
              onRemove: () {
                final (bloquea, clausula) = _puertaMutacion(room);
                if (bloquea) {
                  _decirClausula(clausula);
                  return;
                }
                _decirClausula(clausula);
                ref.read(appStoreProvider).removeFromCart(item.id);
              },
            ),
          const SizedBox(height: 6),
          // Alta rápida compartida: nombre → la lista de TODOS.
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: VeInput(
                  controller: _addCtrl,
                  // v65 (GF-A4): el nombre viaja a la sala — el protocolo
                  // rechaza > 200 (sanitizeItem); el tope vive en el campo.
                  inputFormatters: [LengthLimitingTextInputFormatter(200)],
                  label: 'Añadir artículo compartido…',
                  semantic: 'Añadir artículo compartido',
                  onSubmitted: (_) => _quickAdd(),
                ),
              ),
              const SizedBox(width: 9),
              VeIconBtn(
                icon: LucideIcons.plus,
                size: 44,
                iconSize: 19,
                onTap: _quickAdd,
                label: 'Añadir artículo compartido',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Renglón compartido compacto: checkbox + nombre + qty + autor + quitar.
class _SalaItemRow extends StatelessWidget {
  const _SalaItemRow({
    required this.item,
    required this.viewOnly,
    required this.onChecked,
    required this.onRemove,
  });

  final CartItem item;
  final bool viewOnly;
  final ValueChanged<bool> onChecked;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          VeCheckbox(
            value: item.checked,
            onChanged: viewOnly ? null : () => onChecked(!item.checked),
            // v63 (G-B3): gemelo de G4 — la casilla del renglón compartido
            // era anónima para TalkBack («desactivado, casilla»). Mismo
            // molde que el renglón de la Lista; ni un píxel cambia.
            label: 'Marcar ${item.name}',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    decoration: item.checked
                        ? TextDecoration.lineThrough
                        : null,
                    color: item.checked
                        ? scheme.mutedForeground
                        : scheme.foreground,
                  ),
                ),
                Text(
                  '${item.quantity} ${item.currency}'
                  '${item.checkedBy != null && item.checkedBy!.isNotEmpty ? ' · marcado por ${item.checkedBy}' : ''}',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                    color: scheme.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
          if (!viewOnly)
            VeIconBtn(
              icon: LucideIcons.trash2,
              size: 34,
              iconSize: 15,
              onTap: onRemove,
              label: 'Quitar ${item.name}',
            ),
        ],
      ),
    );
  }
}

// ─── Menú de opciones de la sala ─────────────────────────────────────────────

class _MoreSheet extends StatelessWidget {
  const _MoreSheet({
    required this.room,
    required this.onRename,
    required this.onLeave,
  });

  final RoomController room;
  final VoidCallback? onRename;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onRename != null) ...[
          VeBtn(
            variant: VeBtnVariant.secondary,
            icon: LucideIcons.pencil,
            onPressed: () {
              Navigator.of(context).pop();
              onRename!();
            },
            child: const Text('Renombrar sala'),
          ),
          const SizedBox(height: 9),
        ],
        // v70: «Copiar código» SOLO si hay código — vacío copiaba nada y
        // el botón mentía igual que el pill del héroe.
        if (room.code.isNotEmpty) ...[
          VeBtn(
            variant: VeBtnVariant.secondary,
            icon: LucideIcons.copy,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: room.code));
              showToast(context, 'Código copiado', kind: ToastKind.ok);
              Navigator.of(context).pop();
            },
            child: const Text('Copiar código'),
          ),
          const SizedBox(height: 9),
        ],
        VeBtn(
          variant: VeBtnVariant.danger,
          icon: LucideIcons.doorOpen,
          onPressed: () {
            Navigator.of(context).pop();
            onLeave();
          },
          child: Text(room.isHost ? 'Cerrar sala' : 'Salir de la sala'),
        ),
      ],
    );
  }
}

// ─── Avisos ─────────────────────────────────────────────────────────────────

/// Aviso plano: icono + texto en neg, sin fill ni borde.
class _AvisoPlano extends StatelessWidget {
  const _AvisoPlano({required this.msg});

  final String msg;

  @override
  Widget build(BuildContext context) {
    final ink = VeColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.circleAlert, size: 15, color: ink.neg),
          const SizedBox(width: 6),
          Expanded(
            // v61 (Goldfish): el aviso es dinámico — TalkBack lo anuncia.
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
      ),
    );
  }
}

class _Conectando extends ConsumerWidget {
  const _Conectando();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.ve.colorScheme;
    final live = ref.watch(roomControllerProvider);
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

class _AvisoVisualizador extends StatelessWidget {
  const _AvisoVisualizador();

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.eye, size: 13, color: scheme.mutedForeground),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Eres visualizador: puedes VER la lista, pero no modificarla.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                height: 1.35,
                color: scheme.mutedForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
