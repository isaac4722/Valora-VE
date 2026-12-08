/// ─── Versión visible de la app (v19.0) ─────────────────────────────────────
/// Fuente ÚNICA de la versión que el usuario ve: pie de constancias (PNG y
/// PDF), totales compartidos y Ajustes → Acerca de. La versión de build
/// vive en pubspec.yaml; este archivo es el espejo humano que viaja a los
/// documentos generados — antes estaba suelta en settings y los PDF ponían
/// versiones viejas a mano. El gate (scripts/quality_gate.sh paso 4/4)
/// verifica la fórmula: visible = build − 23.
library;

/// Versión visible (ronda v43 · Goldfish EGM diario: respaldo de pares
/// manuales, avisos de cuentas por país, AA real del heatmap, EUR manual
/// en el fallback y TOCTOU de sala cerrado — HALLAZGOS_v43.md).
const String kAppVersionVisible = '43';
