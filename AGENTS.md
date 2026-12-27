# AGENTS.md · Contrato de Ingeniería y Gobernanza

Este archivo define las reglas universales de trabajo para cualquier IA, agente o colaborador del repositorio.
No describe pantallas ni funciones de producto (esas viven en la documentación del proyecto); solo define **autoridad, límites, flujo obligatorio y compuertas automáticas**.

*(Mantener una sola fuente de verdad mediante symlinks: `CLAUDE.md -> AGENTS.md` y `GEMINI.md -> AGENTS.md`.)*

## 0. Jerarquía de autoridad

1. **Dueño del proyecto (usuario):** tiene la máxima autoridad. Si ordena explícitamente exceptuar una regla, advierte el riesgo en 1–2 líneas y acata la orden dejando constancia breve en el commit o chat. *(Única excepción absoluta: nunca escribir tokens, claves privadas ni secretos en texto plano en el repositorio).*
2. **Este `AGENTS.md`.**
3. **Compuertas automáticas (`exit 0`):** la opinión de un agente nunca aprueba un cambio; solo la evidencia ejecutable.
4. **Documentación y especificaciones formales del repositorio.**
5. **Herramientas, MCPs y skills.**

## 1. Principio de Gobernanza como Código
El texto define **qué** se espera y la infraestructura (`scripts/`, `.githooks/`, linter, CI y Rulesets) **bloquea automáticamente** lo que no cumpla.

| Etapa | Mecanismo | Regla que exige |
| :--- | :--- | :--- |
| **Arranque** | `scripts/bootstrap.sh` | Verifica/instala dependencias, herramientas, MCPs, `skills-lock.json` y activa `.githooks/`. Si falta algo → `exit 1` |
| **Impacto previo** | `scripts/impact_check.sh <archivo>` | Antes de editar, identifica todo archivo y test que importa o depende del módulo modificado |
| **Pre-commit** | `.githooks/pre-commit` | Bloquea secretos, archivos de reporte no permitidos y errores de formato |
| **Pre-push** | `.githooks/pre-push` | Ejecuta el gate de calidad local, análisis estático y tests de módulos impactados |
| **CI / Rulesets** | Workflows remotos requeridos | Bloquea merge/cierre si falla análisis, tests, verificación formal, E2E o build |

## 2. Regla de evidencia (cero falsos positivos)

- Ningún cambio se declara completo sin salida real `exit 0` en las compuertas que apliquen:
  - **Análisis estático y arquitectura:** cero errores de linter y cero violaciones de límites entre capas.
  - **Lógica crítica pura (verificación formal cuando exista `formal/`):** `Lean 4` en CI con validación estricta de kernel y auditoría de axiomas (`sorry`, `admit` o axiomas no estándar prohibidos).
  - **Tests unitarios y de interfaz:** pruebas en verde sin excepciones en tiempo de ejecución ni pruebas vacías.
  - **Pruebas diferenciales y E2E:** verificar que la implementación real coincide con el modelo formal (si aplica) y que los flujos críticos funcionan sin pantallas en blanco ni fallos silenciosos.
- **Regla rojo → verde para bugs:** antes de arreglar un defecto, escribir un test que lo reproduzca en rojo. Solo se da por corregido cuando ese mismo test pasa a verde.
- **Rol de tareas programadas / cron:** no aprueban ni cierran cambios por opinión; ejecutan las compuertas y reportan solo el comando fallido, la ubicación exacta y el test pendiente.

## 3. Reglas de código mínimo y reutilización

- **Una sola pieza por responsabilidad:** antes de crear un componente, helper o abstracción nueva, buscar si ya existe uno reutilizable. Si existe, parametrizarlo y usarlo; **prohibido duplicar**.
- **Impacto completo:** al modificar un contrato, estado o módulo compartido, revisar y actualizar todos los consumidores afectados y correr sus tests.
- **Preferir borrar antes que añadir:** si un cambio toca código repetido o muerto, consolidar o eliminar la copia.
- **Cambios acotados:** una unidad lógica por commit; no mezclar refactors no solicitados con correcciones puntuales.

## 4. Herramientas, MCPs y skills

- **Autenticación:** usar únicamente variables de entorno/secretos del sistema (nunca credenciales en texto plano).
- **Entorno de trabajo:** verificar al inicio que el plugin/flujo de revisión independiente (p. ej. EGM en modo *Goldfish* / *Elephant*), los servidores MCP configurados (p. ej. herramientas de análisis/ingeniería inversa), el verificador formal (`Lean 4`, solo para lógica pura) y las skills registradas en `skills-lock.json` estén operativos.
- **Subordinación:** ninguna skill, plugin o MCP puede sobrescribir este contrato ni crear otra metodología por su cuenta.
- **Cero inflación:** no instalar skills ni dependencias fuera de lo aprobado sin confirmación previa.

## 5. Límites de tres niveles

**Siempre:**
- Seguir el flujo único de la sección 6 sin saltarse pasos.
- Respetar el idioma y las convenciones de commits/documentación del repositorio.
- Reportar hallazgos, auditorías y resúmenes **en el chat**, sin crear archivos de reporte sueltos.
- Corregir errores tipográficos o de redacción detectados en los archivos que se toquen.
- Subir (`push`) cada bloque completado y verificado hasta dejar CI en verde.

**Preguntar primero (salvo orden explícita del usuario):**
- Tras 2 intentos fallidos sin causa clara.
- Antes de agregar nuevas dependencias o skills.
- Antes de eliminar ramas remotas distintas de las protegidas (verificar primero que no tengan commits sin fusionar).
- Antes de alterar esquemas de persistencia o contratos base compartidos.

**Nunca (salvo excepción explícita del usuario; los secretos nunca se excepcionan):**
- Crear archivos sueltos de hallazgos, auditorías o bitácoras duplicadas en la raíz.
- Debilitar tests, silenciar excepciones o relajar reglas de análisis estático para «ponerse en verde».
- Usar `sorry`, `admit` o axiomas no estándar en verificaciones formales.
- Hacer *force-push* sobre la rama principal protegida.
- Introducir mocks en producción, datos inventados o código muerto.
- Commitear tokens, API keys, certificados, keystores o secretos.

## 6. Flujo obligatorio paso a paso

1. **Preparar:** ejecutar `scripts/bootstrap.sh` y confirmar que entorno, herramientas, MCPs, skills y hooks están activos.
2. **Analizar y reproducir (sin sesgo):** leer los archivos reales afectados, ejecutar `scripts/impact_check.sh`, identificar piezas reutilizables existentes y —si es un bug— escribir primero el test que lo reproduce en rojo.
3. **Modelar e implementar:** si afecta lógica crítica pura cubierta por verificación formal, actualizar primero la especificación/teorema; luego aplicar el cambio mínimo reutilizando piezas existentes y actualizando todos los consumidores impactados.
4. **Verificar y entregar:** ejecutar análisis estático, tests (incluidos los de impacto y E2E si aplica), verificación formal (si aplica) y gate de calidad; realizar commit convencional, `push`, esperar CI en verde y dejar constancia mínima (máx. 1 línea) en la bitácora del proyecto si existe.
