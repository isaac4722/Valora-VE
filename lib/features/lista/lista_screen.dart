/// ─── Lista / «Calculadora de compras» (§9.3 · TASK-34 lenguaje Ve) ──────────
/// Hero total (odómetro) en TARJETA de superficie (v29 H-31) · tope de
/// gasto del mes con INPUT a la vista (v39, rebranding del presupuesto)
/// con selector de tasa GRANDE (H-33) · captura por espacios lógicos
/// QUÉ·CUÁNTO·DÓNDE (H-34) · sala en vivo como entrada propia bajo el
/// título (H-37 · v69: el banner SUBE al tope, bajo el título) · barra
/// pegadiza en bottomNavigationBar (v30 V-1: jamás tapa los campos · v69:
/// respiro leve de 6 px sobre la barra de tabs) · captura manual con
/// detalle en tarjeta propia (precio, cantidad, tienda, escáner ROI) ·
/// ítems en BLOQUES delineados (v69 · orden del dueño): nombre COMPLETO +
/// detalle pintado + TODOS los atajos (marcar · cantidad · editar ·
/// eliminar) · checkout en SHEET Ve con multitienda, «ya existe» y foto
/// de ticket · vuelto MULTI-DIVISA · dividir con propina.
///
/// v29 (H-35/H-36): plantillas y toggle «Más» ELIMINADOS — nada se esconde:
/// las frecuentes las cubre el picker del estado vacío y los totales son
/// la constancia del checkout. v39: el alta rápida por nombre también se
/// retiró — la captura tiene UN solo punto de entrada.
///
/// Decisiones de iconos (v17.2): escanear = Lucide scanBarcode, historial =
/// Lucide receiptText, sala = Lucide users.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/analytics.dart' as an;
import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/store.dart';
import '../../room/room_controller.dart';
import '../../services/quick_actions.dart' show scanRequest;
import '../../widgets/rate_sheet.dart';
import '../../widgets/ui.dart';
import 'cachea_sheet.dart';
import 'checkout_modal.dart';
import 'item_editor.dart';
import 'roi_scanner.dart';
import '../room/room_sheet.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:valorave/core/ve_theme.dart';

/// v59 (orden del dueño · presupuesto como guía): antes de AGREGAR un
/// ítem que sobrepasa el tope del mes, la app pregunta — con las opciones
/// de aceptar y agregar o cancelar (y editar). Sin tope fijado, o si el
/// ítem cabe, no se pregunta nada (la compra fluye como siempre).
///
/// Devuelve 'add' (agregar igual) · 'edit' (abrir el editor con el ítem)
/// o 'cancel'.
Future<String> _preguntarSobreTope(
  BuildContext context, {
  required AppStore store,
  required CartItem item,
}) async {
  final budget = store.data.budget;
  if (budget.amount <= 0) return 'add';
  final ctx = store.contextOf(module: RateModule.calculator);
  final uBudget = ctx.unitsPerUSD(CurrencyX.from(budget.currency)) ?? 0;
  // v65 (GF-A5): la divisa del TOPE sin tasa viva tampoco pasa muda —
  // con el tope inmedible ningún ítem pasaría por el pop-up del §9 y la
  // promesa quedaba desactivada en silencio (el panel muestra «—» pero el
  // aviso no se decía). Misma pieza del v63 GF-A4.
  if (uBudget <= 0) {
    return _topeInmedible(context, moneda: budget.currency, nombre: item.name);
  }
  final budgetUsd = budget.amount / uBudget;
  final rawUsd = item.price * item.quantity;
  final itemUsd = rawUsd > 0
      ? ctx.toUSD(rawUsd, CurrencyX.from(item.currency))
      : 0.0;
  final totalNow = cartTotals(store.cart, ctx).usd;

  // v63 (GF-A4): el ÍTEM en divisa sin tasa viva no pasa mudo — §9 promete
  // el tope y «no se puede medir» se dice; el caso gratis (raw 0) sí entra.
  if (rawUsd > 0 && itemUsd <= 0) {
    return _topeInmedible(context, moneda: item.currency, nombre: item.name);
  }
  if (itemUsd <= 0 || totalNow + itemUsd <= budgetUsd) return 'add';

  // El candidato sobrepasa: cifras honestas antes de decidir.
  final cur = CurrencyX.from(budget.currency);
  final nuevoTotal = (totalNow + itemUsd) * uBudget;
  final pct = budgetUsd > 0 ? (totalNow + itemUsd) / budgetUsd * 100 : 0.0;
  final decidio = await showDialog<String>(
    context: context,
    builder: (dctx) => AlertDialog(
      title: const Text('Sobrepasa tu tope'),
      content: Text(
        '«${item.name}» te deja en '
        '${fmtMoney(nuevoTotal, cur)} ${cur.code} de un tope de '
        '${fmtMoney(budget.amount, cur)} ${cur.code} '
        '(${fmtNum(pct, decimals: 0)} %).\n\n'
        '¿Agregarlo igual o revisar la compra?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dctx, 'cancel'),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dctx, 'edit'),
          child: const Text('Editar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dctx, 'add'),
          child: const Text('Agregar igual'),
        ),
      ],
    ),
  );
  return decidio ?? 'cancel';
}

/// v63 (GF-A4) · v65 (GF-A5) · «No se pudo medir el tope» — el §9 promete
/// el pop-up del tope y una medición imposible (ítem o TOPE en divisa sin
/// tasa viva) jamás pasa en silencio. Tres salidas honestas: agregar igual
/// · editar · cancelar.
Future<String> _topeInmedible(
  BuildContext context, {
  required String moneda,
  required String nombre,
}) async {
  final decidio = await showDialog<String>(
    context: context,
    builder: (dctx) => AlertDialog(
      title: const Text('No se pudo medir el tope'),
      content: Text(
        'Sin tasa viva para $moneda no sabemos cuánto suma '
        '«$nombre» en tu tope. ¿Agregarlo igual, revisarlo o cancelarlo?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dctx, 'cancel'),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dctx, 'edit'),
          child: const Text('Editar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dctx, 'add'),
          child: const Text('Agregar igual'),
        ),
      ],
    ),
  );
  return decidio ?? 'cancel';
}

class ListaScreen extends ConsumerStatefulWidget {
  const ListaScreen({super.key});

  @override
  ConsumerState<ListaScreen> createState() => _ListaScreenState();
}

