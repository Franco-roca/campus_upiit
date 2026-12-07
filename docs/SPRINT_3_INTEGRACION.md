# Sprint 3: estado de integración (mapa, catálogo compartido y escáner QR)

Rama de desarrollo: `sprint-3-integracion-flutter`. Responsables: Soriano y Franco.

Este documento resume lo que ya está hecho en la rama, cómo ejecutarlo y
probarlo, y qué falta. Su objetivo es que el trabajo siguiente (visitas,
historial, estadísticas, WebAR y conexión con Supabase) se apoye en la
infraestructura existente sin duplicarla.

> Es una versión de **desarrollo**. No se ha integrado en `main` ni en las
> ramas de otros sprints, y la conexión real con Supabase está pendiente.

---

## 1. Estado actual

| Área | Estado |
|---|---|
| Planos SVG (planta baja, planta alta, zona exterior, patio de maniobras y mapa general de navegación) | Terminados y congelados (`maps/`) |
| Coordenadas `map_x`/`map_y` de los 21 lugares (v1) | Definitivas en `maps/data/map_coordinates.json`. El SQL `maps/exports/update_map_coordinates.sql` **no se ha ejecutado** en Supabase |
| Mapa móvil (Flutter) | Implementado: cinco vistas, marcadores, zoom y desplazamiento, enfoque "Ver en el mapa". Probado en Chrome y en un Android físico (API 27) |
| Integración con el catálogo de Sprint 2 | Implementada: un solo `Place`, un solo `PlacesController`, una sola ficha (`PlaceDetailPage`) y favoritos compartidos |
| Escáner QR | Implementado y probado con pruebas automatizadas y en Chrome con **cámara simulada**. **Pendiente de validación física en Android** |
| Códigos QR imprimibles | Generador reproducible con verificación de los 21 códigos |
| Registro de visitas (`register_visit`), historial y estadísticas | **Pendientes** (punto de integración preparado) |
| WebAR (Sprint 4) | Pendiente de integrar mediante enlace `?qr=<qr_code>` |

---

## 2. Arquitectura general

```
                    ┌──────────────────────────── AppShell ─────────────────────────────┐
                    │  Explorar (catálogo)     Mapa (CampusMapSlot)     Tú (Perfil)     │
                    │          │                       │                    │           │
                    │          └──────────── PlacesController ──────────────┘           │
                    │                   (UNA instancia, creada en main.dart)            │
                    │                                 │                                 │
                    │  Botón QR ──► QrScannerPage ────┤ findByQrCode                    │
                    │                                 ▼                                 │
                    │                       PlaceDetailPage (ficha única)               │
                    │                 favoritos · "Ver en el mapa" → CampusMapFocusPage │
                    └───────────────────────────────────────────────────────────────────┘
                                 │ modo conectado                   │ modo demostración
                          Supabase (public.places)         catálogo local de Sprint 2
                                                           + coordenadas del mapa
```

**Principios:**
- Una sola fuente de lugares: el `PlacesController` de Sprint 2.
- Ni el mapa ni el escáner consultan Supabase por su cuenta.
- Una sola ficha de lugar (`PlaceDetailPage`) y un solo modelo (`Place`).
- `maps/` (SVG, visor web y editor de coordenadas) es la fuente de la geometría y las coordenadas. Los recursos de Flutter se generan a partir de ahí, no a mano.

---

## 3. Ejecutar la aplicación en modo demostración

Requisitos:
- Flutter 3.47.x estable, con Dart 3.13.x.
- Node.js con módulos estándar, para scripts y pruebas.
- Chrome, para la versión web.

No hace falta configurar Supabase.

```bash
git fetch origin
git switch -c sprint-3-integracion-flutter --track origin/sprint-3-integracion-flutter
cd mobile
cp .env.example .env          # con los valores de plantilla la app usa el modo demostración
flutter pub get               # respeta pubspec.lock; no ejecutar pub upgrade
flutter run -d chrome         # o: flutter run --release -d web-server --web-port 8085
```

