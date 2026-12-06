# HALLAZGOS v41 — Revisión Goldfish (código · configuración · dependencias · visual · zoom-out)

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-06 · **Versión de entrada:** 1.18.0-beta+63 (visible 40)
**Alcance:** 5 Goldfish EGM en paralelo con contextos frescos y read-only
(`codebase-details` · `config` · `deps` · `design-critic` · `zoom-out`), sin memoria de
la conversación. El Elephant aplicador es esta misma ronda v41. Entrada adicional:
scanners del propio repo — `flutter-unslop` (score base 37/100) y `unbland/craftlint`
(FAIL 80 · WARN 54 · REFLEX 1013) — ejecutados sobre `lib/`.

**No repetidos:** todo lo resuelto en HALLAZGOS_v40 se verificó por muestreo en código
(ver por sección); los escalados al dueño de v40 (VIS-8, VIS-12, C-3, COD-1-resto-P2P,
ZOO-15, ZOO-17) siguen escalados y no se re-reportan como hallazgo nuevo.

---

## A · Código y sala (Goldfish codebase-details)

### COD-1 · P1 — El relay difunde `room_event` de CUALQUIER miembro a todos y el controlador aplica todo evento entrante como si viniera del anfitrión
**Evidencia:** `server/lista-sync/index.ts:167-171` reenvía lo que emite cualquier socket
del room; `create_room` no guarda al creador. `lib/room/room_controller.dart:534-593`
aplica `members`/`role_change`/`your_role`/`kicked`/`room_closed`/`room_renamed` sin
comprobar origen; `:707-755` adopta `host_transfer` ajeno con PIN; `:679-681` los
invitados aplican `item_*` que en Servidor nunca pasó por el anfitrión (el fix COD-7/v40
queda saltado de lado a lado). **Efecto:** quien tenga el roomId (público por diseño,
QR/anuncio) emite `kicked`/`role_change`/`host_transfer` y vacía o secuestra la sala sin
PIN. **Fix:** en `create_room` guardar el socketId del creador; en `room_event`, si el
emisor no es el creador, reenviar SOLO al creador (estrella sobre el relay).

### COD-2 · P1 — El relevo automático por silencio está roto en los 3 transportes P2P: el `host_transfer` del reclamante nunca llega a los demás
**Evidencia:** `room_controller.dart:930-957` `_claimHost` envía por `sendTo`, pero
`nearby_hub.dart:323`, `bt_hub.dart:314` y `lan_hub_vm.dart:479` degradan el
`emitTo` de un invitado a `emit` (solo alcanza al anfitrión). El fix v40/COD-4 (reset de
`_lastPulseMs`, `:745-749`) nunca corre en P2P; con ≥2 coprops el split-brain es
determinista. `test/room_test.dart:98-105` (`FakeLink`) no puede verlo. **Efecto:** §6
promete «la sala no cae» y en Cerca/BT/WiFi se parte en silencio. **Fix:** en
`_watchdog`, si `_mode != servidor`, no reclamar: camino `host_lost` honesto
(= `leave()` con error humano) + §6 actualizada (relevo exclusivo de Servidor, donde el
relay re-enruta).

### COD-3 · P2 — El anfitrión que recibe un `host_transfer` ajeno no se degrada: queda un segundo anfitrión con timers vivos
**Evidencia:** `room_controller.dart:742-755` rama «otro miembro lleva la sala»: solo
`_applyMembers` + `_lastPulseMs`; no toca `_isHost` ni los timers. **Fix:** si `_isHost`:
`_isHost = false; _myRole = 'editor';` y rearmar timers de invitado antes de `_applyMembers`.

### COD-4 · P2 — El outbox sobrevive al reinicio de la app y se vacía dentro de la PRÓXIMA sala (fuga entre salas)
**Evidencia:** `room_controller.dart:1376-1381` solo `leave()` limpia; `dispose()`
(`:1404-1420`) no. `store.dart:1158-1170` hidrata la cola en cada arranque;
`:833`+`:1326-1344` `flushOutbox` al recibir `welcome` dispara `item_*` VIEJOS contra la
sala NUEVA. **Fix:** estampar `'roomId'` al encolar; `flushOutbox` solo envía lo de la
sala actual; limpiar el outbox al entrar de nuevo (`create()`/`join()`).

