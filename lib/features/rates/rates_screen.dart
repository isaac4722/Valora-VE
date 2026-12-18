/// ─── Tasas (v27) ───────────────────────────────────────────────────────────
/// La cotización completa vive en su propia pantalla: el Inicio solo enseña
/// la tasa protagonista y una salida clara hacia aquí. Mantiene las fuentes
/// del país, las tasas propias con nombre y la edición manual inline.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/ve_theme.dart';
import '../../data/rate_history.dart' show snapshotSeries;
import '../../data/store.dart';
import '../../widgets/rate_sheet.dart';
import '../../widgets/ui.dart';
import '../../providers/providers.dart';

class RatesScreen extends ConsumerWidget {
  const RatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final country = CountryX.from(store.settings.country);
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _RatesHeader(),
            // v42 (pedido del dueño): el conversor de CUALQUIER par manda en
            // la pantalla — antes había que buscar la fila de la fuente y
            // deducir el cruce. La tasa efectiva (directa, cruzada o manual)
            // se lee de un vistazo y se puede fijar a mano.
            _PairHero(initialFrom: country.currency, initialTo: Currency.usd),
            const SizedBox(height: 22),
            RatesBoard(),
            const SizedBox(height: 18),
            const _ManualPairsSection(),
            const SizedBox(height: 18),
            const _WeekLine(),
            const SizedBox(height: 8),
            const _ProvidersLine(),
          ],
        ),
      ),
    );
  }
}

/// Héroe de la pantalla (v42): dos divisas, su tasa efectiva y la puerta a
/// la tasa manual del par. Es la respuesta directa a «¿cuánto es 1 COP en
/// VES?» sin recorrer la lista de fuentes.
class _PairHero extends ConsumerStatefulWidget {
  const _PairHero({required this.initialFrom, required this.initialTo});

  final Currency initialFrom;
  final Currency initialTo;

  @override
  ConsumerState<_PairHero> createState() => _PairHeroState();
}

class _PairHeroState extends ConsumerState<_PairHero> {
  late Currency _from = widget.initialFrom;
  late Currency _to = widget.initialTo;

