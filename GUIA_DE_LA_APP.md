# Cómo funciona ValoraVE — guía de la app

> Documento de referencia para el dueño y para quien llegue al código.
> Versión descrita: **1.19.0-beta (ronda v72)** · rama `v1.1.0-dp4-paridad`.
> La versión con formato (Word/PDF) se entrega junto a cada ciclo.

## 1. Qué es

ValoraVE es un **libro de precios y divisas de Venezuela** que vive en el
teléfono: ¿a cuánto está el dólar (y el euro) hoy?, ¿cuánto es mi dinero de
una moneda a otra? y ¿cuánto me cuesta lo que compro? Todo lo que guardas
permanece en el teléfono: **offline primero, sin cuentas, sin nube**.

## 2. Principios del producto

- **Una cifra protagonista** por pantalla (equivalencia en Inicio, total en
  Lista, resultado en Conversor).
- **Formato venezolano**: miles con punto, decimales con coma
  (`1.500,100 Bs`).
- **Compartir = imagen, Copiar = texto.**
- **El texto nunca se corta ni se encoge ilegible**: la cifra grande reduce
  tamaño gradualmente antes de romper la línea (`FittedBox.scaleDown`
  solo en valores); los subtítulos ENVUELVEN a 13.5 px reales.
- **Títulos/headers SOLOS**, con la separación requerida; la puerta de la
  SALA ACTIVA bajo la zona de captura de la Lista (banner v55 del
  prototipo del dueño: punto vivo + código + dispositivos) y «Cálculo
  Cashea» en la barra inferior; el Historial de compras vive en Más.
- **Iconos grandes y centrados**: `VeIconBtn` 36/17 por defecto; escáner
  40/18; «atrás» de pantallas internas 40/20.

## 3. Mapa de pantallas

| Pestaña / ruta | Qué hace |
| --- | --- |
| `/` Inicio | Equivalencia «1 USD = X Bs» de la fuente activa (Dólar BCV por defecto), acciones del día, resumen del mes y actividad. Header sin lupa (avisos · tema · ajustes). |
| `/tasas` | Héroe «Cualquier par» (dos divisas y su tasa efectiva: directa, cruzada o manual de par «1 COP = X VES») + tablero de fuentes por divisa (Oficial · Promedio · Mercado · Manual), brecha, diagnóstico; fuente por módulo. |
| `/conversor` | Conversión con fecha **Ayer · Hoy · Fecha** (v59: sin «Mañana»; sábados y domingos usan la última tasa publicada y la app lo dice); selector activo con SOLO nombre de la tasa + frescura (v60); precisión Redondeo/Preciso propia del conversor (la escala de Ajustes pinta toda la app solo si activas «Aplicar en toda la app»); pares sin conversión directa eligen tipo referencial (Oficial/Mercado/Promedio por puente USD) o Manual del par; panel de cobro (pago móvil, transferencia, Zelle) con Compartir (imagen) y Copiar (texto). |
| `/lista` | Calculadora de compras: tarjeta héroe PLANA (v55: «CÁLCULO DE LA LISTA» + fuente con su tinta + cifra viva y píldora de moneda en UNA fila; total con su denominación al lado), captura QUÉ·CUÁNTO·DÓNDE con etiquetas flotantes en tarjeta propia, banner de SALA ACTIVA bajo la zona de captura, **tope de gasto del mes** (v59: sobre la lista, con barra, porcentaje, aviso configurable al acercarse al límite y pop-up si un ítem lo sobrepasa), barra pegadiza con **Cálculo Cashea** (inicial + cuotas quincenales, solo cálculo — v59: solo con país Venezuela) y **Cerrar compra** (checkout con vuelto multi-divisa, división de cuenta y foto de ticket; v62: sin tasa viva para la divisa de cálculo el vuelto avisa honesto y el reparto respira en USD — nada de «0,00» decorativo). Honestidad v56: el héroe dice «sin tasa» cuando la divisa de cálculo no tiene tasa viva y avisa con el conteo de ítems por divisa sin tasa. |
| `/sala-viva` | La sala en vivo (v52 · prototipo del dueño): héroe del anfitrión con «CÓDIGO DE LA SALA» (código grande XXXX-XXXX, chips pública/PIN, emojis a la vista, QR desplegable con PNG) o del invitado (anfitrión + código), PERSONAS con rangos y gobierno (expulsar), LISTA COMPARTIDA con sello «Sincronizado», progreso y alta rápida; roles anfitrión/co-propietario/editor/visualizador; si el anfitrión se cae en modo Servidor, el primer co-propietario reclama la sala; sin co-propietario la sala cierra honesta con `host_lost` (v61: ventana extra de 2×30 s — jamás un limbo) y en Cerca/WiFi/Bluetooth la sala cierra con aviso honesto. |
| `/sala`, `/sala/unirse`, `/sala/crear` | Hub de la sala (v52 · prototipo del dueño): tarjeta MODO DE CONEXIÓN (Cerca/WiFi/BT/Servidor + URL del servidor propio), dos puertas — **Unirme** (nombre, 8 celdas del código, «Vía [modo]» con hoja de modos, QR/deep link que SOLO LLENA el contexto, PIN de emojis si aplica, overlay de conexión con pasos y reintentar) y **Crear** (anfitrión, sala, pública, PIN 3-4 aleatorio/manual en vista previa) — y SALAS CERCANAS con escucha explícita (radar, orden y búsqueda). La unión manual por código conecta a cualquier sala pública del modo (v52) y el «conectando» jamás es eterno (guardián con corte honesto). |
| `/productos`, `/tickets`, `/historial` | Libro de precios, fotos de recibos, compras cerradas con constancia. |
| `/cuentas` | Cuentas de cobro (v42: en «Más», fuera de Ajustes): pago móvil, transferencia y Zelle por país — VE · CO · MX · US · BR (v53) con su catálogo de bancos y campos. |
| `/ajustes` | Una pantalla por secciones (v69: 4 grupos — Básico (país y decimales · datos y conexión) · Tasas · Personalización · Avisos y eventos — con diagnóstico, apariencia y la tarjeta principal del Inicio; el Respaldo y el «Acerca de» viven en «Más»). |
| `/respaldo` | Respaldo completo (v69, orden del dueño: módulo propio en «Más»): JSON replace/merge + automático semanal, con la Zona de peligro. |
| `/actualizaciones` | Actualizaciones (v70): canal dev rodante — la pre-release «dev-latest» del propio repo (versión REAL leída del `dev-version.json` adjunto, best-effort; los tags «v*» siguen mandando si el canal no responde), descarga in-app cancelable (v71) e instalación por el canal nativo. |

