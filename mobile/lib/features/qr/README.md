# Escáner QR (Sprint 3)

> **Estado (2026-12-08):** validado físicamente en Android (Huawei DUB-LX3,
> Android 8.1, API 27) en modo demostración. Incluye:
> - los 21 códigos leídos con la cámara;
> - permisos, linterna y cambio de cámara;
> - pausa y reanudación, tema oscuro y horizontal;
> - uso sin red externa (modelo ML Kit incluido).
>
> Además pasa una prueba automatizada en el dispositivo con fuente simulada.
> Pendiente: QR impresos en papel y pruebas conectadas con Supabase. Detalle en
> `docs/SPRINT_3_INTEGRACION.md`, sección 17.

Escáner de códigos QR de las instalaciones. Usa el catálogo compartido: el
mismo `PlacesController`, el modelo `Place` y la ficha `PlaceDetailPage` de
Sprint 2. No tiene datos propios ni consulta Supabase.

## Estructura

| Archivo | Responsabilidad |
|---|---|
| `../map/pages/qr_scanner_page.dart` | `QrScannerPage` (nombre, ruta y constructor `const` conservados). Pantalla, ciclo de vida de la cámara, bloqueo, entrada manual y apertura de la ficha |
| `data/qr_code_resolver.dart` | `validateQrContent` y `resolveQrContent`: única validación y resolución, compartida por la cámara y la entrada manual |
| `data/qr_scan_source.dart` | `QrScanSource` (`camera` / `manual`) y `QrPlaceIdentifiedCallback`, el punto de integración futura con visitas |
| `state/qr_scan_gate.dart` | `QrScanGate`: bloqueo de lecturas repetidas, independiente de mobile_scanner |
| `camera/qr_camera_backend.dart` | `QrCameraBackend`, la abstracción que permite simular la cámara en pruebas, y `MobileScannerCameraBackend`, la implementación real |
| `widgets/qr_scan_frame.dart` | Marco de encuadre |
| `widgets/qr_manual_entry_sheet.dart` | Hoja de entrada manual |

`AppShell` abre el escáner desde su botón QR con
`QrScannerPage(placesController: widget.placesController)`.

## Biblioteca

`mobile_scanner ^7.5.0` (resuelta: 7.5.0).

- **Android:** modelo ML Kit incluido en la app (`com.google.mlkit:barcode-scanning:17.3.0`, configuración por defecto del plugin), sin descargas en tiempo de ejecución.
  - No se define `dev.steenbakker.mobile_scanner.useUnbundled`.
  - El plugin declara `CAMERA` y `android.hardware.camera required=false` en su propio manifiesto, que se fusiona con el de la app. El `AndroidManifest.xml` de la app no cambia.
  - Requisitos del plugin: minSdk 23 y compileSdk 36; la app usa minSdk 24 y compileSdk 37.
- **Web:** usa `BarcodeDetector` si el navegador lo tiene; si no, ZXing (WASM), que se descarga del CDN jsDelivr en el primer uso.
- Solo se leen códigos QR (`formats: [BarcodeFormat.qrCode]`), con la cámara trasera.

## Validación

El contenido escaneado es un dato no confiable. Solo se acepta el `qr_code`
oficial: `^[a-z0-9-]{1,64}$`. Se recortan únicamente los espacios de los
extremos.

Se rechazan, con un mensaje en español:
- vacíos;
- enlaces o esquemas de cualquier tipo (`https:`, `intent:`, `tel:`, `javascript:`, `www.`…), que nunca se abren;
- textos de más de 64 caracteres;
- formato distinto (mayúsculas, espacios, acentos, `_`, `/`…);
- identificadores inexistentes;
- lugares inactivos.

Mientras el catálogo carga, o si falló sin datos, se avisa y se ofrece
Reintentar con el mismo controlador. Los enlaces de WebAR (`?qr=`) se
integrarán más adelante.

## Lecturas repetidas y ciclo de vida

`QrScanGate` procesa una sola lectura a la vez y no abre más de una ficha.
- Con una ficha abierta se ignoran todas las lecturas.
- Al volver, el último código se ignora mientras siga a la vista: cada lectura renueva la espera. Se acepta otra vez cuando lleva 3 s sin verse.
- La espera se cuenta desde que la cámara vuelve a funcionar (`restartCooldown`), no desde que se cerró la ficha: si la cámara tarda más de 3 s en reanudarse, el mismo QR no reabre la ficha. Mientras arranca no se procesan lecturas.
- Cualquier otro código se acepta de inmediato.
- La entrada manual no aplica esa espera ni olvida el código que ve la cámara.

