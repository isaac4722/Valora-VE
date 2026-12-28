/// ─── Reglas declarativas de proveedores y verificación (v2.0 tasas) ─────────
/// Mapa declarativo de la cascada de 3 capas (spec v2.0 §2.4): cada proveedor
/// declara su CAPA (`tier` 1 oficial · 2 rate-limited · 3 último recurso), si
/// está habilitado y su timeout. Así reclasificar un endpoint entre Capa 2 ↔
/// Capa 3 (o apagarlo) no rediseña `board.dart`: la cascada consulta este
/// mapa antes de cada intento.
///
/// ADAPTACIÓN AL ESTADO ACTUAL (v1.18): el catálogo vivo del repo ya retiró
/// «Paralelo» (v50, orden del dueño) — la referencia de mercado del bolívar
/// es la P2P USDT (`usdt-ves`) y NO existe `ves-parallel`; CalculaYa y
/// DolarVZLA (no existían en el spec v1.0.3) entran como Capa 2:
/// workers/CDN públicos con cuota gratuita que no son bancos centrales.
/// Fase 2 (núcleo de tasas): pydolarve.org (NXDOMAIN desde 07/2025) se
/// RETIRÓ del mapa — una regla muerta no es «registro histórico», es ruido;
/// la historia vive en Git y en este comentario.
library;

/// Regla de un proveedor de la cascada (§2.4: providerId · tier · enabled ·
/// timeoutMs).
class ProviderRule {
  /// Host legible que identifica al proveedor ('bcv.org.ve', 'dolarapi.com').
  final String providerId;

  /// 1 = Oficial (banco central / gobierno) · 2 = API gratuita rate-limited
  /// (o P2P de mercado) · 3 = último recurso (agregadores).
  final int tier;

  /// false = la cascada JAMÁS lo consulta (apagado declarativo).
  final bool enabled;

  /// Timeout de conexión/recepción en ms (§2.4: 4000 pydolarve · 6500
  /// oficiales · 7000 general).
  final int timeoutMs;

  const ProviderRule(
    this.providerId,
    this.tier,
    this.enabled,
    this.timeoutMs,
  );

  Duration get timeout => Duration(milliseconds: timeoutMs);
}

/// Regla de verificación de una tasa antes de entrar al tablero (§5.2):
/// rango plausible (min–max), salto máximo vs el valor del ciclo anterior
/// (`maxJumpPct`) y frescura máxima de publicación (`maxFreshHours`; null =
/// no se verifica antigüedad).
class VerificationRule {
  final double min;
  final double max;
  final double maxJumpPct;
  final int? maxFreshHours;

  const VerificationRule({
    required this.min,
    required this.max,
    required this.maxJumpPct,
    this.maxFreshHours,
  });
}

/// ─── Capa 1 · Oficiales (bancos centrales / gobiernos) ─────────────────────
/// Máxima prioridad: si una tasa se obtiene y valida aquí, NO se sobrescribe
/// con capas inferiores (§2.1).
const _c1 = 1;
/// ─── Capa 2 · APIs gratuitas con rate limit + P2P de mercado ───────────────
const _c2 = 2;
/// ─── Capa 3 · Último recurso (agregadores) ─────────────────────────────────
const _c3 = 3;

/// Catálogo declarativo de proveedores. Los timeouts siguen §5.3: oficiales
/// 6500 ms · general 7000 ms · workers de respuesta rápida 4000 ms.
const Map<String, ProviderRule> kProviderRules = {
  // ── Capa 1 ──
  'bcv.org.ve': ProviderRule('bcv.org.ve', _c1, true, 6500),
  'datos.gov.co': ProviderRule('datos.gov.co', _c1, true, 6500),
  'bcb.gov.br': ProviderRule('bcb.gov.br', _c1, true, 6500),
  'banxico.org.mx': ProviderRule('banxico.org.mx', _c1, true, 6500),
  // BCE vía Frankfurter: oficial para EUR (USD→EUR) y respaldo oficial de
  // BRL/MXN cuando sus bancos locales fallan (§2.1).
  'frankfurter.dev': ProviderRule('frankfurter.dev', _c1, true, 7000),
  // ── Capa 2 ──
  'binance-p2p': ProviderRule('binance-p2p', _c2, true, 7000),
  'criptoya.com': ProviderRule('criptoya.com', _c2, true, 7000),
  'awesomeapi.com.br': ProviderRule('awesomeapi.com.br', _c2, true, 7000),
  'open.er-api.com': ProviderRule('open.er-api.com', _c2, true, 7000),
  // Worker público de CalculaYa (cuota gratuita): sirve oficiales VE como
  // respaldo y la remesa COP; clasificado Capa 2 (no es banco central).
  'calculaya.workers.dev': ProviderRule('calculaya.workers.dev', _c2, true, 4000),
  // CDN espejo del oficial BCV (rates.dolarvzla.com, v21.3): publica SOLO el
  // BCV con certificado válido — la Capa 1 del BCV sirve su cadena SSL
  // incompleta (sin intermedio Sectigo, verificado 18/12/2026) y en muchos
  // Android falla; este espejo es el sustituto natural.
  'dolarvzla.com': ProviderRule('dolarvzla.com', _c2, true, 4000),
  'coingecko.com': ProviderRule('coingecko.com', _c2, true, 7000),
  // ── Capa 3 ──
  'dolarapi.com': ProviderRule('dolarapi.com', _c3, true, 7000),
};

