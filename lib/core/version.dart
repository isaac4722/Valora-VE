/// ─── Versión visible de la app (v19.0) ─────────────────────────────────────
/// Fuente ÚNICA de la versión que el usuario ve: pie de constancias (PNG y
/// PDF), totales compartidos y Ajustes → Acerca de. La versión de build
/// vive en pubspec.yaml; este archivo es el espejo humano que viaja a los
/// documentos generados — antes estaba suelta en settings y los PDF ponían
/// versiones viejas a mano. El gate (scripts/quality_gate.sh paso 4/4)
/// verifica la fórmula: visible = build − 23.
library;

/// Versión visible (ronda v50 · orden del dueño: fuera las tasas
/// «Paralelo» — el mercado vive en USDT; Promedio NUEVO con los puntos que
/// el usuario elige; rebranding «Dólar BCV»; teclado del Conversor a todo
/// el ancho con borrado/insertado EN el cursor; cuentas calibradas con la
/// operación real (tipo de documento, banco con código de red, concepto
/// opcional, C.I y teléfono legibles); generador de imágenes en estándares
/// de compartir y misma Visual de Cuenta — CHANGELOG v50).
const String kAppVersionVisible = '51';
