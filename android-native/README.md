# ValoraVE nativo (Android/Kotlin)

Port experimental de la app Flutter de ValoraVE a Android nativo con Jetpack Compose.
Rama: `experimental/v1.1.0-dp4-paridad-kotlin` (derivada de `v1.1.0-dp4-paridad`).

Paridad de versión con la rama Flutter: **1.19.0-beta+85** (versionCode 85).

## Tabla de mapeo ejecutada (Flutter → nativo)

| Flutter | Nativo implementado | Notas |
| --- | --- | --- |
| `go_router` | `androidx.navigation:navigation-compose:2.8.1` | Grafo declarativo en `ui/nav/` con deep-links (`valorave://`) y transiciones slide. **Desviación:** el plan sugería Navigation 3; se mantiene navigation-compose 2.8.1 (estable, el grafo ya está construido y probado sobre él). |
| `provider` | `StateFlow` + `ViewModel`/controladores en `state/` | `Graph` como contenedor manual de dependencias (paridad de providers). **Desviación:** sin Hilt — el grafo de la app es plano (1 controlador + 1 store), el DI manual evita KSP y reduce el tiempo de build sin pérdida de comportamiento. |
| `hive` (cajas de strings JSON) | Archivos JSON con la MISMA forma (`valorave.data/notifs/snapshots.json`), escritura atómica en executor mono-hilo | Hive aquí no es relacional: son 3 cajas de strings JSON. Room(KSP) modelaría tablas que no existen en la fuente; se conservó la forma exacta (claves y shape) para que los respaldos/portabilidad sean 1:1. |
| `shared_preferences` | **Jetpack DataStore (Preferences)** con `SharedPreferencesMigration` de `valorave.prefs` | `data/SettingsStore.kt`: claves idénticas → migración transparente. Escrituras asíncronas off-main; lecturas síncronas baratas (DataStore cachea en memoria). |
| `dio` + SSE | `okhttp:4.12.0` + `okhttp-sse:4.12.0` + `org.json` | **Desviación:** sin Retrofit — Board hace fan-out imperativo multi-proveedor con timeouts por regla; OkHttp directo es el mismo motor que usa Retrofit por debajo, con menos capas. |
| `socket_io_client` | `io.socket:socket.io-client:2.1.2` | Transporte SERVIDOR de la Sala Viva (WebSocket forzado, reconnect). |
| `nearby_connections` | `play-services-nearby:19.3.0` | **Desviación:** 19.5.1 (versión del plan) viene compilada con metadatos Kotlin 2.4 e INCOMPATIBLE con Kotlin 2.0.21 del proyecto (fallo de compilación verificado); se mantiene 19.3.0, la última compatible. |
| `lan_hub` (sala WiFi local) | `LanTransport`: TCP 48130 + broadcast UDP 48131, protocolo «VALORAVE2\|» idéntico | **Desviación vs plan:** el plan decía NsdManager, pero `lan_hub` real NO usa mDNS — es TCP+UDP broadcast puro; el port replica el protocolo exacto (puertos, prefijos, sonda WHO, salas privadas sin anuncio). 4 transportes: SERVIDOR (socket.io), WIFI (LAN), CERCA (Nearby) y QR. |
| `mobile_scanner` | **CameraX 1.3.4 + ZXing 3.5.3** (`MultiFormatReader` sobre frames YUV) | **Desviación:** sin ML Kit — la app es offline-first y anónima; ZXing no requiere Google Play Services en el dispositivo. |
| `qr_flutter` | ZXing (`core:3.5.3`) para generar QR | PNG y compartir vía `ui/share/`. |
| `syncfusion_flutter_charts` | **Canvas puro en Compose** (`ui/charts/Charts.kt`) | **Desviación:** sin Vico — el motor de gráficos es Canvas propio, paridad visual con syncfusion sin dependencia extra. |
| `home_widget` | `RemoteViews` clásico (`services/WidgetProvider.kt`) | Widget Dólar BCV 4×1. **Desviación:** sin Glance — RemoteViews es más ligero y el widget es estático (3 textos). |
| `workmanager` | `androidx.work:work-runtime-ktx:2.9.1` (`services/Work.kt`) | Refresco horario + respaldo semanal + recordatorio exacto (`AlarmManager`). |
| Notificaciones | 5 canales: `rate_alerts`, `price_targets`, `reminders`, `room_activity`, `default` | `services/Notifications.kt`. |
| `pdf` / `printing` | `android.graphics.pdf.PdfDocument` | Estado de cuenta en PDF nativo. |
| `file_picker` / `share_plus` | Activity Result API + FileProvider | Selección de respaldo y compartido. |
| `intl` | `java.text.NumberFormat(es_VE)` + `java.time` + desugaring | `core/Fmt.kt`. |
| `local_auth` | — | La app Flutter NO usa local_auth (verificado en `pubspec.yaml`); nada que portar. |
| Fuentes | `res/font/` (Inter, SpaceGrotesk, JetBrains Mono) | Descargadas y registradas igual que Flutter. |

## Endpoints (todos portados)

- `ve.dolarapi.com/v1/dolares`, `/v1/euros`, `/v1/historicos/{kind}` — `data/Board.kt`, `data/RateHistory.kt`
- `co.dolarapi.com/v1/trm`, `/v1/cotizaciones/usd|/eur` — `data/Board.kt`
- `mx.dolarapi.com/v1/cotizaciones/usd` — `data/Board.kt`
- `br.dolarapi.com/v1/cotacoes` — `data/Board.kt`
- `datos.gov.co/resource/32sa-8pi3.json` (TRM) — `data/Board.kt`
- `economia.awesomeapi.com.br/json/{daily,last}/...` — `data/Board.kt`
- `api.frankfurter.dev/v1/...` — `data/Board.kt`
- SSE `/api/rates/stream` (`:ping` 25 s, reconexión con backoff, polling de respaldo) — `state/AppState.kt` con `okhttp-sse`
- `pydolarve.org` — **caducado 07/2025** (NXDOMAIN); deshabilitado también en Flutter, no se porta.
- Socket.io: URL/token configurables en la Sala (`valorave.liveServerAddr`/`Token`, migrados a DataStore).

## Build

```bash
cd android-native
./gradlew :app:assembleDebug   # o :app:assembleRelease
```

Requiere JDK 17+ y SDK 34 (wrapper: Gradle 8.14). El firmado release usa `keystore/valorave-release.properties`
(**NO versionado**; si no existe, firma con el debug keystore automáticamente).
