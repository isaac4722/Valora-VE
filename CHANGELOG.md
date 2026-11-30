# Changelog

## v37 — Conversor: una línea, todas las tasas y compartir imagen

Ajustes ordenados por el dueño sobre el conversor. Registro en
`HALLAZGOS_v37.md`.

- **Selector**: una sola línea — `BCV` a la izquierda y `hace instantes` a
  la derecha; nada de conversión afuera. El resultado vive en los campos.
- **«≈» fuera**: se eliminó la línea de cifra exacta y sus variables.
- **Swap**: fila de 56 px; el botón 44×44 respira y no colisiona con los
  inputs.
- **Todas las tasas del par**: la hoja muestra BCV, Paralelo, Promedio y
  Manual en USD→VES (antes solo la del plan); en puentes muestra las
  fuentes de cada tramo.
- **Precisión**: «Redondeo / Preciso» en la cabecera, junto al título.
- **Compartir**: solo genera la imagen PNG; el texto queda en Copiar.
- **Identidad visual**: selector, campos y swap comparten la piel
  superficie + hairline + radio de la app.
- Verificación: analyze 0 · 381/381 · quality gate VERDE · gate visual 6/6.
- Versión 1.18.0-beta+61 · visible 38.

## v36 — F1..F12 del dueño: conversor claro, tasas ISO, sala segura

Ciclo de doce frentes ordenado por el dueño sobre la rama dp4. El sandbox
se recicló y se perdió el clon de v35; se reconstruyó el entorno y se
**reaplicaron los hallazgos Goldfish v35** (frescura de la Lista por
`fetchedAt`, clipboard sin etiqueta duplicada, AA del nombre de tasa, pills
sin salto, Sala sin rol duplicado, plurales) junto con F1..F12. Registro
completo en `HALLAZGOS_v36.md`.

- **F1 Botones y espaciado**: `VeStickyBar` sin papel muerto; Bienvenida 60
  px; pies del producto simétricos; puntos acotados al hueco real.
- **F2 Selector de tasas a una línea**: nombre + `1 BASE = N QUOTE` +
  dirección si es puente + frescura; la Lista elimina «· Oficial».
- **F3 Historial en Más**: ruta `/historial`, estado y back intactos.
- **F4 Conversor**: teclas 50 px, selector a una línea, filas
  `[De/A][divisa][símbolo][monto derecha]`, swap centrado; sin scroll.
- **F5 Precisión**: «Redondeo» (2) / «Preciso» (todos), persistente.
- **F6 Fuentes y nomenclatura**: solo las fuentes del par; ISO 4217;
  `docs/NOMENCLATURA_TASAS.md`.
- **F7 Lista**: filas de una línea; tarjeta del total con la piel v34.
- **F8 Producto**: pies simétricos; hojas con inset de teclado; interior del alta agrupado en tres bloques; hero del libro con productos, metas, sin stock y tiendas.
- **F9 Análisis**: `_AnchorIntro` + «Ir a Lista» en Gastos.
- **F10 Ajustes**: «Repetir eventos» (bienvenida, tutorial, avisos, sala); grupos Básico/Personalización/Datos y eventos/Acerca; tarjeta con tile degradado y hairline.
- **F11 Notificaciones**: toque→módulo, `cancelAll`, OEM/reboot, **iOS**
  (`DarwinInitializationSettings` + permisos) y **alarma exacta** del
  recordatorio con `flutter_timezone` + `SCHEDULE_EXACT_ALARM` (fallback a
  WorkManager); `docs/NOTIFICACIONES.md`.
- **F12 Sala**: `roomId` separado del código; QR/anuncio sin código; campo
  de código vacío; **hello como HMAC-SHA256(code|pin, roomId)** y relay con
  `roomId` como clave (el relay no ve el código ni el PIN en uniones por
  QR/anuncio); `docs/PROTOCOLO_SALA.md`.
