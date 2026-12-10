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
## Sprint 1 V2 - Backend y autenticacion

La segunda etapa del Sprint 1 incorpora un entorno local
reproducible, la revision de las migraciones candidatas
de visitas y estadisticas, y mejoras en la gestion
de credenciales y Storage.

### Documentacion

- [Entorno local](docs/entorno-local-v2.md)
- [Seguridad y credenciales](docs/seguridad-v2.md)
- [Revision de migraciones](docs/migraciones-v2.md)
- [Resultados de pruebas](docs/pruebas-v2.md)

### Ejecucion local

Desde la raiz del repositorio, utilizando Bash:

    bash tests/sql/supabase_local.sh start
    bash tests/sql/supabase_local.sh verificar
    bash tests/sql/supabase_local.sh datos
    bash tests/sql/supabase_local.sh test
    bash tests/sql/supabase_local.sh api

Para detener los servicios conservando los datos:

    bash tests/sql/supabase_local.sh stop

La configuracion de Docker debe restringir los puertos
publicados a localhost.

Las migraciones 010 y 011 permanecen como candidatas
hasta acordar su incorporacion definitiva.

No se requiere conectar el entorno de pruebas
con Supabase remoto.

### Resultados funcionales del Sprint 1 V2

| Componente | Resultado |
|---|---|
| Pruebas funcionales Python | 130/130 |
| Scripts funcionales | 9/9 |
| Pruebas unitarias de configuracion | 8/8 |
| Validaciones de enlaces | 7/7 |
| Pruebas API de RPC candidatas | 18/18 |
| Privacidad del historial SQL | Correcta |

Se incorporaron la recuperacion automatica mediante
Mailpit y PKCE, la limpieza de cuentas temporales
y el refuerzo de las conexiones HTTP.

Para ejecutar las pruebas funcionales:

    bash tests/sql/supabase_local.sh python-test
    bash tests/sql/supabase_local.sh historial

Consultar la
[documentacion de pruebas Python](docs/pruebas-python-v2.md)
para conocer los resultados, instrucciones y limitaciones.

La validacion se realizo exclusivamente en el entorno
local. La incorporacion definitiva de las migraciones
candidatas permanece sujeta a los acuerdos de integracion.

## Sprint 2: Panel web administrativo y aplicación móvil

Responsables: Zahir, Cris y Edna.

| Directorio | Descripción |
|---|---|
| [web/](web/README.md) | Panel web administrativo en Flutter Web (CRUD de lugares y eventos, carga de fotografías y modelos `.glb`, gestión de usuarios vía RPC y estadísticas). |
| [mobile/](mobile/README.md) | Aplicación móvil en Flutter (autenticación, navegación principal, catálogo en tiempo real, favoritos, eventos, notificaciones locales, integración del botón **Ver en 3D** hacia WebAR mediante `WEBAR_BASE_URL/?qr=<qr_code>` y puntos de integración para mapa y visitas). |
| [008_user_administration.sql](supabase/migrations/008_user_administration.sql) | Funciones RPC seguras (`admin_list_users` y `admin_update_user`) para administración de perfiles desde el panel web. |
| Administrador inicial | Se crea con el procedimiento seguro de Sprint 1 descrito en [seguridad-v2.md](docs/seguridad-v2.md#3-administrador-inicial). La antigua migración `009_initial_admin.sql` se retiró por contener credenciales fijas. |

## Sprint 3: Mapas interactivos, QR, visitas y estadísticas

Responsables: Samuel y Franco.

| Recurso | Descripción |
|---|---|
| [maps/](maps/README.md) | Cinco planos SVG esquemáticos (planta baja, planta alta, exterior, patio de maniobras y general), visor y editor de puntos. Especificación en [MAP_SPEC.md](MAP_SPEC.md). |
| [map_coordinates.json](maps/data/map_coordinates.json) | Coordenadas definitivas v1 de los 21 lugares; [update_map_coordinates.sql](maps/exports/update_map_coordinates.sql) queda para revisión de Sprint 1 (no ejecutado). |
| [mobile/lib/features/map/](mobile/lib/features/map) | Mapa interactivo en Flutter con vistas por planta y zona, marcadores y ficha compartida con el catálogo. |
| [mobile/lib/features/qr/](mobile/lib/features/qr/README.md) | Escáner QR con validación estricta de `qr_code`; hoja imprimible con [generar-qr-impresion.mjs](scripts/generar-qr-impresion.mjs). |
| [mobile/lib/features/visits/](mobile/lib/features/visits/README.md) | Registro de visitas mediante la RPC `register_visit` e historial del usuario. |
| [web/lib/features/stats/](web/lib/features/stats) | Estadísticas administrativas mediante `admin_visit_stats`. |
| [supabase/candidates/](supabase/candidates) | Migraciones candidatas 010 (`register_visit`) y 011 (`admin_visit_stats`), pendientes de incorporación definitiva. |

Las pruebas Flutter con Supabase local se ejecutan con
`bash tests/sql/supabase_local.sh flutter` y
`bash tests/sql/supabase_local.sh renovacion`.
Detalle de integración, contratos y pendientes en
[docs/SPRINT_3_INTEGRACION.md](docs/SPRINT_3_INTEGRACION.md).
