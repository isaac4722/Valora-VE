/// ─── VISUAL GATE · capturas del shell «Ve» (TASK-34) ───────────────────────
/// Estado 3.5 del ciclo: monta el SHELL REAL (MainShell) con las pantallas
/// reales vía StatefulShellRoute y captura goldens con fuentes reales para
/// auditar contra slop con VLM.
///
/// v61 (Goldfish): estos goldens son assets de REGRESIÓN PERMANENTES del
/// repo (no «temp»): se REGENERAN (--update-goldens) cada vez que una ronda
/// toca UI y se versionan; el estado 3.5 del contrato de entonces (AGENT.md)
/// quedó alineado con esta práctica.
/// Es un harness MANUAL: ni el CI ni quality_gate lo ejecutan — corre a mano
/// al cerrar cada ronda con GUI.
///
/// Uso: flutter test scripts/visual_gate/visual_gate_test.dart --update-goldens
/// Genera: goldens/vg_*.png (móvil 390×844 · escritorio 1280×860).
/// v41 (VIS-27): claras Y oscuras (los P1 dark de v40 — QR, toast,
/// contrastes — eran invisibles para este gate) + Sala Viva, Ajustes e
/// Historial reales (antes stubs). v63: la Sala Viva es DETERMINISTA —
/// el seam `code:` en RoomController.create hornea `ABCD2345` y el
/// pixel-compare APLICA a los 17 goldens (hash idéntico verificado entre
/// regeneraciones; hallazgo del FINAL en HALLAZGOS_v63).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/data/github_releases.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/actualizaciones/actualizaciones_screen.dart';
import 'package:valorave/features/converter/converter_screen.dart';
import 'package:valorave/features/history/history_screen.dart';
import 'package:valorave/features/home/home_screen.dart';
import 'package:valorave/features/lista/lista_screen.dart';
import 'package:valorave/features/more/more_screen.dart';
import 'package:valorave/features/settings/respaldo_screen.dart';
import 'package:valorave/features/products/products_screen.dart';
import 'package:valorave/features/room/create_screen.dart';
import 'package:valorave/features/room/join_screen.dart';
import 'package:valorave/features/room/room_screen.dart';
import 'package:valorave/features/room/sala_viva.dart';
import 'package:valorave/features/rates/rates_screen.dart';
import 'package:valorave/features/settings/settings_screen.dart';
import 'package:valorave/features/shell/main_shell.dart';
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/room/room_transport.dart';
import 'package:valorave/services/alerts.dart';
import 'package:valorave/services/notifications.dart';
import 'package:valorave/providers/app_state.dart';
import 'package:valorave/providers/providers.dart';

/// Carga las fuentes reales (Inter · SpaceGrotesk · JetBrains · Lucide ·
/// MaterialIcons) para que los goldens no salgan en Ahem.
Future<void> _cargarFuentes() async {
  Future<void> una(String family, List<Future<ByteData>> assets) async {
    final loader = FontLoader(family);
    for (final a in assets) {
      loader.addFont(a);
    }
    await loader.load();
  }

  final root = rootBundle;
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
  await una('JetBrainsMono', [root.load('assets/fonts/JetBrainsMono.ttf')]);
  await una('packages/lucide_icons_flutter/Lucide', [
    root.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
  ]);
  await _cargarMaterialIcons();
}

/// v23.3 (gate visual): MaterialIcons NO es un asset de la app — en tests la
/// familia cae a Ahem y TODOS los `Icons.*` salían como tofu □ en los goldens
/// (pestañas de Análisis, swap del Conversor, chevrons de moneda…). El OTF
/// vive en el caché del SDK: primero vía FLUTTER_ROOT (la variable que el
/// tool exporta a los tests) y si no, caminando hacia arriba desde el
/// ejecutable (flutter_tester vive en `<root>/bin/cache/artifacts/engine/…`);
/// si no aparece, se omite sin fallar (estado previo, no peor).
Future<void> _cargarMaterialIcons() async {
  try {
    final paths = <String>[];
    final envRoot = Platform.environment['FLUTTER_ROOT'];
    if (envRoot != null && envRoot.isNotEmpty) {
      paths.add(
        '$envRoot/bin/cache/artifacts/material_fonts/'
        'MaterialIcons-Regular.otf',
      );
    }
    var dir = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 7; i++) {
      paths.add(
        '${dir.path}/bin/cache/artifacts/material_fonts/'
        'MaterialIcons-Regular.otf',
      );
      dir = dir.parent;
    }
    File? otf;
    for (final p in paths) {
      final f = File(p);
      if (f.existsSync()) {
        otf = f;
        break;
      }
    }
    if (otf == null) return;
    final bytes = await otf.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future<void>.value().then((_) => ByteData.sublistView(bytes)));
    await loader.load();
  } catch (_) {
    // Sin la fuente del SDK en esta máquina: la familia queda como estaba.
  }
}

