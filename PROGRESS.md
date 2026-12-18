# PROGRESS.md · HOT — turno activo (o el último cerrado)

Una línea por pieza: `YYYY-MM-DD · estado · pieza · gate · route`.
Máx ~10 líneas. Al cerrar el turno: las líneas bajan a `PROGRESS_WARM.md`
(rotación del contrato con `tools/rotar_bitacora.sh`). Sin prosa, sin
justificaciones. Solo se AÑADE.
Si no hay turno activo, el último cerrado está al final de `PROGRESS_WARM.md`.
2026-12-18 · DONE · v57 cierre admin: CI run 50228944361 y Build run 50228944353 en success con los 4 APK (universal/arm64/armeabi-v7a/x86_64) + ZIP verificados por API (la ruta 8_CI→9_CLOSE queda registrada) · 9_CLOSE
2026-12-18 · DONE · v58 sistema de tasas v2.0: cascada Capa1 BCV/datos.gov/PTAX/Banxico/BCE → Capa2 Binance-P2P-mediana/CriptoYa/AwesomeAPI/er-api/DolarVZLA/CalculaYa → Capa3 DolarAPI → snapshot; verificación §5.2 + estatus por divisa + provider real por tasa + usdDerivedRate + Oficial Referencial en conversor + cop-avg/eur-usd + alertas solo vivas + diagnóstico con capas; hallazgo whenComplete-flecha auto-interbloqueo cerrado; pub get/analyze/test (556)+gate OK · 9_CLOSE