- **Cuenta de demostración:** la que define Sprint 2 en `mobile/README.md` (también se puede registrar una nueva).
- **Modo demostración:** se activa mientras `.env` conserve los valores de plantilla. Los lugares salen del catálogo local de Sprint 2, con las coordenadas del mapa añadidas.
- **Modo conectado:** con las claves públicas reales en `.env` (nunca `service_role`), se usan solo los datos de Supabase.
- **Si el modo debug falla en Chrome:** puede ocurrir con varios navegadores abiertos. Usa el modo `--release` con `web-server`.
- **Archivos generados en `mobile/linux/flutter/`:** `flutter pub get` puede reescribir tres de ellos solo con cambios de fin de línea. Restáuralos con `git checkout -- mobile/linux/flutter/`.

---

## 4. Dependencias y versiones

| Paquete | Versión | Uso |
|---|---|---|
| `flutter_svg` | ^2.5.1 | Planos SVG del mapa |
| `mobile_scanner` | ^7.5.0 (lock 7.5.0) | Escáner QR |
| `integration_test`, `flutter_driver` | SDK | Pruebas en dispositivo físico (dev) |

El resto de dependencias son las de Sprint 2: `supabase_flutter`, `flutter_dotenv`, `shared_preferences`, etc.

Herramienta de QR imprimibles: paquete Dart `qr` 3.0.3, el mismo que usa el panel mediante `qr_flutter`. Vive en `scripts/qr/`, aislada de la app.

---

## 5. Configuración Android

| Valor | Configuración |
|---|---|
| Android Gradle Plugin | 9.1.1 |
| `compileSdk` | 37 |
| `minSdk` | 24 (sin cambios de Sprint 2) |
| `targetSdk` | 36 (sin cambios de Sprint 2) |

- **Permiso de cámara:** `mobile_scanner` declara `CAMERA` y `android.hardware.camera` (`required=false`) en su propio manifiesto, que Gradle fusiona con el de la app. El `AndroidManifest.xml` de la app **no se modificó**.
- **Modelo de reconocimiento:** ML Kit va **incluido** en la app (configuración por defecto, sin `dev.steenbakker.mobile_scanner.useUnbundled`), así que no se descargan modelos en tiempo de ejecución. El plugin estima un aumento de 3 a 10 MB en el APK; falta medirlo.
- **Prueba en dispositivo:** `flutter drive --profile --no-dds --driver=test_driver/integration_test.dart --target=integration_test/mapa_dispositivo_test.dart -d <id-del-dispositivo>`. Al terminar desinstala la app.
- La versión con escáner **todavía no se ha compilado para Android**.

---

## 6. Ubicación de los módulos

| Ruta | Contenido | Dueño |
|---|---|---|
| `mobile/lib/features/catalog/` | `Place`, `PlacesController`, `PlaceDetailPage`, catálogo, favoritos, datos locales | Sprint 2 (cambios mínimos acordados) |
| `mobile/lib/features/map/` | Mapa: `data/`, `state/`, `widgets/`, `pages/campus_map_slot.dart`, `pages/campus_map_focus_page.dart` | Sprint 3 |
| `mobile/lib/features/map/pages/qr_scanner_page.dart` | `QrScannerPage` (nombre y ruta conservados) | Sprint 3 |
| `mobile/lib/features/qr/` | Validación, bloqueo, cámara, entrada manual, punto de visitas. Ver `mobile/lib/features/qr/README.md` | Sprint 3 |
| `mobile/lib/features/visits/pages/visit_history_page.dart` | Historial (provisional) | Sprint 3 (Franco) |
| `web/lib/features/stats/` | `StatsPage`, `StatsController` | Sprint 2 / Sprint 3 |
| `maps/` | SVG, visor web, editor, coordenadas, exportaciones | Sprint 3 |
| `scripts/` | Generadores (SVG para Flutter, sincronización, QR imprimibles) | Sprint 3 |
| `mobile/test/map/`, `mobile/test/qr/`, `tests/maps/`, `tests/qr/` | Pruebas | Sprint 3 |

