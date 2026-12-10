# Módulo de visitas (Sprint 3)

Registro e historial de visitas (`public.visits`). Incluye modelo, contrato,
fuente de demostración, repositorio Supabase, controlador, el registro desde el
escáner y el historial (`pages/visit_history_page.dart`), en modo demostración y
en modo conectado (validado contra Supabase **local**; la migración sigue siendo candidata).

## Arquitectura

| Archivo | Papel |
|---|---|
| `models/visit.dart` | `VisitMethod` (`qr` / `map` / `ar`) y `Visit` (fila de `visits` + `Place?` unido) |
| `models/visit_registration.dart` | `VisitRegistration` sellado: `VisitRegistered`, `VisitDuplicate`, `VisitRegistrationFailed(VisitFailure)` |
| `data/visit_repository.dart` | Contrato `VisitRepository` y `VisitHistoryResult` |
| `data/demo_visit_repository.dart` | `DemoVisitRepository`: memoria, sin red |
| `data/supabase_visit_repository.dart` | `SupabaseVisitRepository`: RPC `register_visit` y `public.visits` bajo RLS |
| `services/visits_controller.dart` | `VisitsController` (`ChangeNotifier`) |
| `pages/visit_history_page.dart` | Historial (`Tú → Historial de visitas`) sobre la instancia compartida |
| `services/qr_visit_callback.dart` | `qrVisitCallback`: `onPlaceIdentified` del escáner que registra y avisa |

`VisitsController → VisitRepository ← DemoVisitRepository | SupabaseVisitRepository`.
El controlador no conoce la implementación; el catálogo se reutiliza
(`Place`, `PlacesController.findById`), no se duplica.

## Modelos

- `Visit.visitedAt` siempre en UTC (`timestamptz`); `visitedAtLocal` para mostrar.
- `Visit.place == null` o inactivo → `placeName` = **«Instalación no disponible»**; la visita se conserva.
- `Visit.isDemo` marca los registros de demostración (ids `demo-visit-NNNNNN`, nunca UUID reales).
- `Visit.fromMap` acepta la fila de §9.10 de `docs/integracion.md` y lanza `FormatException` si falta `id`, lugar o fecha, o si el método no es válido. No hay `toMap`: el cliente nunca inserta en `visits`.
- Solo `VisitRegistered` significa «registro creado». Un error nunca se representa como visita.

## Contrato del repositorio

```dart
Future<VisitRegistration> registerVisit({required String placeId, required VisitMethod method});
Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after});
Future<void> clearLocalData();
```

- **Ningún método recibe `userId`**: la identidad sale de la sesión (demo: `currentUserId`; Supabase: `auth.uid()`).
- `registerVisit` no lanza por fallos esperados; devuelve `VisitRegistrationFailed`.
- `fetchHistory` lanza `VisitFailure`. Paginación por cursor (`after` = última visita recibida), orden `visitedAt desc, id desc`: insertar visitas nuevas no repite ni salta filas.
- `clearLocalData` borra solo datos del dispositivo; la implementación Supabase no borra nada del servidor.

## Deduplicación

Ventana de **30 s por usuario + lugar + método**. Dentro de la ventana devuelve
`VisitDuplicate(existente)`; a los 30 s exactos ya se crea otra visita. En demo
la comprobación y la inserción ocurren sin `await` intermedio, así que las
llamadas simultáneas producen un único registro. El reloj es inyectable (`clock`).

## Sesiones

`VisitsController` usa un contador de sesión, como `PlacesController`:

- `startSession(userId)`: si el usuario cambia, descarta todo el estado.
- `endSession()`: limpia el estado y llama a `clearLocalData()` (compatible con `AuthController.registerSignOutCleanup`).
- Una respuesta iniciada antes no modifica historial, errores ni notifica. `register` devuelve `null` en ese caso: **el llamador no muestra ningún aviso**.

## Modo demostración

`DemoVisitRepository(currentUserId: () => auth.profile?.id, findPlace: places.findById)`.
Solo en memoria, separado por usuario, valida instalación existente y activa,
y se borra al cerrar sesión. No importa Supabase, `http` ni `dart:io`. **Ningún
dato de demostración se sincroniza con Supabase**: el contrato no tiene ninguna
operación para subir visitas.

## Ciclo de vida en la app