### COD-5 · P2 — Tres textos visibles mandan a un botón «Finalizar compra» que no existe (es «Cerrar compra» desde v39)
**Evidencia:** botón real `lista_screen.dart:376` «Cerrar compra»; citas viejas:
`tickets_screen.dart:278`, `insights_panels.dart:566`, `app_tips.dart:102` (el título de
la hoja `checkout_modal.dart:46` es «Finalizar compra» y el pie «Guardar compra»: se
queda). **Fix:** unificar las 3 citas a «Cerrar compra».

### COD-6 · P3 — Claves muertas `code`/`emoji` en el anuncio de escaneo Nearby (siempre vacías desde F12)
**Evidencia:** `nearby_hub.dart:281,284` — `meta['c']`/`meta['e']` nunca existen
(`_adName():103-111`); nadie las consume. Docstring `:48-49` aún las promete. **Fix:**
borrar las claves y actualizar el docstring (se funde con ZOO-2).

### COD-7 · P3 — «escribiendo…» se casa por NOMBRE, no por id: homónimos encienden juntos y el propio autor se ve escribir
**Evidencia:** `room_controller.dart:509-515` (`names.contains(m.name)`) vs `:1009-1016`
(host difunde `{'names': [...]}`) — y `_allMembers` incluye al propio escritor. **Fix:**
difundir `{ids: [...]}` y casar por `m.id`, saltando `_myPeerId`.

### COD-8 · P3 — `room_full` dice «(10 personas)» pero la sala llena tiene 11 (anfitrión + 10 invitados)
**Evidencia:** `room_transport.dart:487` vs `index.ts:61-63` (MAX_MEMBERS = 11). **Fix:**
«La sala está llena (10 invitados y el anfitrión)». (= ZOO-9)

### COD-9 · P3 — `RoomMember.online` es estado muerto: siempre `true` tras el barrido
**Evidencia:** `room_controller.dart:1001-1002` (miembros mudos se ELIMINAN, jamás se
marcan offline); `room_transport.dart:523/530/537/854-858` lo parsea/serializa/difunde.
**Fix:** retirar el campo (menos peso por difusión) — la Sala Viva no lo pinta.

## Verificado sin problemas (A)
Fixes v40 intactos (roomId al join, create exige enlace vivo, reset del reloj, `_joinedPin`
en relevo, sanitizePatch, viewer gate, RNG seguro, typing circuito, `disableReconnection`);
gate 4/4 de versión (`quality_gate.sh:33-53`); relay v40 (`exists`, codeHash, tope 16 KB);
store idempotente por id; motor de tasas (respaldos nunca pisan, merge SSE puro, memo 30 s);
RatesPoller offline real; alertas con claims por día; checkout snapshot + mounted guard.

---

## B · Configuración, CI y estructura (Goldfish config)

### CONF-1 · P2 — §4.16 manda «Flutter SIEMPRE última stable» pero CI fija 3.47.4; main ya fijó 3.47.5 con la justificación que aquí falta
**Evidencia:** `MVP-CRUD.md:82` y `ci.yml:4` vs `ci.yml:27`/`build.yml:88` (3.47.4). En
main, `510385d`: «ci: fijar Flutter 3.47.5 en CI y Build (material.dart deprecado en
3.50)» — la stable del runner rompía el gate. **Fix:** portar la decisión (3.47.5 +
comentario) a esta rama tras verificar el gate local, y reescribir §4.16 + comentario de
`ci.yml` a la realidad vigente.

### CONF-2 · P2 — La paleta pre-166da8f sobrevive en el splash real de Android (drawable-v21) y en todo web/
**Evidencia:** token canónico `theme.dart:44` `bgLight #FAFAFA` · `:55` `bgDark #08080A`;
`drawable-v21/launch_background.xml:6` pinta `#F7F8F9` (y su `:3` afirma «= bgLight» en
falso) — v26 arregló `values/` y `drawable-night/` pero nunca `-v21`, que GANA en todos
los dispositivos (minSdk 24); `web/index.html:17,18,45,62` (`#F7F8F9` claro y `#121417`
oscuro) y `web/manifest.json:6`. **Fix:** 4 líneas — `#FAFAFA` claro, `#08080A` oscuro,
comentario corregido.

### CONF-3 · P2 — skills-lock: la «convención de hash verificable» v40 solo cuadra en 5 de 62 skills locales
**Evidencia:** `.agents/skills/README.md:7` promete SHA-256 del SKILL.md; verificación
real: 57/62 no cuadran (ej. `caveman`, `brandkit`, `flutter`). El conteo 67/67 sí cuadra.
**Fix:** regenerar los 57 `computedHash` con `sha256sum` (script de una pasada).