- Verificación: analyze 0 · 381/381 · quality gate VERDE · gate visual 6/6.
- Versión 1.18.0-beta+60 · visible 37.

## v34 — Ronda de errores del dueño: GUI honesta y código de colores

Ciclo de corrección ordenado por el dueño («verifica que las hayas
aplicado bien, y corrige los errores que presenta la app»), con el
registro de errores observados pantalla por pantalla. Registro detallado
en `HALLAZGOS_v34.md`.

- **Bienvenida reescrita (4 slides)**: la barra inferior es un Stack —
  los puntos van CENTRADOS sobre el eje real de la pantalla y los
  botones «Atrás/Siguiente» viven en cajas gemelas de 110 px (antes los
  puntos flotaban en el hueco entre botones de distinto ancho y se veían
  corridos en los CUATRO slides). Las opciones de tasas del tercer slide
  (leyenda de colores) viven en filas propias separadas por hairlines.
  «Global / USD» lleva la BANDERA DE ESTADOS UNIDOS — era el único chip
  con un ícono suelto. Pilares del «Lo que hace» en tarjetas delineadas
  con icono en tile tintado.
- **Fix «hace 9 horas» (en todas partes)**: el indicador de
  actualización ahora dice cuándo llegó el ÚLTIMO TABLERO
  (`board.fetchedAt`), no cuándo publicó la API (`updatedAt` — BCV
  publica 1 vez al día y el sello quedaba clavado aunque actualizaras a
  mano). Aplicado en Inicio, Tasas, hoja de fuentes y Conversor; las
  manuales conservan su propio reloj.
- **Icono del interruptor de tema centrado (ambos modos)**: el `Row`
  interno de `_VeRawButton` empaquetaba el glifo a la IZQUIERDA cuando
  el ancho está forzado (`VeIconBtn` 40×40) — centrado explícito del
  eje principal; arregla el descentrado en TODOS los botones de icono.
- **Código de colores por tipo de tasa en TODA la UI** (verde oficial ·
  rojo mercado/paralelo · naranja promedio · morado manual): el nombre
  de la tasa se pinta con la tinta de su categoría en Inicio, hoja de
  fuentes, Tasas (propias incluidas) y selector del Conversor; las
  filas seleccionadas llevan un DIFUMINADO del color que se desvanece a
  la derecha + barra de acento. **Etiquetas secundarias fuera**: el
  sello queda solo en icono (la palabra vive en el lector de pantalla) y
  el nombre va solo — «BCV», no «BCV · Oficial». `CategoryLegend`
  reescrita como leyenda del código de colores.
- **Conversor**: notas de conversión RETIRADAS (la pantalla es solo
  cálculo); el selector muestra SOLO el nombre coloreado y la fecha de
  actualización — fuera la línea «1 USD = X» que saturaba; el botón de
  intercambio es un BOTÓN de verdad: caja circular delineada 44×44 con
  superficie opaca (el hairline ya no lo «corta») y la rotación intacta.
- **Inicio**: «Tu mes» y «Actividad reciente» en TARJETAS SEPARADAS con
  la misma piel del héroe (superficie + hairline + radio 16), vacíos
  centrados y jerarquía interna (título → cifra → detalle).
- **Ajustes reescritos**: cada sección vive en su PROPIA tarjeta con
  encabezado de icono en tile tintado + título + pista — la misma piel
  de las tarjetas del Inicio. Lógica H-43 intacta.
- **Sala en Vivo reescrita**: el lobby en tarjetas — «Cómo se conectan»,
  «Tu intención» y «Salas cercanas» cada una en su caja delineada, con
  el botón «Escuchar» en el encabezado de su sección.
- **Lista rejerarquizada**: el total arriba, la CAPTURA justo debajo
  (lo que se hace todos los días), la lista viva después, y la
  configuración (cálculos · presupuesto · Cachea) y las puertas (Sala ·
  Historial, agrupadas con hairline) al final.
