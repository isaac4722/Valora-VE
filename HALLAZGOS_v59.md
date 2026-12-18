# HALLAZGOS v59 · Ronda de los diez ajustes del dueño

Encargo: 10 órdenes de producto (seguridad, tasa referencial y
visualización en el conversor, selector de fecha, precisión, productos
por defecto, presupuesto como guía, espacio en blanco, funciones por
país, subtítulos de headers y estilo de cajas). Gate: `flutter
analyze` 0 · 566 tests (554 previos ajustados + 12 nuevos de v59) ·
`quality_gate.sh` VERDE · visual gate VLM con goldens regenerados.

## A. Hallazgos de implementación (con evidencia archivo:línea)

- **A1 · La biometría tenía TRES dueños, no uno.** Además de la puerta
  al abrir (`lib/main.dart`), el candado vivía en Cuentas
  (`lib/features/settings/cuentas_pago_movil.dart`) y en los campos
  `Settings.biometricLock`/`accountsBiometric` (`lib/core/models.dart`),
  persistidos en el JSON de respaldo. Se retiraron los tres pisos, el
  servicio (`lib/services/biometric.dart`), la dependencia
  `local_auth` del `pubspec.yaml` y los setters del store; el parse de
  Settings IGNORA las claves retiradas (test en
  `test/models_backup_test.dart` «claves retiradas toleradas»).
- **A2 · El selector decía la fuente, nunca la tasa del par.** El
  conversor pintaba «Tasa: TRM» incluso en COP→MXN (donde la tasa real
  es un cruce por puente). v59: el selector muestra
  «1 FROM = X TO» + frescura en una segunda línea, y los pares sin
  arista directa se nombran por TIPO (`_nombreReferencial`,
  `converter_screen.dart`) — «Oficial Referencial» jamás «Oficial» a
  secas (Regla 2.1 de v58 conservada).
- **A3 · La hoja de fuentes de un par puente listaba las patas del
  dólar.** `_sourcesForPair` recorría los tramos del plan y juntaba
  cop-trm + cop-market + cop-avg + cop-manual + mxn-banxico + … para
  COP→MXN — exactamente lo que el dueño NO quiere ver. Sustituido por
  `showPairReferentialSheet` (`lib/widgets/rate_sheet.dart`) con filas
  por tipo (`RateContext.referentialOptions`, `lib/core/currencies.dart`)
  + Manual del par; elegir una fila selecciona las fuentes de AMBAS
  patas para el módulo conversor y retira la manual de par si había
  (si no, seguiría mandando sobre el plan — prioridad 0 de v42).
- **A4 · El finde era un callejón sin datos.** El respaldo local del
  histórico (`_loadHistoric`) buscaba snapshot del día EXACTO: el
  sábado no encontraba nada aunque el viernes viviera en el libro. Ahora
  toma la última tasa ≤ fecha (igual que la serie remota) y el
  calendario marca contorneados los días sin tasa propia pero con una
  anterior disponible (`converter_history.dart::_celda`); el sello dice
  el día REAL del dato (`_historicDataDay`).
- **A5 · La píldora de precisión era global disfrazada.** El toggle
  Redondeo/Preciso del conversor escribía `settings.precision` — la
  escala «de la app» también movía el conversor (y viceversa). v59:
  `ConverterState.precision` (default 2) + `Settings.precisionGlobal`
  (default false) con `effectivePrecision` para el resto de los
  módulos (Inicio, Tasas, Lista).
- **A6 · Los cuatro puntos de alta de la Lista no hablaban con el
  tope.** El presupuesto se miraba DESPUÉS de comprar (abajo del todo).
  v59: sube sobre la lista, y `_preguntarSobreTope`
  (`lista_screen.dart`) pregunta en captura, editor (rama «Editar» que
  reabre con el ítem precargado), escáner y picker.
