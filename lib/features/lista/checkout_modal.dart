/// ─── Checkout modal (v17.2 · requisitos F, G, H · TASK-34 Ve) ────────────────
/// «Finalizar compra» ya NO guarda en línea: abre este SHEET del kit Ve
/// (showVeSheet: bottom móvil / modal centrado escritorio) que configura y
/// revisa TODO antes de guardar:
/// · Desglose AGRUPADO POR TIENDA del carrito (multitienda u tienda única).
/// · Toggle «Varias tiendas»: OFF = un solo campo de tienda para la compra
///   (autocompletado, editable y borrable); ON = cada ítem lleva su tienda.
///   Al guardar: OFF → Purchase.store = la tienda, ítems sin tienda;
///   ON → Purchase.store = null y cada PurchaseItem.store = su tienda.
/// · «Productos ya existe»: para cada ítem con barcode o nombre se consulta
///   findSimilarProduct; si hay match se avisa con «Vincular» (usa el
///   producto del libro y registra el precio tras guardar) o «Crear nuevo»
///   (addProduct con PriceRecord USD-normalizado, patrón de products_screen).
/// · Pagado (ajustado) con moneda, nota, FOTO DEL TICKET (picker JPEG 1024
///   .72 + re-aseguro con photo_compress) y botón final «Guardar compra».
/// Tras guardar: toast unificado con acción «Ver historial» → /historial, y
/// una pasada fire-and-forget de compresión de tickets viejos (requisito J).

library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import 'package:decimal/decimal.dart';

import '../../core/analytics.dart' as an;
import '../../core/theme.dart';
import '../../data/store.dart';
import '../../services/photo_compress.dart';
import '../../widgets/ui.dart';
import 'item_editor.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';

/// Abre el modal de checkout (sheet Ve). Devuelve true si la compra se guardó.
Future<void> showCheckoutSheet(BuildContext context) async {
  final key = GlobalKey<CheckoutModalState>();
  final saved = await showVeSheet<bool>(
    context: context,
    title: 'Finalizar compra',
    builder: (_) => CheckoutModal(key: key),
    footer: VeBtn(
      variant: VeBtnVariant.primary,
      size: VeBtnSize.lg,
      expands: true,
      icon: LucideIcons.wallet,
      onPressed: () => key.currentState?.confirmAndClose(),
      child: const Text('Guardar compra'),
    ),
  );
  if (saved == true && context.mounted) {
    showToast(
      context,
      'Compra guardada en el historial',
      kind: ToastKind.ok,
      actionLabel: 'Ver historial',
      onAction: () => context.push('/historial'),
    );
  }
}

/// Totales del carrito (USD + por moneda + unidades) — motor compartido
/// entre la pantalla Lista y este modal (antes vivía en lista_screen.dart).
/// v65 (GF-A6 · Goldfish): UNA SOLA VERDAD — delega en la cartTotals
/// exacta (Decimal, §3.2) de core/analytics.dart; la copia double local
/// podía divergir de la exacta (misma familia del GF-A3 v63: API sin
/// consumidores).
({double usd, Map<Currency, double> byCurrency, int units}) cartTotals(
  List<CartItem> cart,
  RateContext ctx,
) {
  final anTot = an.cartTotals(cart, (c) => ctx.unitsPerUSD(c) ?? 0);
  final by = <Currency, double>{};
  // v65 (FINAL): se ACUMULA (no se pisa) — un código no canónico que
  // caiga en la misma divisa no borra la entrada de otra.
  for (final entry in anTot.byCurrency.entries) {
    final cur = CurrencyX.from(entry.key);
    by[cur] = (by[cur] ?? 0) + entry.value;
  }
  return (usd: anTot.totalUSD, byCurrency: by, units: anTot.units);
}

/// Construye la Purchase del carrito. [multiStore] define dónde vive la
/// tienda (requisito F). Los ítems llevan size/sizeUnit capturados en la
/// lista para que el historial muestre el peso (requisito I).
Purchase buildPurchase({
  required List<CartItem> cart,
  required RateContext ctx,
  required ({double usd, Map<Currency, double> byCurrency, int units}) totals,
  String? storeName,
  bool multiStore = false,
  double? paidTotal,
  String? paidCurrency,
  String? ticketPhoto,
  String? notes,
}) {
  final rate = ctx.unitsPerUSD(Currency.ves) ?? 0;
  // v44 (Goldfish COD-2): el «MONTO PAGADO» se escribe en la moneda que el
  // usuario eligió, pero el agregado (Tu mes y Tickets; el módulo Análisis
  // que también leía USD se retiró en v55) lee USD.
  // Se guarda el monto normalizado a USD en paidTotalUSD — el crudo queda
  // como metadata de display con su moneda.
  double? paidUsd;
  if (paidTotal != null) {
    final pu = ctx.unitsPerUSD(
      CurrencyX.from(
        paidCurrency ?? (cart.isNotEmpty ? cart.first.currency : 'VES'),
      ),
    );
    if (pu != null && pu > 0) paidUsd = paidTotal / pu;
  }
  final items = cart.map((c) {
    final cur = CurrencyX.from(c.currency);
    final u = ctx.unitsPerUSD(cur) ?? 0;
    return PurchaseItem(
      name: c.name,
      quantity: c.quantity,
      priceUSD: u > 0 ? c.price / u : 0,
      originalPrice: c.price,
      currency: c.currency,
      productId: c.productId,
      store: multiStore ? c.store : null,
      size: c.size,
      sizeUnit: c.sizeUnit,
    );
  }).toList();
  return Purchase(
    id: '',
    date: DateTime.now(),
    store: multiStore ? null : storeName,
    items: items,
    totalUSD: totals.usd,
    totalBS: rate > 0 ? totals.usd * rate : 0,
    rate: rate,
    rateSourceId: ctx.sel(Currency.ves),
    paidTotal: paidTotal,
    paidTotalUSD: paidUsd,
    paidCurrency:
        paidCurrency ?? (cart.isNotEmpty ? cart.first.currency : 'VES'),
    ticketPhoto: ticketPhoto,
    notes: notes,
  );
}

