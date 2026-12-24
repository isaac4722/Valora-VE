# HALLAZGOS v62 · Ronda Goldfish diaria (3 auditorías fresh-context)

Encargo: ronda EGM diaria — Goldfish read-only ×3 (código/lógica ·
GUI/accesibilidad · config/docs) sobre HEAD cd23f67 (v61), Elephant
aplica todo lo aplicable, cierre con gate. Gate: `flutter analyze` 0 ·
**596 tests** (587 + 9 nuevos de v62) · `quality_gate.sh` VERDE · gate
visual VLM LIMPIO sobre los 17 goldens regenerados. 22 hallazgos
aplicables: **cero de severidad ALTA** (la base v61 sigue sólida) ·
11 MEDIA + 11 BAJA · 22 aplicados + 0 escalados.

## A. Hallazgos de código/lógica (Goldfish A)

- **GF-A1 · [MEDIA] El vuelto y el reparto del checkout calculaban contra
  un total de 0 sin tasa viva.** Con la divisa de cálculo ausente del
  tablero (instalación fresca sin red), el panel mostraba «Vuelto: todo
  lo entregado» (entregado − 0) y «Cada quien: 0,00 Bs» — cifras de
  dinero falsas junto al aviso «sin tasa» de los ítems (§1.2).
  `checkout_modal.dart` `_Vuelto`/`DividirCuentaPanel`. **APLICADO:**
  aviso honesto «Sin tasa viva para X: el vuelto no se calcula» y el
  reparto respira en USD (patrón v54 de cachea_sheet); de paso el héroe
  del checkout y el hint del monto pagado dejaron de pintar «VES 0,00»
  decorativo (dicen «VES sin tasa» / solo USD). Goldfish FINAL: la causa
  del aviso es la TASA de cálculo (patrón v56 del héroe), no el total 0 —
  con VES viva e ítems en COP caído el vuelto sigue operativo y la causa
  real la dice el aviso de ítems. Tests en `test/v62_test.dart`.
- **GF-A2 · [MEDIA] Los sellos de frescura por tasa seguían avanzando con
  ingestas de respaldo (residual de la clase A4 v61).** Conversor e Inicio
  preferían `board.fetchedAt` (que `setRateBoard` pone a «ahora» SIEMPRE):
  VES servido del libro mostraba «hace instantes» junto a la tasa del
  viernes; el widget 4×1 estampaba «14:32» sobre datos de hasta 7 días.
  **APLICADO:** con `entry.isSnapshotFallback` manda `entry.updatedAt`
  (`converter_screen.dart`, `home_screen.dart`); el widget ni refresca con
  la copia y su sello usa la fecha real de publicación
  (`widget_service.dart` + `app_state.dart`).
- **GF-A3 · [MEDIA] `cop-avg` exigía ambas patas aunque la Regla 4
  documentada cuenta los operandos > 0 — la regla contraria a `ves-avg`.**
  Con «Promedio» en COP y DolarAPI caída, la conversión COP moría en «sin
  tasa». `store.dart:136`. **APLICADO:** se siembra `cop-avg` en
  `contextOf` con los operandos vivos (misma regla que `ves-avg`);
  `activeRate` ya resuelve el id. Tests en `test/v62_test.dart`.
- **GF-A4 · [BAJA] El segundo renglón homónimo del checkout perdía su
  precio del libro.** Dos líneas mismo nombre+tienda con precio distinto:
  solo la primera creaba producto/récord; la segunda se descartaba sin
  aviso (`created.containsKey(key) → continue`). **APLICADO:** la
  observación entra como otro `PriceRecord` del producto ya creado
  (misma regla de tasa VES). Test de widget en `test/v62_test.dart`.
- **GF-A5 · [BAJA] El pago en moneda sin tasa viva sumaba el crudo como
  USD en «Tu mes»/Tiendas.** `Purchase.paidUSD` devolvía `raw` para
  cualquier legado no-VES: 50 COP eran 50 «USD». **APLICADO:** sin
  conversión conocida devuelve `totalUSD` de la compra; el crudo USD se
  queda (identidad honesta) y el VES conserva su conversión con la tasa
  guardada. Tests en `test/v62_test.dart`.
- **GF-A6 · [BAJA] Un error del stream de sala se anunciaba como «Cambio
  inválido».** El `onError` del borde de red usaba `bad_update` (mensaje
  de validación de parche). **APLICADO:** nuevo motivo `link_lost` → «Se
  perdió el enlace de la sala» (`room_transport.dart`,
  `room_controller.dart`) — `bad_update` queda para validaciones reales.

## B. Hallazgos de GUI/accesibilidad (Goldfish B)