- `main.dart` crea **una sola** instancia con `buildVisitsController` (50 por página) y la pasa por `CampusUpiitApp → AuthGate → AppShell`.
- `buildVisitsController(client: …)`: con el `SupabaseClient` compartido (`SupabaseInitializer.client`) usa `SupabaseVisitRepository`; sin cliente, `DemoVisitRepository`. **Nunca** se recurre a la demostración ante un error de Supabase.
- `AuthGate` crea un `AppShell` por sesión autenticada. Su `initState` llama a `startSession(profile.id)` y registra `endSession` con `AuthController.registerSignOutCleanup`; `dispose` lo da de baja.

## Escáner

`AppShell` pasa `qrVisitCallback(visits, context)` como `onPlaceIdentified`, sin modificar `features/qr/` ni `qr_scanner_page.dart`:

- Solo `QrScanSource.camera` registra (`VisitMethod.qr`); la entrada manual nunca registra.
- El callback vuelve de inmediato: `QrScannerPage` lo espera antes de abrir la ficha, y el registro corre en segundo plano.
- Resultados: `VisitRegistered` muestra el SnackBar «Visita registrada: …»; `VisitDuplicate` no muestra nada; `VisitRegistrationFailed` muestra «No se pudo registrar la visita. …» y la ficha sigue abierta; `null` se descarta.
- Antes de avisar comprueba que el usuario sea el mismo y que `context` siga montado.
- Códigos inválidos o instalaciones inactivas: el escáner no llama al callback, y el repositorio vuelve a validar.

## Historial

- `ProfilePage` abre `VisitHistoryPage(visitsController, placesController)` con las instancias compartidas; la pantalla no crea ni destruye controladores.
- Cada apertura llama una vez a `loadHistory()` (en el primer cuadro, nunca en `build`), así que aparecen las visitas nuevas. Deslizar hacia abajo recarga.
- **Estados:** carga inicial, vacío, lista agrupada por día local, error con «Reintentar», «Cargar más» (50 por página), error de página conservando lo cargado, y «Fin del historial».
- **Contador:** con páginas pendientes dice «Mostrando las N visitas más recientes»; solo sin páginas pendientes dice «N visitas registradas».
- **Instalación:** se busca siempre en `PlacesController.findById`. Si está disponible, se abre `PlaceDetailPage.open` (favoritos y «Ver en el mapa» incluidos). Si el catálogo cargó y no aparece, se muestra «Instalación no disponible», sin ficha. Si el catálogo no está cargado o falló, se muestra «Catálogo de instalaciones no disponible por ahora», sin afirmar que la instalación se eliminó.
- **Demostración:** un aviso visible indica que las visitas son simuladas. **Modo conectado:** sin aviso; los datos vienen de `public.visits`. «Historial no disponible todavía» queda solo para una composición sin controlador (`visitsController == null`), que la app ya no produce.
- `VisitsController`: una recarga invalida una página adicional pendiente, y `retry()` repite la operación que falló (primera página o página adicional).

## Contrato de Supabase (candidata, no aplicada en remoto)

Migración candidata: `supabase/candidates/010_visit_registration.sql` (numeración pendiente con Sprint 1). Validada en Supabase local (ver abajo).

```sql
-- register_visit(p_place_id uuid, p_method text) returns jsonb
-- security definer, set search_path = ''; execute solo para authenticated (revocado a PUBLIC, anon y service_role).
-- 1) v_uid := auth.uid(); null → '28000'
-- 2) aislamiento distinto de READ COMMITTED → '0A000'
-- 3) pg_advisory_xact_lock(usuario:lugar:método)
-- 4) DESPUÉS del bloqueo, con FOR SHARE: perfil activo → si no '42501'; método qr|map|ar → si no '22023';
--    lugar existente y activo → si no 'P0002' (mismo código para ambos casos)
-- 5) v_now := clock_timestamp()
-- 6) visita previa con visited_at > v_now - 30 s → {"status":"duplicate","visit_id":<existente>,"visited_at":<existente>}
-- 7) insert visited_at = v_now → {"status":"registered","visit_id":<nuevo>,"visited_at":v_now}
```

Por PostgREST el repositorio debe leer el campo `code` del error, no el estado HTTP (`P0002` llega como 500, `22023` como 400, `42501` como 401/403).

| SQLSTATE | `VisitFailureReason` |
|---|---|
| `28000` | `notAuthenticated` |
| `42501` | `permissionDenied` |
| `P0002` | `placeUnavailable` |
| `22023` | `invalidMethod` |
| `0A000` | `unknown` (aislamiento no soportado) |
| `PGRST30x` (JWT) | `notAuthenticated` |
| sin conexión / tiempo agotado | `network` |
| datos incompletos o 2xx sin JSON | `invalidResponse` |
| otro | `unknown` |

