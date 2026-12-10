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