- Verificación: analyze 0 errores/avisos · suite al verde (gate local
  con Flutter 3.50; los 72 infos de deprecación del SDK nuevo no
  existen en el 3.47.4 del CI).

## v33 — Revisión Goldfish de textos y documentación

Ciclo de corrección ordenado por el dueño («busca cualquier error o mala
escritura y arréglalo; verifica que todo esté completo; deja solo main y
la dp4»). Cinco revisores sin contexto (EGM Goldfish) auditaron README,
GUIA, contrato, verdad funcional, bitácoras, CHANGELOG completo y strings
de la UI; el elefante verificó cada hallazgo contra el código y ejecutó.
Registro detallado en `HALLAZGOS_v33.md`.

- **UI (13 strings con errores)**: «Nombre y precio válidos» (×4),
  «Zona de peligro», «desde hace más de 15 min» (banner de salud),
  «Antiácido en pastillas» (semilla; «Antiacídico» no existe),
  «Aparecen en Tasas con sus brechas», «Ya están en el libro» (×2); CSV
  con encabezados con tilde — «Código», «Categoría», «Día» — e
  importador que acepta AMBAS grafías (los CSV viejos sin tilde siguen
  entrando; test de brecha actualizado en par con el código).
- **README al día con la realidad v31/v32**: sin AAB (4 APK + ZIP con
  LEEME y checksums), descarga enlazada a /latest (decía «Release
  v1.0.2-beta»), CUATRO transportes de Sala (faltaba el Bluetooth
  clásico), módulo Más sin buscador y con 5 destinos, Ajustes como una
  pantalla por secciones, Conversor sin fichas 1-100.
- **MVP-CRUD (verdad funcional) actualizado**: §4 con la política solo-APK
  de v31 (antes ordenaba conservar el AAB), §4.10 con los 4 transportes,
  §2 con las 15 claves AppData, §8 sin `shad_theme.dart` (el archivo no
  existe) y sin RateTicker (retirado en v26), §9 al día (8 rutas del
  shell, Análisis en 4 secciones, Ajustes v32, Conversor v29).
- **AGENT.md y catálogo de skills**: 67 skills reales (decía 59), sin la
  referencia fantasma a `shad_theme.dart`, skill en femenino consistente
  («regístrala»/«instalarla»), flujo citando AGENT.md (el README de skills
  citaba un WORKFLOW.md inexistente y una carpeta docs/ retirada) y
  procedencia apuntando a `skills-lock.json`.
- **GUIA_DE_LA_APP**: «sin nube» (decía «sin servidores», que chocaba con
  el modo Servidor autoalojado), «antes de romper la línea», precisión
  real del Conversor 2/3/4/«Completo».
- **Bitácora al día**: entradas AÑADIDAS de v25 y v29–v32 (el trabajo
  existía en git pero no en PROGRESS.md), TASK-35 cerrada (su alcance
  quedó absorbido por v23–v32), rotación ejecutada (hot ≤10 líneas,
  CHANGELOG hot 3 versiones) y ortografía de entradas previas
  (APROBADOS, redirigidas, reverificada, CalculaYa).
- **LICENSE**: «PROHIBICIONES EXPRESAS» (decía «EXPRESSAS», portugués) y
  concordancia «incluidos».
- Versión 1.18.0-beta+56 · visible 33.

## v32 — GUI del dueño: soltar las esquinas

Ciclo de GUI sobre el gate visual web 390×844 (orden del dueño: franja
vacía, títulos solos, Cachea bien ubicada, sin lupa en Inicio, iconos
grandes y centrados, Sala de nuevo, Ajustes refactor). Registro detallado
en `HALLAZGOS_v32.md`.

- **Barra pegadiza SIN franja vacía** (G-1): `VeStickyBar` abraza a la
  barra de tabs — ~20 px de papel muerto eliminados en Lista/Productos/
  Historial.
