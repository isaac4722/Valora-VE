# HALLAZGOS v37 — Ajustes del Conversor por orden del dueño

**Rama:** `v1.1.0-dp4-paridad` · **Fecha:** 2026-11-30 · **Versión:** 1.18.0-beta+61 · visible 38
**Alcance:** selector del Conversor, tamaño, swap, fuentes del par, precisión
y compartir.

---

## Causa raíz y cambios

### C-1 · El selector mostraba la conversión
- **Síntoma:** «No debe salir en el selector afuera, no puede salir nada de
  conversión; debe ser `BCV  hace instantes`».
- **Causa:** el selector era un `Text.rich` con nombre + `1 BASE = N QUOTE`
  + dirección + frescura.
- **Fix:** una sola línea — nombre coloreado a la izquierda y frescura a la
  derecha (`BCV` · `hace instantes` / `sin tasa`). La conversión vive
  únicamente en los campos De/A.
- **Archivo:** `lib/features/converter/converter_screen.dart`.

### C-2 · El texto pequeño «≈» sobraba
- **Síntoma:** «el texto pequeño ("≈") quitarse».
- **Causa:** una línea `≈ 43,2563` aparecía cuando la vista recortaba
  decimales.
- **Fix:** se eliminó la línea y sus variables (`recorta`, `exacta`,
  `viewDec`). La precisión se verifica por el resultado y por el ajuste
  persistido.
- **Archivo:** `converter_screen.dart`, `test/widgets_test.dart`.

### C-3 · El swap colisionaba con los inputs
- **Síntoma:** «el botón swap está colisionado con los inputs».
- **Causa:** la fila del swap medía 44 px y el botón 44×44 tocaba los
  bordes de los dos campos.
- **Fix:** la fila mide 56 px; el botón 44×44 queda centrado con 6 px de
  aire arriba y abajo. El hairline sigue cruzando la pantalla.
- **Archivo:** `converter_screen.dart`.

### C-4 · Solo aparecía una tasa para la conversión
- **Síntoma:** «solo se coloca 1 tasa para la conversión... deben aparecer
  todas y cada una de las que existen entre sí, ej: BCV, Paralelo, Promedio
  y Manual».
- **Causa:** la hoja filtraba por `plan.sourceIds`, que solo trae las
  fuentes que el plan usa (una para un par directo).
- **Fix:** `_sourcesForPair()` devuelve **todas** las fuentes directas del
  par (`base == from && quote == to` o su inversa): USD→VES muestra BCV,
  Paralelo, Promedio y Manual. Si el par va por un puente (EUR→VES→USD),
  devuelve las fuentes de cada tramo, sin colar divisas que no participan.
- **Archivo:** `converter_screen.dart`.

### C-5 · La precisión estaba mal ubicada
- **Síntoma:** «el botón de redondeo o preciso debe ubicarse mejor».
- **Causa:** la píldora vivía en la fila del rótulo «FECHA DE LA TASA».
- **Fix:** la píldora «Redondeo / Preciso» vive en la cabecera, a la derecha
  del título «Conversor». Es un ajuste del conversor completo y queda a la
  vista sin competir con la fecha.
- **Archivo:** `converter_screen.dart`.

### C-6 · Compartir solo debe generar imagen
- **Síntoma:** «los botones de compartir solo deben generar imágenes y no
  texto, para eso existe el de copiar».
- **Causa:** el botón de compartir abría una hoja con dos formatos (Texto e
  Imagen PNG).
- **Fix:** el botón de compartir llama a `_renderCard()` y comparte el PNG
  directamente; el botón de copiar sigue copiando texto. Se retiró la hoja
  de exportación del flujo de compartir.
- **Archivo:** `converter_screen.dart`.

### C-7 · Identidad visual
- **Síntoma:** «define una identidad visual y que todo lo tenga; el que se
  está construyendo se ve bien».
- **Fix:** el conversor usa la misma piel que Inicio/Ajustes: superficie +
  hairline + radio 12/16, tinta de categoría, tipografía Inter/SpaceGrotesk
  y aire de 12 px entre bloques. El selector, los campos y el swap comparten
  el mismo borde y radio.
- **Archivos:** `converter_screen.dart`, `ui.dart`.

---

## Antes / después

| Pieza | Antes | Después |
|---|---|---|
| Selector | `BCV · 1 USD = 36,5100 VES · hace X` | `BCV` + `hace X` |
| Línea «≈» | presente | eliminada |
| Fila del swap | 44 px (tocaba inputs) | 56 px (6 px de aire) |
| Fuentes del par | solo la del plan | todas las directas del par |
| Precisión | fila de la fecha | cabecera, junto al título |
| Compartir | hoja con Texto + Imagen | solo PNG; texto en Copiar |

---

## Criterios de aceptación

1. El selector muestra exactamente `BCV` a la izquierda y `hace instantes`
   (o `sin tasa`) a la derecha; no aparece `1 USD = ...`.
2. No existe ningún texto `≈` en el conversor.
3. El swap no toca los bordes de los campos; hay 6 px de aire.
4. Al abrir el selector en USD→VES aparecen BCV, Paralelo, Promedio y Manual.
5. La píldora Redondeo/Preciso está en la cabecera y persiste.
6. El botón de compartir genera solo la imagen PNG; el de copiar sigue
   copiando texto.
7. `flutter analyze` 0 · suite 381/381 · quality gate VERDE.

---

## Verificación

- `flutter analyze` (3.47.4): **0 issues**.
- Suite completa: **381/381 verdes**.
- Gate visual: **6/6** con los goldens regenerados.
- `quality_gate.sh`: VERDE.
- Versión 1.18.0-beta+61 · visible 38.
