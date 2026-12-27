# Skills · Catálogo del contrato

Las skills se invocan dentro del flujo obligatorio de `AGENTS.md`
(sección 6), siempre **subordinadas al contrato**: ninguna skill puede
sobrescribirlo ni crear otra metodología por su cuenta (contrato §4). Lee el
`SKILL.md` de cada skill antes de usarla.

## Ubicación y organización

- **Ubicación canónica:** `.agents/skills/<skill-name>/SKILL.md`.
- **Procedencia:** `skills-lock.json` (fuente, commit y hash de cada skill).
- **Hash:** para las skills de `sourceType: local`, `computedHash` es el
  SHA-256 de su `SKILL.md` (verificable con
  `sha256sum .agents/skills/<name>/SKILL.md`; `scripts/bootstrap.sh` lo
  verifica en cada arranque).
- **Instalación:** `npx skills add <owner/repo> --agent universal --yes`
  (mantiene `skills-lock.json`). Sin red npm, clonar y copiar a
  `.agents/skills/<skill>/` y registrar la entrada en el lock.
- **Cero inflación (contrato §4):** no instalar skills fuera de las
  aprobadas sin confirmación previa del dueño. Si una skill requerida no
  está instalada, se registra en `PROGRESS.md` y se aplican sus principios
  manualmente.

## Skills aprobadas (limpieza dp4 · 2026-12-27)

De las 67 skills históricas se conservaron solo las esenciales que no se
solapan ni repiten con el contrato. Las eliminadas (duplicados de
diseño/anti-slop, reportes/flujo redundantes y las que no aplican a la app:
compras in-app, IA, analytics, figma, webview, imagegen, etc.) viven en el
historial de Git si hiciera falta recuperarlas.

| Skill | Cuándo usarla |
|---|---|
| `flutter-performance` | Cuando el encargo toca rendimiento medible: jank, rebuilds innecesarios, memoria, arranque. |
| `flutter-security` | Revisión de superficie de ataque: almacenamiento local, permisos, inyección, transporte, secretos. |
| `flutter-accessibility` | Semántica, contraste, `Semantics()`, navegación por teclado/TalkBack cuando hay UI nueva o tocada. |
| `flutter-testing` | Diseño de tests unitarios/widget/golden para la pieza tocada; complementa `scripts/quality_gate.sh`. |

**Regla de no contradicción:** si una skill sugiere algo que viola los
límites del contrato (`AGENTS.md`), prevalece el contrato.
