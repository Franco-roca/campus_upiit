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
| Escáner QR | Implementado y **validado físicamente en Android** en modo demostración: los 21 códigos leídos con la cámara del teléfono desde una pantalla, más una prueba automatizada en el dispositivo con fuente simulada (sección 17). Pendiente: QR impresos en papel y pruebas conectadas |
| Códigos QR imprimibles | Generador reproducible con verificación de los 21 códigos |
| Registro de visitas, historial y estadísticas | **Implementados** (sección 13). Registro QR e historial en modo demostración y conectado; estadísticas administrativas en el panel web. Validados contra Supabase **local**. RPC `register_visit` (010) y `admin_visit_stats` (011) como migraciones **candidatas**: numeración pendiente con Sprint 1, no aplicadas en remoto |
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
| `mobile/lib/features/visits/` (modelos, repositorio, controlador) | Registro de visitas: conectado al escáner solo en modo demostración. Ver `mobile/lib/features/visits/README.md` | Sprint 3 (Franco) |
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
flutter test                                  # 201 pruebas (+8 que requieren Supabase local)
cd ../web
flutter analyze
flutter test                                  # 21 pruebas (+2 que requieren Supabase local); necesita web/.env (copia de .env.example)
cd ..
node --test tests/maps/ tests/qr/             # 42 pruebas sin dependencias
node scripts/generar-svg-flutter.mjs --comprobar
node scripts/sincronizar-mapa-flutter.mjs --comprobar
git diff --check
```

- Las pruebas del escáner usan una cámara simulada (`FakeCameraBackend`). Sus lecturas **no** son lecturas físicas de un QR.
- Pruebas en dispositivo Android (`mobile/integration_test/`): `mapa_dispositivo_test.dart` (mapa) y `qr_escaner_dispositivo_test.dart` (escáner, visitas e historial con fuente **simulada**; no es una lectura óptica). Se ejecutan con:
  `flutter drive --profile --no-dds --driver=test_driver/integration_test.dart --target=integration_test/<prueba>.dart -d <dispositivo>`.
  Al terminar, `flutter drive` desinstala la app (se borran sus datos y permisos): reinstala después el APK release.
- Visitas y estadísticas contra Supabase **local** (Docker): `bash tests/sql/supabase_local.sh start|test|api|flutter|renovacion` (SQL y concurrencia: 25; PostgREST: 18; Flutter real: 5 móvil + 2 web + 3 de renovación del token). Detalle en `mobile/lib/features/visits/README.md`.

---

## 12. Contratos existentes de Supabase

Referencias: `docs/integracion.md` §9, `docs/modelo-datos.md` y `supabase/migrations/`.

- **`public.places`:** catálogo con `qr_code` único, `zone`, `building`, `floor`, `map_x`/`map_y` en [0, 1] (origen arriba a la izquierda, respecto al viewBox completo de cada plano) y `active`. Leen los usuarios autenticados; escribe el rol administrativo.
- **`public.favorites`:** favoritos por usuario, ya usados por `PlacesController`.
- **`public.visits`:** `id`, `user_id`, `place_id`, `method` (`qr` | `map` | `ar`) y `visited_at`.
  - Los clientes **no** pueden insertar directamente (decisión del Sprint 1).
  - El historial se consulta con la política `visits_select`.
- **Realtime:** canal `campus-places-changes`, que se refresca al cambiar `places`.
- **Migraciones:** 001–006 (Sprint 1), 008–009 (Sprint 2). Las de visitas son **candidatas** en `supabase/candidates/`: `010_visit_registration.sql` y `011_admin_visit_stats.sql`. La numeración es una propuesta que Sprint 1 debe confirmar antes de moverlas a `supabase/migrations/`.
  - **Ninguna se ejecuta sin coordinarlo con Sprint 1.**
- **Coordenadas:** las locales son **solo para demostración**. El SQL `maps/exports/update_map_coordinates.sql` está listo para revisión, pero **no se ha ejecutado**. Hasta entonces, en modo conectado los lugares reales no tendrán marcador (se toleran sin coordenadas).
- **Riesgo:** el formulario del panel web reenvía `map_x`/`map_y` al editar un lugar y podría sobrescribir las coordenadas. Hay que acordar quién es dueño de esos campos.

---

## 13. Visitas, historial y estadísticas (Franco, implementado)

Documentación completa (arquitectura, contratos, errores, entorno local y pruebas): `mobile/lib/features/visits/README.md`.

**Funcionalidades**
- **Registro por QR** (`mobile/lib/features/visits/`): solo una lectura real de cámara registra una visita (método `qr`); la entrada manual no registra. Deduplicación de 30 s. Mensajes de registrada, duplicada o error.
- **Historial** (`visit_history_page.dart`): visitas propias, más recientes primero, agrupadas por día y paginadas de 50 en 50 con un cursor estable. Las instalaciones inactivas se conservan.
- **Estadísticas administrativas** (`web/lib/features/stats/`): periodos de 7, 30 y 90 días o personalizado. Muestra total, visitantes únicos, métodos, lugares, zonas, evolución diaria e instalaciones activas sin visitas.
- **Modos:** sin backend configurado, todo funciona en modo demostración (identificado y sin mezclar datos). Con backend, `SupabaseVisitRepository` y la RPC de estadísticas; un error nunca recurre a la demostración ni se muestra como cero.

**Arquitectura**
- `VisitRepository`, con dos implementaciones: `DemoVisitRepository` (memoria) y `SupabaseVisitRepository` (RPC y consulta de historial).
- `VisitsController` es único en la app y se crea en `main.dart` (`buildVisitsController`).
- `qr_visit_callback.dart` conecta el escáner existente sin modificarlo.
- Las sesiones se cierran con limpieza y se descartan las respuestas tardías.
- En el panel web: `StatsController`, `StatsPage` y el modelo `visit_stats.dart`. La fecha de hoy se obtiene en `America/Mexico_City` con `campus_clock.dart`.

**Contratos** (candidatos; detalle en el README del módulo)
- `register_visit(p_place_id uuid, p_method text) returns jsonb` → `{status: registered|duplicate, visit_id, visited_at}`. Características:
  - SECURITY DEFINER, `search_path` vacío, EXECUTE solo para `authenticated`.
  - Bloqueo transaccional por usuario, lugar y método; exige READ COMMITTED.
  - Valida perfil y lugar tras el bloqueo y deduplica 30 s con el reloj del servidor.
  - Errores: 28000, 42501, 22023, P0002 y 0A000.
- `admin_visit_stats(p_from date, p_to date) returns jsonb`. Características:
  - Solo administradores activos.
  - Periodo `[p_from, p_to)` en días de `America/Mexico_City`, máximo 366.
  - Agregados por método, zona, lugar y día (con los días en cero), más las instalaciones activas sin visitas; las visitas a lugares hoy inactivos cuentan en los totales.
  - Sin datos personales.
  - Errores: 28000, 42501, 22004, 22023 y 54000.

**Supabase local** (Docker, aislado; sin `link` ni `db push`; sin la migración 009)

```bash
bash tests/sql/supabase_local.sh start        # db, auth, rest, storage y kong en 127.0.0.1:55421-55422
bash tests/sql/supabase_local.sh test         # SQL y concurrencia (010 y 011)
bash tests/sql/supabase_local.sh api          # PostgREST con usuarios ficticios
bash tests/sql/supabase_local.sh flutter      # repositorio móvil y panel web reales
bash tests/sql/supabase_local.sh renovacion   # renovación real del token (jwt_expiry temporal de 40 s)
bash tests/sql/supabase_local.sh stop
```

**Para continuar**
- Registro desde el mapa (`map`): añadir una acción explícita en la ficha que llame a `VisitsController.register(placeId, VisitMethod.map)`. No hace falta tocar la RPC, que ya acepta `map`.
- WebAR (`ar`): registrar al iniciar AR, coordinado con Sprint 4, de la misma forma.
- Para usar la app contra Supabase local, sigue la sección «Modo conectado local» del README del módulo. Nunca versiones un `.env` con claves.

### Cambio de `EnvConfig` para Zahir (móvil y web)
`mobile/lib/core/config/env_config.dart` y `web/lib/core/config/env_config.dart` aceptaban solo `https://`. Ahora `isBackendConfigured` delega en `isUsableBackend(url, key)`, que sigue exigiendo `https://` para cualquier host y admite `http://` **solo** en `127.0.0.1`, `localhost` o `::1` (Supabase local de desarrollo). Los valores de plantilla siguen dando modo demostración y producción no cambia. Pruebas: `mobile/test/core/env_config_test.dart` y `web/test/env_config_test.dart`. Validación visual del panel web con Supabase local: `flutter build web --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_PUBLISHABLE_KEY=…`, sin escribir la clave en `web/.env`.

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