// Fase 3: photoToDataUrl (data URL de la foto del ticket) vive AHORA en la
// capa de servicios (ticket_files, gemelo de decodeDataUrl) — llega aquí
// vía el re-export de photo_compress; la UI no exporta helpers de datos.

class CheckoutModal extends ConsumerStatefulWidget {
  const CheckoutModal({super.key});

  @override
  ConsumerState<CheckoutModal> createState() => CheckoutModalState();
}

class CheckoutModalState extends ConsumerState<CheckoutModal> {
  // Snapshot UNA vez (read, no watch): mutar el store al guardar no debe
  // reconstruir el modal con la lista ya vacía.
  late final AppStore _store;
  late final List<CartItem> _cart;
  late final RateContext _ctx;

  bool _multiStore = false;
  String? _singleStore;
  final _paidCtrl = TextEditingController();
  late Currency _paidCurrency;
  final _notesCtrl = TextEditingController();
  // Referencia de la foto: data URL (web) o ruta relativa 'tickets/x.jpg'
  // (nativo, v20.4 — la imagen vive en ARCHIVO, no dentro del JSON).
  String? _ticketRef;
  bool _picking = false;

  /// v67 (GF-A1): guard de reentrada del guardado — un doble toque en
  /// «Guardar compra» (o el retap durante el cierre de sala) ya no duplica
  /// el asiento ni los productos del libro. Mismo molde que _picking.
  bool _saving = false;

  /// H: decisiones «ya existe» — itemId → true = vincular al match;
  /// ausente/false = crear nuevo producto al guardar.
  final Map<String, bool> _link = {};

  /// H: match del libro por ítem (recalculado si cambia la tienda en juego).
  final Map<String, Product?> _matches = {};

  @override
  void initState() {
    super.initState();
    _store = ref.read(appStoreProvider);
    _cart = List<CartItem>.from(_store.cart);
    // E2 (Fase 4 · Informe 1 §5.4): el LIBRO de precios se siembra con la
    // configuración de FINANCE — la misma de «Vincular» (store) y de la
    // ficha del producto. Antes usaba calculator: con módulos distintos
    // configurados, el registro nacía con otra tasa/fuente según por dónde
    // se entrara (consistencia contable del libro).
    _ctx = _store.contextOf(module: RateModule.finance);
    // Default multitienda ON si algún ítem ya trae tienda asignada.
    _multiStore = _cart.any((c) => (c.store ?? '').trim().isNotEmpty);
    _paidCurrency = CurrencyX.from(
      _cart.isNotEmpty ? _cart.first.currency : _store.settings.calcCurrency,
    );
    for (final c in _cart) {
      _matches[c.id] = _store.findSimilarProduct(
        name: c.name,
        barcode: c.barcode,
        store: c.store,
      );
    }
  }