---

## 7. Catálogo compartido

### `Place`
Es el modelo de Sprint 2 (`catalog/models/place.dart`) y refleja `public.places`.
- Campos: `id`, `name`, `description`, `category`, `qrCode`, `active`, `zone`, `building`, `floor`, `mapX`, `mapY`, `imageUrl`, `modelUrl`, etc.
- El mapa solo añade una extensión (`map/data/place_map_extension.dart`): `hasValidMapPosition`, `mapView`, `canShowOnMap` y `placesForView`.
- **No crees otro modelo de lugar.**

### `PlacesController`
Hay **una instancia**, creada en `main.dart` y compartida por Explorar, Mapa, Perfil, la ficha y el escáner.
- Carga el catálogo y los favoritos, y escucha Realtime (`campus-places-changes`).
- Al cerrar sesión limpia el estado (`stopAndClear`). Una respuesta tardía de una sesión anterior no restaura datos.
- Si falla una actualización, también silenciosa, conserva la última lista real y expone `errorMessage`. El mapa avisa entonces de que los datos podrían estar desactualizados.
- En modo demostración usa `localSeed: buildDemoPlacesWithMapCoordinates`, que añade las coordenadas definitivas por `qr_code` sin cambiar los ids `local-place-NN`.
- **En modo conectado nunca usa datos locales.**
- **No crees otro controlador ni otra lista de lugares.** Pásale a tu pantalla el `widget.placesController` de `AppShell`.

### `PlaceDetailPage`
Es la ficha única: información, favoritos y, si procede, "Ver en el mapa". Se abre con:

```dart
PlaceDetailPage.open(context, controller: placesController, place: place);
```

- "Ver en el mapa" se conecta mediante enganches estáticos que se registran en `main.dart` (`PlaceDetailPage.mapLauncher` y `PlaceDetailPage.canShowOnMap`).
- Solo aparece si el lugar está activo, tiene coordenadas válidas y pertenece a uno de los cuatro planos.
- Desde el propio mapa se abre con `showMapAction: false` para evitar ciclos.

---

## 8. Mapa

- `CampusMapSlot` (pestaña Mapa) tiene cinco vistas:
  - el mapa general, que es la vista inicial y solo sirve para navegar con zonas táctiles;
  - planta baja, planta alta, zona exterior y patio de maniobras.
- Usa `InteractiveViewer` y marcadores anclados por la punta, de tamaño constante, que se pueden mostrar u ocultar.
- `CampusMapController` guarda solo el estado visual (vista, selección, marcadores, enfoque). Los datos vienen del `PlacesController`.
- `CampusMapFocusPage` ("Ver en el mapa") abre el plano del lugar, lo selecciona y aplica un zoom inicial de 2.5×, manteniendo el marcador visible.
- **Recursos generados:** `mobile/assets/maps/` y `mobile/lib/features/map/data/campus_map_views.dart` se generan con `node scripts/generar-svg-flutter.mjs` y `node scripts/sincronizar-mapa-flutter.mjs`. **No los edites a mano.** Para comprobarlos, usa la opción `--comprobar` de ambos scripts.
- Los planos y las coordenadas están congelados. Cualquier cambio requiere acuerdo y actualizar `tests/maps/integridad-svg.mjs`.

---

## 9. Escáner QR

`QrScannerPage` se abre desde el botón QR de `AppShell`:

```dart
QrScannerPage(placesController: widget.placesController)
```

