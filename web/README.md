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

1. **Variables de entorno (`web/.env`):**
   Asegúrate de contar con el archivo `web/.env` (puedes tomar como base `web/.env.example`) con las credenciales de tu proyecto Supabase:

   ```env
   SUPABASE_URL=https://tu-proyecto.supabase.co
   SUPABASE_PUBLISHABLE_KEY=tu-anon-o-publishable-key
   ```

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
CHROME_EXECUTABLE=/usr/bin/microsoft-edge flutter run -d chrome
```

*(Si prefieres abrirlo manualmente en Firefox u otro navegador, usa `flutter run -d web-server` y entra a la URL que muestre la consola).*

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
