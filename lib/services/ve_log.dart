/// ─── Registro de eventos 100 % LOCAL (v20.4 · talker · v42 global) ──────────
///
/// `VeLog` envuelve un Talker con buffer en memoria del teléfono: errores de
/// red del tablero, reconexiones SSE, fallos del worker en 2º plano y
/// eventos de la Sala Viva quedan a un toque en Ajustes → Diagnóstico →
/// «Registros de la app».
///
/// v42 (hallazgo Goldfish): el visor existía pero NADIE enganchaba los
/// errores del framework ni los async no capturados — el registro solo
/// recibía lo que cada `try/catch` mandaba a mano. `VeLog.install()` se
/// llama en el arranque y desde entonces TODO error que rompe un frame o
/// una zona queda en el buffer (con su stack), además de seguir en consola
/// en debug.
///
/// PRIVACIDAD (regla del dueño): nada sale del dispositivo — talker es un
/// buffer local, sin telemetría, sin nube, sin cuentas. Rotación acotada a
/// 500 entradas para no crecer sin techo.
library;

import 'package:flutter/foundation.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Instancia única de la app (los isolates de fondo tienen el suyo: el
/// buffer no cruza el límite de isolate — se documenta en cada hook).
final Talker veTalker = Talker(
  settings: TalkerSettings(
    enabled: true,
    useHistory: true,
    maxHistoryItems: 500,
    // v42: en debug los errores también van a consola (logcat/xcode) para
    // poder seguirlos mientras se desarrolla; en release el buffer local es
    // la única salida y la privacidad se conserva.
    useConsoleLogs: false,
  ),
);

/// Helpers con contexto «Ve» prefijado (grep amigable en el visor).
abstract final class VeLog {
  /// Engancha el buffer a los errores del framework y de las zonas.
  /// Idempotente: llamarlo dos veces no duplica handlers.
  static bool _installed = false;

  static void install() {
    if (_installed) return;
    _installed = true;
    FlutterError.onError = (details) {
      // El behavior por defecto pinta el error en consola; se conserva para
      // no perderlo durante desarrollo y ADEMÁS queda en el buffer local.
      FlutterError.presentError(details);
      veTalker.handle(
        details.exception,
        details.stack ?? StackTrace.current,
        '[flutter]',
      );
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      veTalker.handle(error, stack, '[zone]');
      return true; // manejado: la app no muere por un async suelto
    };
  }

  /// Errores que rompen un camino (fetch fallido, disco lleno…).
  /// v42: si el caller no trae stack, se captura el actual — antes el 100 %
  /// de las llamadas guardaba `null` y el visor no servía para diagnosticar.
  static void e(String where, Object error, [StackTrace? st]) =>
      veTalker.handle(error, st ?? StackTrace.current, '[$where]');

  /// Avisos recuperables (sin red, reconexión, tarea en fondo fallida…).
  static void w(String where, String message) =>
      veTalker.warning('[$where] $message');

  /// Eventos informativos (sala creada, respaldo semanal escrito…).
  static void i(String where, String message) =>
      veTalker.info('[$where] $message');

  /// Texto plano del buffer (para exportar/compartir con un reporte).
  /// Las entradas van con su fecha y nivel, en orden cronológico.
  static String exportText() {
    final buf = StringBuffer();
    for (final e in veTalker.history) {
      // v49 (GF-A7): talker 5.x NO sobreescribe toString() — el texto real
      // vive en generateTextMessage(); exportar daba «Instance of
      // TalkerLog» en el visor de Diagnóstico y en la copia al dueño.
      buf.writeln(e.generateTextMessage());
    }
    return buf.toString();
  }

  /// Nº de entradas del buffer (para el badge de Ajustes).
  static int get count => veTalker.history.length;
}