  @override
  void dispose() {
    _paidCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  ({double usd, Map<Currency, double> byCurrency, int units}) get _totals =>
      cartTotals(_cart, _ctx);

  Currency get _calcCur => CurrencyX.from(_store.settings.calcCurrency);

  /// v62 (GF-A1 · Goldfish final): «sin tasa de cálculo» se mira en la
  /// TASA (patrón v56 del héroe), no en el total 0 — con VES viva e ítems
  /// en COP caído el total en Bs es 0 por los ítems, pero la causa la
  /// dice el aviso de ítems, no esta pieza.
  bool get _calcViva =>
      _calcCur == Currency.usd || (_ctx.unitsPerUSD(_calcCur) ?? 0) > 0;

  double get _totalInCalc {
    final t = _totals;
    if (_calcCur == Currency.usd) return t.usd;
    final u = _ctx.unitsPerUSD(_calcCur) ?? 0;
    return u > 0 ? t.usd * u : 0.0;
  }

  void _recomputeMatch(CartItem it) {
    _matches[it.id] = _store.findSimilarProduct(
      name: it.name,
      barcode: it.barcode,
      store: it.store,
    );
  }

  void _setItemStore(CartItem it, String? value) {
    final patched = it.copyWith(
      store: value,
      clearStore: value == null || value.trim().isEmpty,
    );
    _store.updateCartItem(it.id, patched);
    final idx = _cart.indexWhere((c) => c.id == it.id);
    if (idx >= 0) _cart[idx] = patched;
    _recomputeMatch(patched);
    setState(() {});
  }

  /// H: vincular el ítem al producto ya registrado del libro.
  void _linkTo(CartItem it, Product p) {
    final patched = it.copyWith(productId: p.id);
    _store.updateCartItem(it.id, patched);
    final idx = _cart.indexWhere((c) => c.id == it.id);
    if (idx >= 0) _cart[idx] = patched;
    _link[it.id] = true;
    setState(() {});
  }

  /// Agrupa el carrito por tienda efectiva para el desglose del modal.
  Map<String, List<CartItem>> _groupedByStore() {
    final map = <String, List<CartItem>>{};
    for (final it in _cart) {
      final s = _multiStore
          ? ((it.store ?? '').trim().isEmpty ? 'Sin asignar' : it.store!.trim())
          : ((_singleStore ?? '').trim().isEmpty
                ? 'Sin tienda'
                : _singleStore!.trim());
      (map[s] ??= []).add(it);
    }
    return map;
  }

  Future<void> _pickTicket() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 72,
      );
      if (photo == null) return;
      var bytes = await photo.readAsBytes();
      if (bytes.length > 12 * 1024 * 1024) {
        if (mounted) {
          showToast(context, 'La foto pesa más de 12 MB', kind: ToastKind.warn);
        }
        return;
      }
      // Re-asegura JPEG ≤1024 px (photo_compress): si no reduce, se conserva
      // el original del picker (nunca se agranda ni se degrada a ciegas).
      final compressed = await compressJpeg(
        Uint8List.fromList(bytes),
        quality: 72,
        maxDim: 1024,
      );
      if (compressed != null) bytes = compressed;
      if (!mounted) return;
      // v20.4: en nativo la foto va a ARCHIVO (tickets/x.jpg) y el estado
      // guarda SOLO la ruta relativa — el JSON de AppData deja de cargar
      // ~200 KB base64 por compra. Web sin filesystem: data URL como siempre.
      final path = await saveTicketFile(Uint8List.fromList(bytes));
      if (!mounted) return;
      setState(() => _ticketRef = path ?? photoToDataUrl(bytes));
    } on PlatformException catch (_) {
      // v71 (GF-A6): la cámara negada o una actividad cancelada por el SO
      // lanzaban sin aviso — el usuario no oía ni veía nada (la frontera
      // global de errores se retiró en v55, decisión del dueño). El patrón
      // de las piezas vecinas (_instalarApk, product_sheet) sí avisa.
      if (mounted) {
        showToast(
          context,
          'No se pudo abrir la cámara o guardar la foto del ticket',
          kind: ToastKind.warn,
        );
      }
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'No se pudo abrir la cámara o guardar la foto del ticket',
          kind: ToastKind.warn,
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Guarda la compra: Purchase + productos (vincular/crear) + compresión
  /// de tickets viejos (fire-and-forget). Devuelve true para cerrar el modal.
  Future<bool> _save() async {
    if (_cart.isEmpty) return true;
    final single = (_singleStore ?? '').trim().isEmpty
        ? null
        : _singleStore!.trim();
    final notes = (_notesCtrl.text).trim().isEmpty
        ? null
        : _notesCtrl.text.trim();
    final paid = parseLocaleNum(_paidCtrl.text);
    final t = _totals;

    // 1) La compra (F: tienda única vs por ítem).
    final purchase = buildPurchase(
      cart: _cart,
      ctx: _ctx,
      totals: t,
      storeName: single,
      multiStore: _multiStore,
      paidTotal: paid,
      paidCurrency: _paidCurrency.code,
      ticketPhoto: _ticketRef,
      notes: notes,
    );
    _store.addPurchase(purchase);

    // 2) Productos del libro (H): vincular → registrar precio; resto → crear.
    // _cart y purchase.items van 1:1 en el mismo orden (buildPurchase mapea).
    // Fix: unitsPerUSD(usd) devolvía SIEMPRE 1 (identidad USD→USD) — el
    // registro de un producto nuevo nacía con rate:1 aunque su fuente fuera
    // la de VES. La tasa correcta es la de VES (patrón de buildPurchase).
    final vesRate = _ctx.unitsPerUSD(Currency.ves) ?? 0;
    final created = <String, String>{}; // 'nombre|tienda' → productId
    for (var i = 0; i < _cart.length; i++) {
      final it = _cart[i];
      final purchaseItem = purchase.items[i];
      final itemStore = _multiStore
          ? ((it.store ?? '').trim().isEmpty ? null : it.store!.trim())
          : single;
      // v65 (GF-A1 · Goldfish): ítem sin tasa viva (o gratis) — el ASIENTO
      // lo conserva con su precio y moneda originales, pero el LIBRO no
      // siembra un «0,00 USD» decorativo (§1.2): sparkline hundida,
      // cifra vigente falsa y metSince estampado de mentira. El producto
      // entra al libro cuando tenga precio real.
      if (purchaseItem.priceUSD <= 0) continue;
      final pid = it.productId;
      if (pid != null && pid.isNotEmpty) {
        // Vinculado (de origen o por «Vincular»): el precio entra al libro.
        // Alerta de subida de precio (v17.5): base = último registro previo.
        final prev = _store.products
            .where((x) => x.id == pid)
            .firstOrNull
            ?.latestRecord;
        _store.recordPurchaseItemOnProduct(pid, purchaseItem, store: itemStore);
        try {
          ref
              .read(alertsProvider)
              .checkProductRise(
                notifs: ref.read(notificationsProvider),
                persist: (kind, title, body) => _store.pushNotification(
                  kind: kind,
                  title: title,
                  body: body,
                ),
                productId: pid,
                productName: purchaseItem.name,
                oldPrice: prev?.price ?? 0,
                newPrice: purchaseItem.priceUSD,
                storeName: itemStore,
              );
        } catch (_) {
          // Sin Provider (previews/tests): la alerta es no-op, la compra sigue.
        }
        continue;
      }
      // Producto nuevo: reutiliza el creado en esta misma compra si ya pasó.
      final key = '${it.name.toLowerCase().trim()}|${itemStore ?? ''}';
      final reusedPid = created[key];
      if (reusedPid != null) {
        // v62 (GF-A4): el carrito solo fusiona renglones con precio IGUAL —
        // dos líneas homónimas con precio distinto conviven y la segunda
        // observación se descartaba sin aviso (el libro perdía el dato).
        // Entra como otro récord del producto ya creado, misma regla de
        // tasa del alta inicial.
        _store.addRecord(
          reusedPid,
          PriceRecord(
            id: '',
            price: purchaseItem.priceUSD,
            originalPrice: purchaseItem.originalPrice,
            currency: 'USD',
            quantity: purchaseItem.quantity,
            store: itemStore,
            rate: vesRate,
            sourceId: _ctx.sel(Currency.ves),
            date: DateTime.now(),
          ),
        );
        continue;
      }
      // Presentación/tamaño normalizados a unidad base del catálogo.
      Presentation pres = Presentation.unit;
      double sizeBase = 1;
      String? unitBase;
      final su = it.sizeUnit;
      final s = it.size ?? 0;
      if (s > 0 && (su == 'g' || su == 'kg')) {
        pres = Presentation.weight;
        sizeBase = su == 'kg' ? s * 1000 : s;
        unitBase = 'g';
      } else if (s > 0 && (su == 'ml' || su == 'l')) {
        pres = Presentation.volume;
        sizeBase = su == 'l' ? s * 1000 : s;
        unitBase = 'ml';
      }
      final createdProduct = _store.addProduct(
        Product(
          id: '',
          name: it.name,
          barcode: it.barcode,
          category: ProductCategory.otros,
          presentation: pres,
          size: sizeBase,
          sizeUnit: unitBase,
          createdAt: DateTime.now(),
          records: const [],
        ),
        // Patrón USD-normalizado de products_screen: price USD + rate/sel.
        PriceRecord(
          id: '',
          price: purchaseItem.priceUSD,
          originalPrice: purchaseItem.originalPrice,
          currency: 'USD',
          quantity: purchaseItem.quantity,
          store: itemStore,
          rate: vesRate,
          sourceId: _ctx.sel(Currency.ves),
          date: DateTime.now(),
        ),
      );
      created[key] = createdProduct.id;
    }

    // 3) El carrito VIVE para la compra cerrada: tras asiento + libro, se
    // vacía (regresión TASK-34 — el checkout en hoja perdió la limpieza que
    // el checkout en pantalla sí hacía; una segunda compra duplicaba el
    // asiento y «Tu mes»/Análisis contaban doble). El listener de sala
    // difunde los item_remove a los invitados antes del closeAfterPurchase.
    _store.clearCart();

    // 4) Compresión de tickets viejos (J) — fire-and-forget, sin bloquear.
    unawaited(compressOldTicketPhotos(_store));
    return true;
  }

  /// Acción del pie del sheet: guarda y cierra (v18.0 · auto-cierre de sala:
  /// si el anfitrión guardó la compra en sala, la sala se cierra para todos
  /// y cada quien vuelve a su lista. Tolerante: la compra YA quedó guardada
  /// pase lo que pase).
  Future<void> confirmAndClose() async {
    // v67 (GF-A1): el guard ANTES del await evita que el segundo toque
    // (el botón sigue en pantalla durante el await) vuelva a ejecutar
    // _save() con el snapshot _cart aún lleno y duplique la compra.
    if (_saving) return;
    _saving = true;
    try {
      final ok = await _save();
      if (!mounted || !ok) return;
      try {
        await ref.read(roomControllerProvider).closeAfterPurchase();
      } catch (_) {}
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = _totals;
    final groups = _groupedByStore();
    final matchesList = _cart.where((c) => (_matches[c.id] != null)).toList();
    // v54 (GF-A3): honestidad §1.2 — una línea cuya divisa no tiene tasa
    // NO se convierte a 0,00 USD decorativo: se marca «sin tasa» y el
    // aviso de abajo advierte antes de guardar.
    final sinTasaItems = _cart.where((it) => !_hasRate(it)).length;
    final sinTasaMonedas = {
      for (final it in _cart)
        if (!_hasRate(it)) it.currency,
    }.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          // v40 (ESC-1): plurales reales — «1 ítem · 1 unidad · 1 moneda».
          '${_cart.length} ${_cart.length == 1 ? 'ítem' : 'ítems'} · '
          '${t.units} ${t.units == 1 ? 'unidad' : 'unidades'} · '
          '${t.byCurrency.length} '
          '${t.byCurrency.length == 1 ? 'moneda' : 'monedas'}',
          style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        ReadWindow(
          semanticLabel: 'Total a guardar',
          // v21.5: el rótulo «Total USD» se sienta en la LÍNEA BASE de la
          // cifra — antes flotaba centrado junto al número de 34px y leía
          // como un dato suelto. La cifra manda; el complemento acompaña.
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    // v62 (GF-A1): sin tasa viva el total en esa moneda NO
                    // se calcula — «VES 0,00» decorativo fuera (patrón v56
                    // del héroe de la Lista).
                    _calcViva
                        ? '${_calcCur.code} ${fmtMoney(_totalInCalc, _calcCur)}'
                        : '${_calcCur.code} sin tasa',
                    style: VeText.displayNum(30, color: scheme.onSurface),
                  ),
                ),
              ),
              Text(
                'Total USD: ${fmtUSD(t.usd)}',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        // Desglose por tienda (requisito F/G: resumen final agrupado).
        for (final entry in groups.entries) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.storefront_outlined, size: 13, color: scheme.primary),
              const SizedBox(width: 6),
              // Expanded + ellipsis: nombre de tienda libre del
              // usuario; con ~45 caracteres desbordaba (fix).
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    entry.key,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // v21.5: ritmo vertical del recibo — LedgerRow no trae padding
          // propio y aquí las filas iban DESNUDAS: se pegaban entre sí y al
          // filete (escapó a la pasada GUI porque solo se ve con ítems en el
          // carrito). vertical:3 = ritmo de recibo de home_screen.
          for (final it in entry.value)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: LedgerRow(
                label: '${it.quantity} × ${it.name}',
                // v54 (GF-A3): «sin tasa» en vez de un 0,00 USD que miente.
                value: _hasRate(it) ? fmtUSD(_itemUsd(it)) : 'sin tasa',
              ),
            ),
          const RuleDouble(),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Subtotal: ${fmtUSD(_groupUsd(entry.value))}',
              style: VeText.displayNum(13.5, color: scheme.onSurface),
            ),
          ),
          // Multitienda ON: campo de tienda por ítem. v21.5: el PRIMER
          // campo del grupo abre con 10px — el subtotal cierra el recibo y
          // la zona de edición respira; entre campos se conserva el ritmo 6.
          // identical() y no índice: el closure de onChanged captura el
          // elemento de ESTA vuelta, no la variable del contador.
          if (_multiStore)
            for (final it in entry.value)
              Padding(
                padding: EdgeInsets.only(
                  top: identical(entry.value.first, it) ? 10 : 6,
                ),
                child: StoreAutocompleteField(
                  stores: _store.stores,
                  initialValue: it.store,
                  // v53: etiqueta flotante (antes hint que desaparecía).
                  label: 'Tienda de ${it.name}',
                  onChanged: (v) => _setItemStore(it, v),
                ),
              ),
        ],
        // v54 (GF-A3): aviso honesto — las líneas sin tasa no suman al
        // total en USD ni a la divisa de cálculo; la compra se guarda con
        // lo que SÍ tiene tasa (el historial conserva precio y moneda
        // originales de cada ítem).
        if (sinTasaItems > 0) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                LucideIcons.triangleAlert,
                size: 13,
                color: VeColors.of(context).warn,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  // v62 (G5): el aviso de líneas sin tasa cambia con el
                  // carrito — TalkBack lo anuncia (patrón liveRegion v54).
                  liveRegion: true,
                  child: Text(
                    'Sin tasa viva para ${sinTasaMonedas.join(' · ')}: '
                    '$sinTasaItems ${sinTasaItems == 1 ? 'ítem no suma' : 'ítems no suman'} '
                    'al total en USD. Se guardan con su precio y moneda '
                    'originales; no entran al libro de precios.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        // Toggle multitienda (requisito F).
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Varias tiendas',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _multiStore
                        ? 'Cada ítem se asigna a su tienda.'
                        : 'Una sola tienda para toda la compra.',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            VeToggle(
              value: _multiStore,
              onChanged: (v) => setState(() => _multiStore = v),
              label: 'Varias tiendas',
            ),
          ],
        ),
        if (!_multiStore) ...[
          const SizedBox(height: 10),
          StoreAutocompleteField(
            stores: _store.stores,
            initialValue: _singleStore,
            // v53: etiqueta flotante (antes hint que desaparecía).
            label: 'Tienda de la compra (opcional)',
            onChanged: (v) => setState(() {
              _singleStore = v;
              // El match «ya existe» depende de la tienda en juego.
              for (final c in _cart) {
                _recomputeMatch(c);
              }
            }),
          ),
        ],
        // H: avisos «ya existe» con Vincular / Crear nuevo.
        if (matchesList.isNotEmpty) ...[
          VeEyebrow(child: const Text('YA EN TU LIBRO')),
          for (final it in matchesList)
            _MatchRow(
              item: it,
              match: _matches[it.id]!,
              linked: _link[it.id] == true,
              onLink: () => _linkTo(it, _matches[it.id]!),
              onCreate: () => setState(() => _link[it.id] = false),
            ),
        ],
        // Monto pagado (opcional) + moneda (se mantiene del checkout previo).
        // v40 (ESC-22): el rótulo dice lo que el campo pide.
        VeEyebrow(child: const Text('MONTO PAGADO (OPCIONAL)')),
        Row(
          children: [
            Expanded(
              child: VeInput(
                controller: _paidCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                // v62 (GF-A1): el hint honesto — con la divisa de cálculo
                // muerta solo habla el USD (no «VES 0,00» decorativo).
                placeholder:
                    'Total: ${fmtUSD(t.usd)}'
                    '${_calcViva ? ' · ${_calcCur.code} ${fmtMoney(_totalInCalc, _calcCur)}' : ''}',
                semantic: 'Monto pagado',
              ),
            ),
            const SizedBox(width: 8),
            CurrencySelect(
              value: _paidCurrency,
              onChanged: (c) => setState(() => _paidCurrency = c),
            ),
          ],
        ),
        const SizedBox(height: 10),
        VeInput(
          controller: _notesCtrl,
          placeholder: 'Nota o descripción (opcional)',
          semantic: 'Nota de la compra',
        ),
        const SizedBox(height: 10),
        // Foto del ticket (JPEG 1024 .72 + compress). Wrap: con foto
        // adjunta a textScale alto la fila superaba el ancho (fix).
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            VeBtn(
              variant: VeBtnVariant.secondary,
              size: VeBtnSize.sm,
              enabled: !_picking,
              onPressed: _pickTicket,
              icon: _picking ? null : LucideIcons.camera,
              // v65 (G-B3 · Goldfish): durante la carga el hijo es un
              // spinner desnudo — el botón quedaba ANÓNIMO en el árbol
              // semántico y «estoy buscando» nunca se oía.
              semantic: _picking ? 'Buscando la foto…' : null,
              child: _picking
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_ticketRef == null ? 'Foto del ticket' : 'Foto lista'),
            ),
            if (_ticketRef != null) ...[
              Icon(Icons.photo, size: 14, color: scheme.primary),
              // v63 (G-B8): el éxito de la foto se ANUNCIA en vivo — el
              // texto aparece solo y TalkBack no lo oía (patrón v54/v62).
              Semantics(
                liveRegion: true,
                child: Text(
                  'Ticket adjunto (~200 KB)',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              VeBtn(
                variant: VeBtnVariant.ghost,
                size: VeBtnSize.sm,
                onPressed: () => setState(() => _ticketRef = null),
                child: const Text('Quitar'),
              ),
            ],
          ],
        ),
        // v19 · AL PAGAR: vuelto multi-divisa y reparto con propina
        // (antes vivían como secciones sueltas de la pantalla Lista).
        _Vuelto(
          ctx: _ctx,
          totals: t,
          calcCur: _calcCur,
          totalInCalc: _totalInCalc,
          // v62 (Goldfish final): la causa honesta es la TASA, no el total.
          calcViva: _calcViva,
        ),
        VeEyebrow(child: const Text('DIVIDIR LA CUENTA')),
        VeCard(
          padding: const EdgeInsets.all(12),
          child: DividirCuentaPanel(
            totalUsd: t.usd,
            totalInCalc: _totalInCalc,
            calcCur: _calcCur,
            calcViva: _calcViva,
          ),
        ),
      ],
    );
  }

  /// v54 (GF-A3): ¿la divisa del ítem tiene tasa viva para convertir a USD?
  bool _hasRate(CartItem it) {
    final u = _ctx.unitsPerUSD(CurrencyX.from(it.currency)) ?? 0;
    return u > 0;
  }

  double _itemUsd(CartItem it) {
    final c = CurrencyX.from(it.currency);
    final u = _ctx.unitsPerUSD(c) ?? 0;
    return u > 0 ? it.price * it.quantity / u : 0;
  }

  double _groupUsd(List<CartItem> items) =>
      items.fold(0.0, (acc, it) => acc + _itemUsd(it));
}

