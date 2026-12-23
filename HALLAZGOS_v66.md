# HALLAZGOS v66 · Orden del dueño: «el módulo de Lista no carga»

Encargo directo del dueño (23/12/2026): tras la ronda v65, el módulo de
Lista no carga en el dispositivo — verificar y volver a arreglar. Sin
issue en el repo; diagnóstico con reproducción local.

Gate: `flutter analyze` 0 · **630 tests** (623 + 7 nuevos de v66) ·
`quality_gate.sh` VERDE (contrato y drift de versión incluidos) ·
bump 1.19.0-beta+90 (visible 67 = build − 23).

## Reproducción (lo que el CI no podía ver)

1. **SDK 3.47.5 local** (el mismo pin del CI) + arranque COMPLETO de la
   app (`app.main` con Hive real en directorio temporal, insets reales
   59/34, vertical y landscape): la Lista CARGA limpia — el fallo NO es
   del shell v64 ni del router.
2. **Estado del dueño** (carrito heterogéneo VES/USD/COP + tope +
   productos + tasas vivas del tablero): la Lista CARGA en vertical y
   landscape.
3. **Datos no finitos** — el vector real: con un precio `inf`/`NaN` en
   el carrito, o una tasa `inf` viva en el tablero, el build de la
   Lista MUERE con `FormatException: Infinity/NaN is not a valid
   format` — pantalla en blanco: «no carga». Los otros módulos siguen
   vivos (solo la Lista llama al motor Decimal al construir el héroe).
   Los tests de CI corren con carritos sanos y tableros finitos: jamás
   lo veían.

## Causa raíz

El v65 (GF-A6 «una sola verdad de totales») movió los totales de la
Lista al motor Decimal exacto de `core/analytics.dart`. `Decimal.parse`
del paquete `decimal 3.0.2`:

- acepta notación científica (`5e-7` → OK),
- **lanza `FormatException` con `Infinity` y `NaN`**.

La aritmética `double` que vivía antes pintaba basura pero no moría; el
motor exacto mató la pantalla. Dónde entra un no-finito:

- **Precio**: dato viejo de Hive/relay (jsonDecode de Dart es estricto,
  pero un asiento computado por una versión anterior con división `x/0`
  puede dejar inf en memoria/sesión).
- **Tasa**: `data/board.dart` Regla 1 — `usdDerivedRate = q / e.rate`
  con la fuente EUR muerta (rate 0, que sobrevive como stale_snapshot
  del ciclo previo) y su par vivo → **inf fabricado en el tablero** que
  llega vivo al motor.

## El parche (general, como pidió el dueño)

La filosofía de la app es «nunca lanza»: parseLocaleNum, CurrencyX.from
y fmtNum ya degradan. El motor exacto ahora también:

- **`core/analytics.dart`**
  - `_decOf(double)`: no finito → `Decimal.zero`. La línea corrupta
    aporta 0 y el RESTO del carrito sigue sumando; el ítem se pinta
    «—» (fmtNum ya degradaba).
  - `cartTotals`: la tasa `u` no finita → sin medición en USD (mismo
    bacheo que `u <= 0`; el ítem sigue contando en su divisa).
  - `computeChange`: tasa no finita → misma salida que sin tasa;
    montos no finitos → 0.
- **`data/board.dart`** — `usdDerivedRate` solo se deriva con las DOS
  patas vivas y finitas (`q` y `e.rate`); si no, la derivada se LIMPIA
  (extensión de la v63 GF-A5: la pata muerta también es la propia
  fuente). Fin de la fábrica de infinitos.
- **Capa de pintura**: ya era inmune (fmtNum/fmtRate pintan «—»);
  AnimatedNumber delega en fmtNum.

## Guardián (test/v66_test.dart · 7 tests)

1. Motor: precio inf/NaN degrada a línea 0, no lanza (la línea sana
   sigue sumando).
2. Motor: tasa no finita → sin medir en USD, no lanza.
3. Motor: computeChange con no-finitos → sin medir, no lanza.
4. Board: fuente EUR muerta (rate 0, resucitada como stale del ciclo
   previo) + par vivo → derivada LIMPIA (antes: inf).
5-7. GUI con insets reales (59/34) y fuentes reales: la Lista CARGA con
   precio inf, con precio NaN y con tasa viva infinita — antes:
   pantalla muerta.

## Auditaria de la clase de error (el resto del código)

- `Decimal.parse` SOLO vive en `core/analytics.dart` (grep en lib/): la
  cobertura del parche es total.
- `unitsPerUSD` puede DEVOLVER no-finito solo si el tablero lo siembra
  (ahora imposible desde mergeRegionBlocks); su consumo de pintura
  degrada por fmtNum/fmtRate.
- `jsonDecode` de Dart rechaza `Infinity`/`NaN` literales: la importación
  de backups no puede sembrarlos directamente.
- El bootstrap completo (`app.main`) y el shell v64 (MediaQuery del
  wrapper) quedaron VERIFICADOS limpios por la reproducción 1-2.
