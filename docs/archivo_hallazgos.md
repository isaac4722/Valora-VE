# archivo_hallazgos.md · Índice de hallazgos y pendientes abiertos

> Creado en la limpieza dp4 (2026-12-27, orden del dueño). Los 37 reportes
> `HALLAZGOS_v28–v72.md` que vivían en la raíz fueron retirados: **su
> contenido completo queda en el historial de Git** (`git log --all --
> 'HALLAZGOS_v*.md'`). Este archivo conserva SOLO lo puntual que sigue
> abierto o que conviene no perder de vista; cada entrada cita su ronda de
> origen. Los hallazgos aplicados se ven en `CHANGELOG.md` y en los commits
> de cada ronda.

## Pendientes del dueño (decisiones / escalados)

| Ref | Origen | Estado | Qué es |
|---|---|---|---|
| GF-C13 | v63 · escalado v71 | ABIERTO | Crear el tag `v1.20.0-beta+86` desde la rama kotlin: con v70 es el único tag del canal de respaldo con versión legible y daría «hay novedad» FALSO si `dev-latest` llegara a faltar. Cierra de paso la escalada v63. |
| GF-C22 | v72 (F2) | PROPUESTA ESCRITA | Vía nativa para el WiFi local en chipsets que filtran broadcast: `WifiManager.MulticastLock` + permiso `CHANGE_WIFI_MULTICAST_STATE` + canal en `MainActivity.kt`. Sin permiso nuevo sin orden. |
| A9 | v61 · escalado v71 | ABIERTO | Sal por sala contra el relay (cierre de sala desde el servidor). |
| GF-A5 | v68 · escalado v71 | ABIERTO | Restaurar la frontera global de errores. Decisión de producto asociada (v71 F3): bloquear en vez de avisar la edición local con enlace caído — se eligió avisar sin bloquear. |
| Tofu PIN | harness (escalado v71) | ABIERTO | Tofu del PIN de emojis en goldens (limitación del harness de fuentes, no de la app). |
| GF-C12 | v68 | CERRADO por la limpieza dp4 | Compresión de los hitos de `PROGRESS_COLD.md` — el nivel COLD se retiró en esta limpieza; el historial queda en Git. |
| Duplicados taste | v33 | CERRADO por la limpieza dp4 | «`taste-skill`, `taste-skill-v1` y `gpt-tasteskill` coexisten (regla de consolidación de duplicados): decisión de diseño pendiente del dueño» — resuelto por orden del dueño: las tres (y toda su familia de diseño/anti-slop) se eliminaron en la depuración de `.agents/skills/`. |

## Regla para el futuro

Los hallazgos, auditorías y resúmenes se reportan **en el chat** del turno y
se registran en `PROGRESS.md` / `CHANGELOG.md` según corresponda — está
prohibido crear archivos de reporte sueltos en la raíz (contrato
`AGENTS.md`, sección 5; `.gitignore` bloquea `HALLAZGOS_*.md` y
`AUDIT_*.md`). Si un pendiente necesita seguimiento durable, se agrega a la
tabla de arriba.
