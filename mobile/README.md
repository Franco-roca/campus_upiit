# Aplicación Móvil — Campus UPIIT (`mobile/`)

Aplicación móvil multiplataforma desarrollada en **Flutter** para la guía interactiva de instalaciones del **IPN Campus UPIIT Tlaxcala**, conectada al backend compartido de **Supabase**.

---

## 1. Requisitos previos

- **Flutter SDK** `>= 3.47.x` (Dart `>= 3.13.x`)
- Android Studio / Android SDK (para emulador o compilación APK) o entorno de escritorio Linux/Chrome para desarrollo rápido con *Hot Reload*.

---

## 2. Configuración rápida

1. Entra al directorio de la aplicación móvil:
   ```bash
   cd mobile
   ```
2. Crea tu archivo local de variables de entorno a partir de la plantilla:
   ```bash
   cp .env.example .env
   ```
3. Coloca en `.env` las credenciales públicas proporcionadas por el equipo del **Sprint 1** y la URL base del módulo WebAR del **Sprint 4**:
   ```env
   SUPABASE_URL=https://TU_PROYECTO.supabase.co
   SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
   SUPABASE_AUTH_REDIRECT_URL=mx.ipn.upiit.campus://login-callback
   WEBAR_BASE_URL=https://TU_WEBAR.example.com
   ```
   > **Política de `EnvConfig` (local vs. producción):**
   > - Prioriza `--dart-define` en compilaciones de producción y usa `.env` como respaldo local.
   > - Exige **`https://`** en cualquier host externo; únicamente permite **`http://`** en direcciones loopback (`localhost`, `127.0.0.1`, `::1`), alineado con **Sprint 3** y el Panel Web (`web/`).
   > - El archivo `.env` está excluido de Git mediante `.gitignore`. Nunca agregues llaves `service_role`, contraseñas ni tokens en `.env` o en el código.
   >
   > Mientras `.env` conserve los valores de plantilla, la aplicación opera automáticamente con un almacén local en memoria (`visitante@campus.test` / `password123` o registro nuevo) para que puedas diseñar y probar pantallas con *Hot Reload* sin depender de conexión externa. En cuanto coloques las llaves reales, se conecta directamente a Supabase.

4. Instala dependencias y ejecuta:
   ```bash
   flutter pub get
   flutter run
   ```
   Para probar en navegador mediante servidor web local:
   ```bash
   flutter run -d web-server --web-hostname localhost --web-port 8081
   ```

---

## 3. Estructura modular y puntos de integración por equipo

La arquitectura está dividida por dominio (`lib/core/` y `lib/features/`) para que cada integrante y cada sprint trabaje en archivos aislados **sin conflictos de Git**:

```text
mobile/lib/
├── main.dart                                   # Inicialización de Supabase, preferencias y temas
├── core/
│   ├── config/
│   │   ├── env_config.dart                     # Lectura segura de --dart-define / .env (HTTPS y loopback)
│   │   └── supabase_initializer.dart           # Cliente compartido Supabase (PKCE)
│   ├── navigation/
│   │   └── app_shell.dart                      # AppBar (QR + Campana) y barra inferior anclada
│   ├── notifications/
│   │   └── local_notification_service.dart     # Notificaciones nativas Android 13+ / iOS / Linux
│   ├── theme/
│   │   ├── app_theme.dart                      # Sistema visual Claro y Oscuro (AppPalette)
│   │   └── theme_controller.dart               # Persistencia de apariencia y preferencias
│   ├── utils/
│   │   └── date_formatter.dart                 # Formato legible de fechas y horarios en español
│   └── widgets/
│       └── anchored_bottom_nav.dart            # Barra de navegación inferior anclada
└── features/
    ├── auth/                                   # [Sprint 2 - Persona 2] Login, Registro, Recuperación y Sesión
    ├── events/                                 # [Sprint 2 - Persona 2] Eventos próximos + Realtime + Avisos
    ├── profile/                                # [Sprint 2 - Persona 2] Pestaña "Tú", edición de nombre y ajustes
    ├── explore/
    │   └── pages/explore_page.dart             # Pestaña "Explorar" (Instalaciones | Próximos eventos)
    ├── catalog/                                # [Sprint 2 - Persona 3] Catálogo, Detalle, Favoritos y Realtime
    │   ├── models/place.dart                   # Modelo `Place` + etiquetas de zona, planta y categoría
    │   ├── models/place_filter.dart            # Búsqueda y filtros combinables
    │   ├── data/local_seed_places.dart         # 21 lugares de `seed.sql` para modo sin llaves
    │   ├── services/places_controller.dart     # `places` + `favorites` + canal `campus-places-changes`
    │   ├── services/webar_launcher.dart        # Construcción segura y apertura de enlaces WebAR (`?qr=`)
    │   ├── widgets/place_widgets.dart          # Tarjeta, miniatura y botón de guardar
    │   └── pages/
    │       ├── places_catalog_slot.dart        # Explorar -> Instalaciones
    │       ├── place_detail_page.dart          # Ficha del lugar (botón "Ver en 3D" -> WebAR + hook `modelViewerLauncher`)
    │       └── saved_places_page.dart          # Tú -> Lugares guardados
    ├── map/                                    # [PUNTO DE INTEGRACIÓN — Sprint 3 y Sprint 4]
    │   └── pages/
    │       ├── campus_map_slot.dart            # Plano 2D interactivo (`map_x`, `map_y`, zonas y plantas)
    │       └── qr_scanner_page.dart            # Escáner QR (`mobile_scanner`) + apertura de AR (`model_viewer_plus`)
    └── visits/                                 # [PUNTO DE INTEGRACIÓN — Sprint 3]
        └── pages/
            └── visit_history_page.dart         # Historial de recorrido conectado a `public.visits`
```

