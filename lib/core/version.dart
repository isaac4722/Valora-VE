/// ─── Versión visible de la app (v19.0) ─────────────────────────────────────
/// Fuente ÚNICA de la versión que el usuario ve: pie de constancias (PNG y
/// PDF), totales compartidos y Ajustes → Acerca de. La versión de build
/// vive en pubspec.yaml; este archivo es el espejo humano que viaja a los
/// documentos generados — antes estaba suelta en settings y los PDF ponían
/// versiones viejas a mano. El gate (scripts/quality_gate.sh paso 4/4)
/// verifica la fórmula: visible = build − 23.
library;

/// Versión visible (ronda v48 · Goldfish EGM diario: la sala P2P honesta
/// byte a byte — BT reensambla líneas partidas, Cerca decodifica UTF-8,
/// el item_add remoto conserva el id del autor; respaldo semanal con
/// rastro; TalkBack: selector de tasa con rol, rango de Análisis y Tipo
/// de cuenta a 44, filas de export/actualizaciones/tiendas con rol —
/// HALLAZGOS_v48.md).
const String kAppVersionVisible = '49';