- **A7 · El espacio en blanco junto a los botones era el teclado.** El
  `Scaffold` reencuadraba el cuerpo con `resizeToAvoidBottomInset` y la
  barra inferior subía pegada al IME dejando la franja muerta que «se
  desplazaba al abrir el teclado». `VeStickyBar` se oculta con
  `MediaQuery.viewInsetsOf > 0` — arregla Lista, Productos, Historial
  y salas de una vez (`lib/widgets/ve/compose.dart`).
- **A8 · Los subtítulos estaban en 9 sitios (no solo «Bienvenido»).**
  Inicio, Lista, Productos, Historial, Tasas, Más, Ajustes (título),
  Galería y las `pista` de las 10 secciones de Ajustes + pantallas de
  sala. Fuera todos; `PushScreen.subtitle` SOBREVIVE para el estado en
  vivo de la Sala (dato funcional, no decorativo).
- **A9 · Cashea era el único «contexto de país» existente.** Estimado
  por orden del dueño: para CO (Addi), MX (Kueski/meses sin intereses),
  BR (Pix parcelado) y US no existe una herramienta igualmente fuerte e
  indispensable DENTRO del alcance de una lista de compras offline —
  nada se agrega «porque existe»; la app queda genérica fuera de VE y
  las Cuentas siguen para todos los países.

## B. Gate visual (3.5 · VLM sobre goldens regenerados)

- **B1 (falso positivo, descartado con recorte):** la primera pasada
  marcó «tecla 0 solapada con la coma» en el VeKeypad. Recorte 2× de la
  zona (`/tmp/crop_keypad.png`): layout limpio de 3 columnas, sin
  duplicados. Se registra el método (re-consulta ampliada) como patrón
  para futuras rondas.
- **B2 (descartado):** «contenido tapado por la barra inferior» en
  Lista — el pliegue natural del primer viewport de un scroll; el
  golden corta en 390×844 y el contenido sigue. `bottomNavigationBar`
  reserva su espacio (no hay superposición real).
- **B3 (APLICADO):** la primera pasada marcó el microcopy
  «Fija tu tope aquí y la Lista te dice cuánto te queda.» como el
  patrón de subtítulo genérico — retirado (la pregunta, la etiqueta
  flotante del input y los chips ya explican la función).
- **B4 (APLICADO en v58, conservado):** la fila de tasa activa sin
  barra de acento lateral — confirmado limpio por VLM («sin degradados
  problemáticos, sin acentos laterales»).

## C. Cobertura de tests nueva (test/v59_test.dart)

1. `referentialOptions` arma Oficial + Mercado + Promedio para VES↔COP
   con las cifras del puente (40/4000 · 44/4200 · promedios locales).
2. Sin pata de mercado no hay fila de mercado (COP↔MXN solo Oficial).
3. El plan de COP→MXN va por el puente USD (no directo).
4. Precisión: default conversor 2 y efectiva global 2; el toggle enciende
   la escala para la app sin tocar el conversor.
5. El selector muestra «Oficial Referencial» y la tasa del par
   (Text.rich con findRichText).
6. El selector de fecha no ofrece «Mañana».
7. El respaldo local del histórico resuelve el sábado con la tasa del
   lunes-viernes anterior.
8. Umbral del tope default 90, configurable y clamped 50..99.
9. Pop-up del tope: cancelar no agrega; «Agregar igual» agrega.
10. Cashea fuera con país CO y presente con país VE.
11. Biometría: Settings sin claves de huella; respaldos viejos cargan.

## D. Deuda y decisiones documentadas

- **D1:** `PushScreen.subtitle` se conserva para el estado vivo de la
  sala («En vivo · modo · N personas») — es un indicador funcional que
  cambia con la conexión, no un subtítulo decorativo.
- **D2:** los `sub` de filas de ajuste (VeTile) y de estados vacíos se
  conservan: explican controles, no decoran headers.
- **D3:** la línea v58 «Oficial referencial · puente USD» bajo los
  campos se OCULTA cuando la tasa activa YA es el Oficial Referencial
  (evita el mismo número dos veces); con Mercado/Promedio activos sigue
  visible como referencia oficial.
