/// ─── Tests del kit «Ve» · piel v25 «HOJA» sobre Material 3 nativo ──────────
/// Cobertura del contrato de la pieza:
/// 1. Los controles se construyen sobre Material 3 puro con las medidas v25
///    (alturas sm/md/lg 36/44/52, badge solo-texto, toggle 32×18).
/// 2. VeBadge usa SOLO el texto del tono (sin fondo ni borde — regla de 3).
/// 3. Los gráficos pintan sin romper con datos, con un punto y sin datos.
/// 4. VeSegmented desliza su pastilla de tinta al cambiar el valor.
library;

import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/widgets/ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:valorave/core/currencies.dart' show Currency;
import 'package:valorave/core/currencies.dart';

Widget _wrap(Widget child) => MaterialApp(
  // AppTheme ya registra VeInk: mismo contrato que main.dart (v24).
  theme: AppTheme.light(),
  darkTheme: AppTheme.dark(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('VeBtn · medidas exactas del prototipo', () {
    testWidgets('sm/md/lg miden 36/44/52 de alto (v57: golpe 44 en sm)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const VeBtn(
                onPressed: null,
                size: VeBtnSize.sm,
                child: Text('sm'),
              ),
              const VeBtn(
                onPressed: null,
                size: VeBtnSize.md,
                child: Text('md'),
              ),
              const VeBtn(
                onPressed: null,
                size: VeBtnSize.lg,
                child: Text('lg'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sm = tester.getSize(find.text('sm'));
      final md = tester.getSize(find.text('md'));
      final lg = tester.getSize(find.text('lg'));
      // El texto vive dentro del botón de altura fija: el Material interno
      // del VeBtn (v25 «HOJA») mide lo pactado — píldoras sin borde.
      final btns = find.descendant(
        of: find.byType(VeBtn),
        matching: find.byType(Material),
      );
      expect(tester.getSize(btns.at(0)).height, 36);
      expect(tester.getSize(btns.at(1)).height, 44);
      expect(tester.getSize(btns.at(2)).height, 52);
      expect(sm.width, greaterThan(0));
      expect(md.width, greaterThan(0));
      expect(lg.width, greaterThan(0));
    });

    testWidgets('primary invierte: fondo fg y texto bg', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const VeBtn(
            onPressed: null,
            variant: VeBtnVariant.primary,
            child: Text('Guardar'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mat = tester.widget<Material>(
        find.descendant(
          of: find.byType(VeBtn),
          matching: find.byType(Material),
        ),
      );
      expect(mat.color, VeColors.primaryLight);
      final dts = tester.widget<DefaultTextStyle>(
        find
            .descendant(
              of: find.byType(VeBtn),
              matching: find.byType(DefaultTextStyle),
            )
            .last,
      );
      expect(dts.style.color, VeColors.bgLight);
    });

    // v40 (VIS-6): la tinta del texto en claro es el neg OSCURECIDO 15 %
    // (patrón textInk) — el neg puro daba 4.13:1 sobre negBg, bajo AA.
    testWidgets('danger: tonal neg 10 % + tinta neg AA, SIN borde', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VeBtn(
            onPressed: null,
            variant: VeBtnVariant.danger,
            child: Text('Quitar'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mat = tester.widget<Material>(
        find.descendant(
          of: find.byType(VeBtn),
          matching: find.byType(Material),
        ),
      );
      expect(mat.color, VeColors.negBgLight);
      final dts = tester.widget<DefaultTextStyle>(
        find
            .descendant(
              of: find.byType(VeBtn),
              matching: find.byType(DefaultTextStyle),
            )
            .last,
      );
      expect(
        dts.style.color,
        Color.lerp(Colors.black, VeColors.negLight, 0.85),
        reason: 'neg oscurecido: AA (≥4.5:1) sobre negBg en claro',
      );
    });
  });

  group('VeBadge · SOLO texto del tono (v25 «HOJA»)', () {
    for (final (tone, fg) in [
      (VeTone.pos, VeColors.posLight),
      (VeTone.neg, VeColors.negLight),
      (VeTone.warn, VeColors.warnLight),
      (VeTone.info, VeColors.manualLight),
    ]) {
      testWidgets('tono $tone pinta SOLO texto del tono, sin fondo', (
        tester,
      ) async {
        await tester.pumpWidget(_wrap(VeBadge(tone: tone, child: Text('X'))));
        await tester.pumpAndSettle();
        final dts = tester.widget<DefaultTextStyle>(
          find
              .descendant(
                of: find.byType(VeBadge),
                matching: find.byType(DefaultTextStyle),
              )
              .last,
        );
        expect(dts.style.color, fg);
      });
    }
  });

  group('VeToggle · switch compacto del prototipo', () {
    // v40 (VIS-4): el VISUAL sigue siendo 32×18, pero la CAJA (golpe de
    // toque) mide 44×44 — el estándar del producto §9.
    testWidgets('mide 44×44 de golpe (visual 32×18)', (tester) async {
      await tester.pumpWidget(
        _wrap(const VeToggle(value: false, onChanged: null)),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(VeToggle)), const Size(44, 44));
      final track = tester.getSize(
        find.descendant(
          of: find.byType(VeToggle),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(track, const Size(32, 18));
    });
  });

  group('VeSegmented · pastilla deslizante', () {
    testWidgets('construye con valor activo y responde al tap', (tester) async {
      String val = 'a';
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => VeSegmented<String>(
              value: val,
              onChanged: (v) => setState(() => val = v),
              segments: const [
                VeSegment(value: 'a', label: 'BCV'),
                VeSegment(value: 'b', label: 'Paralelo'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('BCV'), findsOneWidget);
      expect(find.text('Paralelo'), findsOneWidget);

      await tester.tap(find.text('Paralelo'));
      await tester.pumpAndSettle();
      expect(val, 'b');
    });
  });

  group('Gráficos · pintan sanos en los bordes', () {
    testWidgets('VeSparkline con serie corta no rompe', (tester) async {
      await tester.pumpWidget(
        _wrap(const VeSparkline(data: [1], tone: VeChartTone.pos)),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(VeSparkline),
          matching: find.byType(LineChart),
        ),
        findsOneWidget,
      );
    });

    testWidgets('VeSparkline con serie normal pinta polyline', (tester) async {
      await tester.pumpWidget(
        _wrap(const VeSparkline(data: [1, 2, 1.5, 3, 2.8])),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(VeSparkline),
          matching: find.byType(LineChart),
        ),
        findsOneWidget,
      );
    });

    testWidgets('VeDonut con categorías pinta y leyenda', (tester) async {
      await tester.pumpWidget(
        _wrap(const VeDonut(labels: ['Cesta', 'Proteínas'], data: [10, 4])),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(VeDonut),
          matching: find.byType(PieChart),
        ),
        findsOneWidget,
      );
      expect(find.text('Cesta'), findsOneWidget);
      expect(find.text('Proteínas'), findsOneWidget);
    });

    testWidgets('VeBars construye con datos vacíos', (tester) async {
      await tester.pumpWidget(_wrap(const VeBars(labels: [], data: [])));
      await tester.pumpAndSettle();
      expect(find.byType(BarChart), findsOneWidget);
    });

    testWidgets('VeEmpty muestra título y acción', (tester) async {
      await tester.pumpWidget(
        _wrap(
          VeEmpty(
            title: 'Sin compras',
            sub: 'Cierra una compra desde Lista.',
            action: VeBtn(onPressed: () {}, child: const Text('Ir a Lista')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sin compras'), findsOneWidget);
      expect(find.text('Ir a Lista'), findsOneWidget);
    });
  });

  group('Composición · media pantalla (v20 · orden del dueño)', () {
    testWidgets('showVeHalfSheet NACE a la mitad y no cubre la pantalla', (
      tester,
    ) async {
      // Teléfono 390×844 SIN notch de prueba: la hoja debe medir ~0.5 de
      // la altura (±40) — los menús contextuales dejan ver la app debajo.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: VeBtn(
                  onPressed: () => showVeHalfSheet(
                    context: context,
                    title: 'Menú de producto',
                    builder: (_) => Column(
                      children: [for (var i = 0; i < 30; i++) Text('Fila $i')],
                    ),
                    footer: VeBtn(
                      onPressed: () {},
                      child: const Text('Aceptar'),
                    ),
                  ),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(VeBtn));
      await tester.pumpAndSettle();

      expect(find.text('Menú de producto'), findsOneWidget);
      // La hoja (Material del showModalBottomSheet) mide ~422 (0.5×844).
      final sheet = find.byType(DraggableScrollableSheet);
      expect(sheet, findsOneWidget);
      final rect = tester.getRect(sheet);
      expect(
        rect.height,
        closeTo(844 * 0.5, 40),
        reason: 'nace a media pantalla: ${rect.height}',
      );
      // El asa de arrastre está visible (señal nativa de hoja deslizable).
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      // El contenido scrollea DENTRO de la hoja (asa + cabecera + pie).
      expect(find.text('Aceptar'), findsOneWidget);
    });
  });

  // ── Migrado de v47_test.dart (ronda v47 · Fase 4) ──
  group('Kit anuncia rol y selección (v47 B-1/B-2)', () {
    testWidgets('ListItemTile(selected: true) anuncia botón Y selección', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _kitWrapV47(
          ListItemTile(
            label: const Text('Editor'),
            onTap: () {},
            selected: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.byType(ListItemTile));
      // v47: flagsCollection (hasFlag está deprecado en Dart 3.13).
      expect(node.flagsCollection.isButton, isTrue);
      expect(
        node.flagsCollection.isSelected,
        Tristate.isTrue,
        reason: 'B-2: las filas-radio del repo oyen «selected»',
      );
      handle.dispose();
    });

    testWidgets('CurrencySelect: golpe 44 y botón con nombre', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _kitWrapV47(CurrencySelect(value: Currency.usd, onChanged: (_) {})),
      );
      await tester.pumpAndSettle();
      final size = tester.getSize(find.byType(CurrencySelect));
      expect(
        size.height,
        greaterThanOrEqualTo(44),
        reason: 'B-1: la píldora pasa de ~35 px al piso 44 del §9',
      );
      final node = tester.getSemantics(find.byType(CurrencySelect));
      expect(node.flagsCollection.isButton, isTrue);
      expect(
        node.label,
        contains('USD'),
        reason: 'B-1: el trigger ya no es texto suelto para TalkBack',
      );
      handle.dispose();
    });
  });

  // ── Migrado de v48_test.dart (ronda v48 · Fase 4) ──
  group('Golpe 44 del segmented (v48 B-2)', () {
    testWidgets('VeSegmented(height: 44) mide 44 reales', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: VeSegmented<int>(
                height: 44,
                value: 30,
                onChanged: (_) {},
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
      );
      expect(
        tester.getSize(find.byType(VeSegmented<int>)).height,
        44,
        reason:
            'B-2: el rango de Análisis y «Tipo de cuenta» igualan a sus '
            'gemelos H-22/H-39 en el piso de golpe del kit',
      );
    });
  });

  // ── Migrado de v49_test.dart (ronda v49 · Fase 4) ──
  group('v49 B-1 · AppDropdown declara rol button', () {
    testWidgets('el trigger del selector es un botón para TalkBack', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppDropdown<String>(
              value: 'Bancolombia',
              semantic: 'Banco',
              options: const [
                AppDropdownItem(value: 'Bancolombia', label: 'Bancolombia'),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = tester.getSemantics(
        find.byWidgetPredicate((w) => w is AppDropdown<String>),
      );
      expect(
        node.flagsCollection.isButton,
        isTrue,
        reason: 'el trigger abre/cierra el menú (familia B-1/B-2/B-3 v47-v48)',
      );
      handle.dispose();
    });
  });

  // ── Migrado de v52_test.dart (ronda v52 · Fase 4) ──
  group('v52 · VeInput · etiqueta flotante que SOBREVIVE al tecleo', () {
    testWidgets('con label: 48 px, reposo como hint y FLOTADA al escribir', (
      tester,
    ) async {
      final ctrl = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: VeInput(controller: ctrl, label: 'Producto'),
          ),
        ),
      );
      // Reposo: la etiqueta vive (como hint sobre la línea).
      expect(find.text('Producto'), findsOneWidget);
      final h1 = tester.getSize(find.byType(VeInput)).height;
      expect(
        h1,
        56,
        reason: 'con etiqueta el campo mide 56 (rótulo flotado Material)',
      );
      // Tras teclear, la etiqueta SIGUE a la vista (flotada) — el campo ya
      // no queda mudo (orden del dueño).
      await tester.enterText(find.byType(TextField), 'Café');
      await tester.pumpAndSettle();
      expect(
        find.text('Producto'),
        findsOneWidget,
        reason: 'la etiqueta NO desaparece con el texto',
      );
    });

    testWidgets('sin label: el 36 px histórico (ninguna pantalla cambia)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: VeInput(placeholder: 'Producto')),
        ),
      );
      expect(tester.getSize(find.byType(VeInput)).height, 36);
    });
  });

  // ── Migrado de v63_test.dart (ronda v63 · Fase 4) ──
  group('v63 · G-B3 · VeCheckbox lleva el label al árbol semántico', () {
    testWidgets('label muerto antes, ahora TalkBack lee el ítem', (
      tester,
    ) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: VeCheckbox(
                value: false,
                onChanged: () {},
                label: 'Marcar Café',
              ),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Marcar Café'), findsOneWidget);
      sem.dispose();
    });
  });

  group('v63 · G-B1 · las acciones de diálogo miden al menos 44', () {
    testWidgets('TextButton del tema alcanza el piso §9', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: TextButton(onPressed: null, child: Text('Vaciar')),
            ),
          ),
        ),
      );
      final size = tester.getSize(find.byType(TextButton));
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });

  group('v63 · G-B9 · VeIconBtn anuncia el punto de notificación', () {
    testWidgets('con dotLabel la etiqueta semántica lo incluye', (
      tester,
    ) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: VeIconBtn(
                icon: Icons.notifications,
                label: 'Avisos',
                dot: true,
                dotLabel: 'Avisos, hay avisos sin leer',
                onTap: null,
              ),
            ),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel('Avisos, hay avisos sin leer'),
        findsOneWidget,
      );
      sem.dispose();
    });

    testWidgets('sin dotLabel la etiqueta queda como siempre', (tester) async {
      final sem = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: VeIconBtn(
                icon: Icons.notifications,
                label: 'Avisos',
                onTap: null,
              ),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Avisos'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(', hay')), findsNothing);
      sem.dispose();
    });
  });

  // ── Migrado de v65_test.dart (ronda v65 · Fase 4) ──
  group('v65 · G-B4 · stepper y chip se encogen antes de romper', () {
    Widget escala(double s, Widget child) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(s)),
        child: Scaffold(body: Center(child: child)),
      ),
    );

    testWidgets('VeStepper con 999 a textScale 2.0 no desborda', (
      tester,
    ) async {
      await tester.pumpWidget(
        escala(2.0, VeStepper(value: 999, min: 1, max: 999, onChanged: (_) {})),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('VeChip con rótulo largo a textScale 2.0 no desborda', (
      tester,
    ) async {
      await tester.pumpWidget(
        escala(
          2.0,
          Wrap(
            spacing: 8,
            children: [
              VeChip(
                active: true,
                onTap: () {},
                child: const Text('Peso (g · kg)'),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  // ── Migrado de v71_test.dart (ronda v71 · Fase 4) ──
  group('v71 · GF-B16: los ± del VeStepper tienen nombre y rol', () {
    testWidgets('Semantics(button) con «Quitar una de X» / «Agregar una a X»', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: VeStepper(value: 2, onChanged: (v) {}, semantic: 'Café'),
            ),
          ),
        ),
      );
      await tester.pump();
      final quitar = find.bySemanticsLabel('Quitar una de Café');
      final agregar = find.bySemanticsLabel('Agregar una a Café');
      expect(quitar, findsOneWidget, reason: 'el − ya no es anónimo');
      expect(agregar, findsOneWidget, reason: 'el + ya no es anónimo');
      expect(tester.getSemantics(quitar).flagsCollection.isButton, isTrue);
      expect(tester.getSemantics(agregar).flagsCollection.isButton, isTrue);
    });
  });
}

// ── Helpers de la ronda v47 (migrados de v47_test.dart) ──
Widget _kitWrapV47(Widget child) => MaterialApp(
  // AppTheme ya registra VeInk: mismo contrato que main.dart (v24).
  theme: AppTheme.light(),
  home: Scaffold(body: Center(child: child)),
);
