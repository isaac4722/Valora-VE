/// ─── Versión visible de la app (v19.0) ─────────────────────────────────────
/// Fuente ÚNICA de la versión que el usuario ve: pie de constancias (PNG y
/// PDF), totales compartidos y Ajustes → Acerca de. La versión de build
/// vive en pubspec.yaml; este archivo es el espejo humano que viaja a los
/// documentos generados — antes estaba suelta en settings y los PDF ponían
/// versiones viejas a mano. El gate (scripts/quality_gate.sh paso 4/4)
/// verifica la fórmula: visible = build − 23.
library;

/// Versión visible (ronda v49 · Goldfish EGM diario: el invitado BT vuelve
/// a oír — stream de eventos del plugin instanciado UNA vez; emit de la
/// sala itera copia de pares, el hub LAN drena el UDP, el respaldo semanal
/// omite un store vacío y el outbox sobrevive a leave() concurrente; el
/// log exportado vuelve a ser legible (talker 5.x); TalkBack: VeSelect con
/// rol button; es-VE: coma decimal en el peso de la galería —
/// HALLAZGOS_v49.md).
const String kAppVersionVisible = '50';
