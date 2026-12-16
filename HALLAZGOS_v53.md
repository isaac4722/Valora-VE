# HALLAZGOS v53 — Ronda de refinamiento: la sala honesta, la lista pulida y las cuentas de verdad

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-12-16 · **Versión de
entrada:** 1.18.0-beta+76 (visible 53, estado `44dd5e8`, CI/Build
verdes). **Salida:** 1.18.0-beta+77 (visible 54). **Alcance:** encargo
del dueño — «refinar cada aspecto y terminar la app». Cuatro auditorías
paralelas (sala · lista · conversor+ tasas · cuentas + compartir) sobre
todo lo entregado en v50–v52. Cada hallazgo con fix y gate; los P0/P1 y
los que citan «Test:» llevan test dedicado en `test/v53_test.dart`
(17 casos) — los P2 de pulido GF-A10, B-3, B-8, C-3, C-4 y C-6 quedaron
sin test propio y sus fixes se RE-verificaron vigentes en las auditorías
de la ronda v54 (la numeración GF de v54 es OTRO espacio: hallazgos
nuevos, no estos). EG: analyze 0 · 515/515 · gate visual VLM LIMPIO
(5 goldens regenerados y auditados).

---

## A · Sala: la unión se toca de verdad (los flecos del fix v52)

### GF-A1 · P0 — «Unirme» NUNCA se habilitaba al teclear
**Evidencia (pre-fix):** `join_screen.dart` pasaba `onChanged: (_) {}`
(no-op) en `_NameField` y `_CodeCard` no reenviaba nada — `_canTry`,
`_hint` y el ✕ de borrar solo se reevaluaban en rebuilds ajenos (pad
de PIN, cambio de modo). El usuario escribía nombre + 8 caracteres y el
botón seguía gris «para siempre».
**Fix:** el padre escucha `_codeCtrl` (listener → setState) y el campo
nombre pasa su `onChanged` real. **Test:** v53 P0 — vaciar el nombre
muestra la pista, teclearlo cambia a «Completa el código…», las 8 celdas
encienden el botón.

### GF-A2 · P1 — la VÍA elegida en la pantalla no viajaba al dial
**Evidencia:** `join(..., mode: _invite?.mode ?? _ad?.mode)` ignoraba
`_modeOverride` — el botón decía «Unirme por WiFi o Hotspot» y el dial
salía por el modo del QR o del hub.
**Fix:** `mode: _modeOverride ?? _invite?.mode ?? _ad?.mode`. **Test:**
v53 — elegir WiFi por la hoja y unirse marca el `_linkFactory` con
`RoomMode.wifi`.

### GF-A3 · P1 — la caja de «Reintentar» del prototipo era código muerto
**Evidencia:** ambas pantallas pasaban `error: null` fijo y jamás
conectaban `onRetry`; el enum `VeStep.fail` no existía en uso.
**Fix:** fase `_ConnPhase.fail` — la cortina se mantiene con la caja
honesta y «Reintentar» dispara un intento nuevo; los errores de PIN
bajan la cortina (el pad manda) y el formulario ya no duplica el error
con la cortina arriba. **Test:** v53 — dial que revienta → «No se pudo
conectar» + «Reintentar» visible, y el reintento dismarca un dial
nuevo.

### GF-A4 · P1 — «Cancelar» no cancelaba y el guardián cortaba el controlador pero no la pantalla
**Evidencia:** `onCancel` solo llamaba `leave()` — el Future del
`join()`/`create()` vivo mantenía `_busy` en true; con el transporte
mudo (el caso que el guardián de v52 venía a curar) la cortina quedaba
eterna.
**Fix:** contador de generación `_attemptGen` (un resultado tardío de
un intento ya cortado ya no toca la UI) + listener del controlador: la
transición connecting→disconnected con la cortina arriba se corta sola
con el error honesto. **Test:** manual del guardián de UI en ambas
pantallas (la lógica vive en el listener).