  void _swap() => setState(() {
    final f = _from;
    _from = _to;
    _to = f;
  });

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(appStoreProvider);
    final ctx = store.contextOf();
    final plan = ctx.plan(_from, _to);
    final rate = plan?.rate ?? 0;
    final manual = ctx.manualPair(_from, _to);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: context.ve.colorScheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CUALQUIER PAR',
            style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PairSide(
                  label: 'De',
                  value: _from,
                  // v42 (Goldfish R-4): elegir la misma divisa invierte el
                  // par en vez de dejar «— USD» y un botón manual inválido.
                  onChanged: (c) => setState(() {
                    if (c == _to) {
                      // v43 (Goldfish P1): invertir con temporal — sin él el
                      // par degeneraba a X→X y se perdía la divisa original.
                      final prev = _from;
                      _from = _to;
                      _to = prev;
                    } else {
                      _from = c;
                    }
                  }),
                ),
              ),
              IconButton(
                tooltip: 'Invertir el par',
                onPressed: _swap,
                icon: const Icon(LucideIcons.arrowLeftRight, size: 16),
              ),
              Expanded(
                child: _PairSide(
                  label: 'A',
                  value: _to,
                  onChanged: (c) => setState(() {
                    if (c == _from) {
                      final prev = _from;
                      _from = _to;
                      _to = prev;
                    } else {
                      _to = c;
                    }
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '1 ${_from.code} =',
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              rate > 0
                  ? '${fmtNum(rate, decimals: rate < 0.01 ? 6 : 4)} ${_to.code}'
                  : '— ${_to.code}',
              style: VeText.displayNum(
                30,
                color: rate > 0 ? scheme.onSurface : scheme.onSurfaceVariant,
                weight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            manual != null
                ? 'Tasa manual tuya · el inverso se calcula solo'
                : (plan?.direct == true
                      ? 'Tasa directa de la fuente'
                      : 'Tasa cruzada por USD · el inverso se calcula solo'),
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          // v47 (B-9): mismo par — la UI honesta sustituye los botones por
          // UNA línea de guía (país US nace USD/USD: «1 USD = — USD» con el
          // botón muerto sin explicación violaba §1).
          if (_from == _to)
            Text(
              'Elige dos divisas distintas para fijar una tasa',
              style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
            )
          else
            Row(
              children: [
                Expanded(
                  child: VeBtn(
                    variant: VeBtnVariant.secondary,
                    size: VeBtnSize.sm,
                    icon: LucideIcons.pencil,
                    enabled: _from != _to,
                    onPressed: () => showManualPairEditor(
                      context,
                      ref: ref,
                      from: _from,
                      to: _to,
                      current: manual,
                    ),
                    child: Text(
                      manual != null
                          ? 'Editar tasa manual'
                          : 'Fijar tasa manual',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (manual != null)
                  VeBtn(
                    variant: VeBtnVariant.ghost,
                    size: VeBtnSize.sm,
                    onPressed: () => store.setManualPairRate(_from, _to, 0),
                    child: const Text('Quitar'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PairSide extends StatelessWidget {
  const _PairSide({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final Currency value;
  final ValueChanged<Currency> onChanged;

  @override
  Widget build(BuildContext context) {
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
        const SizedBox(height: 4),
        CurrencySelect(value: value, onChanged: onChanged),
      ],
    );
  }
}

/// Editor simple de tasa de par: «1 COP = ___ VES». Sin pasos intermedios.
Future<void> showManualPairEditor(
  BuildContext context, {
  required WidgetRef ref,
  required Currency from,
  required Currency to,
  double? current,
}) {
  final ctrl = TextEditingController(
    text: current == null ? '' : fmtNum(current, decimals: 6),
  );
  return showVeSheet<void>(
    context: context,
    title: 'Tasa manual del par',
    builder: (ctx) => StatefulBuilder(
      // v44 (Goldfish B-9): el chrome de showVeSheet YA reserva el IME —
      // el Padding interno duplicaba la franja muerta del teclado.
      builder: (ctx, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Escribe cuánto vale 1 ${from.code} en ${to.code}.',
            style: TextStyle(
              fontSize: 13.5,
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '1 ${from.code} =',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MoneyField(
                  controller: ctrl,
                  autofocus: true,
                  maxDecimals: 6,
                  hintText: '0,00',
                ),
              ),
              const SizedBox(width: 8),
              Text(
                to.code,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Se usa para este par y para su inverso (${from.code} ↔ ${to.code}). '
            'Las demás conversiones siguen su fuente.',
            style: TextStyle(
              fontSize: 11,
              height: 1.35,
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
    footer: Builder(
      builder: (sheetCtx) => Row(
        children: [
          Expanded(
            child: VeBtn(
              variant: VeBtnVariant.secondary,
              expands: true,
              onPressed: () => Navigator.of(sheetCtx).pop(),
              child: const Text('Cancelar'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: VeBtn(
              variant: VeBtnVariant.primary,
              expands: true,
              icon: LucideIcons.check,
              onPressed: () {
                final v = parseLocaleNum(ctrl.text);
                if (v == null || v <= 0) {
                  showToast(sheetCtx, 'Escribe una tasa mayor que 0');
                  return;
                }
                ref.read(appStoreProvider).setManualPairRate(from, to, v);
                Navigator.of(sheetCtx).pop();
                showToast(
                  sheetCtx,
                  'Tasa guardada: 1 ${from.code} = '
                  '${fmtNum(v, decimals: 4)} ${to.code}',
                  kind: ToastKind.ok,
                );
              },
              child: const Text('Guardar'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Lista de tasas de par guardadas (v42): cada fila dice el cruce y su
/// valor; el icono la quita.
class _ManualPairsSection extends ConsumerWidget {
  const _ManualPairsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final pairs = store.data.manualPairRates;
    if (pairs.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader('Tus tasas de par', hint: 'Las que fijaste a mano'),
        const SizedBox(height: 6),
        for (final e in pairs.entries)
          Row(
            children: [
              Expanded(
                child: Text(
                  '1 ${e.key.split('/').first} = '
                  '${fmtNum(e.value, decimals: 4)} ${e.key.split('/').last}',
                  style: TextStyle(fontSize: 13.5, color: scheme.onSurface),
                ),
              ),
              VeIconBtn(
                icon: LucideIcons.trash2,
                size: 36,
                iconSize: 15,
                label: 'Quitar tasa ${e.key}',
                onTap: () {
                  final parts = e.key.split('/');
                  if (parts.length != 2) return;
                  store.setManualPairRate(
                    CurrencyX.from(parts[0]),
                    CurrencyX.from(parts[1]),
                    0,
                  );
                },
              ),
            ],
          ),
      ],
    );
  }
}

class _RatesHeader extends ConsumerWidget {
  const _RatesHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VeIconBtn(
                icon: LucideIcons.arrowLeft,
                label: 'Volver',
                // v32: atrás y ajustes grandes y centrados (orden del dueño).
                size: 40,
                iconSize: 18,
                onTap: () => context.canPop() ? context.pop() : context.go('/'),
              ),
              const Spacer(),
              VeIconBtn(
                icon: LucideIcons.settings2,
                label: 'Configurar tasas',
                size: 40,
                iconSize: 18,
                onTap: () => context.go('/ajustes'),
              ),
            ],
          ),
          Text(
            'Tasas',
            style: VeText.displayNum(
              30,
              color: scheme.onSurface,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Lo que vale tu dinero hoy, según la fuente que elijas.',
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ProvidersLine extends ConsumerWidget {
  const _ProvidersLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    final providers = store.board.providers;
    final degraded = store.board.degraded;
    if (providers.isEmpty && degraded.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          [
            if (providers.isNotEmpty) 'Responden: ${providers.join(' · ')}',
            if (degraded.isNotEmpty) 'Sin respuesta: ${degraded.join(' · ')}',
          ].join('  ·  '),
          maxLines: 2,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _SectionHeader extends ConsumerWidget {
  const _SectionHeader(this.title, {this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return VeEyebrow(hint: hint, child: Text(title.toUpperCase()));
  }
}

class _WeekLine extends ConsumerWidget {
  const _WeekLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    final activeId = store.sourceFor(Currency.ves);
    if (activeId.isEmpty) return const SizedBox.shrink();
    final pts = snapshotSeries(store.snapshots, activeId, 7);
    if (pts.length < 2) return const SizedBox.shrink();
    final values = pts.map((p) => p.rate).toList();
    // v45 (Goldfish): restaurado el fix v44 (COD-8/H-3) que v44.1 pisó al
    // re-maquetar WeekSpark a línea — el penúltimo punto de una serie con
    // huecos puede ser de hace 2-4 días y «Ayer» mentía.
    final prevPoint = pts[pts.length - 2];
    final hoyKey = SnapshotPoint.dayKey(DateTime.now());
    final ayerKey = SnapshotPoint.dayKey(
      DateTime.now().subtract(const Duration(days: 1)),
    );
    final prevDay = DateTime.parse(prevPoint.day);
    // Las tres ramas con el MISMO separador y en mayúscula como el resto
    // del panel (labelCaps + iniciales de barra).
    final prevLabel = prevPoint.day == hoyKey
        ? 'Hoy '
        : prevPoint.day == ayerKey
        ? 'Ayer '
        : '${kDias[prevDay.weekday - 1].substring(0, 3).toUpperCase()}. ';
    final labels = [
      for (final p in pts)
        kDias[DateTime.parse(p.day).weekday - 1].substring(0, 1).toUpperCase(),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Últimos 7 días',
                  style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
                ),
              ),
              Text(
                prevLabel,
                style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
              ),
              VeNum(
                fmtRate(prevPoint.rate),
                style: VeText.displayNum(
                  13.5,
                  color: scheme.onSurface,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // v45 (Goldfish): la línea es CustomPaint mudo para TalkBack —
          // v46 (COD-4): el rótulo viaja por el parámetro del kit — un
          // solo nodo Semantics (antes: doble envoltorio redundante).
          VeSparkline(
            data: values,
            tone: VeChartTone.pos,
            height: 92,
            semantic: 'Tasa de los últimos 7 días',
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final l in labels)
                Expanded(
                  child: Text(
                    l,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ─── Lista de Cotización (v19.0, orden del dueño) ────────────────────────────
/// Agrupada por divisa base: sección USD (Dólar BCV · Promedio · Manual ·
/// TRM · Mercado · USDT · Brasil · Banxico) y sección EUR (aristas del
/// euro). Cada fila es un RateTile: [Bandera] [Nombre] [Precio + símbolo]
/// con el color de categoría establecido. La fila Manual del país siempre
/// está visible: el lápiz (o el toque, si no hay valor) abre el editor
/// INLINE — la tasa manual se fija desde aquí, sin ir a Ajustes.
class RatesBoard extends ConsumerWidget {
  const RatesBoard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final poller = ref.watch(ratesPollerProvider);
    final scheme = Theme.of(context).colorScheme;
    final country = CountryX.from(store.settings.country);
    final ctx = store.contextOf();
    final manualId = '${country.currency.code.toLowerCase()}-manual';
    final hasAny = !store.board.isEmpty || ctx.rates.containsKey(manualId);
    final customRates = store.data.customRates;
    final hasAnyCustom = hasAny || customRates.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          'Cotización principal',
          hint: 'Tasas de hoy y qué tasa usan tus cálculos',
        ),
        if (!hasAnyCustom)
          if (poller.offlineActive)
            // Desconexión ELEGIDA (modo offline): cloud_off + guía local.
            OfflineState(
              'Modo sin conexión activo',
              hint:
                  'Todo corre en tu teléfono. Pega una tasa o desactiva el '
                  'modo sin conexión.',
              actionLabel: 'Tasa manual',
              onAction: () => editManualRate(context, ref, store, manualId),
            )
          else if (poller.networkBlocked || poller.offlineNet)
            // Sin red (señal viva v17.8) o red bloqueada SIN datos guardados:
            // wifi_off + salidas reales — NUNCA spinner de 7 s que va a fallar.
            OfflineState(
              'Sin conexión · sin tasas guardadas todavía',
              // v23.3 (pez 2-a P1-2): UNA línea — el claim v23.2 de «offline
              // a una línea» no había llegado a este estado (3 líneas a
              // 390 px). La salida corta conserva el mensaje y las dos
              // salidas reales siguen a un toque.
              hint: 'Todo lo demás funciona igual: pega una tasa o espera la red.',
              icon: Icons.wifi_off,
              actionLabel: poller.loading ? 'Consultando…' : 'Reintentar',
              onAction: poller.loading ? null : () => poller.retryNow(),
              secondaryLabel: 'Tasa manual',
              onSecondary: () => editManualRate(context, ref, store, manualId),
            )
          else
            // PRIMERA CARGA: spinner, cero iconografía de red.
            LoadingState(
              'Buscando tasas…',
              hint: 'Primera carga… o pega una tasa manual ya.',
              actionLabel: 'Tasa manual',
              onAction: () => editManualRate(context, ref, store, manualId),
            )
        else
          // v28 · SECCIONES con jerarquía completa (orden del dueño): cada
          // categoría tiene TÍTULO + DESCRIPCIÓN + DETALLES (filas) +
          // ACCIONES. Sin cajas ni cajas dentro de cajas: el espacio en
          // blanco y una hairline separan las secciones.
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Sección USD: todas las fuentes «1 USD = X» ──
              _RateSection(
                currency: Currency.usd,
                title: 'USD · ${Currency.usd.label}',
                description: 'Cuánto vale 1 USD. Toca una fila para usarla.',
                rows: _withHairlines(
                  _groupRows(context, ref, store, ctx, [
                    Currency.ves,
                    Currency.cop,
                    Currency.brl,
                    Currency.mxn,
                  ], country.currency),
                ),
                action: VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  icon: LucideIcons.settings2,
                  onPressed: () => context.go('/ajustes'),
                  child: const Text('Configurar fuentes'),
                ),
              ),
              // ── Tus tasas (v23 · comparativa CalculaYa): tasas propias
              // con nombre y brecha vs BCV; tocar = aplicar (mecanismo
              // manual existente, cero cambios en el core).
              if (customRates.isNotEmpty) ...<Widget>[
                _sectionDivider(),
                _RateSection(
                  currency: country.currency,
                  title: 'Tus tasas',
                  description: 'Tasas propias con nombre; tocar las aplica.',
                  rows: <Widget>[
                    for (final (i, r) in customRates.indexed) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: scheme.outlineVariant.withValues(alpha: 0.65),
                        ),
                      _CustomRateRow(
                        rate: r,
                        bcv: ctx.rate('ves-bcv'),
                        selected:
                            ctx.sel(Currency.ves) == 'ves-manual' &&
                            (store.data.manualRates['ves-manual'] ==
                                r.bsPerUsd),
                        onTap: () => store.applyCustomRate(r),
                      ),
                    ],
                  ],
                ),
              ],
              // ── Sección EUR: aristas del euro (solo si alguna tiene valor) ──
              if (_visibleSources(ctx, const [
                Currency.eur,
              ], country.currency).isNotEmpty) ...<Widget>[
                _sectionDivider(),
                _RateSection(
                  currency: Currency.eur,
                  title: 'EUR · ${Currency.eur.label}',
                  description: 'Cuánto vale 1 EUR, arista por arista.',
                  rows: _withHairlines(
                    _groupRows(context, ref, store, ctx, const [
                      Currency.eur,
                    ], country.currency),
                  ),
                  // v28.1 (hallazgo Goldfish): el patrón de 4 partes es
                  // completo en TODA sección — la acción comparte destino
                  // con la configuración de fuentes.
                  action: VeBtn(
                    variant: VeBtnVariant.ghost,
                    size: VeBtnSize.sm,
                    icon: LucideIcons.settings2,
                    onPressed: () => context.go('/ajustes'),
                    child: const Text('Configurar fuentes'),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  /// v25 «HOJA»: hairline 1 px entre filas de la lista de cotización.
  List<Widget> _withHairlines(List<Widget> rows) {
    final out = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) out.add(const Divider(height: 1, thickness: 1));
      out.add(rows[i]);
    }
    return out;
  }

  /// Fuentes visibles de [currencies]: con valor (>0) + SIEMPRE la Manual
  /// de la divisa del país (acceso rápido del dueño).
  List<RateSource> _visibleSources(
    RateContext ctx,
    List<Currency> currencies,
    Currency countryCurrency,
  ) {
    final out = <RateSource>[];
    for (final c in currencies) {
      for (final s in RateSource.sourcesFor(c)) {
        final isCountryManual =
            s.category == SourceCategory.manual && c == countryCurrency;
        if (ctx.rate(s.id) <= 0 && !isCountryManual) continue;
        out.add(s);
      }
    }
    return out;
  }

  List<Widget> _groupRows(
    BuildContext context,
    WidgetRef ref,
    AppStore store,
    RateContext ctx,
    List<Currency> currencies,
    Currency countryCurrency,
  ) {
    return <Widget>[
      for (final s in _visibleSources(ctx, currencies, countryCurrency))
        RateTile(
          sourceId: s.id,
          rate: ctx.rate(s.id),
          precision: store.settings.precision,
          selected: ctx.sel(s.currency) == s.id,
          // v34 · fix del «hace 9 horas» (hallazgo del dueño): la frescura
          // es la de la ÚLTIMA CONSULTA del tablero (fetchedAt) — la fecha
          // de publicación de la API nunca se movía al actualizar a mano.
          freshness: store.board.fetchedAt != null
              ? timeAgo(store.board.fetchedAt!)
              : (store.board.sources[s.id] == null
                    ? null
                    : timeAgo(store.board.sources[s.id]!.updatedAt)),
          // v2.0 (§5.1): aviso sutil de estatus — «Respaldo: proveedor»
          // cuando la tasa vino de una capa de respaldo, «Snapshot del …»
          // cuando se sirve el último valor guardado. Nunca en las ok.
          statusHint: () {
            final e = store.board.sources[s.id];
            if (e == null) return null;
            return switch (e.statusParsed) {
              RateStatus.degraded => e.provider.isEmpty
                  ? 'Respaldo'
                  : 'Respaldo: ${e.provider}',
              RateStatus.staleSnapshot =>
                'Snapshot del ${e.updatedAt.toIso8601String().substring(0, 10)}',
              _ => null,
            };
          }(),
          onTap: () {
            if (ctx.rate(s.id) <= 0) {
              // Manual sin valor: el editor ES la activación.
              editManualRate(context, ref, store, s.id);
              return;
            }
            store.setRateSource(s.currency, s.id);
          },
          onEdit: s.category == SourceCategory.manual
              ? () => editManualRate(context, ref, store, s.id)
              : null,
        ),
    ];
  }
}

/// Separador ENTRE secciones (v28): espacio en blanco + hairline + espacio.
/// La frontera se siente sin dibujar una sola caja.
Widget _sectionDivider() => const Padding(
  padding: EdgeInsets.symmetric(vertical: 22),
  child: Divider(height: 1, thickness: 1),
);

/// Sección de la cotización (v28 · orden del dueño): las cuatro partes en
/// orden — TÍTULO (bandera + nombre), DESCRIPCIÓN del título, DETALLES (las
/// filas con la información importante) y BOTONES DE ACCIÓN. La sección NO
/// dibuja caja alguna: nada de cajas dentro de cajas; la jerarquía la
/// construyen la tipografía (título display 17), el espacio y las hairlines.
class _RateSection extends StatelessWidget {
  const _RateSection({
    required this.currency,
    required this.title,
    required this.description,
    required this.rows,
    this.action,
  });

  final Currency currency;
  final String title;

  /// Una frase que dice qué es la sección (una línea, sin recorte).
  final String description;
  final List<Widget> rows;

  /// Acciones de la sección (p. ej. «Configurar fuentes»), bajo los detalles.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flag(currency, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  maxLines: 1,
                  style: VeText.displayNum(
                    17,
                    color: scheme.onSurface,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            description,
            maxLines: 1,
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 12),
        ...rows,
        if (action != null) ...[const SizedBox(height: 12), action!],
      ],
    );
  }
}

/// Editor manual inline: guarda y ACTIVA la fuente del país (v27).
Future<void> editManualRate(
  BuildContext context,
  WidgetRef ref,
  AppStore store,
  String sourceId,
) async {
  final s = RateSource.of(sourceId);
  if (s == null) return;
  final saved = await showManualRateEditor(
    context,
    ref: ref,
    sourceId: sourceId,
  );
  if (saved && context.mounted) {
    store.setRateSource(s.currency, s.id);
  }
}

/// Fila de tasa propia (v23 · v34): nombre en la tinta MANUAL (morado —
/// el color dice el tipo, sin sello de texto) + GapChip de brecha vs
/// Dólar BCV (v51: el doc aún decía «vs BCV»)
/// + valor tabular a la derecha; seleccionada lleva el check morado.
/// Mismo ritmo vertical que RateTile.
class _CustomRateRow extends ConsumerWidget {
  const _CustomRateRow({
    required this.rate,
    required this.bcv,
    required this.selected,
    required this.onTap,
  });

  final CustomRate rate;
  final double bcv;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;
    final gap = bcv > 0 ? (rate.bsPerUsd / bcv - 1) * 100 : null;
    // v46 (COD-B1): la fila activa de TUS TASAS anuncia «selected» (el
    // check morado era solo visual; patrón B-3 v45).
    return Semantics(
      button: true,
      selected: selected,
      label: rate.name,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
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
                              rate.name,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: ink.manual,
                              ),
                            ),
                          ),
                        ),
                        if (selected) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: ink.manual,
                          ),
                        ],
                      ],
                    ),
                    if (gap != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: GapChip(gapPct: gap),
                      ),
                  ],
                ),
              ),
              Text(
                '${fmtRate(rate.bsPerUsd)} Bs',
                style: VeText.displayNum(
                  17,
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «Divisas del foco» (patrón dp6): grid 2-col de MiniRateCard con bandera,
/// tasa activa y tinte por categoría. Tap → HOJA DE FUENTES de esa divisa
/// (nueva: radio de fuente con monto «1 {base} = X»; la manual lleva a
/// Ajustes). «Ir al conversor» queda en el encabezado de la sección.
