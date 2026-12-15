# PROGRESS_WARM.md · WARM — últimos ~10 turnos cerrados

Una línea por pieza (`fecha · estado · pieza · gate · route`). Al cerrar un
turno, sus líneas bajan del hot (`PROGRESS.md`) hasta aquí; si esto supera
10 entradas, la más vieja baja a `PROGRESS_COLD.md`. Solo se AÑADE.

2026-12-12 · DONE · v47 reparación Build: job arm64-v8a cayó por 429 de Maven (metadatos de versiones dinámicas 1.2+/3.3+ del integration_test del SDK) → pin androidx.test runner 1.5.2 · rules 1.5.0 · espresso 3.5.1 en android/build.gradle.kts · 6_RETRY→7_PERSIST
2026-12-12 · DONE · v47 cierre admin: CI run 48935705177 · Build run 48935705167 · success con 4 APK + ZIP (API) — la ruta 8_CI→9_CLOSE queda registrada · 9_CLOSE
2026-12-13 · DONE · v48 Goldfish diario: 3 Goldfish fresh-context read-only (código/GUI/drift) sobre ecbfc45 → 8 hallazgos reales (COD-1 BT fragmentos · COD-2 Nearby UTF-8 · COD-3 item_add id remoto · COD-4 respaldo con rastro · B-1 rol selector Conversor · B-2 golpe 44 ×2 · B-3 rol ListTiles ×6 · DEP-1 .gitignore) · 3_IMPLEMENT
2026-12-13 · DONE · v48 gates: analyze 0 · suite 440/440 (5 tests nuevos + H-39 adaptado conservando intención) · visual_gate solo analisis cambia (VLM LIMPIO; sala = regeneración documentada) · Goldfish final del diff APROBADO (menor !.env.example aplicado) · 4_AUDIT
2026-12-13 · DONE · v48 cierre: bump 1.18.0-beta+72 (visible 49 = build − 23) · HALLAZGOS_v48 · CHANGELOG v48 · rotación de bitácora · push único es-VE · 7_PERSIST
2026-12-13 · DONE · v48 cierre admin: CI run 49068133826 · Build run 49068133827 · success con 4 APK + ZIP (API) — la ruta 8_CI→9_CLOSE queda registrada · 9_CLOSE
2026-12-14 · DONE · v49 Goldfish diario: 11 hallazgos (GF-A1..A7 · B-1/B-2 · C-1/C-2) aplicados — invitado BT sordo (P1), log exportado ilegible (P2), race emit/outbox/UDP, respaldo vacío, VeSelect button, coma es-VE, timeouts CI · quality_gate VERDE · 9_CLOSE
2026-12-14 · DONE · v49 cierre admin: 11 hallazgos aplicados (GF-A1..A7 · B-1/B-2 · C-1/C-2), suite 450/450, analyze 0, goldens 12/12 con VLM LIMPIO y bitácora rotada (v46 hot→WARM) — queda registrado el cierre 9_CLOSE de la ronda · 9_CLOSE
2026-12-15 · DONE · v50 orden del dueño (paridad): sin tasas «Paralelo» (mercado=USDT), Promedio nuevo por puntos del usuario, rebranding «Dólar BCV», selector «Tasa:» con frescura SIEMPRE, teclado full-width con borrado EN el cursor, cuentas calibradas (tipo doc V·E·J·G·P · banco+código de red · concepto opcional · C.I/teléfono legibles), generador share-first y misma Visual de Cuenta — suite 467/467, analyze 0, gate verde · 7_PERSIST
2026-12-15 · DONE · v51 Goldfish diario: histórico hereda avgPoints/manualPairs + USDT cae al libro local, RFC MX tecleable, Promedio respeta cancelar, ⌫/lápiz Semantics honestos, sello histórico con día, Divisas sin error sobre datos, golpe 44 galería widgets, nativo sin «Paralelo» ni huérfanos, spikeWatch→default, drift v50 cerrado (MVP-CRUD/README/GUIA/docs/web) e higiene C-1/C-2 — suite 480/480, analyze 0, gate visual LIMPIO, quality_gate VERDE · 4_AUDIT