### Cómo integrar nuevos módulos manteniendo consistencia

1. **Acceso al cliente de Supabase:**
   Usa `SupabaseInitializer.client` (verifica `SupabaseInitializer.isReady` si deseas conservar soporte sin red durante pruebas locales).
2. **Cancelación de canales Realtime al cerrar sesión:**
   Registra tu función de limpieza en `AuthController`:
   ```dart
   authController.registerSignOutCleanup(() async {
     await SupabaseInitializer.client.removeChannel(placesChannel);
   });
   ```
3. **Sistema de diseño (`context.palette`):**
   Usa siempre `final palette = context.palette;` (`lib/core/theme/app_theme.dart`) en lugar de colores fijos (`Colors.black` o `Colors.white`). Así tu pantalla soportará automáticamente **Modo Claro y Modo Oscuro** en Android.
   - Evita degradados, píldoras excesivas y colores chillones.
   - Mantén bordes de `1px` (`palette.border`), superficies limpias (`palette.surface`) y radios moderados (`8px`–`10px`).

---

## 4. Integración con WebAR (Sprint 4) y compatibilidad con Sprint 3

- **Contrato de enlace:** El botón **Ver en 3D** en `PlaceDetailPage` reutiliza `Place` y `PlacesController` y abre el módulo WebAR (`ar/`) mediante `WebArLauncher` con el formato:
  ```text
  <WEBAR_BASE_URL>/?qr=<place.qrCode>
  ```
- **Instalaciones sin modelo y manejo de errores:** Si `place.hasModel` es `false`, el botón **Ver en 3D** se oculta y la ficha informa explícitamente que la instalación aún no dispone de modelo 3D. Si `WEBAR_BASE_URL` no está configurada, no es válida o falla la apertura del navegador, se muestra un aviso claro (`SnackBar`).
- **Continuidad de autenticación:** Flutter y WebAR mantienen **sesiones independientes** en sus respectivos orígenes. Nunca se envían contraseñas, `access_token` ni `refresh_token` por parámetros de URL. En Flutter Web el visor se abre en una nueva pestaña (`_blank`) y en Android/iOS en el navegador externo (`LaunchMode.externalApplication`), conservando intacta la sesión de Flutter.
- **Compatibilidad con Sprint 3:** Abrir una ficha de instalación o lanzar WebAR **no** registra visitas automáticamente; el registro de visitas corresponde exclusivamente al flujo QR de Sprint 3. Se preservan las interfaces compartidas (`AppShell`, `AuthGate`, `PlacesController`, `PlaceDetailPage`, `ProfilePage`).
- **Abrir el módulo vs. activar experiencia AR:**
  - *Abrir el módulo WebAR:* valida la navegación hacia `<WEBAR_BASE_URL>/?qr=<qr_code>`, el inicio de sesión en WebAR y la carga del visor `<model-viewer>` en navegador.
  - *Activar AR física:* requiere un dispositivo móvil compatible (Android con ARCore/Scene Viewer o iOS con Quick Look) y entrega mediante **HTTPS** tanto del sitio WebAR como del archivo `.glb` (`model_url`).

---

> Detalle de la Parte 3 y lo que necesita el Panel Web: ver `PARTE_3_CATALOGO_HECHO.md`.

## 5. Verificación y pruebas

```bash
flutter analyze
flutter test
```