/// Timeout EFECTIVO de un proveedor: su regla declarativa si existe y está
/// habilitada; si no, el general de 7 s. Fase 2 (núcleo de tasas): TODAS
/// las consultas del motor (tablero e histórico) pasan por aquí — antes la
/// regla solo se consultaba en 10 de 22 call-sites y cambiar el mapa no
/// tenía efecto en los otros 12.
Duration providerTimeout(String providerId) {
  final rule = kProviderRules[providerId];
  return (rule != null && rule.enabled) ? rule.timeout : const Duration(seconds: 7);
}

/// Capa NATIVA de cada fuente viva: la capa donde esa fuente se considera
/// `ok`; si la sirve una capa distinta (respaldo), su estatus es
/// `degraded` (§5.1). Adaptado al catálogo actual: sin «Paralelo» (v50) y
/// con USDT P2P como referencia de mercado del bolívar.
const Map<String, int> kSourceNativeTier = {
  // Oficiales: Capa 1 (banco central / gobierno).
  'ves-bcv': 1,
  'eur-ves-oficial': 1,
  'cop-trm': 1,
  'brl-br': 1,
  'mxn-banxico': 1,
  'eur-usd': 1, // BCE vía Frankfurter (USD→EUR).
  // Mercado P2P: Capa 2 nativa (§2.2: Binance P2P es la vía principal de
  // la referencia USDT; CriptoYa/CalculaYa la respaldan).
  'usdt-ves': 2,
  'usdt-usd': 2, // Tether global (CoinGecko).
  // Mercado informal COP: DolarAPI es su vía principal (§2.3), aunque viva
  // en Capa 3 — de él llega «ok»; de AwesomeAPI/CalculaYa, «degraded».
  'cop-market': 3,
  // EUR→COP respeta el estado actual (v1.18): llega con el mismo DolarAPI
  // (nativo, Capa 3) y AwesomeAPI EUR-COP lo respalda (§2.2).
  'eur-cop': 3,
};