- **Validación física de QR en Android:** hecha en modo demostración (sección 17): los 21 códigos leídos con la cámara desde la pantalla de un portátil. **Pendiente:** la prueba con la hoja impresa en papel (distancia, ángulos y legibilidad).
- **APK ARM64 con escáner** (`--split-per-abi`): 27,002,267 bytes, +7,081,736 respecto al APK sin escáner, por el modelo ML Kit incluido. Sin `--split-per-abi` el APK incluye además las bibliotecas de ML Kit para x86_64 y armeabi-v7a (unos 36.6 MB).
- **Tiempo límite de inicialización de la cámara:** resuelto (10 s configurables, con Reintentar; ver `mobile/lib/features/qr/README.md`). Un inicio que se cuelga en el hardware real no se pudo provocar: solo se probó con la cámara simulada.
- **Uso sin Internet:**
  - En la web, mobile_scanner descarga ZXing de un CDN y Flutter descarga CanvasKit.
  - En Android se comprobó sin red externa: Wi‑Fi desactivado y datos móviles ya desactivados, sin red predeterminada (`Active default network: none`) y sin respuesta a `ping`; comprobado al empezar la prueba. La cámara inicia, se reconocen los QR, se abre la ficha, se registran visitas de demostración y funciona el historial. ML Kit usa el módulo local (`Selected local version of com.google.mlkit.dynamite.barcode`), sin descargas.