- **Texto jamás microscópico** (G-2): `VeRow.sub` se envuelve en varias
  líneas a 13.5 px reales (adiós FittedBox que encogía los modos de Sala).
- **Títulos SOLOS** (G-3): Lista y Ajustes sin botones al lado del título;
  Historial vive en su fila de entrada gemela de Sala en vivo.
- **Modo Cachea BIEN UBICADO** (G-4): fila delineada a todo lo ancho bajo
  el total — icono, título, explicación, chevron; ya no una píldora suelta.
- **Header de Inicio SIN lupa** (G-5): avisos · tema · ajustes a 40/18,
  centrados contra el saludo.
- **Iconos que se ven** (G-6): `VeIconBtn` 36/17 por defecto; Escáner
  (40/18), Atrás de PushScreen (40/20), Tasas (40/18), orden de divisas,
  acciones de cuenta.
- **Sala separada y centrada** (G-7): código de invitación centrado (mismo
  eje que el QR) y puertas «Unirme/Escanear» gemelas.
- **Ajustes refactor completo** (G-8): un encabezado solo por sección con
  hint, filas planas del kit, switches Material → VeToggle, sliders con
  rótulo completo, zona de peligro sin caja, «Acerca de» en VeGroup.
  Lógica H-43 intacta.
- Verificación: analyze 0 · **380/380 tests** · gate visual verde.

## v31 — Revisión integral + exportación PDF/imágenes profesional + solo APKs

Ciclo de revisión ordenado por el dueño («verifica todo desde la Fase 0,
corrige, mejora PDF/imágenes, builds solo APK, documenta»). Registro
detallado en `HALLAZGOS_v31.md`. Incluye la **recuperación de v29/v30**,
cuyo código se perdió con el sandbox y nunca llegó al remoto.

- **v29/v30 RECUPERADOS**: la punta de la rama estaba en v28; las Partes
  3, 4 y 5 se reimplementaron desde su especificación con la suite como
  gate (332 → 380 tests verdes). Detalle por hallazgo en
  `HALLAZGOS_v31.md` (los `HALLAZGOS_v29/v30` originales se perdieron con
  el sandbox; su especificación quedó reconstruida ahí).
- **Exportación PDF/imágenes reconstruida** (`constancia_pdf.dart` +
  `VePdfFonts` + `pdfFormat`): fuentes de marca Inter/SpaceGrotesk
  embebidas (degradación honesta a Helvetica), encabezado de marca y pie
  con «Página n» en TODAS las hojas, márgenes uniformes 44 pt, tabla con
  cabecera repetida al saltar de página, y manejo de errores en tres
  capas (generación / share / imprimir) con mensajes en cristiano.
- **FIX CRÍTICO**: el PDF de la constancia estaba ROTO en producción —
  `Row(crossAxisAlignment: stretch)` dentro de `MultiPage` mide altura
  infinita y mataba `doc.save()`. Regresión cubierta por test.
- **Convención única de rasterizado**: todo PNG compartible se compone a
  360 px lógicos (tipografía real de la app) y se rasteriza ×3 → 1080 px.
  Tarjetas de marca recompuestas (antes: 1080 lógicos con texto diminuto);
  constancia a 4:5 EXACTO 1080×1350 con lienzo fijo; dimensiones medidas
  del IHDR del PNG real en tests.
- **UNA tubería de render** (`renderSharePng` → `renderOffstagePng`):
  boundary a prueba de keys compuestas, espera de frames acotada y
  overlay siempre retirado. `sharePdf` con MIME de documento.
- **Builds SOLO APK**: job AAB retirado del CI — 1 universal +
  arm64-v8a/armeabi-v7a/x86_64; paquete, LEEME, checksums y Release sin
  ningún binario no instalable.
- Tareas programadas revisadas (sin cambios necesarios para ValoraVE);
  versión 1.18.0-beta+54 · visible 31.