// ═══════════════════ AL PAGAR: vuelto + dividir (v19, desde la Lista) ══════
// La pantalla Lista queda para ARMAR la compra; el vuelto y el reparto son
// cosas de AL PAGAR: viven aquí, en el sheet de Finalizar compra (y el
// reparto también abre en su propio sheet desde la barra inferior de Lista).

/// ─── Vuelto MULTI-DIVISA (requisito K) ──────────────────────────────────────
/// Varias filas «moneda + monto»: lo entregado se suma convertido a la
/// moneda del cálculo (vía ctx.plan: arista directa, puente EUR o vía USD).
/// El vuelto sale en la moneda del cálculo y, si se pide, desglosado por
/// divisa. Sin tasa para una divisa → mensaje honesto (no inventa números).
class _Vuelto extends ConsumerStatefulWidget {
  const _Vuelto({
    required this.ctx,
    required this.totals,
    required this.calcCur,
    required this.totalInCalc,
    required this.calcViva,
  });

  final RateContext ctx;
  final ({double usd, Map<Currency, double> byCurrency, int units}) totals;
  final Currency calcCur;
  final double totalInCalc;

  /// v62 (Goldfish final): ¿la divisa de cálculo tiene tasa viva? La causa
  /// del aviso es la TASA (patrón v56), no el total en 0 por ítems muertos.
  final bool calcViva;

