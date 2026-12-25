# HALLAZGOS v69 · Ronda del dueño: 5 pedidos de GUI

Encargo: mensaje del dueño sobre el hot v68 (`b2f759a` · 1.19.0-beta+92 ·
visible 69 · 637 tests). Cinco pedidos de interfaz, todos aplicados con
guardianes. El ambiente de esta sesión no tiene SDK de Flutter local (el
mismo caso del v64): `analyze` y la suite corren en CI al subir; se
aplicó el chequeo de balance sintáctico por script en cada archivo
tocado y el cuidado de no dejar import/elemento muerto (la ronda de
documentación registra el pendiente del gate local).

## Los cinco pedidos y su causa raíz

- **D1 · «deja un espacio leve de separación, respetado con el
  teclado».** El v64 pegó la barra pegadiza a la barra de tabs
  (padding inferior 0) — el dueño extraña el respiro. **APLICADO:**
  `VeStickyBar` gana 6 px de respiro bajo los botones
  (`fromLTRB(16, 8, 16, 6)`). Con el IME abierto la barra ya se esconde
  (orden v62 G1) y el respiro en scroll lo sostiene el cuerpo de cada
  pantalla (ListView con padding inferior ≥ 24 en Lista/Productos/
  Historial) — nada queda pegado al teclado al desplazarse escribiendo.
  **Guardián:** el test `pegado` de `gui_correcta_test.dart` recalibra
  su banda: el hueco texto→hairline pasa de `≤ 20` a `allOf(≥ 18,
  ≤ 28)` — el mínimo caza un futuro re-pegado a 0, el máximo sigue
  cazando la banda muerta original (~34 px por inset duplicado u
  overlay).

- **D2 · Lista: «el apartado de sala al tope debajo del título» +
  bloques de ítems con todos los atajos y el nombre a la vista.**
  — (a) El banner de la sala vivía desde v55 BAJO la zona de captura;
  SUBE a la posición 0 de la pantalla, justo bajo el título (padding
  inferior 14), sobre el héroe del total. — (b) Los ítems eran filas
  fundidas con hairlines: el nombre en UNA línea con `ellipsis` (el
  dueño adivinaba «Arroz blanco tipo…»), el detalle solo en TalkBack y
  la eliminación solo desde la hoja de edición. **APLICADO:** cada ítem
  es un BLOQUE (superficie + hairline + radio 16, la piel del héroe):
  fila 1 checkbox + nombre (hasta 3 líneas, w600) + basura (tinta
  negativa); fila 2 el detalle pintado (precio c/u · tienda · peso ·
  quién marcó); fila 3 stepper + total tabular (FittedBox en 110 px) +
  lápiz de editar. `VeGroup`+divider muere; gap de 8 entre bloques.
  **Guardián:** v69_test — sala al tope (título < sala < héroe) y el
  bloque con basura/lápiz visibles + tap en basura vacía el carrito.

- **D3 · «títulos o headers todos del mismo tamaño y lugar
  originalmente».** DOS causas del salto, ambas cerradas. (a) El v60
  (encabezado prominente del módulo «Más») puso Productos/Historial/
  Ajustes en `VeModuleHeader` con eyebrow MÁS ▸ encima del título:
  mismo tamaño (30 px) pero ~19 px más ABAJO que Lista/Conversor/
  Inicio/Más. (b) La alineación `CrossAxisAlignment.end` del propio
  `VeTitle` bajaba el TEXTO hasta el fondo de las acciones de la fila
  (leading/right): con acciones presentes el título nacía ~14 px más
  abajo que en pantallas sin ellas — pescado por el CI al medir el
  guardián v69 (8,0 en Lista vs 22,07 en Productos con la fuente de
  test). **APLICADO:** las tres pantallas vuelven a `VeTitle`, el widget
  `VeModuleHeader` se RETIRA del kit (muerto, sin referencias) y el
  `VeTitle` pasa a `.start`: el título se ANCLA AL TOPE de la fila y
  nace al ras SIEMPRE, con o sin acciones (las acciones cuelgan
  alineadas arriba, mismas alturas del kit). El camino del módulo lo
  sigue diciendo el hub «Más» y PushScreen en las pantallas empujadas.
  **Guardián:** v69_test mide el tope del título en las 4 ramas del
  shell — idéntico a ±0,5 px; widgets_test exige título ÚNICO en
  Ajustes y `find.text('MÁS')` en nada.