La cámara solo está activa con el escáner visible:
- Se detiene al abrir la ficha y al pasar la app a `inactive`, `hidden` o `paused`.
- Se reanuda al volver, salvo que haya una ficha abierta.
- Se libera al salir.

Errores de cámara: permiso denegado, sin soporte, sin cámara, error de inicio y
tiempo límite (estos tres últimos con Reintentar). En todos los casos queda la
entrada manual.

Inicio de la cámara (`QrScannerPage.cameraStartTimeout`, 10 s por defecto):
- Un solo inicio a la vez; cada intento invalida a los anteriores y sus respuestas tardías se ignoran.
- El tiempo límite solo corre con la app en primer plano: el diálogo de permisos (la app pasa a `inactive`) no cuenta.
- Al vencer, se libera esa cámara (`dispose`; un `Future.timeout` no cancelaría la operación) y se prepara una nueva para Reintentar.
- Si termina de iniciar con la app en segundo plano o la ficha abierta, se detiene.
- Con un error (permiso denegado, sin soporte, sin cámara, error de inicio o tiempo límite), la cámara no se reinicia sola, ni al volver a primer plano ni al cerrar una ficha abierta por entrada manual. En Android, al cerrar el diálogo de permisos la app vuelve a primer plano, y pedirlo otra vez lo mostraría en bucle (defecto observado en el teléfono y corregido). Solo Reintentar vuelve a pedirlo.
- Una cámara cuyo inicio venció el tiempo límite y termina tarde no queda activa: se liberó con `dispose`, y mobile_scanner cede la sesión de la plataforma al terminar ese inicio. La respuesta de ese intento se ignora.

## Punto de integración con visitas

`QrScannerPage.onPlaceIdentified(place, source)` se invoca una vez por lugar
identificado, antes de abrir la ficha. `AppShell` pasa `qrVisitCallback` (Franco,
`features/visits/`), que registra en segundo plano y no retrasa la ficha:
- Solo `QrScanSource.camera` registra una visita con método `qr`; la entrada manual nunca.
- Identificar un lugar por QR no demuestra presencia física.
- La deduplicación de 30 s la hace el servidor, sin `user_id` enviado por el cliente.

## Códigos QR imprimibles para pruebas

```
node scripts/generar-qr-impresion.mjs                # ~/Downloads/qr_campus_upiit/
node scripts/generar-qr-impresion.mjs --comprobar    # solo verifica los 21
```

- **Datos:** el catálogo local de Sprint 2 (los mismos `qr_code` que `supabase/seed.sql`).
- **Codificador:** el mismo del panel administrativo, el paquete Dart `qr` 3.0.3 (dependencia de `qr_flutter`), en `scripts/qr/`. Usa la caché de pub, sin red. Nivel de corrección M y contenido igual al `qr_code`.
- **Verificación:** cada matriz se decodifica con `scripts/qr/decodificar-qr.mjs`, que es independiente del codificador y comprueba Reed-Solomon. El texto debe coincidir exactamente.
- **Salida (fuera de Git):** `index.html` imprimible (A4, 3 por fila, con nombre, `qr_code`, zona y planta), `svg/` y `manifiesto.json`.
- **Pruebas:** `node --test tests/qr/`.

## Pruebas

- `mobile/test/qr/`:
  - validación;
  - los 21 códigos;
  - rechazos;
  - bloqueo;
  - pantalla con cámara SIMULADA (`FakeCameraBackend`; sus lecturas no son físicas);
  - permisos;
  - ciclo de vida;
  - entrada manual;
  - ficha compartida, favoritos y "Ver en el mapa";
  - app completa y cierre de sesión;
  - inicio y ciclo de vida de la cámara (`qr_camera_lifecycle_test.dart`): tiempo límite, diálogo de permisos, intentos obsoletos, cierre durante el inicio y sin bucle de permisos.
- `mobile/integration_test/qr_escaner_dispositivo_test.dart`: app completa en un Android físico con fuente SIMULADA. Cubre escáner, visitas, deduplicación, entrada manual, historial, mapa y cierre de sesión. No es una lectura óptica.
- Las lecturas físicas con la cámara del teléfono se registran en `docs/SPRINT_3_INTEGRACION.md`, sección 17.