- **G1 · [MEDIA] En Unirme/Crear el botón ÚNICO y la pista se escondían
  mientras se tecleaba el código.** `VeStickyBar` se autodestruye con el
  IME abierto (orden v59 pensado para la Lista), pero esas dos pantallas
  llevan ahí su única salida: al completar las 8 celdas el CTA
  desaparecía y para TalkBack se desmontaba de debajo del foco.
  **APLICADO:** parámetro `persistWithKeyboard:` en el kit (default
  false — Lista/Historial/Productos intactos) activado en `join_screen`
  y `create_screen`.
- **G2 · [MEDIA] «Nueva tasa tuya»: Guardar cerraba la hoja ANTES de
  validar y perdía lo escrito.** La validación corría tras el pop: un
  nombre >18, duplicado o tope alcanzado descartaba el alta con solo un
  toast. **APLICADO:** valida ANTES de cerrar, error inline dentro de la
  hoja (Semantics liveRegion, patrón del alta de cuentas) y Guardar solo
  cierra con datos válidos (`settings_sections.dart`) — el «se dice» de
  v56 por fin conserva el trabajo.
- **G3 · [MEDIA] El editor de ítems repetía el bug B6: el error no llevaba
  el foco al campo que falta.** Toast «Escribe nombre y precio válidos»
  con el foco clavado en Guardar. **APLICADO:** molde `enfocarPrimerFaltante`
  v61 (FocusNode + ensureVisible + requestFocus) en `item_editor.dart` y
  en la captura de la Lista (`lista_screen.dart`); el toast queda como
  refuerzo.
- **G4 · [MEDIA] Los 8 interruptores de Ajustes eran anónimos para
  TalkBack.** `_FilaSwitch` construía `VeToggle` sin `label` (el parámetro
  existía y el checkout lo usaba): «desactivado, interruptor» sin saber
  qué apaga — WCAG 4.1.2. **APLICADO:** `VeToggle(..., label: titulo)`
  (`settings_screen.dart`).
- **G5 · [MEDIA] Diez estados vivos seguían mudos para TalkBack.** «Buscando
  tasas…» y «Sin datos ese día» del histórico, resultado de «Probar
  conexión», «Consultando regiones…» + resultados del diagnóstico, aviso
  sin tasa y vuelto del checkout, «Descargando… N %», sello
  Sincronizado↔Sincronizando y pista de Unirme. **APLICADO:**
  `Semantics(liveRegion: true)` en los diez (patrón v54/v61).
- **G6 · [MEDIA] `Semantics(label:)` sin aislar hijos duplicaba la lectura
  del héroe y de los cierres.** TalkBack leía el resumen y luego los
  textos crudos («TOTAL DE LA COMPRA», «123,45», «Bs»…). **APLICADO:**
  `ReadWindow` con `semanticLabel` ahora usa `Semantics(container,
  excludeSemantics)` — un punto del kit cubre los 5 sitios (checkout ×2,
  Lista, editor, Pago Móvil) y el héroe de Inicio suma
  `excludeSemantics` a su etiqueta sintética.
- **G7 · [MEDIA] El campo «Tienda» conservaba el borde débil que GF-B1 v56
  retiró del kit.** `StoreAutocompleteField` usaba `scheme.border`
  (≈1.36:1 claro) como único campo de formulario vivo con la línea que no
  pasa 1.4.11. **APLICADO:** `BorderSide(color: scheme.input)` (≥3:1).
- **G8 · [BAJA] El contorno «usa la última tasa anterior» del calendario
  medía ~1.2:1.** `outlineVariant` al 70 % — el finde honesto v59 era
  indistinguible de baja visión (1.4.11). **APLICADO:** contorno con el
  token `input` (≥3:1); la gramática relleno vs contorno se queda
  (`converter_history.dart`).
- **G9 · [BAJA] Las filas del menú selector de tasa medían ~31 px de
  golpe.** Una sola línea en modo `plain` (y su gemela de TIPO y
  «Seguir usando la global»): debajo de la mitad del piso 44 (§9).
  **APLICADO:** `constraints: minHeight 44` + centro en las tres
  (`rate_sheet.dart`) — la píldora visual no cambia.
- **G10 · [BAJA] Cuatro animaciones ignoraban la preferencia «quitar
  animaciones» del sistema.** VePulseDot (latido infinito), VeFlash,
  VeEntry y AnimatedNumber (odómetro) seguían moviéndose con reduced
  motion activo. **APLICADO:** guard `MediaQuery.disableAnimationsOf`
  en las cuatro (dot fijo, hijo directo, entrada sin desplazamiento,
  cifra sin odómetro).

## C. Hallazgos de config/docs/estructura (Goldfish C)

