# campus_upiit

Proyecto final de programación de dispositivos moviles, que tiene como objetivo desarrollar una app que ayude a los visitantes a recorrer las instalaciones del IPN campus UPIIT Tlaxcala.

## Sprint 1: Backend y autenticación

Responsables: Juan de Dios y Joel.

Se implementó la infraestructura inicial del backend mediante Supabase, utilizando PostgreSQL como base de datos compartida para los diferentes componentes del proyecto.

### Funcionalidades implementadas

- Modelo relacional de cinco tablas.
- Autenticación mediante correo electrónico y contraseña.
- Creación automática de perfiles.
- Roles de visitante y administrador.
- Políticas de seguridad RLS.
- Almacenamiento de fotografías y modelos 3D.
- Configuración de sincronización en tiempo real.
- Catálogo inicial de 21 lugares del campus.
- Clasificación de lugares por zona, edificio y planta.

### Documentación

| Documento | Descripción |
|---|---|
| [Backend](supabase/README.md) | Configuración y funcionamiento general del backend. |
| [Modelo de datos](docs/modelo-datos.md) | Tablas, campos, relaciones y restricciones. |
| [Autenticación](docs/autenticacion.md) | Registro, inicio de sesión, perfiles y roles. |
| [Integración](docs/integracion.md) | Instrucciones y ejemplos para los siguientes sprints. |
| [Pruebas](docs/pruebas.md) | Resultados obtenidos y pruebas pendientes. |

### Estado actual

La infraestructura inicial del backend se encuentra implementada. Se completaron satisfactoriamente siete pruebas iniciales de seguridad.

Queda pendiente la validación funcional desde clientes externos, las pruebas adicionales de seguridad, almacenamiento y sincronización en tiempo real.

Rama de desarrollo: `sprint-1-backend-auth`.

## Consideraciones generales

Todos los equipos deberán utilizar el mismo proyecto de Supabase y respetar el modelo de datos establecido.

No se deberán publicar credenciales privadas en el repositorio.


## Validación funcional del Sprint 1

Como parte del Sprint 1, se desarrollaron pruebas funcionales en Python para comprobar el funcionamiento del backend desde clientes externos.

Se obtuvieron 96 de 96 comprobaciones exitosas en los scripts principales de validación.

| Componente | Resultado |
|---|---|
| Conexión externa | Validado |
| Autenticación y roles | Validado |
| Seguridad y permisos | 9/9 |
| Favoritos y funcionalidades | 14/14 |
| Integridad y acceso anónimo | 27/27 |
| Registro y estado de usuarios | 17/17 |
| Storage | 20/20 |
| Realtime | 9/9 |
| Privacidad del historial | Validado mediante SQL |
| Recuperación de contraseña | Validación parcial |

Los scripts se encuentran en el directorio [tests](tests/).

Los resultados detallados, las instrucciones de ejecución y las actividades complementarias pendientes se encuentran en la [documentación de pruebas](docs/pruebas.md).

### Responsables del Sprint 1

- Juan de Dios: configuración de Supabase, modelo relacional, autenticación, políticas de seguridad, almacenamiento y documentación inicial.
- Joel: desarrollo de scripts de pruebas, validación funcional desde clientes externos y documentación de resultados.

La infraestructura del backend está disponible para continuar con el desarrollo de los siguientes sprints.

## Sprint 2: Panel web administrativo y aplicación móvil

Responsables: Zahir, Cris y Edna.

| Directorio | Descripción |
|---|---|
| [web/](web/README.md) | Panel web administrativo en Flutter Web (CRUD de lugares y eventos, carga de fotografías y modelos `.glb`, gestión de usuarios vía RPC y estadísticas). |
| [mobile/](mobile/README.md) | Aplicación móvil en Flutter (autenticación, navegación principal, catálogo en tiempo real, favoritos, eventos, notificaciones locales, integración del botón **Ver en 3D** hacia WebAR mediante `WEBAR_BASE_URL/?qr=<qr_code>` y puntos de integración para mapa y visitas). |
| [008_user_administration.sql](supabase/migrations/008_user_administration.sql) | Funciones RPC seguras (`admin_list_users` y `admin_update_user`) para administración de perfiles desde el panel web. |
| [009_initial_admin.sql](supabase/migrations/009_initial_admin.sql) | Script opcional de creación/promoción de cuenta administrativa inicial de pruebas. |