- **D4 · «Ajuste necesita un rediseño total: investiga qué puede estar
  en él o qué se mueve a independiente a Más».** Investigación de las
  9 tarjetas: — **Respaldo** (exportar/importar JSON + zona de peligro)
  es gestión de DATOS, no preferencia → se muda a «Más» como módulo
  propio `/respaldo` (veredicto Cuentas v42; `RespaldoPanel` público,
  PushScreen con camino MÁS ▸ Respaldo, fila en el hub con
  databaseBackup). — **Acerca de** duplicaba a «Actualizaciones» y
  «Privacidad y licencias» que ya viven en «Más» → SALE (la clase
  `_TutorialLegal` muere y con ella los imports go_router/
  package_info_plus/version.dart del archivo principal). — La pantalla
  queda SOLO con preferencias en 4 grupos por orden de uso: BÁSICO
  (País y decimales · Datos y conexión) · TASAS (Tasas y fuentes ·
  Diagnóstico) · PERSONALIZACIÓN (Apariencia) · AVISOS Y EVENTOS
  (Alertas · Repetir eventos), con pie de mudanza. **Guardianes:**
  widgets_test recorre las 7 secciones y exige Respaldo/Acerca de
  ausentes; v69_test ve la fila Respaldo en el hub «Más»; la auditoría
  de rutas de gui_correcta_test gana `/respaldo` (390 + notch, sin
  overflow).

- **D5 · «agregar producto sin input de tienda (no obligatorio)…
  manteniendo el indicador de tiendas en cerrar compra».** El input de
  tienda del ALTA (`NewProductSheet`) no es obligatorio y solo ocupaba
  lugar. **APLICADO:** se retira el campo (y su controller/focus
  `_fnTienda`/`_storeCtrl`); la cadena IME queda nombre → código →
  tamaño → precio → CREAR (Enter en el precio lanza el alta); el primer
  precio nace SIN tienda y la nota de la tarjeta apunta a la ficha
  («Registrar precio» sigue capturando la tienda como siempre). El
  desglose por tienda del CHECKOUT queda INTACTO — no se tocó nada de
  `checkout_modal.dart`: multitienda, «Sin tienda» y «ya existe en
  tienda» siguen idénticos. **Guardián:** v69_test abre el alta,
  exige `Tienda (opcional)` ausente, crea nombre+precio y verifica
  `records.single.store == null`.

## Notas de la ronda

- **Cierre verificado por API:** CI run 51773287449 y Build run
  51773287425 en success sobre `190dc69` — gate VERDE: analyze 0 ·
  **642 tests** (637 + 5 v69) · lib/ limpia · versión sin drift. Cinco
  rondas de CI (dos fallidas por guardianes viejos + tipos, dos por la
  causa raíz del VeTitle `.end` y el scroll interno del TextField, la
  quinta verde) — cada falla quedó documentada arriba.
- **Goldens:** el pie de versión pasa a 70 y «Más» gana la fila
  Respaldo — `vg_movil_mas*` queda PENDIENTE de regenerar en la
  próxima ronda con GUI (mismo precedente v64; el harness visual es
  manual, no corre en CI).
- **Pushed screens intactas:** Sala/Tickets/Cuentas conservan su
  `PushScreen` compacto (17 px) — es otro patrón intencional (pantallas
  apiladas vs ramas del shell); el pedido del dueño era sobre los
  headers de las pantallas del shell.
- **Sin regresión del v64:** el wrapper del shell (MediaQuery con
  insets anulados) NO se tocó — solo el padding de `VeStickyBar` dentro
  de su caja; el guardián de notch sigue verde por construcción.
- La Lista sigue cargando (fix v66 del motor Decimal sin cambios).
