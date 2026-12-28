/// Tests de la ronda v48 (Goldfish diario):
/// · COD-1: el hub BT re-añade SIEMPRE la cola tras takeBytes — un
///   welcome/traspaso > 8 KB partido por el read() nativo de 8192 (chunk
///   sin ningún '\n') NO llegaba antes de v48: se perdía en silencio y el
///   invitado caía a «El anfitrión no respondió» con la sala viva al otro
///   lado.
/// · COD-2: Cerca decodifica los bytes del par como UTF-8 — los acentos
///   («Café molido») llegan íntegros; fromCharCodes los convertía en
///   mojibake en ambos sentidos (§6 «misma base de caracteres»).
/// · COD-3: el item_add remoto conserva el id del autor — la fusión por
///   nombre+precio es semántica de captura LOCAL; los item_update/
///   item_remove granulares posteriores SÍ aplican en el otro lado.
/// · B-2: VeSegmented(height: 44) — el rango de Análisis y «Tipo de
///   cuenta» dejan de ser la fila táctil más pequeña del tablero (28 px).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:valorave/core/models.dart';
import 'package:valorave/data/store.dart';
import 'package:valorave/room/room_transport.dart' show RoomEvent;
import 'package:valorave/services/bt_hub.dart';
import 'package:valorave/services/nearby_hub.dart' show decodePeerPayload;
import 'package:valorave/widgets/ui.dart' show VeSegment, VeSegmented;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BT no pierde fragmentos de línea (v48 COD-1)', () {
    test('un welcome > 8 KB partido en dos chunks llega COMPLETO', () async {
      final hub = BtHubImpl();
      // Payload realista del caso roto: la lista poblada del welcome
      // supera el read() nativo de 8192 B y el único '\n' es el final.
      final msg = jsonEncode({
        'type': 'welcome',
        'roomId': 'ABCD1234',
        'isPublic': true,
        'items': List.generate(
          100,
          (i) => {
            'id': 'r$i',
            'name': 'Papel higiénico doble hoja $i',
            'quantity': 1,
            'price': 2.5,
            'currency': 'USD',
          },
        ),
        'members': List.generate(
          20,
          (i) => {'id': 'm$i', 'name': 'Comprador nº$i'},
        ),
      });
      final bytes = Uint8List.fromList(utf8.encode('$msg\n'));
      expect(
        bytes.length,
        greaterThan(8192),
        reason: 'el caso real: el mensaje excede un read() nativo',
      );
      const cut = 8192;
      final got = <RoomEvent>[];
      final sub = hub.events.listen(got.add);

      hub.feedForTest('p1', Uint8List.sublistView(bytes, 0, cut));
      await Future<void>.delayed(Duration.zero);
      expect(
        got,
        isEmpty,
        reason: 'el primer chunk NO contiene \\n — todavía no hay línea',
      );

      hub.feedForTest('p1', Uint8List.sublistView(bytes, cut));
      await Future<void>.delayed(Duration.zero);
      final welcome = got.where((e) => e.type == 'welcome').toList();
      expect(
        welcome,
        hasLength(1),
        reason:
            'COD-1: el re-add INCONDICIONAL preserva el fragmento '
            '(antes, start == 0 destruía el chunk y el JSON completo se '
            'perdía)',
      );
      final items = welcome.single.payload['items'] as List;
      expect(items, hasLength(100), reason: 'el JSON reensamblado decodifica');
      expect(
        (items.first as Map)['name'],
        contains('higiénico'),
        reason: 'la línea reensamblada es la ORIGINAL, no la cola sola',
      );
      await sub.cancel();
    });
  });

  group('Cerca decodifica UTF-8 (v48 COD-2)', () {
    test('los acentos del par llegan íntegros — fromCharCodes los rompía', () {
      const nombre = 'Café molido · Papel higiénico nº1';
      final bytes = Uint8List.fromList(utf8.encode(nombre));
      expect(
        decodePeerPayload(bytes),
        nombre,
        reason: 'COD-2: utf8.decode preserva la «misma base de caracteres»',
      );
      // Regresión documental: el patrón viejo SÍ corrompía estos bytes.
      expect(String.fromCharCodes(bytes), isNot(nombre));
    });
    test('un byte malformado no revienta la recepción (allowMalformed)', () {
      final roto = Uint8List.fromList([0xC3, 0x28, 0x43, 0x61, 0x66, 0xE9]);
      expect(
        decodePeerPayload(roto),
        isA<String>(),
        reason: 'nunca lanza: un par defectuoso no tumba la sala',
      );
    });
  });

  group('item_add remoto conserva el id del autor (v48 COD-3)', () {
    test('mismo renglón concurrente: DOS filas con SUS ids y los granulares aplican', () {
      final store = AppStore.withData(const AppData());
      store.addToCart(
        const CartItem(
          id: 'local-1',
          name: 'Huevos',
          quantity: 1,
          price: 2,
          currency: 'USD',
        ),
      );
      // El otro editor captura el MISMO renglón (nombre+precio+moneda
      // idénticos) con SU id: antes caía a addToCart y se absorbía.
      store.applyRemoteRoomEvent('item_add', {
        'item': {
          'id': 'remote-9',
          'name': 'Huevos',
          'quantity': 1,
          'price': 2,
          'currency': 'USD',
        },
      });
      expect(
        store.cart,
        hasLength(2),
        reason: 'COD-3: el remoto entra CON SU id — sin absorción local',
      );
      expect(store.cart.where((c) => c.id == 'remote-9'), hasLength(1));

      store.applyRemoteRoomEvent('item_update', {
        'id': 'remote-9',
        'patch': {'checked': true, 'checkedBy': 'Comprador 88'},
      });
      expect(
        store.cart.firstWhere((c) => c.id == 'remote-9').checked,
        isTrue,
        reason: 'el item_update granular por id ahora SÍ aplica',
      );

      store.applyRemoteRoomEvent('item_remove', {'id': 'remote-9'});
      expect(store.cart.where((c) => c.id == 'remote-9'), isEmpty);
      expect(store.cart, hasLength(1), reason: 'el local queda intacto');
    });
  });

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
}
