/// ─── Conversor (§9.2 · MODULE=converter) ───────────────────────────────────
/// v34 (orden del dueño): el patrón CALCULADORA queda desnudo y simétrico
/// — título solo (H-21), fecha con protagonismo: «FECHA DE LA TASA» con
/// segmentos de 44 px **Ayer · Hoy · Fecha** (v59: «Mañana» se retiró por
/// orden del dueño; los días sin tasa propia usan la ÚLTIMA disponible),
/// campos
/// GEMELOS from/to con símbolo tras el número en ambos lados y tinta
/// plena en el activo (H-23), selector de tasa delineado a todo lo ancho
/// con el NOMBRE COLOREADO por tipo de tasa (verde oficial · rojo mercado
/// · naranja promedio · morado manual) y SOLO la fecha de actualización
/// debajo — sin la línea «1 USD = X» que saturaba (v34), teclado como
/// ÚNICA vía de entrada con ⌫ largo que limpia (H-25), precisión UNA
/// escala 2/3/4/«Completo» (H-26), swap como BOTÓN de verdad (v34: caja
/// delineada que no se deja cortar por el hairline), puerta de Pago
/// Móvil ante cualquier par con VES (H-29). Las NOTAS de conversión se
/// retiraron por orden del dueño (v34). Calendario histórico de
/// snapshots reales (sin dato → sin dato, nunca fabrica). Sin subtítulo,
/// sin atajos y sin fichas, el cuerpo cabe sin scroll en 390×844 (H-30;
/// el SingleChildScrollView queda como red de seguridad para textScale
/// alto).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/history_api.dart';
import '../../data/rate_history.dart';
import '../../data/store.dart';
import '../../services/sharing.dart';
import '../rates/rate_sheet.dart';
import '../../widgets/share_card.dart';
import '../../widgets/ui.dart' hide categoryInk;
import 'pago_movil_sheet.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

part 'converter_history.dart';

class ConverterScreen extends ConsumerStatefulWidget {
  const ConverterScreen({super.key});

  @override
  ConsumerState<ConverterScreen> createState() => _ConverterScreenState();
}

class _ConverterScreenState extends ConsumerState<ConverterScreen> {
  /// BIDIRECCIONAL (v19, orden del dueño): los DOS campos se editan.
  final _fromCtrl = TextEditingController(text: '1');
  final _toCtrl = TextEditingController();
  double _fromTyped = 1;
  double _toTyped = 0;
  String _driver = 'from';
  String _lastSyncedPassive = '';

  /// v29 (H-22) · v59: today | yesterday | custom. «Mañana» se retiró por
  /// orden del dueño; cualquier día se elige con «Fecha» y los días sin
  /// tasa propia (findes, feriados) usan la última tasa DISPONIBLE.
  String _dateMode = 'today';
  DateTime? _customDate;
  Map<String, double>? _historicRates;

  /// v59 (finde honesto): día REAL del dato que alimenta la fecha elegida
  /// (sábado/domingo → el último día con tasa, p. ej. el viernes). null
  /// cuando no se pudo determinar o coincide con la fecha activa.
  DateTime? _historicDataDay;
  bool _historicLoading = false;
  // v44 (Goldfish COD-4): token de generación — dos cargas históricas
  // solapadas («Ayer» → «Fecha») resolvían en orden arbitrario y la vieja
  // pisaba _historicRates con las tasas de otra fecha.
  int _historicGen = 0;
  AppStore? _storeRef;

  /// Tecla del VeKeypad sobre el campo ACTIVO (driver v19: los dos lados
  /// se editan — el teclado escribe donde el usuario estaba escribiendo).
  /// v29 (V-3): el valor se parsea del texto YA RE-FORMATEADO por el
  /// MoneyField (modo borrado incluido) — el campo y el cálculo jamás
  /// divergen.
  ///
  /// v50 (orden del dueño · lógica del cursor): el pad RESPETA la posición
  /// del cursor que el usuario colocó al tocar el campo — inserta el
  /// dígito EN el cursor y ⌫ borra el carácter ANTEIOR al cursor (o la
  /// selección completa), no «el último» a ciegas. El MoneyField conserva
  /// la posición lógica del cursor al re-formatear, así que la tecla
  /// siguiente sigue donde el usuario estaba mirando.
  void _padKey(String k) {
    final isFrom = _driver != 'to';
    final ctrl = isFrom ? _fromCtrl : _toCtrl;
    var t = ctrl.text;
    final sel = ctrl.selection;
    TextEditingValue? value;
    if (k == '⌫') {
      if (t.isEmpty) return;
      if (sel.isValid && !sel.isCollapsed) {
        // Selección activa: se borra el rango seleccionado entero.
        final start = sel.start.clamp(0, t.length);
        final end = sel.end.clamp(0, t.length);
        t = t.replaceRange(start, end, '');
        value = TextEditingValue(
          text: t,
          selection: TextSelection.collapsed(offset: start),
        );
      } else {
        var pos = sel.isValid && sel.baseOffset >= 0
            ? sel.baseOffset
            : t.length;
        if (pos > t.length) pos = t.length;
        if (pos <= 0) return; // cursor al inicio: no hay nada antes que borrar
        t = t.substring(0, pos - 1) + t.substring(pos);
        value = TextEditingValue(
          text: t,
          selection: TextSelection.collapsed(offset: pos - 1),
        );
      }
    } else if (k == ',') {
      // v53: la coma también RESPETA una selección activa — el dígito la
      // reemplazaba, la coma la saltaba por encima (se insertaba dentro y
      // la selección quedaba viva). Misma regla que un dígito: la selección
      // se sustituye, y solo puede quedar UNA coma en el resultado.
      final hasSel = sel.isValid && !sel.isCollapsed;
      final pos = hasSel
          ? sel.start
          : (sel.isValid && sel.baseOffset >= 0 && sel.baseOffset <= t.length
                ? sel.baseOffset
                : t.length);
      final end = hasSel ? sel.end : pos;
      final candidate = t.replaceRange(
        pos.clamp(0, t.length),
        end.clamp(0, t.length),
        ',',
      );
      if (!candidate.contains(',') ||
          candidate.indexOf(',') != candidate.lastIndexOf(',')) {
        // Ya había otra coma fuera del rango reemplazado: no entra.
      } else {
        value = TextEditingValue(
          text: candidate,
          selection: TextSelection.collapsed(offset: pos + 1),
        );
        t = candidate;
      }
    } else {
      final pos = sel.isValid && !sel.isCollapsed
          ? sel.start
          : (sel.isValid && sel.baseOffset >= 0 && sel.baseOffset <= t.length
                ? sel.baseOffset
                : t.length);
      final end = sel.isValid && !sel.isCollapsed ? sel.end : pos;
      t = t.replaceRange(pos.clamp(0, t.length), end.clamp(0, t.length), k);
      value = TextEditingValue(
        text: t,
        selection: TextSelection.collapsed(offset: pos + 1),
      );
    }
    setState(() {
      _lastSyncedPassive = '';
      // Con selección explícita el cursor vuelve a donde estaba la edición;
      // sin ella (⌫ del final, teclas sueltas) el valor va al final como
      // siempre y el MoneyField re-formatea igual.
      if (value == null) {
        ctrl.text = t;
      } else {
        ctrl.value = value;
      }
      final v = parseLocaleNum(ctrl.text) ?? 0;
      if (isFrom) {
        _fromTyped = v;
      } else {
        _toTyped = v;
      }
    });
  }

