/// Tests de la ronda v49 (Goldfish diario):
/// (Fase 4: GF-A1/GF-A2 —hub BT— y GF-A3 —drenado UDP del hub LAN— se
/// retiraron con sus transportes; Nearby ya viaja por payloads completos.)
/// · GF-A4 (P3): el respaldo semanal OMITE un store vacío (hydrate ciego) —
///   la retención ya no borra los respaldos buenos con uno vacío; con
///   datos, escribe el archivo como siempre.
/// v55 (orden del dueño): los grupos GF-A5 (outbox) y GF-A7 (VeLog) se
/// retiraron con sus sistemas — cola offline y registro de errores fuera.
/// · B-1 (P2): AppDropdown declara rol `button` — TalkBack anuncia la acción.
/// · B-2 (P3): el peso de la galería de Tickets usa coma decimal es-VE.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/features/tickets/tickets_screen.dart'
    show pesoGaleriaFmt;
import 'package:valorave/services/workmanager_service_vm.dart' show autoBackup;
import 'package:valorave/widgets/ui.dart' show AppDropdown, AppDropdownItem;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ─── GF-A4 · P3 · el respaldo semanal no guarda un store vacío ────────────

  group('v49 GF-A4 · respaldo semanal honesto', () {
    // v55: sin rastro VeLog (sistema retirado) — la prueba mira el DISCO:
    // un store vacío no escribe NADA.
    test('store VACÍO (hydrate ciego) → NO escribe respaldo', () async {
      final dir = await Directory.systemTemp.createTemp('valora_v49_empty');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path,
          );
      await autoBackup(AppStore()); // sin hydrate: AppData vacío
      expect(
        Directory('${dir.path}/backups').existsSync(),
        isFalse,
        reason: 'un store vacío jamás produce respaldo (v49 GF-A4)',
      );
      await dir.delete(recursive: true);
    });

    test(
      'store con datos SÍ escribe el respaldo (el guard no sobre-actúa)',
      () async {
        final dir = await Directory.systemTemp.createTemp('valora_v49_backup');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              (call) async => dir.path,
            );
        final store = AppStore.withData(
          const AppData(
            customRates: [
              CustomRate(id: 'c1', name: 'Tasa propia', bsPerUsd: 100),
            ],
          ),
        );
        await autoBackup(store);
        final file = File(
          '${dir.path}/backups/backup-valorave-'
          '${DateTime.now().toIso8601String().substring(0, 10)}.json',
        );
        expect(file.existsSync(), isTrue, reason: 'con datos, respaldo normal');
        final doc = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final data = doc['data'] as Map<String, dynamic>;
        expect((data['customRates'] as List).length, 1);
        await dir.delete(recursive: true);
      },
    );
  });

  // ─── B-1 · P2 · AppDropdown con rol button ───────────────────────────────────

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

  // ─── B-2 · P3 · coma decimal es-VE en el peso de la galería ───────────────

  group('v49 B-2 · peso de la galería con coma es-VE', () {
    test('«0,5 MB» y «≤0,1», nunca punto decimal', () {
      expect(pesoGaleriaFmt(0.5), '0,5');
      expect(pesoGaleriaFmt(0.05), '≤0,1');
      expect(pesoGaleriaFmt(12.34), '12,3');
      expect(pesoGaleriaFmt(104.5), '104,5');
    });
  });
}
