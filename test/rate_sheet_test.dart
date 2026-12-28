/// Tests del selector de TASA visual (v19.0): lista agrupada USD/EUR del
/// Inicio, filas [Bandera][Nombre][Precio + símbolo] con color de categoría
/// y acceso a la tasa manual SIN ir a Ajustes (encargo del dueño).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/rates/rates_screen.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/features/rates/rate_sheet.dart';
import 'package:valorave/providers/providers.dart';

AppStore _storeConTablero() {
  final store = AppStore.withData(const AppData());
  store.setRateBoard(
    RateBoard(
      sources: {
        'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 16, 10)),
        'ves-parallel': RateEntry(
          rate: 44,
          updatedAt: DateTime(2026, 9, 16, 10),
        ),
        'cop-trm': RateEntry(rate: 4200, updatedAt: DateTime(2026, 9, 16, 10)),
        'eur-ves-oficial': RateEntry(
          rate: 45,
          updatedAt: DateTime(2026, 9, 16, 10),
        ),
      },
    ),
  );
  return store;
}

void main() {
  final notifs = NotificationsService();

  late SharedPreferences prefs;

  Future<RatesPoller> makePoller(AppStore store) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    return RatesPoller(store, notifs, AlertEngine(prefs));
  }

  void noop() {}

  testWidgets('Tasas: lista agrupada USD/EUR con filas visuales', (
    tester,
  ) async {
    final store = _storeConTablero();
    final poller = await makePoller(store);
    // TASK-34 (p5): el Inicio usa el kit «Ve» (shadcn_ui) — necesita
    // ShadTheme en el árbol, como el ShadApp.custom real de main.dart.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          // TASK-35 (p2): la cabecera de Inicio observa el tema (toggle).
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          // v19.4: los widgets de Inicio leen sus prefs (como la app).
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(child: RatesBoard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Encabezados de sección (v28): bandera + «USD · Dólar» / «EUR · Euro».
    expect(find.text('USD · Dólar'), findsOneWidget);
    expect(find.text('EUR · Euro'), findsOneWidget);
    // Filas: nombre de la fuente + precio con símbolo de la divisa quote.
    // v50: «Dólar BCV» (rebranding) y sin la fila «Paralelo» (retirada).
    expect(find.text('Dólar BCV'), findsWidgets); // héroe + fila
    expect(find.text('Paralelo'), findsNothing);
    expect(find.text('TRM'), findsOneWidget);
    // La fila EUR puede quedar bajo el pliegue: scroll hasta ella. v36
    // (F6): la dirección ISO 4217 vive en la línea de detalle, no en el
    // nombre ambiguo «EUR Oficial a Bs».
    await tester.scrollUntilVisible(
      find.textContaining('EUR → VES'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('EUR → VES'), findsOneWidget);
    // La fila Manual del país SIEMPRE visible (acceso rápido).
    expect(find.text('Manual'), findsOneWidget);
    // Tocar una fila la activa (fuente global de su divisa).
    await tester.tap(find.text('TRM').first);
    await tester.pump();
    expect(store.sourceFor(Currency.cop), 'cop-trm');
  });

  testWidgets('Tasas: tasa manual desde la fila, SIN ir a Ajustes', (
    tester,
  ) async {
    final store = _storeConTablero();
    final poller = await makePoller(store);
    // TASK-34 (p5): mismo shell ShadApp del main.dart real (kit «Ve»).
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          // TASK-35 (p2): la cabecera de Inicio observa el tema (toggle).
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          // v19.4: los widgets de Inicio leen sus prefs (como la app).
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(child: RatesBoard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // v22.0: el hint de la sección Cotización baja el contenido y el lápiz
    // de la fila Manual quedó al borde del viewport — ensureVisible lo trae
    // a la vista antes del tap (misma conducta: el lápiz abre el editor).
    await tester.ensureVisible(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Lápiz de la fila Manual → editor inline con MoneyField.
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Tasa manual VES'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '42,5');
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Guardada y ACTIVADA al instante.
    expect(store.data.manualRates['ves-manual'], 42.5);
    expect(store.sourceFor(Currency.ves), 'ves-manual');
  });

  testWidgets('RateTile: precio + símbolo y estado sin definir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            children: <Widget>[
              RateTile(
                sourceId: 'ves-bcv',
                rate: 40.25,
                selected: true,
                onTap: noop,
              ),
              RateTile(
                sourceId: 'ves-manual',
                rate: 0,
                selected: false,
                onTap: noop,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Dólar BCV'), findsWidgets); // héroe + fila
    expect(find.text('Manual'), findsOneWidget);
    expect(find.text('40,2500'), findsOneWidget); // fmtRate: 4 decimales ≥ 1
    expect(find.text('—'), findsOneWidget); // manual sin definir
    expect(find.text('Fija tu tasa con el lápiz'), findsOneWidget);
  });
}