### GF-A5 · P1 — el CREADOR veía los pasos del INVITADO
**Evidencia:** `_stepsFor(int n)` adivinaba por longitud; ambas listas
miden 3 → «Buscando al anfitrión» en pantalla de crear y
`_kCreateSteps` inalcanzable.
**Fix:** textos EXPLÍCITOS (`labels` en `VeConnOverlay`;
`kVeConnJoinSteps`/`kVeConnCreateSteps` públicos). **Test:** v53 —
«Generando el código», «Abriendo el canal» y «Esperando invitados»
visibles con un startHost colgado.

### GF-A6 · P0 latente — el overlay CRASHEABA al mostrarse (Positioned dentro de AnimatedSwitcher)
**Evidencia:** el hijo del `AnimatedSwitcher` era un `Positioned.fill`
— el switcher lo envuelve en `FadeTransition` y el `Positioned` pierde
a su Stack («Incorrect use of ParentDataWidget»). Ningún test/golden
de v52 había pintado la cortina VISIBLE; el primer test que la mostró
lo destapó.
**Fix:** `Positioned.fill` en la raíz del overlay (el padre es el
Stack de la pantalla) y el switcher queda dentro. **Test:** la propia
red v53 (cortina visible en 3 pruebas).

### GF-A7 · P1 — el error de ESCUCHA heredaba los errores de join/create
**Evidencia:** el hub pintaba `room.lastError` bajo SALAS CERCANAS
(«Error honesto del escaneo») — tras «Te sacaron de la sala» o un
corte del guardián, el usuario volvía al hub y leía un error de sala
como si fuera de radio, sin forma de limpiarlo.
**Fix:** canal propio `lastScanError` (lo pisa startScan/_onAd de
error; el hub lo muestra) + `stopScan()` se lleva las salas avistadas
(antes la lista sobrevivía al salir del hub y ofrecía «Unirse» a
anfitriones muertos). **Tests:** v53 stopScan/lastScanError.

### GF-A8 · P1 — en modo Servidor «Escuchar» era un botón muerto
**Evidencia:** `startScan()` retorna en silencio para servidor (el
relay no anuncia) pero el hub pintaba la tarjeta con «toca Escuchar».
**Fix:** en Servidor el botón no existe y la sección explica su porqué
(«se entra con el código de 8 o con el QR del anfitrión»). **Test:**
v53 Servidor.

### GF-A9 · P2 — terminología: ESCUCHAR es la palabra (orden del dueño v52)
«Aparece en el escaneo» → «Aparece en Salas cercanas al escuchar»
(create); «Pública · visible en el escaneo» → «visible al escuchar»
(sala viva); «Buscando salas públicas…» → «Escuchando salas públicas…»
(hub); «No se pudo buscar salas» → «No se pudo escuchar salas»
(controlador). El «escaneo» queda para el QR y el código de barras.

### GF-A10 · P2 — el sello «Sincronizado» era estático (mentía)
**Evidencia:** pintado fijo en verde con el enlace caído o la cola
pendiente.
**Fix:** `syncing = !room.connected || store.outbox.isNotEmpty` —
«Sincronizando…» en ámbar con `cloudUpload`; verde solo cuando todo
fluye. `Semantics` propio.

### GF-A11 · P2 — chips del flujo PIN con 32 px reales de golpe
`_LenChip` viaja en una pista de 44 (visual 32 — el mismo patrón de
VeChip/VeIconBtn del kit). Nota: `VeIconBtn` YA garantizaba 44 (el
wrapper externo) — la auditoría inicial se equivocó ahí.

## B · Lista: el editor, el tope y los gestos

### B-1 · P1 — el editor de ítems quedó mudos al teclear (el requisito v52 no llegó ahí)
**Evidencia:** nombre/precio usaban `VeField` + placeholder, el código
y el contenido eran `VeInput` sin `label`, y la tienda era un
`TextField` crudo — tras teclear, ninguno decía qué era. Además el
mismo dato se llamaba «Nombre» aquí y «Producto» en la captura.
**Fix:** `VeInput.label` en todo el editor («Producto» unificado ·
«Precio unitario» · «Código de barras» · «Contenido») y
`StoreAutocompleteField` re-vestido con la misma piel del kit
(subrayado + etiqueta flotante + caja 56) — checkout y libro de
productos lo heredan. **Test:** v53 editor.