  @override
  ConsumerState<_Vuelto> createState() => _VueltoState();
}

class _VueltoState extends ConsumerState<_Vuelto> {
  final List<TextEditingController> _ctrls = [TextEditingController()];
  final List<Currency> _currencies = [Currency.ves];
  bool _breakdown = false;

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    setState(() {
      _ctrls.add(TextEditingController());
      _currencies.add(Currency.usd);
    });
  }

  void _removeRow(int i) {
    setState(() {
      _ctrls.removeAt(i).dispose();
      _currencies.removeAt(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sem = VeColors.of(context);
    final calcCur = widget.calcCur;

    final missing = <Currency>{};
    final rows =
        <({Currency cur, double amount, double converted, bool missing})>[];
    for (var i = 0; i < _ctrls.length; i++) {
      final amount = parseLocaleNum(_ctrls[i].text) ?? 0;
      if (amount <= 0) continue;
      final cur = _currencies[i];
      final p = widget.ctx.plan(cur, calcCur);
      if (p == null) {
        missing.add(cur);
        rows.add((cur: cur, amount: amount, converted: 0, missing: true));
        continue;
      }
      // C3: la conversión por fila también en Decimal (misma exactitud de
      // cartTotals v65): amount × rate sin residuo binario.
      final convertedD =
          Decimal.parse(amount.toString()) * Decimal.parse(p.rate.toString());
      rows.add((
        cur: cur,
        amount: amount,
        converted: convertedD.toDouble(),
        missing: false,
      ));
    }
    // E3: solo las filas CONVERTIBLES encienden la calculadora — una fila
    // sin tasa viva no fabrica «Vuelto: −total» (su aviso «Sin tasa»
    // sigue a la vista abajo); el comportamiento con filas convertibles
    // queda intacto.
    final bool hasInput = rows.any((r) => !r.missing);
    // C3 (Fase 4): el vuelto se calcula con Decimal — la resta double
    // inline dejaba residuos binarios (0,1 + 0,7 USD contra 2,64 Bs con
    // tasa 3,3 pintaba «Faltan: 0,0000» sobre un −4,44e-16). La división
    // de cada fila por la tasa del plan ya es exacta en Decimal; aquí se
    // suman los entregados convertidos y se restan del total.
    final Decimal deliveredD = rows
      .where((r) => !r.missing)
      .fold(Decimal.zero, (acc, r) => acc + Decimal.parse(r.converted.toString()));
    final Decimal totalD = Decimal.parse(widget.totalInCalc.toString());
    final Decimal diffD = deliveredD - totalD;
    final double change = diffD.toDouble();
    // El entregado mostrado bajo el resultado: el mismo Decimal exacto.
    final double delivered = deliveredD.toDouble();
    // v62 (GF-A1): la divisa de cálculo sin tasa viva deja el total en 0 —
    // mostrar «Vuelto: 0,00» verde o «todo lo entregado» miente (§1.2).
    // Aviso honesto en vez de la calculadora (mismo espíritu v54 del
    // checkout y v56 del héroe de la Lista).
    final bool sinTasaCalc = !widget.calcViva;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VeEyebrow(child: const Text('CALCULADORA DE VUELTO')),
        if (sinTasaCalc)
          Semantics(
            liveRegion: true,
            child: Text(
              'Sin tasa viva para ${widget.calcCur.code}: el vuelto no se '
              'calcula — cambia la divisa de cálculo en Ajustes.',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: sem.warn,
              ),
            ),
          )
        else
          VeCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total a cubrir: ${fmtCurrency(widget.totalInCalc, calcCur)}'
                  '${calcCur != Currency.usd ? ' (${fmtUSD(widget.totals.usd)})' : ''}',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                // Filas «moneda + monto» (varios pagos en distintas divisas).
                for (var i = 0; i < _ctrls.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: VeInput(
                            controller: _ctrls[i],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            placeholder: i == 0
                                ? '¿Con cuánto pagas?'
                                : 'Otro pago',
                            semantic: 'Monto entregado',
                          ),
                        ),
                        const SizedBox(width: 8),
                        CurrencySelect(
                          value: _currencies[i],
                          onChanged: (c) => setState(() => _currencies[i] = c),
                        ),
                        if (_ctrls.length > 1) ...[
                          const SizedBox(width: 4),
                          VeIconBtn(
                            icon: LucideIcons.x,
                            onTap: () => _removeRow(i),
                            label: 'Quitar pago',
                          ),
                        ],
                      ],
                    ),
                  ),
                VeBtn(
                  variant: VeBtnVariant.ghost,
                  size: VeBtnSize.sm,
                  icon: LucideIcons.plus,
                  onPressed: _addRow,
                  child: const Text('Pagar en otra divisa'),
                ),
                // E3: el aviso de fila no convertible vive FUERA de hasInput
                // (sigue visible aunque NINGUNA fila sea convertible); la
                // calculadora solo con filas convertibles.
                if (missing.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    // v67 (GF-B9): el aviso de pago no convertible entra con
                    // la escritura — liveRegion (patrón G5/v62; el aviso mayor
                    // de la calculadora y el resultado ya lo llevan).
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        'Sin tasa viva para ${missing.map((m) => m.code).join(', ')}: '
                        'no puedo convertir ese pago — revisa su fuente en Ajustes.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: sem.warn,
                        ),
                      ),
                    ),
                  ),
                ],
                // Resultado: vuelto o falta, en la moneda del cálculo — SOLO
                // con filas convertibles (E3): sin tasas no hay calculadora
                // y no se fabrica «Vuelto: −total» en rojo.
                if (hasInput) ...[
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      // v62 (G5): el vuelto cambia con cada tecla — TalkBack
                      // lo anuncia sin robar el foco del campo.
                      liveRegion: true,
                      child: Text(
                        change >= 0
                            ? 'Vuelto: ${fmtCurrency(change, calcCur)}'
                            : 'Faltan: ${fmtCurrency(-change, calcCur)}',
                        style: VeText.displayNum(
                          30,
                          color: change >= 0 ? sem.pos : sem.neg,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    'Entregado: ${fmtCurrency(delivered, calcCur)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  VeBtn(
                    variant: VeBtnVariant.ghost,
                    size: VeBtnSize.sm,
                    onPressed: () => setState(() => _breakdown = !_breakdown),
                    child: Text(
                      _breakdown ? 'Ocultar desglose' : 'Desglosar por divisa',
                    ),
                  ),
                  if (_breakdown)
                    for (final r in rows)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: LedgerRow(
                          leading: Flag(r.cur, size: 14),
                          label: '${fmtMoney(r.amount, r.cur)} ${r.cur.code}',
                          value: r.missing
                              ? 'Sin tasa'
                              : '${fmtMoney(r.converted, calcCur)} ${calcCur.code}',
                          valueColor: r.missing ? sem.warn : null,
                        ),
                      ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// ─── Dividir la cuenta (requisito L · panel reutilizable) ───────────────────
/// Personas (+/−) · propina % (chips 0/5/10/15/20) · opción «propina ya
/// incluida en el total» (simple: sobre el total con impuesto ya dentro) ·
/// resultado por persona en la moneda del cálculo · copiar texto.
///
/// Vive dentro del checkout (desde v39 su entrada suelta desde la barra
/// inferior de la Lista se retiró junto a la barra — solo «Cerrar compra»).
class DividirCuentaPanel extends ConsumerStatefulWidget {
  const DividirCuentaPanel({
    super.key,
    required this.totalUsd,
    required this.totalInCalc,
    required this.calcCur,
    required this.calcViva,
  });

  final double totalUsd;
  final double totalInCalc;
  final Currency calcCur;

  /// v62 (Goldfish final): ¿la divisa de cálculo tiene tasa viva? Mismo
  /// criterio honesto del vuelto — la TASA manda, no el total en 0.
  final bool calcViva;

  @override
  ConsumerState<DividirCuentaPanel> createState() => _DividirCuentaPanelState();
}

class _DividirCuentaPanelState extends ConsumerState<DividirCuentaPanel> {
  int _people = 2;
  int _tipPct = 0;
  bool _tipIncluded = false;

  static const _tipOptions = [0, 5, 10, 15, 20];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sem = VeColors.of(context);
    final people = _people.clamp(1, 50);
    // v62 (GF-A1): divisa de cálculo sin tasa viva → el reparto RESPIRA en
    // USD (patrón v54 de cachea_sheet): «Cada quien: 0,00 Bs» mentía.
    final bool calcViva = widget.calcViva;
    // C3 (Fase 4): el REPARTO también con Decimal — el «cada quien» de un
    // total con centavos partía un residuo binario por persona (misma
    // exactitud del vuelto y de cartTotals v65).
    final factorD = _tipIncluded
        ? Decimal.one
        : Decimal.one +
              (Decimal.fromInt(_tipPct) / Decimal.fromInt(100)).toDecimal();
    final Decimal basisD = Decimal.parse(
      (calcViva ? widget.totalInCalc : widget.totalUsd).toString(),
    );
    final peopleD = Decimal.fromInt(people);
    final perPersonD = (basisD * factorD / peopleD).toDecimal();
    final perPersonUsdD = (Decimal.parse(widget.totalUsd.toString()) *
            factorD /
            peopleD)
        .toDecimal();
    final tipAmountD =
        (basisD * Decimal.fromInt(_tipPct) / Decimal.fromInt(100))
            .toDecimal();
    final perPerson = perPersonD.toDouble();
    final perPersonUsd = perPersonUsdD.toDouble();
    final tipAmount = tipAmountD.toDouble();

    final copyText =
        'Reparto ValoraVE · ${fmtDate(DateTime.now())}\n'
        'Total: ${calcViva ? fmtCurrency(widget.totalInCalc, widget.calcCur) : fmtUSD(widget.totalUsd)}'
        ' (${fmtUSD(widget.totalUsd)})\n'
        'Propina: $_tipPct % — ${_tipIncluded ? 'ya incluida en el total' : 'se añade al total'}\n'
        '$people ${people == 1 ? 'persona' : 'personas'} → '
        '${calcViva ? fmtCurrency(perPerson, widget.calcCur) : fmtUSD(perPerson)} c/u';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TOTAL',
                    style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      calcViva
                          ? fmtCurrency(widget.totalInCalc, widget.calcCur)
                          : fmtUSD(widget.totalUsd),
                      style: VeText.displayNum(30, color: scheme.onSurface),
                    ),
                  ),
                  if (widget.calcCur != Currency.usd && !calcViva)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'Sin tasa viva para ${widget.calcCur.code} — reparto en USD.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: sem.warn,
                        ),
                      ),
                    )
                  else if (widget.calcCur != Currency.usd)
                    Text(
                      '≈ ${fmtUSD(widget.totalUsd)}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'PERSONAS',
                  style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                VeStepper(
                  value: people,
                  min: 1,
                  max: 50,
                  onChanged: (v) => setState(() => _people = v),
                  semantic: 'Personas',
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Propina %.
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _tipOptions)
                    VeChip(
                      active: _tipPct == t,
                      onTap: () => setState(() => _tipPct = t),
                      child: Text('$t %'),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            VeBtn(
              variant: VeBtnVariant.ghost,
              size: VeBtnSize.sm,
              icon: LucideIcons.copy,
              onPressed: () =>
                  copiarAlPortapapeles(context, copyText, 'Reparto copiado'),
              child: const Text('Copiar'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Opción simple: propina sobre el total con impuesto (ya dentro).
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Propina ya incluida en el total',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Apágalo si la propina se añade encima del total',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            VeToggle(
              value: _tipIncluded,
              onChanged: (v) => setState(() => _tipIncluded = v),
              label: 'Propina incluida',
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Resultado por persona en la moneda del cálculo.
        ReadWindow(
          semanticLabel: 'Cuota por persona',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Cada quien: ${calcViva ? fmtCurrency(perPerson, widget.calcCur) : fmtUSD(perPerson)}',
                  style: VeText.displayNum(17, color: scheme.onSurface),
                ),
              ),
              if (calcViva && widget.calcCur != Currency.usd)
                Text(
                  '≈ ${fmtUSD(perPersonUsd)} c/u',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (_tipPct > 0)
                Text(
                  _tipIncluded
                      ? 'Propina $_tipPct % (${calcViva ? fmtCurrency(tipAmount, widget.calcCur) : fmtUSD(tipAmount)}) dentro del total'
                      : 'Propina $_tipPct % añadida: ${calcViva ? fmtCurrency(tipAmount, widget.calcCur) : fmtUSD(tipAmount)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: _tipIncluded ? scheme.onSurfaceVariant : sem.pos,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// ─── Cerrar compra (requisito G) ────────────────────────────────────────────
/// Aviso ««Arroz» ya existe en `tienda`» con Vincular / Crear nuevo (H).
class _MatchRow extends ConsumerWidget {
  const _MatchRow({
    required this.item,
    required this.match,
    required this.linked,
    required this.onLink,
    required this.onCreate,
  });

  final CartItem item;
  final Product match;
  final bool linked;
  final VoidCallback onLink;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final VeInk sem = VeColors.of(context);
    final where = match.latestRecord?.store ?? 'tu catálogo';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // v25 «HOJA»: aviso PLANO — sin fill ni borde; el warn vive en el
      // color del texto (badge solo-texto).
      child: Container(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '«${item.name}» ya existe en $where',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: sem.warn,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                VeChip(
                  active: linked,
                  onTap: linked ? null : onLink,
                  child: const Text('Vincular'),
                ),
                const SizedBox(width: 8),
                VeChip(
                  active: !linked,
                  onTap: !linked ? null : onCreate,
                  child: const Text('Crear nuevo'),
                ),
                const Spacer(),
                if (linked)
                  Icon(
                    LucideIcons.circleCheck,
                    size: 15,
                    color: scheme.primary,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