- **Cámara:** `mobile_scanner`, cámara trasera, solo QR. Tiene marco de encuadre, linterna y cambio de cámara (si el dispositivo los admite), y estados de carga y error con reintento.
- **Entrada manual:** sirve como alternativa sin cámara, sin permiso, con un QR dañado o en navegador. Se presenta como entrada manual, nunca como lectura de cámara.
- **Validación única:** `resolveQrContent(raw, placesController)` en `qr/data/qr_code_resolver.dart`.
  - Acepta solo `^[a-z0-9-]{1,64}$` y busca con `findByQrCode`.
  - Rechaza contenido vacío, enlaces o esquemas (nunca los abre), textos largos, formato inválido, identificadores inexistentes y lugares inactivos.
  - Si el catálogo está cargando o falló sin datos, lo indica y permite reintentar.
- **Ciclo de vida:** la cámara solo está activa con el escáner visible. Se detiene con la ficha abierta y en segundo plano, y se libera al salir.
- **Pruebas sin cámara:** la cámara está abstraída en `qr/camera/qr_camera_backend.dart` (`QrCameraBackend`), y las pruebas usan una cámara simulada.

### `QrScanGate`
Es el bloqueo de lecturas repetidas, independiente de mobile_scanner:
- Procesa una lectura a la vez y abre una sola ficha.
- Con una ficha abierta ignora toda lectura.
- Al volver ignora el último código mientras siga a la vista; se acepta otra vez cuando lleva 3 s sin verse.
- Cualquier otro código se acepta de inmediato.
- La entrada manual (`tryAcquireManual`) no aplica esa espera ni olvida el código que ve la cámara.

### `QrScanSource` y `onPlaceIdentified`
`QrScanSource.camera` indica una lectura real de la cámara; `QrScanSource.manual`, un identificador escrito a mano.

`QrScannerPage.onPlaceIdentified(place, source)` es el **punto de integración con visitas**:
- Se invoca una vez por lugar identificado, justo antes de abrir la ficha.
- Si falla, no impide ver la ficha.
- Hoy no tiene implementación: no se registran ni se simulan visitas.

---

## 10. Los 21 códigos QR oficiales

Cada QR contiene únicamente el `qr_code` del lugar, igual que el panel administrativo y §9.7 de `docs/integracion.md`:

| qr_code | Lugar | Zona | Planta |
|---|---|---|---|
| `estacionamiento` | Estacionamiento | Zona exterior | — |
| `entrada-principal` | Entrada principal | Zona exterior | — |
| `patio-principal` | Patio principal | Zona exterior | — |
| `entrada-edificio` | Entrada del edificio | Edificio principal | Planta baja |
| `lobby` | Lobby | Edificio principal | Planta baja |
| `lab-electronica` | Laboratorio de electrónica | Edificio principal | Planta baja |
| `lab-fisica` | Laboratorio de física | Edificio principal | Planta baja |
| `lab-quimica` | Laboratorio de química | Edificio principal | Planta baja |
| `lab-biologia` | Laboratorio de biología | Edificio principal | Planta baja |
| `banos-pb` | Baños de planta baja | Edificio principal | Planta baja |
| `ventanillas` | Ventanillas | Edificio principal | Planta alta |
| `lab-computo-1` | Laboratorio de cómputo 1 | Edificio principal | Planta alta |
| `lab-computo-2` | Laboratorio de cómputo 2 | Edificio principal | Planta alta |
| `lab-computo-3` | Laboratorio de cómputo 3 | Edificio principal | Planta alta |
| `sala-maestros` | Sala de maestros | Edificio principal | Planta alta |
| `banos-pa` | Baños de planta alta | Edificio principal | Planta alta |
| `banos-patio-maniobras` | Baños del patio de maniobras | Patio de maniobras | — |
| `patio-maniobras` | Patio de maniobras | Patio de maniobras | — |
| `pasillo` | Pasillo | Patio de maniobras | — |
| `salones` | Salones | Patio de maniobras | — |
| `salones-fondo` | Salones de fondo | Patio de maniobras | — |

La fuente es el catálogo local de Sprint 2 (`catalog/data/local_seed_places.dart`), con los mismos `qr_code` que `supabase/seed.sql`. No inventes identificadores nuevos.

### Generar los QR imprimibles

