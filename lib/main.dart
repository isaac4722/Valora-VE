/// ─── ValoraVE · arranque de la app ─────────────────────────────────────────
/// Offline-first: Hive + SharedPreferences hidratan ANTES del primer frame;
/// fuentes empaquetadas (Inter + Space Grotesk) tipografían igual sin red;
/// el tablero pinta vacío honesto y refresca cuando haya conectividad.
/// v17.8: la señal de red (connectivity_plus) se conoce desde el arranque —
/// sin red NO se finge «Buscando tasas…» ni se martillea cada 60 s: la app
/// client-side funciona completa con lo guardado y se actualiza sola al
/// volver la conexión.
/// v55 (orden del dueño): sin registro de errores (el buffer talker se
/// retiró — no hacía nada) y sin sesiones de tips (motor retirado).
library;

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

import 'core/theme.dart';
import 'data/store.dart';
import 'i18n/lang.dart' show initLanguageFromPrefs;
import 'i18n/strings.g.dart' show AppLocaleUtils, TranslationProvider;
import 'providers/providers.dart';
import 'services/connectivity.dart';
import 'services/deep_link.dart';
import 'services/notifications.dart';
import 'services/photo_compress.dart';
import 'services/widget_service.dart';
import 'services/workmanager_service.dart';
import 'providers/app_state.dart';
import 'widgets/app_router.dart';

/// [documentsDir] es un seam de pruebas: null en producción (path_provider
/// resuelve el directorio); en tests/host se pasa un directorio temporal
/// para que Hive hidrate sin canales de plataforma.
Future<void> main({String? documentsDir}) =>
    bootstrap(documentsDir: documentsDir);

/// Cuerpo real del arranque (v42): separado de [main] como seam de pruebas
/// — tests y previews pasan [documentsDir] para hidratar Hive sin canales
/// de plataforma. (v68 · GF-A5 Goldfish: el comentario histórico prometía
/// un «zone-guarded» de [main] que ya no existe — la frontera global de
/// errores se retiró en v55 junto al talker.)
Future<void> bootstrap({String? documentsDir}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Deep link web (v20.3): con la estrategia por defecto la ruta inicial
  // llegaba como '/' y cualquier URL profunda (/conversor, /sala…) caía en
  // Inicio. PathUrlStrategy expone el path real al router; en nativo no
  // aplica (kIsWeb guard).
  if (kIsWeb) usePathUrlStrategy();
  // v24.1 — Deep link web: la estrategia por defecto (hash) del framework
  // reescribe la URL (/conversor → '/') durante el arranque del motor, ANTES
  // de que el router exista; Uri.base y defaultRouteName ya llegan tarde.
  // La captura de la ruta de entrada se hace AQUÍ, primer renglón del boot,
  // y el router la usa como initialLocation (override de plataforma).
  // v26 (orden del dueño · dispositivos nuevos): la app acompaña al
  // dispositivo — vertical Y horizontal (móviles girados, plegables
  // abiertos). El shell reserva las barras del sistema y el Conversor
  // reparte cifras + teclado en dos paneles al girar. (Se excluye
  // portraitDown: cámara arriba de los botones en la mayoría de los
  // teléfonos.)
  SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  // v26 · «no se interrumpe la noche»: edge-to-edge — el papel pinta
  // detrás de la barra de estado y de la barra de navegación (nada de
  // franjas blancas ajenas al tema ni la franja del teclado que tapaba
  // información); el contenido respeta notch y gestos con SafeArea. En
  // web/tests la llamada es inofensiva (no-op del canal).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final store = AppStore();
  await store.hydrate(testDir: documentsDir);
  if (kIsWeb) captureWebEntryRoute(Uri.base);
  // v20.4: migración única de tickets (data URL base64 → archivo JPEG en
  // disco; el campo pasa a ruta relativa). Nativo de producción solamente:
  // en web no hay filesystem y en pruebas no hay plugins. Fire-and-forget:
  // la app arranca igual y el JSON de estado adelgaza en cuanto termine.
  if (!kIsWeb && documentsDir == null) {
    unawaited(migrateTicketPhotosToFiles(store));
  }
  final prefs = await SharedPreferences.getInstance();
  // P1 · idioma: preferencia persistida (primera vez → la del teléfono;
  // en/pt se seleccionan solos, es es la base de respaldo). Antes del
  // runApp para que el primer frame ya salga en el idioma final.
  await initLanguageFromPrefs(prefs);
  final theme = ThemeController();
  await theme.load(prefs);
  // Señal de red (v17.8): tolerante — si el canal no existe (host de
  // pruebas) queda «online» y nada de la app se bloquea.
  final connectivity = ConnectivityService();
  try {
    await connectivity.init();
  } catch (_) {
    // Degradación honesta: sin señal de conectividad la app funciona igual
    // con el ciclo clásico de reintentos.
  }
  final notifs = NotificationsService();
  try {
    await notifs.init();
  } catch (_) {
    // Degradación honesta: sin canal de notificaciones (host de prueba,
    // OEM capado) la app arranca igual; el centro de notificaciones interno
    // sigue funcionando. El arranque jamás depende de un plugin.
  }
  try {
    await WidgetService.init();
  } catch (_) {
    // Ídem: sin canal home_widget (host de prueba) no hay widgets de
    // escritorio, pero nada del resto de la app se ve afectado.
  }
  try {
    await initWorkmanager();
  } catch (_) {
    // workmanager puede fallar en tests/emuladores sin servicios de Google.
  }
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
        themeControllerProvider.overrideWith(
          (ref) => theme,
          disposeNotifier: false,
        ),
        notificationsProvider.overrideWith((ref) => notifs),
        connectivityProvider.overrideWithValue(connectivity),
      ],
      // P1 · i18n: el TranslationProvider de slang reconstruye el árbol al
      // cambiar de idioma (MaterialApp incluido — su locale vive aquí).
      child: TranslationProvider(child: ValoraApp(store: store)),
    ),
  );
}