### B-2 · P1 — «En lista: N ítems» contaba solo los marcados y chocaba con el héroe
**Evidencia:** el héroe decía «N ítems» = todo el carrito; el pulso del
tope decía «En lista: N ítems» = solo los tachados — el usuario no sabía
contra qué cifra corría su presupuesto.
**Fix:** «Marcados: N ítems · Bs X».

### B-3 · P1 — el total del Cálculo Cashea viajaba SIN moneda (el rebranding v52 no llegó ahí)
**Evidencia:** `fmtMoney` sin símbolo a 30 px — un «219,06» desnudo en
el TOTAL de la simulación.
**Fix:** marcador 17 w800 pegado a la cifra (la misma gramática del
héroe).

### B-4 · P2 — tres radios de tarjeta en la misma pantalla (10 · 16 · 18)
**Fix:** el tope y el banner de sala adoptan la piel del héroe/captura
(superficie + hairline + radio 16); los comentarios de medida del kit
(VeInput 48→56, VeBtnSize 28/36/44→36/44/52) vuelven a decir la verdad.

### B-5 · P2 — chips del tope: código ISO y montos absurdos
«30 VES» → símbolo («500 Bs») y presets por divisa (VES 500–5000 · COP
50k–500k · MXN 300–2000 · BRL 100–1000 · USD/EUR 30–200).

### B-6 · P2 — «Vaciar» destruía todo sin confirmación
**Fix:** diálogo con la cuenta exacta («Se quitan los N ítems») y
salida «Conservar». **Test:** v53.

### B-7 · P2 — flecos de flujo
El ítem escaneado LLEVA la tienda de la captura (antes quedaba en el
directorio sin pegarse a nada); «Buscar» del código a mano nace apagado
con el campo vacío (era un no-op mudo); el input del tope gana
`labelText` flotante; el banner de sala usa Inter para la promesa P2P
(mono solo para el código).

### B-8 · P2 — `VeInput` etiquetado no escalaba (a11y 1.4.4)
Los 56 px fijos recortaban el rótulo flotado con textScale ≥1,5; la
caja ahora crece con el escalado del sistema.

## C · Conversor y tasas

### C-1 · P1 — un par manual mostraba la CLAVE CRUDa «VES/USD»
**Evidencia:** `RateSource.of('VES/USD')` es null → el selector pintaba
el id tal cual, la frescura caía al tablero vivo («hace 12 min» sobre
TU tasa fija) y la tinta perdía el morado manual.
**Fix:** «Manual VES/USD» + «tu tasa manual» + tinta de categoría
manual. **Test:** v53.

### C-2 · P2 — el hint del lado pasivo decía «Resultado»
El campo es editable (v19) — «Resultado» reinstalaba el sesgo
direccional que retiró «De/A» (v50). Hint neutro «Monto» en ambos.

### C-3 · P2 — la coma ignoraba una selección activa
El dígito reemplazaba el rango; la coma se insertaba DENTRO y la
selección sobrevivía. Ahora la selección se sustituye y solo puede
quedar UNA coma.

### C-4 · P2 — el sello de frescura podía desbordar la fila «Tasa:»
Con «tasa del 02-feb-2026» y textScale alto, los hijos fijos ganaban —
ahora el sello viaja en `Flexible`+`FittedBox` y cede antes de romper.

### C-5 · P2 — `usdt-manual`: punto invisible del Promedio
`parseAvgPoints` lo aceptaba desde v50 pero el editor no lo listaba —
un respaldo con ese punto promediaba EN INVISIBLE y «Guardar» nacía
habilitado con nada marcado. Entra al editor como fila (rótulos
«Manual (VES)»/«Manual (USDT)» para no elegir a ciegas).

### C-6 · P2 — el swap redondeaba el display pero no el valor interno
USD 1 @ 36,5678 → swap mostraba «36,57» mientras calculaba con 36,5678
(en COP peor: «1.235» vs 1234,5). El interno se ajusta a lo que el
usuario VE. Además el cambio de lado suelta el foco del campo anterior
(el cursor parpadeaba en el lado pasivo).

### C-7 · decisión conservada — ⌫ largo limpia el campo
Orden explícita del dueño (v29 H-25) con tests vigentes: se conserva
tal cual; no se sustituye por auto-repetición.

## D · Cuentas y compartir: calibración de verdad

