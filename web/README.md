# Panel Web Administrativo — Campus UPIIT

Proyecto: Guía interactiva del campus UPIIT (IPN · Campus Tlaxcala).

## Descripción

Aplicación web administrativa desarrollada en Flutter para gestionar en tiempo real el catálogo de lugares del campus, fotografías, modelos 3D (`.glb`), eventos, estadísticas de uso y cuentas de usuario sincronizadas con Supabase.

## Tecnologías utilizadas

- Flutter Web (Material 3).
- Supabase (`supabase_flutter`) para autenticación, base de datos PostgreSQL, Storage y Realtime.
- `flutter_dotenv` para configuración de entorno.
- `file_picker` para carga de fotografías y modelos `.glb`.
- `qr_flutter` para generación y visualización de códigos QR de lugares.

## Funcionalidades implementadas

- **Autenticación administrativa:** inicio de sesión con correo y contraseña validando rol `admin` y perfil activo en `public.profiles`.
- **Inicio (Dashboard):** recorrido visual de las fotografías del catálogo (o mensaje de bienvenida si aún no hay imágenes) y resumen de métricas del sistema.
- **Gestión de lugares (CRUD):** creación, edición de propiedades, carga y reemplazo de fotografías (`place-images`) y modelos 3D `.glb` (`place-models`), activación/desactivación, eliminación permanente y generación de QR.
- **Gestión de eventos (CRUD):** creación, edición, activación/desactivación y eliminación de eventos del campus.
- **Gestión de usuarios:** consulta, creación y administración de roles y estado de cuentas.
- **Estadísticas y seguridad:** visualización de métricas de visitas y gestión de perfil y contraseña del administrador.
- **Tema institucional:** paleta basada en los colores institucionales de la UPIIT (azul) y del IPN (guinda), con soporte para modo claro y oscuro.

## Configuración previa

1. **Variables de entorno (`web/.env` o `--dart-define`):**
   Asegúrate de contar con el archivo `web/.env` (puedes tomar como base `web/.env.example`) con las credenciales públicas de tu proyecto Supabase y la URL base de WebAR:

   ```env
   SUPABASE_URL=https://tu-proyecto.supabase.co
   SUPABASE_PUBLISHABLE_KEY=tu-anon-o-publishable-key
   SUPABASE_AUTH_REDIRECT_URL=http://localhost:8080/
   WEBAR_BASE_URL=https://tu-webar.example.com
   ```

   - `EnvConfig` prioriza `--dart-define` en producción y usa `.env` como respaldo local.
   - Exige **`https://`** en cualquier host externo y permite **`http://`** únicamente en direcciones loopback (`localhost`, `127.0.0.1`, `::1`), alineado con `mobile/` y Sprint 3.
   - Nunca agregues llaves `service_role` ni credenciales privadas en el cliente web.

2. **Administrador inicial en Supabase:**
   Crea la cuenta administrativa con el procedimiento seguro de Sprint 1 descrito en
   [docs/seguridad-v2.md](../docs/seguridad-v2.md#3-administrador-inicial): registro mediante
   Supabase Auth con una contraseña segura y exclusiva, y asignación del rol `admin` mediante
   una operación administrativa autorizada. No guardes contraseñas en migraciones SQL,
   archivos versionados ni en la aplicación. Para pruebas locales usa el entorno aislado
   de Sprint 1 (`bash tests/sql/supabase_local.sh datos`), que genera usuarios ficticios.

## Cómo ejecutar en desarrollo

Desde la carpeta `web/`:

```bash
flutter pub get
flutter run -d web-server --web-hostname localhost --web-port 8080
```

Abre `http://localhost:8080` en tu navegador preferido (o usa `flutter run -d chrome` si prefieres abrir Chrome/Edge directamente).

Durante la ejecución:
- Presiona **`R`** para hacer *Hot Restart* tras cambios en el código.
- Presiona **`q`** para detener la aplicación.

## Puesta en marcha para uso final (Producción)

1. Genera el compilado web optimizado desde `web/`:

   ```bash
   flutter build web --release
   ```

2. El resultado se generará en `web/build/web/`.
3. Sube el contenido de `web/build/web/` a tu servidor web o servicio de hosting estático (Nginx, Apache, Vercel, Netlify, Firebase Hosting o Cloudflare Pages), asegurándote de redirigir las rutas SPA hacia `index.html`.

## Pruebas

Para validar análisis estático y pruebas unitarias/widget:

```bash
cd web
flutter analyze
flutter test
```
