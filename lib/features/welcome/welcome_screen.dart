/// ─── Onboarding (§9.9 · v34 · reescritura completa de la GUI) ──────────────
/// Bienvenida en PageView de 4 slides con avanzar/retroceder (botones y
/// gesto de swipe): marca → lo que hace → datos tuyos → país con banderas.
///
/// v34 (hallazgos del dueño, ronda de errores):
/// · La barra inferior se REESCRIBIÓ con un Stack: los puntos van
///   CENTRADOS DE VERDAD sobre el eje de la pantalla (antes vivían en el
///   hueco que dejaban los botones y salían corridos — «Atrás» era más
///   angosto que «Siguiente» y empujaba los puntos a la izquierda).
/// · Tercer slide: las opciones de tasas (leyenda de colores) viven en
///   filas PROPIAS separadas por hairlines — antes se fundían.
/// · Cuarto slide: «Global / USD» lleva la BANDERA DE ESTADOS UNIDOS
///   (assets/flags/us.png), como el resto de los países — el ícono de
///   globo era el único sin bandera.
/// · Tamaños jerárquicos: título display 30, subtítulo 17, cuerpo 13.5,
///   todo centrado en su propio eje.
///
/// El botón final «Comenzar» fija el país, cierra el onboarding y deja
/// pasar al tutorial completo (que arranca solo al montar el shell). La
/// bienvenida NO se repite sola (replay en Ajustes → «Volver a ver la
/// bienvenida»). Sin logotipo gráfico: la marca es tipografía pura.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/currencies.dart';
import '../../core/theme.dart';
import '../../data/store.dart';
import '../../widgets/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/core/ve_theme.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final PageController _page = PageController();
  int _index = 0;
  Country _country = Country.VE;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int i) {
    final target = i.clamp(0, 3);
    _page.animateToPage(
      target,
      duration: const Duration(milliseconds: 320),
      curve: kEaseVe,
    );
  }

  Future<void> _finish(AppStore store) async {
    store.setCountry(_country);
    store.finishOnboarding();
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.read(appStoreProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: PageView(
                controller: _page,
                physics: const PageScrollPhysics(),
                onPageChanged: (i) => setState(() => _index = i),
                children: <Widget>[
                  const _SlideMarca(),
                  const _SlideQueHace(),
                  const _SlideDatos(),
                  _SlidePais(
                    country: _country,
                    onPickCountry: (c) => setState(() => _country = c),
                  ),
                ],
              ),
            ),
            // ── Barra de control v34: Stack con los PUNTOS centrados sobre
            // el eje REAL de la pantalla y los botones anclados a los
            // bordes en cajas IGUALES (110 px) — antes los puntos flotaban
            // en el hueco entre botones de distinto ancho y se veían
            // corridos junto a «Siguiente» (hallazgo del dueño).
            SizedBox(
              height: 60,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  // Puntos: centrados sobre TODO el ancho de la pantalla.
                  // v36 (F1): acotados al hueco real entre los dos botones
                  // (130 px por lado) para que en pantallas ≤347 px se
                  // reduzcan en vez de invadir «Siguiente».
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 130),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _Dots(count: 4, index: _index, onTap: _go),
                      ),
                    ),
                  ),
                  // Botones: cajas gemelas a los bordes.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: <Widget>[
                        // v21.4: en el slide 1 «Atrás» no lleva a nada — se
                        // desvanece (opacity 0 + sin puntero + sin voz) y el
                        // hueco se reserva para que nada salte de posición.
                        SizedBox(
                          width: 110,
                          child: AnimatedOpacity(
                            opacity: _index > 0 ? 1 : 0,
                            duration: const Duration(milliseconds: 220),
                            curve: kEaseVe,
                            child: IgnorePointer(
                              ignoring: _index == 0,
                              child: ExcludeSemantics(
                                excluding: _index == 0,
                                child: VeBtn(
                                  variant: VeBtnVariant.ghost,
                                  enabled: _index > 0,
                                  onPressed: () => _go(_index - 1),
                                  expands: true,
                                  child: const Text('Atrás'),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: 110,
                          child: VeBtn(
                            variant: VeBtnVariant.primary,
                            onPressed: _index < 3
                                ? () => _go(_index + 1)
                                : () => _finish(store),
                            expands: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _index < 3 ? 'Siguiente' : 'Comenzar',
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ─── Slide 1 · Marca ─────────────────────────────────────────────────────────
class _SlideMarca extends ConsumerWidget {
  const _SlideMarca();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // Scroll + centrado: en landscape o con textScale >=1.5 el contenido
    // supera el viewport fijo del PageView y desborda — el primer slide
    // que ve un usuario nuevo jamás se rompe.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Marca del prototipo: rombo de tinta con el círculo del
              // fondo — el mismo gesto del SVG del web, pintado.
              const Center(child: _VeLogo(size: 44)),
              const SizedBox(height: 22),
              Center(
                child: RichText(
                  text: TextSpan(
                    style: VeText.displayNum(
                      30,
                      color: scheme.onSurface,
                      weight: FontWeight.w700,
                    ),
                    children: <InlineSpan>[
                      const TextSpan(text: 'Valora'),
                      TextSpan(
                        text: 'VE',
                        style: TextStyle(color: scheme.primary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Precios y divisas de Venezuela',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'El instrumento para registrar, comparar y calcular.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 34),
              // Las siete divisas del foco con banderas reales
              // (assets/flags). Rejilla 4+3 — la segunda fila queda
              // equilibrada.
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (final (i, c) in CurrencyX.focus.indexed)
                          if (i < 4) ...<Widget>[
                            if (i > 0) const SizedBox(width: 14),
                            _FlagPill(currency: c),
                          ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (final (i, c) in CurrencyX.focus.indexed)
                          if (i >= 4) ...<Widget>[
                            if (i > 4) const SizedBox(width: 14),
                            _FlagPill(currency: c),
                          ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Banderita grande con el código debajo (slide 1).
class _FlagPill extends ConsumerWidget {
  const _FlagPill({required this.currency});
  final Currency currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flag(currency, size: 34),
        const SizedBox(height: 6),
        Text(
          currency.code,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Marca del prototipo web: rombo (cuadrado rotado 45° con esquinas
/// redondeadas) en tinta fg con el círculo del fondo al centro.
class _VeLogo extends ConsumerWidget {
  const _VeLogo({this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shad = context.ve.colorScheme;
    return CustomPaint(
      size: Size.square(size),
      painter: _VeLogoPainter(fg: shad.foreground, bg: shad.background),
    );
  }
}

class _VeLogoPainter extends CustomPainter {
  _VeLogoPainter({required this.fg, required this.bg});

  final Color fg;
  final Color bg;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    // Rect del rombo: mismo viewBox 48×48 del SVG (rect 7..41, rx 9) rotado
    // alrededor del centro (24, 24) — escalado al tamaño pedido.
    final scale = s / 48;
    canvas.save();
    canvas.translate(s / 2, s / 2);
    canvas.rotate(0.7853981633974483); // 45°
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: 34 * scale,
        height: 34 * scale,
      ),
      Radius.circular(9 * scale),
    );
    canvas.drawRRect(rrect, Paint()..color = fg);
    canvas.restore();
    canvas.drawCircle(Offset(s / 2, s / 2), 6 * scale, Paint()..color = bg);
  }

  @override
  bool shouldRepaint(_VeLogoPainter oldDelegate) =>
      oldDelegate.fg != fg || oldDelegate.bg != bg;
}

/// ─── Slide 2 · Lo que hace ───────────────────────────────────────────────────
class _SlideQueHace extends ConsumerWidget {
  const _SlideQueHace();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final sem = VeColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(26, 12, 26, 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Lo que hace',
                style: VeText.displayNum(
                  30,
                  color: scheme.onSurface,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tres cosas, bien hechas.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 22),
              // v34: los tres pilares como TARJETAS delineadas — icono en
              // tile tintado, título 17 y cuerpo 13.5; jerarquía clara y
              // separación honesta entre opciones (hallazgo del dueño).
              _WelcomeBullet(
                icon: Icons.swap_horiz,
                color: scheme.primary,
                title: 'Tasas con contexto',
                body:
                    'Dólar BCV, promedio y mercado (USDT), siempre con la '
                    'fuente a la vista.',
              ),
              const SizedBox(height: 12),
              _WelcomeBullet(
                icon: Icons.receipt_long_outlined,
                color: sem.pos,
                title: 'Tu libro de precios',
                body:
                    'Compras como asientos contables, con ticket y totales al cambio.',
              ),
              const SizedBox(height: 12),
              _WelcomeBullet(
                icon: Icons.calculate_outlined,
                color: sem.warn,
                title: 'Cálculos que sirven',
                body:
                    'Sueldo en divisas, vuelto, presupuesto y análisis del mes.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ─── Slide 3 · Datos tuyos ───────────────────────────────────────────────────
class _SlideDatos extends ConsumerWidget {
  const _SlideDatos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(26, 12, 26, 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Tus datos, tuyos',
                style: VeText.displayNum(
                  30,
                  color: scheme.onSurface,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sin cuentas, sin nube, sin claves.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Builder(
                builder: (cardCtx) {
                  final shad = cardCtx.ve.colorScheme;
                  // v25 «HOJA»: bloque informativo PLANO — el contenido y
                  // el hairline interno dan la estructura, sin caja.
                  return Container(
                    padding: const EdgeInsets.all(16),
                    color: shad.background,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.cloud_done_outlined,
                              size: 20,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tasas en vivo, datos tuyos',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Las cotizaciones llegan de APIs públicas (Dólar BCV, TRM, '
                          'Banxico, Banco Central de Brasil y la referencia USDT) y se '
                          'guardan en tu teléfono '
                          'para consultarlas sin conexión. Tus registros, listas y compras '
                          'viven solo aquí: sin cuentas ni claves. Sin red la app sigue '
                          'igual y acepta tasas manuales.',
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const Divider(height: 22),
                        // v34: leyenda del código de colores — una fila por
                        // tipo, separadas por hairlines (hallazgo del
                        // dueño: faltaba separación entre las opciones).
                        const CategoryLegend(),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ─── Slide 4 · País (banderas reales) ────────────────────────────────────────
class _SlidePais extends ConsumerWidget {
  const _SlidePais({required this.country, required this.onPickCountry});

  final Country country;
  final ValueChanged<Country> onPickCountry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(26, 12, 26, 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                '¿Desde dónde miras las tasas?',
                style: VeText.displayNum(
                  30,
                  color: scheme.onSurface,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Define el tablero protagonista.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Lo puedes cambiar en Ajustes cuando quieras. Al tocar «Comenzar» '
                'verás el tutorial completo de la app.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              // v34: chips de país a 40 px de alto, centrados — TODOS con
              // bandera real (Global / USD usa la bandera de Estados
              // Unidos: su divisa protagonista es el dólar; hallazgo del
              // dueño, era el único chip con un ícono suelto).
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  for (final c in Country.values)
                    _CountryChip(
                      country: c,
                      selected: country == c,
                      onTap: () => onPickCountry(c),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puntos de posición tocables (4 slides).
class _Dots extends ConsumerWidget {
  const _Dots({required this.count, required this.index, required this.onTap});

  final int count;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < count; i++)
          // v41 (VIS-24): punto inactivo en onSurfaceVariant (el
          // outlineVariant daba 1.17:1 en claro — invisible), caja de golpe
          // 44 (antes 22×22) y Semantics con el paso.
          Semantics(
            button: true,
            label: 'Paso ${i + 1}',
            child: GestureDetector(
              onTap: () => onTap(i),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: kEaseVe,
                    width: i == index ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == index
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Chip de país (bandera real SIEMPRE — v34: Global / USD usa la bandera
/// de Estados Unidos, como pidió el dueño; era el único sin bandera).
class _CountryChip extends ConsumerWidget {
  const _CountryChip({
    required this.country,
    required this.selected,
    required this.onTap,
  });

  final Country country;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final shad = context.ve.colorScheme;
    // v25 «HOJA»: píldora SIN borde — seleccionada = tinta sólida (como el
    // VeChip del kit), resto = tonal muted. v34: 40 px de alto para que la
    // bandera de 16 respire y el toque sea cómodo.
    // v44 (Goldfish B-6): el golpe se compensa a 44 (MVP-CRUD §9) con un
    // Center widthFactor — la píldora visual sigue midiendo 40.
    // v46 (COD-B1): el chip activo anuncia «selected» al TalkBack — el
    // paso 0 del onboarding (patrón B-3 v45).
    return Semantics(
      button: true,
      selected: selected,
      label: country.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        // v44 (Goldfish final H-2): SIN alignment en el contenedor — con
        // alignment y ancho acotado el Container expandía al maxWidth y
        // colapsaba el Wrap de chips en filas a todo lo ancho; el
        // Center(widthFactor: 1) ya shrink-wrapea el ancho y llena los 44.
        child: SizedBox(
          height: 44,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: selected ? shad.primary : shad.muted,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: selected ? 1 : 0.9,
                    child: Flag(country.currency, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    country.label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? shad.background : scheme.onSurface,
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

/// Pilares del «Lo que hace» (v34): tarjeta delineada con icono en tile
/// tintado, título 17 y cuerpo 13.5 — jerarquía y separación honesta.
class _WelcomeBullet extends ConsumerWidget {
  const _WelcomeBullet({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.ve.colorScheme.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: color.withValues(alpha: 0.12),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    height: 1.4,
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
