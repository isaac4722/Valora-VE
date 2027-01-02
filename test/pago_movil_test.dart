/// Tests de Cuentas y Pago Móvil (v23 → v30): modelo PayAccount por TIPO
/// (round-trip + tolerante + migración de respaldos viejos), store
/// (alta/borrado/tope con validación por tipo), merge de respaldo por id,
/// formato del mensaje de cobro es-VE (líneas del tipo), avisos suaves por
/// tipo (`accountSoftWarnings`) y la puerta del Conversor (botón solo con
/// destino VES + hoja con datos).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle, FontLoader, ByteData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/backup.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/core/currencies.dart';
import 'package:valorave/features/converter/enviar_calculo_sheet.dart'
    show cobroMessage;
import 'package:valorave/features/settings/settings_screen.dart'
    show CuentasPagoMovil, accountSoftWarnings;
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/core/banks_ve.dart';
import 'package:valorave/widgets/ui.dart';
import 'package:go_router/go_router.dart';
import 'package:valorave/features/settings/settings_screen.dart'
    show CuentasPagoMovil, SettingsScreen;
import 'package:valorave/widgets/app_router.dart';

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Fuentes REALES (patrón de widgets_test/gui_correcta): el fallback de
  // test mide cada glifo al ancho del fontSize y fabrica overflows falsos
  // en los chips expandidos del conversor — con Inter las medidas son las
  // del teléfono.
  final root = rootBundle;
  Future<void> una(String family, List<Future<ByteData>> assets) async {
    final loader = FontLoader(family);
    for (final a in assets) {
      loader.addFont(a);
    }
    await loader.load();
  }

  await una('Inter', [
    root.load('assets/fonts/Inter-Regular.ttf'),
    root.load('assets/fonts/Inter-Medium.ttf'),
    root.load('assets/fonts/Inter-SemiBold.ttf'),
    root.load('assets/fonts/Inter-Bold.ttf'),
  ]);
  await una('SpaceGrotesk', [
    root.load('assets/fonts/SpaceGrotesk-Medium.ttf'),
    root.load('assets/fonts/SpaceGrotesk-Bold.ttf'),
  ]);

  group('Modelo PayAccount (v30 · H-43: el tipo decide los datos)', () {
    test('round-trip toJson/tryParse completo (transferencia)', () {
      const a = PayAccount(
        id: 'a1',
        kind: PayAccountKind.transferencia,
        bank: 'Banesco',
        type: 'corriente',
        number: '01340000000000000000',
        docId: 'V12345678',
        phone: '04141234567',
      );
      final parsed = PayAccount.tryParse(Map<String, dynamic>.from(a.toJson()));
      expect(parsed, isNotNull);
      expect(parsed!.kind, PayAccountKind.transferencia);
      expect(parsed.bank, 'Banesco');
      expect(parsed.type, 'corriente');
      expect(parsed.typeLabel, 'Corriente');
      expect(parsed.number, '01340000000000000000');
      // R-30b: el teléfono puede existir en el modelo, pero la
      // transferencia JAMÁS lo renderiza.
      expect(parsed.dataLines.map((e) => e.$1).contains('Teléfono'), isFalse);
      expect(parsed.phone, '04141234567'); // sin pérdida de datos
    });

    test('tryParse tolerante: tipo raro cae a corriente; basura no entra', () {
      final parsed = PayAccount.tryParse(const {
        'id': 'x',
        'kind': 'transferencia',
        'bank': 'Mercantil',
        'type': 'otra cosa',
        'number': '0105...',
      });
      expect(parsed!.type, 'corriente');
      expect(
        PayAccount.tryParse({'id': '', 'kind': 'zelle', 'phone': 'a@b.com'}),
        isNull,
      );
    });

    test('migración de respaldos VIEJOS sin kind: con número → transferencia; '
        'sin número y con teléfono → pago móvil (sin pérdida de datos)', () {
      // Vieja cuenta completa: banco + tipo + número + CI + teléfono.
      final vieja = PayAccount.tryParse(const {
        'id': 'old1',
        'bank': 'Banesco',
        'type': 'ahorro',
        'number': '01340000000000000000',
        'docId': 'V12345678',
        'phone': '04141234567',
      });
      expect(vieja!.kind, PayAccountKind.transferencia);
      expect(vieja.type, 'ahorro');
      expect(vieja.number, '01340000000000000000');
      expect(vieja.docId, 'V12345678');
      expect(vieja.phone, '04141234567'); // sin pérdida de datos
      // Vieja cuenta de puro pago móvil: banco + teléfono, sin número.
      final viejaPm = PayAccount.tryParse(const {
        'id': 'old2',
        'bank': 'Mercantil',
        'phone': '04141234567',
      });
      expect(viejaPm!.kind, PayAccountKind.pagoMovil);
      expect(viejaPm.bank, 'Mercantil');
      expect(viejaPm.number, '');
      expect(viejaPm.phone, '04141234567');
    });

    test('AppData viejo sin accounts carga vacío + round-trip', () {
      final d = AppData.fromJson({'version': 1});
      expect(d.accounts, isEmpty);
      final d2 = AppData.fromJson(
        Map<String, dynamic>.from(
          AppData(
            accounts: const [
              PayAccount(
                id: 'z',
                kind: PayAccountKind.transferencia,
                bank: 'Banesco',
                type: 'ahorro',
                number: '123',
              ),
            ],
          ).toJson(),
        ),
      );
      expect(d2.accounts, hasLength(1));
      expect(d2.accounts.first.typeLabel, 'Ahorro');
    });
  });

  group('Store: cuentas', () {
    late Directory tmp;
    late AppStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('valorave_pm');
      store = AppStore();
      await store.hydrate(testDir: tmp.path);
    });

    tearDown(() async {
      await Hive.close();
      await tmp.delete(recursive: true);
    });

    test('addAccount acepta hasta 4 y removeAccount retira', () {
      for (var i = 0; i < 4; i++) {
        expect(
          store.addAccount(
            PayAccount(
              id: 'a$i',
              kind: PayAccountKind.pagoMovil,
              bank: 'Banco $i',
              docId: 'V12345678',
              phone: '0414123456$i',
            ),
          ),
          isTrue,
        );
      }
      expect(
        store.addAccount(
          PayAccount(
            id: 'a4',
            kind: PayAccountKind.pagoMovil,
            bank: 'Banco 4',
            docId: 'V12345678',
            phone: '04141234564',
          ),
        ),
        isFalse,
      );
      store.removeAccount('a2');
      expect(store.data.accounts, hasLength(3));
      expect(store.data.accounts.map((a) => a.id), isNot(contains('a2')));
    });
  });

  group('Merge de respaldo', () {
    test('accounts: unión por id, la del respaldo sobrevive', () {
      final local = AppData(
        accounts: const [
          PayAccount(
            id: 'keep',
            kind: PayAccountKind.transferencia,
            bank: 'Banesco',
            type: 'corriente',
            number: '1',
          ),
        ],
      );
      final incoming = AppData(
        accounts: const [
          PayAccount(
            id: 'keep',
            kind: PayAccountKind.transferencia,
            bank: 'LOCAL',
            type: 'corriente',
            number: '9',
          ),
          PayAccount(
            id: 'nueva',
            kind: PayAccountKind.transferencia,
            bank: 'Mercantil',
            type: 'ahorro',
            number: '2',
          ),
        ],
      );
      final res = mergeBackupData(local, incoming);
      expect(res.data.accounts, hasLength(2));
      expect(
        res.data.accounts.firstWhere((a) => a.id == 'keep').bank,
        'Banesco',
      );
      expect(
        res.data.accounts.firstWhere((a) => a.id == 'nueva').bank,
        'Mercantil',
      );
    });
  });

  group('Mensaje de cobro (v30: las líneas del tipo)', () {
    test('transferencia completa: Banco · Cuenta · Cédula (SIN Teléfono)', () {
      const a = PayAccount(
        id: 'a',
        kind: PayAccountKind.transferencia,
        bank: 'Banco de Venezuela (BDV)',
        type: 'corriente',
        number: '01020000000000000000',
        docId: 'V12345678',
        phone: '04141234567',
      );
      final msg = cobroMessage(1234.5, Currency.ves, a);
      // v29 (V-4): el símbolo va SIEMPRE tras el número.
      // v43 (HALLAZGOS A-5): el encabezado dice el TIPO del cobro.
      expect(msg, startsWith('Transferencia · 1.234,50 Bs'));
      expect(msg, isNot(contains('Bs 1.234,50')));
      // v50: banco con su id de la red bancaria y lectura facilitada.
      expect(msg, contains('Banco: Banco de Venezuela (BDV) · 0102'));
      expect(msg, contains('Cuenta corriente: 0102 0000 0000 0000 0000'));
      expect(msg, contains('C.I: V-12.345.678'));
      // R-30b: el teléfono del pago móvil NO se filtra a transferencias —
      // la línea no existe ni con el campo poblado.
      expect(msg, isNot(contains('Teléfono:')));
      // Sin fecha planificada: ninguna línea «Fecha:».
      expect(msg, isNot(contains('Fecha:')));
    });

    test('pago móvil: Banco · Cédula · Teléfono (SIN cuenta)', () {
      const a = PayAccount(
        id: 'a',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docId: 'V12345678',
        phone: '04141234567',
      );
      final msg = cobroMessage(100, Currency.ves, a);
      // v50: «Banesco · 0134» (nombre + código) y formatos legibles.
      expect(msg, contains('Banco: Banesco · 0134'));
      expect(msg, contains('C.I: V-12.345.678'));
      expect(msg, contains('Teléfono: 0414-123 4567'));
      expect(msg, isNot(contains('Cuenta')));
    });

    test('zelle: Titular · Zelle', () {
      const a = PayAccount(
        id: 'a',
        kind: PayAccountKind.zelle,
        holderName: 'María Pérez',
        phone: 'maria@correo.com',
      );
      final msg = cobroMessage(9.99, Currency.ves, a);
      expect(msg, contains('Titular: María Pérez'));
      expect(msg, contains('Zelle: maria@correo.com'));
      expect(msg, isNot(contains('Banco:')));
    });

    test('sin cédula (respaldo viejo): líneas ausentes, sin campos vacíos', () {
      const a = PayAccount(
        id: 'a',
        kind: PayAccountKind.transferencia,
        bank: 'Banesco',
        type: 'ahorro',
        number: '123',
      );
      final msg = cobroMessage(100, Currency.ves, a);
      expect(msg, contains('Cuenta ahorro: 123'));
      expect(msg, isNot(contains('C.I:')));
      expect(msg, isNot(contains('Teléfono:')));
    });

    test('v59 · sin «Mañana»: el cobro viaja limpio, sin línea de fecha', () {
      // v59 (orden del dueño): el modo «Mañana» del Conversor se retiró —
      // el mensaje ya no lleva «Fecha: DD/MM (mañana)».
      const a = PayAccount(
        id: 'a',
        kind: PayAccountKind.transferencia,
        bank: 'Banesco',
        type: 'corriente',
        number: '123',
      );
      final msg = cobroMessage(40, Currency.ves, a);
      expect(msg, startsWith('Transferencia · 40,00 Bs'));
      expect(msg, isNot(contains('Fecha:')));
      expect(msg, isNot(contains('mañana')));
    });
  });

  group('Validación dura por tipo (v30 · R-30c/R-30d)', () {
    late AppStore store;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      store = AppStore.withData(const AppData());
    });

    test(
      'R-30d: pago móvil exige banco AND cédula AND teléfono (los tres)',
      () {
        // Solo banco + teléfono (la validación vieja era banco O...):
        expect(
          store.addAccount(
            const PayAccount(
              id: 'pm1',
              kind: PayAccountKind.pagoMovil,
              bank: 'Banesco',
              phone: '04141234567',
            ),
          ),
          isFalse,
          reason: 'falta la cédula',
        );
        // Banco + cédula, sin teléfono:
        expect(
          store.addAccount(
            const PayAccount(
              id: 'pm2',
              kind: PayAccountKind.pagoMovil,
              bank: 'Banesco',
              docId: 'V12345678',
            ),
          ),
          isFalse,
          reason: 'falta el teléfono',
        );
        // Los tres: entra.
        expect(
          store.addAccount(
            const PayAccount(
              id: 'pm3',
              kind: PayAccountKind.pagoMovil,
              bank: 'Banesco',
              docId: 'V12345678',
              phone: '04141234567',
            ),
          ),
          isTrue,
        );
        expect(store.data.accounts, hasLength(1));
      },
    );

    test('mensajes por tipo: qué falta, campo por campo', () {
      const pm = PayAccount(
        id: 'x',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        phone: '0414',
      );
      // v50: el documento pide TIPO y número (lo que exige la operación).
      expect(pm.missingFields, ['el tipo y número de documento']);
      const tr = PayAccount(
        id: 'x',
        kind: PayAccountKind.transferencia,
        bank: 'Banesco',
        type: 'corriente',
      );
      expect(tr.missingFields, [
        'el número de cuenta',
        'el tipo y número de documento',
      ]);
      const ze = PayAccount(id: 'x', kind: PayAccountKind.zelle);
      expect(ze.missingFields, [
        'el titular',
        'el correo o teléfono de EE. UU.',
      ]);
    });
  });

  group('Avisos suaves por tipo (accountSoftWarnings, v30)', () {
    PayAccount pm({String docId = 'V12345678', String phone = '04141234567'}) =>
        PayAccount(
          id: 'a',
          kind: PayAccountKind.pagoMovil,
          bank: 'Banesco',
          docId: docId,
          phone: phone,
        );

    PayAccount tr({
      String number = '00000000000000000000',
      String docId = 'V12345678',
    }) => PayAccount(
      id: 'a',
      kind: PayAccountKind.transferencia,
      bank: 'Banesco',
      type: 'corriente',
      number: number,
      docId: docId,
    );

    PayAccount zelle(String contact) => PayAccount(
      id: 'a',
      kind: PayAccountKind.zelle,
      holderName: 'María Pérez',
      phone: contact,
    );

    test('todo bien → sin avisos (cada tipo con sus campos sanos)', () {
      expect(accountSoftWarnings(pm()), isEmpty);
      expect(accountSoftWarnings(tr()), isEmpty);
      expect(accountSoftWarnings(zelle('maria@correo.com')), isEmpty);
      expect(accountSoftWarnings(zelle('+1 555 123 4567')), isEmpty);
    });

    test('cuenta corta · CI corto · teléfono corto → un aviso por campo', () {
      final avisosPm = accountSoftWarnings(pm(docId: 'V123', phone: '0414'));
      expect(avisosPm, hasLength(2));
      expect(avisosPm[0], contains('no entre 5 y 9'));
      expect(avisosPm[1], contains('no 11'));
      final avisosTr = accountSoftWarnings(tr(number: '123'));
      expect(avisosTr, hasLength(1));
      expect(avisosTr.single, contains('no 20'));
    });

    test('Zelle: correo sin dominio o teléfono raro avisa (suave)', () {
      expect(
        accountSoftWarnings(zelle('maria@correo')),
        everyElement(contains('correo')),
      );
      // 12 dígitos no es un teléfono US (10 local · 11 con el +1).
      final avisos = accountSoftWarnings(zelle('041412345678'));
      expect(avisos, hasLength(1));
      expect(avisos.single, contains('no 10'));
    });

    test(
      'CI: la letra no cuenta; 5 y 9 dígitos son válidos; vacío no avisa',
      () {
        expect(accountSoftWarnings(pm(docId: 'V12345')), isEmpty);
        expect(accountSoftWarnings(pm(docId: 'E123456789')), isEmpty);
        expect(accountSoftWarnings(pm(docId: '', phone: '')), isEmpty);
      },
    );

    test('espacios y guiones no cuentan como dígitos (teléfono 10 avisa)', () {
      final avisos = accountSoftWarnings(pm(phone: '0414 123 45'));
      expect(avisos, hasLength(1));
      expect(avisos.single, contains('no 11'));
    });
  });

  group('Alta de cuenta (v30 · H-43: el tipo decide los campos)', () {
    late AppStore store;

    // Como pumpConverter: la sección usa componentes Ve que leen el tema
    // shadcn — el harness replica el ShadApp.custom de la app. Superficie
    // de teléfono real (390×844) como la puerta del Conversor.
    Future<void> pumpCuentas(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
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
            home: const Scaffold(
              body: SingleChildScrollView(child: CuentasPagoMovil()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'R-30c: pago móvil sin cédula ni teléfono → snackbar dice QUÉ falta '
      'y la cuenta NO se guarda',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        store = AppStore.withData(
          AppData(settings: const Settings(onboarded: true)),
        );
        await pumpCuentas(tester);

        await tester.tap(find.text('Agregar cuenta'));
        await tester.pumpAndSettle();
        // El alta nace en Pago Móvil (el picker de 44 px manda primero).
        expect(find.text('Pago Móvil'), findsOneWidget);
        expect(find.text('Transferencia'), findsOneWidget);
        expect(find.text('Zelle'), findsOneWidget);
        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // El snackbar dice qué falta por tipo (banco viene por defecto)...
        expect(
          find.textContaining('Falta el tipo y número de documento'),
          findsOneWidget,
        );
        expect(find.textContaining('falta el teléfono'), findsOneWidget);
        // ...y nada se guardó (el AND de R-30d manda).
        expect(store.data.accounts, isEmpty);
      },
    );

    testWidgets('R-30b: la transferencia no pide (ni guarda) teléfono', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
      );
      await pumpCuentas(tester);

      await tester.tap(find.text('Agregar cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transferencia'));
      await tester.pumpAndSettle();
      // La hoja muestra SOLO los campos del tipo: sin «TELÉFONO» (R-30b).
      expect(find.text('TELÉFONO'), findsNothing);
      expect(find.text('NÚMERO DE CUENTA'), findsOneWidget);
      expect(find.text('DOCUMENTO'), findsOneWidget);
      // Rellena banco (por defecto) + número + documento y guarda.
      await tester.enterText(
        find.byType(EditableText).at(1),
        '01341234567890123456',
      );
      await tester.enterText(find.byType(EditableText).at(2), 'V12345678');
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(store.data.accounts, hasLength(1));
      expect(store.data.accounts.single.kind, PayAccountKind.transferencia);
      // El campo cruzado (teléfono) jamás se filtra al guardar.
      expect(store.data.accounts.single.phone, isEmpty);
    });

    testWidgets(
      'CI corto: aviso suave en el snackbar y la cuenta se guarda igual',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        store = AppStore.withData(
          AppData(settings: const Settings(onboarded: true)),
        );
        await pumpCuentas(tester);

        await tester.tap(find.text('Agregar cuenta'));
        await tester.pumpAndSettle();
        // Pago móvil: nombre(0) · cédula(1) · teléfono(2) — el banco vive
        // en AppDropdown (sin EditableText).
        await tester.enterText(find.byType(EditableText).at(1), 'V123');
        await tester.enterText(find.byType(EditableText).at(2), '0414');
        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Avisos suaves en el snackbar (uno por campo raro)...
        expect(find.textContaining('no entre 5 y 9'), findsOneWidget);
        expect(find.textContaining('no 11'), findsOneWidget);
        // ...y la cuenta quedó guardada igual (jamás bloqueo).
        expect(store.data.accounts, hasLength(1));
        expect(store.data.accounts.single.docId, 'V123');
      },
    );

    testWidgets('datos completos: sin snackbar, guarda silencioso', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
      );
      await pumpCuentas(tester);

      await tester.tap(find.text('Agregar cuenta'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).at(1), 'V12345678');
      await tester.enterText(find.byType(EditableText).at(2), '04141234567');
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('Ojo:'), findsNothing);
      expect(store.data.accounts, hasLength(1));
      // La fila renderiza las líneas del tipo (banco · C.I · teléfono) con
      // los formatos legibles de la v50.
      expect(find.textContaining('C.I: V-12.345.678'), findsOneWidget);
      expect(find.textContaining('Teléfono: 0414-123 4567'), findsOneWidget);
    });
  });

  group('P1 · Conversor: puerta «Enviar cálculo» (todos los países)', () {
    late AppStore store;
    late RatesPoller poller;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
      );
      poller = RatesPoller(store, NotificationsService(), AlertEngine(prefs));
    });

    Future<void> pumpConverter(WidgetTester tester) async {
      // v23.2: superficie de teléfono real (390×844) — el botón y el piso
      // de teclado conviven sin pantallas gigantes.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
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
            ratesPollerProvider.overrideWith(
              (ref) => poller,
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
    }

    /// Abre la hoja y activa «Incluir ficha de cuenta» (P1: el selector
    /// de contenido nace en Solo cálculo).
    Future<void> abrirConFicha(WidgetTester tester) async {
      await tester.tap(find.text('Enviar cálculo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Incluir ficha de cuenta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    /// El cuerpo de la hoja scrollea: la tarjeta de cuenta y la vista
    /// previa viven bajo el pliegue — se baja hasta ellas antes de leer.
    /// (.first: el mismo texto vive en la tarjeta Y en la vista previa).
    Future<void> bajarEnHoja(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(
        finder.first,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump();
    }

    testWidgets('con destino VES: la hoja arma el cobro con la ficha', (
      tester,
    ) async {
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
          },
        ),
      );
      store.setConverterPair('usd', 'ves');
      store.addAccount(
        const PayAccount(
          id: 'a1',
          kind: PayAccountKind.transferencia,
          bank: 'Banesco',
          type: 'corriente',
          number: '01341234567890123456',
          docId: 'V12345678',
        ),
      );
      await pumpConverter(tester);
      // P1: UNA puerta para cualquier par — junto al botón de copiar.
      expect(find.text('Enviar cálculo'), findsOneWidget);
      await abrirConFicha(tester);
      // Descriptor fijo y honesto arriba (P1).
      expect(
        find.textContaining('ValoraVE no envía ni recibe dinero'),
        findsOneWidget,
      );
      // Selector de contenido y botones finales claros.
      expect(find.text('Solo cálculo'), findsOneWidget);
      expect(find.text('Enviar'), findsOneWidget);
      expect(find.text('Copiar'), findsOneWidget);
      // El RIEL local vive DENTRO de la tarjeta de cuenta (Transferencia)
      // y el mensaje del cobro con las líneas del tipo.
      await bajarEnHoja(tester, find.text('Transferencia'));
      expect(find.text('Transferencia'), findsOneWidget);
      expect(
        find.textContaining('Cuenta corriente: 0134 1234 5678 9012 3456'),
        // La línea vive en la TARJETA y en la vista previa del mensaje.
        findsWidgets,
      );
      // R-30b: la transferencia no renderiza «Teléfono» en el cobro.
      expect(find.textContaining('Teléfono:'), findsNothing);
      await bajarEnHoja(
        tester,
        find.textContaining('Transferencia · 40,00 Bs'),
      );
      expect(find.textContaining('Transferencia · 40,00 Bs'), findsOneWidget);
    });

    testWidgets('v29 · con ORIGEN VES: el chip from cobra el MONTO ESCRITO', (
      tester,
    ) async {
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
          },
        ),
      );
      // Par VES → USD: el bolívar entra por el ORIGEN — la ficha VES cobra
      // el monto escrito en Bs (no el resultado en USD).
      store.setConverterPair('ves', 'usd');
      store.addAccount(
        const PayAccount(
          id: 'a1',
          kind: PayAccountKind.pagoMovil,
          bank: 'Banesco',
          docId: 'V12345678',
          phone: '04141234567',
        ),
      );
      await pumpConverter(tester);
      // Escribir 40 Bs arriba (teclado único: ⌫ largo limpia la cortesía
      // «1» y se teclea el monto).
      Finder tecla(String k) =>
          find.descendant(of: find.byType(VeKeypad), matching: find.text(k));
      await tester.longPress(tecla('⌫'));
      await tester.pump();
      for (final k in ['4', '0']) {
        await tester.tap(tecla(k));
        await tester.pump();
      }
      await abrirConFicha(tester);
      // El chip por defecto es la MONEDA DEL RESULTADO (USD — sin cuentas
      // VE ahí): se conmuta al lado VES y el cobro toma los 40 Bs escritos.
      expect(find.textContaining('Sin cuentas en USD'), findsOneWidget);
      await tester.tap(find.textContaining('VES ·'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await bajarEnHoja(tester, find.text('Pago Móvil'));
      expect(find.text('Pago Móvil'), findsOneWidget);
      expect(find.textContaining('Teléfono: 0414-123 4567'), findsWidgets);
      await bajarEnHoja(
        tester,
        find.textContaining('Pago Móvil · 40,00 Bs'),
      );
      expect(find.textContaining('Pago Móvil · 40,00 Bs'), findsOneWidget);
    });

    testWidgets('v59 · sin «Mañana»: el cobro usa la tasa de hoy, sin fecha', (
      tester,
    ) async {
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
          },
        ),
      );
      store.setConverterPair('usd', 'ves');
      store.addAccount(
        const PayAccount(
          id: 'a1',
          kind: PayAccountKind.transferencia,
          bank: 'Banesco',
          type: 'corriente',
          number: '01341234567890123456',
          docId: 'V12345678',
        ),
      );
      await pumpConverter(tester);
      // v59: el segmento «Mañana» YA NO EXISTE — la fecha de la tasa es
      // Ayer · Hoy · Fecha.
      expect(find.text('Mañana'), findsNothing);
      expect(find.text('Ayer'), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);
      expect(find.text('Fecha'), findsOneWidget);
      // El cobro con la tasa viva de hoy viaja limpio, sin línea de fecha.
      await abrirConFicha(tester);
      await bajarEnHoja(
        tester,
        find.textContaining('Transferencia · 40,00 Bs'),
      );
      expect(find.textContaining('Transferencia · 40,00 Bs'), findsOneWidget);
      expect(find.textContaining('(mañana)'), findsNothing);
      expect(find.textContaining('Fecha:'), findsNothing);
    });

    testWidgets('sin VES en el par: la puerta EXISTE (USD→COP · unificación)', (
      tester,
    ) async {
      store.setRateBoard(
        RateBoard(
          sources: {
            'cop-trm': RateEntry(rate: 4000, updatedAt: DateTime(2026, 9, 17)),
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
          },
        ),
      );
      store.setConverterPair('usd', 'cop');
      await pumpConverter(tester);
      // P1: la puerta no es exclusiva del par con Bs — el mismo botón para
      // CUALQUIER par (la ficha de cuenta llega por la moneda del par).
      expect(find.text('Enviar cálculo'), findsOneWidget);
      expect(find.text('Pago Móvil'), findsNothing);
    });

    testWidgets('sin cuentas: estado vacío con «Agregar cuenta en VES»', (
      tester,
    ) async {
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
          },
        ),
      );
      store.setConverterPair('usd', 'ves');
      await pumpConverter(tester);
      await abrirConFicha(tester);
      expect(find.textContaining('Sin cuentas en VES'), findsOneWidget);
      expect(find.text('Agregar cuenta en VES'), findsOneWidget);
    });
  });

  group('v43 · pares manuales en el respaldo y país de la cuenta', () {
    test('merge conserva los pares manuales LOCALES (no borra)', () {
      final local = AppData(manualPairRates: const {'COP/VES': 0.25});
      final incoming = AppData();
      final res = mergeBackupData(local, incoming);
      expect(res.data.manualPairRates, {'COP/VES': 0.25});
    });

    test('round-trip del respaldo conserva manualPairRates', () {
      final incoming = AppData(manualPairRates: const {'COP/VES': 0.25});
      final raw = exportBackupJson(incoming);
      final map = const JsonDecoder().convert(raw) as Map;
      final restored = AppData.fromJson(
        Map<String, dynamic>.from(map['data'] as Map),
      );
      expect(restored.manualPairRates, {'COP/VES': 0.25});
    });

    test('transferencia US no exige cédula; CO sí', () {
      const us = PayAccount(
        id: 'us1',
        kind: PayAccountKind.transferencia,
        bank: 'Chase',
        number: '000123456789',
        routing: '021000021',
        country: 'US',
      );
      expect(us.missingFields, isEmpty);
      const co = PayAccount(
        id: 'co1',
        kind: PayAccountKind.transferencia,
        bank: 'Bancolombia',
        number: '00012345678901234567',
        country: 'CO',
      );
      expect(co.missingFields, contains('el tipo y número de documento'));
    });

    test('tryParse clampea países desconocidos a VE', () {
      final a = PayAccount.tryParse({
        'id': 'x1',
        'kind': 'transferencia',
        'bank': 'Bancolombia',
        'number': '00012345678901234567',
        'country': 'XX',
      });
      expect(a?.country, 'VE');
    });
  });

  // ── Migrado de v27_test.dart (ronda v27 · Fase 4) ──
  group('Cuentas de cobro (v27)', () {
    test('alias y cuenta principal viajan en el JSON', () {
      const a = PayAccount(
        id: 'a1',
        kind: PayAccountKind.transferencia,
        bank: 'Banesco',
        type: 'ahorro',
        number: '0134',
        docId: 'V12345678',
        label: 'Principal',
        holderName: 'María Pérez',
        isDefault: true,
      );
      final parsed = PayAccount.tryParse(Map<String, dynamic>.from(a.toJson()));
      expect(parsed!.label, 'Principal');
      expect(parsed.isDefault, isTrue);
      expect(parsed.displayLabel, 'Principal');
      expect(parsed.holderName, 'María Pérez');
      expect(parsed.typeLabel, 'Ahorro');
    });

    test(
      'la primera cuenta es principal; setDefaultAccount mueve la estrella',
      () {
        final store = AppStore.withData(const AppData());
        store.addAccount(
          const PayAccount(
            id: 'a',
            kind: PayAccountKind.transferencia,
            bank: 'Banesco',
            type: 'corriente',
            number: '1',
            docId: 'V12345678',
          ),
        );
        store.addAccount(
          const PayAccount(
            id: 'b',
            kind: PayAccountKind.transferencia,
            bank: 'Mercantil',
            type: 'ahorro',
            number: '2',
            docId: 'V12345678',
          ),
        );
        expect(store.defaultAccount?.id, 'a');
        store.setDefaultAccount('b');
        expect(store.defaultAccount?.id, 'b');
        expect(store.data.accounts.first.isDefault, isFalse);
      },
    );

    test('borrar la principal promueve a la primera que queda', () {
      final store = AppStore.withData(const AppData());
      store.addAccount(
        const PayAccount(
          id: 'a',
          kind: PayAccountKind.transferencia,
          bank: 'Banesco',
          type: 'corriente',
          number: '1',
          docId: 'V12345678',
        ),
      );
      store.addAccount(
        const PayAccount(
          id: 'b',
          kind: PayAccountKind.transferencia,
          bank: 'Mercantil',
          type: 'ahorro',
          number: '2',
          docId: 'V12345678',
        ),
      );
      store.removeAccount('a');
      expect(store.defaultAccount?.id, 'b');
      expect(store.defaultAccount?.isDefault, isTrue);
    });
  });

  group('Insignias de banco', () {
    test('27 bancos con asset real y color de respaldo', () {
      expect(kVkBanks.length, 27);
      expect(kBankBadgeAssets.length, 27);
      expect(kBankBadgeColors.length, 27);
      for (final b in kVkBanks) {
        expect(kBankBadgeAssets[b], isNotNull, reason: b);
        expect(kBankBadgeAssets[b], startsWith('assets/banks/'));
        expect(kBankBadgeColors[b], greaterThan(0xFF000000));
      }
    });

    test('iniciales de respaldo sin depender del PNG', () {
      expect(bankInitials('Banesco'), 'BAN');
      expect(bankInitials('Banco de Venezuela (BDV)'), 'BV');
      expect(bankInitials('BFC Banco Fondo Común'), 'BFC');
    });
  });

  // ── Migrado de v30_test.dart (ronda v30 · Fase 4) ──
  TestWidgetsFlutterBinding.ensureInitialized();

  // Fuentes REALES (patrón v29): el fallback mide glifos al ancho del
  // fontSize y fabrica overflows falsos.
  final rootV30 = rootBundle;
  Future<void> unaV30(String family, List<Future<ByteData>> assets) async {
    final loader = FontLoader(family);
    for (final a in assets) {
      loader.addFont(a);
    }
    await loader.load();
  }

  await unaV30('Inter', [
    rootV30.load('assets/fonts/Inter-Regular.ttf'),
    rootV30.load('assets/fonts/Inter-Medium.ttf'),
    rootV30.load('assets/fonts/Inter-SemiBold.ttf'),
    rootV30.load('assets/fonts/Inter-Bold.ttf'),
  ]);
  await unaV30('SpaceGrotesk', [
    rootV30.load('assets/fonts/SpaceGrotesk-Medium.ttf'),
    rootV30.load('assets/fonts/SpaceGrotesk-Bold.ttf'),
  ]);

  group('H-43 · modelo por tipo: dataLines es la única fuente', () {
    test('Pago Móvil: Banco(código) · C.I · Teléfono (v50, sin cuenta)', () {
      const a = PayAccount(
        id: 'pm',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'V',
        docId: 'V12345678',
        phone: '04141234567',
      );
      // v50: el banco viaja con su id de la red bancaria y los datos con
      // su formato legible («Banesco · 0134» · «V-12.345.678» ·
      // «0414-123 4567») — lo que pide la operación de verdad.
      expect(a.dataLines, [
        ('Banco', 'Banesco · 0134'),
        ('C.I', 'V-12.345.678'),
        ('Teléfono', '0414-123 4567'),
      ]);
      expect(a.currency, 'VES');
      expect(a.railLabel, 'Pago Móvil');
      expect(a.displayLabel, 'Banesco · Pago Móvil');
      expect(a.missingFields, isEmpty);
    });

    test('v50 · Pago Móvil con concepto opcional lo pinta al final', () {
      const a = PayAccount(
        id: 'pmc',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'E',
        docId: 'E12345678',
        phone: '04121234567',
        concept: 'Compra #1023',
      );
      expect(a.dataLines.last, (
        'Concepto',
        'Compra #1023',
      ), reason: 'el concepto OPCIONAL viaja con el cobro si existe');
    });

    test(
      'Transferencia: Banco(código) · Cuenta · C.I (R-30b: sin Teléfono)',
      () {
        const a = PayAccount(
          id: 'tr',
          kind: PayAccountKind.transferencia,
          bank: 'Mercantil',
          type: 'ahorro',
          number: '01050000000000000000',
          docType: 'E',
          docId: 'E12345678',
          phone: '04141234567', // exista o no: jamás se renderiza
        );
        // v50: cuenta de 20 dígitos agrupada de 4 en 4 para leerla entera.
        expect(a.dataLines, [
          ('Banco', 'Mercantil · 0105'),
          ('Cuenta ahorro', '0105 0000 0000 0000 0000'),
          ('C.I', 'E-12.345.678'),
        ]);
        expect(a.currency, 'VES');
        expect(a.railLabel, 'Transferencia');
        expect(a.displayLabel, 'Mercantil · Ahorro');
      },
    );

    test('Zelle: Titular · Zelle (moneda USD, riel Zelle)', () {
      const a = PayAccount(
        id: 'ze',
        kind: PayAccountKind.zelle,
        country: 'US',
        holderName: 'María Pérez',
        phone: 'maria@correo.com',
      );
      expect(a.dataLines, [
        ('Titular', 'María Pérez'),
        ('Zelle', 'maria@correo.com'),
      ]);
      expect(a.currency, 'USD');
      expect(a.railLabel, 'Zelle');
      expect(a.displayLabel, 'Zelle · María Pérez');
    });
  });

  group(
    'H-43 · migración de respaldos viejos (única vía: Hive y respaldo)',
    () {
      test(
        'sin kind: con número → transferencia; con teléfono → pago móvil',
        () {
          // JSON crudo del respaldo viejo (v23-v29): sin «kind».
          final viejaConNumero = PayAccount.tryParse(const {
            'id': 'old1',
            'bank': 'Banesco',
            'type': 'corriente',
            'number': '01340000000000000000',
            'docId': 'V12345678',
            'phone': '04141234567',
            'holderName': 'María Pérez',
            'label': 'Principal',
            'isDefault': true,
          });
          expect(viejaConNumero!.kind, PayAccountKind.transferencia);
          // Sin pérdida de datos: TODO el JSON viejo sobrevive.
          expect(viejaConNumero.label, 'Principal');
          expect(viejaConNumero.holderName, 'María Pérez');
          expect(viejaConNumero.docId, 'V12345678');
          expect(viejaConNumero.phone, '04141234567');
          expect(viejaConNumero.isDefault, isTrue);

          final viejaSinNumero = PayAccount.tryParse(const {
            'id': 'old2',
            'bank': 'Mercantil',
            'phone': '04141234567',
          });
          expect(viejaSinNumero!.kind, PayAccountKind.pagoMovil);
          expect(viejaSinNumero.number, '');

          // Round-trip: el JSON migrado lleva kind (estable en adelante).
          final again = PayAccount.tryParse(
            Map<String, dynamic>.from(viejaSinNumero.toJson()),
          );
          expect(again!.kind, PayAccountKind.pagoMovil);
        },
      );
    },
  );

  group('H-43 · R-30d: pago móvil valida banco AND cédula AND teléfono', () {
    test('addAccount rechaza cualquier combinación incompleta del tipo', () {
      final store = AppStore.withData(const AppData());
      // Banco + teléfono (la validación vieja era «banco O teléfono»):
      expect(
        store.addAccount(
          const PayAccount(
            id: '1',
            kind: PayAccountKind.pagoMovil,
            bank: 'Banesco',
            phone: '04141234567',
          ),
        ),
        isFalse,
      );
      // Banco + cédula, sin teléfono:
      expect(
        store.addAccount(
          const PayAccount(
            id: '2',
            kind: PayAccountKind.pagoMovil,
            bank: 'Banesco',
            docId: 'V12345678',
          ),
        ),
        isFalse,
      );
      // Cédula + teléfono, sin banco:
      expect(
        store.addAccount(
          const PayAccount(
            id: '3',
            kind: PayAccountKind.pagoMovil,
            docId: 'V12345678',
            phone: '04141234567',
          ),
        ),
        isFalse,
      );
      // Los TRES: entra.
      expect(
        store.addAccount(
          const PayAccount(
            id: '4',
            kind: PayAccountKind.pagoMovil,
            bank: 'Banesco',
            docId: 'V12345678',
            phone: '04141234567',
          ),
        ),
        isTrue,
      );
      expect(store.data.accounts, hasLength(1));
    });
  });

  group('H-43 · mensajes por tipo (dataLines en el cobro)', () {
    test('pago móvil y zelle: el mensaje lleva SOLO las líneas del tipo', () {
      const pm = PayAccount(
        id: 'pm',
        kind: PayAccountKind.pagoMovil,
        bank: 'BDV',
        docId: 'V12345678',
        phone: '04141234567',
      );
      final msgPm = cobroMessage(915.38, Currency.ves, pm);
      expect(msgPm, startsWith('Pago Móvil · 915,38 Bs'));
      // v50: BDV no tiene código verificado en la red → solo el nombre.
      expect(msgPm, contains('Banco: BDV'));
      expect(msgPm, contains('C.I: V-12.345.678'));
      expect(msgPm, contains('Teléfono: 0414-123 4567'));
      expect(msgPm, isNot(contains('Cuenta')));

      const ze = PayAccount(
        id: 'ze',
        kind: PayAccountKind.zelle,
        holderName: 'María Pérez',
        phone: 'maria@correo.com',
      );
      final msgZe = cobroMessage(9.99, Currency.usd, ze);
      expect(msgZe, contains('Titular: María Pérez'));
      expect(msgZe, contains('Zelle: maria@correo.com'));
      expect(msgZe, isNot(contains('Banco:')));
    });
  });

  group('P1 · la hoja filtra por MONEDA (chips from | to — sin prioridad VES)', () {
    late AppStore store;
    late RatesPoller poller;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
      );
      poller = RatesPoller(store, NotificationsService(), AlertEngine(prefs));
    });

    Future<void> pumpConverter(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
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
            ratesPollerProvider.overrideWith(
              (ref) => poller,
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
    }

    Future<void> abrirConFicha(WidgetTester tester) async {
      await tester.tap(find.text('Enviar cálculo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Incluir ficha de cuenta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    /// El cuerpo de la hoja scrollea: la tarjeta de cuenta y la vista
    /// previa viven bajo el pliegue — se baja hasta ellas antes de leer.
    /// (.first: el mismo texto vive en la tarjeta Y en la vista previa).
    Future<void> bajarEnHoja(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(
        finder.first,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump();
    }

    testWidgets(
      'solo Zelle: el chip USD arma el cobro; el chip VES invita a agregar',
      (tester) async {
        store.setRateBoard(
          RateBoard(
            sources: {
              'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
            },
          ),
        );
        store.setConverterPair('usd', 'ves');
        store.addAccount(
          const PayAccount(
            id: 'z1',
            kind: PayAccountKind.zelle,
            country: 'US',
            holderName: 'María Pérez',
            phone: 'maria@correo.com',
          ),
        );
        await pumpConverter(tester);
        await abrirConFicha(tester);
        // El chip por defecto es el RESULTADO (VES): sin cuentas VE →
        // estado vacío honesto con su destino único (/cuentas).
        expect(find.textContaining('Sin cuentas en VES'), findsOneWidget);
        expect(find.textContaining('Zelle: maria'), findsNothing);
        // El chip USD trae al Zelle: el riel viaja dentro de su tarjeta.
        await tester.tap(find.textContaining('USD ·'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await bajarEnHoja(tester, find.text('Zelle'));
        expect(find.text('Zelle'), findsOneWidget);
        expect(find.textContaining('Zelle: maria@correo.com'), findsWidgets);
        expect(find.textContaining('Titular: María Pérez'), findsWidgets);
      },
    );

    testWidgets('mixtas: solo las cuentas de la MONEDA del chip', (
      tester,
    ) async {
      store.setRateBoard(
        RateBoard(
          sources: {
            'ves-bcv': RateEntry(rate: 40, updatedAt: DateTime(2026, 9, 17)),
          },
        ),
      );
      store.setConverterPair('usd', 'ves');
      store.addAccount(
        const PayAccount(
          id: 'z1',
          kind: PayAccountKind.zelle,
          country: 'US',
          holderName: 'María Pérez',
          phone: 'maria@correo.com',
          isDefault: true,
        ),
      );
      store.addAccount(
        const PayAccount(
          id: 'pm1',
          kind: PayAccountKind.pagoMovil,
          bank: 'Banesco',
          docId: 'V12345678',
          phone: '04141234567',
        ),
      );
      await pumpConverter(tester);
      await abrirConFicha(tester);
      // El Zelle (aunque sea la principal) NO entra al chip VES: la hoja
      // arma el cobro con el pago móvil en Bs.
      expect(find.textContaining('Zelle'), findsNothing);
      // v50: el teléfono viaja con su formato legible.
      await bajarEnHoja(
        tester,
        find.textContaining('Teléfono: 0414-123 4567'),
      );
      expect(find.textContaining('Teléfono: 0414-123 4567'), findsWidgets);
      expect(find.textContaining('Pago Móvil · 40,00 Bs'), findsOneWidget);
      // El chip USD lo trae de vuelta (cuentas de esa moneda).
      await tester.tap(find.textContaining('USD ·'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await bajarEnHoja(tester, find.text('Zelle'));
      expect(find.text('Zelle'), findsOneWidget);
      expect(find.textContaining('Pago Móvil · 40,00 Bs'), findsNothing);
    });
  });

  group('P1 · moneda y riel local de la cuenta (PayAccount)', () {
    test('currency: el país decide la moneda del cobro', () {
      const ve = PayAccount(id: 've', kind: PayAccountKind.pagoMovil);
      const co = PayAccount(
        id: 'co',
        kind: PayAccountKind.transferencia,
        country: 'CO',
      );
      const mx = PayAccount(
        id: 'mx',
        kind: PayAccountKind.transferencia,
        country: 'MX',
      );
      const us = PayAccount(
        id: 'us',
        kind: PayAccountKind.zelle,
        country: 'US',
      );
      const br = PayAccount(
        id: 'br',
        kind: PayAccountKind.transferencia,
        country: 'BR',
      );
      expect(ve.currency, 'VES');
      expect(co.currency, 'COP');
      expect(mx.currency, 'MXN');
      expect(us.currency, 'USD');
      expect(br.currency, 'BRL');
    });

    test('railLabel: el riel local — dentro de la tarjeta, no en la puerta', () {
      expect(
        const PayAccount(id: 'a', kind: PayAccountKind.pagoMovil).railLabel,
        'Pago Móvil',
      );
      expect(
        const PayAccount(
          id: 'a',
          kind: PayAccountKind.transferencia,
        ).railLabel,
        'Transferencia',
      );
      expect(
        const PayAccount(
          id: 'a',
          kind: PayAccountKind.transferencia,
          country: 'BR',
        ).railLabel,
        'Pix',
      );
      expect(
        const PayAccount(
          id: 'a',
          kind: PayAccountKind.transferencia,
          country: 'MX',
        ).railLabel,
        'SPEI / CLABE',
      );
      expect(
        const PayAccount(
          id: 'a',
          kind: PayAccountKind.transferencia,
          country: 'CO',
        ).railLabel,
        'Nequi / Transferencia',
      );
      expect(
        const PayAccount(id: 'a', kind: PayAccountKind.zelle, country: 'US')
            .railLabel,
        'Zelle',
      );
      expect(
        const PayAccount(
          id: 'a',
          kind: PayAccountKind.transferencia,
          country: 'US',
        ).railLabel,
        'Cuenta',
      );
    });
  });

  group('H-43 · el alta elige el tipo PRIMERO y reordena sus campos', () {
    late AppStore store;

    Future<void> pumpCuentas(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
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
            home: const Scaffold(
              body: SingleChildScrollView(child: CuentasPagoMovil()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('picker de 44 px primero; cada tipo muestra SOLO su forma', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
      );
      await pumpCuentas(tester);

      await tester.tap(find.text('Agregar cuenta'));
      await tester.pumpAndSettle();
      // El picker del tipo es PRIMERO y es de 44 px (H-43). v42: el país
      // añade otro; v50: el TIPO DE DOCUMENTO (V·E·J·G·P) suma el tercero.
      expect(
        find.byWidgetPredicate((w) => w is VeSegmented && w.height == 44),
        findsNWidgets(3),
      );
      // Pago móvil (default): banco + documento (tipo+número) + teléfono
      // + concepto opcional — sin número de cuenta.
      expect(find.text('TIPO DE DOCUMENTO'), findsOneWidget);
      expect(find.text('DOCUMENTO'), findsOneWidget);
      expect(find.text('TELÉFONO'), findsOneWidget);
      expect(find.text('CONCEPTO (OPCIONAL)'), findsOneWidget);
      expect(find.text('NÚMERO DE CUENTA'), findsNothing);
      expect(find.text('TITULAR (NOMBRE COMPLETO)'), findsNothing);

      // Zelle: titular + contacto — sin banco ni documento.
      await tester.tap(find.text('Zelle'));
      await tester.pumpAndSettle();
      expect(find.text('TITULAR (NOMBRE COMPLETO)'), findsOneWidget);
      expect(find.text('CORREO O TELÉFONO DE EE. UU.'), findsOneWidget);
      expect(find.text('DOCUMENTO'), findsNothing);
      expect(find.text('BANCO'), findsNothing);

      // Transferencia: banco + tipo + número + documento — sin teléfono.
      await tester.tap(find.text('Transferencia'));
      await tester.pumpAndSettle();
      expect(find.text('BANCO'), findsOneWidget);
      expect(find.text('NÚMERO DE CUENTA'), findsOneWidget);
      expect(find.text('DOCUMENTO'), findsOneWidget);
      expect(find.text('TELÉFONO'), findsNothing);
    });
  });

  group('H-42 · Ajustes en unaV30 pantalla: el router obedece', () {
    testWidgets('Cuentas y cobro PRIMERO en la hoja única', (tester) async {
      final store = _pumpedStoreV30();
      await _initServicesV30(store);
      await tester.pumpWidget(_wrapV30(const SettingsScreen(), store: store));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      // v42: Cuentas se mudó a «Más». v69 (rediseño): Ajustes arranca en
      // País y decimales (grupo BÁSICO — Tasas y fuentes baja al grupo 2).
      expect(find.text('Cuentas y cobro'), findsNothing);
      expect(find.text('País y decimales'), findsOneWidget);
    });

    testWidgets(
      'Fase 1: las rutas legacy /ajustes/* salieron del router (página de '
      'error de go_router, sin Ajustes); /escanear salió del router',
      (tester) async {
        final store = AppStore.withData(
          const AppData(settings: Settings(onboarded: true)),
        );
        await _initServicesV30(store);
        final router = buildRouter(store: store);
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
              ratesPollerProvider.overrideWith(
                (ref) => _pollerV30,
                disposeNotifier: false,
              ),
              sharedPreferencesProvider.overrideWithValue(_prefsV30),
            ],
            child: MaterialApp.router(
              theme: AppTheme.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // La ruta huérfana del escáner NO existe (H-41).
        final paths = {
          for (final r in router.configuration.routes)
            if (r is GoRoute) r.path,
        };
        expect(paths, isNot(contains('/escanear')));
        expect(paths, contains('/cuentas'));

        // Fase 1: las rutas legacy /ajustes/* YA NO EXISTEN en el router
        // (ni redirect ni ruta): un go() a ellas cae en la página de error
        // de go_router (la URI queda tal cual, sin Ajustes debajo). El deep
        // link canónico de cuentas es /cuentas.
        expect(paths, isNot(contains('/ajustes/cuentas')));
        for (final vieja in [
          '/ajustes/general',
          '/ajustes/tasas',
          '/ajustes/apariencia',
          '/ajustes/datos',
          '/ajustes/cuentas',
        ]) {
          router.go(vieja);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(
            router.routerDelegate.currentConfiguration.uri.toString(),
            vieja,
            reason: vieja,
          );
          // Sin redirect: la pantalla única de Ajustes NO se monta.
          expect(find.byType(SettingsScreen), findsNothing, reason: vieja);
        }

        // R-30a: go('/ajustes') desde Tasas es un cambio de rama (sin
        // apilar) — el redirect no duplica la clave de página.
        router.go('/tasas');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        router.go('/ajustes');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          router.routerDelegate.currentConfiguration.uri.toString(),
          '/ajustes',
        );
      },
    );
  });

  // ── Migrado de v45_test.dart (ronda v45 · Fase 4) ──
  group('Alta de cuenta US · Routing ABA en la hoja (v45 COD-1)', () {
    late AppStore store;

    Future<void> pumpCuentas(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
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
            home: const Scaffold(
              body: SingleChildScrollView(child: CuentasPagoMovil()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      store = AppStore.withData(
        AppData(settings: const Settings(onboarded: true)),
      );
    });

    testWidgets(
      'US + Transferencia: el campo Routing ABA existe y el alta GUARDA',
      (tester) async {
        await pumpCuentas(tester);

        await tester.tap(find.text('Agregar cuenta'));
        await tester.pumpAndSettle();
        // País → US: el pago móvil no existe y el default cae en Zelle.
        await tester.tap(find.text('US'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Transferencia'));
        await tester.pumpAndSettle();

        // El fix: la hoja muestra el campo de routing ANTES de la cuenta.
        expect(find.text('ROUTING ABA'), findsOneWidget);
        expect(find.text('NÚMERO DE CUENTA'), findsOneWidget);
        // Sin cédula en US (modelo v44.1).
        expect(find.text('CÉDULA'), findsNothing);

        // Campos visibles: Nombre(0) · Routing(1) · Número(2).
        await tester.enterText(find.byType(EditableText).at(1), '021000021');
        await tester.enterText(find.byType(EditableText).at(2), '000123456789');
        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Antes del fix el snackbar «Falta el routing» salía SIEMPRE y la
        // cuenta jamás se creaba.
        expect(store.data.accounts, hasLength(1));
        expect(store.data.accounts.single.kind, PayAccountKind.transferencia);
        expect(store.data.accounts.single.country, 'US');
        expect(store.data.accounts.single.routing, '021000021');
        expect(store.data.accounts.single.number, '000123456789');
        expect(store.data.accounts.single.missingFields, isEmpty);
      },
    );

    testWidgets(
      'US + Transferencia sin routing: el guard sigue bloqueando con mensaje',
      (tester) async {
        await pumpCuentas(tester);

        await tester.tap(find.text('Agregar cuenta'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('US'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Transferencia'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).at(2), '000123456789');
        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.textContaining('Falta el routing'), findsOneWidget);
        expect(store.data.accounts, isEmpty);
      },
    );
  });

  // ── Migrado de v50_test.dart (ronda v50 · Fase 4) ──
  group('v50 · códigos de la red bancaria (Pago Móvil)', () {
    test('cada banco VE lleva su código SUDEBAN verificado', () {
      // Muestra verificada contra la lista pública de Pago Móvil (BCV/IBP
      // 2025 · El Estímulo 21/10/2025 — ver kVkBankCodes).
      expect(kVkBankCodes['Banesco'], '0134');
      expect(kVkBankCodes['Mercantil'], '0105');
      expect(kVkBankCodes['Banco de Venezuela (BDV)'], '0102');
      expect(kVkBankCodes['Banco Provincial (BBVA)'], '0108');
      expect(kVkBankCodes['Banco Nacional de Crédito (BNC)'], '0191');
      expect(kVkBankCodes['N58 Banco'], '0178');
      expect(
        kVkBankCodes['Instituto Municipal de Crédito Popular (IMCP)'],
        '0601',
      );
      // El catálogo COMPLETO tiene código (27/27 — nada se inventa).
      for (final b in kVkBanks) {
        expect(kVkBankCodes, containsPair(b, anything), reason: b);
      }
      expect(bankWithCode('Banesco'), 'Banesco · 0134');
    });
  });

  group('v50 · PayAccount con tipo de documento y concepto', () {
    test('tryParse migra respaldos viejos derivando el tipo del docId', () {
      final ve = PayAccount.tryParse(const {
        'id': 'old',
        'kind': 'pagoMovil',
        'bank': 'Banesco',
        'docId': 'V12345678',
        'phone': '04141234567',
      });
      expect(ve!.docType, 'V');
      expect(ve.concept, '');
      final co = PayAccount.tryParse(const {
        'id': 'oldco',
        'kind': 'transferencia',
        'bank': 'Bancolombia',
        'number': '000123456789',
        'docId': '1020304050',
        'country': 'CO',
      });
      expect(co!.docType, 'CC');
    });

    test('round-trip conserva docType y concept', () {
      const a = PayAccount(
        id: 'x',
        kind: PayAccountKind.pagoMovil,
        bank: 'Banesco',
        docType: 'E',
        docId: 'E12345678',
        phone: '04141234567',
        concept: 'Compra #1023',
      );
      final again = PayAccount.tryParse(Map<String, dynamic>.from(a.toJson()))!;
      expect(again.docType, 'E');
      expect(again.concept, 'Compra #1023');
      // La línea del concepto viaja con el cobro cuando existe.
      expect(again.dataLines, contains(('Concepto', 'Compra #1023')));
      // Y el banco con su código de red.
      expect(again.dataLines.first, ('Banco', 'Banesco · 0134'));
    });
  });

  // ── Migrado de v51_test.dart (ronda v51 · Fase 4) ──
  group('B-1 · teclado del documento por país', () {
    TextField? docField(WidgetTester tester, String hint) {
      for (final t in tester.widgetList<TextField>(find.byType(TextField))) {
        if (t.decoration?.hintText == hint) return t;
      }
      return null;
    }

    Future<void> pumpCuentas(WidgetTester tester, String country) async {
      SharedPreferences.setMockInitialValues({});
      final store = AppStore.withData(
        AppData(settings: Settings(country: country, onboarded: true)),
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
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
            home: const Scaffold(
              body: SingleChildScrollView(child: CuentasPagoMovil()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar cuenta'));
      await tester.pumpAndSettle();
    }

    testWidgets('MX: el RFC es TECLEABLE (teclado texto)', (tester) async {
      await pumpCuentas(tester, 'MX');
      final doc = docField(tester, 'XXXX000000XXX');
      expect(doc, isNotNull, reason: 'el campo RFC de MX aparece en el alta');
      expect(doc!.keyboardType, TextInputType.text);
    });

    testWidgets('VE: el documento sigue con teclado numérico', (tester) async {
      await pumpCuentas(tester, 'VE');
      final doc = docField(tester, '12345678');
      expect(doc, isNotNull);
      expect(doc!.keyboardType, TextInputType.number);
    });
  });
}

// ── Helpers de la ronda v30 (migrados de v30_test.dart) ──
AppStore _pumpedStoreV30() {
  SharedPreferences.setMockInitialValues({});
  return AppStore.withData(const AppData());
}

final NotificationsService _notifsV30 = NotificationsService();
late RatesPoller _pollerV30;
late SharedPreferences _prefsV30;

Future<void> _initServicesV30(AppStore store) async {
  SharedPreferences.setMockInitialValues({});
  _prefsV30 = await SharedPreferences.getInstance();
  _pollerV30 = RatesPoller(store, _notifsV30, AlertEngine(_prefsV30));
}

Widget _wrapV30(Widget child, {required AppStore store}) {
  return ProviderScope(
    overrides: [
      appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
      themeControllerProvider.overrideWith(
        (ref) => ThemeController(),
        disposeNotifier: false,
      ),
      ratesPollerProvider.overrideWith(
        (ref) => _pollerV30,
        disposeNotifier: false,
      ),
      notificationsProvider.overrideWith((ref) => _notifsV30),
      sharedPreferencesProvider.overrideWithValue(_prefsV30),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: child,
    ),
  );
}