## `SupabaseVisitRepository`

- **Cliente:** el compartido de la app; nunca `service_role` ni otro cliente.
- **Sesión:** cada operación toma el usuario que la app considera autenticado (`auth.profile?.id`) al iniciarse. Si la sesión del cliente es de otro usuario, no envía nada (`notAuthenticated`); si coincide, **fija el token de esa sesión** en la petición, de modo que un cambio de sesión posterior no cambia sus credenciales. El controlador además descarta respuestas tardías.
- **Registro:** `rpc('register_visit', {p_place_id, p_method})`, una sola vez (un error de red es ambiguo y nunca se reintenta solo). Valida `status` (`registered` | `duplicate`), `visit_id` (texto no vacío) y `visited_at` (con zona horaria); usa solo la fecha del servidor.
- **Errores** por el campo `code`, no por el HTTP: tabla de arriba, `PGRST30x` (JWT) → `notAuthenticated`, 2xx sin JSON o datos incompletos → `invalidResponse`, conexión cortada, servidor inalcanzable o tiempo agotado (15 s) → `network`, otro → `unknown`. El mensaje SQL nunca llega al usuario. En el escáner, un error de red dice «No se pudo confirmar el registro…» (no afirma que no se guardó).
- **Historial:** `from('visits').select('id, user_id, place_id, method, visited_at').eq('user_id', <usuario actual>)`, también para administradores (RLS les dejaría ver todo); orden `visited_at desc, id desc`; `limit + 1` (51 con páginas de 50) para saber si hay más, sin perder la fila extra (es la primera de la página siguiente); cursor compuesto `or(visited_at.lt.T, and(visited_at.eq.T, id.lt.ID))`, sin `OFFSET`. `T` es el texto exacto del servidor (microsegundos): en web `DateTime` solo guarda milisegundos y el cursor saltaría filas. Una fila de otro usuario se rechaza (`invalidResponse`).
- **Instalaciones:** se resuelven con `PlacesController.findById`, sin consultas por visita; las inactivas o invisibles se muestran como «Instalación no disponible» y la visita se conserva.
- **`clearLocalData`:** solo olvida los cursores; nunca borra visitas del servidor.

### Índice propuesto para el historial (no incluido en la candidata)

`create index idx_visits_user_history on public.visits (user_id, visited_at desc, id desc);`

`idx_visits_user (user_id)` filtra, pero obliga a ordenar todas las visitas del usuario en cada página, y `idx_visits_dedup (user_id, place_id, method, visited_at desc)` no sirve para ese orden. Con el índice compuesto, cada página es un recorrido de 51 entradas sin ordenar, se pida la página que se pida. **Medido en Etapa 7** (Supabase local, 50,000 visitas, 250 por usuario): primera página de 51 filas en 1.3 ms con `idx_visits_user` y 1.45 ms con el índice compuesto (el planificador sigue usando el bitmap de `idx_visits_user`). **No se añade**: no mejora con este volumen y ocupa 2.9 MB por cada 50,000 visitas. Reconsiderarlo si un usuario acumula miles de visitas.

## Estadísticas administrativas (`admin_visit_stats`, candidata 011)

`supabase/candidates/011_admin_visit_stats.sql`. Numeración **propuesta**: 011, pendiente con Sprint 1 igual que 010 (no se asume libre).

`public.admin_visit_stats(p_from date, p_to date) returns jsonb`, por PostgREST: `POST /rest/v1/rpc/admin_visit_stats {"p_from": "2026-11-08", "p_to": "2026-12-08"}`.

