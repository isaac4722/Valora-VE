# PROGRESS.md · HOT — turno activo (o el último cerrado)

Una línea por pieza: `YYYY-MM-DD · estado · pieza · gate · route`.
Máx ~10 líneas. Al cerrar el turno: las líneas bajan a `PROGRESS_WARM.md`
(rotación del contrato con `tools/rotar_bitacora.sh`). Sin prosa, sin
justificaciones. Solo se AÑADE.
Si no hay turno activo, el último cerrado está al final de `PROGRESS_WARM.md`.
2026-12-18 · DONE · v57 cierre admin: CI run 50228944361 y Build run 50228944353 en success con los 4 APK (universal/arm64/armeabi-v7a/x86_64) + ZIP verificados por API (la ruta 8_CI→9_CLOSE queda registrada) · 9_CLOSE
2026-12-18 · DONE · v58 sistema de tasas v2.0: cascada Capa1 BCV/datos.gov/PTAX/Banxico/BCE → Capa2 Binance-P2P-mediana/CriptoYa/AwesomeAPI/er-api/DolarVZLA/CalculaYa → Capa3 DolarAPI → snapshot; verificación §5.2 + estatus por divisa + provider real por tasa + usdDerivedRate + Oficial Referencial en conversor + cop-avg/eur-usd + alertas solo vivas + diagnóstico con capas; hallazgo whenComplete-flecha auto-interbloqueo cerrado; pub get/analyze/test (556)+gate OK · 9_CLOSE
2026-12-19 · DONE · v59 los diez ajustes del dueño: huella fuera por completo (service+local_auth+puerta+candado+campos, respaldos tolerantes), tasa del PAR en el selector + hoja de pares por TIPO referencial (Oficial/Mercado/Promedio puente-USD + Manual del par, sin patas del dólar), «Mañana» fuera y finde con la última tasa publicada (calendario contorneado + sello del día real), precisión local del conversor + «Aplicar en toda la app» en Ajustes (default redondeo), libro de Productos sin semillas, tope sobre la lista con % + aviso configurable (default 90) + pop-up de exceso en 4 puntos de alta, VeStickyBar oculta con teclado, Cashea solo país VE, subtítulos fuera de todos los headers y fila de tasa sin barra lateral; gate visual VLM OK (falso positivo del teclado descartado con recorte; microcopy del tope fuera) · analyze 0 · 566 tests OK (554 + 12 v59 · gate OK) · 9_CLOSE
