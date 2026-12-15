/// ─── Análisis (v19.8 · rediseño web-first) ─────────────────────────────────
/// Tablero de análisis (v30 · H-39/H-40): CUATRO secciones — Divisas ·
/// Inflación · Canasta · Gastos — en la MISMA barra segmentada de 44 px
/// del Conversor (píldora deslizante, a todo lo ancho del contenido). El
/// rango `VeSegmented` vive a todo lo ancho SOLO en las secciones que lo
/// usan (Canasta no tiene rango). H-40: «Tasa» y «Productos» salieron
/// (repetían el Conversor y el desglose de Inflación/Gastos);
/// `CurrencyRanking` emigró a Gastos. La lógica de datos no cambia (misma
/// matemática testeada).
library;

import 'package:flutter/material.dart';

import '../../core/analytics.dart' as an;
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/ve_theme.dart';
import '../../data/history_api.dart';
import '../../data/rate_history.dart';
import '../../widgets/app_tour.dart' show TourKeys;
import '../../widgets/export_sheet.dart';
import '../../widgets/ui.dart';
import 'insights_panels.dart';
import 'insights_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:intl/intl.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  int _anchor = 0; // 0 divisas · 1 inflación · 2 canasta · 3 gastos
  int _days = 30; // 1 M · 6 M · 1 Año · Máximo (3650 = todo lo que haya)

  static const _anchors = <VeSegment<int>>[
    VeSegment(value: 0, label: 'Divisas'),
    VeSegment(value: 1, label: 'Inflación'),
    VeSegment(value: 2, label: 'Canasta'),
    VeSegment(value: 3, label: 'Gastos'),
  ];

  /// Secciones que usan el rango (H-39): Canasta es un CRUD sin ventana
  /// de tiempo — la barra del rango no existe ahí.
  bool get _rangoAplica => _anchor != 2;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: VeEntry(
        // v23.3 (pez 2-a): título + barra de anclas + rango FIJOS — antes
        // vivían DENTRO del ListView y al scrollear paneles largos (Canasta
        // con N ítems, tabla «Últimos días») la navegación se iba del
        // viewport. Ahora solo scrollea el panel activo; las anclas del
        // tour viajan con los widgets (TourKeys.anclas/rango intactas).
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: VeTitle(
                // v20 (distill): fuera la prosa decorativa — subtítulo
                // informativo de una línea.
                sub: const Text('Tasas, inflación, canasta y gastos'),
                child: const Text('Análisis'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Barra de secciones (v30 · H-39): el MISMO control
                  // del Conversor — VeSegmented de 44 px con píldora
                  // deslizante, a todo lo ancho del contenido. Cuatro
                  // secciones respiran; las 6 anclas viejas quedaban
                  // apretadas y desalineadas.
                  KeyedSubtree(
                    key: TourKeys.anclas,
                    child: VeSegmented<int>(
                      value: _anchor,
                      height: 44,
                      onChanged: (i) => setState(() => _anchor = i),
                      segments: _anchors,
                    ),
                  ),
                  // ── Rango (H-39): VeSegmented a todo lo ancho, SOLO en
                  // las secciones que lo usan. R-30f: Offstage — montado
                  // SIEMPRE (el paso del tour enfoca su rect), invisible
                  // cuando no aplica (Canasta).
                  Offstage(
                    offstage: !_rangoAplica,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: KeyedSubtree(
                        key: TourKeys.rango,
                        child: VeSegmented<int>(
                          // v48 (B-2): golpe 44 — el default 32 dejaba la
                          // fila táctil real en 28 px (el rango era el toque
                          // más pequeño del tablero); sus gemelos del mismo
                          // kit (anclas H-39, fecha del Conversor H-22) ya
                          // van a 44. El visual de píldora no cambia.
                          height: 44,
                          value: _days,
                          onChanged: (d) => setState(() => _days = d),
                          segments: const [
                            VeSegment(value: 30, label: '1 M'),
                            VeSegment(value: 183, label: '6 M'),
                            VeSegment(value: 365, label: '1 Año'),
                            VeSegment(value: 3650, label: 'Máximo'),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // v36 (F9): entrada evidente — qué analiza esta sección y
                  // con qué datos, antes de cualquier gráfico.
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _AnchorIntro(anchor: _anchor),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                children: [
                  switch (_anchor) {
                    0 => _DivisasAnchor(days: _days),
                    1 => _InflacionAnchor(
                      days: _days,
                      onGoToBasket: () => setState(() => _anchor = 2),
                    ),
                    2 => const CanastaAnchor(),
                    _ => GastosAnchor(days: _days),
                  },
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// v36 (F9): tarjeta de entrada de la sección activa — dice QUÉ se analiza
/// y CON QUÉ datos antes de mostrar gráficos. Un punto de partida claro
/// para quien aterriza en Análisis por primera vez.
class _AnchorIntro extends StatelessWidget {
  const _AnchorIntro({required this.anchor});

  final int anchor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData, String, String) info = switch (anchor) {
      0 => (
        LucideIcons.chartNoAxesCombined,
        'Divisas en el tiempo',
        'El Dólar BCV y la referencia USDT en el tiempo, con los snapshots '
            'que guarda la app. Elige el rango y toca un día para ver la '
            'brecha.',
      ),
      1 => (
        LucideIcons.flame,
        'Inflación personal',
        'Cuánto sube tu canasta con los precios que registras. Necesita '
            'productos con ≥2 registros en el rango.',
      ),
      2 => (
        LucideIcons.shoppingBasket,
        'Canasta',
        'Los productos que compras y su evolución. Agrega productos y '
            'registra precios para alimentar el análisis.',
      ),
      _ => (
        LucideIcons.receiptText,
        'Gastos',
        'Tus compras cerradas: total, tiendas y meses. Finaliza una compra '
            'en Lista para llenar el resumen.',
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: context.ve.colorScheme.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(info.$1, size: 15, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.$2,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  info.$3,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Ancla 1: Divisas ────────────────────────────────

/// Ancla 1: KPIs (brecha + tasas) + gráfica interactiva con trackball por
/// día + panel del día en 3 columnas + exportación unificada + lookup por
/// fecha.
class _DivisasAnchor extends ConsumerStatefulWidget {
  const _DivisasAnchor({required this.days});
  final int days;

  @override
  ConsumerState<_DivisasAnchor> createState() => _DivisasAnchorState();
}

enum _SeriesMode { both, bcv, market }

class _DivisasAnchorState extends ConsumerState<_DivisasAnchor> {
  _SeriesMode _mode = _SeriesMode.both;

  List<HistPoint>? _bcv;
  // v50: la serie de mercado es la referencia P2P USDT (la «Paralelo» se
  // retiró) y vive de los snapshots LOCALES — no existe serie remota.
  List<HistPoint>? _usdt;
  String? _error;
  bool _loading = true;
  int? _gapIdx; // punto tocado en la serie BCV (trackball)
  // v45 (Goldfish): token de generación — dos cambios rápidos de rango
  // resolvían fuera de orden y el viejo pisaba las series nuevas (misma
  // clase que el histórico del Conversor, arreglado en v44).
  int _loadGen = 0;

  // Trackball tap-friendly: divisor vertical PUNTEADO en el punto exacto +
  // burbujas de ambas series + marcador en el punto tocado (§ interactivas).
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _DivisasAnchor old) {
    super.didUpdateWidget(old);
    if (old.days != widget.days) _load();
  }

  Future<void> _load() async {
    final gen = ++_loadGen;
    setState(() {
      _loading = true;
      _error = null;
      _gapIdx = null;
    });
    // USDT (v50): la referencia del mercado se lee de los snapshots que la
    // app guarda — un punto por día consultado, hasta 180. Sin red y sin
    // respaldo la serie queda vacía (honesto: no se inventa).
    final store = ref.read(appStoreProvider);
    final localUsdt = snapshotSeries(store.snapshots, 'usdt-ves', widget.days)
        .map((s) => HistPoint(date: s.day, rate: s.rate))
        .toList();
    try {
      final b = await veHistory(eur: false, paralelo: false, days: widget.days);
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _bcv = b.points;
        _usdt = localUsdt;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _loadGen) return;
      // Fallback honesto: snapshots locales (hasta 180 días reales).
      final localB = snapshotSeries(store.snapshots, 'ves-bcv', widget.days);
      if (localB.length >= 2) {
        setState(() {
          _bcv = localB
              .map((s) => HistPoint(date: s.day, rate: s.rate))
              .toList();
          _usdt = localUsdt;
          _loading = false;
          _error = 'Serie local (sin conexión al histórico remoto)';
        });
      } else {
        // v51 (B-7): el mensaje solo grita «sin snapshots» si NO hay
        // gráfica que mostrar — con serie USDT local la gráfica está
        // ready (bcv ≥ 2 o usdt ≥ 2) y el error sería mentira encima
        // de datos a la vista.
        final bool hayGrafica = localUsdt.length >= 2;
        setState(() {
          _bcv = localB
              .map((s) => HistPoint(date: s.day, rate: s.rate))
              .toList();
          _usdt = localUsdt;
          _loading = false;
          _error = hayGrafica
              ? 'Serie local (sin conexión al histórico remoto)'
              : 'Sin conexión y sin snapshots guardados';
        });
      }
    }
  }

  // Guarda el punto tocado para el panel de brecha diaria (feedback visible).
  /// Índice del punto de BCV más cercano a la fecha tocada en la gráfica
  /// (v20.4: sustituye al trackball de syncfusion — el panel de día
  /// sincroniza con el crosshair de VeTimelineChart).
  int _nearestIdx(List<HistPoint> pts, DateTime t) {
    final ms = t.millisecondsSinceEpoch;
    var best = 0;
    var bestD = (DateTime.parse(pts.first.date).millisecondsSinceEpoch - ms)
        .abs();
    for (var i = 1; i < pts.length; i++) {
      final d = (DateTime.parse(pts[i].date).millisecondsSinceEpoch - ms).abs();
      if (d < bestD) {
        best = i;
        bestD = d;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = VeColors.of(context);
    final store = ref.watch(appStoreProvider);
    final ctx = store.contextOf();
    final gap = ctx.gapPct();
    final bcv = _bcv ?? const <HistPoint>[];
    final usdt = _usdt ?? const <HistPoint>[];
    // v42 (Goldfish M-10): la gráfica vive si CUALQUIERA de las dos series
    // tiene al menos dos puntos — antes exigía BCV y, con solo mercado, la
    // pantalla decía «Serie insuficiente» aunque hubiera datos que pintar.
    final ready = bcv.length >= 2 || usdt.length >= 2;
    final base = bcv.isNotEmpty ? bcv : usdt;

    // Cobertura REAL: se anuncia la serie USDT (suele ser la más corta —
    // vive de los snapshots locales); si no hay USDT, la del Dólar BCV.
    final covPoints = usdt.isNotEmpty ? usdt.length : bcv.length;
    final covFirst = usdt.isNotEmpty
        ? DateTime.tryParse(usdt.first.date)
        : (bcv.isEmpty ? null : DateTime.tryParse(bcv.first.date));
    final covSubject = usdt.isNotEmpty ? 'USDT' : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── KPIs: la brecha + las dos tasas del día, en una fila (web).
        const SizedBox(height: 8),
        KpiRow(
          tiles: [
            KpiTile(
              // v21 (GUI superior) + v30 (H-40): «Brecha» a secas — sin
              // adjetivos redundantes («brecha alta»): el par queda
              // escrito en el panel que sigue («Dólar BCV ↔ USDT»;
              // v51: el doc aún citaba el par retirado).
              label: 'Brecha',
              value: gap == null ? '—' : fmtPct(gap),
              icon: LucideIcons.arrowLeftRight,
              color: gap == null ? scheme.onSurface : ink.warn,
            ),
            KpiTile(
              // v50 (rebranding): «Dólar BCV», nunca «BCV» a secas.
              label: 'Dólar BCV',
              value: bcv.isEmpty ? '—' : fmtRate(bcv.last.rate),
              sub: bcv.isEmpty
                  ? null
                  : fmtDayShort(DateTime.parse(bcv.last.date)),
              icon: LucideIcons.landmark,
              color: ink.pos,
            ),
            KpiTile(
              // v50: la referencia del mercado es la P2P USDT (sin «Paralelo»).
              label: 'USDT',
              value: usdt.isEmpty ? '—' : fmtRate(usdt.last.rate),
              sub: usdt.isEmpty
                  ? 'sin registro hoy'
                  : fmtDayShort(DateTime.parse(usdt.last.date)),
              icon: LucideIcons.store,
              color: ink.neg,
            ),
          ],
        ),
        if (_error != null)
          InlineHint(
            '$_error · ',
            icon: Icons.wifi_off,
            actionLabel: 'Reintentar',
            onAction: _load,
          )
        else if (!_loading && !ready)
          InlineHint(
            'Serie insuficiente para graficar: ${bcv.length} '
            '${bcv.length == 1 ? 'punto' : 'puntos'} con datos. Cada día que la app '
            'consulta tasas guarda un punto por fuente (máx 180 días).',
            icon: Icons.hourglass_empty,
          ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (ready) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              VeChip(active: _mode != _SeriesMode.market,
                onTap: bcv.isEmpty ? null
                    : () => setState(() => _mode = _mode == _SeriesMode.both
                        ? _SeriesMode.bcv : _SeriesMode.both),
                child: const Text('Dólar BCV')),
              const SizedBox(width: 6),
              VeChip(active: _mode != _SeriesMode.bcv,
                onTap: usdt.isEmpty ? null
                    : () => setState(() => _mode = _mode == _SeriesMode.both
                        ? _SeriesMode.market : _SeriesMode.both),
                child: const Text('USDT')),
            ]),
          ),
          if (_mode == _SeriesMode.both && bcv.isNotEmpty && usdt.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Cuando una serie tiene menos historial, toca su chip para '
                'verla sola: la comparación día a día exige ambas tasas.',
                style: TextStyle(fontSize: 11, height: 1.35,
                  color: scheme.onSurfaceVariant),
              ),
            ),
          PanelCard(
            title: 'Dólar BCV ↔ USDT',
            subtitle: coverageText(
              rangeLabel: rangeName(widget.days),
              requestedDays: widget.days,
              points: covPoints,
              first: covFirst,
              sinceSubject: covSubject,
            ),
            // Exportación UNIFICADA (v19.8): el mismo componente de toda la
            // app — aquí sale la brecha diaria en CSV.
            action: IconButton(
              tooltip: 'Exportar',
              icon: Icon(Icons.ios_share, size: 17, color: scheme.primary),
              onPressed: bcv.isEmpty || usdt.isEmpty
                  ? null
                  : () => showExportSheet(
                      context,
                      ExportSpec(
                        title: 'Brecha Dólar BCV ↔ USDT',
                        subtitle:
                            '${rangeName(widget.days)} · '
                            '$covPoints días con datos',
                        formats: [
                          csvFormat(
                            hint: 'La brecha por día: ambas tasas y el %',
                            fileName:
                                'valorave-brecha-${SnapshotPoint.dayKey(DateTime.now())}.csv',
                            rows: () => gapCsvRows(bcv, usdt),
                          ),
                        ],
                      ),
                    ),
            ),
            child: Column(
              children: [
                // v20.4: VeTimelineChart (CustomPainter propio) en lugar de
                // syncfusion — área Dólar BCV + línea USDT, leyenda y el
                // panel de día sincronizado con el dedo (onScrub).
                VeTimelineChart(
                  // v23.3 (pez 2-a): 184 — la familia de referencia del kit
                  // (product_sheet 186, default 200) y la meta sin scroll.
                  height: 184,
                  // 9P·Pulido: margen interno para que la curva no roce
                  // el borde superior de la tarjeta (auditoría de la web).
                  margin: const EdgeInsets.fromLTRB(6, 14, 10, 4),
                  legend: true,
                  xLabel: (t) => DateFormat('dd/MM').format(t),
                  yLabel: (v) => fmtNum(v, decimals: 0),
                  semantic: 'Brecha entre el Dólar BCV y la referencia USDT',
                  onScrub: (t) {
                    if (!mounted) return;
                    setState(() {
                      _gapIdx = t == null ? null : _nearestIdx(base, t);
                    });
                  },
                  series: [
                    if (bcv.isNotEmpty && _mode != _SeriesMode.market)
                      VeTimelineSeries(
                        name: 'Dólar BCV',
                        points: [
                          for (final p in bcv)
                            VeTimelinePoint(DateTime.parse(p.date), p.rate),
                        ],
                        color: ink.pos,
                        area: true,
                        format: (v) => fmtRate(v),
                      ),
                    if (usdt.isNotEmpty && _mode != _SeriesMode.bcv)
                      VeTimelineSeries(
                        name: 'USDT',
                        points: [
                          for (final p in usdt)
                            VeTimelinePoint(DateTime.parse(p.date), p.rate),
                        ],
                        color: ink.neg,
                        width: 1.8,
                        format: (v) => fmtRate(v),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _DayPanel(bcv: bcv, parallel: usdt, index: _gapIdx),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Panel del día tocado en la gráfica de brecha, en 3 columnas como las
/// stat-rows de la web: Dólar BCV · USDT · Brecha % de ESE día (USDT/BCV
/// − 1, solo con ambas tasas > 0). Sin tap: último día. v50: la serie de
/// mercado es la referencia USDT (la «Paralelo» se retiró).
class _DayPanel extends ConsumerWidget {
  const _DayPanel({
    required this.bcv,
    required this.parallel,
    required this.index,
  });

  final List<HistPoint> bcv;
  final List<HistPoint> parallel;
  final int? index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final ink = VeColors.of(context);
    // v42: el panel se ancla en la serie que SÍ tiene datos (BCV o paralelo)
    // — antes, sin BCV, el panel desaparecía aunque el paralelo existiera.
    final base = bcv.isNotEmpty ? bcv : parallel;
    if (base.isEmpty) return const SizedBox.shrink();
    final i = (index == null || index! < 0 || index! >= base.length)
        ? base.length - 1
        : index!;
    final p = base[i];
    final parPoint = nearestPoint(parallel, DateTime.parse(p.date));
    final bcvPoint = nearestPoint(bcv, DateTime.parse(p.date));
    final g = gapForDay(bcv, parallel, p.date);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      // v25 «HOJA»: panel del día PLANO — eyebrow + datos, sin caja.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                index == null ? 'ÚLTIMO DÍA' : 'DÍA TOCADO',
                style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
              ),
              const Spacer(),
              Text(
                fmtDate(DateTime.parse(p.date)),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _dayCol(
                  context,
                  label: 'Dólar BCV',
                  value: bcvPoint == null ? 'sin dato' : fmtRate(bcvPoint.rate),
                  color: bcvPoint == null ? scheme.onSurfaceVariant : ink.pos,
                  dimmed: bcvPoint == null,
                ),
              ),
              Expanded(
                child: _dayCol(
                  context,
                  label: 'USDT',
                  value: parPoint == null ? 'sin dato' : fmtRate(parPoint.rate),
                  color: parPoint == null ? scheme.onSurfaceVariant : ink.neg,
                  dimmed: parPoint == null,
                ),
              ),
              Expanded(
                child: _dayCol(
                  context,
                  label: 'Brecha',
                  value: g == null ? '—' : fmtPct(g.pct),
                  color: g == null ? scheme.onSurfaceVariant : ink.warn,
                  bold: true,
                  dimmed: g == null,
                ),
              ),
            ],
          ),
          if (parPoint == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'La referencia USDT no tiene registro ese día: la brecha '
                'necesita ambas tasas (>0) el mismo día.',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.35,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dayCol(
    BuildContext context, {
    required String label,
    required String value,
    required Color color,
    bool bold = false,
    bool dimmed = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: VeText.labelCaps(
            11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            // 9P·Pulido: «sin dato»/«—» baja de peso y tamaño — ya no
            // compite visualmente con las cifras reales del panel.
            style: dimmed
                ? TextStyle(
                    fontSize: 13.5,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    color: color,
                  )
                : VeText.displayNum(
                    17,
                    color: color,
                    weight: bold ? FontWeight.w800 : FontWeight.w700,
                  ),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── Ancla 2: Inflación ──────────────────────────────

/// Ancla 2: inflación personal (canasta ponderada por costo + promedio simple
/// de todos los productos) + serie de costo de la canasta + devaluación BCV.
class _InflacionAnchor extends ConsumerWidget {
  const _InflacionAnchor({required this.days, required this.onGoToBasket});

  final int days;
  final VoidCallback onGoToBasket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    final ink = VeColors.of(context);

    // Inflación personal de la CANASTA (ponderada por costo, §4 del web).
    final b = basketInflation(store.basket, store.products, days: days);
    // Todos los productos con ≥2 registros en el rango (promedio simple).
    final prod = productsInflation(store.products, days: days);
    // Serie de costo de la canasta (forward-fill desde el común más antiguo).
    final costSeries = basketCostSeries(
      store.basket,
      store.products,
      days: days,
    );
    // Proyección punteada DAMP (§9.7 · φ 0.85, misma semántica de predictPrice):
    // 30 días de canasta al momentum amortiguado — memoria, no promesa.
    final costProj = dampProjection([
      for (final e in costSeries) (day: e.day, value: e.cost),
    ]);
    // Devaluación del Dólar BCV (curva) — an.vesRateTimeline + an.vesDevaluation.
    final timeline = an.vesRateTimeline(
      store.snapshots
          .where((p) => p.sourceId == 'ves-bcv')
          .map(
            (s) => PriceRecord(
              id: s.day,
              price: s.rate,
              originalPrice: s.rate,
              currency: 'VES',
              quantity: 1,
              rate: s.rate,
              sourceId: 'ves-bcv',
              date: DateTime.parse(s.day),
            ),
          )
          .toList(),
    );
    final deval = an.vesDevaluation(timeline);
    final devalPoints = timeline
        .map(
          (p) => HistPoint(date: SnapshotPoint.dayKey(p.date), rate: p.price),
        )
        .toList();

    final breaks = b?.breaks ?? const <BasketBreak>[];
    final ups = [...breaks.where((e) => e.pct > 0)]
      ..sort((x, y) => y.pct.compareTo(x.pct));
    final downs = [...breaks.where((e) => e.pct < 0)]
      ..sort((x, y) => x.pct.compareTo(y.pct));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        // ── KPIs: personal · productos · devaluación (la fila de arriba).
        KpiRow(
          tiles: [
            KpiTile(
              label: 'Inflación personal',
              value: b == null ? '—' : fmtPct(b.pct),
              sub: b == null
                  ? 'canasta sin ≥2 registros'
                  : 'canasta · ${b.measured} '
                      '${b.measured == 1 ? 'producto' : 'productos'}',
              icon: Icons.local_fire_department_outlined,
              color: b == null
                  ? scheme.onSurface
                  : (b.pct > 0
                        ? ink.neg
                        : (b.pct < 0 ? ink.pos : scheme.onSurface)),
            ),
            KpiTile(
              label: 'Todos tus productos',
              value: prod == null ? '—' : fmtPct(prod.pct),
              sub: prod == null
                  ? 'sin ≥2 registros'
                  : 'promedio simple · ${prod.products}',
              icon: Icons.inventory_2_outlined,
            ),
            KpiTile(
              label: 'Devaluación del Dólar BCV',
              value: deval == null ? '—' : fmtPct(deval.pct),
              sub: deval == null
                  ? 'sin serie suficiente'
                  : 'desde ${fmtDate(deval.fromAt)}',
              icon: Icons.trending_down,
              color: ink.neg,
            ),
          ],
        ),
        if (b != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Costo de la canasta: ${fmtUSD(b.oldCost)} → ${fmtUSD(b.newCost)} · '
              'desde ${fmtDate(b.fromAt)}',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          )
        else
          VeEmpty(
            icon: LucideIcons.flame,
            title: 'Sin inflación personal medible todavía',
            sub:
                'Tu inflación personal sale de tu canasta: necesita productos con ≥2 registros '
                'dentro del rango elegido. Agrega productos a la canasta y registra sus precios.',
            action: VeBtn(
              size: VeBtnSize.sm,
              variant: VeBtnVariant.secondary,
              onPressed: onGoToBasket,
              child: const Text('Ver canasta'),
            ),
          ),
        if (b != null && b.skipped > 0)
          InlineHint(
            '${b.skipped} de ${store.basket.length} productos de la canasta sin '
            '≥2 registros en el rango: no se inventa su variación.',
            icon: Icons.rule,
          ),
        if (costSeries.length >= 2) ...[
          const SizedBox(height: 10),
          PanelCard(
            title: 'Costo de la canasta (USD)',
            subtitle: coverageText(
              rangeLabel: rangeName(days),
              requestedDays: days,
              points: costSeries.length,
              first: costSeries.first.day,
              sinceSubject: 'canasta',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // v20.4: VeTimelineChart — área real + proyección PUNTEADA
                // (DAMP φ 0.85) que se distingue a la vista de la serie real.
                VeTimelineChart(
                  height: 184,
                  margin: EdgeInsets.zero,
                  xLabel: (t) => DateFormat('dd/MM').format(t),
                  yLabel: (v) => fmtNum(v, decimals: 0),
                  semantic: 'Costo de la canasta en dólares',
                  tooltipBuilder: (t, rows) => TipBox(
                    main: rows.isEmpty ? '' : rows.first.$2,
                    sub: fmtDayLabel(t),
                    bg: scheme.primary,
                    fg: scheme.onPrimary,
                  ),
                  series: [
                    VeTimelineSeries(
                      name: 'Canasta',
                      points: [
                        for (final p in costSeries)
                          VeTimelinePoint(p.day, p.cost),
                      ],
                      color: ink.manual,
                      area: true,
                      format: fmtUSD,
                    ),
                    if (costProj != null)
                      VeTimelineSeries(
                        name: 'Proyección 30 d',
                        points: [
                          for (final p in costProj.points)
                            VeTimelinePoint(p.day, p.value),
                        ],
                        color: ink.warn,
                        dashed: true,
                        dashPattern: const <double>[6, 4],
                        width: 1.6,
                        format: fmtUSD,
                      ),
                  ],
                ),
                if (costProj != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Línea punteada: proyección 30 días con memoria amortiguada '
                      '(φ 0,85 · ${fmtPct(costProj.dailyPct, decimals: 2)}/día). '
                      'Es una lectura del momentum, no una promesa.',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (ups.isNotEmpty || downs.isNotEmpty) ...[
          const SizedBox(height: 10),
          PanelCard(
            title: 'Desglose por producto',
            subtitle: 'Los que más movieron tu canasta en ${rangeName(days)}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Sin subidas registradas en el rango.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                for (final e in ups.take(5))
                  LedgerRow(
                    label: e.name,
                    value: fmtPct(e.pct),
                    valueColor: ink.neg,
                  ),
                if (downs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'MAYORES BAJADAS',
                    style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
                  ),
                ],
                for (final e in downs.take(5))
                  LedgerRow(
                    label: e.name,
                    value: fmtPct(e.pct),
                    valueColor: ink.pos,
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (deval != null)
          PanelCard(
            title: 'Devaluación del Dólar BCV (serie diaria)',
            subtitle: coverageText(
              rangeLabel: 'Serie del Dólar BCV',
              requestedDays: days,
              points: devalPoints.length,
              first: devalPoints.isEmpty
                  ? null
                  : DateTime.tryParse(devalPoints.first.date),
              sinceSubject: 'Dólar BCV',
            ),
            // v20.4: VeTimelineChart en lugar de syncfusion.
            child: VeTimelineChart(
              height: 184,
              margin: EdgeInsets.zero,
              xLabel: (t) => DateFormat('dd/MM').format(t),
              yLabel: (v) => fmtNum(v, decimals: 0),
              semantic: 'Devaluación diaria del Dólar BCV',
              tooltipBuilder: (t, rows) => TipBox(
                main: 'Dólar BCV ${rows.isEmpty ? '' : rows.first.$2}',
                sub: fmtDayLabel(t),
                bg: scheme.primary,
                fg: scheme.onPrimary,
              ),
              series: [
                VeTimelineSeries(
                  name: 'Dólar BCV',
                  points: [
                    for (final p in devalPoints)
                      VeTimelinePoint(DateTime.parse(p.date), p.rate),
                  ],
                  color: ink.manual,
                  area: true,
                  format: fmtRate,
                ),
              ],
            ),
          )
        else
          InlineHint(
            'Sin snapshots suficientes: la serie local se construye cada día '
            'que la app consulta tasas (máx 180 días).',
            icon: Icons.hourglass_empty,
          ),
        // Heatmap de devaluación (§9.7 · calendario 6 m pictórico — cierra D2):
        // % diario del BCV en calendario; rojo=subida (devaluación), verde=baja.
        // v19.8: solo meses con datos — nada de media pantalla de cuadros vacíos.
        HeatmapCalendar(
          data: devaluationDaily(
            store.snapshots.where((p) => p.sourceId == 'ves-bcv').toList(),
          ),
        ),
        if (prod == null && b == null)
          InlineHint(
            'Tu inflación por productos necesita ≥2 registros en el rango: '
            'registra precios en Productos para medir variaciones.',
            icon: Icons.rule,
          ),
      ],
    );
  }
}
