// ─── v53 · Ronda de refinamiento: la sala honesta, la lista pulida y las
// cuentas de verdad ────────────────────────────────────────────────────────
// Tests de la red de seguridad de la ronda v53 (cada hallazgo con su test):
// · SALA: el botón «Unirme» reacciona al teclear (P0), la VÍA elegida manda
//   en el dial, el fallo vive en la cortina con «Reintentar», los pasos del
//   CREADOR por fin se ven, stopScan barre las avistadas, el error de
//   escucha tiene su canal propio y en Servidor no hay botón muerto.
// · LISTA: etiquetas flotantes en el editor, «Marcados» en el tope,
//   «Vaciar» confirma, chips con símbolo por divisa.
// · CONVERSOR: el par manual dice su nombre (no la clave cruda), la coma
//   respeta la selección y el punto USDT manual del promedio es visible.
// · CUENTAS: pasaporte alfanumérico, teléfono en vivo «0414-123 4567»,
//   RIF para J/G, la cuenta US sin ve-cismo y Brasil entero (CPF · agência).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/banks_ve.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/features/settings/settings_screen.dart'
    show accountSoftWarnings;
import 'package:valorave/features/lista/item_editor.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/features/room/create_screen.dart';
import 'package:valorave/features/room/join_screen.dart';
import 'package:valorave/features/room/room_screen.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';
import 'package:valorave/providers/app_state.dart' show ThemeController;
import 'package:valorave/features/rates/rate_sheet.dart' show kAvgPointIds;
import 'package:valorave/widgets/ui.dart' show VeBtn;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AppStore storeConRates({Map<String, double>? manualPairs}) {
    final s = AppStore.withData(
      AppData(
        settings: const Settings(onboarded: true),
        manualPairRates: manualPairs ?? const {},
      ),
    );
    s.setRateBoard(
      RateBoard(
        sources: {
          'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 12, 15)),
          'usdt-ves': RateEntry(rate: 41, updatedAt: DateTime(2026, 12, 15)),
        },
      ),
    );
    return s;
  }

  // ─────────────────────────────────────────────── SALA · join honesto ─────

  group('v53 · Sala · la unión se toca de verdad', () {
    testWidgets('P0: escribir nombre + código HABILITA «Unirme»', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: const JoinScreen()),
        ),
      );
      // El nombre nace pre-lleno («Comprador»): se BORRA para probar la
      // pista honesta de la pantalla.
      final nombre = find.byType(EditableText).first;
      await tester.enterText(nombre, '');
      await tester.pump();
      // Nada escrito: apagado con su pista honesta.
      var btn = tester.widget<VeBtn>(find.byType(VeBtn).last);
      expect(btn.enabled, isFalse, reason: 'sin datos no hay unirse');
      expect(find.text('Escribe tu nombre para continuar'), findsOneWidget);

      // El nombre SE TECLEA y el padre reacciona (el bug: onChanged no-op).
      await tester.enterText(nombre, 'Ana');
      await tester.pump();
      btn = tester.widget<VeBtn>(find.byType(VeBtn).last);
      expect(btn.enabled, isFalse, reason: 'falta el código');
      expect(find.text('Completa el código de 8 caracteres'), findsOneWidget);

      // Las 8 celdas: cada tecla reevalúa el estado (el listener del padre).
      final celdas = find.byType(EditableText).at(1);
      await tester.enterText(celdas, 'COMPRA12');
      await tester.pump();
      btn = tester.widget<VeBtn>(find.byType(VeBtn).last);
      expect(btn.enabled, isTrue, reason: 'v53: teclear habilita el botón');
      expect(find.text('Unirme por Cerca'), findsOneWidget);
    });

    testWidgets(
      'la VÍA elegida manda: «Unirme por Servidor» marca el dial por servidor',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        // Fase 4: la hoja de modos ofrece Cerca y Servidor — el override se
        // prueba con Servidor (necesita URL en prefs, patrón v65 GF-A2).
        SharedPreferences.setMockInitialValues({});
        final sp = await SharedPreferences.getInstance();
        await sp.setString('valorave.liveServerAddr', 'relay.test:3000');
        final store = AppStore.withData(const AppData());
        store.prefs = sp;
        final factoryCalls = <RoomMode>[];
        final room = RoomController(
          store,
          linkFactory: (m) {
            factoryCalls.add(m);
            return _FailDialLink();
          },
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appStoreProvider.overrideWith(
                (ref) => store,
                disposeNotifier: false,
              ),
              roomControllerProvider.overrideWith(
                (ref) => room,
                disposeNotifier: false,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const JoinScreen(),
            ),
          ),
        );
        // Cambia la vía por la hoja de modos.
        await tester.tap(find.byKey(const Key('join-mode-line')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Servidor').last);
        await tester.pumpAndSettle();
        expect(find.text('Unirme por Servidor'), findsOneWidget);

        // Escribe y conéctate: el dial sale por la VÍA elegida (antes
        // viajaba por el modo del QR/hub y el rótulo mentía).
        await tester.enterText(find.byType(EditableText).first, 'Ana');
        await tester.enterText(find.byType(EditableText).at(1), 'COMPRA12');
        await tester.pump();
        await tester.tap(find.text('Unirme por Servidor'));
        await tester.pump();
        expect(factoryCalls, isNotEmpty);
        expect(factoryCalls.last, RoomMode.servidor);
      },
    );

    testWidgets('el fallo vive EN la cortina: caja honesta con «Reintentar»', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
      final dialCalls = <int>[];
      final room = RoomController(
        store,
        linkFactory: (m) => _FailDialLink(onDial: dialCalls.add),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: const JoinScreen()),
        ),
      );
      await tester.enterText(find.byType(EditableText).first, 'Ana');
      await tester.enterText(find.byType(EditableText).at(1), 'COMPRA12');
      await tester.pump();
      await tester.tap(find.text('Unirme por Cerca'));
      await tester.pump();
      // La cortina del fallo: título, caja y el botón que era código muerto.
      expect(find.text('No se pudo conectar'), findsOneWidget);
      expect(find.textContaining('boom'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      // Reintentar dispara UN dial nuevo.
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(dialCalls, hasLength(2));
    });
  });

  // ───────────────────────────────── SALA · hub y escucha honesta ─────────

  group('v53 · Sala · el hub y la escucha', () {
    test('stopScan se lleva las salas avistadas (nada de muertos)', () async {
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      room.debugInjectAd({
        'via': 'nearby',
        'r': 'ROOM1',
        'name': 'Mercado',
        'host': 'Anita',
        'pub': true,
      });
      expect(room.foundRooms, hasLength(1));
      await room.stopScan();
      expect(
        room.foundRooms,
        isEmpty,
        reason: 'v53: la lista muere con la escucha',
      );
    });

    test('el error de ESCUCHA vive en su canal (no en el del join)', () {
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      room.debugInjectAd({'error': 'bluetooth_off'});
      expect(room.lastScanError, isNotNull);
      expect(
        room.lastError,
        isNull,
        reason: 'el hub ya no hereda errores ajenos',
      );
    });

    testWidgets('Servidor: sin botón muerto — la sección explica', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
      final room = RoomController(store);
      room.setMode(RoomMode.servidor);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: RoomScreen()),
        ),
      );
      final lobbyScroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('SALAS CERCANAS'),
        300,
        scrollable: lobbyScroll,
      );
      // Ni «Escuchar» ni su promesa: en Servidor la radio no existe.
      expect(
        find.descendant(
          of: find.byKey(const Key('lobby-cercanas')),
          matching: find.text('Escuchar'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lobby-cercanas')),
          matching: find.textContaining('no se anuncian'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'crear: los pasos del CREADOR por fin se ven («Generando el código»)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final store = AppStore.withData(const AppData());
        final room = RoomController(store, linkFactory: (m) => _HangHostLink());
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appStoreProvider.overrideWith(
                (ref) => store,
                disposeNotifier: false,
              ),
              roomControllerProvider.overrideWith(
                (ref) => room,
                disposeNotifier: false,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const CreateScreen(),
            ),
          ),
        );
        // El nombre basta para crear (la sala es opcional).
        await tester.enterText(find.byType(EditableText).first, 'Ana');
        await tester.pump();
        await tester.tap(find.text('Crear por Cerca'));
        await tester.pump();
        // Antes el adivino por longitud pintaba SIEMPRE los pasos del
        // invitado («Buscando al anfitrión» en pantalla de CREAR).
        expect(find.text('Generando el código'), findsOneWidget);
        expect(find.text('Abriendo el canal'), findsOneWidget);
        expect(find.text('Esperando invitados'), findsOneWidget);
        expect(find.text('Buscando al anfitrión'), findsNothing);
        // El startHost cuelga a propósito: cortar el guardián para que el
        // test muera sin timers pendientes (leave() desarma y limpia).
        await room.leave();
      },
    );
  });

  // ─────────────────────────────────────────── LISTA · editor y tope ──────

  group('v53 · Lista · etiquetas y tope', () {
    testWidgets('el editor de ítems: etiquetas flotantes que sobreviven', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = AppStore.withData(const AppData());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: TextButton(
                    onPressed: () => showItemEditorSheet(ctx, store: store),
                    child: const Text('abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      // El MISMO término de la captura: «Producto» (no «Nombre»).
      expect(find.text('Producto'), findsOneWidget);
      expect(find.text('Precio unitario'), findsOneWidget);
      expect(find.text('Código de barras'), findsOneWidget);
      // Teclea y la etiqueta SOBREVIVE (el requisito de v52, aquí también).
      final campo = find.byType(EditableText).first;
      await tester.enterText(campo, 'Café');
      await tester.pump();
      expect(find.text('Producto'), findsOneWidget);
      // Peso → el campo Contenido etiquetado. Los chips viven ABAJO en la
      // hoja: se sube el contenido primero (la hoja nace a media pantalla).
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Peso (g · kg)'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -220),
      );
      await tester.pumpAndSettle();
      expect(find.text('Contenido'), findsOneWidget);
    });

    testWidgets('el tope dice «Marcados» y sus chips hablan la divisa', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConRates();
      store.setBudget(100, 'VES');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => ThemeController(),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ListaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('TOPE DE GASTO DEL MES'),
        300,
        scrollable: scroll,
      );
      // Con tope fijado, el pulso del carrito se llama «Marcados» — no
      // «En lista» (que chocaba con el «N ítems» del héroe).
      expect(find.textContaining('Marcados: 0 ítems'), findsOneWidget);
      // Los montos rápidos usan el SÍMBOLO con cifras de la divisa.
      expect(find.text('500 Bs'), findsOneWidget);
      expect(find.text('1000 Bs'), findsOneWidget);
      expect(
        find.textContaining('VES)'),
        findsNothing,
        reason: 'el código ISO no es para gente',
      );
    });

    testWidgets('«Vaciar» CONFIRMA antes de desnudar la lista', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConRates();
      store.addToCart(
        const CartItem(
          id: 'x',
          name: 'Café',
          quantity: 1,
          price: 2,
          currency: 'USD',
        ),
      );
      store.addToCart(
        const CartItem(
          id: 'y',
          name: 'Pan',
          quantity: 2,
          price: 1,
          currency: 'USD',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => ThemeController(),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ListaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // v59: el tope de gasto ahora vive SOBRE la lista — «Vaciar» queda
      // más abajo; se hace visible con el scroll y un arrastre extra (la
      // barra inferior «Cerrar compra» tape el borde del viewport).
      await tester.scrollUntilVisible(
        find.text('Vaciar'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vaciar'));
      await tester.pumpAndSettle();
      // La confirmación: cuánto se pierde y una salida sin daño.
      expect(find.text('¿Vaciar la lista?'), findsOneWidget);
      expect(find.textContaining('Se quitan los 2 ítems'), findsOneWidget);
      await tester.tap(find.text('Conservar'));
      await tester.pumpAndSettle();
      expect(store.cart, hasLength(2), reason: 'conservar no borra nada');
      // Asegundo sí: la lista se vacía de verdad.
      await tester.scrollUntilVisible(
        find.text('Vaciar'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vaciar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Vaciar'));
      await tester.pumpAndSettle();
      expect(store.cart, isEmpty);
    });
  });

  // ─────────────────────────────────── CONVERSOR · par manual y coma ──────

  group('v53 · Conversor · el par manual con nombre', () {
    testWidgets('el selector dice «Manual VES/USD» y «tu tasa manual»', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final store = storeConRates(manualPairs: const {'VES/USD': 36.5});
      store.setConverterPair('ves', 'usd');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStoreProvider.overrideWith(
              (ref) => store,
              disposeNotifier: false,
            ),
            themeControllerProvider.overrideWith(
              (ref) => ThemeController(),
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: ConverterScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Antes la CLAVE cruda «VES/USD» hacía de nombre y la frescura
      // venía del tablero vivo («hace N h») sobre TU tasa fija. v59: el
      // nombre es «Manual del par» — dice QUÉ es, sin la clave técnica.
      expect(find.text('Manual del par'), findsOneWidget);
      expect(find.text('tu tasa manual'), findsOneWidget);
    });

    test('kAvgPointIds: el punto USDT manual existe (nada invisible)', () {
      expect(kAvgPointIds, contains('usdt-manual'));
      expect(kAvgPointIds, contains('ves-bcv'));
    });
  });

  // ─────────────────────────────────────────── CUENTAS · calibración ──────

  group('v53 · Cuentas · calibración de verdad', () {
    test('pasaporte: alfanumérico y sin degollar letras', () {
      expect(docDisplay('VE', 'P', 'va123456'), 'P-VA123456');
      expect(docDisplay('VE', 'P', ''), '');
    });

    test('RIF para J/G · «C.I» solo para cédulas', () {
      const j = PayAccount(
        id: 'j1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'J',
        docId: 'J123456789',
        phone: '04141234567',
      );
      final labels = j.dataLines.map((l) => l.$1).toList();
      expect(labels, contains('RIF'));
      expect(labels, isNot(contains('C.I')));
      const v = PayAccount(
        id: 'v1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'V',
        docId: 'V12345678',
        phone: '04141234567',
      );
      expect(v.dataLines.map((l) => l.$1), contains('C.I'));
    });

    test('US: la cuenta SIN «Corriente» heredado de Venezuela', () {
      const us = PayAccount(
        id: 'us1',
        kind: PayAccountKind.transferencia,
        bank: 'Chase',
        docId: '',
        country: 'US',
        routing: '021000021',
        number: '1234567890',
      );
      final labels = us.dataLines.map((l) => l.$1).toSet();
      expect(labels, contains('Cuenta'));
      expect(labels, isNot(contains('Cuenta Corriente')));
      expect(us.missingFields, isEmpty);
    });

    test('Brasil: catálogo, CPF legible, agência y campos que exige', () {
      expect(kBankCatalogs, contains('BR'));
      expect(kBankCatalogs['BR'], contains('Nubank'));
      expect(banksForCountry('br').first, isNotNull);

      expect(docDisplay('BR', 'CPF', '12345678901'), 'CPF 123.456.789-01');
      expect(
        docDisplay('BR', 'CNPJ', '12345678000190'),
        'CNPJ 12.345.678/0001-90',
      );

      const br = PayAccount(
        id: 'br1',
        kind: PayAccountKind.transferencia,
        bank: 'Nubank',
        country: 'BR',
        docType: 'CPF',
        docId: '12345678901',
        routing: '1234',
        number: '5678901',
      );
      expect(br.dataLines, [
        ('Banco', 'Nubank'),
        ('Agência', '1234'),
        ('Cuenta', '5678901'),
        ('CPF', 'CPF 123.456.789-01'),
      ]);
      expect(br.missingFields, isEmpty);
      // Sin agência no hay cuenta brasileña.
      const sinAg = PayAccount(
        id: 'br2',
        kind: PayAccountKind.transferencia,
        bank: 'Itaú',
        country: 'BR',
        docType: 'CPF',
        docId: '12345678901',
        number: '5678901',
      );
      expect(sinAg.missingFields, contains('la agência (4 o 5 dígitos)'));
      // El respaldo con country 'BR' ya no se remapea a VE.
      expect(
        PayAccount.tryParse({
          'id': 'br3',
          'kind': 'transferencia',
          'bank': 'C6 Bank',
          'country': 'BR',
          'docId': '12345678901',
          'number': '5678901',
          'routing': '1234',
        })?.country,
        'BR',
      );
    });

    test('avisos suaves: prefijo fijo y pasaporte sin mentiras', () {
      const fijo = PayAccount(
        id: 'f1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'V',
        docId: 'V12345678',
        phone: '02121234567',
      );
      final avisos = accountSoftWarnings(fijo);
      expect(
        avisos.join(' '),
        contains('no es de un móvil'),
        reason: 'v53: un fijo pasaba sin ninguna señal',
      );

      const pasaporte = PayAccount(
        id: 'p1',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'P',
        docId: 'VA123456',
        phone: '04141234567',
      );
      expect(
        accountSoftWarnings(pasaporte).join(' '),
        isNot(contains('la cédula tiene')),
        reason: 'el pasaporte es alfanumérico — no se le cuentan dígitos',
      );
    });
  });
}

/// Enlace que revienta en dial(): para la cortina del fallo con Reintentar.
class _FailDialLink implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  _FailDialLink({this.onDial});

  final void Function(int call)? onDial;
  int _calls = 0;

  @override
  final String modeId = 'cerca';

  @override
  RoomStatus status = RoomStatus.disconnected;

  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    _calls++;
    onDial?.call(_calls);
    throw Exception('boom');
  }

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {}

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {}

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {}

  @override
  Future<void> disconnect() async {}

  void dispose() {
    _events.close();
    _statuses.close();
  }
}

/// Enlace que cuelga en startHost(): la cortina de CREAR queda viva para
/// fotografiar los pasos del creador.
class _HangHostLink implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  @override
  final String modeId = 'cerca';

  @override
  RoomStatus status = RoomStatus.disconnected;

  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {}

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    // Cuelga: la cortina del «Preparando tu sala» queda arriba.
    await Completer<void>().future;
  }

  @override
  Future<void> send(String type, Map<String, dynamic> payload) async {}

  @override
  Future<void> sendTo(
    String id,
    String type,
    Map<String, dynamic> payload,
  ) async {}

  @override
  Future<void> disconnect() async {}

  void dispose() {
    _events.close();
    _statuses.close();
  }
}
