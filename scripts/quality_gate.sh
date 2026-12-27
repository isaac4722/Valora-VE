#!/usr/bin/env bash
# ─── Gate de calidad local (espejo del CI) ──────────────────────────────────
# Contrato AGENTS.md: pub get + analyze + test + auditoría de prohibiciones +
# drift de versión, TODO verde antes de persistir (7_PERSIST). El CI
# (.github/workflows/ci.yml) re-verifica estos pasos en ubuntu-latest +
# Flutter 3.47.5 + Temurin 17.
set -euo pipefail
cd "$(dirname "$0")/.."

paso() { printf '\n== %s ==\n' "$1"; }

paso "1/4 · flutter pub get"
flutter pub get

paso "2/4 · flutter analyze (0 issues)"
flutter analyze

paso "3/4 · flutter test (suite completa)"
flutter test

paso "Auditoría de prohibiciones del contrato en lib/"
# Contrato AGENTS.md (Límites de Tres Niveles): nada de AppStateScope,
# patrones web prohibidos ni mocks en lib/ (los fakes viven en test/,
# detrás de seams).
if grep -rnE 'AppStateScope|ServiceWorker|localStorage' lib/; then
  echo "VIOLACIÓN: patrones web prohibidos en lib/"; exit 1
fi
if grep -rnE 'class +[A-Za-z_]*Mock[A-Za-z_]*' lib/; then
  echo "VIOLACIÓN: mocks en lib/ (los dobles van en test/)"; exit 1
fi
# v61 (Goldfish C-6): la auditoría cubría patrones web y mocks pero NO el
# «jamás commitear tokens/secretos» del contrato (AGENTS.md). \bsecret\b no
# pega con «secreto» de la prosa es-VE; api[_-]?key con Bearer/sk- cubren el
# resto de los patrones de credencial típicos.
if grep -rnE '\bsecret\b|api[_-]?key|Bearer +[A-Za-z0-9]|sk-[A-Za-z0-9]{16,}' lib/; then
  echo "VIOLACIÓN: posible secreto/token commiteado en lib/"; exit 1
fi
echo "OK: lib/ limpia de patrones prohibidos"

paso "4/4 · drift de versión (cabecera ↔ version: ↔ visible = build − 23)"
# v40 (HALLAZGOS COD-8/ZOO-1): el drift mordió tres veces (v36→v39) y el
# paso que lo frenaba solo existía en el mensaje de un commit. Blindado.
V_LINE="$(grep -m1 '^version:' pubspec.yaml | awk '{print $2}')"
BUILD="$(printf '%s' "$V_LINE" | sed -n 's/.*+\([0-9]\+\)$/\1/p')"
CABECERA="$(sed -n 's/^# \([0-9][0-9A-Za-z.+-]*\).*/\1/p' pubspec.yaml | head -1)"
VISIBLE="$(grep -m1 'kAppVersionVisible = ' lib/core/version.dart | sed "s/.*= '\([0-9]\+\)'.*/\1/")"
if [ -z "$BUILD" ] || [ -z "$VISIBLE" ]; then
  echo "VIOLACIÓN: no se pudo leer build (pubspec) o visible (version.dart)"; exit 1
fi
if [ "$((BUILD - 23))" != "$VISIBLE" ]; then
  echo "VIOLACIÓN: visible ($VISIBLE) != build − 23 ($((BUILD - 23)))"; exit 1
fi
case "$CABECERA" in
  "$V_LINE"*) ;;
  *)
    echo "VIOLACIÓN: la cabecera del pubspec ($CABECERA) no cita la versión actual ($V_LINE)"
    exit 1
    ;;
esac
echo "OK: $V_LINE · visible $VISIBLE ($BUILD − 23) · cabecera al día"

printf '\nGate de calidad: VERDE (analyze 0 · suite verde · lib/ limpia · versión sin drift)\n'