/// Store honesto con datos de muestra: tablero VE (BCV + paralelo), dos
/// productos con precios, carrito con 2 ítems y modo offline (cero ruido de
/// red en las capturas).
AppStore _storeConDatos() {
  final ahora = DateTime(2026, 10, 1, 11, 30);

  PriceRecord precio(double p, String t) => PriceRecord(
    id: 'r$t',
    price: p,
    originalPrice: p,
    currency: 'USD',
    quantity: 1,
    store: t,
    rate: 1,
    sourceId: 'manual',
    date: ahora,
  );
  final arroz = Product(
    id: 'p1',
    name: 'Arroz 1 kg',
    category: ProductCategory.alimentos,
    presentation: Presentation.pack,
    size: 1000,
    sizeUnit: 'g',
    createdAt: ahora,
    records: [precio(1.85, 'Bodegón Central'), precio(2.10, 'Mercadito')],
    targetPrice: 1.9,
    targetCurrency: 'USD',
  );
  final leche = Product(
    id: 'p2',
    name: 'Leche en polvo 1 kg',
    category: ProductCategory.alimentos,
    presentation: Presentation.pack,
    size: 1000,
    sizeUnit: 'g',
    createdAt: ahora,
    records: [precio(6.4, 'Mercadito')],
  );
  return AppStore.withData(
    AppData(
      board: RateBoard(
        sources: {
          'ves-bcv': RateEntry(rate: 36.51, updatedAt: ahora),
          // v56 (Goldfish): id REAL del Promedio (ves-avg) — antes llevaba
          // 'ves-parallel', retirado con la fuente Paralelo en v50: la
          // entrada era inerte y el comentario mentía.
          'ves-avg': RateEntry(rate: 44.2, updatedAt: ahora),
        },
        providers: const ['ve.dolarapi.com'],
        lastUpdate: ahora,
        fetchedAt: ahora,
      ),
      products: [arroz, leche],
      cart: [
        CartItem(
          id: 'c1',
          productId: 'p1',
          name: 'Arroz 1 kg',
          quantity: 2,
          price: 1.85,
          currency: 'USD',
        ),
        CartItem(
          id: 'c2',
          name: 'Pan de sandwich',
          quantity: 1,
          price: 2.3,
          currency: 'USD',
          // Marcado: el golden enseña el tachado de comprado (gate VLM).
          checked: true,
          checkedBy: 'Yo',
        ),
      ],
      settings: const Settings(onboarded: true, offlineMode: true),
    ),
  );
}

/// v41 (VIS-27): enlace falso para capturar la Sala Viva VIVA — arranca
/// conectado al instante (host) y permite inyectar eventos (hello), mismo
/// seam que test/room_test.dart, sin radio ni red.
class _FakeLinkHost implements RoomLink {
  // v65 (GF-A2): los fakes no resuelven identidad pública.
  @override
  String get resolvedRoomId => '';
  final _events = StreamController<RoomEvent>.broadcast();
  final _statuses = StreamController<RoomStatus>.broadcast();

  @override
  RoomStatus status = RoomStatus.disconnected;

  @override
  String get modeId => 'wifi';

  @override
  Stream<RoomEvent> get events => _events.stream;
  @override
  Stream<RoomStatus> get statusStream => _statuses.stream;

  void inject(String type, Map<String, dynamic> payload, [String fromId = '']) {
    _events.add(
      RoomEvent(type, {...payload, if (fromId.isNotEmpty) 'fromId': fromId}),
    );
  }

  void _setStatus(RoomStatus s) {
    status = s;
    _statuses.add(s);
  }

  @override
  Future<void> startHost({
    required String roomId,
    required String roomCode,
    required String myName,
    required String roomName,
    required bool isPublic,
  }) async {
    _setStatus(RoomStatus.connected);
  }

