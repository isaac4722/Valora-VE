/// Tests de las pantallas EMPUJADAS (v19): Sala y Tickets respetan notch y
/// barras del sistema (PushScreen con AppBar + back + SafeArea inferior),
/// espaciado uniforme y la opción «Servidor» sigue disponible.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valorave/core/theme.dart';
import 'package:valorave/core/models.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/room/room_screen.dart';
import 'package:valorave/widgets/ui.dart' show VeInput;
import 'package:valorave/room/room_controller.dart';
import 'package:valorave/providers/providers.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  testWidgets('Sala: PushScreen con back, safe-area y modo Servidor visible', (
    tester,
  ) async {
    final store = AppStore.withData(const AppData());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          roomControllerProvider.overrideWith(
            (ref) => RoomController(store),
            disposeNotifier: false,
          ),
        ],
        // Mismo patrón de main.dart: ShadApp.custom provee el ShadTheme.
        child: MaterialApp(
          theme: AppTheme.light(),
          // Se EMPUJA como en producción (push sobre otra ruta → hay back).
          home: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => Navigator.push(
                ctx,
                MaterialPageRoute<void>(builder: (_) => const RoomScreen()),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // Botón ATRÁS visible (cabecera Ve de PushScreen) — la pantalla es
    // empujada. TASK-35 (p4): icon-btn chevron-left del kit Ve.
    expect(find.byIcon(LucideIcons.chevronLeft), findsOneWidget);
    // SafeArea inferior protege la barra de navegación de Android.
    expect(find.byType(SafeArea), findsWidgets);
    // v52 (prototipo del dueño): el lobby tiene la tarjeta MODO DE
    // CONEXIÓN con los modos segmentados — se scrollea hasta ella.
    await tester.scrollUntilVisible(
      find.text('MODO DE CONEXIÓN'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // Fase 4: DOS modos — Cerca + SERVIDOR (orden del dueño: no se elimina
    // el Servidor). Los retirados (WiFi · BT) ya no se ofrecen.
    expect(find.text('Servidor'), findsOneWidget);
    expect(find.text('Cerca'), findsOneWidget);
    expect(find.text('WiFi'), findsNothing);
    expect(find.text('BT'), findsNothing);
    // Las DOS puertas del hub tienen pantalla propia (v52).
    expect(find.text('Unirme a una sala'), findsOneWidget);
    expect(find.text('Crear una sala'), findsOneWidget);
  });

  testWidgets('Sala: modo servidor muestra la config del servidor propio', (
    tester,
  ) async {
    final store = AppStore.withData(const AppData());
    final ctrl = RoomController(store);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStoreProvider.overrideWith((ref) => store, disposeNotifier: false),
          roomControllerProvider.overrideWith(
            (ref) => ctrl,
            disposeNotifier: false,
          ),
        ],
        // Mismo patrón de main.dart: ShadApp.custom provee el ShadTheme.
        child: MaterialApp(theme: AppTheme.light(), home: const RoomScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    // El tile Servidor puede quedar bajo el pliegue: drag del ListView.
    for (
      var i = 0;
      i < 10 && !find.text('Servidor').hitTestable().evaluate().isNotEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle(const Duration(milliseconds: 60));
    }
    await tester.tap(find.text('Servidor').hitTestable().first);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    for (
      var i = 0;
      i < 10 && find.text('TU SERVIDOR (SOCKET.IO)').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle(const Duration(milliseconds: 60));
    }
    // v29 (H-38): la config del servidor es una SECCIÓN (eyebrow caps),
    // ya no una tarjeta.
    expect(find.text('TU SERVIDOR (SOCKET.IO)'), findsOneWidget);
    // TASK-35 (p4): los campos URL + token son VeInput (kit Ve).
    expect(find.byType(VeInput), findsAtLeastNWidgets(2));
    expect(find.text('Probar conexión'), findsOneWidget);
    expect(find.text('¿Cómo monto mi servidor?'), findsOneWidget);
  });
}