```bash
node scripts/generar-qr-impresion.mjs                 # salida por defecto: ~/Downloads/qr_campus_upiit/
node scripts/generar-qr-impresion.mjs <carpeta>       # carpeta FUERA del repositorio
node scripts/generar-qr-impresion.mjs --comprobar     # solo verifica los 21
```

- Requiere el SDK de Dart que trae Flutter y la caché de pub (si falta, `dart pub get` dentro de `scripts/qr/`).
- Genera `index.html` (A4, listo para imprimir al 100 %), `svg/` y `manifiesto.json`.
- Cada código se decodifica con un decodificador independiente (`scripts/qr/decodificar-qr.mjs`) y debe dar exactamente su `qr_code`.
- Los archivos de impresión **no se versionan**.
- El generador administrativo del panel (`PlaceDetailDialog` con `qr_flutter`) sigue siendo el oficial. **No crees otro generador administrativo.**

---

## 11. Pruebas

```bash
cd mobile
flutter analyze
flutter test                                  # 104 pruebas (mapa, integración con catálogo, escáner)
cd ..
node --test tests/maps/ tests/qr/             # 42 pruebas sin dependencias
node scripts/generar-svg-flutter.mjs --comprobar
node scripts/sincronizar-mapa-flutter.mjs --comprobar
git diff --check
```

- Las pruebas del escáner usan una cámara simulada (`FakeCameraBackend`). Sus lecturas **no** son lecturas físicas de un QR.
- La prueba en dispositivo Android (`mobile/integration_test/`) cubre el mapa. La del escáner está pendiente.

---

## 12. Contratos existentes de Supabase

Referencias: `docs/integracion.md` §9, `docs/modelo-datos.md` y `supabase/migrations/`.

- **`public.places`:** catálogo con `qr_code` único, `zone`, `building`, `floor`, `map_x`/`map_y` en [0, 1] (origen arriba a la izquierda, respecto al viewBox completo de cada plano) y `active`. Leen los usuarios autenticados; escribe el rol administrativo.
- **`public.favorites`:** favoritos por usuario, ya usados por `PlacesController`.
- **`public.visits`:** `id`, `user_id`, `place_id`, `method` (`qr` | `map` | `ar`) y `visited_at`.
  - Los clientes **no** pueden insertar directamente (decisión del Sprint 1).
  - El historial se consulta con la política `visits_select`.
- **Realtime:** canal `campus-places-changes`, que se refresca al cambiar `places`.
- **Migraciones:** 001–006 (Sprint 1), 008–009 (Sprint 2). La **007** queda reservada para `007_visit_registration.sql` y la **010** para estadísticas.
  - **Ninguna se ejecuta sin coordinarlo con Sprint 1.**
- **Coordenadas:** las locales son **solo para demostración**. El SQL `maps/exports/update_map_coordinates.sql` está listo para revisión, pero **no se ha ejecutado**. Hasta entonces, en modo conectado los lugares reales no tendrán marcador (se toleran sin coordenadas).
- **Riesgo:** el formulario del panel web reenvía `map_x`/`map_y` al editar un lugar y podría sobrescribir las coordenadas. Hay que acordar quién es dueño de esos campos.

---

## 13. Propuesta: visitas, historial y estadísticas (Franco)

### `register_visit` (migración propuesta 007)
RPC segura, según §9.9 de `docs/integracion.md`:

```sql
-- Propuesta, NO ejecutada: revisar con Sprint 1.
-- register_visit(p_place_id uuid, p_method text) returns jsonb
-- 1) auth.uid() obligatorio (nunca un user_id enviado por el cliente)
-- 2) perfil activo; 3) lugar existente y activo; 4) método en ('qr','map','ar')
-- 5) bloqueo transaccional por (usuario, lugar, método) y deduplicación de 30 s
-- 6) visited_at = now() del servidor; devolver {registrada, duplicada, visit_id}
```

Integración en la app, sin tocar el escáner:

