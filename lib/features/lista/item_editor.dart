/// ─── Editor de ítems con detalle (v17.2 · requisito D · TASK-34 Ve) ─────────
/// Sheet del kit Ve (showVeSheet: móvil bottom / escritorio modal) que captura
/// TODO el detalle de un ítem: nombre · precio + moneda · cantidad · CÓDIGO
/// DE BARRAS (a mano o con el escáner ROI) · PESO/TAMAÑO de la presentación
/// (g/kg · ml/L).
///
/// Fase 3 (orden del dueño): SIN campo de tienda — la tienda se elige
/// SOLO en «Cerrar compra» (checkout multitienda); [StoreAutocompleteField]
/// se conserva aquí porque el checkout lo reutiliza.
///
/// Con tamaño capturado (>0) muestra en vivo el precio por unidad de compra:
/// «Bs 12,50 por kg» (price/size×1000 si la unidad base es g/ml) o
/// «$ 1,20 por litro» (price/size si kg/l).
///
/// Devuelve un [ItemEditorResult] por Navigator.pop: `item` = CartItem listo
/// (id vacío = nuevo ítem; el caller decide addToCart vs updateCartItem),
/// `remove` = quitar el ítem editado, null = cancelar/cerrar.

library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/currencies.dart';
import '../../core/fmt.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../data/store.dart';
import '../../widgets/ui.dart';
import 'roi_scanner.dart';

/// Resultado del editor: ítem guardado o «Quitar» del ítem editado.
class ItemEditorResult {
  const ItemEditorResult({this.item, this.remove = false});

  final CartItem? item;
  final bool remove;
}

/// D5 (Fase 3): mensaje ÚNICO del guardia de captura de ítems — antes el
/// literal «Escribe nombre y precio válidos (> 0)» vivía repetido en
/// cuatro sitios entre Lista y este editor.
const String kItemValidMsg = 'Escribe nombre y precio válidos (> 0)';

/// D5 (Fase 3): guardia compartido de captura — nombre con contenido y
/// precio positivo. El foco y el ensureVisible quedan en cada call-site
/// (viven atados a sus propios FocusNodes).
bool itemInputValid(String name, double price) =>
    name.trim().isNotEmpty && price > 0;