  @override
  Future<void> dial({
    required String roomId,
    required String roomCode,
    required String myName,
    String? host,
    int? port,
    String? endpointId,
  }) async {
    _setStatus(RoomStatus.connected);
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
  Future<void> disconnect() async {
    _setStatus(RoomStatus.disconnected);
  }
}

/// v72 (GF-B23): cliente del canal dev para el golden de
/// /actualizaciones — la captura es un asset de REGRESIÓN: respuesta
/// HORNEADA (sin red) y versión instalada por el seam (sin PackageInfo).
/// La versión del canal IGUALA a la instalada: el golden captura el
/// estado «al día» determinista, y el texto horneado no cambia con los
/// bumps de las rondas futuras.
class _ClienteDevFalso extends GithubReleasesClient {
  @override
  Future<List<ReleaseInfo>> listar() async {
    return [
      ReleaseInfo(
        tag: 'dev-latest',
        titulo: 'ValoraVE dev-latest',
        notas: 'Canal dev rodante: APK del último push a la rama.',
        paginaUrl:
            'https://github.com/isaac4722/Valora-VE/releases/tags/dev-latest',
        publicada: DateTime(2026, 12, 26),
        preLanzamiento: true,
        adjuntos: [
          const ReleaseAsset(
            nombre: 'dev-version.json',
            bytes: 197,
            url: 'https://ejemplo.invalid/dev-version.json',
          ),
          for (final abi in const [
            'universal',
            'arm64-v8a',
            'armeabi-v7a',
            'x86_64',
          ])
            ReleaseAsset(
              nombre: 'valorave-dev-latest-$abi.apk',
              bytes: abi == 'universal' ? 47620000 : 19900000,
              url: 'https://ejemplo.invalid/valorave-dev-latest-$abi.apk',
            ),
        ],
        version: null,
      ),
    ];
  }

