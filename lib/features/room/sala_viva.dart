/// ─── Sala Viva (v39 · RECONSTRUIDA desde cero) ─────────────────────────────
/// La sala EN VIVO con una composición nueva que no se parece a la anterior:
///
/// · LA SALA — UNA tarjeta hero con TODO lo que la sala ES: el nombre en
///   grande (editable SOLO por el propietario, lápiz al lado), el QR con
///   deep link, el código de 8 caracteres que copia al tocar y el PIN de
///   emojis a la vista de los miembros.
/// · PERSONAS — una fila por miembro con su rango (anfitrión · co-
///   propietario · editor · visualizador); el propietario gobierna desde
///   una hoja por persona: cambiar de rango o expulsar.
/// · SALIR — un solo botón al final: el dueño con co-propietario ENTREGA
///   la sala al salir (no cae); sin co-propietario la cierra; el invitado
///   solo sale.
///
/// Si la conexión se cae del todo, vuelve sola a la Lista — nunca un
/// limbo. Funcionalidad íntegra: modos P2P, servidor propio, PIN,
/// escaneo y deep links.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme.dart';
import '../../room/room_controller.dart';
import '../../room/room_transport.dart';
import '../../widgets/ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';

const String kSalaVivaRoute = '/sala-viva';

class SalaVivaScreen extends ConsumerStatefulWidget {
  const SalaVivaScreen({super.key});

  @override
  ConsumerState<SalaVivaScreen> createState() => _SalaVivaScreenState();
}

class _SalaVivaScreenState extends ConsumerState<SalaVivaScreen> {
  RoomController? _watched;

  void _onRoomChanged() {
    if (!mounted) return;
    final room = _watched;
    if (room == null) return;
    if (!room.connected && room.status != RoomStatus.connecting) {
      // La conexión cayó: vuelve a la Lista — nunca un limbo.
      context.go('/lista');
    }
  }