- **D1 · [MEDIA] README Privacidad seguía con la lista de hosts
  incompleta: faltaba el PTAX (olinda.bcb.gov.br).** La ronda v61 C4
  declaró la lista «completa» y el `_brBlock()` consulta PTAX de Brasil
  (Capa 1, v58) — el doc negaba un host que el código consulta.
  **APLICADO:** host añadido a Privacidad (README).
- **D2 · [BAJA] README sub-notificaba el Historial: 1 CSV cuando el módulo
  exporta 2.** **APLICADO:** «CSV de compras y de movimientos».
- **D3 · [BAJA] Referencias colgantes a `docs/RELEASE.md`, que no existe.**
  El harness de integration tests citaba 3 veces un checklist de release
  inexistente. **APLICADO:** las referencias apuntan a lo real (la
  release sale por tag vía `.github/workflows/build.yml`).
- **D4 · [BAJA] El README del relay citaba el smoke como «9/9» cuando hoy
  son 11 comprobaciones.** **APLICADO:** la cifra fija sale (descripción
  del smoke sin número que envejezca).
- **D5 · [BAJA] El wrapper de Gradle estaba amputado: el pin `gradle-8.14`
  era config muerta y el build dependía del Gradle del runner.** La
  plantilla de Flutter excluye gradlew/gradlew.bat/jar del repo
  (android/.gitignore + raíz). **APLICADO:** wrapper 8.14.0 oficial
  commiteado (gradlew · gradlew.bat · gradle-wrapper.jar) y las dos
  exclusiones retiradas con comentario — el pin es real (AGP 8.11.1 es
  compatible con 8.14).
- **D6 · [BAJA] «Mismo alfabeto en el servidor lista-sync» declaraba una
  validación que el relay no tiene ni puede tener.** El relay es sin
  estado y jamás ve el código (solo `codeHash`). **APLICADO:** MVP-CRUD
  §6 y README del relay dicen la verdad: `isValidCode` es la única
  verdad, EN el teléfono (sin tocar el modelo de confianza del A9
  escalado en v61).

## D. Gate visual (3.5 · VLM sobre los 17 goldens regenerados)

- **D-VLM (LIMPIO):** el toque GUI de la ronda (golpe 44 de las filas del
  menú de tasas, contorno del finde, borde de Tienda) no introdujo
  desbordes ni slop; los cambios honestos del checkout son estados de
  aviso que no alteran la gramática visual del sistema.

## E. Cobertura de tests nueva (test/v62_test.dart · 9)

1. `cop-avg` = TRM sola (un operando vivo) y seleccionable como fuente
   activa (GF-A3).
2. `cop-avg` = promedio de ambos operandos (Regla 4 intacta) (GF-A3).
3. Sin operandos vivos no hay `cop-avg` (jamás inventa) (GF-A3).
4. `paidUSD` legado COP cuenta el total de la compra, no el crudo (GF-A5).
5. `paidUSD` legado VES conserva su conversión con la tasa guardada.
6. `paidUSD` normalizado moderno manda (paidTotalUSD presente).
7. Dos líneas homónimas con precio distinto → 1 producto con 2 registros
   (GF-A4, test de widget con `confirmAndClose`).
8. Sin tasa de cálculo: aviso honesto del vuelto, reparto en USD, héroe
   «VES sin tasa» y cero «VES 0,00» (GF-A1, test de widget).
9. Borde (Goldfish final): VES viva con ítem COP caído → el vuelto NO
   acusa a VES; el «VES 0,00» del héroe es verdad y el aviso de ítems da
   la causa (GF-A1, test de widget).

## F. Revisión Goldfish final del diff (pre-push)

Veredicto: **APTO PARA PUSH**. Verificado uno a uno el spot-check de los
22 hallazgos, el wrapper de Gradle 8.14.0 (idéntico byte a byte al oficial,
AGP 8.11.1 compatible), cero secretos en el diff y ningún test debilitado.
2 observaciones aplicadas antes del push: la cuenta real del registro
(22 · 11 MEDIA + 11 BAJA — estaba 21/11+10) armonizada en HALLAZGOS,
CHANGELOG, pubspec y test; y la causa honesta del aviso del vuelto/reparto
(la TASA de cálculo, no el total 0) con su test de borde.

## G. Deuda y decisiones documentadas

- **F1:** sin escalados nuevos — el único asunto abierto del repo sigue
  siendo el A9 de v61 (sal por sala contra el relay, decisión de producto
  del dueño).
- **F2:** la fila del menú de tasas con golpe 44 puede revertirse con una
  orden del dueño — el `constraints` de `RateTile` es el único punto a
  tocar (patrón F2 v61).
- **F3:** el reparto «respira en USD» cuando la divisa de cálculo no tiene
  tasa (decision v62, misma familia de la respiración de Cashea v54); si
  el dueño prefiere bloquear el panel, es su orden.