### D-1 · P1 — el teléfono VE ni se formateaba en vivo ni avisaba prefijos
**Evidencia:** campo plano sin formatter (se veía crudo hasta
compartir) y cualquier prefijo pasaba sin señal.
**Fix:** `_PhoneVeFormatter` en vivo («0414-123 4567»), hint nuevo y
aviso suave «el prefijo 0212 no es de un móvil (0412 · 0414 · 0416 ·
0424 · 0426)».

### D-2 · P1 — el formato del teléfono tenía los 7 dígitos pegados
«0414-1234567» → «0414-123 4567» (3+4 con espacio — como lo pinta
cualquier app bancaria al confirmar). Tests v50/v30/pago_movil
alineados a la spec.

### D-3 · P1 — el pasaporte (tipo P) no se podía capturar
**Evidencia:** teclado numérico para todo país no-MX y `docDisplay`
borraba las letras («VA123456» → «P-123.456»).
**Fix:** teclado de texto para P + `docDisplay` lo conserva
alfanumérico («P-VA123456»); el aviso suave de cédula ya no le cuenta
dígitos. **Test:** v53.

### D-4 · P1 — Brasil ausente (y el tablero en BRL caía EN SILENCIO a Venezuela)
**Fix:** BR completo — tipos CPF/CNPJ legibles («CPF 123.456.789-01» ·
«CNPJ 12.345.678/0001-90»), campo Agência (viaja en routing, exigida
por missingFields), catálogo de 10 bancos (Nubank · Itaú · Bradesco ·
Banco do Brasil · Santander Brasil · Caixa · Inter · C6 · BTG ·
Original) con colores de marca, picker de país con BR, avisos suaves
(agência 4-5 · CPF 11 · CNPJ 14) y respaldo que ya no se remapea a VE.
**Tests:** v53.

### D-5 · P2 — «C.I» para RIF y la cuenta US con «Corriente»
**Evidencia:** con docType J/G la tarjeta decía «C.I: J-12.345.678»
(un RIF no es una cédula); en US el default 'corriente' que nadie
eligió compartía «Cuenta Corriente».
**Fix:** RIF para J/G · «Doc.» para pasaporte · «Cuenta» en US.
**Tests:** v53.

### D-6 · P2 — cuentas CO sin agrupar + segment mudos
CO entra a `fmtAccountNumber` (agrupa de 4 en 4); `VeSegment` gana
`semantic` (etiqueta hablada) y el picker de documento anuncia
«Venezolano», «Jurídico, RIF», «Pasaporte», «CPF, persona física»…

### D-7 · P2 — la tarjeta de cobro con monto no llevaba insignia del banco
«La misma Visual de Cuenta» es bidireccional: la tarjeta con monto
también muestra `BankBadge`/`ZelleBadge` junto al tipo de cobro.

### D-8 · decisión documentada — el QR del chat se queda en 62
**Medición real:** la carta chat tiene 4,9 px de holgura con 3 filas —
un QR de 76 la desborda en 9,1 px (verificado con renderAccountPng
chat). El espacio para un QR grande exige rediseñar la carta:
**ESC-6** para el dueño (la auditoría original asumía ~80 px de aire).

## E · Verificado limpio (sin cambios)

- **Dispose:** las 6 pantallas de sala y sus piezas limpian controllers,
  listeners y animaciones (la auditoría que decía lo contrario miraba
  `_rings..repeat()` que YA existía — el fix v53 añade el stop al
  ocultarse, que era lo correcto).
- **⌫ en el cursor · frescura siempre · sin «De/A» · Paralelo retirado**
  (grep de strings de UI): intactos.
- **El QR solo llena el contexto (nunca entra solo) · salas privadas LAN
  solo-por-identidad · TourKeys.listaSala:** intactos.
- **El guardián v52 (dialMatches · adIsGuestCandidate · whoProbeFor ·
  _connectGuard):** intacto — esta ronda le puso la UI que le faltaba.

## F · Escalados

- **ESC-6 (nuevo):** carta chat — espacio para un QR de verdad
  (medición incluida arriba).
- **ESC-4/ESC-5 y csv 7/8:** siguen en pie (decisión del dueño).
