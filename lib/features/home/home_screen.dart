/// ─── Inicio (v28 · equivalencia) ──────────────────────────────────────────
/// Una pantalla de inicio de verdad: el ojo cae en UNA cifra (la equivalencia
/// «1 USD = X Bs» de la fuente activa del país — BCV por defecto, cambiable
/// en Ajustes), luego en las cuatro acciones que usa la gente y después en su
/// mes. Sin gráfica, sin paralelo en pequeño y sin ningún otro dato en la
/// tarjeta (v28 · orden del dueño). Cada bloque se explica solo y cabe en
/// 390 px.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics.dart' show groupPurchasesByStore, storeKeyOf;
import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../providers/app_state.dart';
import '../../widgets/app_router.dart' show kHeroRateKey;
import '../../widgets/ui.dart';
// v32: la lupa salió del header — el import del command palette muere aquí
// (el sidebar de escritorio sigue teniendo su ⌘K propio).
import '../shell/main_shell.dart' show toggleVeTheme, veEffectiveDark;
import '../shell/notifs_center.dart' show showNotificationCenter;
import '../rates/rate_sheet.dart' show editManualRate, rateStampDate;

import 'package:valorave/providers/providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final poller = ref.watch(ratesPollerProvider);
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(appStoreProvider);
    // v42 (personalización del dueño): la tarjeta principal del Inicio se
    // elige en Ajustes → Apariencia. Las otras dos siguen abajo, en orden.
    final String homeCard = store.settings.homeCard;
    final Widget hero = switch (homeCard) {
      'mes' => _HomeCard(child: _MonthSummary()),
      'actividad' => _HomeCard(child: _RecentActivity()),
      _ => _RateCard(poller: poller),
    };

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: RefreshIndicator(
        onRefresh: () => poller.refreshNow(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            const _HomeHeader(),
            const SizedBox(height: 18),
            hero,
            const SizedBox(height: 22),
            const _QuickActions(),
            const SizedBox(height: 22),
            // v34 (orden del dueño): «Tu mes» y «Actividad reciente» viven
            // en TARJETAS SEPARADAS — misma piel del héroe (superficie +
            // hairline + radio 16) para que cada bloque se lea como su
            // propia unidad, con jerarquía y centrado internos.
            if (homeCard != 'mes') ...[
              _HomeCard(child: _MonthSummary()),
              const SizedBox(height: 12),
            ],
            if (homeCard != 'actividad') _HomeCard(child: _RecentActivity()),
            if (homeCard != 'tasa') ...[
              const SizedBox(height: 12),
              _RateCard(poller: poller),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de sección del Inicio (v34 · orden del dueño): la misma piel del
/// héroe — superficie, hairline y radio 16 — para que «Tu mes» y
/// «Actividad reciente» sean bloques hermanos, separados y jerárquicos.
class _HomeCard extends StatelessWidget {
  const _HomeCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: context.ve.colorScheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

/// Cabecera: saludo + acciones que importan (avisos, tema, ajustes).
/// v32: SIN lupa (orden del dueño). Ajustes queda a un toque en la
/// cabecera y también en Más (v27.3).
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(appStoreProvider);
    final unread = store.notifs.any((n) => !n.read);
    final dark = veEffectiveDark(ref);

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        saludo(DateTime.now()),
                        maxLines: 1,
                        style: VeText.displayNum(
                          30,
                          color: scheme.onSurface,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              VeIconBtn(
                icon: LucideIcons.bell,
                label: 'Avisos',
                dot: unread,
                // v63 (G-B9): el punto rojo llega al árbol semántico —
                // TalkBack distingue «Avisos» vacío de «hay avisos sin leer».
                dotLabel: unread ? 'Avisos, hay avisos sin leer' : null,
                // v32 (orden del dueño): header de Inicio SIN lupa — la
                // búsqueda vive en el sidebar de escritorio (⌘K) y muere en
                // el móvil. Los iconos que quedan son GRANDES (40/18) y
                // quedan centrados contra el bloque del saludo.
                size: 40,
                iconSize: 18,
                onTap: () => showNotificationCenter(context, ref),
              ),
              const SizedBox(width: 2),
              VeIconBtn(
                icon: dark ? LucideIcons.sun : LucideIcons.moon,
                label: dark ? 'Tema claro' : 'Tema oscuro',
                size: 40,
                iconSize: 18,
                onTap: () => toggleVeTheme(ref),
              ),
              const SizedBox(width: 2),
              VeIconBtn(
                icon: LucideIcons.settings,
                label: 'Ajustes',
                size: 40,
                iconSize: 18,
                onTap: () => context.go('/ajustes'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tarjeta protagonista (v28 · orden del dueño): UNA sola moneda y su
/// equivalencia — «1 USD = X Bs» — de la fuente activa del país (BCV por
/// defecto, configurable en Ajustes → Tasas). Sin gráfica, sin paralelo y
/// sin ningún otro dato: la conversión, la comparación VS ayer y las dos
/// salidas (Convertir · Ver tasas). El nombre de la tasa aparece UNA sola
/// vez y en una sola forma, conservando siempre «Oficial».
class _RateCard extends ConsumerWidget {
  const _RateCard({required this.poller});

  final RatesPoller poller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(appStoreProvider);
    final country = CountryX.from(store.settings.country);
    final activeId = store.sourceFor(country.currency);
    final s = RateSource.of(activeId);
    final e = store.board.sources[activeId];
    final ctx = store.contextOf();
    final manualRate = ctx.rate(activeId);
    // v59: fuera del conversor manda la precisión EFECTIVA (redondeo por
    // defecto; la escala elegida pinta toda la app solo con el toggle de
    // Ajustes activado).
    final precision = store.settings.effectivePrecision;

    if (s == null || (e == null && manualRate <= 0)) {
      return _RateEmpty(poller: poller, country: country);
    }
    final double displayRate = e?.rate ?? manualRate;

    // Fase 2 · regla de frescura única (rateStampDate, en la biblioteca de
    // tasas — antes una copia local gemela de la del Conversor).
    final DateTime freshnessAt =
        rateStampDate(
          category: s.category,
          entry: e,
          fetchedAt: store.board.fetchedAt,
        ) ??
        DateTime.now();

    // Fase 2 · regla del finde (provider_rules.referenceRateDay): «VS ayer»
    // compara contra la última tasa PUBLICADA antes de hoy — en lunes/finde
    // los oficiales no tienen punto de ayer (sábado/domingo se sellan bajo
    // el viernes), así que el día exacto cede ante el último punto real.
    final corteHoy = SnapshotPoint.dayKey(DateTime.now());
    SnapshotPoint? yest;
    for (final p in store.snapshots) {
      if (p.sourceId != activeId || p.day.compareTo(corteHoy) >= 0) continue;
      if (yest == null || p.day.compareTo(yest.day) > 0) yest = p;
    }
    final double? vsAyer = (yest != null && yest.rate > 0)
        ? (displayRate / yest.rate - 1) * 100
        : null;

    // v34 · código de colores del dueño: el nombre va SOLO («BCV», sin la
    // etiqueta secundaria «· Oficial») y pintado con la tinta de su
    // categoría — verde oficial · rojo mercado · naranja promedio · morado
    // manual. El tipo lo dice el color.
    final Color nombreInk = s.category.textInk(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: context.ve.colorScheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Nombre de la tasa (color de su tipo) + frescura ──
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    s.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: nombreInk,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (poller.loading)
                // v63 (G-B2): el estado vivo del héroe se ANUNCIA —
                // TalkBack oye que la app está actualizando (residual de
                // G5 en un archivo que la ronda v62 no barró).
                Semantics(
                  liveRegion: true,
                  label: 'Actualizando tasas…',
                  child: const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 1.8),
                  ),
                )
              else
                Text(
                  timeAgo(freshnessAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          // ── La equivalencia (héroe): 1 USD = 915,38 Bs ──
          // El «=» como pieza gráfica en tinta primaria compone la
          // lectura de conversión: jamás se lee «BCV a 900 USD».
          Semantics(
            label:
                '1 ${s.base.code} igual a ${fmtRatePrecise(displayRate, precision)} ${s.quote.code}',
            // v62 (G6): la etiqueta RESUME la lectura — sin aislamiento
            // TalkBack leía el resumen y luego los textos crudos («1 USD»,
            // «=», la cifra y «Bs») en el dato más importante de la app.
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                // Baseline (v28.1 · hallazgo Goldfish): la cifra y el «=»
                // de 30 comparten línea de base con «1 USD» y «Bs» de 17 —
                // lectura tipográfica firme, sin piezas flotando.
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '1 ${s.base.code}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '=',
                    style: VeText.displayNum(
                      30,
                      color: scheme.primary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    fmtRatePrecise(displayRate, precision),
                    key: kHeroRateKey,
                    style: VeText.displayNum(30, color: scheme.onSurface),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    s.quote.symbol,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // ── Composición VS + porcentaje (vs ayer) ──
          Row(
            children: [
              Text(
                'VS',
                style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 8),
              if (vsAyer != null) ...[
                Container(width: 1, height: 12, color: scheme.outlineVariant),
                const SizedBox(width: 8),
                TrendBadge(vsAyer),
                const SizedBox(width: 6),
                Text(
                  'ayer',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ] else
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'sin dato del día anterior',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: VeBtn(
                  variant: VeBtnVariant.primary,
                  onPressed: () => context.go('/conversor'),
                  child: const Text('Convertir'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: VeBtn(
                  variant: VeBtnVariant.secondary,
                  onPressed: () => context.push('/tasas'),
                  child: const Text('Ver tasas'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RateEmpty extends ConsumerWidget {
  const _RateEmpty({required this.poller, required this.country});

  final RatesPoller poller;
  final Country country;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(appStoreProvider);
    final manualId = '${country.currency.code.toLowerCase()}-manual';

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
            'Tasa del día',
            style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          // v63 (G-B2): estado vivo — el título cambia solo y antes era
          // mudo para TalkBack.
          Semantics(
            liveRegion: true,
            child: Text(
              poller.loading ? 'Buscando tasas…' : 'Sin tasa todavía',
              style: VeText.displayNum(
                30,
                color: scheme.onSurface,
                weight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            poller.offlineNet
                ? 'Sin red. Pega una tasa manual y sigue trabajando.'
                : 'Cuando llegue el tablero, la cifra aparece aquí.',
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: VeBtn(
                  variant: VeBtnVariant.secondary,
                  onPressed: poller.loading ? null : () => poller.retryNow(),
                  child: const Text('Reintentar'),
                ),
              ),
              // v28.1 (hallazgo Goldfish): el botón «Tasa manual» SOLO si la
              // fuente manual existe para la divisa del país (p. ej. no hay
              // 'usd-manual' para el país Global).
              if (RateSource.of(manualId) != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: VeBtn(
                    variant: VeBtnVariant.ghost,
                    onPressed: () =>
                        editManualRate(context, ref, store, manualId),
                    child: const Text('Tasa manual'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Cuatro acciones de uso diario, con icono y etiqueta. Sin cajas: el aire
/// y el icono bastan; el blanco de toque es de 48 px.
class _QuickActions extends ConsumerWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = <_QuickAction>[
      _QuickAction(
        icon: LucideIcons.arrowLeftRight,
        label: 'Convertir',
        onTap: () => context.go('/conversor'),
      ),
      _QuickAction(
        icon: LucideIcons.shoppingCart,
        label: 'Lista',
        onTap: () => context.go('/lista'),
      ),
      _QuickAction(
        icon: LucideIcons.package,
        label: 'Precios',
        onTap: () => context.go('/productos'),
      ),
      _QuickAction(
        icon: LucideIcons.landmark,
        label: 'Cuentas',
        onTap: () => context.push('/cuentas'),
      ),
    ];
    return Row(
      children: [
        for (final a in actions) ...[
          Expanded(child: _QuickActionButton(action: a)),
          if (a != actions.last) const SizedBox(width: 6),
        ],
      ],
    );
  }
}

class _QuickAction {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _QuickActionButton extends ConsumerWidget {
  const _QuickActionButton({required this.action});

  final _QuickAction action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: action.label,
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: context.ve.colorScheme.muted,
                  shape: BoxShape.circle,
                  // v27.3: límite visible en los accesos rápidos, no en toda la UI.
                  border: Border.all(color: context.ve.colorScheme.border),
                ),
                // v28.1: icono en la escala title (17) — el tamaño canónico
                // de iconos de acción, centrado en su caja circular.
                child: Icon(
                  action.icon,
                  size: 17,
                  color: context.ve.colorScheme.foreground,
                ),
              ),
              const SizedBox(height: 7),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  action.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Resumen del mes: una cifra, cuántas compras y dónde se gastó. Si hay
/// presupuesto, la barra dice cuánto queda sin convertirse en otro gráfico.
/// E9 (Fase 4 · Informe 1 §3.1): la cifra suma paidUSD — el monto PAGADO
/// real que el usuario declaró en cada compra (decisión de producto), no
/// el total teórico de la lista.
class _MonthSummary extends ConsumerWidget {
  const _MonthSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final purchases = store.purchases
        .where((p) => p.date.year == now.year && p.date.month == now.month)
        .toList();
    final spent = purchases.fold<double>(0, (a, p) => a + p.paidUSD);
    // D6 (Fase 3): agrupado por tienda del helper único (métrica paidUSD de
    // la vista — decisión E9; clave recortada, vacío → «Sin tienda»).
    final top = groupPurchasesByStore(
      purchases,
      valueOf: (p) => p.paidUSD,
      keyOf: storeKeyOf,
    );
    final budgetCurrency = CurrencyX.from(store.data.budget.currency);
    final budget = store.data.budget.amount;
    // v44 (Goldfish COD-3): el gasto es USD y el tope vive en SU moneda
    // (default VES) — la barra comparaba crudo contra crudo y quedaba en
    // ~0%. Mismo patrón que la barra de Lista (budgetUsd con la tasa viva).
    final budUnits = store
        .contextOf(module: RateModule.calculator)
        .unitsPerUSD(budgetCurrency);
    final budgetUsd = (budUnits != null && budUnits > 0)
        ? budget / budUnits
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // v55: sin botón «Ver análisis» — el módulo se retiró (orden del
        // dueño); el resumen del mes se basta a sí mismo.
        VeEyebrow(
          top: 0,
          hint: 'Lo que llevas gastado en ${kMeses[now.month - 1]}.',
          child: const Text('TU MES'),
        ),
        const SizedBox(height: 2),
        if (purchases.isEmpty)
          _EmptyPanel(
            icon: LucideIcons.receiptText,
            title: 'Sin compras este mes',
            body: 'Cierra una compra en Lista y el resumen se llena solo.',
            action: 'Hacer una compra',
            onAction: () => context.go('/lista'),
          )
        else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fmtUSD(spent),
                      style: VeText.displayNum(30, color: scheme.onSurface)
                          .copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${purchases.length} ${purchases.length == 1 ? 'compra' : 'compras'}'
                        '${top.isEmpty ? '' : ' · ${top.first.key}'}',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (top.isNotEmpty)
                StoreAvatar(
                  top.first.key == 'Sin tienda' ? 'Sin tienda' : top.first.key,
                  size: 34,
                ),
            ],
          ),
          if (budget > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: budgetUsd > 0 ? (spent / budgetUsd).clamp(0, 1) : 0.0,
                minHeight: 4,
                backgroundColor: context.ve.colorScheme.muted,
                color: context.ve.colorScheme.foreground,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Presupuesto: ${fmtCurrency(budget, budgetCurrency)}',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ],
    );
  }
}

/// Últimos movimientos: tres compras, sin gráficos. La puerta al Historial
/// está en el encabezado.
class _RecentActivity extends ConsumerWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    final recents = store.purchases.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VeEyebrow(
          top: 0,
          hint: 'Lo último que guardaste en tu libro.',
          right: VeBtn(
            variant: VeBtnVariant.ghost,
            size: VeBtnSize.sm,
            onPressed: () => context.go('/historial'),
            child: const Text('Ver historial'),
          ),
          child: const Text('ACTIVIDAD RECIENTE'),
        ),
        const SizedBox(height: 2),
        if (recents.isEmpty)
          _EmptyPanel(
            icon: LucideIcons.history,
            title: 'Aún no hay movimientos',
            body:
                'Tus compras cerradas aparecen aquí, con su tasa y su tienda.',
            action: 'Ir al historial',
            onAction: () => context.go('/historial'),
          )
        else
          for (final p in recents)
            // v44 (Goldfish B-10): anuncio de botón para TalkBack con el
            // nombre real de la compra (tienda · fecha).
            Semantics(
              button: true,
              label:
                  '${(p.store ?? '').trim().isEmpty ? 'Sin tienda' : p.store} · ${fmtDate(p.date)}',
              child: InkWell(
                onTap: () => context.go('/historial'),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      StoreAvatar(
                        (p.store ?? '').trim().isEmpty
                            ? 'Sin tienda'
                            : p.store!,
                        size: 30,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                (p.store ?? '').trim().isEmpty
                                    ? 'Sin tienda'
                                    : p.store!,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${fmtDate(p.date)} · ${p.items.length} '
                                '${p.items.length == 1 ? 'artículo' : 'artículos'}',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        fmtUSD(p.totalUSD),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _EmptyPanel extends ConsumerWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // v34 (orden del dueño): el vacío se CENTRA dentro de su tarjeta —
    // icono, título, texto y salida comparten el mismo eje óptico.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          const SizedBox(height: 4),
          Icon(icon, size: 24, color: scheme.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              height: 1.45,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.center,
            child: VeBtn(
              variant: VeBtnVariant.ghost,
              size: VeBtnSize.sm,
              onPressed: onAction,
              child: Text(action),
            ),
          ),
        ],
      ),
    );
  }
}
