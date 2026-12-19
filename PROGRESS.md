# PROGRESS.md · HOT — turno activo (o el último cerrado)

Una línea por pieza: `YYYY-MM-DD · estado · pieza · gate · route`.
Máx ~10 líneas. Al cerrar el turno: las líneas bajan a `PROGRESS_WARM.md`
(rotación del contrato con `tools/rotar_bitacora.sh`). Sin prosa, sin
justificaciones. Solo se AÑADE.
Si no hay turno activo, el último cerrado está al final de `PROGRESS_WARM.md`.
2026-12-19 · DONE · v61 Goldfish diaria (3 auditorías fresh-context → 24 hallazgos: 23 aplicados + A9 escalado): libro de snapshots sin respaldos (finde honesto), SSE verificado §5.2 (verifySseSources), reloj de frescura solo con fuentes vivas (boardHasLiveSources) + lastIngestAt, worker aplica SOLO parches (persistBackgroundPatches: read-modify-write + anillo fusionado — fin del lost-update), tasa VES real al vincular producto (era USD→USD=1), sala con LWW §6 por (item,campo) + vigilante del limbo Servidor sin co-prop (2×30s → host_lost), cifra de Tasas con techo 45% + FittedBox, monogramas BR ≥3:1 con marca intacta, liveRegion ×6 (errores/progreso/subtítulo vivo), foco al primer campo faltante del alta de cuentas, docs sin drift (MVP §2/§3/§9/§12 · README hosts · GUIA v61 · AGENT 3.5 goldens permanentes) + quality_gate caza secretos + rotador con corte seguro (bug del Bump v59 corregido y probado en copia) — analyze 0 · 587 tests (581+6 v61) · quality_gate VERDE · gate visual VLM LIMPIO ×2 (17 goldens regenerados) · bump 1.19.0-beta+85 visible 62 · 7_PERSIST
