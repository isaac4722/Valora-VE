/// ─── Versión visible de la app (v19.0) ─────────────────────────────────────
/// Fuente ÚNICA de la versión que el usuario ve: pie de constancias (PNG y
/// PDF), totales compartidos y Ajustes → Acerca de. La versión de build
/// vive en pubspec.yaml; este archivo es el espejo humano que viaja a los
/// documentos generados — antes estaba suelta en settings y los PDF ponían
/// versiones viejas a mano. El gate (scripts/quality_gate.sh paso 4/4)
/// verifica la fórmula: visible = build − 23.
library;

/// Versión visible (ronda v45 · Goldfish EGM diario: routing ABA usable en
/// el alta US, motor de imágenes por formato real, «Ayer» honesto de
/// nuevo, AA de placeholders/heatmap/banner y paleta migrada al nativo —
/// HALLAZGOS_v45.md).
const String kAppVersionVisible = '46';
