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
/// Versión visible (ronda v51 · Goldfish diario: el Conversor histórico
/// hereda los puntos del promedio y los pares manuales y el punto USDT
/// cae al libro local; RFC de México tecleable; el Promedio respeta la
/// cancelación y su lápiz anuncia sus puntos; ⌫ borra antes del cursor;
/// el sello histórico dice el día; error honesto en Divisas; golpe 44 en
/// la galería de widgets; nativo del widget ya sin «Paralelo» ni recursos
/// huérfanos; spikeWatch purgado cae al default; drift documental v50
/// cerrado en MVP-CRUD/README/GUIA/docs/web — CHANGELOG v51).
/// Versión visible (ronda v53 · refinamiento: «Unirme» reacciona al tecleo
/// y la vía elegida MANDA en el dial; el fallo de conexión vive EN la
/// cortina con «Reintentar» y los pasos del creador por fin se ven; el
/// sello «Sincronizado» dice la verdad; cuentas con teléfono en vivo
/// «0414-123 4567», pasaporte alfanumérico, RIF para J/G y BRASIL
/// completo (CPF · CNPJ · agência); el par manual del conversor dice su
/// nombre; el tope de la Lista habla «Marcados» con chips por divisa y
/// «Vaciar» confirma — CHANGELOG v53).
/// Versión visible (ronda v54 · Goldfish diario: en sala el checkbox
/// atribuye el NOMBRE real; Cashea respira en USD sin tasa de cálculo; el
/// checkout marca «sin tasa» y avisa; «Cerrar sala» cierra de verdad; el
/// tope de 120 ítems se impone (list_full); Servidor sin URL falla
/// temprano; la invitación del deep link expira; BRASIL encabeza bien;
/// cortina, celdas y lado activo a contraste AA; tecla del pad que escala;
/// pista del PIN con conteo — CHANGELOG v54).
const String kAppVersionVisible = '55';
