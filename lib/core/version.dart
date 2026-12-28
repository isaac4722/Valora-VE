/// ─── Versión visible de la app (v19.0) ─────────────────────────────────────
/// Fuente ÚNICA de la versión que el usuario ve: pie de constancias (PNG y
/// PDF), totales compartidos y el pie de «Más» (v72 GF-C21: la ruta decía
/// «Ajustes → Acerca de» — el «Acerca de» se retiró en v69 y el pie vive en
/// Más y en Actualizaciones). La versión de build
/// vive en pubspec.yaml; este archivo es el espejo humano que viaja a los
/// documentos generados — antes estaba suelta en settings y los PDF ponían
/// versiones viejas a mano. El gate (scripts/quality_gate.sh paso 4/4)
/// verifica la fórmula: visible = build − 23.
library;

/// Versión visible (ronda v50 · orden del dueño: fuera las tasas
/// «Paralelo» — el mercado vive en USDT; Promedio NUEVO con los puntos que
/// el usuario elige; rebranding «Dólar BCV»; teclado del Conversor a todo
/// el ancho con borrado/insertado EN el cursor; cuentas calibradas con la
/// operación real (tipo de documento, banco con código de red, concepto
/// opcional, C.I y teléfono legibles); generador de imágenes en estándares
/// de compartir y misma Visual de Cuenta — CHANGELOG v50).
/// Versión visible (ronda v51 · Goldfish diario: el Conversor histórico
/// hereda los puntos del promedio y los pares manuales y el punto USDT
/// cae al libro local; RFC de México tecleable; el Promedio respeta la
/// cancelación y su lápiz anuncia sus puntos; ⌫ borra antes del cursor;
/// el sello histórico dice el día; error honesto en Divisas; golpe 44 en
/// la galería de widgets; nativo del widget ya sin «Paralelo» ni recursos
/// huérfanos; spikeWatch purgado cae al default; drift documental v50
/// cerrado en MVP-CRUD/README/GUIA/docs/web — CHANGELOG v51).
/// Versión visible (ronda v53 · refinamiento: «Unirme» reacciona al tecleo
/// y la vía elegida MANDA en el dial; el fallo de conexión vive EN la
/// cortina con «Reintentar» y los pasos del creador por fin se ven; el
/// sello «Sincronizado» dice la verdad; cuentas con teléfono en vivo
/// «0414-123 4567», pasaporte alfanumérico, RIF para J/G y BRASIL
/// completo (CPF · CNPJ · agência); el par manual del conversor dice su
/// nombre; el tope de la Lista habla «Marcados» con chips por divisa y
/// «Vaciar» confirma — CHANGELOG v53).
/// Versión visible (ronda v55 · limpieza del dueño: fuera el outbox de
/// sala, fuera el registro de errores (talker), fuera bienvenida/tutorial/
/// tips y fuera el módulo Análisis; la tarjeta de total de Lista se aplana
/// (cálculo en UNA fila plana + píldora de moneda) y el banner de la sala
/// baja bajo la captura, despegado del total — CHANGELOG v55).
/// Versión visible (ronda v56 · Goldfish diario: la Lista honesta hasta el
/// héroe («sin tasa» + conteo por divisa sin tasa), el alta de tasas propias
/// que habla (rechazo con toast warn), el merge honesto en el borde del
/// tope, «Más» vuelve a iluminarse en la barra móvil y el reposo de los
/// inputs al 3:1 (AA 1.4.11) — CHANGELOG v56).
/// Versión visible (ronda v57 · Goldfish diario: el borde del respaldo de
/// fotos ya no confía en rutas externas (path traversal cerrado), la línea
/// de reposo del selector y de las celdas vacías del código de sala al 3:1
/// (AA 1.4.11), el botón pequeño del kit y la píldora de fuente con golpe
/// 44, el recordatorio con app cerrada llega al centro de avisos, el merge
/// de respaldos corre UNA vez (una sola verdad) y el par igual del respaldo
/// se repara al revés — CHANGELOG v57).
/// Versión visible (ronda v58 · sistema de tasas v2.0: cascada por capas
/// Oficial → Rate-limited → DolarAPI → Snapshot con verificación de
/// rango/salto/frescura, estatus por divisa y proveedor real por tasa,
/// usdDerivedRate, cruces «Oficial Referencial · puente USD» aclarados en
/// el conversor, cop-avg local, eur-usd del BCE, alertas solo con datos
/// vivos verificados y diagnóstico con capa + estatus por divisa —
/// CHANGELOG v58).
/// Versión visible (ronda v59 · orden del dueño, 10 ajustes de producto:
/// la huella FUERA por completo; la tasa del PAR a la vista en el
/// Conversor y pares sin conversión directa eligen TIPO referencial
/// (Oficial/Mercado/Promedio por puente USD) o Manual del par, sin las
/// patas del dólar; «Mañana» fuera del selector y los findes usan la
/// última tasa publicada (y se dice); la precisión Redondeo/Preciso es
/// LOCAL del conversor y Ajustes gana «Aplicar en toda la app» (default
/// redondeo); el libro de Productos nace VACÍO (sin semillas); el tope
/// de gasto SUBE sobre la lista con porcentaje, aviso configurable
/// (default 90 %) y pop-up al sobrepasarlo; la barra inferior se oculta
/// con el teclado abierto (fin del espacio en blanco); Cashea solo en
/// Venezuela; subtítulos fuera de TODOS los headers; y la fila de tasa
/// activa sin línea de acento lateral — CHANGELOG v59).
/// Versión visible (ronda v60 · orden del dueño, selectores: criterios
/// por mercado — sin promedios forzados sobre la tasa directa y el
/// Promedio Referencial fuera del cruce COP↔VES mientras el BCV-USDT
/// sigue siendo fuente de VES —; selector activo SOLO nombre + fecha,
/// menú SOLO bandera + nombre y «Seguir usando la global» DENTRO del
/// selector; precisión con TODOS los decimales posibles; botón Agregar
/// producto sin saltos (pestañas animadas en sincronía con el teclado);
/// botones uniformes en el modal de edición; encabezado prominente del
/// módulo «Más»; Galería → Lista directa; CSV del Historial en md; y el
/// estado vacío de Cuentas centrado con guía — CHANGELOG v60).
/// Versión visible (ronda v62 · Goldfish diaria: el vuelto y el reparto del
/// checkout honestos sin tasa viva (aviso §1.2 / reparto en USD) y fuera el
/// «VES 0,00» decorativo del héroe y del hint del pago; cop-avg cuenta
/// operandos vivos (Regla 4 íntegra); sellos y widget sin refrescarse con
/// copias del libro; pago legado sin tasa ya no se suma como USD crudo; el
/// renglón homónimo llega al libro; «Se perdió el enlace» en la sala; CTA de
/// Unirme/Crear persiste con el teclado; el alta de tasa propia valida antes
/// de cerrar; foco al primer campo que falta en ítems; toggles nombrados;
/// liveRegion ×10; héroe leído UNA vez; bordes y contornos al 3:1; golpe 44
/// en el menú de tasas; 4 animaciones respetan reduced motion — CHANGELOG
/// v62).
/// Versión visible (ronda v63 · Goldfish diaria: desmarcar en sala limpia el
/// «marcó» en TODOS los pares (el clear sobrevive al protocolo); el Modo
/// offline ELEGIDO es local-ÚNICO en el histórico del conversor; el Promedio
/// de COP vive en Ayer/Fecha (gemelo ves-avg en unitsPerUSD); el tope se
/// niega a medir en silencio cuando la divisa del ítem no tiene tasa; la
/// derivada USD muere con su pata; piso 44 en los botones de diálogo; el
/// punto de avisos se anuncia y las casillas se nombran (label muerto en el
/// kit); la hoja de modos respira con la barra de gestos; contorno de
/// Tickets al 3:1; encadenado IME del alta de producto con nodos explícitos;
/// docs sin drift (api.github.com en Privacidad, engines del relay,
/// comentario del manifest y rótulo de semillas) — CHANGELOG v63).
/// Versión visible (ronda v65 · Goldfish diaria: el libro no siembra
/// «0,00» — el ítem sin tasa entra solo al asiento y metSince exige
/// precio real; la unión manual por código en Servidor viaja como prueba
/// HMAC (el relay jamás ve código ni PIN) y el welcome fuera del
/// handshake se ignora; el ciclo de polling re-arma con la config
/// (offline off, pollMinutes al tiro); una sola verdad de totales
/// (Decimal); cadena IME completa en captura y editor de ítems; el tope
/// en divisa sin tasa SE DICE; «Buscando en GitHub…» en vivo; botones de
/// carga con nombre; VeStepper/VeChip con Dynamic Type; diálogos de un
/// campo confirman con Enter; repo sin drift (bloque v64 del CHANGELOG,
/// MVP-CRUD 19 fuentes, fail-fast del keystore, badges a la ronda,
/// dependabot pub+npm) — CHANGELOG v65).
/// Versión visible (ronda v66 · orden del dueño «el módulo de Lista no
/// carga»: el motor Decimal del v65 parsea doubles NO FINITOS y lanzaba
/// FormatException DENTRO del build — un precio corrupto o una tasa
/// infinita (derivada q/0 del tablero) mataba la pantalla en el
/// dispositivo y el CI no lo veía (carritos sanos, insets 0). El parche
/// general restaura la filosofía «nunca lanza»: _decOf degrada no
/// finito → 0, la tasa no finita queda sin medir (mismo bacheo que
/// <= 0) y el tablero solo deriva con las dos patas vivas y finitas
/// (antes fabricaba infinitos con la fuente EUR muerta) — CHANGELOG v66).
/// Versión visible (ronda v67 · Goldfish diaria rebasada a la v66: el
/// doble toque en «Guardar compra» ya no duplica la compra ni los
/// productos; «Editar registro» normaliza el USD como el alta y su
/// diálogo posee sus controllers; guard de welcome endurecido con
/// isCompleted; el invitado WiFi deja de sondear WHO al conectar;
/// liveRegion en ficha/Lista/vuelto/palette/bloques de Tasas; golpe 44 en
/// dos filas de Ajustes; Historial con el Paginator del kit;
/// MiniRateCard declara botón; docs sin drift — CHANGELOG v67).
/// Versión visible (ronda v69 · orden del dueño, 5 pedidos de GUI: el
/// pegado del v64 gana SU respiro — 6 px leves bajo los botones, respetados
/// con el teclado abierto por el cuerpo scrolleable; la Lista con la SALA
/// AL TOPE bajo el título y sus ítems en BLOQUES delineados con el nombre
/// COMPLETO, el detalle pintado y TODOS los atajos (marcar · cantidad ·
/// editar · eliminar directo); los TÍTULOS unificados — Productos ·
/// Historial · Ajustes vuelven al VeTitle de 30 px al ras del tope como
/// todas las pantallas del shell; AJUSTES rediseñado de verdad: solo
/// preferencias en 4 grupos, Respaldo se muda a «Más» como módulo propio
/// y Acerca de sale por duplicado de Actualizaciones/Privacidad; y el ALTA
/// DE PRODUCTO sin el input de tienda no obligatorio — el desglose por
/// tienda del checkout intacto — CHANGELOG v69).
/// Versión visible (ronda v68 · Goldfish diaria: los 7 gemelos del
/// dispose pos-pop — 5 del GF-A2b v67 + 2 del FINAL (Servidor SSE y
/// «Editar compra») — disponen sus controllers al desmontarse la ruta de
/// verdad (VeDisposeOwner en kit) y el editor de tasa manual ya no fuga
/// el suyo; el invitado «Cerca» deja de descubrir al conectar; metSince
/// se reevalúa al editar/borrar récord; liveRegion en banner de salud,
/// resultados de Actualizaciones, error del alta de precio, aviso de
/// código duplicado y períodos de Historial/Constancia; sliders de
/// umbrales con nombre accesible; docs sin drift (desglose de la suite
/// armonizado) — CHANGELOG v68).
/// Versión visible (ronda v71 · Goldfish diaria: el rechazo de VALIDACIÓN
/// en sesión ya no tumba la sala del invitado — el aviso vive en
/// lastError con el enlace vivo; la descarga del canal dev es CANCELABLE;
/// la unión manual por Cerca ENCOLA candidatos y su guard de pérdida
/// deja de ser condición muerta; las hojas abiertas se cierran antes de
/// volver a la Lista al desconecto real; liveRegion en tope de gasto,
/// día sin tasa del Conversor y snapshot de Ajustes; ± del VeStepper
/// nombrados; golpe 44 en el QR de la sala y la «Vía» de Unirme;
/// subtítulo corto en error; chip del modo del PIN y linterna con su
/// estado; Sala Viva widget por estado — deuda v70 cerrada; docs sin
/// drift — CHANGELOG v71).
/// Versión visible (ronda v72 · Goldfish diaria: el dial de Cerca solo
/// suelta el candado con el RESULTADO real — dos requestConnection en
/// paralelo no vuelven a cruzar el `hello` con credencial en claro; los
/// otros dos rechazos de validación (bad_remove/bad_items) no tumban la
/// sala del invitado; el LWW también decide en el salto invitado; el
/// radar viejo se corta al voltear el modo; el aviso de mutación habla
/// por estado y su cláusula se FUSIONA con la confirmación (un solo
/// toast); Banxico ya cancela por timeout; campos mudos con nombre (meta
/// BCV, buscadores) y estado leído/avisos con «Sin leer ·»; las dos
/// pantallas nuevas (/respaldo · /actualizaciones) entran al gate visual;
/// rutas muertas «Ajustes → …» corregidas en UI/docs/manifest; canal dev
/// sin ventana delete→create — CHANGELOG v72).
const String kAppVersionVisible = '72';

/// User-Agent ÚNICO de las consultas de red de la app (tablero, histórico,
/// worker de fondo). Fase 2 (núcleo de tasas): antes cada capa HTTP traía su
/// propio literal y derivaban (el histórico viajaba con «ValoraVE/17»
/// cuando el tablero ya iba por «/18») — una sola constante, cero drift.
const String kValoraUserAgent = 'ValoraVE/18 (Android)';