/// Reglas de verificación por fuente (§5.2). Claves por `sourceId`; para
/// fuentes vivas del catálogo actual. Los promedios (`ves-avg`, `cop-avg`)
/// y manuales NO pasan por aquí: se derivan localmente y jamás llegan de
/// red (§12.1 reforzada).
const Map<String, VerificationRule> kVerificationRules = {
  // USD: identidad exacta.
  'usd': VerificationRule(min: 1, max: 1, maxJumpPct: 0),
  // VES (Dólar BCV y USDT en Bs): 10–5.000 · salto 35 % · 96 h.
  'ves-bcv': VerificationRule(min: 10, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  'usdt-ves': VerificationRule(min: 10, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  // COP (TRM y mercado): 1.500–10.000 · 20 % · 96 h.
  'cop-trm': VerificationRule(min: 1500, max: 10000, maxJumpPct: 20, maxFreshHours: 96),
  'cop-market': VerificationRule(min: 1500, max: 10000, maxJumpPct: 20, maxFreshHours: 96),
  // BRL: 2–15 · 20 % · 96 h.
  'brl-br': VerificationRule(min: 2, max: 15, maxJumpPct: 20, maxFreshHours: 96),
  // MXN: 10–40 · 20 % · 96 h.
  'mxn-banxico': VerificationRule(min: 10, max: 40, maxJumpPct: 20, maxFreshHours: 96),
  // EUR: 0,4–5.000 cubre USD→EUR (≈0,93) y las aristas EUR→VES/COP/BRL ·
  // salto 35 % · 96 h.
  'eur-usd': VerificationRule(min: 0.4, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  'eur-ves-oficial': VerificationRule(min: 0.4, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  'eur-cop': VerificationRule(min: 0.4, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  'eur-brl': VerificationRule(min: 0.4, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  'eur-manual': VerificationRule(min: 0.4, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  // Tether global (1 USDT ≈ 1 USD): sanidad del peg 0,5–2.
  'usdt-usd': VerificationRule(min: 0.5, max: 2, maxJumpPct: 20, maxFreshHours: 96),
};

/// Respaldo por DIVISA cuando la fuente no declara regla propia (§5.2:
/// la tabla del spec vive por divisa; aquí se mantiene como colchón para
/// fuentes nuevas antes de que reciban regla explícita).
const Map<String, VerificationRule> kCurrencyVerification = {
  'USD': VerificationRule(min: 1, max: 1, maxJumpPct: 0),
  'VES': VerificationRule(min: 10, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  'COP': VerificationRule(min: 1500, max: 10000, maxJumpPct: 20, maxFreshHours: 96),
  'BRL': VerificationRule(min: 2, max: 15, maxJumpPct: 20, maxFreshHours: 96),
  'MXN': VerificationRule(min: 10, max: 40, maxJumpPct: 20, maxFreshHours: 96),
  'EUR': VerificationRule(min: 0.4, max: 5000, maxJumpPct: 35, maxFreshHours: 96),
  // Precio global del tether en USD (peg de sanidad).
  'USDT': VerificationRule(min: 0.5, max: 2, maxJumpPct: 20, maxFreshHours: 96),
};

/// Regla efectiva de una fuente: la suya si existe, si no la de su divisa
/// (según el par nativo de la fuente), si no una tolerante por defecto
/// (solo positivo y finito).
VerificationRule verificationRuleFor(String sourceId) {
  final bySource = kVerificationRules[sourceId];
  if (bySource != null) return bySource;
  return kCurrencyVerification[sourceId.toUpperCase()] ??
      const VerificationRule(min: 0.000001, max: double.maxFinite, maxJumpPct: 100);
}

/// Antigüedad máxima del VALOR DEL CICLO ANTERIOR como línea base del salto
/// (§5.2). Un snapshot viejo no puede juzgar saltos: si el tablero anterior
/// tiene más de 24 h, la comparación se salta (un oficial que retoma tras un
/// fin de semana no queda bloqueado por su propio movimiento acumulado).
const int kJumpBaselineMaxAgeHours = 24;

/// Fase 2 · Regla de fin de semana (punto único): los OFICIALES no publican
/// sábado ni domingo — la tasa vigente de un finde es la del VIERNES
/// anterior. [rate_history.appendSnapshots] sella los puntos oficiales del
/// finde bajo el día de referencia (nunca fabrica un «dato del sábado») y
/// [history_api.rateOn] consulta con el mismo día (un punto fechado en
/// finde por un espejo jamás gana sobre el viernes real). Las fuentes de
/// mercado/cripto publican los 7 días y NO se ven afectadas.
DateTime referenceRateDay(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return switch (d.weekday) {
    DateTime.saturday => d.subtract(const Duration(days: 1)),
    DateTime.sunday => d.subtract(const Duration(days: 2)),
    _ => d,
  };
}

/// ¿La fuente es OFICIAL (Capa 1 nativa: banco central / gobierno)? Solo
/// los oficiales siguen la regla del finde de [referenceRateDay].
bool isOfficialSource(String sourceId) => kSourceNativeTier[sourceId] == 1;

/// Elegibilidad del snapshot de emergencia (§5.2): un punto guardado en
/// `valorave.snapshots` sirve de respaldo `stale_snapshot` hasta 7 días.
const int kSnapshotEmergencyDays = 7;

/// Token gratuito del Banco de México (SIE, serie SF43718 FIX) para la
/// Capa 1 de MXN. Opcional (80 req/min · 40.000 req/día): se inyecta con
/// `--dart-define=BANXICO_TOKEN=...` al compilar; sin token la cascada
/// salta a Capa 2 (BCE/AwesomeAPI) y Capa 3 (DolarAPI MX) SIN error fatal
/// (§2.1, fila México).
const String kBanxicoToken = String.fromEnvironment('BANXICO_TOKEN');

/// ¿La Capa 1 de Banxico está disponible? (regla habilitada + token).
bool get banxicoEnabled =>
    kBanxicoToken.isNotEmpty &&
    (kProviderRules['banxico.org.mx']?.enabled ?? false);