- **Migraciones candidatas 010 y 011:** Sprint 1 debe confirmar su numeración, moverlas a `supabase/migrations/` y aplicarlas en el proyecto remoto. Hasta entonces, el modo conectado real solo se ha probado contra Supabase local.
- **Validación física en Android del registro de visitas e historial:** hecha en modo demostración (aviso de visita, ficha inmediata, historial con fecha, hora y método QR, navegación a la ficha, deduplicación de 30 s, sin visitas por entrada manual ni por códigos inválidos, limpieza al cerrar sesión). La validación conectada en el teléfono sigue pendiente, junto con Franco: requiere una configuración segura (sin exponer los puertos de Supabase local a la red).
- **`tests/sql/datos_integracion.mjs` (rama `integracion-sprints-v1`):** `limpiar` borra todos los lugares sin visitas, no solo los datos de prueba. Coordinar una corrección antes de usarlo fuera de un entorno desechable.
- **Validación remota:** no se ha ejecutado nada contra Supabase remoto.
- **Selector de fechas del panel web en inglés:** el panel no incluye `flutter_localizations`, así que `showDateRangePicker` aparece en inglés. Las fechas del resto del panel sí están en español.
- **Conexión final con Supabase:** pendiente. Falta aplicar el SQL de coordenadas, probar con datos reales y coordinar la propiedad de `map_x`/`map_y`.
- **Integración WebAR:** pendiente (sección 14).

---

## 17. Validación del escáner en Android (2026-12-08)

Rama `sprint-3-validacion-qr` (desde `sprint-3-visitas`, `d05ea19`), Huawei DUB-LX3 con Android 8.1 (API 27), APK release ARM64 en **modo demostración**. No se usó Supabase (ni local ni remoto).

### Defectos corregidos (cinco)

| # | Defecto | Cómo se reprodujo | Corrección |
|---|---|---|---|
| 1 | Si la cámara nunca termina de iniciar, la pantalla se queda en "Iniciando cámara…" sin Reintentar | Prueba con cámara simulada | Tiempo límite de 10 s (configurable), error recuperable y Reintentar con una cámara nueva |
| 2 | Si la cámara termina de iniciar con la app en segundo plano, queda activa | Prueba con cámara simulada | Al terminar de iniciar en esas condiciones se detiene |
| 3 | Si la cámara tarda más de 3 s en reanudarse, el mismo QR, sin retirarlo, reabre la ficha | Prueba con cámara simulada | La espera de 3 s cuenta desde que la cámara vuelve a funcionar |
| 4 | Tras denegar el permiso, el diálogo del sistema reaparece en bucle | **Físicamente en el teléfono**, después en prueba | Volver a primer plano con un error no reintenta; solo Reintentar |
| 5 | Con el permiso denegado o un error de cámara, cerrar una ficha abierta por entrada manual vuelve a iniciar la cámara (en Android pediría otra vez el permiso) | Prueba con cámara simulada (revisión final) | Misma regla que el punto 4 al cerrar la ficha |

Una cámara anterior que termina de iniciar tarde no interfiere con la nueva: tras el tiempo límite se libera (`dispose`), y mobile_scanner 7.5.0 cede la sesión de la plataforma al terminar ese inicio pendiente. Los inicios de distintos controladores se serializan, y la respuesta del intento anterior se ignora.

### Tipos de prueba

- **Pruebas con cámara simulada** (`flutter test`, `FakeCameraBackend`): reproducen los defectos 1, 2, 3 y 5 y comprueban sus correcciones (`mobile/test/qr/qr_camera_lifecycle_test.dart`). No son lecturas físicas.
- **Prueba automatizada ejecutada en Android** (`mobile/integration_test/qr_escaner_dispositivo_test.dart`, aprobada en el Huawei). Usa una fuente **simulada**, no lectura óptica. Recorre:
  - inicio de sesión de demostración y botón del escáner en `AppShell`;
  - QR válido → ficha → visita con el `qrVisitCallback` real;
  - mismo QR dentro de 30 s sin otra visita;
  - código desconocido rechazado;
  - segunda visita;
  - entrada manual sin registro;
  - historial → ficha → "Ver en el mapa";
  - cierre de sesión con limpieza de las visitas.