  /// v29 (H-25): ⌫ con pulsación LARGA — limpia el campo ACTIVO (el
  /// teclado es la única vía de entrada; convención de calculadora).
  void _clearActive() {
    setState(() {
      _lastSyncedPassive = '';
      if (_driver == 'to') {
        _toTyped = 0;
        _toCtrl.text = '';
      } else {
        _fromTyped = 0;
        _fromCtrl.text = '';
      }
    });
  }

  double _amountNowFor(RateContext ctx, Currency from, Currency to) {
    final rate = ctx.plan(from, to)?.rate ?? 0;
    if (_driver == 'to') return rate > 0 && _toTyped > 0 ? _toTyped / rate : 0;
    return _fromTyped;
  }

  @override
  void initState() {
    super.initState();
    _storeRef = ref.read(appStoreProvider);
    // v34: las notas de conversión se retiraron por orden del dueño — la
    // pantalla quedó solo cálculo, sin campo libre que saturara el espacio.
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  void _applyRateContext() {
    final DateTime? target = switch (_dateMode) {
      'yesterday' => DateTime.now().subtract(const Duration(days: 1)),
      'custom' => _customDate,
      // today: la tasa VIVA del tablero.
      _ => null,
    };
    setState(() {
      _historicGen++; // invalida cualquier carga en vuelo
      _historicRates = null;
      if (target != null) {
        _historicLoading = true;
        _loadHistoric(target);
      }
    });
  }

  Future<void> _loadHistoric(DateTime date) async {
    final gen = _historicGen;
    final store = ref.read(appStoreProvider);
    // v63 (GF-A2): el Modo offline ELEGIDO también manda aquí — antes solo
    // se miraba el estado de red (offlineNet) y con la opción activa y red
    // disponible el cargador histórico consultaba APIs igual. La opción
    // ELEGIDA es local-ÚNICO (rateOn no dispara la serie remota); sin red
    // queda el local-primero de v19.
    final elegidoOffline = store.settings.offlineMode;
    final offline = elegidoOffline || ref.read(ratesPollerProvider).offlineNet;
    final base = store.contextOf(module: RateModule.converter);
    final from = CurrencyX.from(store.data.converter.from);
    final to = CurrencyX.from(store.data.converter.to);
    final planIds = base.plan(from, to)?.sourceIds ?? const <String>[];
    final ids = <String>{
      // E8: los cinco oficiales que el histórico SIEMPRE consulta vienen
      // del catálogo (RateSource.defaultSource), no de literales sueltos —
      // mismas fuentes, mismo orden.
      RateSource.defaultSource[Currency.ves]!,
      RateSource.defaultSource[Currency.eur]!,
      RateSource.defaultSource[Currency.cop]!,
      RateSource.defaultSource[Currency.brl]!,
      RateSource.defaultSource[Currency.mxn]!,
      ...planIds,
      base.sel(from),
      base.sel(to),
      // v50: el promedio se reconstruye con los PUNTOS que el usuario
      // eligió (antes se buscaba el paralelo para (BCV+par)/2).
      ...base.avgPoints,
    };
    final day = SnapshotPoint.dayKey(date);

    // MEJORA PERFORMANCE: Separa manuales y paraleliza el resto
    final manualRates = <String, double>{};
    final toFetch = <String>[];
    for (final id in ids) {
      if (id == 'ves-avg') continue;
      final def = RateSource.of(id);
      if (def?.category == SourceCategory.manual) {
        final v = base.rate(id);
        if (v > 0) manualRates[id] = v;
      } else {
        toFetch.add(id);
      }
    }

    final fetchedPoints = await Future.wait(
      toFetch.map((id) async {
        try {
          final point = await rateOn(
            id,
            day,
            preferLocal: offline,
            // v63 (GF-A2): con la opción ELEGIDA jamás sale a la red —
            // solo el libro local responde (o nada: «sin tasa» honesto).
            localOnly: elegidoOffline,
            // v59 (finde honesto): el respaldo local usa la ÚLTIMA tasa
            // DISPONIBLE ≤ fecha — el sábado/domingo sin publicación toma
            // la del viernes, igual que la serie remota.
            localFallback: (sourceId, d) {
              final local =
                  store.snapshots
                      .where(
                        (p) =>
                            p.sourceId == sourceId && p.day.compareTo(d) <= 0,
                      )
                      .toList()
                    ..sort((a, b) => a.day.compareTo(b.day));
              return local.isEmpty
                  ? null
                  : HistPoint(date: local.last.day, rate: local.last.rate);
            },
          );
          if (point != null) {
            final pointDay = point.date.length == 10 ? point.date : day;
            return SnapshotPoint(sourceId: id, day: pointDay, rate: point.rate);
          }
        } catch (_) {}
        return null;
      }),
    );

    final fetched = fetchedPoints.whereType<SnapshotPoint>().toList();
    final rates = <String, double>{...manualRates};
    for (final p in fetched) {
      rates[p.sourceId] = p.rate;
    }

    if (fetched.isNotEmpty) {
      final merged = mergeSeries(fetched, store.snapshots);
      store.snapshots
        ..clear()
        ..addAll(merged);
      store.persistSnapshots();
    }
    // v59 (finde honesto): el día REAL de la fuente principal del par —
    // cuando la fecha elegida no tiene tasa propia (finde), la cifra vino
    // del último día publicado y la UI lo dice.
    final planIdsNow = base.plan(from, to)?.sourceIds ?? const <String>[];
    final primaryProbe = <String>[
      ...planIdsNow,
      if (planIdsNow.isEmpty) base.sel(from),
    ];
    DateTime? dataDay;
    for (final pid in primaryProbe) {
      final hit = fetchedPoints.whereType<SnapshotPoint?>().firstWhere(
        (p) => p!.sourceId == pid,
        orElse: () => null,
      );
      if (hit != null) {
        dataDay = DateTime.tryParse(hit.day);
        break;
      }
    }
    if (dataDay != null && SnapshotPoint.dayKey(dataDay) == day) {
      dataDay = null; // la fecha elegida TIENE tasa propia: nada que aclarar
    }
    // v50: el promedio histórico de HOY se arma con los PUNTOS del usuario
    // (Dólar BCV · USDT · Manual) — nada de (BCV+paralelo)/2: la fuente
    // «Paralelo» se retiró.
    final avgPts = store.settings.avgPoints;
    final vivos = <double>[
      for (final id in avgPts)
        if (id != 'ves-avg' && (rates[id] ?? 0) > 0) rates[id]!,
    ];
    if (vivos.isNotEmpty) {
      rates['ves-avg'] = vivos.reduce((a, b) => a + b) / vivos.length;
    }
    // v63 (GF-A3): gemelo del bloque ves-avg — el «Promedio» de COP en el
    // histórico se deriva con la Regla 4 (operandos > 0); sin siembra el
    // plan() moría en «sin tasa» aunque TRM/Mercado tuvieran dato.
    final copVivos = <double>[
      if ((rates['cop-trm'] ?? 0) > 0) rates['cop-trm']!,
      if ((rates['cop-market'] ?? 0) > 0) rates['cop-market']!,
    ];
    if (copVivos.isNotEmpty) {
      rates['cop-avg'] = copVivos.reduce((a, b) => a + b) / copVivos.length;
    }
    if (mounted && gen == _historicGen) {
      setState(() {
        _historicRates = rates;
        _historicDataDay = dataDay;
        _historicLoading = false;
      });
    }
  }

  RateContext _context(AppStore store) {
    final base = store.contextOf(module: RateModule.converter);
    if (_dateMode == 'today' || _historicRates == null) {
      return base;
    }
    // v51 (GF-A1): el contexto histórico HEREDA los puntos del promedio
    // y los pares manuales del contexto vivo — antes se perdían y el
    // Promedio de «Ayer/Fecha» re-derivaba con los puntos DEFAULT (una
    // cifra que contradecía la configuración del usuario) y los pares
    // manuales dejaban de aplicar en el histórico (v42).
    return RateContext(
      rates: _historicRates!,
      selected: base.selected,
      avgPoints: base.avgPoints,
      manualPairs: base.manualPairs,
    );
  }

  /// v29 (H-27 · LA REGLA DEL 0 — orden del dueño): «vacío entra, vacío
  /// sale». Sin monto no se fabrica «0» ni «0,00» ni texto heredado — el
  /// campo pasivo se rellena SOLO con el cálculo nuevo (R-29b: el guard
  /// `_lastSyncedPassive` se reinicia y el pasivo se VACÍA físicamente,
  /// la sincronización no puede saltarse la limpieza).
  void _swapSides(
    AppStore store,
    Currency from,
    Currency to,
    ConversionPlan? plan,
    double result,
  ) {
    final rate = plan?.rate ?? 0;
    final nuevo = _driver == 'to'
        ? _toTyped
        : (rate > 0 && result > 0 ? result : _fromTyped);
    store.setConverterPair(to.code, from.code);
    // v53: display == valor — el texto mostrado se redondeaba a 2 decimales
    // pero el interno conservaba la cifra completa: USD 1 @ 36,5678 → swap
    // mostraba «36,57» mientras calculaba con 36,5678 (en COP, peor:
    // mostraba «1.235» y calculaba 1234,5). El interno se ajusta a lo que
    // el usuario VE.
    final shown = nuevo > 0
        ? fmtNum(nuevo, decimals: smartDecimals(nuevo, to))
        : '';
    final snapped = nuevo > 0 ? (parseLocaleNum(shown) ?? nuevo) : 0.0;
    setState(() {
      _fromTyped = snapped;
      _toTyped = 0;
      _driver = 'from';
      _lastSyncedPassive = '';
      _fromCtrl.text = shown;
      _toCtrl.text = '';
    });
  }

  void _pickSource(Currency c, String id) {
    final store = ref.read(appStoreProvider);
    final global = store.sourceFor(c);
    if (id == global) {
      store.setModuleRateSource(RateModule.converter, c, null);
    } else {
      store.setModuleRateSource(RateModule.converter, c, id);
    }
  }

  Future<Set<String>> _diasRemotos(List<String> ids) async {
    // v63 (GF-A2): guarda doble — opción ELEGIDA o red caída (misma regla
    // que el poller y el SSE).
    if (ref.read(appStoreProvider).settings.offlineMode ||
        ref.read(ratesPollerProvider).offlineNet) {
      return const <String>{};
    }
    final probes = <String>{
      for (final id in ids)
        // v50: el promedio se busca por sus PUNTOS (los que el usuario
        // eligió), no por la fuente «Paralelo» retirada.
        ...(id == 'ves-avg'
            ? ref.read(appStoreProvider).settings.avgPoints
            : [id]),
    };
    final results = await Future.wait(
      probes
          .where((id) {
            final def = RateSource.of(id);
            return def != null && def.category != SourceCategory.manual;
          })
          .map((id) async {
            try {
              final res = await seriesForSource(id, 180);
              return res.points.map((p) => p.date).toSet();
            } catch (_) {
              return <String>{};
            }
          }),
    );
    return results.expand((e) => e).toSet();
  }

  Future<void> _openHistoricCalendar() async {
    final store = ref.read(appStoreProvider);
    final ctx = store.contextOf(module: RateModule.converter);
    final from = CurrencyX.from(store.data.converter.from);
    final to = CurrencyX.from(store.data.converter.to);
    final plan = ctx.plan(from, to);
    final ids = <String>{
      if (plan != null) ...plan.sourceIds,
      ctx.sel(from),
      if (from != to) ctx.sel(to),
    };
    final days = <String>{
      for (final id in ids)
        for (final p in snapshotSeries(store.snapshots, id, 180)) p.day,
    };
    if (!mounted) return;
    final label = ids
        .map((id) => convSourceNames[id] ?? RateSource.of(id)?.label ?? id)
        .join(' + ');
    // v23.3 (pez 2-a P0-1): chrome del kit — el calendario histórico era
    // el último modal crudo de radio 20 de la app.
    final picked = await showVeHalfSheet<DateTime>(
      context: context,
      title: 'Elegir fecha de la tasa',
      builder: (_) => _CalendarioHistorico(
        days: days,
        futureDays: _diasRemotos(ids.toList()),
        initial: _dateMode == 'custom' ? _customDate : null,
        sourceLabel: label,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customDate = picked;
      _dateMode = 'custom';
    });
    _applyRateContext();
  }

  /// La fecha que viaja en tarjetas (v59: sin «Mañana»).
  DateTime _fechaActiva() => switch (_dateMode) {
    'yesterday' => DateTime.now().subtract(const Duration(days: 1)),
    'custom' => _customDate ?? DateTime.now(),
    _ => DateTime.now(),
  };

  Future<Uint8List?> _renderCard({
    ShareFormat format = ShareFormat.chat,
  }) async {
    final store = ref.read(appStoreProvider);
    final ctx = _context(store);
    final from = CurrencyX.from(store.data.converter.from);
    final to = CurrencyX.from(store.data.converter.to);
    final plan = ctx.plan(from, to);
    final amount = _amountNowFor(ctx, from, to);
    if (plan == null || amount <= 0) return null;
    final result = amount * plan.rate;
    final primaryId = plan.sourceIds.isNotEmpty
        ? plan.sourceIds.first
        : ctx.sel(from);
    final src = RateSource.of(primaryId);
    final label = convSourceNames[primaryId] ?? src?.label ?? primaryId;
    final rateLine =
        '1 ${from.code} = ${fmtRatePrecise(plan.rate, store.data.converter.precision)} ${to.code}';
    // v36: sin etiqueta secundaria — la tarjeta dice solo el nombre.
    // v45 (Goldfish): UNA sola vía — el motor elige maqueta y papel por
    // el formato (antes feed/post caían al cuadrado en silencio).
    return renderConversionPng(
      context,
      from: from,
      to: to,
      inputAmount: amount,
      resultAmount: result,
      rateLine: rateLine,
      sourceLabel: label,
      date: _fechaActiva(),
      format: format,
    );
  }

  Future<void> _shareCard() async {
    // v42 (pedido del dueño): el motor de imágenes elige el FORMATO según
    // el destino. Chat admite cuadrado; estados/historias recortan el
    // cuadrado y feed de Instagram pide 4:5. Se pregunta una sola vez.
    final formato = await showShareFormatSheet(context);
    if (formato == null || !mounted) return;
    final png = await _renderCard(format: formato);
    if (!mounted) return;
    if (png == null) {
      showToast(context, 'No pude generar la tarjeta', kind: ToastKind.warn);
      return;
    }
    await sharePng(png, 'conversion-valorave-${formato.name}.png');
  }

  void _copyResult() {
    final store = ref.read(appStoreProvider);
    final ctx = _context(store);
    final from = CurrencyX.from(store.data.converter.from);
    final to = CurrencyX.from(store.data.converter.to);
    final plan = ctx.plan(from, to);
    final amount = _amountNowFor(ctx, from, to);
    if (plan == null || amount <= 0) return;
    final result = amount * plan.rate;
    final primaryId = plan.sourceIds.isNotEmpty
        ? plan.sourceIds.first
        : ctx.sel(from);
    final src = RateSource.of(primaryId);
    final label = convSourceNames[primaryId] ?? src?.label ?? primaryId;
    copiarAlPortapapeles(
      context,
      '${fmtMoneyPrecise(amount, from, store.data.converter.precision)} ${from.code} = ${fmtMoneyPrecise(result, to, store.data.converter.precision)} ${to.code} · 1 ${from.code} = ${fmtRatePrecise(plan.rate, store.data.converter.precision)} ${to.code} ($label) · ValoraVE',
      'Resultado copiado',
    );
  }

  /// El pasivo espeja el cálculo con la escala ÚNICA de precisión (H-26):
  /// 2/3/4 fijos · «Completo» (6) sin ceros de relleno · COP 0 (formato
  /// local §3.3).
  void _syncPassiveController(
    RateContext ctx,
    Currency from,
    Currency to,
    double result,
    double amount,
  ) {
    final passiveTo = _driver == 'from';
    final precision = _storeRef?.data.converter.precision ?? 2;
    // Fase 2: el molde de precisión es fmtMoneyPrecise (fmt.dart) — antes
    // una re-implementación inline de la misma regla (COP 0 · 6 → completo).
    String fmtMonto(double v, Currency c) => fmtMoneyPrecise(v, c, precision);

    final passiveTxt = passiveTo
        ? (result > 0 ? fmtMonto(result, to) : '')
        : (amount > 0 ? fmtMonto(amount, from) : '');
    if (passiveTxt == _lastSyncedPassive) return;
    final ctrl = passiveTo ? _toCtrl : _fromCtrl;
    if (ctrl.text == passiveTxt) {
      _lastSyncedPassive = passiveTxt;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ctrl.text != passiveTxt) {
        ctrl.value = TextEditingValue(
          text: passiveTxt,
          selection: TextSelection.collapsed(offset: passiveTxt.length),
        );
        _lastSyncedPassive = passiveTxt;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final fromCode = ref.watch(
      appStoreProvider.select((s) => s.data.converter.from),
    );
    final toCode = ref.watch(
      appStoreProvider.select((s) => s.data.converter.to),
    );
    // v59 (orden del dueño · precisión local): la píldora Redondeo/Preciso
    // del Conversor afecta SOLO al conversor — vive en su estado propio,
    // no en la precisión global de Ajustes.
    final precision = ref.watch(
      appStoreProvider.select((s) => s.data.converter.precision),
    );
    final from = CurrencyX.from(fromCode);
    final to = CurrencyX.from(toCode);

    final store = ref.watch(appStoreProvider);
    final ctx = _context(store);
    final plan = ctx.plan(from, to);
    final amount = _amountNowFor(ctx, from, to);
    double result = 0;
    if (plan != null && amount > 0) result = amount * plan.rate;

    _syncPassiveController(ctx, from, to, result, amount);

    final primaryId = (plan != null && plan.sourceIds.isNotEmpty)
        ? plan.sourceIds.first
        : ctx.sel(from);
    final src = RateSource.of(primaryId);
    final entry = store.board.sources[primaryId];
    // v53 (P1): un PAR MANUAL del usuario (v42, id 'VES/USD') no es fuente
    // del catálogo — antes el sello caía a la rama del tablero vivo y
    // decía «hace 12 min» sobre TU tasa fija.
    final bool parManual = src == null && primaryId.contains('/');
    // Fase 2 · regla de frescura única (rateStampDate, v34/v62/v53 intactos
    // en una sola pieza — antes una copia local gemela de la del Inicio).
    final when = rateStampDate(
      category: src?.category,
      entry: entry,
      fetchedAt: store.board.fetchedAt,
      parManual: parManual,
    );
    // v51 (B-5): en fecha histórica («Ayer»/«Fecha») el sello dice el
    // DÍA de la tasa — el «hace X min» del tablero vivo mentiría al lado
    // de una cifra de otro día.
    final bool esHistorico =
        (_dateMode == 'yesterday' || _dateMode == 'custom') &&
        _historicRates != null;
    // v59 (finde honesto): en fecha histórica el sello dice el DÍA REAL
    // del dato — sábado/domingo viaja con la tasa del último día publicado.
    final DateTime? selloDia = esHistorico
        ? (_historicDataDay ?? _fechaActiva())
        : null;
    final frescura = (src?.category == SourceCategory.manual || parManual)
        ? 'tu tasa manual'
        : (esHistorico
              ? 'tasa del ${fmtDate(selloDia!)}'
              : (when != null ? timeAgo(when) : 'sin fecha aún'));
    final scheme = Theme.of(context).colorScheme;

    // v29 (H-29): la puerta de Pago Móvil aparece ante CUALQUIER par con
    // VES — destino VES cobra el RESULTADO; origen VES cobra el MONTO
    // escrito; jamás con par sin Bs.
    final bool parConBs = from == Currency.ves || to == Currency.ves;
    final double montoPago = to == Currency.ves
        ? result
        : (from == Currency.ves ? amount : 0);

    // v29 (H-24): la divisa cuyas fuentes alimentan el par vive DENTRO del
    // selector (_fuenteCurrency de _DualInput): la de origen si tiene
    // fuentes; si no, la de destino — USD es el puente, no una fuente
    // elegible. El override del módulo y su limpieza (v60: dentro del
    // menú) viajan con ELLA, no con la de origen a ciegas.

    // v26 (orden del dueño · dispositivos nuevos): en HORIZONTAL el
    // Conversor reparte la pantalla — cifras y secciones a la izquierda
    // (scroll), acciones + teclado como PANEL fijo a la derecha (móvil
    // girado, plegable abierto, escritorio). En VERTICAL nada cambia: el
    // patrón calculadora de siempre (piso fijo, v24.1a CERRADO — no se
    // re-arquitectura). La decisión se toma con LayoutBuilder: mide el
    // espacio REAL de la pantalla (el sidebar del shell ancho ya descontó
    // sus 224 px), no el de la ventana completa.

    // Cuerpo scrollable (red de seguridad, H-30): fecha + selector +
    // campos gemelos + notas.
    final Widget cuerpo = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // v29 (H-21): título SOLO — la tasa vive en su selector (H-24).
          // v36 (F5): la precisión vive en la cabecera, a la vista y sin
          // competir con la fecha; es un ajuste del conversor completo.
          VeTitle(
            right: _PrecisionPill(
              // E4: toggle binario real — umbral «redondeo» = <= 2 (un 4
              // heredado de respaldo muestra «Preciso» y el toque cae en
              // el binario contrario: 2 ↔ 6, primer toque visible).
              rounded: precision <= 2,
              onTap: () => store.setConverterPrecision(precision <= 2 ? 6 : 2),
            ),
            child: const Text('Conversor'),
          ),
          _FechaTasas(
            mode: _dateMode,
            customDate: _customDate,
            loading: _historicLoading,
            sinDatos:
                _historicRates != null &&
                !_historicLoading &&
                (plan == null || plan.rate <= 0),
            dataDay: _historicDataDay,
            onMode: (m) {
              setState(() => _dateMode = m);
              _applyRateContext();
            },
            onOpenCalendar: _openHistoricCalendar,
          ),
          const SizedBox(height: 12),
          RepaintBoundary(
            child: _DualInput(
              fromCtrl: _fromCtrl,
              toCtrl: _toCtrl,
              from: from,
              to: to,
              result: result,
              plan: plan,
              ctx: ctx,
              driver: _driver,
              activeSourceId: primaryId,
              frescura: frescura,
              // v24.1 (patrón calculadora): tocar el lado INACTIVO abre
              // una entrada NUEVA (el valor pasivo se sustituye, no se
              // concatena); tocar el lado ya activo no borra lo tecleado.
              // v53: el cambio de lado también SUELTA el foco del campo
              // anterior — el cursor seguía parpadeando en el lado pasivo
              // si el toque caía fuera del TextField (símbolo · aire).
              onDriverTap: (d) {
                if (_driver == d) return;
                FocusScope.of(context).unfocus();
                setState(() {
                  _driver = d;
                  _lastSyncedPassive = '';
                  if (d == 'to') {
                    _toTyped = 0;
                    _toCtrl.text = '';
                  } else {
                    _fromTyped = 0;
                    _fromCtrl.text = '';
                  }
                });
              },
              onSwap: () => _swapSides(store, from, to, plan, result),
              onFrom: (c) => c == to
                  ? _swapSides(store, from, to, plan, result)
                  : store.setConverterPair(c.code, to.code),
              onTo: (c) => c == from
                  ? _swapSides(store, from, to, plan, result)
                  : store.setConverterPair(from.code, c.code),
              onPickSource: _pickSource,
            ),
          ),
        ],
      ),
    );