### CONF-4 · P2 — Sin tag ni Release desde v22.4: 16 builds sin publicar y el canal documentado sirve beta+47 del 2026-10-24
**Evidencia:** último tag de la línea `v1.14.4-beta+47` (2026-10-24); `build.yml` solo
publica con tags `v*`; el actualizador in-app compara contra releases (max 47). **ESCALADO
AL DUEÑO** (el timing de release es suyo): cortar tag `v1.18.0-beta+63+` o desmentir el
«Descarga actual» del README.

### CONF-5 · P3 — Los workflows disparan para `safe/v1.1.0-dp4-paridad`, rama que no existe en origin; `pull_request` solo hacia main
**Evidencia:** `ci.yml:9`/`build.yml:35` vs `git branch -r` (solo main y la rama activa).
**Fix:** retirar la referencia muerta y añadir `v1.1.0-dp4-paridad` a `pull_request`.

### CONF-6 · P3 — main es la rama por defecto y está 276 commits atrás: el escaparate público muestra la línea GUI vieja
**ESCALADO AL DUEÑO:** política de fast-forward de main en cada cierre de versión (nunca
merge a ciegas). Único commit de main con valor para portar: `510385d` (CONF-1).

### CONF-7 · P3 — Comentarios de config con referencias fuera de época
**Evidencia:** `build.yml:15` y `limpieza-artefactos.yml:7` citan «AGENT.md Regla 9»
(inexistente); `app/build.gradle.kts:9` cita «AGENT.md §5»; `github_releases.dart:3`
documenta «+ el AAB» (retirado v31); `MainActivity.kt:16` cita «Widgets.kt»
(es `BcvWidgetProvider.kt`). **Fix:** 5 líneas de comentario.

### CONF-8 · P3 — La capa nativa documenta el QR v19.8 `valorave://sala?c=CODE`: contradice §6 («el código NUNCA viaja en el QR»)
**Evidencia:** `MainActivity.kt:19-20` y `AndroidManifest.xml:82`. Formato real:
`?r=ROOMID&n=…&h=…&m=…&p=0|1` (PROTOCOLO_SALA §2). **Fix:** actualizar los 2 comentarios.

### CONF-9 · P3 — server: «Node también funciona», pero `npm start` ejecuta Bun (= ZOO-8)
**Evidencia:** `package.json` `"start": "bun run index.ts"` vs `server/README.md:14` y
`README.md:37-38`. **Fix:** añadir `start:node` (Node ≥ 23.6 ejecuta TS por strip-types)
y ajustar la frase, o declarar Bun único requisito.

### CONF-10 · P3 — Archivos estándar ausentes: `.gitattributes`, `.editorconfig`, dependabot; keystore example sin ruta
**Evidencia:** sin normalización de finales de línea (clones Windows corrompen los .sh);
sin aviso automático de updates de actions; `keystore.properties.example` no dice que el
.keystore va en `android/app/`. **Fix:** `.gitattributes` (`* text=auto`, `*.sh eol=lf`,
binarios), `.editorconfig`, `.github/dependabot.yml` (github-actions, semanal) y la línea
del example.

### CONF-11 · P3 — iOS dormante e incoherente: cero `NS*`, «Valorave» en vez de «ValoraVE», bundle id ≠ applicationId
**Evidencia:** `Info.plist` sin ninguna llave de uso de cámara/biometría/BT pese a los
plugins; `CFBundleDisplayName` «Valorave»; `PRODUCT_BUNDLE_IDENTIFIER
ve.valorave.valorave` vs `ve.valorave.app`. **Fix mínimo:** las llaves NS* con texto
es-VE + DisplayName «ValoraVE» + nota en README («iOS: sin soporte, plantilla»); el
bundle id queda registrado como deuda de plataforma no objetivo.

### CONF-12 · P3 — `enableJetifier=true` legado y wrapper `-all` en vez de `-bin`; gradlew no versionado sin explicación en el repo
**Evidencia:** `gradle.properties:3` (innecesario desde AGP 7; todas las deps son
AndroidX); `gradle-wrapper.properties:5` `-all.zip`; `android/.gitignore` ignora
`gradlew`/wrapper.jar. **Fix:** retirar Jetifier tras build verde, `-bin`, y documentar
por qué no se versiona el wrapper.