```dart
QrScannerPage(
  placesController: widget.placesController,
  onPlaceIdentified: (place, source) async {
    if (source != QrScanSource.camera) return;   // la entrada manual NO registra visitas
    await visitsService.register(place.id, method: 'qr');   // servicio nuevo de Franco
  },
)
```

- **Método `qr`:** solo lecturas reales de cámara.
- **Método `map`:** una acción explícita en la ficha abierta desde el mapa.
- **Método `ar`:** el inicio efectivo de AR, coordinado con Sprint 4.
- Identificar un lugar por QR **no demuestra presencia física**: el registro es informativo.
- Usa `SupabaseInitializer.client` y nunca claves privadas.

### Historial
Completar `visits/pages/visit_history_page.dart`, la pantalla existente, con la consulta de §9.10.
- Tolerar lugares inactivos sin borrar el registro.
- Reutilizar `context.palette`.

### Estadísticas (migración propuesta 010)
- Crear una RPC administrativa (`admin_visit_stats`) que compruebe el rol.
- Mostrarla en `web/lib/features/stats/` (`StatsController` y `StatsPage`). **No crees otro panel.**
- Un respaldo calculado en el cliente solo se admite si la interfaz avisa de que los resultados son limitados.

---

## 14. Integración futura con WebAR (Sprint 4)

- WebAR en producción: `https://campus-upiit-ar.vercel.app/?qr=<qr_code>` (ver `ar/README.md` en `origin/sprint-4-ar`).
- **Abrir AR desde la app:** se abre el enlace con el `qr_code` del lugar; no se duplica el visor 3D.
- **Escanear enlaces de WebAR:** aún no se aceptan; el escáner los rechaza como enlace externo. Para aceptarlos, extiende `validateQrContent` con una regla estricta: esquema `https`, host exacto `campus-upiit-ar.vercel.app` y un único parámetro `qr` que cumpla `^[a-z0-9-]{1,64}$`. Después hay que resolver ese `qr_code` con el mismo catálogo.
- **Tokens y sesión:** no pasar tokens ni contraseñas por URL. Por ahora WebAR tiene su propio inicio de sesión.

---

## 15. Cómo continuar sin duplicar

1. Parte de esta rama y crea la tuya (por ejemplo, `sprint-3-visitas`).
2. Reutiliza `PlacesController` (la instancia de `AppShell`), `Place`, `PlaceDetailPage`, `QrScannerPage` y `resolveQrContent`.
3. Registra las visitas mediante `onPlaceIdentified`, sin modificar el flujo del escáner.
4. Usa `SupabaseInitializer.client`, `EnvConfig` y `context.palette`, y no crees clientes ni colores nuevos.
5. No edites a mano los recursos generados del mapa ni cambies planos o coordenadas sin acuerdo.
6. Integra con `merge`, nunca con `rebase` de commits ya publicados, y no hagas `push --force`.
7. No ejecutes SQL ni migraciones sin coordinarlo con Sprint 1.

---

## 16. Pendientes y limitaciones conocidas

- **Validación física de QR en Android:** la lectura real con la cámara del teléfono y la hoja impresa están pendientes. En Chrome se probó con una cámara simulada (video falso), que no equivale a una lectura física.
- **Compilación Android de la versión con escáner:** pendiente, junto con la medición del aumento del APK y una prueba de integración del escáner en el dispositivo.
- **Tiempo límite de inicialización de la cámara:** si la cámara nunca termina de iniciar, la pantalla se queda en "Iniciando cámara…". Falta añadir un tiempo límite con reintento.
- **Uso sin Internet:**
  - En la web, mobile_scanner descarga ZXing de un CDN y Flutter descarga CanvasKit.
  - En Android el modelo va incluido, pero la app no se ha probado sin conexión.
- **Registro de visitas, historial y estadísticas:** pendientes (sección 13).
- **Conexión final con Supabase:** pendiente. Falta aplicar el SQL de coordenadas, probar con datos reales y coordinar la propiedad de `map_x`/`map_y`.
- **Integración WebAR:** pendiente (sección 14).