- **Periodo:** días de calendario de `America/Mexico_City`, semiabierto `[p_from, p_to)`. Cada fecha se convierte con `p_from::timestamp at time zone 'America/Mexico_City'` (correcto también con el horario de verano anterior a 2022). Máximo 366 días.
- **Acceso:** solo un administrador activo autenticado (`public.is_admin()`). EXECUTE solo para `authenticated` (revocado a PUBLIC, `anon` y `service_role`). El cliente usa la clave pública y el JWT del administrador; nunca `service_role`.
- **SECURITY DEFINER**, `search_path = ''` y referencias calificadas, justificado por medición: como INVOKER, la política RLS de `visits` evalúa `is_active_user()` e `is_admin()` en cada fila (366 días con 50,000 visitas: 431 ms; como DEFINER: 34 ms). La comprobación equivale a la de RLS para un administrador y la función solo devuelve conteos. RLS no se modifica.
- **Errores (SQLSTATE → HTTP de PostgREST):**

  | Caso | SQLSTATE | HTTP |
  |---|---|---|
  | Sin sesión (`auth.uid()` nulo con rol authenticated) | 28000 | 403 |
  | Anónimo (sin EXECUTE) | 42501 | 401 |
  | Visitante o administrador inactivo | 42501 | 403 |
  | `p_from` o `p_to` nulos | 22004 | 400 |
  | `p_to <= p_from` | 22023 | 400 |
  | Más de 366 días | 54000 | 500 |

- **Resultado** (una sola sentencia: instantánea coherente; sin correos, nombres de usuario ni identificadores personales):

  ```json
  {
    "from": "2026-11-08", "to": "2026-12-08", "timezone": "America/Mexico_City",
    "total_visits": 2400, "unique_visitors": 2,
    "by_method": {"qr": 1200, "map": 600, "ar": 600},
    "by_zone": [{"zone": "edificio_principal", "visits": 1200}, {"zone": null, "visits": 600}],
    "by_place": [{"place_id": "…", "name": "…", "zone": "…", "active": true, "visits": 600}],
    "top_places": ["los 10 primeros de by_place"],
    "by_day": [{"date": "2026-11-08", "visits": 0}],
    "unvisited_active_places": [{"place_id": "…", "name": "…", "zone": null}],
    "inactive_place_visits": 600
  }
  ```

  - `by_method` siempre trae `qr`, `map` y `ar` (en cero si no hay). Un método futuro aparecería con su propio nombre: el panel lo muestra aparte y nunca lo suma a `qr`.
  - `by_day` trae todos los días del periodo, también los de cero.
  - `by_place` está ordenado por visitas descendente y nombre.
  - **Instalaciones hoy inactivas:** sus visitas históricas cuentan en todos los totales y desgloses (`active: false`), y `inactive_place_visits` las suma. No aparecen en `unvisited_active_places`. No se pueden borrar lugares con visitas (`on delete restrict`).
  - Totales coherentes: la suma de `by_method`, `by_zone`, `by_place` y `by_day` es `total_visits`. El panel rechaza una respuesta que no cuadre.
- **Índices:** con 50,000 visitas, 30 días usa `idx_visits_date` (4 ms como DEFINER) y 366 días hace un recorrido secuencial (34 ms). No se añade ningún índice, vista materializada ni caché.
- **Panel web:** `web/lib/features/stats/` (`StatsController`, `StatsPage`, `models/visit_stats.dart`). Periodos de 7, 30 y 90 días y personalizado; estados de carga, vacío, error y reintento. Descarta respuestas de un periodo anterior o de antes de cerrar sesión. Un error nunca se muestra como cero. En modo demostración no hay cifras: un aviso lo indica.
- El día actual del panel (`StatsController.today`) sale de `campus_clock.dart`: en el navegador, `Intl.DateTimeFormat` con `timeZone: 'America/Mexico_City'` (base IANA del navegador, sin dependencias nuevas); en la VM de pruebas, las reglas IANA de México (`campus_clock_rules.dart`). `web/test/campus_clock_test.dart` cubre los límites con y sin horario de verano.

## Entorno SQL local (Supabase en Docker)

Requiere Docker Desktop en marcha y Node (la CLI se fija con `npx supabase@3.5.0`). Directorio de trabajo fuera del repositorio (`~/.cache/campus_upiit/supabase-local`); se copian 001-008 y las candidatas 010 y 011. **009 no se copia** (credenciales heredadas). Contenedores `supabase_*_campus_upiit`, API en `127.0.0.1:55421`, base en `127.0.0.1:55422`. Nunca se usa `supabase link` ni `db push`.

```bash
bash tests/sql/supabase_local.sh start   # levanta db, auth, rest, storage y kong
bash tests/sql/supabase_local.sh test    # tests/10_register_visit.{sql,sh} y tests/11_admin_visit_stats.sql
bash tests/sql/supabase_local.sh api     # tests/sql/api_*.mjs: PostgREST con usuarios ficticios
bash tests/sql/supabase_local.sh flutter # SupabaseVisitRepository (mobile) y StatsController (web) reales
bash tests/sql/supabase_local.sh renovacion # renovación real del token (jwt_expiry 40 s; restaura 3600 al salir)
bash tests/sql/supabase_local.sh stop    # detiene y conserva el volumen
bash tests/sql/supabase_local.sh reset   # detiene y borra solo el volumen de campus_upiit
```