## Verificado sin problemas (B)
pubspec↔lock coherentes (188 paquetes); paso 4/4 del gate real (63−23=40); workflows con
actions en mayores vigentes, permisos mínimos, cero secretos hardcodeados; manifest
main/debug/profile coherentes y tabla de permisos del README completa; FileProvider con
autoridad propia; server espejo exacto de PROTOCOLO_SALA v40; web/ estructuralmente sano;
bitácoras al día y rotación correcta; LICENSE propietaria coherente.

---

## C · Dependencias, permisos y assets (Goldfish deps)

### DEPS-1 · P1 — socket_io_client 2.0.3+1 (engine.io 3) ↔ servidor socket.io ^4.7.5 (engine.io 4) sin `allowEIO3`: el handshake del modo Servidor probablemente muere
**Evidencia:** `pubspec.yaml:52` pin exacto 2.0.3+1; `package.json:12` ^4.7.5;
`index.ts:44-53` `new Server(...)` SIN `allowEIO3: true`. Cero tests de handshake real
(rg en test/ e integration_test/). El README del servidor documenta que el modo llevó 20
versiones roto «por dialectos». **Efecto:** todo lo reconstruido en v40 queda inalcanzable
en campo. **Fix mínimo (sin tocar dependencias):** `allowEIO3: true` (1 línea, acepta
clientes 2.x y 3/4.x) + smoke test real documentado. La vía larga (subir el cliente a 3.x)
exige orden del dueño.

### DEPS-2 · P2 — `cupertino_icons` declarada y jamás usada (0 imports en lib/, test/, server/)
**Fix:** borrar la línea + `pub get`.

### DEPS-3 · P2 — 7 assets muertos ≈112 KB empaquetados en cada build: `assets/brand/` completo (110 KB) y 4 banderas sin país (ar, bo, ec, pe)
**Evidencia:** pubspec declara los DIRECTORIOS enteros; cero referencias en código/web/
android (el launcher usa mipmap/ propios; el splash web es tipográfico). Banderas usadas:
ve, us, eu, co, br, mx (`ui.dart:95-100`). **Fix:** borrar los 7 archivos.

### DEPS-4 · P2 — SpaceGrotesk `w600` imposible: la familia declara 500/700; 3 sitios piden semibold y renderizan Bold en silencio
**Evidencia:** `pubspec.yaml:122-127`; piden w600: `converter_screen.dart:1053`,
`ve/controls.dart:1024`, `ui.dart:2045`. El matching resuelve a 700. **Fix:** normalizar
a w700 en los 3 sitios (cero delta visual — ya se ve Bold) y dejar el 500 solo para PDF.

### DEPS-5 · P3 — iOS sin ninguna llave `NS*UsageDescription` (= CONF-11): crash al primer uso de cámara si alguien compila para iOS
**Fix:** con CONF-11.

### DEPS-6 · P3 — server/lista-sync sin lockfile: el relay se despliega sin versión reproducible
**Fix:** commitear `package-lock.json` (npm) junto al smoke test de DEPS-1.

### DEPS-7 · P3 — quick_actions: «los 4 shortcuts del manifest de la PWA» — el manifest web NO tiene sección `shortcuts`
**Evidencia:** `quick_actions.dart:2`, `pubspec.yaml:67` vs `web/manifest.json` (sin
`shortcuts`). **Fix:** añadir la sección `shortcuts` (4 entradas con icono y url) — la PWA
gana usabilidad — y precisar los comentarios (el origen es el servicio nativo).

### DEPS-8 · P3 — §trap 3 dice que el override evita «NDK 2.4 GB», pero el build pina un NDK igual
**Evidencia:** `pubspec.yaml:135-138` vs `app/build.gradle.kts:24-26`. El beneficio REAL
vigente: grafo sin `jni` (verificado, 0 entradas en el lock) y path_provider en Kotlin
puro. **Fix:** reescribir el comentario con la justificación vigente.

## Verificado sin problemas (C)
41/42 dependencias directas con uso real verificado por import; override
path_provider_android vigente y cero `jni` en el lock; lock coherente; 15/15 permisos
Android con uso real y sin usos sin permiso; manifests debug/profile limpios; tabla de
permisos del README sin regresión; 27/27 png de bancos referenciados; 7/7 TTF en uso
(JetBrainsMono es VF real y su doble declaración es correcta); socket.io del server en
línea mantenida.

---

## D · Visual y accesibilidad (Goldfish design-critic)

