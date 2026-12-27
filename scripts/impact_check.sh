#!/usr/bin/env bash
# ─── impact_check.sh · impacto previo (contrato AGENTS.md §1 y §6.2) ────────
# Uso: scripts/impact_check.sh <archivo>
# Antes de editar un archivo, identifica qué archivos y tests lo importan o
# dependen de él (consumidores), qué importa él mismo (dependencias) y qué
# tests correr. Solo lectura: es información para el paso 2 del flujo.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ $# -ne 1 ]; then
  echo "Uso: scripts/impact_check.sh <archivo>" >&2
  echo "Ej.: scripts/impact_check.sh lib/core/models.dart" >&2
  exit 1
fi

ARCHIVO="$1"
if [ ! -f "$ARCHIVO" ]; then
  echo "impact_check: el archivo '$ARCHIVO' no existe (¿ruta relativa a la raíz del repo?)" >&2
  exit 1
fi

# Import en términos de package: lib/core/models.dart → package:valorave/core/models.dart
PKG="$(grep -m1 '^name:' pubspec.yaml | awk '{print $2}')"
IMPORT="$PKG/$(echo "$ARCHIVO" | sed 's|^lib/||')"

printf '== Impacto de %s ==\n\n' "$ARCHIVO"

printf '== CONSUMIDORES (importan este archivo, en lib/ test/ integration_test/) ==\n'
CONSUMIDORES="$(grep -rln --include='*.dart' -F "$IMPORT" lib/ test/ integration_test/ 2>/dev/null | grep -v -F "$ARCHIVO" || true)"
if [ -n "$CONSUMIDORES" ]; then
  printf '%s\n' "$CONSUMIDORES"
  CONSUMIDORES_N="$(printf '%s\n' "$CONSUMIDORES" | wc -l)"
else
  echo "(ningún archivo lo importa directamente)"
  CONSUMIDORES_N=0
fi

printf '\n== DEPENDENCIAS (lo que este archivo importa del propio paquete) ==\n'
grep -n "package:$PKG/" "$ARCHIVO" | sed "s|.*package:$PKG/|  lib/|" | sed 's|\.dart.*|.dart|' | sort -u || echo "  (ninguna)"

printf '\n== TESTS DEL ENTORNO (tests que tocan el módulo) ==\n'
# Tests con el mismo nombre base (foo.dart → foo_test.dart) o del mismo directorio feature.
BASE="$(basename "$ARCHIVO" .dart)"
DIRECTORIO="$(dirname "$ARCHIVO")"
TESTS="$(ls test/"${BASE}"_test.dart 2>/dev/null; find test -path "*$(basename "$DIRECTORIO")*" -name '*_test.dart' 2>/dev/null | sort -u || true)"
if [ -n "$TESTS" ]; then
  printf '%s\n' "$TESTS"
else
  echo "(sin test directo del módulo; si el cambio es de lib/, la suite completa del gate lo cubre)"
fi

printf '\nResumen: %s consumidor(es) directo(s). Al modificar este archivo: actualiza los\n' "$CONSUMIDORES_N"
echo "consumidores afectados y corre sus tests (contrato AGENTS.md §3 · impacto completo)."
