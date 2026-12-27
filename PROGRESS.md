# PROGRESS.md · Bitácora del proyecto

Una línea por pieza: `YYYY-MM-DD · estado · pieza · gate · route`. Solo se
AÑADE; nunca se reescriben entradas previas. El detalle de cada cambio vive
en los commits convencionales (contrato `AGENTS.md`); los pendientes
abiertos, en `docs/archivo_hallazgos.md`. (Limpieza dp4: el nivel
warm/cold y su rotación se retiraron — el historial completo queda en Git.)

2026-12-27 · DONE · v72 ronda EGM (trace …202612271200): Goldfish ×3 sobre el hot v71 — 13 hallazgos (0 ALTA · 4 MEDIA · 9 BAJA) 13 APLICADOS + propuesta escrita al dueño (GF-C22 vía nativa MulticastLock) y deuda F5 de v71 TOMADA (dev-latest sin ventana delete→create); gate VERDE en máquina: analyze 0 · 661 tests (655 + 6 guardianes v72) · goldens 19 (15 byte-idénticos · mas/_dark con pie 72 · respaldo y actualizaciones NUEVOS en el gate, VLM 4/4 LIMPIOS) · versión 1.19.0-beta+95 visible 72 = 95 − 23 · ronda push · 8_CI
2026-12-27 · DONE · v72 cierre admin: CI run 52061660781 y Build run 52061660817 en success con el gate VERDE verificado en local y en CI (analyze 0 · 661 tests OK — 655 + 6 v72 — · lib/ limpia · versión 1.19.0-beta+95 visible 72 sin drift) y los 4 APK (universal 43,3/arm64 18,1/armeabi-v7a 17,4/x86_64 18,6 MB) + ZIP completo (86,2 MB) + símbolos (4,5 MB) verificados por API; la pre-release rodante dev-latest re-publicada PRIMERA VEZ con el flujo F5 (release jamás desaparece: clobber en sitio + JSON de último + verificación de los 5 assets) — los 4 APK idénticos al histórico v71 (±4 bytes) + dev-version.json (1.19.0-beta+95 · pubspecBuild 95 · runNumber 312) — la ruta 8_CI→9_CLOSE queda registrada · pendiente del dueño: GF-C13 (tag v1.20.0-beta+86 de la rama kotlin) y propuesta GF-C22 (MulticastLock + CHANGE_WIFI_MULTICAST_STATE para el WiFi local en chipsets que filtran broadcast) · 9_CLOSE
