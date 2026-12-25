# Nomenclatura de tasas (ISO 4217)

Convención única para nombrar y mostrar tasas en ValoraVE. Se aplica en el
Conversor, la hoja de fuentes, Tasas, Historial, Ajustes y cualquier texto
que diga de dónde sale una cifra.

## 1. Divisas

Códigos ISO 4217 en mayúsculas: USD, VES, EUR, COP, BRL, MXN. USDT no es ISO
4217; se usa el ticker. Nunca «Bs» ni «dólar» solos cuando el contexto pueda
confundir. «Bs» solo como símbolo junto a la cifra (`36,51 Bs`), nunca como
nombre de la divisa.

## 2. Dirección del par

Toda tasa se escribe con dirección explícita:

```
BASE → QUOTE
1 BASE = N QUOTE
```

- `USD → VES · 1 USD = 36,5100 VES`
- `EUR → VES · 1 EUR = 40,20 VES`
- `VES → USD · 1 VES = 0,0274 USD` (inversa)

La dirección **nunca** se esconde dentro del nombre de la fuente. Un nombre
como «Oficial a Bs» es ambiguo: no dice qué divisa es la base ni cuál es la
cotización. Se usa `RateSource.shortLabel` (Dólar BCV, Promedio, Manual,
TRM, Mercado, Brasil, Banxico, Oficial, COP, BRL, Euro BCE, USDT y Global —
v51: la «Paralelo» se retiró en v50 por orden del dueño y la lista acompaña
al catálogo vivo; v67: la lista recupera la familia euro y cripto que el
catálogo ya tenía) y la dirección se escribe aparte con los códigos.

## 3. Fuentes

Cada fuente tiene `id`, `label`, `shortLabel`, `pairCode` (`BASE → QUOTE`),
categoría (oficial/mercado/promedio/manual) y frescura a partir de
`board.fetchedAt` (la última consulta del tablero vivo). **v62 (GF-A2):**
en las tasas manuales y en las copias de respaldo servidas del libro
(`entry.isSnapshotFallback`) manda `entry.updatedAt` (la fecha real de
publicación del dato) — el sello de frescura nunca avanza con una ingesta
de respaldo.

## 4. Dónde aparece

- **Selector del Conversor**: una sola línea — nombre coloreado + frescura
  (`Dólar BCV · hace instantes`; en fecha histórica, `tasa del 12-dic-2026` —
  v51). **No muestra la conversión**: el resultado vive bajo el monto. La
  dirección `BASE → QUOTE` aparece en la hoja de fuentes, no en el selector
  (v50: los campos «De/A» se retiraron; el rótulo es «Tasa:» al lateral).
- **Hoja de fuentes**: cada fila — nombre + `BASE → QUOTE · hace X` + cifra.
- **Tasas**: filas por divisa con el mismo nombre y color.
- **Historial**: badge con el color de la fuente de la compra.
- **Tarjeta compartida / clipboard**: solo el nombre de la fuente; la
  tarjeta ya dice `1 BASE = N QUOTE`.

## 5. Tasa manual de par (v42)

Además de las fuentes por divisa, el usuario puede fijar una **tasa de
par**: «1 COP = X VES» (o el cruce que use), sin pasar por el dólar.

- Se guarda en `AppData.manualPairRates` con la clave canónica
  `BASE/QUOTE` (`USD/VES`); el inverso se deriva (`1 X VES = Y COP`).
- **Precedencia**: si existe par manual, manda sobre cualquier arista
  viva para ese cruce (y su inverso) — `RateContext.plan()`.
- Si el par involucra USD, también manda en la normalización
  (`unitsPerUSD`): la Lista y el Conversor muestran la MISMA cifra.
- Origen visible: «Tasa manual tuya» en el héroe de Tasas.

## 5bis. Puentes

Algunos pares no tienen una arista directa y se calculan en dos tramos. Por
ejemplo `BRL → MXN` usa `USD → BRL` y `USD → MXN` (puente USD). `EUR → USD`
SÍ es directo con la fuente «Euro BCE» (arista `eur-usd`, v58) — el puente
por VES solo aplica con la fuente EUR por defecto (`eur-ves-oficial`).
El selector muestra la fuente principal y, entre paréntesis, la dirección de
esa fuente (`EUR → VES`); la hoja muestra **todas las fuentes directas del
par** (o de cada tramo del puente — `_sourcesForPair`, v37+); el formato
sigue siendo `1 EUR = N USD`.

## 6. Accesibilidad

El color nunca es el único portador del significado: el nombre y la
dirección siempre están en texto. El texto coloreado usa `textInk` (versión
oscurecida en claro) para cumplir AA sobre el tinte de su propio color. Los
sellos (`SourceSeal`) conservan la palabra en `Semantics`.
