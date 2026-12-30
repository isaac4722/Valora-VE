/// ─── Selector de TASA visual (v19.0, orden del dueño) ────────────────────────
/// La tasa se elige con UNA forma visual en TODA la app (selector aparte del
/// selector de Moneda): filas [Bandera] [Nombre] [Precio + símbolo] con el
/// color de fondo ESTABLECIDO por categoría — oficial verde · promedio ámbar
/// · mercado rojo · manual violeta.
///
/// Piezas:
/// · [RateTile]: la fila reutilizable (Inicio · hoja · donde haga falta).
/// · [showRateSheet]: hoja modal con las fuentes de UNA divisa (conversor,
///   Lista, Ajustes). La fila Manual abre el editor INLINE: la tasa manual
///   se fija desde cualquier pantalla, sin ir a Ajustes (encargo del dueño).
/// · [showManualRateEditor]: editor MoneyField (fijar / limpiar).
/// · [showAvgPointsEditor] (v50): el Promedio ya no calcula (BCV+paralelo)/2
///   — el usuario ELIGE los puntos a promediar (Dólar BCV · USDT · Manual).
library;

import 'package:flutter/material.dart';

import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/store.dart' show AppStore;
import '../../widgets/ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/providers/providers.dart';

/// Tinta de categoría (colores establecidos de la app). v2.0: USDT con
/// su teal propio del tema (v23.2) — no es el paralelo tradicional; el
/// cruce referencial usa el verde de lo oficial bancario (Regla 2: SOLO
/// fuentes oficiales bancarias).
Color categoryInk(BuildContext context, SourceCategory cat) {
  final VeInk sem = VeColors.of(context);
  return switch (cat) {
    SourceCategory.official => sem.pos,
    SourceCategory.mixed => sem.warn,
    SourceCategory.parallel => sem.neg,
    SourceCategory.manual => sem.manual,
    SourceCategory.usdt => sem.usdt,
    SourceCategory.referential => sem.pos,
  };
}

/// Puntos ELEGIBLES del promedio (v50): fuentes VES vivas o manuales que el
/// usuario puede promediar — jamás el propio promedio. Se muestran con su
/// valor actual para decidir con la cifra a la vista.
/// v53: entra `usdt-manual` — `parseAvgPoints` (models) lo ACEPTA desde
/// v50 pero el editor no lo listaba: un respaldo con ese punto promediaba
/// EN INVISIBLE sin fila para quitarlo (y «Guardar» nacía habilitado con
/// nada marcado en pantalla).
const List<String> kAvgPointIds = [
  'ves-bcv',
  'usdt-ves',
  'ves-manual',
  'usdt-manual',
];

