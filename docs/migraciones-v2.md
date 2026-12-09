# Revision de migraciones - Sprint 1 V2

## 1. Referencia de integracion

Rama: integracion-sprints-v1

Commit de referencia:

d95401c41fd12e0c949c25c075f291fdbe8f183b

## 2. Migraciones originales

Se conservaron sin modificaciones las migraciones:

- 001_schema.sql
- 002_auth.sql
- 003_security.sql
- 004_storage.sql
- 005_realtime.sql
- 006_places_location.sql

## 3. Numeracion 007

No se encontro una migracion con numeracion 007
en el historial de Git revisado.

Se conserva el salto de numeracion para evitar conflictos.
El motivo original queda pendiente de confirmacion.

## 4. Migracion 008

Archivo: 008_user_administration.sql

Procedente del trabajo de Sprint 2.

Incluye las funciones:

- admin_list_users
- admin_update_user

Se recupero para reproducir el entorno de integracion.

No se modificaron sus contratos originales.
Su incorporacion definitiva requiere coordinacion con Sprint 2.

## 5. Migracion 009

Archivo: 009_initial_admin.sql

Se excluye del entorno local por contener credenciales
heredadas.

Las acciones de seguridad correspondientes se documentan
en seguridad-v2.md.

## 6. Migracion candidata 010

Archivo: supabase/candidates/010_visit_registration.sql

Funcion principal: register_visit.

Caracteristicas:

- Autenticacion obligatoria.
- Validacion del estado del usuario y de la instalacion.
- Ventana de deduplicacion de 30 segundos.
- Control de concurrencia mediante bloqueos transaccionales.
- Proteccion contra inserciones directas no autorizadas.

Se conservaron la implementacion y el contrato original.

Resultados locales:

- Pruebas SQL satisfactorias.
- Pruebas de concurrencia satisfactorias.
- 11 de 11 comprobaciones PostgREST satisfactorias.

## 7. Migracion candidata 011

Archivo: supabase/candidates/011_admin_visit_stats.sql

Funcion principal: admin_visit_stats.

Caracteristicas:

- Acceso restringido a administradores activos.
- Validacion del intervalo de fechas.
- Estadisticas agregadas de visitas.
- Manejo de la zona horaria de Ciudad de Mexico.
- Resultados sin datos personales de los visitantes.

Resultados locales:

- Pruebas SQL satisfactorias.
- 7 de 7 comprobaciones PostgREST satisfactorias.

## 8. Compatibilidad

Las nueve migraciones del entorno de pruebas se aplicaron
correctamente sobre PostgreSQL 17.12.

No se detectaron conflictos durante la inicializacion.

## 9. Aprovisionamiento de Storage

Se incorporo el archivo:

supabase/provisioning/storage_buckets.sql

Este procedimiento permite crear y configurar los buckets
place-images y place-models de forma reproducible.

Se conserva separado de las migraciones numeradas hasta
acordar su incorporacion definitiva.

## 10. Decision final

Las migraciones 010 y 011 permanecen como candidatas
dentro del repositorio.

Se consideran compatibles con el backend en el entorno
local evaluado.

Joel coordinara con Sprint 3 su incorporacion definitiva,
evitando migraciones duplicadas y cambios innecesarios
en los contratos de las RPC.
