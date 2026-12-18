/// ─── Widgets de escritorio (home_widget) + shortcuts ────────────────────────
/// Widget 4×1 Dólar BCV (v50: solo él queda en la familia — «Paralelo» y
/// «Brecha» se retiraron con la fuente «Paralelo»): el oficial como héroe
/// y la referencia P2P USDT de secundaria. El widget lee las claves que
/// este servicio escribe tras cada fetchBoard OK. Los 4 shortcuts (Lista ·
/// Conversor · Escanear · Dólar BCV) viven en quick_actions nativo de
/// Flutter 3.47 (androidx shortcuts) — aquí se mapean las acciones.
library;

import 'package:home_widget/home_widget.dart';

import '../core/fmt.dart';

const _kAndroidGroup = 'valorave_widgets';

class WidgetService {
  static Future<void> init() async {
    await HomeWidget.setAppGroupId(_kAndroidGroup);
  }

  /// Escribe la tasa Dólar BCV + la referencia USDT al widget (llamar tras
  /// cada fetchBoard OK). Degradación honesta: si el canal no está
  /// disponible (host de prueba, OEM capado), el widget se salta — jamás
  /// produce errores async no manejados ni afecta al flujo del tablero.
  static Future<void> updateBcv({
    required double? bcv,
    double? usdt,
  }) async {
    if (bcv == null || bcv <= 0) return;
    try {
      final now = DateTime.now();
      // v19.0: el widget también habla es-VE («832,49») — mismo formato que
      // toda la app, punto de miles y coma decimal.
      await HomeWidget.saveWidgetData<String>(
        'widgetBcvRate',
        fmtNum(bcv, decimals: 2),
      );
      await HomeWidget.saveWidgetData<String>(
        'widgetUsdtRate',
        usdt == null || usdt <= 0 ? '—' : fmtNum(usdt, decimals: 2),
      );
      await HomeWidget.saveWidgetData<String>(
        'widgetBcvUpdated',
        '${now.hour}:${now.minute.toString().padLeft(2, '0')}',
      );
      // La familia (v50: un solo widget) se refresca con las mismas claves.
      await HomeWidget.updateWidget(
        name: 'BcvWidgetProvider',
        androidName: 'BcvWidgetProvider',
      );
    } catch (_) {
      // Sin canal home_widget: los widgets de escritorio simplemente no se
      // actualizan; la app sigue normal.
    }
  }
}