### VIS-20 · P1 — Píldora de precisión del Conversor: golpe de ~22 px (WCAG 2.5.8 < 24) en el único toggle de decimales
**Evidencia:** `converter_screen.dart:863-887` padding v4+texto 11 ≈ 22 px de alto.
**Fix:** `SizedBox(44×44, Center)` + `GestureDetector(opaque)` — patrón VeChip.

### VIS-21 · P1 — «Reintentar» del banner de salud y acción del toast: TextButton con `Size.zero + shrinkWrap` ≈ 19 px
**Evidencia:** `ui.dart:2155-2164` (RateHealthBanner, arriba de TODA la app) y
`ui.dart:2324-2334` (acción del toast unificado). **Fix:** envolver en `SizedBox(height:
44, Center)` o padding vertical 12 sin shrinkWrap.

### VIS-22 · P2 — ChipTag: gemelo del VeChip sin golpe 44 ni Semantics, usado como selector PRINCIPAL en 6 sitios
**Evidencia:** `ui.dart:482-509` (`Container(height: 28)` sin caja 44) vs
`controls.dart:525-548` (VeChip con 44 + Semantics). Usos: selector de país
(`settings_sections.dart:36`), precisión (`settings_screen.dart:397`), alertas
(`settings_alertas.dart:84,161`), canasta (`insights_panels.dart:459`). **Fix:** migrar
los 6 call-sites a VeChip y retirar ChipTag (API 1:1).

### VIS-23 · P2 — Historial: fila de chips de periodo CLAMPA el golpe 44 de VeChip a 30 px
**Evidencia:** `history_screen.dart:180-200` `SizedBox(height: 30)` alrededor de VeChip;
el patrón correcto vive en `products_screen.dart:269-310`. **Fix:** alto 44.

### VIS-24 · P2 — Bienvenida: puntos de paginación INVISIBLES (1.17:1 claro · 1.26:1 oscuro) y golpe 22×22 sin Semantics
**Evidencia:** `welcome_screen.dart:608-627` punto inactivo `outlineVariant` sobre papel;
activo en tinta (se ve). **Fix:** inactivo `onSurfaceVariant` (4.63:1), caja ≥44,
`Semantics(button, label 'Paso N')`.

### VIS-25 · P2 — Command palette: placeholder a 3.61:1 en claro (13.5 px)
**Evidencia:** `command_palette.dart:313-320` `onSurfaceVariant.withValues(alpha: .85)`
sobre card. **Fix:** `onSurfaceVariant` pleno (4.83:1), igual que VeInput (VIS-9/v40).

### VIS-26 · P2 — Sidebar: «Buscar…» a 4.40:1 en claro y el trigger sin Semántica de botón
**Evidencia:** `main_shell.dart:546-587` mutedForeground sobre muted. **Fix:** tinta
atenuada sobre tonal (~8:1) y `Semantics(button: true, label: 'Buscar')`.

### VIS-27 · P2 — visual_gate: 6 goldens SOLO en claro; Sala Viva, Ajustes e Historial sin golden
**Evidencia:** `visual_gate_test.dart:288` único tema; rutas stubbeadas `:254-269`; los
P1 dark de v40 eran invisibles para este gate. **Fix:** añadir variantes dark + sala viva
+ ajustes al harness.

### VIS-28 · P3 — Púrpura Zelle crudo `Color(0xFF6D1EDB)` fuera de tokens (VIS-16/v40 sin aterrizar ni escalar)
**Evidencia:** `cuentas_pago_movil.dart:528`. **Fix:** `kZelleBrand` en `banks_ve.dart`.

### VIS-29 · P3 — Cinco comentarios describen la escala vieja (radio 14 · 10.5 · 10 px): semilla de re-drift
**Evidencia:** `rate_sheet.dart:264-265`, `export_sheet.dart:199-200`, `main_shell.dart:766`,
`ve/controls.dart:1348`, `command_palette.dart:456`. **Fix:** actualizar a los valores
reales (20 · 11).

### VIS-30 · P3 — Tres componentes muertos en ui.dart (SectionTitle — con el patrón sub-44 de VIS-21 dentro —, SegmentedChips, SheetHeader)
**Evidencia:** `ui.dart:562-633`, `:513-541`, `:2596-2627`; 0 usos en lib/ y test/.
**Fix:** retirarlos (cero llamadas que romper).

## Scanners (registro de la Fase 2)
- flutter-unslop: **37/100** — tells U04 (inline fontSize), U05 (spacing off-grid), U03
  (colores hardcode en export/scanner overlays). Las clases U04/U05 coinciden con el
  escalado VIS-12 (normalización de escala) — no se duplican.