  @override
  Future<VersionTriple?> versionDev(ReleaseInfo r) async =>
      const VersionTriple(1, 19, 0, pre: 'beta', build: 95);
}

void main() {
  final Directory out = Directory('goldens')..createSync(recursive: true);

  setUpAll(_cargarFuentes);

  Future<void> captura(
    WidgetTester tester, {
    required String nombre,
    required Size size,
    required String ruta,
    bool dark = false,
    int pumps = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = _storeConDatos();
    // v41 (VIS-27): la Sala Viva necesita una sala VIVA — el enlace falso
    // arranca conectado al instante (mismo seam que test/room_test.dart,
    // sin radio). La sala se arranca TRAS montar la app (abajo): el create()
    // interno espera 400 ms y en el reloj FALSO de testWidgets eso solo
    // avanza con pumps.
    final sala = ruta == '/sala-viva';
    final linkHost = sala ? _FakeLinkHost() : null;
    final room = sala
        ? RoomController(store, linkFactory: (_) => linkHost!)
        : RoomController(store);
    // Harness de captura manual (se corre con `flutter test scripts/…`):
    // llamada legítima a la API de pruebas fuera de test/ — falso positivo
    // del hint visibleForTesting en este archivo.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(
      'valorave.tour-done',
      true,
    ); // v55: literal — motor retirado
    final poller = RatesPoller(
      store,
      NotificationsService(),
      AlertEngine(prefs),
    );

    final router = GoRouter(
      // Sala Viva: se monta sobre /lista y se captura DIRECTA (abajo).
      initialLocation: ruta == '/sala-viva' ? '/lista' : ruta,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => MainShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/conversor',
                  builder: (_, _) => const ConverterScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/lista', builder: (_, _) => const ListaScreen()),
              ],
            ),
            // v56 (Goldfish): la cuarta pestaña «Más» entra al gate — era la
            // única rama del shell sin captura (10 de las 14 capturas previas
            // montaban el StatefulShellRoute sin ella; sala y sus puertas son
            // rutas de nivel superior).
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/mas', builder: (_, _) => const MoreScreen()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/productos',
                  builder: (_, _) => const ProductsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/historial',
                  // v41 (VIS-27): real (antes stub — nunca se auditó).
                  builder: (_, _) => const HistoryScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  // v41 (VIS-27): real (antes stub).
                  path: '/ajustes',
                  builder: (_, _) => const SettingsScreen(),
                ),
              ],
            ),
          ],
        ),
        // /sala-viva es ruta de NIVEL SUPERIOR en la app real (app_router
        // la empuja SOBRE el shell — v41/revisión de diff: como rama del
        // shell su Scaffold anidado quedaba sin cuerpo visible).
        GoRoute(path: '/sala-viva', builder: (_, _) => const SalaVivaScreen()),
        // v57 (Goldfish): /tasas entra al gate — la Cotización COMPLETA (ruta
        // top-level del router real, puerta «Ver tasas» del Inicio) es la
        // pantalla de datos protagonistas y nunca pasó por el VLM: todas las
        // filas de tasa con su código de colores viven aquí.
        GoRoute(path: '/tasas', builder: (_, _) => const RatesScreen()),
        // v72 (GF-B23): /respaldo (v69) y /actualizaciones (v70) entran al
        // gate — eran las ÚNICAS pantallas del router sin golden: tres
        // rondas de UI (rediseño v69, descarga cancelable v70, liveRegions
        // v71) sin detector de regresión ni auditoría VLM.
        GoRoute(path: '/respaldo', builder: (_, _) => const RespaldoScreen()),
        GoRoute(
          path: '/actualizaciones',
          builder: (_, _) => ActualizacionesScreen(
            cliente: _ClienteDevFalso(),
            versionInstalada: '1.19.0-beta+95',
          ),
        ),
        // v52: el hub de la sala y sus DOS puertas (unirse · crear).
        GoRoute(
          path: '/sala',
          builder: (_, _) => const RoomScreen(),
          routes: [
            GoRoute(
              path: 'unirse',
              builder: (_, s) => JoinScreen(ctx: s.extra as JoinContext?),
            ),
            GoRoute(path: 'crear', builder: (_, _) => const CreateScreen()),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          sharedPreferencesProvider.overrideWithValue(prefs),
          roomControllerProvider.overrideWith(
            (ref) => room,
            disposeNotifier: false,
          ),
        ],
        child: MaterialApp.router(
          // v20: sin banner DEBUG — la cinta diagonal roja
          // ensuciaba los goldens (VLM la marcó como slop).
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    if (!sala) {
      // v72 (GF-B23): el canal dev de /actualizaciones resuelve en varios
      // saltos async (listar → versionDev → setState) — capturas con
      // `pumps: 3` agotan la cadena antes del matchesGoldenFile.
      for (var i = 0; i < pumps; i++) {
        await tester.pump(const Duration(milliseconds: 600));
      }
    } else {
      // El create() del controlador espera 400 ms de handshake — en el
      // reloj falso solo avanzan con pumps (colgaba con await directo).
      // v63 (Goldfish FINAL): código HORNEADO — el golden de sala es un
      // asset de regresión y con RNG cambiaba en cada regeneración.
      final f = room.create(
        name: 'Isa',
        roomName: 'Compra del mes',
        pin: '🍎🍌🌵',
        code: 'ABCD2345',
      );
      await tester.pump(const Duration(milliseconds: 500));
      await f;
      // Entra un invitado (con su PIN — la sala tiene candado).
      linkHost!.inject('hello', {
        'code': room.code,
        'name': 'Ana',
        'pin': '🍎🍌🌵',
      }, 'g1');
      await tester.pump(const Duration(milliseconds: 600));
      // La Sala Viva se captura DIRECTA: en la app real es ruta de nivel
      // superior (se empuja SOBRE el shell) y redirige a /lista sin sala
      // viva — dentro del arnés del shell esa redirección peleaba con la
      // captura. Home directo con la sala ya viva.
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
            sharedPreferencesProvider.overrideWithValue(prefs),
            roomControllerProvider.overrideWith(
              (ref) => room,
              disposeNotifier: false,
            ),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const SalaVivaScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('${out.path}/$nombre.png'),
    );
    // v41: la sala viva deja timers vivos — se desmonta la pantalla ANTES
    // de cerrar la sala (su listener redirige con context.go y sin app
    // viva eso truena) y se cierra ANTES de acabar el test (testWidgets
    // exige cero timers pendientes).
    if (sala) {
      await tester.pumpWidget(const SizedBox.shrink());
      await room.leave(handoff: false);
    }
  }

  testWidgets('VG móvil · inicio', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_inicio',
      size: const Size(390, 844),
      ruta: '/',
    );
  });

  testWidgets('VG escritorio · inicio con sidebar', (tester) async {
    await captura(
      tester,
      nombre: 'vg_desktop_inicio',
      size: const Size(1280, 860),
      ruta: '/',
    );
  });

  testWidgets('VG móvil · lista', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_lista',
      size: const Size(390, 844),
      ruta: '/lista',
    );
  });

  testWidgets('VG móvil · conversor', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_conversor',
      size: const Size(390, 844),
      ruta: '/conversor',
    );
  });

  // v56 (Goldfish): la cuarta pestaña entra al gate por ambos temas.
  testWidgets('VG móvil · más', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_mas',
      size: const Size(390, 844),
      ruta: '/mas',
    );
  });

  // v57 (Goldfish): la Cotización completa entra al gate.
  testWidgets('VG móvil · tasas', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_tasas',
      size: const Size(390, 844),
      ruta: '/tasas',
    );
  });

  testWidgets('VG escritorio · productos', (tester) async {
    await captura(
      tester,
      nombre: 'vg_desktop_productos',
      size: const Size(1280, 860),
      ruta: '/productos',
    );
  });

  // v41 (VIS-27): el gate también ve OSCURO (los P1 dark de v40 eran
  // invisibles para este gate) y las pantallas que faltaban.
  testWidgets('VG móvil · inicio (oscuro)', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_inicio_dark',
      size: const Size(390, 844),
      ruta: '/',
      dark: true,
    );
  });

  testWidgets('VG móvil · lista (oscuro)', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_lista_dark',
      size: const Size(390, 844),
      ruta: '/lista',
      dark: true,
    );
  });

  testWidgets('VG móvil · más (oscuro)', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_mas_dark',
      size: const Size(390, 844),
      ruta: '/mas',
      dark: true,
    );
  });

  // v52: las pantallas de la sala replicadas del prototipo del dueño —
  // hub (modo + acciones + cercanas), unirse (código + vía) y crear.
  testWidgets('VG móvil · sala hub', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_sala',
      size: const Size(390, 844),
      ruta: '/sala',
    );
  });

  testWidgets('VG móvil · sala unirse (con invitación)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = _storeConDatos();
    final room = RoomController(store, linkFactory: (_) => _FakeLinkHost())
      ..setMyName('Isa');
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifs = NotificationsService();
    final alerts = AlertEngine(prefs);
    final poller = RatesPoller(store, notifs, alerts);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          sharedPreferencesProvider.overrideWithValue(prefs),
          roomControllerProvider.overrideWith(
            (ref) => room,
            disposeNotifier: false,
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: const JoinScreen(
            ctx: JoinContext(
              invite: SalaInvite(
                roomId: 'K7MA2Q9F',
                roomName: 'Compra del sábado',
                hostName: 'Ana',
                hasPin: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('${out.path}/vg_movil_sala_unirse.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await room.leave(handoff: false);
  });

  testWidgets('VG móvil · sala crear', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = _storeConDatos();
    final room = RoomController(store, linkFactory: (_) => _FakeLinkHost())
      ..setMyName('Isa');
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifs = NotificationsService();
    final alerts = AlertEngine(prefs);
    final poller = RatesPoller(store, notifs, alerts);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          themeControllerProvider.overrideWith(
            (ref) => ThemeController(),
            disposeNotifier: false,
          ),
          ratesPollerProvider.overrideWith(
            (ref) => poller,
            disposeNotifier: false,
          ),
          sharedPreferencesProvider.overrideWithValue(prefs),
          roomControllerProvider.overrideWith(
            (ref) => room,
            disposeNotifier: false,
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: const CreateScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('${out.path}/vg_movil_sala_crear.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await room.leave(handoff: false);
  });

  testWidgets('VG móvil · conversor (oscuro)', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_conversor_dark',
      size: const Size(390, 844),
      ruta: '/conversor',
      dark: true,
    );
  });

  testWidgets('VG móvil · sala viva (oscuro)', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_sala_viva_dark',
      size: const Size(390, 844),
      ruta: '/sala-viva',
      dark: true,
    );
  });

  testWidgets('VG móvil · ajustes', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_ajustes',
      size: const Size(390, 844),
      ruta: '/ajustes',
    );
  });

  testWidgets('VG móvil · historial', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_historial',
      size: const Size(390, 844),
      ruta: '/historial',
    );
  });

  testWidgets('VG móvil · respaldo', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_respaldo',
      size: const Size(390, 844),
      ruta: '/respaldo',
    );
  });

  testWidgets('VG móvil · actualizaciones (canal dev, al día)', (tester) async {
    await captura(
      tester,
      nombre: 'vg_movil_actualizaciones',
      size: const Size(390, 844),
      ruta: '/actualizaciones',
      pumps: 3,
    );
  });
}
