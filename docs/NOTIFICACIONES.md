# Notificaciones locales

ValoraVE no usa FCM ni push: todo es local, offline-first y sin cuentas. Las
notificaciones del sistema salen por `flutter_local_notifications`; el
centro interno guarda el historial (anillo de 50) y su estado de leído.

## 1. Canales

| Canal | Uso | Importancia |
|---|---|---|
| `rate_alerts` | Picos y metas de tasa del Dólar BCV | high |
| `price_targets` | Productos que cruzan su meta | high |
| `reminders` | Recordatorio diario de precios | default |
| `default` | Avisos varios y prueba | default |

El canal `room_activity` se retiró (C2, Fase 4): quien usa la sala en vivo
está dentro de la app — sus avisos son in-app (tarjetas/avisos internos),
no notificaciones del sistema.

Los canales se crean en `NotificationsService.init()`. En Android 8+ el
usuario puede silenciarlos desde el sistema.

## 2. Qué dispara cada aviso

- **Pico de tasa**: movimiento mayor al umbral (mín. 0,5 %) con 30 min de
  cooldown por fuente.
- **Meta de tasa**: el Dólar BCV cruza la meta (una vez; se rearma al bajar).
- **Meta de producto**: el precio cruza la meta.
- **Brecha**: Dólar BCV ↔ USDT supera el 15 % (configurable).
- **Cambio diario**: la tasa se mueve más del 5 % (configurable).
- **Recordatorio diario**: a la hora elegida, si está activado.
- **Sala**: actividad de la lista compartida.
- **Prueba**: botón «Probar aviso» en Ajustes → Alertas.

## 3. Ejecución en segundo plano

- **WorkManager** registra una tarea periódica cada hora (`rates-sync`) y
  otra semanal (`auto-backup`). Sobrevive al reinicio del dispositivo y es
  el mecanismo recomendado por Android para trabajo periódico.
- La tarea horaria refresca el tablero, actualiza el widget y evalúa las
  alertas. El recordatorio diario usa la hora local del dispositivo
  (`DateTime.now()`), por lo que es zona-horaria-aware.
- **Alarma exacta del recordatorio (v36/F11)**: además del WorkManager, el
  recordatorio se programa con `zonedSchedule` +
  `AndroidScheduleMode.exactAllowWhileIdle`, `matchDateTimeComponents.time`
  y la zona horaria real de `flutter_timezone`. Requiere
  `SCHEDULE_EXACT_ALARM` (Android 12+); si el OEM no la concede, el
  `zonedSchedule` cae a inexacto y el WorkManager horario sigue siendo la
  red de seguridad. `RECEIVE_BOOT_COMPLETED` permite reprogramar tras
  reiniciar.
- En web no hay notificaciones del sistema ni WorkManager; el centro interno
  sigue funcionando.

## 4. Permiso

Android 13+ exige `POST_NOTIFICATIONS` en runtime. Se pide **solo** desde
Ajustes → Alertas («Activar» o «Probar aviso»), nunca en el arranque. Si se
deniega, la app sigue funcionando: el aviso queda en el centro interno.

## 5. Toque → navegación

`NotificationsService.onNotificationTap` se enchufa desde `main.dart` con el
router único. El payload es el tag `valorave-<kind>`:

| Payload | Ruta |
|---|---|
| `valorave-spike`, `valorave-daily`, `valorave-gap` | `/tasas` |
| `valorave-target`, `valorave-threshold`, `valorave-reminder` | `/productos` |
| `valorave-test` | `/ajustes` |
| otro | `/` |

## 6. Cancelación y actualización

- `cancel(id)` y `cancelAll()` en `NotificationsService`.
- Ajustes → Alertas → «Cancelar avisos» limpia la bandeja del sistema.
- El centro interno permite marcar leído, marcar todos como no leídos y
  vaciar (Ajustes → Repetir eventos).

## 7. Limitaciones OEM

- **Xiaomi/Huawei/Samsung**: el ahorro de batería puede retrasar o matar la
  tarea horaria. El usuario debe excluir ValoraVE de la optimización de
  batería y permitir actividad en segundo plano.
- **Doze**: en reposo profundo la tarea puede retrasarse hasta la siguiente
  ventana de mantenimiento. No se usan alarmas exactas para forzar.
- **Android Go / 2 GB**: el sistema puede matar el proceso; WorkManager
  reintenta en la siguiente ventana.

## 8. Prueba en dispositivo real

1. Instalar el APK en un Android físico (no emulador).
2. Ajustes → Alertas → «Activar»: conceder `POST_NOTIFICATIONS`.
3. «Probar aviso»: debe aparecer en la bandeja y en el centro interno.
4. Fijar una meta de tasa y una de producto; esperar un refresco que las
   cruce (o usar un valor ya cruzado).
5. Bloquear el teléfono y esperar la tarea horaria.
6. Reiniciar el dispositivo y esperar la siguiente ventana.
7. Tocar una notificación: debe abrir el módulo correspondiente.
8. En Xiaomi/Huawei/Samsung, verificar que la app no está optimizada y que
   el canal `rate_alerts` no está silenciado.

## 9. Alcance y límites (honesto)

- **iOS**: el plugin se inicializa con `DarwinInitializationSettings`, se
  piden permisos con `requestPermissions(alert, badge, sound)` y los avisos
  llevan `DarwinNotificationDetails`. Los canales son un concepto de
  Android; en iOS se usan categorías. No se probó en un iPhone físico.
- No hay push/FCM ni servidor de notificaciones: decisión de privacidad.
- **Alarma exacta**: implementada para el recordatorio diario con
  `SCHEDULE_EXACT_ALARM` + `flutter_timezone`; si el usuario/OEM la niega,
  queda el WorkManager ±1 h. No se usa para picos/metas (son eventos).
- **Prueba en dispositivo físico**: pendiente; en este entorno solo se
  verificó el código, los canales y la lógica con tests.