  @override
  void initState() {
    super.initState();
    final room = ref.read(roomControllerProvider);
    if (!room.connected && room.status != RoomStatus.connecting) {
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
    // Host sin co-propietario: cierre explícito (todos reciben room_closed).
    // Host con co-propietario: leave() entrega la sala (traspaso v39).
    if (room.isHost && !room.hasCoprop) {
      await room.closeRoom();
    } else {
      await room.leave();
    }
    if (mounted) context.go('/lista');
  }

  /// Edición del nombre — SOLO el propietario (v39: el lápiz vive junto al
  /// nombre en la tarjeta de la sala).
  Future<void> _renameDialog() async {
    final room = ref.read(roomControllerProvider);
    final c = TextEditingController(text: room.roomName);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Renombrar sala'),
        content: TextField(
          controller: c,
          maxLength: 32,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Nombre de la sala',
            counterText: '',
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
    // Fix leak: dispose del controller del diálogo (cada apertura dejaba
    // uno vivo).
    c.dispose();
    if (name != null && name.trim().isNotEmpty) {
      await room.renameRoom(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final members = room.visibleMembers;
    final title = room.roomName.isNotEmpty
        ? room.roomName
        : (room.code.isNotEmpty ? 'Sala ${room.code}' : 'Sala en vivo');

    return PushScreen(
      title: 'Sala en vivo',
      subtitle: 'En vivo · ${room.modeLabel}',
      child: VeEntry(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (room.lastError != null) _AvisoPlano(msg: room.lastError!),
            if (!room.connected) ...[
              const _Conectando(),
              const SizedBox(height: 12),
            ],
            if (room.isViewer) const _AvisoVisualizador(),

            // ── LA SALA: tarjeta hero con TODO lo que la sala es ──────
            _TarjetaSala(
              title: title,
              room: room,
              onRename: room.canAdmin ? _renameDialog : null,
            ),

            const SizedBox(height: 14),

            // ── PERSONAS: rangos y gobierno del propietario ───────────
            _PersonasCard(room: room, members: members),

            const SizedBox(height: 14),

            // ── SALIR: UNA decisión, UN botón ─────────────────────────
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

/// ─── LA SALA (v39): nombre editable (propietario) + QR + código + PIN ──────
/// Una sola tarjeta hero: el nombre EN la tarjeta (con lápiz si el dueño
/// puede renombrar), el QR con deep link, el código mono que copia al
/// tocar y el PIN de emojis a la vista de los miembros.
class _TarjetaSala extends StatelessWidget {
  const _TarjetaSala({
    required this.title,
    required this.room,
    required this.onRename,
  });

  final String title;
  final RoomController room;
  final VoidCallback? onRename;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final people = room.visibleMembers.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          // El nombre de la sala, protagonista. El lápiz SOLO para el
          // propietario (v39).
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: scheme.foreground,
                    ),
                  ),
                ),
              ),
              if (onRename != null) ...[
                const SizedBox(width: 6),
                VeIconBtn(
                  icon: LucideIcons.pencil,
                  size: 36,
                  iconSize: 16,
                  onTap: onRename,
                  label: 'Editar el nombre de la sala',
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          // Vivo · modo · personas.
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const VeBadge(
                tone: VeTone.pos,
                dot: true,
                child: Text('En vivo'),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${room.modeLabel} · $people '
                    '${people == 1 ? 'persona' : 'personas'}',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.mutedForeground,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // QR con deep link: escaneado con la cámara abre ValoraVE →
          // hoja de unirse (modo · nombre · PIN).
          if (room.roomId.isNotEmpty)
            // v47 (B-11): el QR ES la forma de compartir la sala — TalkBack
            // oye su rótulo (patrón BankBadge/banderas: imagen informativa).
            Semantics(
              label: 'Código QR para invitar a la sala',
              image: true,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  // v40 (VIS-2): tile SIEMPRE claro — el QR viaja con módulos
                  // oscuros sobre superficie clara en ambos modos (en oscuro,
                  // negro sobre muted #17171B daba 1.17:1: ilegible e
                  // inescaneable, justo en el elemento que comparte la sala).
                  color: Theme.of(context).brightness == Brightness.dark
                      ? VeColors.mutedLight
                      : scheme.muted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: QrImageView(
                  // v36/F12: el QR NO lleva el código. Solo la identidad
                  // pública de la sala (roomId), su nombre, el anfitrión, el
                  // modo y si pide PIN.
                  data:
                      'valorave://sala?r=${Uri.encodeComponent(room.roomId)}'
                      '&n=${Uri.encodeComponent(room.roomName)}'
                      '&h=${Uri.encodeComponent(room.myName)}'
                      '&m=${room.mode.id}'
                      '&p=${room.hasPin ? 1 : 0}'
                      // v42 (Goldfish M-11): la IP:puerto del anfitrión viaja
                      // en el QR — el invitado ya no depende del broadcast.
                      '&a=${Uri.encodeComponent(room.lanAddress)}',
                  version: QrVersions.auto,
                  size: 168,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
          const SizedBox(height: 12),
          // El código de 8 caracteres: toca para copiar.
          // v46 (COD-B7): Semantics(button) — tocar COPIA, es un botón.
          Semantics(
            button: true,
            label: 'Copiar el código de la sala',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                Clipboard.setData(ClipboardData(text: room.code));
                showToast(context, 'Código copiado', kind: ToastKind.ok);
              },
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      room.code.isEmpty ? '—' : room.code,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        // v40 (VIS-12): 30 — el canónico display de §9 (el
                        // doc del código mono dice 30; 26 era un intermedio).
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3.6,
                        color: scheme.foreground,
                      ),
                    ),
                  ),
                  // v43 (gate visual VLM): 6 px de aire entre el código y su
                  // rótulo — a 2 se leía pegado.
                  const SizedBox(height: 6),
                  Text(
                    'código de la sala · toca para copiar',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      color: scheme.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // PIN de emojis: a la vista de quienes YA están dentro (la
          // puerta la pasaron); dilo en persona a quien invites.
          if (room.hasPin) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.lock, size: 13, color: scheme.foreground),
                const SizedBox(width: 6),
                Text(
                  'PIN',
                  style: VeText.labelCaps(
                    11,
                    color: scheme.mutedForeground,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final e in room.pinEmoji.characters)
                  Container(
                    width: 42,
                    height: 42,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: scheme.muted,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    // v40 (VIS-12): 30 — la escala canónica (§9).
                    child: Text(e, style: const TextStyle(fontSize: 30)),
                  ),
              ],
            ),
          ],
          // Nota LAN: en los modos sin internet, este teléfono ES la sala.
          if (room.isHost && room.lanAddress.isNotEmpty) ...[
            const SizedBox(height: 12),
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

/// ─── PERSONAS (v39): rangos + gobierno del propietario ─────────────────────
/// Una fila por miembro con su rango; el propietario toca la fila y gobierna
/// desde una hoja: cambiar de rango (editor · visualizador · co-propietario)
/// o expulsar. El rango propio se lee arriba de todo.
class _PersonasCard extends StatelessWidget {
  const _PersonasCard({required this.room, required this.members});

  final RoomController room;
  final List<RoomMember> members;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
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
              Icon(LucideIcons.users, size: 14, color: scheme.foreground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'PERSONAS · ${members.length}',
                  style: VeText.labelCaps(
                    11,
                    color: scheme.mutedForeground,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'El rango dice quién toca la lista${room.canAdmin ? ' — toca a alguien para cambiarlo o expulsarlo' : ''}.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              height: 1.4,
              color: scheme.mutedForeground,
            ),
          ),
          for (final m in members)
            _FilaMiembro(
              room: room,
              m: m,
              isMe: m.id == room.myId || (m.id == 'host' && room.isHost),
            ),
        ],
      ),
    );
  }
}

/// Miembro: inicial en círculo + nombre + rango. El propietario toca la
/// fila de OTRO y gobierna desde la hoja (v39: sin botones flotantes).
class _FilaMiembro extends StatelessWidget {
  const _FilaMiembro({required this.room, required this.m, required this.isMe});

  final RoomController room;
  final RoomMember m;
  final bool isMe;

  static const _roleLabel = {
    'host': 'Anfitrión',
    'coprop': 'Co-propietario',
    'editor': 'Editor',
    'viewer': 'Visualizador',
  };

  Future<void> _openGobierno(BuildContext context) {
    return showVeSheet<void>(
      context: context,
      title: m.name,
      builder: (_) => _HojaGobierno(room: room, m: m),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final isHostRow = m.id == 'host';
    // El propietario gobierna a los demás; a sí mismo y al anfitrión no.
    final canManage = room.canAdmin && !isHostRow && m.id != room.myId;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      // v46 (COD-B7): la fila del miembro abre el gobierno del anfitrión —
      // botón para TalkBack, no texto plano. v46 (GF final): button solo
      // cuando el tap HACE algo — sin botón muerto en los estados de borde.
      child: Semantics(
        button: canManage,
        label: canManage ? 'Abrir el gobierno de ${m.name}' : m.name,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: canManage ? () => _openGobierno(context) : null,
          child: Row(
            children: [
              // Inicial en círculo 30.
              Container(
                width: 30,
                height: 30,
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
              const SizedBox(width: 10),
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
                              isMe ? '${m.name} · tú' : m.name,
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: scheme.foreground,
                              ),
                            ),
                          ),
                        ),
                        if (m.typing) ...[
                          const SizedBox(width: 6),
                          Text(
                            'escribe…',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: scheme.mutedForeground,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Rango legible: anfitrión · co-propietario · editor ·
              // visualizador.
              isHostRow
                  ? const VeBadge(child: Text('Anfitrión'))
                  : VeBadge(
                      tone: m.role == 'coprop'
                          ? VeTone.pos
                          : (m.role == 'viewer' ? VeTone.warn : VeTone.neutral),
                      dot: m.role == 'coprop',
                      child: Text(_roleLabel[m.role] ?? 'Editor'),
                    ),
              if (canManage) ...[
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.chevronRight,
                  size: 15,
                  color: scheme.mutedForeground,
                ),
              ],
            ],
          ),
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
    final ink = VeColors.of(context);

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
            Icon(
              LucideIcons.info,
              size: 12,
              color: ink.neg.withValues(alpha: 0.7),
            ),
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

/// Aviso plano: icono + texto en neg, sin fill ni borde.
class _AvisoPlano extends StatelessWidget {
  const _AvisoPlano({required this.msg});

  final String msg;

  @override
  Widget build(BuildContext context) {
    final sem = VeColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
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
      ),
    );
  }
}

/// Conectando… (la sala aparece cuando el hello/welcome termine).
class _Conectando extends StatelessWidget {
  const _Conectando();

  @override
  Widget build(BuildContext context) {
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
            'Conectando con la sala…',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: scheme.foreground,
            ),
          ),
        ),
      ],
    );
  }
}

/// Aviso de visualizador (rango de solo lectura).
class _AvisoVisualizador extends StatelessWidget {
  const _AvisoVisualizador();

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(LucideIcons.eye, size: 14, color: scheme.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Eres visualizador: ves la lista en vivo, pero no la tocas.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                color: scheme.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
