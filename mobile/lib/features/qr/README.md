# Escáner QR (Sprint 3)

> **Estado (2026-12-07):** implementado y probado con pruebas automatizadas y
> en Chrome con cámara simulada (video falso de Chrome). **Pendiente de
> validación física en Android** (lectura real con la cámara del teléfono).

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
- Cualquier otro código se acepta de inmediato.
- La entrada manual no aplica esa espera ni olvida el código que ve la cámara.

La cámara solo está activa con el escáner visible:
- Se detiene al abrir la ficha y al pasar la app a `inactive`, `hidden` o `paused`.
- Se reanuda al volver, salvo que haya una ficha abierta.
- Se libera al salir.

Errores de cámara: permiso denegado, sin soporte, sin cámara y error de inicio
(este con Reintentar). En todos los casos queda la entrada manual.

## Punto de integración con visitas (pendiente)

`QrScannerPage.onPlaceIdentified(place, source)` se invoca una vez por lugar
identificado, antes de abrir la ficha. Hoy nadie lo usa: no se registran ni se
simulan visitas. Cuando exista la RPC `register_visit` (Franco, Sprint 1):
- Solo `QrScanSource.camera` registrará una visita con método `qr`; la entrada manual nunca.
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
  - app completa y cierre de sesión.
- La lectura física con la cámara del teléfono queda para la etapa de validación en Android.