class _ListaScreenState extends ConsumerState<ListaScreen> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  // v62 (G3): el foco va al PRIMER campo que falta al agregar (molde B6
  // v61 de cuentas) — el toast refuerza, el campo queda a la vista.
  final FocusNode _fnNombre = FocusNode();
  final FocusNode _fnPrecio = FocusNode();
  // v65 (G-B1 · Goldfish): la cadena IME de la captura (el barrido G-B7
  // v63 arregló SOLO product_sheet) — Producto → Cant. → Precio → Tienda
  // → agregar. «Listo» solo cerraba el teclado y el usuario volvía a
  // tocar cada campo.
  final FocusNode _fnCant = FocusNode();
  final FocusNode _fnTienda = FocusNode();
  final _qtyCtrl = TextEditingController(text: '1');
  final _storeCtrl =
      TextEditingController(); // tienda sugerida (anti-duplicado)
  String _addCurrency = 'VES';
  String _storeName = '';

  @override
  void initState() {
    super.initState();
    // Shortcut «Escanear» del launcher: si hay petición pendiente, abre el
    // escáner en el primer frame (quick_actions → scanRequest).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (scanRequest.value) {
        scanRequest.value = false;
        _scanItem(ref.read(appStoreProvider));
      }
    });
    scanRequest.addListener(_onScanRequest);
  }

  void _onScanRequest() {
    if (!mounted || !scanRequest.value) return;
    scanRequest.value = false;
    _scanItem(ref.read(appStoreProvider));
  }

  @override
  void dispose() {
    scanRequest.removeListener(_onScanRequest);
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _fnNombre.dispose();
    _fnPrecio.dispose();
    _fnCant.dispose();
    _fnTienda.dispose();
    _qtyCtrl.dispose();
    _storeCtrl.dispose();
    super.dispose();
  }

  /// Escanea con el escáner ROI (solo recuadro central) y resuelve el código:
  /// · Producto del libro con precio → directo al carrito.
  /// · Ítem ya en la lista → suma 1 (aviso honesto, sin duplicar).
  /// · Nada registrado → diálogo honesto con «Repetir escaneo» y
  ///   «Agregar manualmente» (requisito E).
  Future<void> _scanItem(AppStore store) async {
    final code = await RoiScannerScreen.scan(context);
    if (!mounted) return;
    if (code == '__manual__') {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialog) => AlertDialog(
            title: const Text('Código a mano'),
            // v68 (GF-A1 · Goldfish): el dispose corre cuando la RUTA se
            // desmonta de verdad (VeDisposeOwner), no en el pop (molde
            // _RecordEditDialog, v67 GF-A2b).
            content: VeDisposeOwner(
              onDispose: ctrl.dispose,
              child: TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                onChanged: (_) => setDialog(() {}),
                decoration: const InputDecoration(hintText: 'Código de barras'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                // v53: «Buscar» con el campo vacío era un no-op mudo — el
                // botón nace apagado y se enciende al teclear.
                onPressed: ctrl.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: const Text('Buscar'),
              ),
            ],
          ),
        ),
      );
      // El texto se lee antes de que la ruta se desmonte (vivo cuando el
      // future resuelve); el dispose corre en VeDisposeOwner (v68 GF-A1).
      final manual = ctrl.text.trim();
      if (ok != true || !mounted) return;
      if (manual.isEmpty) return;
      await _resolveScannedCode(store, manual);
      return;
    }
    if (code == null || code.isEmpty) return;
    await _resolveScannedCode(store, code);
  }

  /// Resolución de un código escaneado/escrito a mano (requisitos E y D).
  Future<void> _resolveScannedCode(AppStore store, String scanned) async {
    // 1) ¿Producto registrado en el libro?
    final matches = store.products.where((p) => p.barcode == scanned).toList();
    if (matches.isNotEmpty) {
      final p = matches.first;
      final last = p.latestRecord;
      if (last != null) {
        // Precio vigente del libro → directo al carrito (v59: salvo que
        // SOBREPASE el tope — ahí decide el dueño y «Editar» abre el
        // editor con el código precargado).
        final candidato = CartItem(
          id: '',
          productId: p.id,
          name: p.name,
          quantity: int.tryParse(_qtyCtrl.text) ?? 1,
          price: last.originalPrice,
          currency: last.currency,
          barcode: p.barcode,
        );
        final decide = await _preguntarSobreTope(
          context,
          store: store,
          item: candidato,
        );
        if (decide == 'cancel') return;
        if (decide == 'edit') {
          await _openEditorForCode(store, p.barcode ?? '', presetName: p.name);
          return;
        }
        store.addToCart(candidato);
        if (_storeName.trim().isNotEmpty) store.addStore(_storeName);
        if (!mounted) return;
        showToast(
          context,
          '${p.name} · ${fmtMoneyCode(last.originalPrice, last.currency)} agregado',
          kind: ToastKind.ok,
        );
        return;
      }
      // Registrado pero sin precios → editor prellenado (nombre + código).
      await _openEditorForCode(store, scanned, presetName: p.name);
      return;
    }
    // 2) ¿Ya está en la lista? → suma 1 (no duplica renglón).
    final inCart = store.cart.where((c) => c.barcode == scanned).toList();
    if (inCart.isNotEmpty) {
      final c = inCart.first;
      store.updateCartItem(
        c.id,
        c.copyWith(quantity: (c.quantity + 1).clamp(1, 999)),
      );
      showToast(context, '${c.name} ya está en tu lista — sumé 1');
      return;
    }
    // 3) Código sin registrar → diálogo honesto (requisito E).
    if (!mounted) return;
    final action = await showDialog<String>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Código no registrado'),
        content: Text('El código $scanned no está en tu libro ni en la lista.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, 'rescan'),
            child: const Text('Repetir escaneo'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dctx, 'manual'),
            child: const Text('Agregar manualmente'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'rescan') {
      await _scanItem(store);
      return;
    }
    if (action == 'manual') {
      await _openEditorForCode(store, scanned);
    }
  }

  /// Abre el editor de ítems prellenado con el código escaneado.
  Future<void> _openEditorForCode(
    AppStore store,
    String code, {
    String? presetName,
  }) async {
    final res = await showItemEditorSheet(
      context,
      store: store,
      presetName: presetName,
      presetBarcode: code,
    );
    await _resolveEditorResult(store, res);
  }

  /// Resultado del editor: valida y agrega (el editor nunca entrega un ítem
  /// incompleto, pero la validación del caller se conserva por contrato).
  Future<void> _resolveEditorResult(
    AppStore store,
    ItemEditorResult? res,
  ) async {
    final item = res?.item;
    if (res == null || item == null || res.remove) return;
    if (!mounted) return;
    if (item.name.trim().isEmpty || item.price <= 0) {
      showToast(
        context,
        'Escribe nombre y precio válidos (> 0)',
        kind: ToastKind.warn,
      );
      return;
    }
    // v59 (presupuesto como guía): si el ítem SOBREPASA el tope, decide
    // el usuario — agregar igual, editar o cancelar.
    final decide = await _preguntarSobreTope(context, store: store, item: item);
    if (decide == 'cancel') return;
    if (decide == 'edit') {
      await _editCartItemFrom(store, item);
      return;
    }
    store.addToCart(item);
    if (_storeName.trim().isNotEmpty) store.addStore(_storeName);
  }

  /// Reabre el editor con el ítem precargado (rama «Editar» del pop-up del
  /// tope, v59): el usuario ajusta cantidad o precio y vuelve a intentar.
  Future<void> _editCartItemFrom(AppStore store, CartItem item) async {
    final res = await showItemEditorSheet(context, store: store, initial: item);
    await _resolveEditorResult(store, res);
  }

  Future<void> _addItem(AppStore store) async {
    // v40 (COD-13): el visualizador no muta — la UI lo dice aquí.
    if (_roomViewOnly) {
      _warnViewer(context);
      return;
    }
    final name = _nameCtrl.text.trim();
    final price = parseLocaleNum(_priceCtrl.text) ?? 0;
    final qty = int.tryParse(_qtyCtrl.text) ?? 1;
    if (name.isEmpty || price <= 0) {
      final node = name.isEmpty ? _fnNombre : _fnPrecio;
      final ctx = node.context;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 250),
          alignment: 0.2,
        );
      }
      node.requestFocus();
      showToast(
        context,
        'Escribe nombre y precio válidos (> 0)',
        kind: ToastKind.warn,
      );
      return;
    }
    final candidato = CartItem(
      id: '',
      name: name,
      quantity: qty.clamp(1, 999),
      price: price,
      currency: _addCurrency,
      store: _storeName.trim().isEmpty ? null : _storeName.trim(),
    );
    // v59 (presupuesto como guía): si sobrepasa el tope, decide el dueño
    // — «Editar»/«Cancelar» dejan los campos como están para ajustar.
    final decide = await _preguntarSobreTope(
      context,
      store: store,
      item: candidato,
    );
    if (decide != 'add') return;
    // v21.2: toque de luz al comprometer el ítem — feedback físico del
    // «ya quedó», complementa el toast (no-op en web).
    HapticFeedback.lightImpact();
    store.addToCart(candidato);
    if (_storeName.trim().isNotEmpty) store.addStore(_storeName);
    _nameCtrl.clear();
    _priceCtrl.clear();
    _qtyCtrl.text = '1';
    // v65 (G-B1): el foco vuelve al nombre — la captura en cadena sigue
    // (Enter → Enter → Enter sin volver a tocar la pantalla).
    _fnNombre.requestFocus();
  }

  /// Sala: conectado → pantalla de la sala; sin sala → crear/unirse.
  void _openRoom(BuildContext context) {
    final room = ref.read(roomControllerProvider);
    if (room.connected) {
      context.push('/sala-viva');
    } else {
      showRoomSheet(context);
    }
  }

  /// v40 (COD-13): visualizador en sala conectada — la UI no deja mutar
  /// (antes el gate vivía solo en _emit: el cambio se aplicaba local, no
  /// salía nunca y el próximo evento remoto lo pisaba: trabajo perdido).
  bool get _roomViewOnly {
    final room = ref.read(roomControllerProvider);
    return room.connected && room.isViewer;
  }

  /// v40 (COD-13): el aviso del visualizador (una sola redacción).
  void _warnViewer(BuildContext context) => showToast(
    context,
    'Eres visualizador: puedes VER la lista, pero no modificarla',
    kind: ToastKind.warn,
  );

  /// v53: «Vaciar» confirma antes de borrar TODA la lista — la acción
  /// destructiva masiva no puede vivir en un botón fantasma de 36 px.
  Future<void> _confirmarVaciar(AppStore store) async {
    final n = store.cart.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Vaciar la lista?'),
        content: Text(
          n == 1
              ? 'Se quita el único ítem de la lista.'
              : 'Se quitan los $n ítems de la lista.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Conservar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Vaciar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) store.clearCart();
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;
    final room = ref.watch(roomControllerProvider);
    // v40 (COD-13): visualizador en sala — la fila entera avisa en vez de
    // mutar en silencio.
    final viewOnly = room.connected && room.isViewer;
    final ctx = store.contextOf(module: RateModule.calculator);
    final calcCur = CurrencyX.from(store.settings.calcCurrency);
    final totals = cartTotals(store.cart, ctx);
    final double totalInCalc = calcCur == Currency.usd
        ? totals.usd
        : (ctx.unitsPerUSD(calcCur) ?? 0) > 0
        ? totals.usd * (ctx.unitsPerUSD(calcCur) ?? 0.0)
        : 0.0;
    final uCalc = ctx.unitsPerUSD(calcCur) ?? 0;
    // v56 (Goldfish): la divisa de cálculo puede quedar sin tasa viva —
    // el héroe entonces NO pinta «0,00» decorativo (§1.2): dice «sin tasa».
    final bool calcSinTasa = calcCur != Currency.usd && uCalc <= 0;
    // v56 (Goldfish): divisas del carrito sin tasa viva — el total USD las
    // omite en silencio (motor compartido con el checkout, que ya lo avisa
    // desde v54); la Lista se queda atrás. Cuota de ÍTEMS por divisa.
    final Map<String, int> itemsSinTasa = {};
    for (final item in store.cart) {
      final c = CurrencyX.from(item.currency);
      if ((ctx.unitsPerUSD(c) ?? 0) <= 0) {
        itemsSinTasa[c.code] = (itemsSinTasa[c.code] ?? 0) + 1;
      }
    }
    // Sugerencia pasiva anti-duplicado de tienda (nunca bloquea).
    final typed = _storeName.trim();
    final String? rawSuggest = typed.length >= 3
        ? an.findSimilarStore(typed, store.stores)
        : null;
    final String? suggestion = (rawSuggest != null && rawSuggest != typed)
        ? rawSuggest
        : null;
    final bool hasCart = store.cart.isNotEmpty;

    // v59 (orden del dueño · funciones por país): Cashea es una herramienta
    // VENEZOLANA (BNPL con red propia en el país) — solo se muestra con el
    // país VE. Para CO/MX/BR/US no existe un equivalente igualmente fuerte e
    // indispensable dentro del alcance de la app (Kueski/Addi/Pix parcelado
    // son nichos que la lista no necesita para funcionar), así que fuera
    // de Venezuela la Lista queda genérica: nada se agrega «porque existe».
    final bool esVe = CountryX.from(store.settings.country) == Country.VE;

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      // v30 (V-1): la barra pegadiza vive en bottomNavigationBar — el cuerpo
      // se acota a su medida y NADA queda tapado (antes flotaba en un
      // Positioned sobre el ListView y cortaba la fila Cant./Precio/moneda).
      bottomNavigationBar: hasCart
          ? VeStickyBar(
              children: [
                // v39 (orden del dueño): «Cálculo Cashea» toma el puesto de
                // «Dividir cuenta» — el reparto es cosa de AL PAGAR y vive
                // DENTRO del checkout. Misma talla lg que su gemela.
                // v42 (Goldfish M-6): sin FittedBox por fuera — el propio
                // VeBtn encoge su etiqueta.
                // v59: solo Venezuela (función del contexto del país).
                if (esVe)
                  VeBtn(
                    variant: VeBtnVariant.secondary,
                    size: VeBtnSize.lg,
                    expands: true,
                    icon: LucideIcons.calculator,
                    onPressed: () => showCacheaSheet(
                      context,
                      ref: ref,
                      totalInCalc: totalInCalc,
                      calcCur: calcCur,
                      totalUsd: totals.usd,
                      ctx: ctx,
                    ),
                    child: const Text('Cálculo Cashea'),
                  ),
                // v39 (orden del dueño): «Cerrar compra» LIMPIO y estático —
                // sin monto ni cifra alguna; el total vive en el héroe de
                // la pantalla. Misma talla lg que su gemela.
                VeBtn(
                  variant: VeBtnVariant.primary,
                  size: VeBtnSize.lg,
                  expands: true,
                  icon: LucideIcons.wallet,
                  onPressed: () => showCheckoutSheet(context),
                  child: const Text('Cerrar compra'),
                ),
              ],
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // v32 (orden del dueño): el TÍTULO VA SOLO — sin iconos a la
          // derecha. v34: REJERARQUIZACIÓN de la pantalla (orden del
          // dueño) — primero lo que se hace todos los días (ver el total y
          // capturar productos), después la lista viva, y AL FINAL la
          // configuración y las puertas de navegación.
          VeTitle(child: Text('Lista de compras')),
          // ── 0 · SALA AL TOPE (v69 · orden del dueño: «ubica el apartado
          // de sala al tope debajo del título»): el banner SUBE desde el
          // fondo (v55) y nace JUSTO BAJO el título, antes del héroe del
          // total — quien compra EN SALA lo primero que necesita ver es
          // que la sala vive. Punto que late, código y dispositivos,
          // «Volver» directo a la sala; sin sala, la puerta neutra al hub.
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _SalaBanner(room: room, onTap: () => _openRoom(context)),
          ),
          // ── 1 · El héroe: el CÁLCULO y el TOTAL en UNA tarjeta (v52,
          // orden del dueño: «el cálculo de lista debería estar SOBRE la
          // tarjeta del total» — se conserva). v55 (orden del dueño):
          // el cálculo vive en UNA FILA PLANA dentro de la tarjeta (fuente
          // + cifra a la izquierda · píldora de moneda a la derecha) —
          // sin el selector delineado con gradiente que metía cajas sobre
          // cajas en el tope. La denominación monetaria sigue siendo PARTE
          // de la cifra: etiqueta al lado del número + USD de referencia.
          ReadWindow(
            key: const Key('lista-hero-total'),
            semanticLabel:
                'Total de la compra: ${fmtMoney(totalInCalc, calcCur)} ${calcCur.code}',
            // v52 (ancho, orden del dueño): la tarjeta ES tan ancha como
            // el contenedor de captura — el padding por defecto del
            // ReadWindow (14 px por lado) la metía 28 px hacia adentro y
            // desalineaba la pantalla.
            padding: EdgeInsets.zero,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                // v36 (Goldfish m10): la misma piel de tarjeta del Inicio y
                // Ajustes (superficie + hairline + radio 16).
                color: scheme.surface,
                border: Border.all(color: context.ve.colorScheme.border),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── El cálculo, ENCIMA del total (v52 · V1 «unidos») ──
                  _CalculosLista(
                    store: store,
                    calcCur: calcCur,
                    onCalcCurrency: (c) =>
                        store.setSetting('calcCurrency', c.code),
                  ),
                  // Hairline que separa el cálculo del resultado.
                  Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    color: context.ve.colorScheme.border,
                  ),
                  // ── El total, con SU moneda a la vista ──
                  Row(
                    children: [
                      Text(
                        'TOTAL DE LA COMPRA',
                        style: VeText.labelCaps(
                          11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      // Contador de ítems VISIBLE (fix): antes un LiveBadge
                      // con live:false — que colapsa a SizedBox.shrink() y
                      // jamás se pintaba (elemento muerto en el héroe).
                      Stamp(
                        '${store.cart.length} '
                        '${store.cart.length == 1 ? 'ítem' : 'ítems'}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        // H-31: escala gradual — la cifra display 30 cede
                        // tamaño antes que romper la línea.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: calcSinTasa && hasCart
                              // v56: sin tasa viva para la divisa de
                              // cálculo el héroe dice la verdad (§1.2) —
                              // «0,00» con el carrito lleno era mentira.
                              ? Text(
                                  'sin tasa',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                )
                              : Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    AnimatedNumber(
                                      totalInCalc,
                                      // Héroe: cifra 30 tabular (v23.2: escala única
                                      // con el Conversor).
                                      style: VeText.displayNum(
                                        30,
                                        color: scheme.onSurface,
                                      ),
                                      decimals: smartDecimals(
                                        totalInCalc,
                                        calcCur,
                                      ),
                                    ),
                                    // v52 (rebranding, orden del dueño): la
                                    // denominación VIAJA con la cifra — 17 w800
                                    // (talla título del sistema) al lado del
                                    // número: imposible no ver en qué moneda está
                                    // la suma. El rótulo de arriba ya no repite
                                    // la divisa (una sola ancla, la que importa).
                                    const SizedBox(width: 6),
                                    Text(
                                      calcCur.symbol,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      // Extra USD al lado (si la moneda de cálculo NO es
                      // USD) — la MISMA gramática que la cifra principal:
                      // código textual, no iconitos que a 14 px parecen
                      // ruido (hallazgo del gate visual v52).
                      if (calcCur != Currency.usd && totals.usd > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 10, bottom: 5),
                          child: Text(
                            '≈ ${fmtMoney(totals.usd, Currency.usd)} USD',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // ── 2 · Zona de captura · v34: SUBE justo debajo del total — es
          // lo que se hace TODOS los días; la configuración vive abajo.
          // v55: Key estable (el ancla del tour se retiró con el motor).
          Padding(
            key: const Key('lista-captura'),
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VeEyebrow(child: const Text('AGREGAR PRODUCTO')),
                // v40 (COD-13): el visualizador VE la lista — el aviso
                // ocupa el puesto de la captura.
                if (viewOnly)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.eye,
                          size: 13,
                          color: context.ve.colorScheme.mutedForeground,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Eres visualizador: puedes VER la lista, pero '
                            'no modificarla.',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              height: 1.35,
                              color: context.ve.colorScheme.mutedForeground,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                // v39 (orden del dueño): UN SOLO punto de entrada — la
                // alta rápida por nombre se RETIRA (input redundante):
                // quien busca el libro usa «Elegir de mis productos» o el
                // escáner; la captura manual vive en SU PROPIA tarjeta.
                const SizedBox(height: 8),
                // Captura manual con detalle: nombre · cantidad ·
                // escáner · precio + moneda · tienda (sugerencia).
                // v39 (orden del dueño): los campos viven en una caja
                // CLARAMENTE DEFINIDA — superficie + hairline + radio 16,
                // la misma piel del héroe del total (VeCard sin onTap no
                // pinta borde: quedaba flotando sin contenedor).
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border.all(color: context.ve.colorScheme.border),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      // v29 (H-34): captura por espacios lógicos — QUÉ
                      // (Producto · escáner) · CUÁNTO (Cant. · Precio ·
                      // moneda) · DÓNDE (Tienda en fila propia) · acción
                      // a todo lo ancho.
                      // ── QUÉ ──
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: VeInput(
                              key: const Key('lista-nombre'),
                              controller: _nameCtrl,
                              focusNode: _fnNombre,
                              // v65 (GF-A4): el protocolo lista-sync
                              // rechaza nombres > 200 (sanitizeItem) — un
                              // paste largo salía del diff como
                              // item_remove y el ítem DESAPARECÍA en los
                              // pares sin aviso. El tope viaja al campo.
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(200),
                              ],
                              // v52 (orden del dueño): etiqueta FLOTANTE —
                              // después de teclear el campo DECÍA qué es
                              // (el placeholder desaparecía y quedaba
                              // mudo).
                              label: 'Producto',
                              semantic: 'Nombre del producto',
                              // v65 (G-B1): Enter ENCADENA la captura
                              // (nodos explícitos — nextFocus() genérico
                              // salta por el árbol completo).
                              onSubmitted: (_) => _fnCant.requestFocus(),
                              // v40 (COD-11): el circuito «escribiendo…»
                              // nace aquí (el controlador hace throttle).
                              onChanged: (_) =>
                                  ref.read(roomControllerProvider).sendTyping(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // v32 (orden del dueño): el ESCANER se ve — 40
                          // visual / 18 de glifo, centrado contra el input.
                          VeIconBtn(
                            icon: LucideIcons.scanBarcode,
                            size: 40,
                            iconSize: 18,
                            onTap: () => _scanItem(store),
                            label: 'Escanear código de barras',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // ── CUÁNTO ──
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: 76,
                            child: VeInput(
                              key: const Key('lista-cant'),
                              controller: _qtyCtrl,
                              focusNode: _fnCant,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              label: 'Cant.',
                              semantic: 'Cantidad',
                              onSubmitted: (_) => _fnPrecio.requestFocus(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: VeInput(
                              key: const Key('lista-precio'),
                              controller: _priceCtrl,
                              focusNode: _fnPrecio,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              label: 'Precio',
                              semantic: 'Precio unitario',
                              // v65 (G-B1): Precio salta a Tienda (el
                              // selector de moneda queda fuera de la
                              // cadena — mismo molde del alta de producto).
                              onSubmitted: (_) => _fnTienda.requestFocus(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          CurrencySelect(
                            value: CurrencyX.from(_addCurrency),
                            onChanged: (c) =>
                                setState(() => _addCurrency = c.code),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // ── DÓNDE ──
                      VeInput(
                        key: const Key('lista-tienda'),
                        controller: _storeCtrl,
                        focusNode: _fnTienda,
                        onChanged: (v) => setState(() => _storeName = v),
                        label: 'Tienda',
                        semantic: 'Tienda',
                        // v65 (G-B1): el último eslabón agrega — mismo
                        // molde del alta de producto (tienda → crear).
                        onSubmitted: (_) => _addItem(store),
                      ),
                      if (suggestion != null)
                        // Sugerencia PASIVA anti-duplicado: nunca bloquea
                        // el alta. v47 (B-5): botón con nombre + pista 44 —
                        // era un TapScale de ~19 px que TalkBack leía como
                        // texto (el tap REPLAZA el campo tienda).
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Semantics(
                            button: true,
                            label: 'Usar la tienda «$suggestion»',
                            child: SizedBox(
                              height: 44,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TapScale(
                                  onTap: () {
                                    _storeCtrl.text = suggestion;
                                    setState(() => _storeName = suggestion);
                                  },
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.lightbulb,
                                        size: 13,
                                        color: scheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '¿Quizá quisiste «$suggestion»?',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: scheme.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      VeBtn(
                        variant: VeBtnVariant.primary,
                        expands: true,
                        icon: LucideIcons.plus,
                        onPressed: () => _addItem(store),
                        child: const Text('Agregar a la lista'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // ── 2 · TOPE DE GASTO (v59 · orden del dueño): SUBE sobre la
          // captura y la lista — su función es LIMITAR y GUIAR la compra,
          // así que se fija ANTES de comprar. Con barra, porcentaje y
          // aviso configurable de acercamiento al límite.
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _PanelTopeGasto(
              store: store,
              ctx: ctx,
              totalUsd: totals.usd,
            ),
          ),
          // ── 4 · Lista de compras (lo capturado, a la vista).
          if (!hasCart)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: VeEmpty(
                icon: LucideIcons.shoppingCart,
                title: 'Lista vacía',
                sub:
                    'Escribe el producto, escanea su código o elige de '
                    'tu libro de precios.',
                action: VeBtn(
                  size: VeBtnSize.sm,
                  variant: VeBtnVariant.secondary,
                  icon: LucideIcons.listPlus,
                  onPressed: () => _openProductPicker(store),
                  child: const Text('Elegir de mis productos'),
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: VeEyebrow(
                right: VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  // v53: borrar TODO el trabajo de captura exige confirmar
                  // — un tropiezo sobre «Vaciar» no puede desnudar la lista.
                  onPressed: viewOnly ? null : () => _confirmarVaciar(store),
                  child: const Text('Vaciar'),
                ),
                child: const Text('EN LA LISTA'),
              ),
            ),
            // v69 (orden del dueño · «crea bloques para los ítems de la
            // lista»): cada ítem vive en su PROPIA tarjeta delineada con
            // todos sus atajos a la vista (marcar · cantidad · editar ·
            // eliminar) — ya no filas fundidas con divisores. Gap de 8:
            // la misma separación que respira entre los bloques de la
            // captura (construidos en _itemBlocks, que captura cada ítem
            // en su propia iteración).
            ..._itemBlocks(store, ctx, viewOnly),
            // Aviso honesto de tasas faltantes (v54: la divisa de cálculo;
            // v56: también la cuota de ítems por divisa que no suma).
            if (calcSinTasa && !itemsSinTasa.containsKey(calcCur.code))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.triangleAlert,
                      size: 13,
                      color: VeColors.of(context).warn,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      // v67 (GF-B3): el aviso entra/sale con el tablero —
                      // TalkBack lo anuncia (patrón G5/v62; el gemelo del
                      // checkout ya lo lleva). Solo el texto: sin el ícono
                      // para no duplicar la lectura.
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          'Sin tasa viva para ${calcCur.code} — el total en esa moneda no se calcula.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: VeColors.of(context).warn,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            for (final MapEntry(:key, :value) in itemsSinTasa.entries)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.triangleAlert,
                      size: 13,
                      color: VeColors.of(context).warn,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      // v67 (GF-B3): liveRegion — ver el aviso de arriba.
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          'Sin tasa viva para $key: $value ${value == 1 ? 'ítem no suma' : 'ítems no suman'} al total.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: VeColors.of(context).warn,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          // ── 6 · (v39) «Cálculo Cashea» SUBE a la barra inferior — toma el
          // puesto que dejaba «Dividir cuenta»; aquí ya no hay fila propia.
          // ── 7 · (v34 · v36): el Historial de compras vive en Más (F3) — la
          // Sala en vivo ya está arriba, bajo el título (v69).
        ],
      ),
    );
  }

  /// v69 (orden del dueño · bloques): los ítems del carrito como TARJETAS
  /// delineadas separadas por un gap de 8. Cada ítem se captura en SU
  /// iteración del for — los callbacks disparan tras posibles mutaciones
  /// del carrito y deben referir al ítem que pintaron (mismo contrato que
  /// las filas del v30, sin filas fundidas).
  List<Widget> _itemBlocks(AppStore store, RateContext ctx, bool viewOnly) {
    final blocks = <Widget>[];
    for (final item in store.cart) {
      if (blocks.isNotEmpty) blocks.add(const SizedBox(height: 8));
      blocks.add(
        _CartRow(
          item: item,
          ctx: ctx,
          onChecked: (v, by) =>
              viewOnly // v40 (COD-13)
              ? _warnViewer(context)
              : store.updateCartItem(
                  item.id,
                  item.copyWith(
                    checked: v,
                    checkedBy: v ? (by ?? '') : null,
                    clearCheckedBy: !v,
                  ),
                ),
          onQty: (q) =>
              viewOnly // v40 (COD-13)
              ? _warnViewer(context)
              : store.updateCartItem(
                  item.id,
                  item.copyWith(quantity: q.clamp(1, 999)),
                ),
          onRemove: () =>
              viewOnly // v40 (COD-13)
              ? _warnViewer(context)
              : store.removeFromCart(item.id),
          onEdit: () =>
              viewOnly // v40 (COD-13)
              ? _warnViewer(context)
              : _editCartItem(store, item),
        ),
      );
    }
    return blocks;
  }

  /// Picker de productos del libro (prototipo PickSheet): busca, agrega con
  /// el precio vigente o avisa si aún no tiene.
  Future<void> _openProductPicker(AppStore store) {
    return showVeSheet(
      context: context,
      title: 'Mis productos',
      builder: (_) => _ProductPicker(store: store),
    );
  }

  /// Editar ítem → editor con detalle (tienda, código, peso) en sheet Ve.
  Future<void> _editCartItem(AppStore store, CartItem item) async {
    final res = await showItemEditorSheet(
      context,
      store: store,
      initial: item,
      removable: true,
    );
    if (res == null || !mounted) return;
    if (res.remove) {
      store.removeFromCart(item.id);
      return;
    }
    final edited = res.item;
    if (edited == null) return;
    if (edited.name.trim().isEmpty || edited.price <= 0) {
      showToast(
        context,
        'Escribe nombre y precio válidos (> 0)',
        kind: ToastKind.warn,
      );
      return;
    }
    store.updateCartItem(item.id, edited);
  }
}

/// ─── Cálculos de la lista (v29 · H-33 · v52: vive ARRIBA del total, dentro
/// de la MISMA tarjeta héroe — prototipo V1 «unidos», orden del dueño) ────
/// Sección propia FUERA del presupuesto: en qué MONEDA se suma la lista y
/// con qué TASA — cosa general de toda la pantalla. El selector de tasa es
/// el control GRANDE del Conversor (H-24): delineado a todo lo ancho con
/// sello + nombre en tinta plena («Dólar BCV · Oficial», el «Oficial» siempre en
/// oficiales) + «1 USD = X VES · hace 16 h» + chevron; al tocar abre la
/// hoja de fuentes del módulo Lista (RateModule.calculator — el override
/// por módulo §9.3; sin override cae a la global). Con cálculo en USD no
/// hay tasa que elegir: el dólar es la base de toda la app.
/// ─── Cálculo de la lista (v55 · orden del dueño: PLANO) ───────────────────
/// UNA fila plana: la fuente de la tasa y su cifra a la izquierda (se toca
/// para elegir fuente) y la moneda del cálculo a la derecha. v52 ponía dos
/// cajas más DENTRO de la tarjeta héroe (el selector de moneda y el selector
/// de tasa delineado con gradiente) — «cajas sobre cajas» que amontonaban el
/// tope de la Lista; v55 aplana: texto y aire, cero contenedores internos.
class _CalculosLista extends StatelessWidget {
  const _CalculosLista({
    required this.store,
    required this.calcCur,
    required this.onCalcCurrency,
  });

  final AppStore store;
  final Currency calcCur;
  final ValueChanged<Currency> onCalcCurrency;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // La fuente de la tasa: fila plana tocable (abre la hoja de fuentes).
        Expanded(
          child: _FuenteCalculo(store: store, currency: calcCur),
        ),
        const SizedBox(width: 12),
        // La moneda en que se suma TODO lo capturado (píldora compacta).
        CurrencySelect(value: calcCur, onChanged: onCalcCurrency),
      ],
    );
  }
}

/// La fuente activa del cálculo, PLANA (v55): rótulo + nombre con la tinta de
/// su categoría + cifra viva con su frescura. Sin borde, sin gradiente — el
/// chevron a la derecha del nombre dice que se toca.
class _FuenteCalculo extends ConsumerWidget {
  const _FuenteCalculo({required this.store, required this.currency});

  final AppStore store;
  final Currency currency;

  Future<void> _openSourcesSheet(BuildContext context, WidgetRef ref) async {
    final store = ref.read(appStoreProvider);
    final currentId = store.sourceFor(currency, module: RateModule.calculator);
    // v60 (opción global integrada): la salida «seguir usando la global»
    // vive DENTRO del menú del selector — no como botón suelto fuera.
    final bool hayOverride = store.data.settings.rateSourcesByModule
        .containsKey(moduleRateKey(RateModule.calculator.code, currency.code));
    await showRateSheet(
      context,
      ref: ref,
      currency: currency,
      ctx: store.contextOf(module: RateModule.calculator),
      currentId: currentId,
      title: 'Tasa del módulo Lista · ${currency.label}',
      onPick: (id) {
        // Elegir la fuente GLOBAL limpia el override del módulo (no deja
        // un override fantasma con el mismo valor).
        final global = store.sourceFor(currency);
        store.setModuleRateSource(
          RateModule.calculator,
          currency,
          id == global ? null : id,
        );
      },
      onClearOverride: hayOverride
          ? () =>
                store.setModuleRateSource(RateModule.calculator, currency, null)
          : null,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final hasSources = RateSource.sourcesFor(currency).isNotEmpty;
    final currentId = store.sourceFor(currency, module: RateModule.calculator);
    final current = RateSource.of(currentId);
    final ctx = store.contextOf(module: RateModule.calculator);
    final rate = ctx.unitsPerUSD(currency) ?? 0;
    final entry = store.board.sources[currentId];
    // v36 (F7 + Goldfish M1): la frescura es la de la ÚLTIMA CONSULTA del
    // tablero (fetchedAt), no la fecha de publicación de la API — BCV
    // publica 1×/día y el sello quedaba clavado en «hace 9 h» aunque se
    // refrescara a mano. La manual conserva su reloj.
    final when = current?.category == SourceCategory.manual
        ? (entry?.updatedAt ?? store.board.fetchedAt)
        : (store.board.fetchedAt ?? entry?.updatedAt);
    final frescura = current?.category == SourceCategory.manual
        ? 'tu tasa manual'
        : (when != null ? timeAgo(when) : 'sin fecha aún');
    final textInk = current?.category.textInk(context) ?? scheme.onSurface;

    return Semantics(
      // v56 (Goldfish): sin fuentes que elegir, el botón anunciado era una
      // fila muerta para TalkBack (el onTap queda null con USD).
      button: hasSources,
      label: 'Tasa de cálculo de la lista',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: hasSources ? () => _openSourcesSheet(context, ref) : null,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Rótulo: qué se configura aquí.
                Text(
                  'CÁLCULO DE LA LISTA',
                  style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 3),
                if (hasSources) ...[
                  // Nombre de la fuente (tinta de su tipo) + chevron: se toca.
                  Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            current?.label ?? currency.code,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: textInk,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        LucideIcons.chevronDown,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // v60 (orden del dueño · indicador de vista activa): la
                  // fila del cálculo muestra SOLO el nombre de la tasa y
                  // su fecha de actualización — sin valores de cálculo
                  // (antes «1 USD = X · hace Y»; la cifra viva del total
                  // ya la dice el héroe).
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      rate > 0
                          ? frescura
                          : 'Sin tasa disponible para ${currency.code}',
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ] else
                  // USD: la base del cálculo — no hay tasa que elegir.
                  Text(
                    'Directo — el dólar es la base de la app.',
                    maxLines: 2,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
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

/// ─── Ítem de la lista como BLOQUE (v69 · orden del dueño) ────────────────
/// «Crea bloques para los ítems de la lista… el atajo de eliminar un ítem…
/// que el nombre aparezca… todos los atajos»: cada ítem vive en su propia
/// tarjeta delineada — la MISMA piel del héroe, la captura y el tope
/// (superficie + hairline + radio 16) — con TODO a la vista:
/// · Marcar (checkbox) + el NOMBRE COMPLETO en su propia línea (antes:
///   UNA línea con puntos suspensivos en una fila apretada — el dueño ya no
///   adivina qué dice «Arroz blanco tipo…»).
/// · El detalle (precio c/u · tienda · peso · quién marcó) PINTADO bajo el
///   nombre — antes vivía solo en TalkBack y en la hoja de edición.
/// · Fila de atajos al pie: cantidad (stepper) · total del ítem · editar
///   (lápiz) · ELIMINAR (basura, tinta negativa) — atajo directo, sin
///   pasar por la hoja de edición.
class _CartRow extends ConsumerWidget {
  const _CartRow({
    required this.item,
    required this.ctx,
    required this.onChecked,
    required this.onQty,
    required this.onRemove,
    required this.onEdit,
  });

  final CartItem item;
  final RateContext ctx;
  final void Function(bool, String?) onChecked;
  final ValueChanged<int> onQty;
  final VoidCallback onRemove;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shad = context.ve;
    final scheme = shad.colorScheme;
    // v54 (GF-A1): en sala la atribución es el NOMBRE real — «marcó Yo»
    // a cualquier par no dice quién fue (la Sala Viva ya lo hacía bien).
    final room = ref.watch(roomControllerProvider);
    final c = CurrencyX.from(item.currency);
    // Detalle multitienda + peso capturado (v17.2), si existe.
    final extras = <String>[
      if ((item.store ?? '').trim().isNotEmpty) item.store!.trim(),
      if ((item.size ?? 0) > 0)
        '${fmtNum(item.size!, decimals: item.size! % 1 == 0 ? 0 : 2)} ${item.sizeUnit ?? ''}'
            .trim(),
    ];
    final sub = [
      '${fmtCurrency(item.price, c)} c/u',
      ...extras,
      if (item.checkedBy != null && item.checkedBy!.isNotEmpty)
        'marcó ${item.checkedBy}',
    ].join(' · ');

    return Container(
      width: double.infinity,
      // La misma piel del héroe, la captura y el tope: superficie +
      // hairline pleno + radio 16 (v69: los ítems son BLOQUES, no filas).
      decoration: BoxDecoration(
        color: item.checked ? scheme.muted.withValues(alpha: 0.45) : null,
        border: Border.all(color: shad.colorScheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Fila 1 · marcar + el NOMBRE (completo) + eliminar ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VeCheckbox(
                value: item.checked,
                onChanged: () => onChecked(
                  !item.checked,
                  room.connected ? room.myName : 'Yo',
                ),
                label: 'Marcar ${item.name}',
              ),
              const SizedBox(width: 12),
              // Cuerpo: tocar abre la hoja de edición. v69 (orden del dueño):
              // el nombre ya no se recorta a una línea — el bloque le da su
              // PROPIA línea y se lee entero (tope razonable de 3 líneas para
              // nombres absurdos de 200 caracteres).
              Expanded(
                child: Semantics(
                  label: '${item.name} · $sub',
                  // v46 (COD-B4): el renglón EDITA al tocar — es un botón para
                  // TalkBack, no texto plano (patrón B-10).
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onEdit,
                    child: Text(
                      item.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        // v20 (orden del dueño): tachado MEJORADO — línea
                        // más gruesa y bien trazada sobre texto atenuado;
                        // el nombre se lee igual (no desaparece).
                        decoration: item.checked
                            ? TextDecoration.lineThrough
                            : null,
                        decorationThickness: item.checked ? 1.8 : null,
                        decorationColor: scheme.mutedForeground.withValues(
                          alpha: 0.85,
                        ),
                        // v40 (VIS-14): atenuación a mutedForeground PLENO
                        // (4.83:1) — el tachado ya comunica el estado; el
                        // 0.75 daba 3.01:1, bajo AA para texto.
                        color: item.checked
                            ? scheme.mutedForeground
                            : scheme.foreground,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // v69 (orden del dueño · «el atajo de eliminar un ítem»): la
              // basura al alcance de la mano — tinta negativa, sin pasar
              // por la hoja de edición. En modo visualizador avisa (COD-13).
              VeIconBtn(
                icon: LucideIcons.trash,
                danger: true,
                onTap: onRemove,
                label: 'Eliminar ${item.name} de la lista',
              ),
            ],
          ),
          // ── Fila 2 · el detalle que antes vivía en TalkBack ──
          const SizedBox(height: 3),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              height: 1.35,
              color: scheme.mutedForeground,
            ),
          ),
          const SizedBox(height: 8),
          // ── Fila 3 · los atajos: cantidad · total · editar ──
          Row(
            children: [
              VeStepper(
                value: item.quantity,
                min: 1,
                max: 999,
                onChanged: onQty,
                semantic: 'Cantidad de ${item.name}',
              ),
              const Spacer(),
              SizedBox(
                width: 110,
                // v44 (Goldfish B-5): montos VES con millones desbordaban
                // la celda fija — escala hacia abajo como el héroe.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    fmtMoney(item.price * item.quantity, c),
                    maxLines: 1,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      // v20: el TOTAL no se tacha — el monto sigue legible
                      // (dato útil aunque el ítem ya esté comprado); solo se
                      // atenúa. Antes el doble tachado ensuciaba la fila.
                      // v40 (VIS-14): atenuación a mutedForeground pleno
                      // (4.83:1) — al 0.6 daba 2.31:1, bajo AA.
                      color: item.checked
                          ? scheme.mutedForeground
                          : scheme.foreground,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // v69 (orden del dueño · «todos los atajos»): editar también
              // es un botón VISIBLE del bloque — ya no solo tocar el nombre.
              VeIconBtn(
                icon: LucideIcons.penLine,
                onTap: onEdit,
                label: 'Editar ${item.name}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ─── Tope de gasto del mes (v39 · rebranding completo del «presupuesto») ───
/// La sección se rebautiza como lo que ES — un TOPE — y pasa de tarjeta de
/// solo lectura (eyebrow + barra + una línea que nadie entendía) a FUNCIÓN
/// VISIBLE: el input vive AQUÍ mismo, sin hoja intermedia.
/// · Pregunta directa («¿Cuánto puedes gastar este mes?»).
/// · Fila de acción: monto (MoneyField con miles en vivo) + moneda +
///   «Fijar tope» — siempre a la vista, siempre lista.
/// · Chips de montos rápidos que llenan el input.
/// · Con tope fijado: barra h6 (tinta · warn > 80 % · neg excedido) +
///   estado «Te quedan X de Y» / «Excedido X» + «Quitar» + el pulso del
///   carrito. NINGÚN texto se corta: FittedBox en cada línea larga.
class _PanelTopeGasto extends ConsumerStatefulWidget {
  const _PanelTopeGasto({
    required this.store,
    required this.ctx,
    required this.totalUsd,
  });

  final AppStore store;
  final RateContext ctx;
  final double totalUsd;

  @override
  ConsumerState<_PanelTopeGasto> createState() => _PanelTopeGastoState();
}

class _PanelTopeGastoState extends ConsumerState<_PanelTopeGasto> {
  final _ctrl = TextEditingController();
  late Currency _cur;

  /// v53: montos rápidos QUE HACEN SENTIDO en la divisa elegida — 30 de
  /// nada no ayuda a nadie en bolívares o pesos colombianos.
  List<int> get _presets => switch (_cur.code) {
    'VES' => const [500, 1000, 2000, 5000],
    'COP' => const [50000, 100000, 200000, 500000],
    'MXN' => const [300, 500, 1000, 2000],
    'BRL' => const [100, 250, 500, 1000],
    _ => const [30, 60, 100, 200],
  };

  @override
  void initState() {
    super.initState();
    _cur = CurrencyX.from(widget.store.data.budget.currency);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Fija el tope con el monto tecleado y la moneda elegida. La moneda se
  /// conserva aunque no haya monto (v19: setBudget jamás la resetea).
  void _save() {
    final v = parseLocaleNum(_ctrl.text);
    if (v == null || v <= 0) {
      showToast(context, 'Ingresa un monto mayor que 0', kind: ToastKind.warn);
      return;
    }
    widget.store.setBudget(v, _cur.code);
    _ctrl.clear();
    FocusScope.of(context).unfocus();
  }

  /// v20: quitar el tope (monto 0) conservando la moneda elegida.
  void _clear() => widget.store.setBudget(0, _cur.code);

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final VeInk ink = Theme.of(context).extension<VeInk>()!;
    final budget = widget.store.data.budget;
    // v59: umbral de aviso configurable (default 90 %).
    final alertPct = widget.store.settings.topeAlertPct;
    final u = widget.ctx.unitsPerUSD(_cur) ?? 0;
    final budgetUsd = u > 0 ? budget.amount / u : 0.0;
    final pct = budgetUsd > 0 ? (widget.totalUsd / budgetUsd * 100) : 0.0;
    final over = budgetUsd > 0 && widget.totalUsd > budgetUsd;
    final fill = over ? ink.neg : (pct > 80 ? ink.warn : scheme.foreground);
    final hasTope = budget.amount > 0;

    // «Marcados» (v53): solo los ítems tachados — antes «En lista: 2
    // ítems» chocaba con el «N ítems» del héroe (que cuenta TODO el
    // carrito) y no se sabía contra qué cifra corría el presupuesto.
    var cartUsd = 0.0;
    var cartCount = 0;
    for (final it in widget.store.cart.where((c) => c.checked)) {
      cartCount++;
      final iu = widget.ctx.unitsPerUSD(CurrencyX.from(it.currency)) ?? 0;
      if (iu > 0) cartUsd += it.price * it.quantity / iu;
    }
    final cartText = u > 0
        ? 'Marcados: $cartCount ${cartCount == 1 ? 'ítem' : 'ítems'}'
              ' · ${fmtMoney(cartUsd * u, _cur)}'
        : 'Marcados: $cartCount ${cartCount == 1 ? 'ítem' : 'ítems'}';

    final diffB = u > 0 ? (budgetUsd - widget.totalUsd) * u : 0.0;

    // v53: la MISMA piel del héroe y de la captura (superficie + hairline +
    // radio 16) — el VeCard del kit (radio 10) dejaba el tope con otra
    // esquina que sus dos hermanos de arriba en el mismo scroll.
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOPE DE GASTO DEL MES',
            style: VeText.labelCaps(11, color: scheme.mutedForeground),
          ),
          const SizedBox(height: 10),
          // Pregunta directa: qué hace la función, sin vocabulario de
          // contabilidad.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '¿Cuánto puedes gastar este mes?',
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Inter',
                // v54 (GF-B9): 17 — título de sección dentro del canon
                // de EXACTAMENTE 4 tamaños (11/13.5/17/30); el 15 era un
                // intermedio sin dueño.
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: scheme.foreground,
              ),
            ),
          ),
          // v59 (gate visual): sin línea de microcopy bajo la pregunta —
          // el input con su etiqueta y los chips ya explican la función.
          const SizedBox(height: 12),
          // Fila de acción: monto + moneda + fijar. El input es el
          // protagonista — la función está a la vista, no escondida.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: MoneyField(
                  key: const Key('lista-tope'),
                  controller: _ctrl,
                  onSubmitted: (_) => _save(),
                  decoration: InputDecoration(
                    // v53: etiqueta FLOTANTE — el campo quedaba mudo al
                    // teclear (el mismo requisito de v52 en la captura).
                    labelText: 'Monto del tope',
                    hintText: hasTope
                        ? fmtMoney(budget.amount, _cur)
                        : 'Cuánto puedes gastar',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CurrencySelect(
                value: _cur,
                onChanged: (c) => setState(() => _cur = c),
              ),
              const SizedBox(width: 8),
              VeBtn(
                variant: VeBtnVariant.primary,
                size: VeBtnSize.sm,
                icon: LucideIcons.check,
                onPressed: _save,
                semantic: 'Fijar tope de gasto',
                child: const Text('Fijar tope'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Montos rápidos (v53): el SÍMBOLO de la divisa (como todo el
          // sistema) y cifras que hacen sentido en cada moneda — «30 VES»
          // era ruido y 30 Bs no compra ni un chicle.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final x in _presets)
                VeChip(
                  onTap: () => setState(() => _ctrl.text = '$x'),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$x ${_cur.symbol}'),
                  ),
                ),
            ],
          ),
          if (hasTope) ...[
            const SizedBox(height: 12),
            Container(height: 1, color: scheme.border),
            const SizedBox(height: 12),
            // Barra h6 redondeada: pista muted; tinta / warn / neg.
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: Stack(
                  children: [
                    Container(color: scheme.muted),
                    FractionallySizedBox(
                      widthFactor: (pct / 100).clamp(0.0, 1.0),
                      child: Container(color: fill),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  // v71 (GF-B17): el estado frente al límite conmuta al
                  // capturar o al llegar ítems remotos en sala — mudo para
                  // TalkBack. liveRegion solo el texto (patrón GF-B3 v67:
                  // sin el ícono para no duplicar la lectura).
                  child: Semantics(
                    liveRegion: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        TextSpan(
                          text: over ? 'Excedido ' : 'Te quedan ',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: scheme.mutedForeground,
                          ),
                          children: [
                            TextSpan(
                              text: u > 0 ? fmtMoney(diffB.abs(), _cur) : '—',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: over ? ink.neg : scheme.foreground,
                              ),
                            ),
                            TextSpan(
                              text:
                                  ' de ${u > 0 ? fmtMoney(budget.amount, _cur) : '—'}',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                color: scheme.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // v59 (orden del dueño · presupuesto como guía): el
                // PORCENTAJE gastado junto a la cifra — la barra dice el
                // avance, el número lo clava.
                Text(
                  '${fmtNum(pct, decimals: 0)} %',
                  style: VeText.displayNum(
                    17,
                    color: over ? ink.neg : fill,
                    weight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  onPressed: _clear,
                  child: const Text('Quitar'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // El pulso del carrito, en su propia línea.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                cartText,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: ink.pos,
                ),
              ),
            ),
            // v59 (orden del dueño · presupuesto como guía): aviso al
            // ACERCARSE al límite — configurable (80/85/90/95 %, default
            // 90). Solo con tope fijado y SIN exceder: excedido ya grita
            // solo (barra neg + «Excedido X»).
            if (!over && pct >= alertPct) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(LucideIcons.triangleAlert, size: 13, color: ink.warn),
                  const SizedBox(width: 6),
                  Expanded(
                    // v71 (GF-B17): el aviso entra/sale al cruzar el umbral
                    // configurado — liveRegion solo el texto (gemelo del
                    // estado «Te quedan/Excedido» de arriba).
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        'Vas al ${fmtNum(pct, decimals: 0)} % de tu tope '
                        '— te acercas al límite.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: ink.warn,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            // Umbral del aviso, a la vista y a un toque (v59 · «de ser
            // posible, configurable»): 80/85/90/95 %.
            Row(
              children: [
                Text(
                  'Avisar al:',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.mutedForeground,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final v in const [80, 85, 90, 95])
                        VeChip(
                          active: v == alertPct,
                          onTap: () => widget.store.setTopeAlertPct(v),
                          child: Text('$v %'),
                        ),
                    ],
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

/// ─── Banner de SALA ACTIVA (v52 · prototipo del dueño) ──────────────────────
/// Encabeza la lista: punto que late + nombre + código · dispositivos +
/// «Volver» directo a la sala. Sin sala viva, la puerta neutra al hub con
/// la promesa P2P.
class _SalaBanner extends StatelessWidget {
  const _SalaBanner({required this.room, required this.onTap});

  final RoomController room;
  final VoidCallback onTap;

  /// «XXXX-XXXX» — el formato en que el código se dice.
  String get _fmt => room.code.length == 8
      ? '${room.code.substring(0, 4)}-${room.code.substring(4)}'
      : room.code;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ve = context.ve.colorScheme;
    final live = room.connected;
    final title = live
        ? (room.roomName.isNotEmpty
              ? room.roomName
              : (room.code.isNotEmpty ? 'Sala ${room.code}' : 'Sala en vivo'))
        : 'Sala en vivo';
    final people = room.visibleMembers.length;

    return Semantics(
      button: true,
      label: live ? 'Volver a la sala activa: $title' : 'Abrir la sala en vivo',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.surface,
              // v54 (GF-B2): la rama VIVA también con el hairline al 100 %
              // (el borde al 20 % del foreground ~1.35:1 contradecía la
              // piel v53 y el §8 — borde SIEMPRE pleno).
              border: Border.all(color: ve.border),
              // v53: radio 16 — el mismo del héroe, la captura y el tope
              // (el 18 solitario rompía la fila de tarjetas de la Lista).
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                if (live)
                  VePulseDot(color: VeColors.of(context).pos, size: 8)
                else
                  Icon(
                    LucideIcons.radioTower,
                    size: 16,
                    color: scheme.onSurface,
                  ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          live ? 'Sala activa · $title' : title,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        live
                            ? '$_fmt · $people '
                                  '${people == 1 ? 'dispositivo' : 'dispositivos'}'
                            : 'Lista compartida sin internet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          // v53: mono SOLO para el código — la promesa P2P
                          // es texto de la interfaz y va en Inter como el
                          // resto de los subtítulos.
                          fontFamily: live ? 'JetBrainsMono' : 'Inter',
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                VeBtn(
                  variant: VeBtnVariant.secondary,
                  size: VeBtnSize.sm,
                  onPressed: onTap,
                  child: Text(live ? 'Volver' : 'Abrir'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ─── Picker «Elegir de mis productos» (prototipo PickSheet) ─────────────────
class _ProductPicker extends ConsumerStatefulWidget {
  const _ProductPicker({required this.store});

  final AppStore store;

  @override
  ConsumerState<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends ConsumerState<_ProductPicker> {
  final _qCtrl = TextEditingController();

  @override
  void dispose() {
    _qCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = fold(_qCtrl.text.trim().toLowerCase());
    final list = widget.store.products
        .where((p) => q.isEmpty || fold(p.name.toLowerCase()).contains(q))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        VeInput(
          controller: _qCtrl,
          onChanged: (_) => setState(() {}),
          placeholder: 'Filtrar…',
          semantic: 'Buscar producto',
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const VeEmpty(
            icon: LucideIcons.searchX,
            title: 'Sin coincidencias',
            sub: 'Prueba otra palabra.',
          )
        else
          VeGroup(
            children: [
              for (final p in list)
                VeRow(
                  label: Text(p.name),
                  sub: Text(p.category.label),
                  right: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VeNum(
                        p.latestRecord == null
                            ? '—'
                            : fmtUSD(p.latestRecord!.price),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        LucideIcons.plus,
                        size: 14,
                        color: context.ve.colorScheme.mutedForeground,
                      ),
                    ],
                  ),
                  onTap: () async {
                    final last = p.latestRecord;
                    if (last == null) {
                      showToast(
                        context,
                        'Regístrale el precio primero',
                        kind: ToastKind.warn,
                      );
                      return;
                    }
                    final candidato = CartItem(
                      id: '',
                      productId: p.id,
                      name: p.name,
                      quantity: 1,
                      price: last.originalPrice,
                      currency: last.currency,
                      barcode: p.barcode,
                    );
                    // v59 (presupuesto como guía): el picker también
                    // respeta el tope — agregar igual o quedarse en la
                    // lista para revisar.
                    final decide = await _preguntarSobreTope(
                      context,
                      store: widget.store,
                      item: candidato,
                    );
                    if (decide != 'add') return;
                    widget.store.addToCart(candidato);
                    if (!context.mounted) return;
                    showToast(
                      context,
                      '${p.name} agregado',
                      kind: ToastKind.ok,
                    );
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
      ],
    );
  }
}