- unbland/craftlint: **FAIL 80** (F3 colores crudos 77 en 9 archivos — mayormente
  artefactos de exportación/overlays de cámara documentados; **F6 IconButton sin tooltip
  3 en 2 archivos — SÍ se corrigen esta ronda**) · WARN 54 (F2 <48dp: el estándar del
  producto es 44 con visual 32 §9) · REFLEX 1013 (R7/R8 = clase VIS-12 escalada).

## Verificado sin problemas (D)
Fixes v40 presentes (toast, QR oscuro, checkbox/toggle 44, foco, danger, placeholders,
BRL, Legal); semántica de pestañas/segmented/keypad/gráficos; estados loading/empty/error
honestos en todos los módulos; ~30 pares de contraste calculados OK; cero sombras
decorativas; iconografía Lucide consistente; copy es-VE coherente.

---

## E · Zoom-out y drift documental (Goldfish zoom-out)

### ZOO-1 · P1 — ZOO-4 de v40 declarado «aplicado» pero la bitácora sigue sin v38 ni v34
**Evidencia:** `HALLAZGOS_v40.md:876-877` declara ZOO-4 aplicado; `CHANGELOG.md` sin
sección v38 (solo v40/v39/v37); `PROGRESS_WARM.md` sin líneas v38/v34 (grep = 0 en los
tres niveles). **Fix:** commit solo-añadir: sección v38 breve en CHANGELOG (lo realmente
aplicado: SSE, umbral, deep links…) + líneas v38/v34 en WARM + rotación.

### ZOO-2 · P1 — «Salas cercanas» en Cerca está MUERTO: el anuncio Nearby nunca lleva `r` (roomId) y `_onAd` descarta todo
**Evidencia:** `nearby_hub.dart:278-286` arma el ad SIN `r` (y `meta['c']` siempre null);
`room_controller.dart:1224-1225` `if (roomId.isEmpty) return;` — `foundRooms` siempre
vacío en Cerca. LAN sí propaga `r`, BT lo fabrica. §3 de PROTOCOLO_SALA y §6 lo prometen.
**Fix:** añadir `'r': meta['r']` al ad (+ retirar las claves muertas de COD-6) + test con
`debugInjectAd`.

### ZOO-3 · P2 — ESC-14 quedó medio aplicado: «Regístrale precio primero» sigue sin artículo en la Lista
**Evidencia:** `product_sheet.dart:520` ✓ vs `lista_screen.dart:1622` ✗. **Fix:** una
línea.

### ZOO-4 · P2 — README fila «Más»: dice que Historial «vive en sus sitios» — vive en Más desde v36
**Evidencia:** `README.md:33` vs `more_screen.dart:39-44` y `GUIA_DE_LA_APP.md:26`.
**Fix:** «Productos, Tickets, Historial, Ajustes, Actualizaciones y Privacidad (Análisis,
Sala y Cuentas viven en sus sitios)».

### ZOO-5 · P2 — La divulgación de endpoints está incompleta: faltan Frankfurter, CoinGecko y el worker CalculaYa
**Evidencia:** `README.md:87-89` y `legal_screen.dart:38-41` vs `board.dart:545,506,286`
(tres dominios activos). Para un producto «sin telemetría, sin nube», la lista de terceros
debe ser completa. **Fix:** completar ambas enumeraciones + Frankfurter a §3.

### ZOO-6 · P2 — PROTOCOLO_SALA §3 documenta un formato de anuncio P2P que no es el de NINGÚN transporte
**Evidencia:** `PROTOCOLO_SALA.md:33-35` (mezcla prefijo LAN con claves Nearby + port).
Real: Cerca `VALORAVE|{r,n,p,h}` (`nearby_hub.dart:27,103-111`) · WiFi
`VALORAVE2|{r,port,name,host,emoji,pub}` (`lan_hub_vm.dart:25,199-206`). El docstring
`nearby_hub.dart:102` aún dice que el anuncio lleva el CÓDIGO (contradice §5/§6).
**Fix:** tabla con los 2 formatos reales + docstring corregido.

### ZOO-7 · P3 — MVP-CRUD §9 (Ajustes) cita «Cuentas y Pago Móvil»; la sección se llama «Cuentas y cobro» desde v30
**Evidencia:** `MVP-CRUD.md:173` vs `settings_screen.dart:96`. **Fix:** unificar.

