# PROGRESS.md · HOT — turno activo (o el último cerrado)

Una línea por pieza: `YYYY-MM-DD · estado · pieza · gate · route`.
Máx ~10 líneas. Al cerrar el turno: las líneas bajan a `PROGRESS_WARM.md`
(rotación del contrato con `tools/rotar_bitacora.sh`). Sin prosa, sin
justificaciones. Solo se AÑADE.
Si no hay turno activo, el último cerrado está al final de `PROGRESS_WARM.md`.

2026-12-12 · DONE · v47 reparación Build: job arm64-v8a cayó por 429 de Maven (metadatos de versiones dinámicas 1.2+/3.3+ del integration_test del SDK) → pin androidx.test runner 1.5.2 · rules 1.5.0 · espresso 3.5.1 en android/build.gradle.kts · 6_RETRY→7_PERSIST

2026-12-12 · DONE · v47 cierre admin: CI run 48935705177 · Build run 48935705167 · success con 4 APK + ZIP (API) — la ruta 8_CI→9_CLOSE queda registrada · 9_CLOSE
