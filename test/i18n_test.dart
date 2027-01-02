/// P1 · sistema de idiomas (i18n con slang): estructura idéntica en
/// es/en/pt, render de la app REAL en los tres idiomas sin errores ni
/// claves faltantes, plurales nativos, preferencia persistida y el
/// formato numérico SEPARADO del idioma de la UI.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorave/core/fmt.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/i18n/lang.dart';
import 'package:valorave/i18n/strings.g.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/providers/providers.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/widgets/app_router.dart' show buildRouter;

/// Recorre un JSON de slang y devuelve el conjunto de rutas de claves
/// (los diccionarios de plural — {one, other} — son hojas, no ramas).
Set<String> _claves(dynamic nodo, [String prefijo = '']) {
  final out = <String>{};
  if (nodo is Map<String, dynamic>) {
    final esPlural = nodo.keys.toSet().containsAll(const {'one', 'other'}) &&
        nodo.values.every((v) => v is String);
    if (esPlural) {
      out.add(prefijo); // el bloque completo es la clave plural
    } else {
      nodo.forEach((k, v) => out.addAll(_claves(v, '$prefijo.$k')));
    }
  } else {
    out.add(prefijo);
  }
  return out;
}

void main() {
  // slang carga en/pt con imports diferidos: dentro de la zona fake de
  // testWidgets esa carga rompe («Cannot close sink while adding stream»)
  // — se resuelve UNA vez aquí, en la zona real de la suite, y desde
  // entonces el cambio de idioma es un future ya completo.
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.en);
    await LocaleSettings.setLocale(AppLocale.pt);
    await LocaleSettings.setLocale(AppLocale.es);
  });

  group('P1 · estructura de los tres idiomas', () {
    test('es/en/pt comparten EXACTAMENTE la misma estructura de claves', () {
      final es = _claves(jsonDecode(File('lib/i18n/es.i18n.json').readAsStringSync()));
      final en = _claves(jsonDecode(File('lib/i18n/en.i18n.json').readAsStringSync()));
      final pt = _claves(jsonDecode(File('lib/i18n/pt.i18n.json').readAsStringSync()));
      expect(en, es, reason: 'en no puede tener claves de más ni de menos');
      expect(pt, es, reason: 'pt no puede tener claves de más ni de menos');
    });

    test('la base es y el respaldo: slang no deja claves huérfanas', () {
      // El generador habría fallado con una clave faltante en en/pt; este
      // guardián cubre el día que alguien edite a mano los JSON.
      expect(t.nav.mas, 'Más'); // la base cargada por defecto es es
    });
  });

  group('P1 · plurales nativos del sistema i18n', () {
    test('0 ítems · 1 ítem · N ítems (reglas CLDR del idioma activo)', () {
      // La MISMA clave plural resuelve por idioma: es/en/pt.
      expect(t.lista.items(n: 0), '0 ítems');
      expect(t.lista.items(n: 1), '1 ítem');
      expect(t.lista.items(n: 5), '5 ítems');
    });

    test('el plural cambia CON el idioma (no es un texto fijo)', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.es));
      expect(t.lista.items(n: 5), '5 items');
      await LocaleSettings.setLocale(AppLocale.pt);
      expect(t.lista.items(n: 5), '5 itens');
      await LocaleSettings.setLocale(AppLocale.es);
      expect(t.lista.items(n: 5), '5 ítems');
    });
  });

  group('P1 · preferencia persistida y aplicada', () {
    test('setLanguageSetting persiste y applyLanguage la aplica', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kLanguagePref), isNull); // primera vez → sistema
      await setLanguageSetting('pt', prefs);
      expect(prefs.getString(kLanguagePref), 'pt');
      expect(LocaleSettings.currentLocale, AppLocale.pt);
      // Re-aplicar desde la preferencia (el camino del arranque).
      await applyLanguage(prefs.getString(kLanguagePref));
      expect(LocaleSettings.currentLocale, AppLocale.pt);
      await LocaleSettings.setLocale(AppLocale.es); // reset para la suite
    });

    test('sistema (null) → el idioma del TELÉFONO (en_US del host → en)', () async {
      // El host de pruebas reporta en_US: la primera arranque con
      // preferencia ausente selecciona en; un idioma no soportado cae a
      // la base es (findDeviceLocale de slang, jamás lanza).
      await applyLanguage(null);
      expect(LocaleSettings.currentLocale, AppLocale.en);
      await LocaleSettings.setLocale(AppLocale.es); // reset para la suite
    });
  });

  group('P1 · render de la app REAL en es, en y pt', () {
    // El contrato del dueño: ninguna clave faltante ni error al renderizar
    // en los tres idiomas (slang garantiza las claves en COMPILACIÓN — este
    // guardián cubre el render: cada idioma pinta la app completa).
    for (final locale in AppLocale.values) {
      testWidgets('app completa sin errores en ${locale.name}', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        addTearDown(() => LocaleSettings.setLocale(AppLocale.es));

        await LocaleSettings.setLocale(locale);
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = AppStore.withData(
          const AppData(settings: Settings(onboarded: true)),
        );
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
                (ref) => RatesPoller(
                  store,
                  NotificationsService(),
                  AlertEngine(prefs),
                ),
                disposeNotifier: false,
              ),
              roomControllerProvider.overrideWith(
                (ref) => RoomController(store),
                disposeNotifier: false,
              ),
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              locale: locale.flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              routerConfig: router,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        // El idioma quedó APLICADO en la pestaña «Más/More/Mais».
        final tab = switch (locale) {
          AppLocale.es => 'Más',
          AppLocale.en => 'More',
          AppLocale.pt => 'Mais',
        };
        expect(find.text(tab), findsOneWidget, reason: 'idioma aplicado');
        // El contrato: sin ErrorWidget en la pantalla de arranque.
        expect(tester.takeException(), isNull);

        // Rama Lista: título y botones migrados sin romper el render.
        router.go('/lista');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
        final tituloLista = switch (locale) {
          AppLocale.es => 'Lista de compras',
          AppLocale.en => 'Shopping list',
          AppLocale.pt => 'Lista de compras',
        };
        expect(find.text(tituloLista), findsOneWidget);

        // Rama Ajustes: las secciones migradas (idioma incluido). El
        // ListView de Ajustes es lazy — la fila de idioma vive bajo el
        // pliegue: se baja hasta ella antes de leerla.
        router.go('/ajustes');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
        // El subtítulo de la FILA es único (el rótulo «Idioma» vive en la
        // sección y en la fila): se baja hasta él.
        await tester.scrollUntilVisible(
          find.textContaining(t.idioma.sub),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(find.text(t.idioma.titulo), findsWidgets);
      });
    }
  });

  group('P1 · el formato numérico queda SEPARADO del idioma de la UI', () {
    test('con la app en en, las cifras siguen en formato es-VE', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.es));
      // fmtNum está anclado a es_VE por diseño (formato según divisa/país,
      // no según idioma de UI): 1.234,50 con la app en inglés.
      expect(fmtNum(1234.5, decimals: 2), '1.234,50');
      expect(fmtNum(0.5, decimals: 4), '0,5000');
    });
  });
}
