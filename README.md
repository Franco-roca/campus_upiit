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