class ValoraApp extends ConsumerStatefulWidget {
  const ValoraApp({super.key, required this.store});

  /// El mismo store que vive en los providers: el router lo necesita como
  /// refreshListenable y se crea una única vez en initState.
  final AppStore store;

  @override
  ConsumerState<ValoraApp> createState() => _ValoraAppState();
}

class _ValoraAppState extends ConsumerState<ValoraApp>
    with WidgetsBindingObserver {
  /// Router ÚNICO por sesión (ver contrato en app_router.dart): crearlo
  /// dentro de build() reiniciaba la navegación en cada mutación del store
  /// y atrapaba al usuario en la pantalla de bienvenida.
  late final GoRouter _router = buildRouter(store: widget.store);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Deep link de la Sala (v19.8): QR externo → lobby de unirse.
      DeepLinkService.bind(_router);
      DeepLinkService.init();
      // v36 (F11): tocar una notificación abre su módulo.
      NotificationsService.onNotificationTap = (payload) {
        final route = NotificationsService.routeForPayload(payload);
        if (route != null) _router.go(route);
      };
    });
    // Primer refresco tras el primer frame (no bloquea LCP).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final poller = ref.read(ratesPollerProvider);
      poller.refreshNow();
      poller.startAuto();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final poller = ref.read(ratesPollerProvider);
    if (state == AppLifecycleState.resumed) {
      poller.markActive();
      poller.refreshNow();
    } else if (state == AppLifecycleState.paused) {
      poller.markIdle();
    } else if (state == AppLifecycleState.detached) {
      // v23.3 (pez 2-b P2-7): última ventana del proceso — se apaga el
      // ciclo y se empuja a disco el persist pendiente antes del kill.
      poller.stopAuto();
      unawaited(ref.read(appStoreProvider).flushAll());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // SOLO el tema se mira aquí: observar el store en la raíz reconstruía
    // MaterialApp en cada mutación (60 s de poller, cada tap) y, con el
    // router creado en build, fabricaba un GoRouter nuevo por ciclo.
    // Las pantallas se suscriben al store individualmente.
    final theme = ref.watch(themeControllerProvider);
    // Material You (dp6 · mejora 2): DynamicColorBuilder no exige canal —
    // sin plataforma devuelve null y el tema queda 100 % de marca.
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        // v24 · Material 3 PURO: MaterialApp.router directo (la app ya no
        // vive bajo ShadApp); AppTheme firma + Material You en el par
        // primario, como siempre.
        ColorScheme? dyn(Brightness b) => !theme.dynamicColor
            ? null
            : (b == Brightness.dark ? darkDynamic : lightDynamic)?.harmonized();
        return MaterialApp.router(
          title: 'ValoraVE',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(dyn(Brightness.light)),
          darkTheme: AppTheme.dark(dyn(Brightness.dark)),
          themeMode: theme.mode,
          // P1 · i18n: el locale del idioma elegido (es · en · pt) y los
          // soportados de slang — el idioma de UI va por TranslationProvider
          // (claves tipadas), los componentes Material por los delegates.
          locale: TranslationProvider.of(context).flutterLocale,
          // Delegates es-VE (fix): ídem arriba — componentes Material en el
          // idioma activo (date pickers, tooltips de texto, etc.).
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocaleUtils.supportedLocales,
          routerConfig: _router,
        );
      },
    );
  }
}
