# ValoraVE · Flutter nativo (v2)

<div align="center">

[![CI](https://github.com/isaac4722/Valora-VE/actions/workflows/ci.yml/badge.svg?branch=v1.1.0-dp4-paridad)](https://github.com/isaac4722/Valora-VE/actions/workflows/ci.yml?branch=v1.1.0-dp4-paridad)
[![Build](https://github.com/isaac4722/Valora-VE/actions/workflows/build.yml/badge.svg?branch=v1.1.0-dp4-paridad)](https://github.com/isaac4722/Valora-VE/actions/workflows/build.yml?branch=v1.1.0-dp4-paridad)

</div>

> 📦 **Descarga actual:** [Última release](https://github.com/isaac4722/Valora-VE/releases/latest) — **4 APK firmados** (armeabi-v7a · arm64-v8a · x86_64 · universal), ofuscados (`--obfuscate --split-debug-info`), más un ZIP con LEEME y checksums. Desde v31 las releases son **solo APK** (el AAB se retiró): androids viejos (v7a), nuevos (arm64-v8a), **emuladores (x86_64)** y un **APK universal todo-en-uno** que instala sin saber la arquitectura.
>
> El historial completo de rondas vive en [CHANGELOG.md](CHANGELOG.md).
> El proceso de desarrollo queda en [AGENTS.md](AGENTS.md) (contrato y
> gobernanza) y [docs/DOCUMENTACION.md](docs/DOCUMENTACION.md) (guía y verdad
> funcional); la bitácora es [PROGRESS.md](PROGRESS.md) y los pendientes
> abiertos viven en [docs/archivo_hallazgos.md](docs/archivo_hallazgos.md).
> Este README describe solo la app.

**ValoraVE** es una app Android nativa (Flutter/Dart puro) para saber
cuánto vale tu dinero en Venezuela: Dólar BCV y referencia USDT, conversor
multi-divisa (USD · VES · EUR · COP · BRL · MXN · USDT), lista de compras
compartida en vivo y libro de precios por producto — todo
**offline-first**, en tu teléfono.

## Módulos
| Módulo | Qué hace |
|---|---|
| **Inicio** | la tasa del día con su fuente, cuatro acciones rápidas, tu mes y tu actividad reciente; la cotización completa vive en Tasas y los módulos secundarios en Más |
| **Conversor** | teclado propio VeKeypad, la tasa del par a la vista, precisión Redondeo/Preciso propia del módulo (aplicable a toda la app desde Ajustes), puente USD + EUR visible, fecha histórica honesta (findes con la última tasa publicada) y **Pago Móvil** compartible (cuentas propias con titular y logos reales de 68 bancos — VE · CO · MX · US · BR; los 10 de BR van por monograma de color de marca) |
| **Lista** | tope de gasto del mes sobre la lista (barra, porcentaje, alerta configurable y aviso al sobrepasarlo), **Cálculo Cashea** (Venezuela), checkout con vuelto, división de cuenta y foto de ticket, **sala en vivo** |
| **Productos** | libro de precios con tiendas, sparklines, metas con aviso, CSV ⇄, escáner |
| **Historial** | asientos por compra, filtros, CSV de compras y de movimientos, constancias |
| **Tasas** | cotización completa por divisa, héroe «Cualquier par» (tasa directa, cruzada o manual de par), tus tasas con nombre y el estado de cada fuente |
| **Más** | Productos, Tickets, Historial, Cuentas (cobro por país VE·CO·MX·US·BR), Respaldo (v69: módulo propio `/respaldo`), Ajustes, Actualizaciones y Privacidad (la Sala vive en la Lista) |
| **Ajustes** | una pantalla por secciones (v69: 4 grupos): Básico (país y decimales · datos y conexión) · Tasas · Personalización · Avisos y eventos (el Respaldo y el «Acerca de» viven en «Más») |

La sala en vivo tiene **dos transportes** con el mismo protocolo
(`lista-sync`): un **servidor socket.io** que tú decides (viene en
`server/lista-sync/`, listo para desplegar con Bun o Node ≥ 23.6) y
**Cerca** (Google Nearby Connections: WiFi-Direct/Bluetooth, sin
internet). (Fase 4: los transportes WiFi local y Bluetooth clásico se
retiraron para recortar la superficie de mantenimiento.) Sin conexión,
los cambios de la lista simplemente no salen (v55: sin cola offline).

## Cómo compilar
```bash
flutter pub get
flutter run                 # debug
flutter test                # unit + widget

# release (requiere android/keystore.properties — ver example):
flutter build apk --release --split-per-abi \
  --obfuscate --split-debug-info=build/symbols/apk   # 3 APK, uno por ABI
flutter build apk --release \
  --obfuscate --split-debug-info=build/symbols/apk   # universal (todo-en-uno)
# (sin AAB desde v31: la distribución del proyecto es SOLO APK —
# instalación directa + Release de GitHub, sin Google Play)
```

## Cómo hacer una release
Gates locales: `bash scripts/quality_gate.sh` (analyze + tests) e
integration tests en emulador. Un tag `v*` dispara el workflow
`build.yml`, que publica la GitHub Release con 4 APK (armeabi-v7a ·
arm64-v8a · x86_64 · universal) + ZIP (LEEME + checksums), firmados
con el keystore de secrets y ofuscados; sin AAB desde v31.

## Permisos (y por qué)
| Permiso | Uso |
|---|---|
| `INTERNET` + `ACCESS_NETWORK_STATE` | tablero de tasas, sala por servidor, degradación offline |
| `CAMERA` | foto de ticket y escáner de códigos |
| `VIBRATE` | háptica del escáner |
| `POST_NOTIFICATIONS` | alertas locales de picos/metas/brecha (API 33+) |
| `BLUETOOTH_SCAN/ADVERTISE/CONNECT` | sala P2P sin internet (API 31+) |
| `BLUETOOTH` + `BLUETOOTH_ADMIN` (legados, API <31) | sala Bluetooth clásica en Androides antiguos |
| `ACCESS_FINE_LOCATION` (API <31) | descubrimiento Nearby en dispositivos Android antiguos |
| `NEARBY_WIFI_DEVICES` | transporte «Cerca» (Nearby) en API 33+ |
| `SCHEDULE_EXACT_ALARM` + `RECEIVE_BOOT_COMPLETED` | alarmas exactas de alertas/recordatorio que sobreviven al reinicio (ver NOTIFICACIONES §3) |
| `REQUEST_INSTALL_PACKAGES` | instalar la actualización descargada desde Más → Actualizaciones |

Nada más fuera de la tabla. Sin FCM: las notificaciones son locales (canales
`rate_alerts`, `price_targets`, `reminders`, `room_activity`, `default`).

## Documentación
- [CHANGELOG.md](CHANGELOG.md) — historial de versiones

## Privacidad
Sin cuentas, sin telemetría, sin nube: todo vive en tu teléfono. Los
respaldos son JSON tuyos. Fuentes de tasas: dolarapi.com (VE/CO/MX/BR),
dolarvzla.com (respaldo BCV), datos.gov.co, AwesomeAPI,
api.frankfurter.dev (respaldo MX), api.coingecko.com (tether),
p2p.binance.com (referencia P2P USDT), criptoya.com, open.er-api.com,
www.banxico.org.mx, www.bcv.org.ve y olinda.bcb.gov.br (oficiales
directos: PTAX de Brasil, v58) y el worker público de CalculaYa
(USDT↔Bs y respaldo BCV) — consultas anónimas directas. El canal de
actualizaciones consulta y descarga de api.github.com / github.com
(Releases del propio repo, anónimas y sin credenciales — v63, antes
declarado por omisión). iOS no es canal de soporte: la carpeta ios/ es plantilla sin
mantenimiento (v41).

## Licencia
Software **PROPIETARIO** — Copyright (c) 2026 isaac4722. Todos los
derechos reservados. Sin uso público, sin distribución, sin
modificación ni reutilización de código sin autorización previa,
expresa y por escrito del titular. Ver el archivo
[LICENSE](LICENSE) completo. La visibilidad pública de este
repositorio NO es una autorización de uso.