/// D8 (Fase 3 · Informe 2): diálogo ÚNICO de «Código a mano» — Lista y
/// Productos lo duplicaban con distinto ciclo de vida del controller.
/// Molde VeDisposeOwner (v68 GF-A1): el dispose del controller corre
/// cuando la RUTA se desmonta de verdad (no en el pop) y el texto se lee
/// vivo cuando el future resuelve. Parámetros que conservan la decisión
/// de cada llamada:
/// · [gateButtonOnText] (v53, Lista): «Buscar» nace apagado con el campo
///   vacío y se enciende al teclear — nada de no-op mudo.
/// · [enterConfirms] (v65 G-B5, Productos): Enter confirma — salida por
///   teclado del scáner físico/bluetooth.
/// Devuelve el código tecleado, o null si se canceló o quedó vacío.
Future<String?> showManualCodeDialog(
  BuildContext context, {
  bool gateButtonOnText = false,
  bool enterConfirms = false,
}) async {
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Código a mano'),
        content: VeDisposeOwner(
          onDispose: ctrl.dispose,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            onChanged: gateButtonOnText ? (_) => setDialog(() {}) : null,
            onSubmitted: enterConfirms ? (_) => Navigator.pop(ctx, true) : null,
            decoration: const InputDecoration(hintText: 'Código de barras'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: (gateButtonOnText && ctrl.text.trim().isEmpty)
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
  final typed = ctrl.text.trim();
  if (ok != true || typed.isEmpty) return null;
  return typed;
}

/// Abre el editor; [initial] presente = editar (con acción «Quitar» si
/// [removable]), ausente = agregar (se puede prellenar con [presetName] /
/// [presetBarcode] desde el escáner o el alta rápida por nombre).
Future<ItemEditorResult?> showItemEditorSheet(
  BuildContext context, {
  required AppStore store,
  CartItem? initial,
  String? presetName,
  String? presetBarcode,
  bool removable = false,
}) {
  final key = GlobalKey<_ItemEditorState>();
  final editing = initial != null;
  // v20 (orden del dueño): menú contextual de ítem a MEDIA PANTALLA
  // arrastrable — nace a la mitad, sube solo si el usuario desliza.
  return showVeHalfSheet<ItemEditorResult>(
    context: context,
    title: editing ? 'Editar ítem' : 'Agregar ítem',
    builder: (_) => _ItemEditor(
      key: key,
      store: store,
      initial: initial,
      presetName: presetName,
      presetBarcode: presetBarcode,
    ),
    // v60 (orden del dueño · modal de edición): los botones de acción
    // guardan proporciones UNIFORMES y equilibradas — Quitar y Guardar
    // cambios miden lo mismo (mitad y mitad, la pauta de los pies con dos
    // botones del kit), sin que uno crezca a costa del otro.
    footer: Row(
      children: [
        if (removable) ...[
          Expanded(
            child: VeBtn(
              variant: VeBtnVariant.danger,
              icon: LucideIcons.trash2,
              expands: true,
              onPressed: () => key.currentState?.remove(),
              child: const Text('Quitar'),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: VeBtn(
            variant: VeBtnVariant.primary,
            icon: LucideIcons.check,
            expands: true,
            onPressed: () => key.currentState?.save(),
            child: Text(editing ? 'Guardar cambios' : 'Agregar a la lista'),
          ),
        ),
      ],
    ),
  );
}

/// Campo de tienda con autocompletado sobre las tiendas conocidas del libro.
/// Libre (editable y borrable — null al vaciar); las opciones filtran sin
/// acentos. Fase 3: lo usa SOLO el checkout (tienda única y multitienda) —
/// el alta de ítems ya no captura tienda.
/// v53: etiqueta FLOTANTE persistente ([label]) — la misma piel del kit
/// VeInput (subrayado + rótulo 11 al escribir): tras teclear, el campo
/// seguía diciendo qué es (el placeholder se iba y quedaba mudo).
class StoreAutocompleteField extends StatelessWidget {
  const StoreAutocompleteField({
    super.key,
    required this.stores,
    this.initialValue,
    required this.onChanged,
    this.label = 'Tienda (opcional)',
  });

  final List<String> stores;
  final String? initialValue;

  /// Texto vigente (null = vacío). Dispara en cada cambio Y al elegir opción.
  final ValueChanged<String?> onChanged;

  /// v53: etiqueta flotante persistente del campo.
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = context.ve.colorScheme;
    final bool dark = context.ve.brightness == Brightness.dark;
    return SizedBox(
      // v53: la misma caja de 56 px del VeInput etiquetado (subrayado al
      // ras abajo) — alineado con los demás campos del editor.
      height: 56,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Autocomplete<String>(
          initialValue: initialValue == null
              ? null
              : TextEditingValue(text: initialValue!),
          displayStringForOption: (s) => s,
          optionsBuilder: (TextEditingValue v) {
            final q = fold(v.text.toLowerCase());
            if (q.isEmpty) return const Iterable<String>.empty();
            return stores.where((s) => fold(s.toLowerCase()).contains(q));
          },
          onSelected: (s) => onChanged(s),
          fieldViewBuilder: (context, ctrl, focus, onFieldSubmitted) {
            return TextField(
              controller: ctrl,
              focusNode: focus,
              onSubmitted: (_) => onFieldSubmitted(),
              onChanged: (v) => onChanged(v.trim().isEmpty ? null : v.trim()),
              decoration: InputDecoration(
                // v53: piel del kit — subrayado + etiqueta flotante (nada
                // de fill ni caja: la misma gramática del VeInput).
                labelText: label,
                labelStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: scheme.mutedForeground,
                ),
                floatingLabelStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: scheme.mutedForeground,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.fromLTRB(2, 22, 2, 12),
                border: UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: dark
                        ? VeColors.lineStrongDark
                        : VeColors.lineStrongLight,
                  ),
                ),
                enabledBorder: UnderlineInputBorder(
                  // v62 (G7): borde `input` (line-strong ≥3:1) — era el único
                  // campo de formulario que conservaba la línea débil
                  // `border` (≈1.36:1) que GF-B1 v56 retiró del kit.
                  borderSide: BorderSide(color: scheme.input),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: scheme.primary, width: 2),
                ),
                prefixIcon: Icon(
                  Icons.storefront_outlined,
                  size: 17,
                  color: scheme.mutedForeground,
                ),
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: ctrl,
                  builder: (context, val, _) => val.text.isEmpty
                      ? const SizedBox.shrink()
                      : IconButton(
                          tooltip: 'Borrar tienda',
                          icon: const Icon(Icons.close, size: 15),
                          onPressed: () {
                            ctrl.clear();
                            onChanged(null);
                          },
                        ),
                ),
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                // v25 «HOJA»: popover PLANO — radio 20, elev 0, sombra
                // transparente (la superficie card lo distingue del papel).
                elevation: 0,
                shadowColor: Colors.transparent,
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 190,
                    maxWidth: 320,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    children: [
                      for (final s in options.take(6))
                        // v48 (B-3): las opciones del autocompletado anuncian su
                        // rol y su acción (gemelo B-5 v47 de la sugerencia de
                        // tienda en pantalla) — sin cambiar un píxel.
                        Semantics(
                          button: true,
                          label: 'Usar la tienda «$s»',
                          child: ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            leading: const Icon(
                              Icons.storefront_outlined,
                              size: 16,
                            ),
                            title: Text(
                              s,
                              style: const TextStyle(fontSize: 13.5),
                            ),
                            onTap: () => onSelected(s),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Modo del tamaño capturado: ninguno · peso (g/kg) · volumen (ml/L).
enum _SizeMode { none, weight, volume }

class _ItemEditor extends StatefulWidget {
  const _ItemEditor({
    super.key,
    required this.store,
    this.initial,
    this.presetName,
    this.presetBarcode,
  });

  final AppStore store;
  final CartItem? initial;
  final String? presetName;
  final String? presetBarcode;

  @override
  State<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<_ItemEditor> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _sizeCtrl;
  // v62 (G3): el foco viaja al PRIMER campo que falta (molde B6 v61 de
  // cuentas) — el toast refuerza y TalkBack cae en el campo con teclado.
  final FocusNode _fnNombre = FocusNode();
  final FocusNode _fnPrecio = FocusNode();
  // v65 (G-B1 · Goldfish): cadena IME del editor (el barrido G-B7 v63
  // arregló SOLO product_sheet) — Producto → Precio → Código →
  // Contenido (si hay presentación) → guardar. (Fase 3: la tienda salió
  // del editor — el autocomplete con foco propio nunca estuvo en el
  // encadenado, igual que el escáner.)
  final FocusNode _fnBarcode = FocusNode();
  final FocusNode _fnContenido = FocusNode();
  late Currency _currency;
  late int _qty;
  _SizeMode _mode = _SizeMode.none;
  String _unit = 'g'; // g | kg | ml | l

  @override
  void initState() {
    super.initState();
    final it = widget.initial;
    _nameCtrl = TextEditingController(
      text: it?.name ?? widget.presetName ?? '',
    );
    _priceCtrl = TextEditingController(
      text: it == null ? '' : fmtMoney(it.price, CurrencyX.from(it.currency)),
    );
    _barcodeCtrl = TextEditingController(
      text: it?.barcode ?? widget.presetBarcode ?? '',
    );
    _sizeCtrl = TextEditingController(
      text: (it?.size != null && it!.size! > 0)
          ? fmtNum(it.size!, decimals: 2)
          : '',
    );
    _currency = CurrencyX.from(it?.currency ?? 'VES');
    // Modo/unidad inferidos de lo ya capturado (CartItem no tiene presentación).
    final su = it?.sizeUnit;
    if (su == 'g' || su == 'kg') {
      _mode = _SizeMode.weight;
      _unit = su!;
    } else if (su == 'ml' || su == 'l') {
      _mode = _SizeMode.volume;
      _unit = su!;
    }
    _qty = (it?.quantity ?? 1).clamp(1, 999);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _barcodeCtrl.dispose();
    _sizeCtrl.dispose();
    _fnNombre.dispose();
    _fnPrecio.dispose();
    _fnBarcode.dispose();
    _fnContenido.dispose();
    super.dispose();
  }

  double get _price => parseLocaleNum(_priceCtrl.text) ?? 0;
  double get _size =>
      _mode == _SizeMode.none ? 0 : (parseLocaleNum(_sizeCtrl.text) ?? 0);

  /// «Bs 12,50 por kg» · «$ 1,20 por litro» — null si no hay tamaño>0 ni precio.
  String? _unitPriceText() {
    if (_size <= 0 || _price <= 0) return null;
    final cur = _currency;
    final bool baseSmall = _unit == 'g' || _unit == 'ml';
    final per = baseSmall ? _price / _size * 1000 : _price / _size;
    final baseName = (_unit == 'g' || _unit == 'kg') ? 'kg' : 'litro';
    return '${fmtCurrency(per, cur)} por $baseName';
  }

  Future<void> _scanBarcode() async {
    final code = await RoiScannerScreen.scan(context);
    if (code == null || code == '__manual__') return;
    if (!mounted) return;
    setState(() => _barcodeCtrl.text = code);
  }

  /// Valida y cierra con el ítem listo (el toast de validación se mantiene:
  /// nunca se cierra en silencio con datos incompletos). v62 (G3): además
  /// el foco va al primer campo que falta (misma gramática que el alta de
  /// cuentas v61 B6).
  void save() {
    final name = _nameCtrl.text.trim();
    final qty = _qty.clamp(1, 999);
    if (!itemInputValid(name, _price)) {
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
      showToast(context, kItemValidMsg, kind: ToastKind.warn);
      return;
    }
    final base = widget.initial;
    final hasSize = _size > 0;
    final item =
        (base ??
                CartItem(
                  id: '',
                  name: name,
                  quantity: qty,
                  price: _price,
                  currency: _currency.code,
                ))
            .copyWith(
              name: name,
              quantity: qty,
              price: _price,
              currency: _currency.code,
              barcode: _barcodeCtrl.text.trim().isEmpty
                  ? null
                  : _barcodeCtrl.text.trim(),
              // Fase 3: el editor NO toca la tienda — si el ítem ya trae
              // una (asignada en el checkout) se conserva tal cual.
              size: hasSize ? _size : null,
              clearSize: !hasSize,
              sizeUnit: hasSize ? _unit : null,
              clearSizeUnit: !hasSize,
            );
    // v21.2: el guardado confirmado lleva su toque de luz — la mano sabe
    // que el ítem quedó en la lista sin depender solo del toast.
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(ItemEditorResult(item: item));
  }

  /// «Quitar» (solo edición): el caller elimina el ítem de la lista.
  void remove() =>
      Navigator.of(context).pop(const ItemEditorResult(remove: true));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final editing = widget.initial != null;
    final unitPrice = _unitPriceText();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          editing
              ? 'El detalle viaja con el ítem hasta el historial'
              : 'Todo es opcional salvo nombre y precio',
          style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        // Nombre (v53: etiqueta FLOTANTE y el MISMO término de la captura
        // — «Producto» en todas partes, no «Nombre» aquí y allá).
        VeInput(
          controller: _nameCtrl,
          focusNode: _fnNombre,
          autofocus: !editing && widget.presetName == null,
          // v65 (GF-A4): tope del protocolo (sanitizeItem 200) en el campo
          // — un paste largo se quedaba fuera de la sala sin aviso.
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          label: 'Producto',
          placeholder: '¿Qué estás comprando?',
          semantic: 'Nombre del producto',
          // v65 (G-B1): Enter ENCADENA el editor con nodos explícitos.
          onSubmitted: (_) => _fnPrecio.requestFocus(),
        ),
        const SizedBox(height: 12),
        // Precio + moneda.
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: VeInput(
                controller: _priceCtrl,
                focusNode: _fnPrecio,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                label: 'Precio unitario',
                placeholder: '0,00',
                semantic: 'Precio unitario',
                // v65 (G-B1): Precio salta al código (el selector de
                // moneda y el stepper quedan fuera de la cadena).
                onSubmitted: (_) => _fnBarcode.requestFocus(),
              ),
            ),
            const SizedBox(width: 8),
            CurrencySelect(
              value: _currency,
              onChanged: (c) => setState(() => _currency = c),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Cantidad (stepper del prototipo: − valor +).
        Row(
          children: [
            Text(
              'CANTIDAD',
              style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(width: 12),
            VeStepper(
              value: _qty,
              min: 1,
              max: 999,
              onChanged: (v) => setState(() => _qty = v),
              semantic: 'Cantidad',
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Código de barras (a mano o escaneado con ROI).
        // (Fase 3: la tienda salió del editor — vive en «Cerrar compra».)
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: VeInput(
                controller: _barcodeCtrl,
                focusNode: _fnBarcode,
                keyboardType: TextInputType.number,
                label: 'Código de barras',
                placeholder: 'Opcional — o escanéalo',
                semantic: 'Código de barras',
                // v65 (G-B1): con presentación pasa al Contenido; sin
                // presentación, el último eslabón guarda (molde G-B7).
                onSubmitted: (_) => _mode != _SizeMode.none
                    ? _fnContenido.requestFocus()
                    : save(),
              ),
            ),
            const SizedBox(width: 8),
            VeIconBtn(
              icon: LucideIcons.scanBarcode,
              onTap: _scanBarcode,
              label: 'Escanear código',
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Peso / tamaño de la presentación.
        Text(
          'PESO / TAMAÑO',
          style: VeText.labelCaps(11, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            VeChip(
              active: _mode == _SizeMode.none,
              onTap: () => setState(() => _mode = _SizeMode.none),
              child: const Text('Sin peso'),
            ),
            VeChip(
              active: _mode == _SizeMode.weight,
              onTap: () => setState(() {
                _mode = _SizeMode.weight;
                _unit = _unit == 'l' || _unit == 'ml' ? 'g' : _unit;
              }),
              child: const Text('Peso (g · kg)'),
            ),
            VeChip(
              active: _mode == _SizeMode.volume,
              onTap: () => setState(() {
                _mode = _SizeMode.volume;
                _unit = _unit == 'g' || _unit == 'kg' ? 'ml' : _unit;
              }),
              child: const Text('Volumen (ml · L)'),
            ),
          ],
        ),
        if (_mode != _SizeMode.none) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: VeInput(
                  controller: _sizeCtrl,
                  focusNode: _fnContenido,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  label: 'Contenido',
                  placeholder: _mode == _SizeMode.weight
                      ? '600 (g)'
                      : '500 (ml)',
                  semantic: 'Contenido',
                  // v65 (G-B1): el último eslabón guarda.
                  onSubmitted: (_) => save(),
                ),
              ),
              const SizedBox(width: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final u
                      in (_mode == _SizeMode.weight
                          ? const ['g', 'kg']
                          : const ['ml', 'l']))
                    VeChip(
                      active: _unit == u,
                      onTap: () => setState(() => _unit = u),
                      child: Text(u),
                    ),
                ],
              ),
            ],
          ),
        ],
        // Precio por unidad de compra (solo si size > 0 y precio > 0).
        if (unitPrice != null) ...[
          const SizedBox(height: 12),
          ReadWindow(
            semanticLabel: 'Precio por unidad de compra',
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    unitPrice,
                    style: VeText.displayNum(17, color: scheme.onSurface),
                  ),
                ),
                Text(
                  'por unidad de compra',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