## 4. Cuentas y cobro por tipo (H-43)

| Tipo | Campos | Nota |
| --- | --- | --- |
| Pago Móvil | banco · cédula · teléfono (11) | el panel del Conversor arma el cobro; Compartir = imagen (chat 1:1 · historia 9:16), Copiar = texto; el teléfono VE se formatea en vivo («0414-123 4567») |
| Transferencia | banco · tipo · número · cédula — en US: **routing ABA (9)** + número, sin cédula; en MX: CLABE 18 + RFC | sin teléfono — el tipo decide qué existe |
| Zelle | titular · correo o teléfono US | validación suave de correo/teléfono |
| Brasil (v53) | CPF (11) o CNPJ (14) · banco · Agência (4-5) · cuenta | transferencia; bancos BR por monograma de marca; también aparece en Pago Móvil/transferencia según el tipo elegido |

`PayAccount.dataLines` es la única fuente para fila, copiado, mensaje y
tarjeta; la migración de respaldos viejos no pierde datos.

## 5. Exportación (PDF/imágenes)

- Composición a **360 px lógicos** con la tipografía real (11 · 13.5 · 17 ·
  30) y rasterizado ×3 → 1080 px (constancia 4:5 exacto 1080×1350).
- Compartir como imagen en los **estándares de compartir** (v50): chat
  1:1 (1080×1080) e historia 9:16 (1080×1920) — el motor conserva
  feed 4:5 y publicación 16:9 pero no se ofrecen (no es un publicador a
  redes). El Conversor, el cobro de Pago Móvil y la tarjeta CUENTA+DATOS
  con QR honran el formato elegido.
- PDF de constancia: fuentes de marca embebidas (Inter + Space Grotesk con
  degradación honesta), márgenes 44 pt, encabezado y pie en todas las hojas
  («Página n»), cabecera de tabla repetida.
- UNA tubería de render (`renderSharePng` → `renderOffstagePng`); errores en
  tres capas con mensajes en cristiano (generar / compartir / imprimir).

## 6. Builds (solo APK)

El paquete de cada ciclo lleva **exactamente 4 APK** + LEEME + checksums
(sin `.aab`, sin binarios no instalables):

| APK | Para qué |
| --- | --- |
| `universal` | cualquier teléfono (opción segura) |
| `arm64-v8a` | la mayoría desde 2016 |
| `armeabi-v7a` | teléfonos antiguos |
| `x86_64` | emuladores/tablets Intel |

La app avisa de versiones nuevas: **Más → Actualizaciones** (v70: el canal
dev rodante es la pre-release «dev-latest» que el Build re-publica en cada
push a la rama — su versión real viaja en el `dev-version.json` adjunto;
los tags «v*» siguen siendo el respaldo si el canal no responde).
La descarga in-app es cancelable (v71): salir de la pantalla corta la
bajada sin colgar radio ni dejar archivos a medias.

## 7. Datos y privacidad

Base local (Hive) · respaldo JSON exportable/importable (reemplazar o
fusionar) · fotos de tickets viajan dentro del respaldo. (v55: el
buffer de registros técnicos y su visor se retiraron con el módulo;
v59: el candado biométrico se retiró por completo — sin huella en toda
la app, respaldos viejos con esas claves cargan igual.)

## 8. Verificación de cada ciclo

- `flutter analyze` 0 (SDK pineado 3.47.5, §4.16 del MVP-CRUD).
- Suite completa verde (661 tests: 587 + 9 v62 + 15 v63 + 1 v64 + 11 v65 +
  7 v66 + 3 v67 + 4 v68 + 5 v69 + 5 v70 + 8 v71 + 6 v72 · desglose
  armonizado en v68, GF-C10 · v72 completa la cadena).
- Gate visual: goldens 390×844 regenerados y auditados con VLM
  (`scripts/visual_gate` — 19 desde v72: /respaldo y /actualizaciones
  entraron al gate con la ronda v72, GF-B23).
- CI (analyze+tests+auditoría de prohibiciones) y Build (APKs) en GitHub
  Actions; ambos verdes antes de cerrar la ronda.