### ZOO-8 · P3 — «Node también funciona»: `npm start` ejecuta Bun (= CONF-9)
### ZOO-9 · P3 — «room_full (10 personas)» con cupo de 11 (= COD-8)

## Verificado sin problemas (E)
Coherencia de versión completa (pubspec ↔ version.dart ↔ CHANGELOG ↔ gate 4/4); muestreo
de fixes v40 declarados: COD-1..20, ESC-1..29 y VIS aplicados presentes en código (los
faltantes van arriba: ZOO-1, ZOO-3); verdad funcional muestreada § por §; bitácora y
rotación al día; barrido ortográfico es-VE sin más errores fuera de los reportados.

---

## Escalado al dueño (esta ronda)

- **CONF-4**: cortar tag `v1.18.0-beta+6x` y publicar Release, o desmentir el «Descarga
  actual» del README (16 builds sin publicar desde v22.4).
- **CONF-6**: política de fast-forward de `main` al cierre de cada versión.
- **DEPS-1 (vía larga)**: subir `socket_io_client` de 2.0.3+1 a la línea 3.x (cambio de
  dependencia — AGENT.md exige orden).
- **COD-1-resto/ZOO**: sonda `WHO` por hash de código para unirse A MANO en Cerca/WiFi
  (pendiente de v40, sigue).
- De v40, siguen pendientes: **VIS-8** (VeBtn.sm 44 vs cabeceras), **VIS-12** (escala
  canónica completa: los REFLEX R7/R8 del craftlint), **C-3** (calendario devaluación),
  **ZOO-15** (lectura del hot tras rotar), **ZOO-17** (taste-skill duplicadas).

---

## Verificación

- `flutter analyze` (Flutter **3.47.5** · Dart 3.13.4 — el nuevo pin del CI,
  verificado localmente antes de cambiar el workflow): **0 issues**.
- Suite completa: **405/405 verdes** (401 base + 4 netos: 5 tests nuevos de
  sala v41 y ajustes de protocolo).
- `quality_gate.sh`: **VERDE** (analyze 0 · suite · lib/ limpia · versión
  1.18.0-beta+64 · visible 41 = 64 − 23 · cabecera al día).
- Smoke del relay (`server/lista-sync/smoke.mjs`, con el cliente socket.io
  2.x — el mismo que la app): **10/10** — handshake engine.io v3
  (allowEIO3), estrella (un invitado SOLO habla al anfitrión; sin difusión
  lateral), `kicked` fraguado descartado, `host_transfer` fraguado con el
  titular VIVO bloqueado (y el titular sigue difundiendo), relevo con
  titularidad al caer el titular.
- Gate visual: **12 goldens** (claro + oscuro + Sala Viva + Ajustes +
  Historial) regenerados y auditados con VLM. Triaje de los señalamientos:
  «1» del conversor y estado vacío del Inicio = falsos positivos (verificados
  con recortes enfocados); fechas cruzadas = artefacto del arnés (datos con
  fecha fija vs `DateTime.now()`); la elipsis de nombres largos = tradeoff
  del diseño vigente (v36 F7: fila de una línea; el nombre completo viaja en
  el `Semantics`). Cero slop nuevo.

## Revisión de diff pre-push (Goldfish adversarial, contexto fresco)

7 hallazgos (3 P1 · 4 P2), todos corregidos ANTES del push:

- **[P1] Titularidad robable con el anfitrión VIVO** (reproducido contra
  el server real): la migración inicial de `creators` aceptaba un
  `host_transfer` fraguado de un invitado con el titular vivo → silenciaba
  al anfitrión real y coronaba al atacante. **Fix**: reclamo EN ESPERA —
  el `host_transfer` de un no-titular nunca se entrega ni migra mientras
  el titular respire; se ejecuta cuando el titular cae (con re-difusión a
  TODA la sala, que además recupera el caso «anfitrión congelado»). El
  smoke creció a 10 checks (ataque bloqueado + titular sigue difundiendo +
  relevo al caer).
- **[P1] CONF-1 a medias**: un MultiEdit fallido dejó build.yml en 3.47.4
  y §4.16 sin reescribir mientras el cierre lo declaraba aplicado. Fix:
  build.yml → 3.47.5 (ambos sitios) y §4.16 reescrita a la realidad del pin.
- **[P1] `node_modules/` sin .gitignore**: el `npm install` del smoke dejó
  644 archivos a un `git add .` del repo. Fix: `node_modules/` en .gitignore.
