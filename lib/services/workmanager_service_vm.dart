/// ─── Trabajo en 2º plano (workmanager) ──────────────────────────────────────
/// · refresco horario de tasas (rates-sync del SW web) — escribe widgets y
///   dispara metas de precio aunque la app esté cerrada.
/// · respaldo semanal automático con retención 4 (mejora 7).
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/models.dart' show numOrNull;
import '../data/store.dart';
import 'alerts.dart';
import 'ticket_files.dart';
import 'notifications.dart';
import 'widget_service.dart';

const kFetchTask = 've.valorave.rates-sync';
const kBackupTask = 've.valorave.backup-weekly';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    // v61 (Goldfish): la copia del worker NUNCA persiste en completo — su
    // memoria es un snapshot al arrancar la tarea y un _persist() pisaba en
    // disco las escrituras vivas de la app (lost-update). El cierre de sus
    // parches (metSince + anillo fusionado por id) es persistBackgroundPatches.
    final store = AppStore(backgroundWorker: true);
    await store.hydrate();
    switch (task) {
      case kFetchTask:
        // El board real se refresca con el motor completo (board.dart) que
        // requiere dio: aquí solo el núcleo tolerante (sin tocar UI).
        try {
          final rates = await fetchBoardSimple();
          if (rates.isNotEmpty) {
            // v50: sin la fuente «Paralelo» (retirada) — la secundaria del
            // widget es la referencia P2P USDT del Worker de CalculaYa.
            await WidgetService.updateBcv(
              bcv: rates['ves-bcv'],
              usdt: rates['usdt-ves'],
            );
          }
        } catch (_) {
          // Sin red u origen caído: el widget queda con la última lectura.
        }
        // Recordatorio diario con app cerrada (precisión horaria; el claim
        // por día en AlertEngine evita duplicar con el camino in-app) +
        // METAS DE PRECIO de producto en 2º plano (17.7 · price_targets):
        // evalúa contra el último registro guardado y avisa por el canal
        // price_targets; el persist escribe al centro (Hive) y se ve al
        // abrir la app.
        //
        // FIX TASK-32: el worker DEBE esperar los show() en vuelo
        // (engine.drain) y el flush del centro (flushNotifications) antes
        // de retornar. Antes se retornaba con los futuros sin esperar y el
        // engine de 2º plano moría: la notificación solo salía al abrir la
        // app (camino in-app). Con await el sistema completa el aviso.
        try {
          final prefs = await SharedPreferences.getInstance();
          final engine = AlertEngine(prefs);
          // v57 (Goldfish): el recordatorio del worker TAMBIÉN persiste al
          // centro (mismo persist que checkProductTargets abajo) — sin esto
          // el aviso con la app CERRADA salía solo por el canal del sistema
          // y el anillo (50) quedaba sin su entrada kind reminder (§7, el
          // camino in-app de alerts.dart sí persiste: asimetría corregida).
          engine.reminderCheck(
            NotificationsService(),
            now: DateTime.now(),
            persist: (kind, title, body) =>
                store.pushNotification(kind: kind, title: title, body: body),
          );
          engine.checkProductTargets(
            store: store,
            notifs: NotificationsService(),
            persist: (kind, title, body) =>
                store.pushNotification(kind: kind, title: title, body: body),
          );
          await engine.drain();
          // v61 (Goldfish): los parches del worker (metSince + avisos nuevos)
          // se aplican sobre el JSON fresco de la caja ANTES del flush — el
          // read-modify-write deja intacto lo que la app escribió mientras
          // el worker vivía.
          await store.persistBackgroundPatches();
          await store.flushNotifications();
        } catch (_) {
          // Sin canal de notifs: no bloquea.
        }
        return true;
      case kBackupTask:
        await autoBackup(store);
        return true;
    }
    return false;
  });
}

