/// ─── Versión visible de la app (v19.0) ─────────────────────────────────────
/// Fuente ÚNICA de la versión que el usuario ve: pie de constancias (PNG y
/// PDF), totales compartidos y Ajustes → Acerca de. La versión de build
/// vive en pubspec.yaml; este archivo es el espejo humano que viaja a los
/// documentos generados — antes estaba suelta en settings y los PDF ponían
/// versiones viejas a mano. El gate (scripts/quality_gate.sh paso 4/4)
/// verifica la fórmula: visible = build − 23.
library;

/// Versión visible (ronda v46 · Goldfish EGM diario: borde de red
/// tolerante (sala + ingesta de tasas), TalkBack completo (filas
/// «selected», sidebar con golpe 44, sparkline de la ficha), VeInput que
/// avanza con el IME y drift documental al día — HALLAZGOS_v46.md).
const String kAppVersionVisible = '47';