    // v24.1 (patrón calculadora): el teclado es PISO FIJO — SIEMPRE visible
    // y SIEMPRE en el mismo lugar: lo único que sube o baja es el contenido,
    // jamás el pad. Sin plegado: un calculador no esconde su teclado (los
    // campos son de solo lectura y el pad es la única vía de entrada).
    //
    // v50 (orden del dueño): el pad usa TODO el ancho posible — sin la caja
    // VeCard ni el margen lateral que le robaban 32 px de teclas — y se
    // SEPARA del contenido de arriba con su hairline superior, como el
    // piso de una calculadora de verdad. Las acciones mantienen su margen
    // propio (16) para leerse con el cuerpo.
    final Widget pisoAcciones = Row(
      children: [
        Semantics(
          label: 'Compartir resultado',
          child: VeBtn(
            size: VeBtnSize.lg,
            variant: VeBtnVariant.secondary,
            enabled: plan != null && result > 0,
            onPressed: _shareCard,
            child: const Icon(LucideIcons.share2, size: 16),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          label: 'Copiar resultado',
          child: VeBtn(
            size: VeBtnSize.lg,
            variant: VeBtnVariant.secondary,
            enabled: plan != null && result > 0,
            onPressed: _copyResult,
            child: const Icon(LucideIcons.copy, size: 16),
          ),
        ),
        const SizedBox(width: 8),
        // v29 (H-29): puerta de Pago Móvil ante CUALQUIER cambio del par
        // con VES.
        if (parConBs)
          Expanded(
            child: VeBtn(
              size: VeBtnSize.lg,
              variant: VeBtnVariant.secondary,
              icon: LucideIcons.smartphone,
              enabled: montoPago > 0,
              onPressed: () =>
                  showPagoMovilSheet(context, ref: ref, montoBs: montoPago),
              child: const Text('Pago Móvil'),
            ),
          )
        else
          const Spacer(),
      ],
    );
    final Widget pisoPad = VeKeypad(onKey: _padKey, onClear: _clearActive);

    // Piso VERTICAL (calculadora de verdad): franja completa con hairline
    // superior que la separa del contenido — el pad llega de borde a
    // borde (solo 6 px de aire para que las esquinas de las teclas no se
    // corten contra la pantalla).
    final Widget pisoFull = RepaintBoundary(
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(color: context.ve.colorScheme.border, width: 1),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: pisoAcciones,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
              child: pisoPad,
            ),
          ],
        ),
      ),
    );

    // Piso HORIZONTAL (v26): panel derecho fijo con su caja propia — la
    // franja completa no aplica a una columna lateral de 340 px.
    final Widget pisoCard = RepaintBoundary(
      child: VeCard(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [pisoAcciones, const SizedBox(height: 8), pisoPad],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: VeEntry(
        // v23.2 — patrón calculadora (vertical): piso fijo abajo y la cifra
        // siempre a la vista. v29 (H-30): sin subtítulo, sin atajos y sin
        // fichas, el cuerpo cabe SIN scroll en 390×844 — el scroll queda
        // como red de seguridad (textScale alto / landscape comprimido).
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool horizontal =
                constraints.maxWidth > constraints.maxHeight &&
                constraints.maxWidth >= 560;
            if (!horizontal) {
              return Column(
                children: [
                  Expanded(child: cuerpo),
                  // v50: el piso es una franja COMPLETA pegada al borde de
                  // la pantalla — el teclado usa todo el ancho posible.
                  pisoFull,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cuerpo),
                // Panel del pad: ancho cómodo para 3 columnas de teclas
                // grandes; scrollea SOLO si la ventana fuera más baja que
                // el pad (paisajes muy comprimidos).
                SizedBox(
                  width: 340,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 8, 16, 10),
                    child: SingleChildScrollView(child: pisoCard),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// v29 (H-22) · v59: la FECHA con protagonismo — rótulo «FECHA DE LA TASA» +
/// segmentos de 44 px con píldora deslizante: **Ayer · Hoy · Fecha**
/// (v59: «Mañana» se retiró por orden del dueño). «Fecha» abre el
/// calendario histórico; los días sin tasa propia (sábados, domingos y
/// feriados) usan la ÚLTIMA tasa disponible y la fila lo aclara.
class _FechaTasas extends StatelessWidget {
  const _FechaTasas({
    required this.mode,
    required this.customDate,
    required this.loading,
    required this.sinDatos,
    required this.dataDay,
    required this.onMode,
    required this.onOpenCalendar,
  });
  final String mode;
  final DateTime? customDate;

  /// Día REAL del dato cuando la fecha elegida no tiene tasa propia
  /// (v59 · finde honesto). null = sin aclaración.
  final DateTime? dataDay;
  final bool loading;
  final bool sinDatos;
  final ValueChanged<String> onMode;
  final VoidCallback onOpenCalendar;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final VeInk? ink = Theme.of(context).extension<VeInk>();
    final bool fueraDeFecha = dataDay != null && mode != 'today';
    final String contexto = switch (mode) {
      'yesterday' => 'Tasa de ayer',
      _ =>
        customDate == null
            ? 'Tasa del día elegido'
            : 'Tasa del ${fmtDate(customDate!)}',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'FECHA DE LA TASA',
          style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        // R-30g: los segmentos llevan FittedBox + Semantics (dentro de
        // VeSegmented) — a textScale alto la etiqueta se reduce, no desborda.
        VeSegmented<String>(
          value: mode,
          height: 44,
          onChanged: (m) {
            // «Fecha» abre el calendario (H-22): cualquier día, no solo los
            // preset; al elegir, el propio modo pasa a 'custom'.
            if (m == 'custom') {
              onOpenCalendar();
            } else {
              onMode(m);
            }
          },
          segments: const [
            VeSegment(value: 'yesterday', label: 'Ayer'),
            VeSegment(value: 'today', label: 'Hoy'),
            VeSegment(value: 'custom', label: 'Fecha'),
          ],
        ),
        if (mode != 'today') ...[
          const SizedBox(height: 8),
          if (loading)
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  // v62 (G5): estado vivo — TalkBack lo anuncia.
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Buscando tasas…',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Icon(
                  LucideIcons.history,
                  size: 15,
                  color: ink?.warn ?? scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      // v62 (G5): el resultado de la fecha histórica
                      // («sin datos ese día» / contexto) cambia al navegar
                      // el calendario — TalkBack lo anuncia.
                      liveRegion: true,
                      child: Text(
                        sinDatos
                            ? 'Sin datos ese día. Elige otro en el calendario.'
                            : contexto,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: ink?.warn ?? scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  onPressed: () => onMode('today'),
                  child: const Text('Hoy'),
                ),
              ],
            ),
          // v59 (finde honesto): la fecha elegida no tiene tasa propia —
          // la cifra viaja con la del último día publicado (el viernes, en
          // las fuentes de lunes a viernes). Se dice, no se finge.
          if (fueraDeFecha && !sinDatos) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  LucideIcons.calendarClock,
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  // v71 (GF-B19): el aviso aparece/cambia al navegar el
                  // calendario — mudo para TalkBack. liveRegion solo el
                  // texto (gemelo de «Buscando tasas…»/«Sin datos ese día»
                  // de la misma fila, v62 G5).
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Ese día no publicó tasa: usa la del '
                      '${fmtDate(dataDay!)} (última disponible).',
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

/// v36 (F5): píldora compacta de precisión — «Redondeo» (2 decimales) /
/// «Preciso» (todos los decimales). Vive en la fila del rótulo de fecha
/// para no sumar altura al conversor.
class _PrecisionPill extends StatelessWidget {
  const _PrecisionPill({required this.rounded, required this.onTap});

  final bool rounded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: rounded
          ? 'Precisión: redondeo a 2 decimales. Toca para ver todos los decimales.'
          : 'Precisión: todos los decimales. Toca para redondear a 2 decimales.',
      // v41 (VIS-20): el ÚNICO toggle de precisión medía ~22 px de golpe
      // (WCAG 2.5.8 pide ≥ 24; el producto 44). Patrón del kit: caja de
      // golpe 44 con GestureDetector opaco — la píldora visual intacta.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            widthFactor: 1,
            child: Material(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  rounded ? 'Redondeo' : 'Preciso',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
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

/// v34: el bloque de cálculo — selector de tasa delineado a todo lo ancho
/// con el NOMBRE COLOREADO por tipo (H-24 v34) y SOLO la fecha de
/// actualización debajo (sin la línea «1 USD = X», orden del dueño),
/// campos GEMELOS (mismo MoneyField + símbolo tras el número +
/// CurrencySelect, display 30, tinta plena en el lado activo) con el swap
/// entre ambos como BOTÓN delineado de verdad. Estética «HOJA»: sin caja
/// envolvente — el control delineado es la única pieza con borde (es un
/// CONTROL, no una tarjeta de contenido).
class _DualInput extends ConsumerWidget {
  const _DualInput({
    required this.fromCtrl,
    required this.toCtrl,
    required this.from,
    required this.to,
    required this.result,
    required this.plan,
    required this.ctx,
    required this.driver,
    required this.activeSourceId,
    required this.frescura,
    required this.onDriverTap,
    required this.onSwap,
    required this.onFrom,
    required this.onTo,
    required this.onPickSource,
  });
  final TextEditingController fromCtrl, toCtrl;
  final Currency from, to;
  final double result;
  final ConversionPlan? plan;
  final RateContext ctx;
  final String driver, activeSourceId, frescura;

  /// v24.1 (patrón calculadora): los campos son de SOLO LECTURA — el toque
  /// cambia el lado ACTIVO (el pad escribe donde el usuario tocó) y el
  /// teclado del sistema jamás aparece.
  final ValueChanged<String> onDriverTap;
  final VoidCallback onSwap;
  final ValueChanged<Currency> onFrom, onTo;
  final void Function(Currency c, String id) onPickSource;

  /// v36 (F6) · v59 (orden del dueño · tasas del par): el nombre que ve el
  /// selector. Par DIRECTO → la fuente activa. Par SIN conversión directa
  /// → el TIPO de tasa referencial del cruce (Oficial · Mercado · Promedio
  /// · Manual del par) — jamás las patas del dólar una por una.
  String _nombreFuente() {
    final id = plan?.sourceIds.isNotEmpty == true
        ? plan!.sourceIds.first
        : activeSourceId;
    final src = RateSource.of(id);
    final bool parManual = src == null && id.contains('/');
    if (parManual) return 'Manual del par';
    // v59: puentes (vía USD o EUR visible) — el nombre es el TIPO.
    if (plan != null && !plan!.direct) {
      return _nombreReferencial();
    }
    if (src != null) return src.shortLabel;
    return id;
  }

  /// v59: tipo de tasa del cruce según las categorías de las fuentes que
  /// alimentan ambas patas (mismo tipo → su nombre; mixto → Referencial).
  String _nombreReferencial() {
    SourceCategory? catOf(Currency c) {
      final id = ctx.sel(c);
      return RateSource.of(id)?.category;
    }

    final f = catOf(from);
    final t = catOf(to);
    bool esMercado(SourceCategory? k) =>
        k == SourceCategory.parallel || k == SourceCategory.usdt;
    if (f == SourceCategory.official && t == SourceCategory.official) {
      return 'Oficial Referencial';
    }
    if (esMercado(f) && esMercado(t)) return 'Mercado Referencial';
    if (f == SourceCategory.mixed && t == SourceCategory.mixed) {
      return 'Promedio Referencial';
    }
    return 'Referencial';
  }

  /// La divisa cuyas fuentes alimentan el par (H-24): la de origen si
  /// tiene fuentes (VES→USD), si no la de destino (USD→VES — el dólar es
  /// el puente de la app, no una fuente elegible).
  Currency get _fuenteCurrency =>
      RateSource.sourcesFor(from).isNotEmpty ? from : to;

  Future<void> _openSourcesSheet(BuildContext context, WidgetRef ref) async {
    // v59 (orden del dueño · tasas del par): par SIN conversión directa →
    // la hoja muestra SOLO las tasas del CRUCE (referenciales por puente
    // USD + manual del par) — nada de listar las patas del dólar una por
    // una. Par DIRECTO → las fuentes del par, como siempre (F6).
    final store = ref.read(appStoreProvider);
    final bool directo = _sourcesForPairDirectos().isNotEmpty;
    if (!directo) {
      // v60 (opción global integrada): la salida «seguir usando la global»
      // vive DENTRO del selector — retira el override del conversor en
      // ambas patas del par (si lo hay).
      final bool hayOverride = <Currency>[from, to].any(
        (c) => store.data.settings.rateSourcesByModule.containsKey(
          moduleRateKey(RateModule.converter.code, c.code),
        ),
      );
      await showPairReferentialSheet(
        context,
        ref: ref,
        from: from,
        to: to,
        ctx: ctx,
        onClearOverride: hayOverride
            ? () {
                store.setModuleRateSource(RateModule.converter, from, null);
                store.setModuleRateSource(RateModule.converter, to, null);
              }
            : null,
      );
      return;
    }
    final c = _fuenteCurrency;
    // v60 (opción global integrada): igual en la hoja de fuentes del par —
    // la fila «Seguir usando la global» vive dentro del menú, no como botón
    // suelto fuera del selector.
    final bool hayOverride = store.data.settings.rateSourcesByModule
        .containsKey(moduleRateKey(RateModule.converter.code, c.code));
    await showRateSheet(
      context,
      ref: ref,
      currency: c,
      ctx: ctx,
      currentId: activeSourceId,
      title: 'Fuentes de ${from.code} → ${to.code}',
      sourceIds: _sourcesForPairDirectos().map((s) => s.id).toList(),
      onPick: (id) => onPickSource(c, id),
      onClearOverride: hayOverride
          ? () => store.setModuleRateSource(RateModule.converter, c, null)
          : null,
    );
  }

  /// Fuentes con arista DIRECTA entre ambas divisas (v59: la rama de arriba
  /// de _sourcesForPair ya no se mezcla con los tramos del puente).
  List<RateSource> _sourcesForPairDirectos() => RateSource.all
      .where(
        (s) =>
            (s.base == from && s.quote == to) ||
            (s.base == to && s.quote == from),
      )
      .toList();

  /// v36 (F4): fila GEMELA con orden claro — [divisa] [símbolo]
  /// [monto alineado a la derecha]. v50 (orden del dueño): sin las palabras
  /// «De»/«A» — la conversión también puede leerse al revés y solo
  /// confunden; el swap y las banderas de cada divisa dicen la dirección.
  /// El lado activo lleva una caja delineada y superficie propia; el
  /// pasivo queda en tinta atenuada.
  Widget _filaCampo(
    BuildContext context, {
    required TextEditingController ctrl,
    required Currency cur,
    required bool activo,
    required bool conValor,
    required String hint,
    required VoidCallback onTap,
    required ValueChanged<Currency> onPick,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: activo ? scheme.surfaceContainerLowest : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              // v54 (GF-B7): el lado ACTIVO era el único indicador de estado
              // y su borde al 28 % medía ~1.6:1 claro / ~2.2:1 oscuro (bajo
              // el 3:1 del 1.4.11) — anillo pleno, visible en ambos temas.
              color: activo ? scheme.primary : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              CurrencySelect(value: cur, onChanged: onPick),
              const SizedBox(width: 8),
              Text(
                cur.symbol,
                style: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 17,
                  // v41 (DEPS-4): w700 — SpaceGrotesk declara 500/700; el
                  // w600 renderizaba Bold en silencio (matching arriba).
                  fontWeight: FontWeight.w700,
                  color: activo ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: MoneyField(
                  controller: ctrl,
                  readOnly: true,
                  onTap: onTap,
                  textAlign: TextAlign.right,
                  maxDecimals: 6,
                  style: VeText.displayNum(
                    30,
                    color: (activo || conValor)
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                    weight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    border: InputBorder.none,
                    isCollapsed: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    hintStyle: VeText.displayNum(
                      30,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final ok = plan != null && result > 0;
    final activeSrc = RateSource.of(activeSourceId);
    // v50 (orden del dueño): la tasa EXISTE aunque el usuario no haya
    // escrito monto — el selector jamás dice «sin tasa» solo porque los
    // inputs están vacíos. El sello de actualización (frescura) vive
    // SIEMPRE presente; «sin tasa» solo cuando la fuente no tiene dato.
    final bool tieneTasa =
        (plan?.rate ?? 0) > 0 || ctx.rate(activeSourceId) > 0;
    // v34 · tinta de la categoría de la tasa activa — pinta el nombre y el
    // difuminado del selector (orden del dueño). v53: un par manual del
    // usuario (id 'VES/USD') pinta con la tinta manual, no neutra.
    final bool parManual = activeSrc == null && activeSourceId.contains('/');
    final Color tipoInk = activeSrc == null
        ? (parManual
              ? categoryInk(context, SourceCategory.manual)
              : scheme.onSurface)
        : categoryInk(context, activeSrc.category);
    // Texto en la tinta oscurecida para AA sobre el difuminado; el
    // degradado conserva la tinta plena.
    final Color tipoText = activeSrc == null
        ? (parManual
              ? SourceCategory.manual.textInk(context)
              : scheme.onSurface)
        : activeSrc.category.textInk(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── v50 (orden del dueño): selector de tasa — rótulo «Tasa:» al
        // lateral (dice QUÉ se está eligiendo y mantiene todo ordenado),
        // nombre COLOREADO y sello de actualización SIEMPRE presente — el
        // estado de la fuente no depende de que el usuario escriba.
        // v48 (B-1): declara su rol button (gemelo _SelectorTasa de la
        // Lista, patrón B-2 v47) — la ÚNICA vía a «Fuentes de USD → VES»
        // desde el Conversor.
        Semantics(
          button: true,
          child: InkWell(
            onTap: () => _openSourcesSheet(context, ref),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.ve.colorScheme.border),
                // v34 · difuminado del color del tipo de tasa (orden del
                // dueño): la selección se intuye del color antes de leer.
                gradient: tieneTasa
                    ? LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          tipoInk.withValues(alpha: 0.12),
                          tipoInk.withValues(alpha: 0.01),
                        ],
                      )
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // v50: «Tasa:» — el rótulo lateral que ordena la fila.
                      Text(
                        'Tasa:',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // v36 (F2) · v59: el nombre dice la FUENTE del par o
                      // el TIPO referencial del cruce — nada más.
                      Expanded(
                        child: Text(
                          _nombreFuente(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: tieneTasa
                                ? tipoText
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        LucideIcons.chevronDown,
                        size: 17,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  // v60 (orden del dueño · indicador de vista activa): el
                  // selector activo muestra SOLO el nombre de la tasa y la
                  // fecha de última actualización — sin valores de cálculo
                  // (la línea «1 FROM = N TO» se retiró; el resultado vive
                  // abajo, en el monto del par).
                  const SizedBox(height: 3),
                  Text(
                    tieneTasa ? frescura : 'sin tasa',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _filaCampo(
          context,
          ctrl: fromCtrl,
          cur: from,
          activo: driver != 'to',
          conValor: fromCtrl.text.isNotEmpty,
          hint: 'Monto',
          onTap: () => onDriverTap('from'),
          onPick: onFrom,
        ),
        // v36 (F4): la fila del swap ocupa TODO el ancho — el hairline
        // cruza la pantalla y el botón 44×44 queda en el eje entre los dos
        // campos (antes el SizedBox medía solo el botón y el swap se pegaba
        // al margen izquierdo).
        // v36 (F4): 56 px de fila para que el botón 44×44 respire y no
        // colisione con los bordes de los inputs.
        SizedBox(
          width: double.infinity,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Positioned.fill(child: Center(child: Divider(height: 1))),
              _SwapBtn(onTap: onSwap),
            ],
          ),
        ),
        _filaCampo(
          context,
          ctrl: toCtrl,
          cur: to,
          activo: driver == 'to',
          conValor: ok,
          // v53: hint neutro — el campo pasivo TAMBIÉN es editable (v19) y
          // «Resultado» reinstalaba el sesgo direccional que retiró «De/A».
          hint: 'Monto',
          onTap: () => onDriverTap('to'),
          onPick: onTo,
        ),
        // v2.0 (Regla 2 · aclaración de las conversiones): cuando el par
        // cruza dos divisas no-USD por el puente del dólar, la app ACLARA
        // el cruce equivalente con SOLO fuentes oficiales bancarias — se
        // llama «Oficial Referencial · puente USD» (jamás «Oficial» a
        // secas) y hereda el PEOR estatus de sus operandos. Sin dato
        // bancario en algún lado, la línea no aparece (nada se inventa).
        // v59: si la tasa ACTIVA ya es el Oficial Referencial, el selector
        // de arriba lo está mostrando — la línea no se repite.
        if (from != Currency.usd &&
            to != Currency.usd &&
            from != to &&
            plan != null &&
            !plan!.direct &&
            _nombreReferencial() != 'Oficial Referencial') ...[
          const SizedBox(height: 8),
          Builder(
            builder: (context) {
              final ref = ctx.referentialCross(from, to);
              if (ref == null || ref.rate <= 0) return const SizedBox.shrink();
              final sem = VeColors.of(context);
              final ink = switch (ref.status) {
                RateStatus.ok => sem.pos,
                RateStatus.degraded => sem.warn,
                _ => scheme.onSurfaceVariant,
              };
              return Semantics(
                // D10 (Fase 3 · B7): la etiqueta del cruce sale del modelo
                // (ReferentialCross.label — Regla 2.1: nunca «Oficial» solo),
                // no de un literal gemelo en la UI.
                label:
                    'Cruce ${ref.label}: '
                    '1 ${from.code} = ${fmtRate(ref.rate)} ${to.code}',
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    children: [
                      Icon(LucideIcons.arrowLeftRight, size: 12, color: ink),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          // D10 (Fase 3 · B7): mismo molde — el nombre del
                          // cruce vive en el modelo; aquí solo se compone
                          // con la cifra y el estatus.
                          '${ref.label}: '
                          '1 ${from.code} = ${fmtRate(ref.rate)} ${to.code}'
                          '${ref.status == RateStatus.ok ? '' : ' · ${ref.status.label.toLowerCase()}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _SwapBtn extends ConsumerStatefulWidget {
  const _SwapBtn({required this.onTap});
  final VoidCallback onTap;
  @override
  ConsumerState<_SwapBtn> createState() => _SwapBtnState();
}

class _SwapBtnState extends ConsumerState<_SwapBtn> {
  double _turns = 0;
  @override
  Widget build(BuildContext context) {
    final shad = context.ve;
    final scheme = shad.colorScheme;
    final bool dark = context.ve.brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: 'Invertir par',
      child: TapScale(
        onTap: () {
          setState(() => _turns += 0.5);
          widget.onTap();
        },
        child: AnimatedRotation(
          turns: _turns,
          duration: const Duration(milliseconds: 220),
          curve: kEaseVe,
          child: Container(
            // v34 · swap como BOTÓN de verdad (hallazgo del dueño): el
            // glifo plano sobre el hairline parecía un gráfico cortado y
            // no un control. Caja delineada de 40×40 con superficie OPACA
            // — el hairline muere detrás, el botón se lee tocable — y la
            // pista de golpe sigue siendo 44×44 (pez 2-a P1-1).
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.card,
              border: Border.all(
                color: dark
                    ? VeColors.lineStrongDark
                    : VeColors.lineStrongLight,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.swap_vert, size: 20, color: scheme.foreground),
          ),
        ),
      ),
    );
  }
}
