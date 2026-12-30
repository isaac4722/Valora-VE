/// ─── Sala en vivo · HUB (v52 · prototipo visual «Sala en vivo») ──────────────
/// El lobby replicado del prototipo del dueño, pieza por pieza:
/// · BANNER de sala activa (punto que late + código + dispositivos + Volver).
/// · Tarjeta MODO DE CONEXIÓN: los 4 modos segmentados + descripción +
///   tecnología + la URL del servidor propio (cuando aplica).
/// · Tarjeta de decisiones: Unirme a una sala / Crear una sala — cada puerta
///   su pantalla (JoinScreen · CreateScreen), como el prototipo.
/// · SALAS CERCANAS: el radar (reposo · escuchando · resultados) con orden
///   y búsqueda — ver las salas abiertas del modo es EXPLÍCITO (orden del
///   dueño: el escaneo es para VER qué hay abierto, no búsqueda perpetua).
/// El deep link externo (QR con la cámara) abre la pantalla de Unirse con
/// el contexto LLENO — nunca entra solo.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../room/room_controller.dart';
import '../../room/room_transport.dart'
    show RoomAd, RoomMode, RoomModeX, RoomProtocol;
import '../../services/deep_link.dart' show salaInviteRequest;
import '../../widgets/ui.dart';
import 'join_screen.dart' show JoinContext;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RoomScreen extends ConsumerStatefulWidget {
  const RoomScreen({super.key});

  @override
  ConsumerState<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends ConsumerState<RoomScreen> {
  @override
  void initState() {
    super.initState();
    // Deep link (QR externo escaneado con la cámara): si hay invitación
    // pendiente, abre la pantalla de UNIRSE con el contexto — v52: SOLO
    // llena, jamás entra automático.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final req = salaInviteRequest.value;
      // v54 (GF-A8): solo navega con invitaciones VIVAS — una expirada se
      // ignora y la limpiará el consumo de «Unirme» al abrirse.
      if (req != null && !req.expired) {
        context.push('/sala/unirse');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);

    return PushScreen(
      title: 'Sala en vivo',
      child: VeEntry(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // ── BANNER: la sala activa, a un toque de volver ──
            if (room.connected) ...[
              _BannerSalaActiva(room: room),
              const SizedBox(height: 14),
            ],

            // ── 1 · MODO DE CONEXIÓN (compartido por unirse y crear) ──
            _ModeCard(room: room),
            const SizedBox(height: 14),

            // ── 2 · LA DECISIÓN: dos puertas, cada una su pantalla ──
            const _ActionsCard(),
            const SizedBox(height: 14),

            // ── 3 · SALAS CERCANAS (escucha explícita) ──
            _SalasCercanas(room: room),

            // ── 4 · TU SERVIDOR (solo en modo servidor) ──
            if (room.mode == RoomMode.servidor) ...[
              const SizedBox(height: 14),
              const _SeccionServidor(),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── BANNER: sala activa ────────────────────────────────────────────────────

class _BannerSalaActiva extends StatelessWidget {
  const _BannerSalaActiva({required this.room});

  final RoomController room;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final people = room.visibleMembers.length;
    final name = room.roomName.isNotEmpty
        ? room.roomName
        : (room.code.isNotEmpty ? 'Sala ${room.code}' : 'Sala en vivo');
    return Semantics(
      button: true,
      label: 'Volver a la sala activa: $name',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/sala-viva'),
          // v54 (GF-B2): la piel del banner de sala (v53 B-4) también aquí
          // — superficie + hairline al 100 % + radio 16 (el 18 solitario
          // y el borde al 20 % del foreground sobrevivían en el hub).
          borderRadius: BorderRadius.circular(16),
          child: Container(
            key: const Key('lobby-banner-activa'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.card,
              border: Border.all(color: scheme.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                VePulseDot(color: VeColors.of(context).pos, size: 8),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sala activa · $name',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.foreground,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '${_fmtCode(room.code)} · $people '
                        '${people == 1 ? 'dispositivo' : 'dispositivos'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 11,
                          color: scheme.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                VeBtn(
                  variant: VeBtnVariant.secondary,
                  size: VeBtnSize.sm,
                  onPressed: () => context.push('/sala-viva'),
                  child: const Text('Volver'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «XXXX-XXXX» — el formato en que el código se dice.
String _fmtCode(String c) => c.length == RoomProtocol.codeLength
    ? '${c.substring(0, 4)}-${c.substring(4)}'
    : c;

// ─── Tarjeta MODO DE CONEXIÓN ───────────────────────────────────────────────

class _ModeCard extends StatefulWidget {
  const _ModeCard({required this.room});

  final RoomController room;

  @override
  State<_ModeCard> createState() => _ModeCardState();
}

class _ModeCardState extends State<_ModeCard> {
  late final TextEditingController _urlCtrl;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.room.serverAddress);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final scheme = context.ve.colorScheme;
    return Container(
      key: const Key('lobby-mode-card'),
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
          VeEyebrow(child: const Text('MODO DE CONEXIÓN')),
          const SizedBox(height: 10),
          // Fase 4: DOS modos (44: golpe del producto §9) — WiFi local y
          // Bluetooth clásico se retiraron para recortar mantenimiento.
          VeSegmented<RoomMode>(
            height: 44,
            value: room.mode,
            onChanged: room.setMode,
            segments: const [
              VeSegment(value: RoomMode.cerca, label: 'Cerca'),
              VeSegment(value: RoomMode.servidor, label: 'Servidor'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            room.mode.hint,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              height: 1.45,
              color: scheme.mutedForeground,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            children: [
              VeChip(
                icon: LucideIcons.cpu,
                child: Text(
                  room.mode.tech,
                  style: const TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          // La URL del servidor propio vive AQUÍ cuando el modo lo pide.
          if (room.mode == RoomMode.servidor) ...[
            const SizedBox(height: 10),
            VeInput(
              controller: _urlCtrl,
              label: 'URL del servidor socket.io',
              placeholder: 'http://192.168.1.20:3000',
              keyboardType: TextInputType.url,
              onChanged: room.setServerAddress,
              semantic: 'URL del servidor',
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Tarjeta de decisiones: UNIRME · CREAR ──────────────────────────────────

class _ActionsCard extends StatelessWidget {
  const _ActionsCard();

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Container(
      key: const Key('lobby-actions'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.card,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _ActionTile(
            key: const Key('lobby-tile-unirme'),
            icon: LucideIcons.logIn,
            title: 'Unirme a una sala',
            desc: 'Tienes el código de 8 caracteres del anfitrión',
            onTap: () => context.push('/sala/unirse'),
          ),
          Divider(height: 1, color: scheme.border),
          _ActionTile(
            key: const Key('lobby-tile-crear'),
            icon: LucideIcons.plus,
            title: 'Crear una sala',
            desc: 'Tu teléfono será el anfitrión · comparte el código',
            onTap: () => context.push('/sala/crear'),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.desc,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String desc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.muted,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 19, color: scheme.foreground),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.foreground,
                        ),
                      ),
                      const SizedBox(height: 2),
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
                Icon(
                  LucideIcons.chevronRight,
                  size: 17,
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

// ─── SALAS CERCANAS: radar explícito ─────────────────────────────────────────

class _SalasCercanas extends ConsumerStatefulWidget {
  const _SalasCercanas({required this.room});

  final RoomController room;

  @override
  ConsumerState<_SalasCercanas> createState() => _SalasCercanasState();
}

class _SalasCercanasState extends ConsumerState<_SalasCercanas> {
  bool _byName = true;
  String _query = '';
  final _queryCtrl = TextEditingController();

  @override
  void dispose() {
    _queryCtrl.dispose();
    // Al salir del lobby, la escucha muere (no gasta batería de regalo —
    // y el dueño: el escaneo es para VER, no búsqueda perpetua).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.room.stopScan();
    });
    super.dispose();
  }

  /// Nombre/anfitrión sin tildes ni mayúsculas (v39): «mercado» encuentra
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

  List<RoomAd> get _sorted {
    final ads = [...ref.read(roomControllerProvider).foundRooms];
    final q = _norm(_query.trim());
    final filtered = q.isEmpty
        ? ads
        : ads
              .where(
                (a) =>
                    _norm(a.roomName).contains(q) ||
                    _norm(a.roomId).contains(q) ||
                    _norm(a.hostName).contains(q),
              )
              .toList();
    filtered.sort(
      (a, b) => _byName ? a.label.compareTo(b.label) : b.seen.compareTo(a.seen),
    );
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomControllerProvider);
    final scheme = context.ve.colorScheme;
    final scanning = room.scanning;
    final hasResults = room.foundRooms.isNotEmpty;
    // v53: en modo Servidor NO hay escucha — el relay no anuncia salas.
    // Antes el botón «Escuchar» era un botón muerto (startScan retorna en
    // silencio para este modo).
    final esServidor = room.mode == RoomMode.servidor;

    return Container(
      key: const Key('lobby-cercanas'),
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
              const Expanded(child: VeEyebrow(child: Text('SALAS CERCANAS'))),
              // v53: en Servidor el relay no anuncia salas — el botón no
              // existe (antes: «Escuchar» muerto sin feedback).
              if (!esServidor)
                VeBtn(
                  variant: scanning
                      ? VeBtnVariant.ghost
                      : VeBtnVariant.secondary,
                  size: VeBtnSize.sm,
                  icon: scanning ? LucideIcons.circleStop : LucideIcons.radar,
                  onPressed: scanning ? room.stopScan : room.startScan,
                  child: Text(scanning ? 'Parar' : 'Escuchar'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            // v52 (gate visual): sin repetir el hint del modo — ya vive en
            // la tarjeta MODO DE CONEXIÓN de arriba. v53: en Servidor la
            // sección explica su propio porqué.
            esServidor
                ? 'En modo Servidor las salas no se anuncian en la red — se '
                      'entra con el código de 8 o con el QR del anfitrión.'
                : 'Salas públicas por ${room.modeLabel} — toca «Escuchar».',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              height: 1.4,
              color: scheme.mutedForeground,
            ),
          ),
          const SizedBox(height: 12),

          // ── Radar: escuchando o en reposo ──
          if (esServidor)
            // v53: sin escucha en Servidor — la nota ya lo explica arriba.
            const SizedBox.shrink()
          else if (scanning && !hasResults)
            Column(
              children: [
                _Radar(active: true),
                const SizedBox(height: 6),
                // v61 (Goldfish): progreso dinámico — TalkBack anuncia el
                // paso a «escuchando» sin explorar a mano.
                Semantics(
                  liveRegion: true,
                  child: Text(
                    // v53 (terminología): ESCUCHAR es la palabra — el dueño:
                    // «escanear es para ver cuáles están abiertas» y el QR es
                    // lo que se escanea.
                    'Escuchando salas públicas…',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.foreground,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Toca «Parar» cuando hayas visto las que hay.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: scheme.mutedForeground,
                  ),
                ),
              ],
            )
          // ── Reposo sin resultados: la invitación a escuchar ──
          else if (!hasResults)
            Column(
              children: [
                _Radar(active: false),
                const SizedBox(height: 6),
                Text(
                  'Toca «Escuchar» para ver las salas públicas cerca.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: scheme.mutedForeground,
                  ),
                ),
              ],
            )
          // ── Resultados: orden + búsqueda + las salas ──
          else ...[
            Row(
              children: [
                Text(
                  'Ordenar por',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.mutedForeground,
                  ),
                ),
                const SizedBox(width: 8),
                VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  icon: LucideIcons.arrowUpDown,
                  onPressed: () => setState(() => _byName = !_byName),
                  child: Text(_byName ? 'Nombre A–Z' : 'Vistas primero'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // v72 (GF-B25): nombre fijo para TalkBack — el hint desaparece
            // al teclear y el campo quedaba mudo (misma clase corregida en
            // v52 con la etiqueta flotante del kit; este TextField crudo del
            // hub quedó fuera de esa pasada). Envoltorio semántico, cero
            // píxeles.
            Semantics(
              label: 'Buscar sala por nombre o anfitrión',
              textField: true,
              child: TextField(
                key: const Key('lobby-cercanas-buscar'),
                controller: _queryCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  isCollapsed: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 10,
                  ),
                  hintText: 'Buscar sala por nombre o anfitrión',
                  hintStyle: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: scheme.mutedForeground,
                  ),
                  prefixIcon: Icon(
                    LucideIcons.search,
                    size: 15,
                    color: scheme.mutedForeground,
                  ),
                  filled: true,
                  fillColor: scheme.muted,
                  enabledBorder: OutlineInputBorder(
                    // v56 (Goldfish 1.4.11): `border` no llegaba al 3:1 sobre
                    // el fill `muted` — el token `input` (line-strong) sí.
                    borderSide: BorderSide(color: scheme.input),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: scheme.primary, width: 2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: scheme.foreground,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_sorted.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                // v61 (Goldfish): el resultado de la búsqueda es dinámico.
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    'Sin coincidencias para «$_query»',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      color: scheme.mutedForeground,
                    ),
                  ),
                ),
              )
            else
              for (final ad in _sorted)
                _AdTile(
                  ad: ad,
                  onTap: () =>
                      context.push('/sala/unirse', extra: JoinContext(ad: ad)),
                ),
          ],

          // Error honesto de la ESCUCHA (permisos · radio · red).
          // v53: canal propio [lastScanError] — antes un error de
          // join/create (p. ej. «Te sacaron de la sala») sobrevivía a
          // volver al hub y se pintaba aquí, fuera de contexto.
          if (room.lastScanError != null && !scanning) ...[
            const SizedBox(height: 10),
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
                  // v61 (Goldfish): el error de la escucha es dinámico —
                  // TalkBack lo anuncia al aparecer.
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      room.lastScanError!,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: VeColors.of(context).neg,
                      ),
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

/// Radar del prototipo: tres anillos que nacen del centro (escuchando) o
/// quietos (reposo), con el ícono del modo al centro.
class _Radar extends StatefulWidget {
  const _Radar({required this.active});

  final bool active;

  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant _Radar old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) {
      widget.active ? _c.repeat() : _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final reduce = MediaQuery.of(context).disableAnimations;
    return SizedBox(
      width: 110,
      height: 110,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          painter: _RadarPainter(
            progress: widget.active && !reduce ? _c.value : 0,
            line: scheme.border,
            strong: scheme.primary,
            active: widget.active,
          ),
          child: Center(
            child: Icon(
              LucideIcons.radioTower,
              size: 26,
              color: widget.active ? scheme.foreground : scheme.mutedForeground,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.progress,
    required this.line,
    required this.strong,
    required this.active,
  });

  final double progress;
  final Color line;
  final Color strong;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.shortestSide / 2 - 2;
    // Reposo: los tres anillos quietos a distinta escala.
    final scales = active ? null : [0.35, 0.65, 0.95];
    for (var ring = 0; ring < 3; ring++) {
      final t = active ? (progress + ring / 3) % 1.0 : (scales![ring]);
      final radius = active ? 10 + t * maxR : t * maxR;
      final opacity = active ? (1 - t) * 0.55 : 0.45;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = (active ? strong : line).withValues(
          alpha: opacity.clamp(0.0, 1.0),
        );
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.progress != progress || old.active != active;
}

/// Fila de una sala avistada: avatar del anfitrión + nombre + anfitrión ·
/// identidad + la puerta «Unirse» (abre la pantalla con el contexto lleno).
class _AdTile extends StatelessWidget {
  const _AdTile({required this.ad, required this.onTap});

  final RoomAd ad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    return Semantics(
      button: true,
      label: 'Unirse a la sala ${ad.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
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
                    ad.hostName.isEmpty
                        ? '?'
                        : ad.hostName.characters.first.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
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
                        ad.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.foreground,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'anfitrión ${ad.hostName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          color: scheme.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        ad.roomId,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 11,
                          letterSpacing: 0.6,
                          color: scheme.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                VeBtn(
                  variant: VeBtnVariant.secondary,
                  size: VeBtnSize.sm,
                  icon: LucideIcons.logIn,
                  onPressed: onTap,
                  child: const Text('Unirse'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Servidor propio (v19 · devuelto por orden del dueño) ───────────────────
/// Config del relay socket.io del usuario: URL host:puerto + API key
/// opcional del relay (C1-b: solo create_room la usa, si el servidor
/// define RELAY_TOKEN), probar conexión y guía mínima del server.js de
/// referencia.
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
            label: 'URL del servidor',
            placeholder: 'http://192.168.1.20:3000',
            keyboardType: TextInputType.url,
            onChanged: room.setServerAddress,
            semantic: 'URL del servidor',
          ),
          const SizedBox(height: 8),
          // C1-b: API key opcional ENTRE el dueño del servidor y el relay
          // (env RELAY_TOKEN) — solo la creación de la sala la usa; los
          // invitados nunca la necesitan (entran con código|PIN).
          VeInput(
            controller: _token,
            label: 'API key del servidor (solo crear sala, opcional)',
            placeholder: 'Solo si tu relay define RELAY_TOKEN',
            onChanged: room.setServerToken,
            semantic: 'API key del servidor (opcional)',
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
                // v65 (G-B3 · Goldfish): el spinner desnudo dejaba el botón
                // anónimo durante la prueba — «Probando conexión…» en vivo.
                semantic: _probing ? 'Probando conexión…' : null,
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
              child: Semantics(
                // v62 (G5): resultado vivo de «Probar conexión» — TalkBack
                // lo anuncia (patrón connection_overlay v54).
                liveRegion: true,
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
              '3. ¿API key? Define la env RELAY_TOKEN al arrancarlo y ponla '
              'arriba: solo CREAR la sala la exige; tus invitados entran '
              'con el código y el PIN como siempre.\n'
              '4. Abre la URL aquí y prueba la conexión.',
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