- **[P2] Golden de Sala Viva de una sola persona**: el fixture inyectaba
  hello sin PIN a una sala con candado → Ana rebotaba `bad_pin` y la
  captura no mostraba la vista multi-persona. Fix: el hello lleva el PIN;
  golden regenerado.
- **[P2] Clave `emoji` muerta en el anuncio LAN** (hermana de COD-6, que
  solo limpió Nearby): fuera del payload y del escáner; el doc ya la omite.
- **[P2] Typing con clave muerta**: `{'id': myId}` → `{}` (el transporte
  porta la identidad en `from`).
- **[P2] quick_actions citaba §12.2/§14** (lo correcto: §12.1).

### Aplicado por el Elephant (v41)

- **A · código**: COD-1 (estrella sobre el relay + guardas del anfitrión:
  gobierno ignorado, puerta de miembros) · COD-2 (relevo honesto en P2P +
  §6/§6.5 de PROTOCOLO_SALA) · COD-3 (cerrado por el guarda de COD-1: el
  anfitrión jamás abdica por mensaje) · COD-4 (outbox sellado por sala) ·
  COD-5 (3 citas a «Cerrar compra») · COD-6+ZOO-2 (aviso de Nearby con `r`;
  claves muertas fuera) · COD-7 (typing por id) · COD-8/ZOO-9 (cupo real) ·
  COD-9 (`online` fuera).
- **B · configuración**: CONF-1 (CI/Build 3.47.5 + §4.16 veraz) · CONF-2
  (splash drawable-v21 + web con el papel del tema) · CONF-3 (57 hashes
  regenerados) · CONF-5 (safe/ fuera + PR a la rama activa) · CONF-7 ·
  CONF-8 · CONF-9/ZOO-8 (`start:node` + frase honesta) · CONF-10
  (.gitattributes/.editorconfig/dependabot + ruta del keystore) ·
  CONF-11/DEPS-5 (NS* iOS + «ValoraVE») · CONF-12 (jetifier fuera + -bin).
- **C · dependencias**: DEPS-1 (allowEIO3 + smoke 10/10 + devDep del cliente
  para el smoke) · DEPS-2 (cupertino_icons) · DEPS-3 (7 assets muertos) ·
  DEPS-4 (w700 ×3) · DEPS-6 (package-lock del servidor) · DEPS-7 (shortcuts
  de la PWA) · DEPS-8 (§trap 3 veraz).
- **D · visual**: VIS-20 · VIS-21 · VIS-22 (6 migraciones a VeChip + ChipTag
  retirado) · VIS-23 · VIS-24 · VIS-25 · VIS-26 · VIS-27 (gate dark + 3
  pantallas reales) · VIS-28 (kZelleBrand) · VIS-29 (5 comentarios) · VIS-30
  (3 componentes muertos) + F6 craftlint (tooltips de steppers).
- **E · zoom-out**: ZOO-1 (CHANGELOG v38 + líneas v38/v34) · ZOO-2 · ZOO-3 ·
  ZOO-4 · ZOO-5 · ZOO-6 (formatos reales) · ZOO-7 · ZOO-8 · ZOO-9.

### Escalado al dueño (v41 — final)

- **CONF-4**: cortar tag `v1.18.0-beta+64` y publicar Release (16+ builds sin
  publicar desde v22.4; el actualizador in-app compara contra 47) o desmentir
  el «Descarga actual» del README.
- **CONF-6**: política de fast-forward de `main` (276 commits atrás).
- **ELE-1 (nuevo, hallado por el Elephant durante la ejecución)**: el
  traspaso VOLUNTARIO en P2P entrega los datos, pero el hub muere con su
  anfitrión — la sala termina en `host_lost` para todos. Misma raíz
  topológica que COD-2; requiere malla en los hubs o evolución de §6.
- **COD-1 residual**: firmar la identidad del anfitrión en los eventos de
  gobierno. Tras la revisión de diff, la ventana con el titular VIVO quedó
  CERRADA (reclamo en espera); el residual es la toma de control tras la
  muerte del titular por quien solo tenga el roomId (primera llegada gana
  — el mismo nivel de confianza del relevo de la app; requiere evolución
  del protocolo).
- **DEPS-1 vía larga**: subir `socket_io_client` a la línea 3.x.
- De v40, siguen: **VIS-8 · VIS-12 · C-3 · ZOO-15 · ZOO-17**.