### Modo conectado local y vuelta a demostración

`mobile/.env` es la plantilla (modo demostración) y no se versiona. `EnvConfig` acepta `http://` **solo** para `127.0.0.1`, `localhost` o `::1`; cualquier otro host exige `https://`. Para usar la app contra el Supabase local:

```bash
cp mobile/.env /tmp/env-plantilla                      # guardar la plantilla
eval "$(npx -y supabase@3.5.0 status --workdir ~/.cache/campus_upiit/supabase-local -o env | grep -E '^(API_URL|ANON_KEY)=')"
printf 'SUPABASE_URL=%s\nSUPABASE_PUBLISHABLE_KEY=%s\n' "$API_URL" "$ANON_KEY" > mobile/.env
(cd mobile && flutter run -d chrome)                   # o flutter build web
cp /tmp/env-plantilla mobile/.env                      # volver a demostración
```

Crea usuarios con «Crear cuenta» (sin confirmación de correo en local) e instalaciones ficticias con `psql` dentro de `supabase_db_campus_upiit`. Android no puede usar `127.0.0.1` del equipo: la validación conectada en el teléfono requiere una configuración segura aparte (no exponer los puertos a la red).

## Pruebas (`mobile/test/visits/`)

- `visit_model_test.dart`: métodos, conversión de filas, fechas, resultados.
- `demo_visit_repository_test.dart`: validaciones, deduplicación con reloj simulado, concurrencia, orden, paginación, separación de usuarios, limpieza, sin red.
- `visits_controller_test.dart`: estados, registro/duplicado/error, historial, reintento, cierre de sesión, respuestas tardías, cambio de usuario, errores síncronos, limpieza pendiente con sesión nueva, integración con la demo.
- `visits_qr_integration_test.dart`: escáner real con cámara **simulada** (`FakeCameraBackend`) y el callback de visitas.
- `visits_app_test.dart`: app completa con una sola instancia, ciclo de sesión y composición demo/conectado.
- `visit_history_page_test.dart`: estados, orden, agrupación, paginación, instalaciones no disponibles, sesiones, sin controlador y recorrido QR → ficha → perfil → historial.
- `supabase_visit_repository_test.dart`: `SupabaseClient` real contra un PostgREST **simulado** en `127.0.0.1`: parámetros RPC, SQLSTATE, HTTP y red, JSON inválido, UTC, cursor compuesto, fechas iguales, filtro propio, sesiones y token fijado, sin borrados remotos.
- `supabase_local_integration_test.dart`: contra Supabase **local** real (se omite sin `CAMPUS_SB_API_URL`): autenticación, RPC, duplicado, persistencia tras cerrar sesión y reiniciar, 121 visitas paginadas con fechas repetidas, aislamiento, administrador, instalación desactivada, caída y recuperación de la conexión.
- `supabase_token_renewal_test.dart`: renovación **real** con `jwt_expiry` de 40 s (se omite sin `CAMPUS_SB_JWT_CORTO`). Comprueba que el token viejo caducado ya no sirve, y que el repositorio renueva una vez y envía `register_visit` una sola vez con el token nuevo. También que el historial renueva, que nunca se usa la sesión de otro usuario y que un refresh token revocado da `notAuthenticated` sin registro ni reintento. PostgREST tolera 30 s de desfase de reloj tras `exp`, y la prueba lo espera.
- `test/core/env_config_test.dart`: `http://` solo en loopback.
- Estadísticas: `tests/11_admin_visit_stats.sql` (SQL, 2,600 visitas comparadas con consultas independientes), `tests/sql/api_admin_visit_stats.mjs` (PostgREST, 2,500 visitas), `web/test/stats_test.dart` (controlador y página con la RPC simulada) y `web/test/stats_local_integration_test.dart` (Supabase local real, 2,300 visitas).

## Pendiente

- Confirmar con Sprint 1 la numeración de las candidatas 010 (`register_visit`) y 011 (`admin_visit_stats`) antes de moverlas a `supabase/migrations/`.
- Validación física en Android (demostración) y, con una configuración segura, en modo conectado.
- Método `map` (acción explícita en la ficha) y `ar` (Sprint 4).
