# HALLAZGOS v43 — Ronda diaria Goldfish EGM (código · GUI · drift documental)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-08 · **Versión de entrada:** 1.18.0-beta+65 (visible 42)
**Salida:** 1.18.0-beta+66 (visible 43). **Alcance:** 2 Goldfish EGM con
contextos frescos y read-only — (A) código/configuración/dependencias y
(B) GUI/accesibilidad/drift documental — sobre el estado `24c3f79` (v42).
**No re-reportados:** los hallazgos v41 y las escalas del dueño (ESC-1/ESC-2
de v42) se verificaron por muestreo y siguen escalados.

---

## A · Código y configuración

### A-1 · P1 — `mergeBackupData` no copiaba `manualPairRates`: restaurar por fusión BORRABA los pares manuales locales
**Evidencia:** `lib/data/backup.dart:214` — el `AppData` fusionado no pasa
`manualPairRates` (caía a `const {}`). **Fix:** `manualPairRates:
local.manualPairRates` (mismo criterio local-only que `manualRates`).

### A-2 · P1 — El REPLACE del respaldo perdía los pares manuales del backup
**Evidencia:** `lib/data/backup.dart:290` — restauraba manualRates/customRates/
accounts pero no `manualPairRates`. **Fix:** `manualPairRates:
incoming.manualPairRates` (patrón v23.3 P0-1 de sustitución completa).

### A-3 · P1 — Cuenta «Transferencia» en EE. UU. jamás pasaba la validación: exigía cédula que el alta no muestra
**Evidencia:** `lib/core/models.dart` `missingFields` (transferencia) exigía
cédula sin mirar `country`; el alta la oculta para US. **Fix:** cédula
condicional (`country != 'US'`).

### A-4 · P2 — Avisos suaves ciegos al país: CLABE MX (18) y routing US disparaban «no 20» y «cédula…» falsos
**Evidencia:** `cuentas_pago_movil.dart` `accountSoftWarnings` sin país.
**Fix:** esperado por país (MX → 18; US → sin check de cédula).

### A-5 · P2 — El cobro compartido decía «PAGO MÓVIL» para una transferencia
**Evidencia:** `share_card.dart` encabezado duro y `pago_movil_sheet.dart`
mensaje «Pago Móvil ·» — con transferencia MX/CO/US (el caso común desde
v42) mentía. **Fix:** encabezado/mensaje por `account.kind`.

### A-6 · P3 — `LanHubImpl.stopScan` dejaba el socket UDP del invitado abierto toda la sesión
**Evidencia:** `lan_hub_vm.dart` cerraba solo `_scanSocket`; el `_udp`
(48130, escucha pasiva) sobrevivía sin unirse. **Fix:** cerrar y anular
`_udp` cuando `!_isHost` (el anfitrión lo conserva para anunciar).

### A-7 · P3 — `resolveEur` ignoraba `eur-manual` si el usuario no la seleccionaba
**Evidencia:** `fallbackOrder` sin `'eur-manual'`. **Fix:** entra al final
del fallback (el guard `r <= 0` ya salta la vacía).

### A-8 · P3 — Ruta EUR manual con USD repetido: `[EUR, USD, USD, X]` en las banderas
**Evidencia:** `plan()` no colapsaba el tramo cuando `edge.quote == USD`.
**Fix:** ruta `[from, USD, to]` en ambos sentidos.

### A-9 · P3 — TOCTOU en `create`/`join`: doble tap rápido dial-eaba dos enlaces
**Evidencia:** entre el guard de entrada y `_status = connecting` hay
awaits (`stopScan`, `_teardown`). **Fix:** re-chequeo de estado justo antes
de marcar `connecting`.

### A-10 · P3 — `PayAccount.tryParse` aceptaba cualquier país de respaldos ajenos
**Evidencia:** sin clamp al set {VE,CO,MX,US}; el catálogo/caída a VE ya no
cuadraba. **Fix:** clamp con caída a `'VE'`.

## B · GUI y accesibilidad

### B-1 · P1 — El swap del héroe «Cualquier par» degeneraba el par a X→X
**Evidencia:** `rates_screen.dart` — `_from = _to; _to = _from;` sin
temporal en AMBOS selectores (bug introducido en v42). **Fix:** inversión
con temporal (misma semántica que `_swap()`).

### B-2 · P1 — El texto del heatmap fallaba AA: `computeLuminance()` ignora el alpha del tintado
**Evidencia:** `insights_panels.dart` — en claro, celdas pos/neg (alpha
0.35–0.85) recibían texto blanco a ~1.8–3.9:1. **Fix:** luminancia sobre el
color compuesto (`Color.alphaBlend(fill, scheme.surface)`).

### B-3 · P3 — `VeCard` con dos pieles: la interactiva no pintaba superficie
**Evidencia:** `compose.dart` — doc «contenedor INVISIBLE» contradecía la
piel v42; ramas divergentes. **Fix:** piel única (superficie+hairline+radio)
en ambas ramas; doc actualizado.

## C · Drift documental (contrato AGENT.md)

### C-1 · P2 — La cabecera del pubspec y el doc de `kAppVersionVisible` aún describían la ronda v41
**Fix:** reescritos con el contenido real de v43 (y v42 en su momento).

### C-2 · P2 — README/GUIA/MVP-CRUD ubicaban Cuentas en Ajustes (se movió a «Más» en v42)
**Fix:** README (filas Tasas/Más/Ajustes), GUIA (mapa + `/cuentas`), MVP-CRUD
§9 (fila Ajustes actualizada + fila nueva «Más · Cuentas»).

### C-3 · P2 — Falta HALLAZGOS_v42.md: la ronda v42 dejó el registro solo en CHANGELOG
**Fix:** creado con los hallazgos v42 y sus reparaciones + escalados al dueño.

### C-4 · P3 — `docs/NOMENCLATURA_TASAS.md` no documentaba la tasa manual de par (v42)
**Fix:** apartado «Tasa manual de par»: clave canónica, precedencia,
normalización con USD e inverso derivado.

### C-5 · P3 — `.agents/skills/taste-llms.txt` suelto fuera de la convención `<skill>/SKILL.md`
**Fix:** movido a `.agents/skills/taste-skill/`.

## Verificado limpio (sin defecto, no se re-reporta)

Permisos del manifest y dependencias del pubspec (uso real verificado:
share_plus, printing, fl_chart, REQUEST_INSTALL_PACKAGES, SCHEDULE_EXACT_ALARM);
`Settings.homeCard` validado en fromJson y setSetting; migraciones AppData;
`convSourceNames` completo; `_scanMode` tras leave; outbox tras welcome;
guard de `room_error`; `VeLog.install` idempotente; `StoryConversionShareCard`
sin desborde; PROGRESS/rotación al día; sin restos de tokens claros viejos;
`VeSegmented` País y el héroe de Tasas caben a 390 px; QR con roomId+IP
consistente.

## Escalado al dueño (nuevo)

- **ESC-3** — `accountSoftWarnings` para CO usa el criterio de 20 dígitos
  venezolano; si el dueño quiere validación específica colombiana (cuenta
 variable por banco), hay que definirla por escrito.
