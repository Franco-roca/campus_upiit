# Sprint 1: Backend y autenticación

Proyecto: Guía interactiva del campus UPIIT.

## Integrantes

- Juan de Dios.
- Joel.

## Descripción

El backend proporciona una infraestructura compartida para la aplicación móvil, el panel web administrativo y el módulo de realidad aumentada.

Se utilizó Supabase como plataforma de desarrollo, integrando una base de datos PostgreSQL, autenticación de usuarios, almacenamiento de archivos, políticas de seguridad y sincronización en tiempo real.

## Tecnologías utilizadas

- Supabase.
- PostgreSQL.
- SQL.
- Supabase Authentication.
- Supabase Storage.
- Supabase Realtime.
- Row Level Security (RLS).
- Git y GitHub.

## Estructura de archivos

| Archivo | Descripción |
|---|---|
| migrations/001_schema.sql | Creación de tablas, relaciones, restricciones e índices. |
| migrations/002_auth.sql | Creación automática de perfiles, roles y funciones auxiliares. |
| migrations/003_security.sql | Permisos y políticas de seguridad RLS. |
| migrations/004_storage.sql | Políticas de acceso a los buckets. |
| migrations/005_realtime.sql | Configuración de sincronización en tiempo real. |
| migrations/006_places_location.sql | Clasificación de lugares por zona, edificio y planta. |
| seed.sql | Catálogo inicial de 21 lugares del campus. |

## Base de datos

Se implementaron cinco tablas principales:

- profiles: perfiles y roles de los usuarios.
- places: información de los lugares del campus.
- favorites: lugares favoritos de cada usuario.
- visits: historial y estadísticas de visitas.
- events: información de eventos del campus.

La tabla auth.users es administrada directamente por Supabase.

## Autenticación y seguridad

La autenticación utiliza correo electrónico y contraseña.

Cuando se registra un usuario, se genera automáticamente su perfil mediante un trigger.

Se establecieron dos roles:

- visitor: usuario con permisos de consulta y acceso a sus propios registros.
- admin: usuario con permisos administrativos sobre el contenido del sistema.

Se implementaron 14 políticas RLS para controlar el acceso a las tablas públicas y permisos a nivel de columna para impedir modificaciones no autorizadas de los roles.

El registro directo de visitas desde aplicaciones cliente se encuentra restringido. El Sprint 3 deberá implementar una función o API autorizada para realizar esta operación.

## Almacenamiento

Se configuraron dos buckets públicos:

| Bucket | Contenido | Límite por archivo |
|---|---|---|
| place-images | Fotografías de lugares y eventos. | 5 MB |
| place-models | Modelos 3D. | 20 MB |

Tipos MIME permitidos:

- place-images: image/jpeg, image/png, image/webp.
- place-models: model/gltf-binary, application/octet-stream.

Se implementaron cuatro políticas de seguridad para controlar las operaciones de almacenamiento.

Únicamente los administradores activos cuentan con permisos de escritura según las políticas establecidas.

Los archivos pueden visualizarse mediante sus URLs públicas. No deben almacenarse documentos privados ni información personal.

## Sincronización en tiempo real

Se habilitó Supabase Realtime para las siguientes tablas:

- places.
- events.

Los equipos responsables de las aplicaciones deberán implementar las suscripciones correspondientes para recibir las actualizaciones.

## Catálogo inicial

Se registraron 21 lugares correspondientes a las instalaciones del campus UPIIT.

| Zona | Cantidad |
|---|---|
| Exterior | 3 |
| Edificio principal, planta baja | 7 |
| Edificio principal, planta alta | 6 |
| Patio de maniobras | 5 |
| Total | 21 |

Los lugares cuentan con nombres, descripciones preliminares, categorías, clasificación por ubicación e identificadores QR.

Las fotografías, coordenadas reales y modelos 3D deberán ser incorporados por los siguientes equipos.

## Configuración de la conexión

Desde la raíz del repositorio, crear una copia del archivo de configuración:

```bash
cp .env.example .env
```

Completar las siguientes variables:

```env
SUPABASE_URL=https://TU_PROYECTO.supabase.co
SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

Los valores reales del proyecto compartido serán proporcionados por los responsables del backend.

No se deben utilizar claves secretas, claves service_role ni contraseñas de PostgreSQL dentro de las aplicaciones cliente.

El archivo .env se encuentra excluido del control de versiones.

## Reconstrucción del backend

El proyecto compartido ya se encuentra configurado. Los demás equipos no necesitan ejecutar nuevamente los scripts.

En caso de reconstruir la infraestructura sobre un proyecto nuevo de Supabase, seguir este orden:

1. Ejecutar 001_schema.sql.
2. Ejecutar 002_auth.sql.
3. Ejecutar 003_security.sql.
4. Crear los buckets place-images y place-models desde Storage.
5. Ejecutar 004_storage.sql.
6. Ejecutar 005_realtime.sql.
7. Ejecutar 006_places_location.sql.
8. Ejecutar seed.sql.

Los scripts se ejecutan manualmente desde SQL Editor de Supabase.

No todos los scripts pueden ejecutarse repetidamente sobre una misma base de datos.

## Resultados obtenidos

- Cinco tablas principales creadas.
- Creación automática de perfiles verificada.
- Roles visitor y admin verificados.
- 14 políticas RLS implementadas.
- Siete pruebas iniciales de seguridad exitosas.
- Dos buckets configurados.
- Cuatro políticas de almacenamiento implementadas.
- Dos tablas habilitadas en Realtime.
- 21 lugares registrados.
- Protección del archivo .env verificada.

## Actividades pendientes

La infraestructura inicial fue implementada por Juan de Dios.

Joel continuará con las siguientes actividades:

- Pruebas de conexión desde clientes externos.
- Pruebas de registro, inicio y cierre de sesión.
- Validación de los permisos restantes.
- Pruebas funcionales de Storage.
- Pruebas funcionales de Realtime.
- Validación de las restricciones del modelo relacional.
- Correcciones derivadas de las pruebas.
- Actualización de la documentación.
- Preparación del Pull Request.

La configuración de los servicios se encuentra verificada, pero todavía no se ha completado su validación funcional desde aplicaciones externas.

## Documentación adicional

- [Modelo de datos](../docs/modelo-datos.md)
- [Autenticación](../docs/autenticacion.md)
- [Guía de integración](../docs/integracion.md)
- [Pruebas del backend](../docs/pruebas.md)

Se recomienda consultar estos documentos antes de comenzar el desarrollo de los siguientes sprints.