/// Editor de los PUNTOS del Promedio (v50 · orden del dueño): «incluir una
/// nueva de Promedio (no por API) donde el usuario seleccione los puntos a
/// promediar». Casillas con el valor de cada punto a la vista; guardar exige
/// ≥1 punto (el default Dólar BCV + USDT calza solo si queda vacío).
/// v51 (B-4): devuelve true si el usuario GUARDÓ — el caller solo
/// selecciona el Promedio con un guardado real (la cancelación ya no
/// deja la fuente activa a 0).
Future<bool> showAvgPointsEditor(
  BuildContext context, {
  required WidgetRef ref,
  required RateContext ctx,
}) async {
  final store = ref.read(appStoreProvider);
  var picks = <String>{...store.settings.avgPoints};
  final saved = await showVeSheet<bool>(
    context: context,
    title: 'Puntos del Promedio',
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Elige qué tasas promedia tu Promedio — se recalcula al momento '
              'con los puntos que tengas vivos.',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final id in kAvgPointIds)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: _AvgPointRow(
                id: id,
                rate: ctx.rate(id),
                checked: picks.contains(id),
                onChanged: (v) => setSheet(() {
                  if (v) {
                    picks.add(id);
                  } else {
                    picks.remove(id);
                  }
                }),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: VeBtn(
                  variant: VeBtnVariant.secondary,
                  expands: true,
                  onPressed: () => Navigator.of(sheetCtx).pop(false),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: VeBtn(
                  variant: VeBtnVariant.primary,
                  expands: true,
                  onPressed: picks.isEmpty
                      ? null
                      : () {
                          store.setAvgPoints(picks.toList());
                          Navigator.of(sheetCtx).pop(true);
                        },
                  child: const Text('Guardar'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return saved ?? false;
}

/// Fila de un punto del promedio: casilla + nombre con su tinta de
/// categoría + valor a la derecha.
class _AvgPointRow extends StatelessWidget {
  const _AvgPointRow({
    required this.id,
    required this.rate,
    required this.checked,
    required this.onChanged,
  });

  final String id;
  final double rate;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = RateSource.of(id);
    if (s == null) return const SizedBox.shrink();
    final has = rate > 0;
    final ink = categoryInk(context, s.category);
    // v53: dos puntos «Manual» (VES y USDT) — el rótulo dice de cuál para
    // no elegir a ciegas (la línea de abajo ya trae el par ISO).
    final name = switch (id) {
      'ves-manual' => 'Manual (VES)',
      'usdt-manual' => 'Manual (USDT)',
      _ => s.shortLabel,
    };
    return Semantics(
      button: true,
      checked: checked,
      label: '$name: ${checked ? 'incluido' : 'fuera'} del promedio',
      child: InkWell(
        onTap: () => onChanged(!checked),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: checked
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      ink.withValues(alpha: 0.16),
                      ink.withValues(alpha: 0.02),
                    ],
                  ),
                )
              : null,
          child: Row(
            children: [
              Icon(
                checked
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: checked ? ink : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: has
                            ? s.category.textInk(context)
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      has ? s.pairCode : 'Sin valor ahora',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                has ? fmtRate(rate) : '—',
                style: VeText.displayNum(
                  17,
                  color: has ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila de tasa: [Bandera] [Nombre + detalle] [Precio + símbolo], fondo con
/// el color de categoría y estado «activa» (borde + check).
///
/// v60 (orden del dueño · banderas en el menú): en [plain] — el modo del
/// MENÚ selector — la fila muestra ÚNICAMENTE el nombre junto a su
/// bandera: fuera la línea secundaria (dirección · frescura · pista) y
/// fuera todo valor de cálculo o número. La hoja completa de Tasas
/// (rates_screen) conserva el modo con detalle y cifra.
class RateTile extends ConsumerWidget {
  const RateTile({
    super.key,
    required this.sourceId,
    required this.rate,
    required this.selected,
    required this.onTap,
    this.onEdit,
    this.freshness,
    this.precision,
    this.statusHint,
    this.plain = false,
  });

  final String sourceId;

  /// Valor de la tasa (<= 0 → «sin definir», fila atenuada).
  final double rate;
  final bool selected;
  final VoidCallback onTap;

  /// Acción de edición (solo filas manuales: abre el editor inline).
  final VoidCallback? onEdit;

  /// Texto de frescura («hace 5 min») — opcional.
  final String? freshness;

  /// Decimales de la tasa (v27 · precisión elegida por el usuario).
  final int? precision;

  /// v2.0 (§5.1): aviso sutil de estatus — «Respaldo: proveedor» cuando la
  /// tasa vino de una capa de respaldo o «Snapshot del …» cuando se sirve
  /// el último valor guardado. El proveedor REAL queda a la vista.
  final String? statusHint;

  /// v60: modo MENÚ — solo bandera + nombre (sin texto secundario, sin
  /// cálculo, sin valores numéricos).
  final bool plain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final s = RateSource.of(sourceId);
    if (s == null) return const SizedBox.shrink();
    final ink = categoryInk(context, s.category);
    final has = rate > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        // v34 · código de colores del dueño: el NOMBRE lleva la tinta de su
        // categoría (verde oficial · rojo mercado · naranja promedio · morado
        // manual) y la fila ACTIVA se marca SOLO con el DIFUMINADO que se
        // desvanece hacia la derecha + el check del nombre. Sin etiquetas
        // secundarias: el color dice el tipo. v59 (orden del dueño): fuera la
        // barra de acento lateral — el degradado ya marca la selección y la
        // línea lateral era un adorno de «diseño IA».
        // v46 (COD-B1): la fila activa anuncia «selected» — TalkBack ya
        // sabe cuál está en uso (mismo patrón B-3 v45 del kit).
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: Semantics(
          button: true,
          selected: selected,
          label: s.shortLabel,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              // v62 (G9): en modo MENÚ la fila es una sola línea — sin
              // minHeight el golpe quedaba ~31 px, a más de la mitad del
              // piso 44 del producto (§9). El alto sube sin cambiar la
              // píldora visual; la hoja de Tasas (con detalle) ya respira.
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              constraints: plain
                  ? const BoxConstraints(minHeight: 44)
                  : null,
              alignment: plain ? Alignment.centerLeft : null,
              decoration: selected
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          ink.withValues(alpha: 0.16),
                          ink.withValues(alpha: 0.02),
                        ],
                      ),
                    )
                  : null,
              child: Row(
                children: <Widget>[
                  Flag(s.currency, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  s.shortLabel,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: has
                                        ? s.category.textInk(context)
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                            if (selected) ...<Widget>[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.check_circle_rounded,
                                size: 14,
                                color: ink,
                              ),
                            ],
                          ],
                        ),
                        // v34 · sin etiqueta secundaria: bajo el nombre vive
                        // SOLO la fecha de actualización (o el hint de acción
                        // si no hay valor). El tipo lo dice el color.
                        // v60 (banderas en el menú): en modo menú (plain)
                        // la fila queda en el NOMBRE pelado con su bandera —
                        // sin línea secundaria ni cifra.
                        if (!plain) ...<Widget>[
                          const SizedBox(height: 1),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              has
                                  ? '${s.pairCode} · ${freshness ?? s.detail}'
                                        '${statusHint == null ? '' : ' · $statusHint'}'
                                  : (s.category == SourceCategory.manual
                                        ? 'Fija tu tasa con el lápiz'
                                        : 'Sin tasa aún para esta fuente'),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // v60: en el menú NO se muestra ningún valor de cálculo —
                  // la cifra vive en Tasas y en el resultado del par.
                  if (!plain)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        // v61 (Goldfish): con «Aplicar en toda la app» la
                        // cifra puede traer TODOS los decimales (fmtNumFull
                        // sin techo, v60) — sin tope de ancho el Row
                        // desbordaba (17-22 caracteres tabulares a 17 px).
                        // El FittedBox del kit escala la cifra dentro del
                        // 45 % de la pantalla; el nombre (Expanded) absorbe
                        // el resto. Sin cambio visual cuando cabe.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              has
                                  ? (s.currency == Currency.eur
                                        ? fmtEurRate(rate)
                                        : (precision == null
                                              ? fmtRate(rate)
                                              : fmtRatePrecise(
                                                  rate,
                                                  precision!,
                                                )))
                                  : '—',
                              style: VeText.displayNum(
                                17,
                                color: has
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          s.quote.symbol,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  // v50: el lápiz también vive en el Promedio — abre el
                  // selector de puntos a promediar (gemelo del editor manual).
                  if (onEdit != null &&
                      (s.category == SourceCategory.manual ||
                          s.id == 'ves-avg')) ...<Widget>[
                    const SizedBox(width: 6),
                    // v23.3 (pez 2-a P1-1): pista 44×44 + Semantics — el
                    // lápiz era un blanco de ~25 dp.
                    Semantics(
                      button: true,
                      // v51 (B-3): el lápiz del Promedio anuncia lo que
                      // abre — sus PUNTOS, no «tasa manual».
                      label: s.id == 'ves-avg'
                          ? 'Editar puntos del promedio'
                          : 'Editar tasa manual',
                      child: InkWell(
                        onTap: onEdit,
                        borderRadius: BorderRadius.circular(999),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: Icon(
                              Icons.edit_outlined,
                              size: 17,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else
                    // v28 · affordance visible: chevron al final de TODA fila
                    // clicable — nunca parece texto plano (orden del dueño).
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: scheme.onSurfaceVariant.withValues(
                          alpha: has ? 0.7 : 0.35,
                        ),
                      ),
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

/// Selector de TASA (hoja modal): las fuentes de [currency] como filas
/// visuales con precio y categoría. La fila Manual abre el editor inline y
/// al guardar queda ACTIVA. [onPick] recibe el id elegido (y la hoja cierra).
///
/// v60 (orden del dueño · opción global integrada): si el módulo que abre
/// la hoja tiene una fuente DISTINTA de la global (override), la acción
/// «Seguir usando la global» vive DENTRO del selector — como la última
/// fila del menú — y ya no como un botón suelto fuera del control.
/// v60 (banderas en el menú): las filas del menú muestran ÚNICAMENTE el
/// nombre junto a su bandera — sin texto secundario ni valores.
Future<void> showRateSheet(
  BuildContext context, {
  required WidgetRef ref,
  required Currency currency,
  required RateContext ctx,
  required String currentId,
  required ValueChanged<String> onPick,
  String? title,
  // v36 (F6): si se pasa, la hoja muestra SOLO las fuentes del par
  // origen→destino (las del plan de conversión), no todas las de la divisa.
  List<String>? sourceIds,
  // v60: acción «seguir usando la global» del módulo que abre la hoja
  // (null → no hay override que ofrecer revertir).
  VoidCallback? onClearOverride,
}) async {
  final sources = <RateSource>[];
  if (sourceIds == null) {
    sources.addAll(RateSource.sourcesFor(currency));
  } else {
    for (final id in sourceIds) {
      final s = RateSource.of(id);
      if (s != null && !sources.contains(s)) sources.add(s);
    }
  }
  // v23.3 (pez 2-a P0-1): chrome unificado del kit — showVeHalfSheet
  // (radio 20, asa, cabecera 48 + ✕, cuerpo con el controlador de la hoja).
  // Antes era un showModalBottomSheet crudo con radio 20, sin asa ni ✕ y
  // cabecera artesanal: el «mismo menú» con otra piel.
  final picked = await showVeHalfSheet<String>(
    context: context,
    title: title ?? 'Fuente de tasa · ${currency.label}',
    trailing: sourceIds == null ? Flag(currency, size: 18) : null,
    builder: (sheetCtx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final s in sources)
          RateTile(
            sourceId: s.id,
            rate: ctx.rate(s.id),
            selected: s.id == currentId,
            plain: true,
            onTap: () async {
              if (s.category == SourceCategory.manual && ctx.rate(s.id) <= 0) {
                // Manual sin valor: el editor ES la selección.
                final saved = await showManualRateEditor(
                  sheetCtx,
                  ref: ref,
                  sourceId: s.id,
                );
                if (saved && sheetCtx.mounted) {
                  Navigator.of(sheetCtx).pop(s.id);
                }
                return;
              }
              if (s.id == 'ves-avg' && ctx.rate(s.id) <= 0) {
                // v50: Promedio sin valor — el editor de puntos ES la
                // selección (igual que la manual: sin puntos vivos no hay
                // promedio que elegir). v51 (B-4): solo se selecciona con
                // un GUARDADO — cancelar no deja la fuente activa a 0.
                final saved = await showAvgPointsEditor(
                  sheetCtx,
                  ref: ref,
                  ctx: ctx,
                );
                if (saved && sheetCtx.mounted) {
                  Navigator.of(sheetCtx).pop(s.id);
                }
                return;
              }
              Navigator.of(sheetCtx).pop(s.id);
            },
            onEdit: s.category == SourceCategory.manual
                ? () async {
                    final saved = await showManualRateEditor(
                      sheetCtx,
                      ref: ref,
                      sourceId: s.id,
                    );
                    if (saved && sheetCtx.mounted) {
                      Navigator.of(sheetCtx).pop(s.id);
                    }
                  }
                : (s.id == 'ves-avg'
                      // v50: el lápiz del Promedio abre el selector de
                      // puntos (Dólar BCV · USDT · Manual). v51 (B-4):
                      // la cancelación no selecciona.
                      ? () async {
                          final saved = await showAvgPointsEditor(
                            sheetCtx,
                            ref: ref,
                            ctx: ctx,
                          );
                          if (saved && sheetCtx.mounted) {
                            Navigator.of(sheetCtx).pop(s.id);
                          }
                        }
                      : null),
          ),
        // v60 (orden del dueño · opción global integrada): la salida hacia
        // la fuente global del módulo vive AQUÍ, dentro del selector.
        if (onClearOverride != null)
          _SeguirGlobalTile(
            onTap: () {
              Navigator.of(sheetCtx).pop();
              onClearOverride();
            },
          ),
        const SizedBox(height: 6),
      ],
    ),
  );
  if (picked != null) onPick(picked);
}

/// D3 (Fase 3 · Informe 2): abre la hoja de fuentes de un MÓDULO contra el
/// store — Conversor y Lista duplicaban la detección del override del
/// módulo y el cableado de onPick/onClearOverride (~50 líneas gemelas).
/// Reglas que viven AQUÍ (las mismas que cada pantalla aplicaba):
/// · onPick (v60): elegir la fuente GLOBAL limpia el override del módulo —
///   no deja un override fantasma con el mismo valor.
/// · La salida «Seguir usando la global» (v60) solo se ofrece si el módulo
///   TIENE override, y retira el override.
/// Cada pantalla conserva lo SUYO: currentId (el Conversor pasa su fuente
/// activa del plan; la Lista, su sourceFor del módulo), title y
/// sourceIds (el par directo del Conversor).
Future<void> openModuleRateSheet(
  BuildContext context, {
  required WidgetRef ref,
  required AppStore store,
  required RateModule module,
  required Currency currency,
  required RateContext ctx,
  required String currentId,
  String? title,
  List<String>? sourceIds,
}) async {
  final bool hayOverride = store.data.settings.rateSourcesByModule
      .containsKey(moduleRateKey(module.code, currency.code));
  await showRateSheet(
    context,
    ref: ref,
    currency: currency,
    ctx: ctx,
    currentId: currentId,
    title: title,
    sourceIds: sourceIds,
    onPick: (id) {
      // Elegir la fuente GLOBAL limpia el override del módulo (no deja
      // un override fantasma con el mismo valor).
      final global = store.sourceFor(currency);
      store.setModuleRateSource(module, currency, id == global ? null : id);
    },
    onClearOverride: hayOverride
        ? () => store.setModuleRateSource(module, currency, null)
        : null,
  );
}

/// v60 (orden del dueño · opción global integrada): fila de acción del
/// selector que devuelve el módulo a la fuente GLOBAL de la divisa. Es
/// una ACCIÓN (no una tasa): icono restaurar + texto — sin bandera que
/// confundir con las fuentes del menú.
class _SeguirGlobalTile extends StatelessWidget {
  const _SeguirGlobalTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: Semantics(
          button: true,
          label: 'Seguir usando la tasa global',
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              // v62 (G9): mismo golpe de 44 de las filas del menú.
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Row(
                children: <Widget>[
                  Icon(Icons.restore, size: 17, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Seguir usando la global',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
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

/// Editor simple de tasa de par: «1 COP = ___ VES». Sin pasos
/// intermedios. Devuelve true solo si se guardó una tasa (v59: la hoja de
/// pares del Conversor solo selecciona con un guardado, no con un cancelar).
Future<bool> showManualPairEditor(
  BuildContext context, {
  required WidgetRef ref,
  required Currency from,
  required Currency to,
  double? current,
}) {
  final ctrl = TextEditingController(
    text: current == null ? '' : fmtNum(current, decimals: 6),
  );
  return showVeSheet<bool>(
    context: context,
    title: 'Tasa manual del par',
    builder: (ctx) => VeDisposeOwner(
      // v68 (GF-A3 · Goldfish): el controller de esta hoja JAMÁS se
      // disponía — fuga por cada edición de tasa manual del par. El
      // contenido es dueño del ciclo de vida: dispose al desmontarse la
      // ruta, no en el pop (VeDisposeOwner, molde _RecordEditDialog v67).
      onDispose: ctrl.dispose,
      child: StatefulBuilder(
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
    ),
    footer: Builder(
      builder: (sheetCtx) => Row(
        children: [
          Expanded(
            child: VeBtn(
              variant: VeBtnVariant.secondary,
              expands: true,
              onPressed: () => Navigator.of(sheetCtx).pop(false),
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
                Navigator.of(sheetCtx).pop(true);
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
  ).then((v) => v ?? false);
}

/// Selector de TASA DE PAR (v59 · orden del dueño): para pares SIN
/// conversión directa por API, la hoja muestra SOLO las tasas del par —
/// referenciales cruzadas por el puente USD (Oficial · Mercado · Promedio,
/// las que ambas divisas puedan alimentar) y la manual del par. Las patas
/// del dólar no se listan: el usuario elige el TIPO del cruce.
///
/// v60 (orden del dueño · diseño del selector): las filas muestran
/// ÚNICAMENTE el nombre del tipo junto a la bandera de la divisa destino —
/// sin texto secundario (patas del puente) ni valores de cálculo; y la
/// acción «Seguir usando la global» (retirar el override del conversor
/// para ambas patas) vive DENTRO de la hoja.
Future<void> showPairReferentialSheet(
  BuildContext context, {
  required WidgetRef ref,
  required Currency from,
  required Currency to,
  required RateContext ctx,
  // v60: acción «seguir usando la global» — retirar los overrides del
  // conversor en ambas patas del par (null → no hay override).
  VoidCallback? onClearOverride,
}) async {
  final store = ref.read(appStoreProvider);
  final options = ctx.referentialOptions(from, to);
  final manualPair = ctx.manualPair(from, to);

  await showVeHalfSheet<void>(
    context: context,
    title: 'Tasa de ${from.code} → ${to.code}',
    builder: (sheetCtx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final o in options)
          _PairRateTile(
            label: o.label,
            flag: to,
            has: o.rate > 0,
            category: o.category,
            selected:
                ctx.sel(from) == o.fromSourceId && ctx.sel(to) == o.toSourceId,
            onTap: () {
              // Elegir un tipo de tasa referencial selecciona las fuentes
              // de AMBAS patas para el conversor — y retira la manual del
              // par si había una (si no, seguiría mandando sobre el plan).
              store.setModuleRateSource(
                RateModule.converter,
                from,
                o.fromSourceId,
              );
              store.setModuleRateSource(RateModule.converter, to, o.toSourceId);
              if (manualPair != null) {
                store.setManualPairRate(from, to, 0);
              }
              Navigator.of(sheetCtx).pop();
            },
          ),
        // Manual del par (v42): tasa propia para ESTE cruce.
        _PairRateTile(
          label: 'Manual del par',
          flag: to,
          has: manualPair != null && manualPair > 0,
          category: SourceCategory.manual,
          selected: manualPair != null,
          onTap: () async {
            final saved = await showManualPairEditor(
              sheetCtx,
              ref: ref,
              from: from,
              to: to,
              current: manualPair,
            );
            if (saved && sheetCtx.mounted) {
              Navigator.of(sheetCtx).pop();
            }
          },
        ),
        // v60 (orden del dueño · opción global integrada): la salida hacia
        // las fuentes globales de ambas patas vive DENTRO del selector.
        if (onClearOverride != null)
          _SeguirGlobalTile(
            onTap: () {
              Navigator.of(sheetCtx).pop();
              onClearOverride();
            },
          ),
        const SizedBox(height: 6),
      ],
    ),
  );
}

/// Fila de tasa de par (v59): nombre del TIPO con su tinta y la bandera de
/// la divisa destino. v60: SOLO nombre + bandera — sin detalle de las patas
/// del puente y sin la cifra del cruce (los valores de cálculo no viven en
/// el menú). Sin barra lateral (v59: el degradado de la fila activa basta).
class _PairRateTile extends StatelessWidget {
  const _PairRateTile({
    required this.label,
    required this.flag,
    required this.has,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final String label;

  /// Bandera de la divisa destino del par (v60: el nombre junto a su
  /// bandera — lo único que muestra la fila).
  final Currency flag;

  /// ¿El tipo tiene tasa viva para el cruce? (solo atenua la fila).
  final bool has;
  final SourceCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = categoryInk(context, category);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              // v62 (G9): fila de TIPO del menú del par — una sola línea,
              // mismo golpe de 44 de las filas del menú (§9).
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: selected
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          ink.withValues(alpha: 0.16),
                          ink.withValues(alpha: 0.02),
                        ],
                      ),
                    )
                  : null,
              child: Row(
                children: <Widget>[
                  // v60 (banderas en el menú): el nombre junto a su bandera
                  // — lo ÚNICO que muestra la fila del tipo.
                  Flag(flag, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: has
                                    ? category.textInk(context)
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        if (selected) ...<Widget>[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: ink,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: scheme.onSurfaceVariant.withValues(
                        alpha: has ? 0.7 : 0.35,
                      ),
                    ),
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

/// Editor de tasa manual (v19, encargo del dueño): MoneyField con formato
/// de miles en vivo + guardar/limpiar. Devuelve true si se guardó un valor.
Future<bool> showManualRateEditor(
  BuildContext context, {
  required WidgetRef ref,
  required String sourceId,
}) async {
  final s = RateSource.of(sourceId);
  if (s == null) return false;
  final store = ref.read(appStoreProvider);
  final current = store.data.manualRates[sourceId];

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => _ManualRateDialog(sourceId: sourceId, initial: current),
  );
  if (saved != true) return false;
  // Tras el diálogo el valor ya quedó en el store (el diálogo guarda).
  return (store.data.manualRates[sourceId] ?? 0) > 0;
}

class _ManualRateDialog extends ConsumerStatefulWidget {
  const _ManualRateDialog({required this.sourceId, this.initial});

  final String sourceId;
  final double? initial;

  @override
  ConsumerState<_ManualRateDialog> createState() => _ManualRateDialogState();
}

class _ManualRateDialogState extends ConsumerState<_ManualRateDialog> {
  late double _value = widget.initial ?? 0;

  @override
  Widget build(BuildContext context) {
    final store = ref.read(appStoreProvider);
    final s = RateSource.of(widget.sourceId)!;
    return AlertDialog(
      title: Text('Tasa manual ${s.currency.code}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          MoneyField(
            initialText: widget.initial == null
                ? ''
                : fmtNum(widget.initial!, decimals: 4),
            autofocus: true,
            // setState: sin él, «Guardar» no se rehabilita al escribir (el
            // árbol del diálogo no se reconstruye solo).
            onChanged: (v) => setState(() => _value = v),
            decoration: InputDecoration(
              hintText: '1 ${s.base.code} = ? ${s.quote.code}',
              suffixText: s.quote.code,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Tu tasa vive solo en este teléfono y entra al cálculo al '
            'momento. No necesita conexión.',
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        if ((widget.initial ?? 0) > 0)
          TextButton(
            onPressed: () {
              store.setManualRate(widget.sourceId, 0);
              Navigator.of(context).pop(false);
            },
            child: const Text('Limpiar'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _value <= 0
              ? null
              : () {
                  store.setManualRate(widget.sourceId, _value);
                  Navigator.of(context).pop(true);
                },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Editor manual inline: guarda y ACTIVA la fuente global del país (v27).
/// Fase 2 (pantallas): vive en la biblioteca de tasas — lo consumen Tasas e
/// Inicio (antes Inicio importaba esta función DESDE la pantalla de Tasas).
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

/// Fase 2 · regla de frescura ÚNICA (antes dos copias gemelas en Inicio y
/// Conversor): qué reloj manda para el sello «hace X» de una fuente.
/// · manual (o par manual del usuario): SU propia fecha — el reloj del
///   usuario, no el del tablero.
/// · copia de respaldo (v62 GF-A2): la fecha REAL del dato (la del viernes,
///   no la de la ingesta que lo sirvió del libro).
/// · viva: la ÚLTIMA CONSULTA del tablero (fetchedAt, v34) — la fecha de
///   publicación de la API no se mueve al refrescar a mano.
/// (La pantalla de Tasas no usa este sello: su lista pinta fetchedAt plano.)
DateTime? rateStampDate({
  required SourceCategory? category,
  required RateEntry? entry,
  required DateTime? fetchedAt,
  bool parManual = false,
}) {
  if (category == SourceCategory.manual || parManual) {
    return entry?.updatedAt ?? fetchedAt;
  }
  if (entry?.isSnapshotFallback == true) {
    return entry?.updatedAt ?? fetchedAt;
  }
  return fetchedAt ?? entry?.updatedAt;
}
