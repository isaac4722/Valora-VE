/// ─── Notificaciones locales (sin FCM — decisión cerrada §4.7) ───────────────
/// flutter_local_notifications con 5 canales: rate_alerts · price_targets ·
/// reminders · room_activity · default. POST_NOTIFICATIONS se pide en
/// Ajustes → Alertas (nunca en el arranque).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _kChannels = <AndroidNotificationChannel>[
  AndroidNotificationChannel(
    'rate_alerts',
    'Alertas de tasa',
    description: 'Picos y metas de tasa BCV/paralelo',
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'price_targets',
    'Metas de precio',
    description: 'Productos que cruzan su meta',
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'reminders',
    'Recordatorios',
    description: 'Registro diario de gastos',
    importance: Importance.defaultImportance,
  ),
  AndroidNotificationChannel(
    'room_activity',
    'Sala en vivo',
    description: 'Actividad de la lista compartida',
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'default',
    'General',
    description: 'Avisos varios',
    importance: Importance.defaultImportance,
  ),
];

class NotificationsService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _inited = false;

  /// v36 (F11): destino al tocar una notificación. Se enchufa desde main
  /// con el router único; el payload es el tag `valorave-<kind>`.
  static void Function(String? payload)? onNotificationTap;

  /// Ruta interna para cada tipo de aviso (F11: toque → módulo).
  static String? routeForPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    return switch (payload) {
      'valorave-spike' ||
      'valorave-daily' ||
      'valorave-gap' => '/tasas',
      'valorave-target' ||
      // v38 (hallazgo Goldfish): los avisos de meta de precio (alerts usa
      // tag `valorave-<kind>` con kind `threshold`) caían al `_ => '/'` y
      // mandaban a Inicio un aviso de producto — F11 «toque→módulo» a medias.
      'valorave-threshold' ||
      'valorave-reminder' => '/productos',
      'valorave-test' => '/ajustes',
      _ => '/',
    };
  }

  Future<void> init() async {
    if (_inited) return;
    const settings = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(
        android: settings,
        // v36 (F11): iOS también inicializa el plugin; los canales son de
        // Android, pero el aviso local y el permiso funcionan en iOS.
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (response) {
        onNotificationTap?.call(response.payload);
      },
    );
    final impl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final c in _kChannels) {
      await impl?.createNotificationChannel(c);
    }
    _inited = true;
  }

  /// Cancela una notificación por id (F11: actualización/cancelación).
  Future<void> cancel(int id) => _plugin.cancel(id);

  /// Cancela TODAS las notificaciones mostradas (F11).
  Future<void> cancelAll() => _plugin.cancelAll();

  /// Recordatorio diario con alarma exacta (F11). Usa la zona horaria real
  /// del dispositivo (flutter_timezone) y `matchDateTimeComponents.time`
  /// para repetir cada día. Si el OEM no concede alarma exacta, cae a
  /// inexacto y el WorkManager horario sigue siendo la red de seguridad.
  Future<void> scheduleDailyReminder({required int hour}) async {
    if (kIsWeb) return;
    try {
      await init();
      tzdata.initializeTimeZones();
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        1001,
        '¿Ya registraste los precios de hoy?',
        'Un minuto en Productos mantiene tu libro al día.',
        when,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            'Recordatorios',
            channelDescription: 'Registro diario de gastos',
            importance: Importance.defaultImportance,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'valorave-reminder',
      );
    } catch (_) {
      // Sin SCHEDULE_EXACT_ALARM, sin timezone o sin plugin: el WorkManager
      // horario (±1 h) sigue funcionando. No rompe la app.
    }
  }

  /// ¿Permiso concedido? (API 33+ POST_NOTIFICATIONS).
  Future<bool> areEnabled() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final result = await ios?.checkPermissions();
      return result?.isEnabled ?? false;
    }
    final impl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await impl?.areNotificationsEnabled() ?? true;
  }

  Future<bool> requestPermission() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final granted = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    final impl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await impl?.requestNotificationsPermission();
    return granted ?? true;
  }

  /// Muestra una notificación local (tag:valorave-*, url interna de destino).
  Future<void> show({
    required String channelId,
    required String title,
    required String body,
    String? tag,
  }) async {
    try {
      if (!_inited) await init();
      final details = NotificationDetails(
        iOS: const DarwinNotificationDetails(),
        android: AndroidNotificationDetails(
          channelId,
          _kChannels
              .firstWhere(
                (c) => c.id == channelId,
                orElse: () => _kChannels.last,
              )
              .name,
          channelDescription: 'ValoraVE',
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(body),
        ),
      );
      await _plugin.show(
        tag?.hashCode ?? title.hashCode,
        title,
        body,
        details,
        payload: tag,
      );
    } catch (_) {
      // Sin canal de notificaciones (host de pruebas, OEM capado, motor en
      // 2º plano sin plugins): el aviso del sistema se salta — el centro
      // interno (persist) sigue funcionando. Nunca rompe el flujo.
    }
  }
}
