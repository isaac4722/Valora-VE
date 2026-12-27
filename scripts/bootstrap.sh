#!/usr/bin/env bash
# ─── bootstrap.sh · compuerta de arranque (contrato AGENTS.md §1) ───────────
# Verifica dependencias y herramientas, valida skills-lock.json contra
# .agents/skills/ (presencia + hash SHA-256 de las skills locales), activa
# .githooks/ y deja el entorno listo. Si falta algo → exit 1.
set -euo pipefail
cd "$(dirname "$0")/.."

paso() { printf '\n== %s ==\n' "$1"; }
fallo() { echo "BOOTSTRAP FALLA: $1" >&2; exit 1; }

paso "1/6 · Herramientas base"
command -v git >/dev/null 2>&1 || fallo "git no está en PATH"
command -v python3 >/dev/null 2>&1 || fallo "python3 no está en PATH (validación del lock de skills)"
command -v flutter >/dev/null 2>&1 || fallo "flutter no está en PATH (CI usa 3.47.5 pineado — docs/DOCUMENTACION.md §4.16)"
command -v dart >/dev/null 2>&1 || fallo "dart no está en PATH"
echo "OK: git · python3 · flutter · dart presentes"

paso "2/6 · Dependencias (flutter pub get)"
flutter pub get || fallo "flutter pub get falló"
echo "OK: dependencias resueltas"

paso "3/6 · skills-lock.json ↔ .agents/skills/"
python3 - <<'PY' || exit 1
import hashlib, json, os, sys
lock = json.load(open('skills-lock.json'))
skills = lock.get('skills', {})
dirs = sorted(d for d in os.listdir('.agents/skills')
              if os.path.isdir(os.path.join('.agents/skills', d)))
problemas = []
for nombre in sorted(skills):
    entry = skills[nombre]
    ruta = os.path.join('.agents/skills', nombre, 'SKILL.md')
    if not os.path.isfile(ruta):
        problemas.append(f"la skill '{nombre}' está en el lock pero falta {ruta}")
        continue
    if entry.get('sourceType') == 'local':
        h = hashlib.sha256(open(ruta, 'rb').read()).hexdigest()
        if entry.get('computedHash') and h != entry['computedHash']:
            problemas.append(f"hash de '{nombre}' no coincide (lock {entry['computedHash'][:12]}… vs disco {h[:12]}…)")
sobran = [d for d in dirs if d not in skills]
if sobran:
    problemas.append(f"directorios sin entrada en el lock: {', '.join(sobran)}")
if problemas:
    print("BOOTSTRAP FALLA: skills fuera de sincronía:")
    for p in problemas:
        print("  -", p)
    sys.exit(1)
print(f"OK: {len(skills)} skills sincronizadas (lock ↔ disco, hashes verificados)")
PY

paso "4/6 · MCPs configurados"
if [ -f .mcp.json ]; then
  python3 -c "import json; json.load(open('.mcp.json'))" || fallo ".mcp.json no es JSON válido"
  echo "OK: .mcp.json presente y válido (servidores MCP del entorno del agente)"
else
  echo "OK: sin .mcp.json en el repo — los MCPs viven en el entorno del agente, nada que verificar aquí"
fi

paso "5/6 · Verificación formal (solo si existe formal/)"
if [ -d formal ]; then
  command -v lake >/dev/null 2>&1 || command -v lean >/dev/null 2>&1 \
    || fallo "existe formal/ pero Lean 4 (lake/lean) no está instalado"
  echo "OK: Lean 4 presente para la lógica pura de formal/"
else
  echo "OK: sin formal/ — no aplica verificación formal (contrato AGENTS.md §2)"
fi

paso "6/6 · Hooks de git (.githooks/)"
[ -x .githooks/pre-commit ] || fallo ".githooks/pre-commit falta o no es ejecutable"
[ -x .githooks/pre-push ] || fallo ".githooks/pre-push falta o no es ejecutable"
git config core.hooksPath .githooks
echo "OK: core.hooksPath = .githooks (pre-commit y pre-push activos)"

printf '\nBootstrap: VERDE (entorno, dependencias, skills y hooks operativos)\n'
