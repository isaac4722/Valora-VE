/// ─── ValoraVE · arranque de la app ─────────────────────────────────────────
/// Offline-first: Hive + SharedPreferences hidratan ANTES del primer frame;
/// fuentes empaquetadas (Inter + Space Grotesk) tipografían igual sin red;
/// el tablero pinta vacío honesto y refresca cuando haya conectividad.
/// v17.8: la señal de red (connectivity_plus) se conoce desde el arranque —
/// sin red NO se finge «Buscando tasas…» ni se martillea cada 60 s: la app
/// client-side funciona completa con lo guardado y se actualiza sola al
/// volver la conexión.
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
import 'providers/providers.dart';
import 'services/biometric.dart';
import 'services/connectivity.dart';
import 'services/deep_link.dart';
import 'services/notifications.dart';
import 'services/photo_compress.dart';
import 'services/quick_actions.dart';
import 'services/widget_service.dart';
import 'services/workmanager_service.dart';
import 'services/ve_log.dart';
import 'state/app_state.dart';
import 'widgets/app_router.dart';
import 'widgets/app_tips.dart' show kSessionsKey;

/// [documentsDir] es un seam de pruebas: null en producción (path_provider
/// resuelve el directorio); en tests/host se pasa un directorio temporal
/// para que Hive hidrate sin canales de plataforma.
Future<void> main({String? documentsDir}) async {
  // v42: el registro de errores se engancha ANTES de cualquier await del
  // arranque. Antes solo existía el visor: los errores del framework y los
  // async no capturados nunca llegaban al buffer (el apartado era adorno).
  VeLog.install();
  return runZonedGuarded<Future<void>>(
    () => bootstrap(documentsDir: documentsDir),
    (error, stack) => VeLog.e('boot', error, stack),
  );
}

/// Cuerpo real del arranque (v42): separado para que el zone-guarded de
/// [main] cubra también la hidratación y los plugins previos a runApp.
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
  // Sesiones para el motor de tips (v19): los tips contextuales empiezan a
  // partir de la SEGUNDA apertura — nunca «de una vez» tras el tutorial.
  final sessions = prefs.getInt(kSessionsKey) ?? 0;
  await prefs.setInt(kSessionsKey, sessions + 1);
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
      child: ValoraApp(store: store),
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

  /// Bloqueo biométrico al abrir (17.7): mientras no se resuelva la primera
  /// autenticación se muestra la puerta de marca — jamás el contenido.
  bool _locked = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Shortcuts del launcher (4 del manifest PWA): tras el primer frame,
    // con el router único ya montado. Falla silencioso sin canal nativo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      QuickActionsService.bind(_router);
      QuickActionsService.init();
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
    // Puerta biométrica (17.7): sin lock configurado o sin soporte → entra
    // directo (canCheck false NUNCA bloquea — ver biometric.dart).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!widget.store.settings.biometricLock) {
        setState(() => _locked = false);
        return;
      }
      final ok = await _tryUnlock();
      if (mounted) setState(() => _locked = !ok);
    });
  }

  Future<bool> _tryUnlock() async {
    try {
      return await BiometricService().authenticate(
        reason: 'Desbloquea ValoraVE para ver tus tasas y tus datos',
      );
    } catch (_) {
      return true; // degradación honesta: sin canal, no bloquea
    }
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
    // Puerta biométrica (17.7): mientras está cerrada no se monta el árbol
    // de navegación — la marca sí, con reintento. Sin lock → directo.
    if (_locked) {
      final theme = ref.watch(themeControllerProvider);
      return DynamicColorBuilder(
        builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
          // v24 · Material 3 PURO: MaterialApp directo, el AppTheme firma
          // (VeInk + transiciones) viste todo y ScaffoldMessenger vive donde
          // debe. Material You solo tiñe el par primario, como siempre.
          ColorScheme? dyn(Brightness b) => !theme.dynamicColor
              ? null
              : (b == Brightness.dark ? darkDynamic : lightDynamic)
                    ?.harmonized();
          return MaterialApp(
            title: 'ValoraVE',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(dyn(Brightness.light)),
            darkTheme: AppTheme.dark(dyn(Brightness.dark)),
            themeMode: theme.mode,
            locale: const Locale('es', 'VE'),
            // Delegates es-VE (fix): sin ellos, MaterialComponents en inglés
            // (showDatePicker «SELECT DATE»/CANCEL/OK) en una UI 100 % es-VE.
            localizationsDelegates:
                const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const <Locale>[
              Locale('es', 'VE'),
              Locale('es'),
            ],
            home: _BiometricLockScreen(
              onRetry: () async {
                final ok = await _tryUnlock();
                if (mounted) setState(() => _locked = !ok);
              },
            ),
          );
        },
      );
    }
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
            : (b == Brightness.dark ? darkDynamic : lightDynamic)
                  ?.harmonized();
        return MaterialApp.router(
          title: 'ValoraVE',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(dyn(Brightness.light)),
          darkTheme: AppTheme.dark(dyn(Brightness.dark)),
          themeMode: theme.mode,
          locale: const Locale('es', 'VE'),
          // Delegates es-VE (fix): ídem arriba — componentes Material en
          // español real (date pickers, tooltips de texto, etc.).
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const <Locale>[Locale('es', 'VE'), Locale('es')],
          routerConfig: _router,
        );
      },
    );
  }
}

/// Puerta biométrica de marca (17.7): tipografía pura + sello + botón de
/// reintentar. Se pinta SOLO mientras el lock está activo y sin resolver;
/// sin soporte biométrico la app nunca llega a mostrarla dos veces (el
/// postFrame la abre en el primer intento).
class _BiometricLockScreen extends StatelessWidget {
  const _BiometricLockScreen({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RichText(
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
              const SizedBox(height: 10),
              Icon(Icons.fingerprint, size: 42, color: scheme.primary),
              const SizedBox(height: 12),
              Text(
                'Tus datos viven solo aquí',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Desbloquea con tu huella o tu PIN de pantalla para entrar.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: () => onRetry(),
                icon: const Icon(Icons.lock_open, size: 16),
                label: const Text('Desbloquear'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