/// Fetch mínimo en background (evita el árbol completo por tamaño).
/// v50: Dólar BCV (DolarAPI, respaldo de la red) + referencia USDT del
/// Worker de CalculaYa — sin la fuente «Paralelo» retirada.
/// v2.0 (§2 cascada · §9 workmanager): sigue acotado a VE, con el espejo
/// DolarVZLA (mismo dato oficial del BCV) como respaldo si DolarAPI cae —
/// el worker de background no baja la cascada completa para no pesar en
/// batería, pero tampoco queda tuerto con un solo origen.
Future<Map<String, double>> fetchBoardSimple() async {
  final out = <String, double>{};
  // v44 (Goldfish COD-7): el cliente se cierra SIEMPRE (try/finally) —
  // cada ejecución horaria dejaba el HttpClient y sus sockets vivos.
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(
      Uri.parse('https://ve.dolarapi.com/v1/dolares'),
    );
    final res = await req.close();
    if (res.statusCode == 200) {
      final body = await res.transform(utf8.decoder).join();
      final rows = jsonDecode(body) as List;
      for (final row in rows.whereType<Map>()) {
        final fuente = '${row['fuente'] ?? ''}';
        // v46 (COD-A2): parseo tolerante del borde de red.
        final rawRate = row['promedio'];
        final rate =
            (rawRate is num
                    ? rawRate.toDouble()
                    : (num.tryParse('${rawRate ?? ''}') ?? 0))
                .toDouble();
        if (fuente == 'oficial' && rate > 0) out['ves-bcv'] = rate;
      }
    }
    // v2.0: respaldo DolarVZLA (espejo del oficial BCV) si DolarAPI no dio.
    if (out['ves-bcv'] == null) {
      try {
        final req2 = await client.getUrl(
          Uri.parse('https://rates.dolarvzla.com/bcv/current.json'),
        );
        final res2 = await req2.close();
        if (res2.statusCode == 200) {
          final body2 = await res2.transform(utf8.decoder).join();
          final v = jsonDecode(body2);
          final usd = v is Map && v['current'] is Map
              ? numOrNull((v['current'] as Map)['usd'])
              : null;
          if (usd != null && usd > 0) out['ves-bcv'] = usd;
        }
      } catch (_) {
        // El espejo caído no tumba el ciclo — el widget queda con la última.
      }
    }
    // v50: referencia P2P del mercado (USDT en Bs) — el mismo Worker
    // público de CalculaYa que usa el tablero (parseCalculayaTasas vive
    // en board.dart, que requiere dio; aquí el equivalente mínimo).
    try {
      final req3 = await client.getUrl(
        Uri.parse('https://calculaya-api.jalvarezgw19.workers.dev/tasas'),
      );
      final res3 = await req3.close();
      if (res3.statusCode == 200) {
        final body3 = await res3.transform(utf8.decoder).join();
        final v = jsonDecode(body3);
        if (v is Map) {
          final rawUsdt = v['usdt'];
          final usdt = rawUsdt is num
              ? rawUsdt.toDouble()
              : (num.tryParse('${rawUsdt ?? ''}') ?? 0).toDouble();
          if (usdt > 0) out['usdt-ves'] = usdt;
        }
      }
    } catch (_) {
      // El Worker caído no tumba el fetch del oficial — el widget muestra
      // la secundaria en guion.
    }
  } catch (_) {
    // v46 (COD-A2): sin red u origen caído — el widget queda con la
    // última lectura.
  } finally {
    client.close(force: true);
  }
  return out;
}

/// Respaldo semanal con retención de 4 archivos.
Future<void> autoBackup(AppStore store) async {
  // v49 (GF-A4): un store VACÍO no genera respaldo — si Hive cayó al
  // blindaje de hydrate (datos perdidos), el respaldo del AppData vacío
  // salía con fecha nueva, quedaba como «el más reciente» y la retención
  // 4 terminaba BORRANDO los respaldos buenos tras semanas. Un respaldo
  // de un store vacío no protege nada en ningún escenario (instalación
  // fresca incluida): omitir es estrictamente seguro.
  final d = store.data;
  if (d.products.isEmpty &&
      d.purchases.isEmpty &&
      d.transactions.isEmpty &&
      d.customRates.isEmpty &&
      d.accounts.isEmpty) {
    return;
  }
  try {
    final dir = await getApplicationDocumentsDirectory();
    final backups = Directory('${dir.path}/backups');
    await backups.create(recursive: true);
    final name =
        'backup-valorave-${DateTime.now().toIso8601String().substring(0, 10)}.json';
    // v20.4: el respaldo semanal lleva las fotos-archivo aparte
    // (ticketFiles) — restaurar en otro teléfono no pierde tickets.
    await File('${backups.path}/$name').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'version': 12,
        'data': store.data.toJson(),
        'ticketFiles': await collectTicketFiles(store.data),
        'savedAt': DateTime.now().toIso8601String(),
      }),
    );
    // Retención: deja los 4 más recientes.
    final files =
        (await backups.list().toList())
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => b.path.compareTo(a.path));
    for (final f in files.skip(4)) {
      await f.delete();
    }
  } catch (_) {
    // v48 (COD-4): el respaldo semanal jamás tumba el worker — disco
    // lleno o permiso revocado no rompen el ciclo horario.
  }
}

Future<void> initWorkmanager() async {
  await Workmanager().initialize(callbackDispatcher);
  // Cada hora: refresco + widget + alertas de metas (rates-sync).
  await Workmanager().registerPeriodicTask(
    kFetchTask,
    kFetchTask,
    frequency: const Duration(hours: 1),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
  // Semanal: respaldo automático (retención 4).
  await Workmanager().registerPeriodicTask(
    kBackupTask,
    kBackupTask,
    frequency: const Duration(days: 7),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
