# ValoraVE · Experimento React Native

La app **completa recreada desde 0 en React Native** (Expo + TypeScript),
respetando cada detalle de la app Flutter de la rama `v1.1.0-dp4-paridad`
(ronda v53): mismo motor de tasas, mismo sistema de diseño «Ve», mismos
textos es-VE y las mismas reglas de producto.

```bash
npm install
npx expo start          # o: npx expo start --web para verla en el navegador
npm test                # 34 tests de paridad del dominio (jest)
npm run typecheck       # TypeScript estricto, 0 errores
```

## Qué es 1:1 con la app Flutter (verificado con tests)

| Pieza | Puerto | Evidencia |
|---|---|---|
| **Motor de tasas** | `src/core/currencies.ts` | `RateContext.plan` con las MISMAS reglas: par manual manda (v42), arista directa por selección, puente EUR visible de 4 tramos, vía dólar, `ves-avg` SIEMPRE derivado de los puntos del usuario (v50) |
| **Formato es-VE** | `src/core/fmt.ts` | `1.234,56`, COP 0 decimales, símbolo SIEMPRE tras el número (v28), `parseLocaleNum` tolerante con la regla de miles v19.6 |
| **Lectura facilitada** | `src/core/models.ts` | teléfono `0414-123 4567` (v53), C.I `V-12.345.678`, RIF para J/G, pasaporte alfanumérico, CPF/CNPJ de Brasil |
| **Cuentas por tipo** | `src/core/models.ts` | `dataLines` única fuente (fila/copia/mensaje), campos por país VE·CO·MX·US·**BR** (v53), avisos suaves con prefijo móvil |
| **Bancos** | `src/core/banks.ts` | 27 bancos VE con códigos SUDEBAN + 5 países con catálogo y colores de marca |
| **Tablero vivo** | `src/store/rates.ts` | DolarAPI (USD/EUR oficiales) + respaldo DolarVZLA + CoinGecko (tether) + TRM de datos.gov.co — **sin «Paralelo»** (v50) |
| **Sistema «Ve»** | `src/core/theme.ts` + `src/components/kit.tsx` | tokens exactos (claro/oscuro), 4 tamaños de texto, radios 16/12/píldora, golpe 44, inputs subrayados con etiqueta flotante (v52), teclado de calculadora con ⌫ largo que limpia (v29) |

## Pantallas

- **Inicio** — tablero del país: héroe Dólar BCV con frescura SIEMPRE (v50),
  brecha USDT vs BCV, editor de los puntos del Promedio.
- **Conversor** — patrón calculadora: campos gemelos sin «De/A» (v50), el pad
  escribe, swap con display==valor (v53), selector `Tasa:` con nombre coloreado.
- **Lista** — jerarquización V1 «unidos» (v52): el CÁLCULO ENCIMA del total en
  la misma tarjeta, denominación que viaja con la cifra, captura con etiquetas
  flotantes, tope con «Marcados» y chips por divisa (v53), «Vaciar» confirma.
- **Cuentas** — alta por tipo y país con teléfono en vivo, catálogo de bancos
  con código de red, monograma con color de marca.
- **Sala** — el hub del prototipo (modos, dos puertas, PIN de emojis en vista
  previa) con terminología honesta (ESCUCHAR, no «escanear») y el sello
  «Sincronizando…» que dice la verdad (v53).
- **Ajustes** — país, tema, precisión, puntos del Promedio, tasa manual y par
  manual USD/VES (v42).

## Qué es DEMO en este experimento (honesto)

La **sincronización P2P entre teléfonos** (Cerca/WiFi/BT/relay con su propia
tecnología) vive en la app Flutter. Aquí la Sala funciona en LOCAL: puedes
crear la sala, ver el código XXXX-XXXX, el PIN y la lista compartida en tu
teléfono, pero no hay enlace de radio. Ese es exactamente el puerto que
exige plugins nativos (nearby_connections, socket.io y demás) y queda
documentado como el paso 2 del experimento.

## Verificación

- `npm run typecheck` — TypeScript estricto, 0 errores.
- `npm test` — 34/34: motor (BCV/USDT/brecha/promedio/pares manuales/puente
  EUR/vía dólar), formato es-VE, cuentas VE/US/BR, avisos suaves, catálogos,
  carrito normalizado — **los mismos números que la suite Flutter**.
- `npx expo export --platform web` — bundle que corre (verificado en vivo:
  carga la tasa real del BCV desde dolarapi.com y el conversor calcula).