- **Lecturas físicas con la cámara del teléfono:** los 21 códigos desde la pantalla de un portátil (`visor_pruebas.html`, generado por `scripts/generar-qr-impresion.mjs`, fuera de Git), más:
  - rechazo físico de un código inexistente y de una URL externa;
  - permisos (denegar sin bucle, Reintentar, conceder; 15 s en el diálogo no cuentan para el tiempo límite);
  - linterna y cambio de cámara;
  - pausa y reanudación (la cámara se libera en segundo plano);
  - tema oscuro, horizontal y uso sin red externa.
- **Pruebas de demostración en el teléfono:**
  - visitas e historial; secuencia de deduplicación con 3 visitas esperadas y 3 observadas;
  - 22 visitas en la pasada de los 21 códigos: `lab-fisica` se leyó dos veces con 46 s de diferencia, más que la ventana de 30 s;
  - entrada manual sin visita;
  - favoritos, "Ver en el mapa" y limpieza al cerrar sesión.
- **Pruebas conectadas pendientes** (con Franco y su infraestructura):
  - `register_visit` y `admin_visit_stats`;
  - historial persistente y aislamiento entre usuarios;
  - estadísticas del panel.

### Los 21 códigos QR (lectura física con la cámara)

Leídos desde la pantalla de un portátil, con la ficha abierta y la visita registrada con método "Código QR". La instalación reconocida sale del historial de visitas y del texto de la ficha abierta.

| qr_code | Instalación esperada | Instalación reconocida | Ficha abierta | Resultado |
|---|---|---|---|---|
| **Exterior** | | | | |
| `estacionamiento` | Estacionamiento | Estacionamiento | Sí | Correcto |
| `entrada-principal` | Entrada principal | Entrada principal | Sí | Correcto |
| `patio-principal` | Patio principal | Patio principal | Sí | Correcto |
| **Edificio principal, planta baja** | | | | |
| `entrada-edificio` | Entrada del edificio | Entrada del edificio | Sí | Correcto |
| `lobby` | Lobby | Lobby | Sí | Correcto |
| `lab-electronica` | Laboratorio de electrónica | Laboratorio de electrónica | Sí | Correcto |
| `lab-fisica` | Laboratorio de física | Laboratorio de física | Sí | Correcto |
| `lab-quimica` | Laboratorio de química | Laboratorio de química | Sí | Correcto |
| `lab-biologia` | Laboratorio de biología | Laboratorio de biología | Sí | Correcto |
| `banos-pb` | Baños de planta baja | Baños de planta baja | Sí | Correcto |
| **Edificio principal, planta alta** | | | | |
| `ventanillas` | Ventanillas | Ventanillas | Sí | Correcto |
| `lab-computo-1` | Laboratorio de cómputo 1 | Laboratorio de cómputo 1 | Sí | Correcto |
| `lab-computo-2` | Laboratorio de cómputo 2 | Laboratorio de cómputo 2 | Sí | Correcto |
| `lab-computo-3` | Laboratorio de cómputo 3 | Laboratorio de cómputo 3 | Sí | Correcto |
| `sala-maestros` | Sala de maestros | Sala de maestros | Sí | Correcto |
| `banos-pa` | Baños de planta alta | Baños de planta alta | Sí | Correcto |
| **Patio de maniobras** | | | | |
| `banos-patio-maniobras` | Baños del patio de maniobras | Baños del patio de maniobras | Sí | Correcto |
| `patio-maniobras` | Patio de maniobras | Patio de maniobras | Sí | Correcto |
| `pasillo` | Pasillo | Pasillo | Sí | Correcto |
| `salones` | Salones | Salones | Sí | Correcto |
| `salones-fondo` | Salones de fondo | Salones de fondo | Sí | Correcto |

`lab-fisica`, `lab-quimica`, `lab-computo-2`, `patio-principal` y `banos-patio-maniobras` también se habían leído físicamente en una sesión anterior del mismo día.

### Limitaciones conocidas

- **Hoja impresa en papel:** sin probar (no había impresión). Faltan la distancia, los ángulos y la legibilidad.
- **Inicio de cámara colgado en el hardware real:** no se pudo provocar; solo se probó con la cámara simulada. Tras un tiempo límite, el nuevo inicio espera a que la plataforma termine el anterior: si la plataforma sigue colgada, vuelve a vencer el tiempo límite (error recuperable).
- **Un solo dispositivo:** Android 8.1. Sin pruebas en otras versiones ni en iOS.
- **Modo conectado:** sin probar en el teléfono.
