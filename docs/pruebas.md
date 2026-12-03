# Pruebas del backend

## Sprint 1: Backend y autenticación

Proyecto: Guía interactiva del campus UPIIT.

Integrantes: Juan de Dios y Joel.

## 1. Objetivo

Comprobar el funcionamiento del modelo de datos, la creación automática de perfiles, la asignación de roles, las políticas de seguridad, el almacenamiento de archivos y la configuración de la sincronización en tiempo real implementados mediante Supabase.

Las pruebas tienen como finalidad verificar que el backend proporcione una base funcional para los siguientes sprints del proyecto.

## 2. Entorno de pruebas

Para realizar las pruebas se utilizaron las siguientes herramientas:

- Supabase Dashboard.
- Supabase SQL Editor.
- PostgreSQL.
- Supabase Authentication.
- Supabase Storage.
- Supabase Realtime.
- Visual Studio Code.
- Git.

Las pruebas se realizaron sobre el proyecto compartido campus-upiit.

Los scripts SQL se encuentran almacenados en el repositorio del proyecto, dentro de la rama sprint-1-backend-auth.

## 3. Pruebas del modelo relacional

Archivo correspondiente: supabase/migrations/001_schema.sql.

Se verificó la creación de las cinco tablas principales de la base de datos.

| Tabla | Descripción | Estado |
|---|---|---|
| profiles | Perfiles y roles de usuarios. | Correcto |
| places | Información de los lugares del campus. | Correcto |
| favorites | Lugares favoritos de los usuarios. | Correcto |
| visits | Historial y registro de visitas. | Correcto |
| events | Eventos publicados en el campus. | Correcto |

Para comprobar la existencia de las tablas se utilizó la siguiente consulta:

```sql
select table_name
from information_schema.tables
where table_schema = 'public'
and table_type = 'BASE TABLE'
order by table_name;
```

La consulta devolvió las cinco tablas esperadas.

El modelo relacional incluye llaves primarias, llaves foráneas, restricciones e índices. La seguridad RLS se habilitó desde la creación de las tablas.

La creación del modelo fue exitosa. Las pruebas individuales de todas las restricciones y relaciones todavía se encuentran pendientes.

## 4. Pruebas de autenticación y roles

Archivo correspondiente: supabase/migrations/002_auth.sql.

Se comprobó la generación automática de perfiles mediante un trigger asociado a la tabla auth.users.

Cuando se crea un usuario mediante Supabase Auth, se genera automáticamente un registro en public.profiles con el mismo identificador.

### 4.1. Usuarios de prueba

Se utilizaron dos usuarios con diferentes roles:

| Correo electrónico | Nombre | Rol | Estado |
|---|---|---|---|
| visitante@campus.test | Usuario | visitor | Activo |
| admin@campus.test | Administrador de prueba | admin | Activo |

El administrador fue creado inicialmente como visitante y posteriormente se modificó su rol desde SQL Editor, utilizando un entorno autorizado.

Las contraseñas de los usuarios de prueba no se incluyen en este documento ni en el repositorio.

### 4.2. Verificación de perfiles

Se utilizó la siguiente consulta:

```sql
select
    u.email,
    p.name,
    p.role,
    p.active
from auth.users u
inner join public.profiles p
    on u.id = p.id
order by p.role;
```

### 4.3. Resultados

| Prueba | Resultado esperado | Resultado obtenido | Estado |
|---|---|---|---|
| Creación de usuario | Usuario registrado en auth.users. | Usuario creado. | Correcto |
| Generación de identificador | UUID único. | UUID generado. | Correcto |
| Creación automática del perfil | Registro en profiles. | Perfil creado. | Correcto |
| Asignación de nombre predeterminado | Usuario. | Usuario. | Correcto |
| Asignación de rol inicial | visitor. | visitor. | Correcto |
| Asignación administrativa de rol | admin. | admin. | Correcto |
| Estado inicial del perfil | active = true. | true. | Correcto |
| Fecha de creación | Fecha registrada automáticamente. | Fecha registrada. | Correcto |

Se verificó correctamente la creación automática de perfiles y la asignación de roles.

Queda pendiente comprobar el registro, inicio de sesión, recuperación de contraseña y cierre de sesión desde un cliente externo.

## 5. Pruebas de seguridad RLS

Archivo correspondiente: supabase/migrations/003_security.sql.

Se implementaron políticas Row Level Security para controlar las operaciones realizadas por visitantes y administradores.

### 5.1. Verificación de políticas

Se utilizó la siguiente consulta:

```sql
select
    tablename,
    policyname,
    cmd,
    roles
from pg_policies
where schemaname = 'public'
order by tablename, policyname;
```

Se obtuvieron las siguientes políticas:

| Tabla | Política | Operación |
|---|---|---|
| events | events_delete | DELETE |
| events | events_insert | INSERT |
| events | events_select | SELECT |
| events | events_update | UPDATE |
| favorites | favorites_delete | DELETE |
| favorites | favorites_insert | INSERT |
| favorites | favorites_select | SELECT |
| places | places_delete | DELETE |
| places | places_insert | INSERT |
| places | places_select | SELECT |
| places | places_update | UPDATE |
| profiles | profiles_select | SELECT |
| profiles | profiles_update_own | UPDATE |
| visits | visits_select | SELECT |

Se confirmó la creación de las 14 políticas de seguridad correspondientes al esquema public.

### 5.2. Metodología de las pruebas

Las pruebas se realizaron desde SQL Editor mediante transacciones, simulando sesiones de usuarios autenticados.

Se utilizó SET LOCAL ROLE authenticated para ejecutar las operaciones con los permisos correspondientes a un usuario autenticado.

Mediante set_config se estableció temporalmente el identificador del usuario utilizado en cada prueba.

Se utilizó rollback para evitar modificaciones permanentes durante las pruebas.

### 5.3. Resultados de seguridad

| Prueba | Resultado esperado | Resultado obtenido | Estado |
|---|---|---|---|
| Identificar visitante | is_admin = false. | false. | Correcto |
| Identificar administrador | is_admin = true. | true. | Correcto |
| Consultar perfiles como visitante | Únicamente su perfil. | Un perfil. | Correcto |
| Consultar perfiles como administrador | Todos los perfiles. | Dos perfiles. | Correcto |
| Cambiar rol como visitante | Permiso denegado. | Error 42501. | Correcto |
| Crear lugar como visitante | Operación denegada por RLS. | Error 42501. | Correcto |
| Crear lugar como administrador | Inserción permitida. | Registro generado. | Correcto |

Se completaron satisfactoriamente las siete pruebas iniciales de seguridad.

### 5.4. Protección contra modificación de roles

Durante la prueba de modificación del rol de un visitante se obtuvo el siguiente error:

```text
ERROR: 42501: permission denied for table profiles
```

Este resultado es correcto, ya que los usuarios autenticados únicamente cuentan con permisos para modificar la columna name de su propio perfil, siempre que se encuentren activos.

La restricción evita que un visitante pueda asignarse el rol admin directamente.

No se deben otorgar permisos generales de actualización sobre la tabla profiles a los usuarios autenticados.

### 5.5. Restricción de creación de lugares

Cuando se intentó registrar un lugar utilizando la sesión simulada de un visitante, se obtuvo el siguiente error:

```text
ERROR: 42501: new row violates row-level security policy for table "places"
```

Este resultado confirma que la política de inserción de lugares impide que un visitante registre contenido administrativo.

### 5.6. Creación de lugares como administrador

Al ejecutar la misma operación utilizando la sesión simulada del administrador, se obtuvo el siguiente registro:

| Campo | Valor |
|---|---|
| name | Lugar de prueba |
| category | laboratorio |
| qr_code | test-security |

La inserción fue permitida correctamente.

El registro fue utilizado únicamente para realizar la prueba y no forma parte del catálogo inicial del campus.

### 5.7. Observaciones

Los errores obtenidos durante las pruebas de modificación de roles y creación de lugares como visitante son resultados esperados, ya que comprueban que las restricciones funcionan correctamente.

Las pruebas realizadas validan los permisos básicos de perfiles, roles y creación de lugares.

Todavía es necesario realizar pruebas adicionales sobre favoritos, historial, eventos, usuarios desactivados y operaciones de modificación y eliminación.

## 6. Verificación de Supabase Storage

Archivo correspondiente: supabase/migrations/004_storage.sql.

Se configuraron dos buckets destinados al almacenamiento de fotografías y modelos 3D.

### 6.1. Verificación de buckets

Se utilizó la siguiente consulta:

```sql
select
    id,
    public,
    file_size_limit,
    allowed_mime_types
from storage.buckets
order by id;
```

Se obtuvieron los siguientes resultados:

| Propiedad | place-images | place-models |
|---|---|---|
| Acceso público | true | true |
| Tamaño máximo | 5 MB | 20 MB |
| Tamaño máximo en bytes | 5242880 | 20971520 |
| Tipos MIME | image/jpeg, image/png, image/webp | model/gltf-binary, application/octet-stream |

La configuración de ambos buckets coincide con los valores establecidos para el proyecto.

### 6.2. Verificación de políticas de almacenamiento

Se utilizó la siguiente consulta:

```sql
select
    policyname,
    cmd,
    roles
from pg_policies
where schemaname = 'storage'
and tablename = 'objects'
and policyname like 'campus_storage_%'
order by policyname;
```

Se obtuvieron las cuatro políticas esperadas:

| Política | Operación | Rol de PostgreSQL |
|---|---|---|
| campus_storage_delete | DELETE | authenticated |
| campus_storage_insert | INSERT | authenticated |
| campus_storage_select | SELECT | authenticated |
| campus_storage_update | UPDATE | authenticated |

Aunque las políticas se encuentran asociadas al rol authenticated de PostgreSQL, las funciones is_admin() e is_active_user() permiten determinar los permisos correspondientes a cada usuario del proyecto.

### 6.3. Permisos establecidos

| Operación | Sin sesión | Visitante activo | Administrador activo |
|---|---|---|---|
| Visualizar archivos mediante URL pública | Permitido | Permitido | Permitido |
| Listar archivos | Denegado | Permitido | Permitido |
| Subir archivos | Denegado | Denegado | Permitido |
| Modificar archivos | Denegado | Denegado | Permitido |
| Eliminar archivos | Denegado | Denegado | Permitido |

La tabla anterior representa los permisos establecidos en las políticas de almacenamiento.

Todavía no se han realizado pruebas funcionales de todas estas operaciones desde un cliente externo.

### 6.4. Incidencia durante la configuración

Durante la primera verificación de Storage, la consulta no devolvió registros correspondientes a las políticas esperadas.

Para solucionar esta situación se actualizó el archivo 004_storage.sql, incorporando instrucciones DROP POLICY IF EXISTS antes de la creación de las políticas.

Esto permitió ejecutar nuevamente el script sin generar conflictos por políticas duplicadas.

Después de ejecutar el archivo actualizado, se verificó correctamente la existencia de las cuatro políticas.

No fue necesario eliminar los buckets ni modificar las demás tablas del proyecto.

No se determinó la causa exacta por la que las políticas no aparecieron durante la primera verificación.

### 6.5. Resultados

| Verificación | Resultado | Estado |
|---|---|---|
| Creación de place-images | Bucket disponible. | Correcto |
| Creación de place-models | Bucket disponible. | Correcto |
| Configuración de límites de tamaño | Valores esperados. | Correcto |
| Configuración de tipos MIME | Valores esperados. | Correcto |
| Creación de políticas de almacenamiento | Cuatro políticas disponibles. | Correcto |
| Subida de archivos como administrador | Sin realizar. | Pendiente |
| Restricción de subida como visitante | Sin realizar. | Pendiente |
| Consulta de archivos mediante URL pública | Sin realizar. | Pendiente |
| Modificación y eliminación de archivos | Sin realizar. | Pendiente |

Se verificó la configuración de la infraestructura de almacenamiento.

Las pruebas funcionales mediante clientes autenticados deberán realizarse posteriormente.

## 7. Verificación de Supabase Realtime

Archivo correspondiente: supabase/migrations/005_realtime.sql.

Se habilitó la sincronización en tiempo real para las tablas places y events.

El objetivo es permitir que las aplicaciones puedan recibir los cambios realizados desde el panel administrativo.

### 7.1. Consulta de verificación

```sql
select
    pubname,
    schemaname,
    tablename
from pg_publication_tables
where pubname = 'supabase_realtime'
and schemaname = 'public'
order by tablename;
```

### 7.2. Resultados obtenidos

| Publicación | Esquema | Tabla |
|---|---|---|
| supabase_realtime | public | events |
| supabase_realtime | public | places |

Se confirmó que ambas tablas se encuentran habilitadas dentro de la publicación supabase_realtime.

### 7.3. Pruebas pendientes

- Crear una suscripción desde un cliente autenticado.
- Comprobar la recepción de cambios al registrar un lugar.
- Comprobar la recepción de cambios al modificar un lugar.
- Verificar el comportamiento al desactivar un lugar.
- Comprobar la actualización de eventos.
- Verificar el funcionamiento de las suscripciones considerando las políticas RLS.

La configuración de Realtime se encuentra implementada, pero todavía no se ha comprobado la comunicación entre dos aplicaciones externas.

## 8. Verificación de la clasificación de lugares

Archivo correspondiente: supabase/migrations/006_places_location.sql.

Se amplió la tabla places para incorporar información relacionada con la ubicación lógica de cada instalación.

Se agregaron los siguientes campos:

| Campo | Tipo | Función |
|---|---|---|
| zone | text | Zona general del campus. |
| building | text | Edificio al que pertenece el lugar. |
| floor | integer | Planta del edificio. |

También se incorporaron restricciones para controlar los valores permitidos en los campos zone y floor, así como índices para facilitar las consultas por ubicación.

### 8.1. Valores establecidos

Zonas:

- exterior.
- edificio_principal.
- patio_maniobras.

Plantas:

- 0: planta baja.
- 1: planta alta.
- NULL: lugar sin planta asignada.

Se verificó la disponibilidad de estos campos mediante la inserción y consulta del catálogo inicial.

Todavía queda pendiente realizar pruebas específicas con valores inválidos para comprobar individualmente las restricciones.

## 9. Verificación del catálogo inicial

Archivo correspondiente: supabase/seed.sql.

Se registraron 21 lugares correspondientes a las instalaciones del campus UPIIT.

La información fue proporcionada por integrantes del equipo y organizada de acuerdo con las zonas y plantas del campus.

### 9.1. Consulta de verificación

```sql
select
    zone,
    floor,
    count(*) as total_places
from public.places
group by zone, floor
order by zone, floor;
```

### 9.2. Resultados obtenidos

| Zona | Planta | Cantidad de lugares |
|---|---|---|
| edificio_principal | 0 | 7 |
| edificio_principal | 1 | 6 |
| exterior | NULL | 3 |
| patio_maniobras | NULL | 5 |
| Total | | 21 |

Los resultados coinciden con la distribución establecida para el catálogo inicial.

### 9.3. Observaciones

Los lugares cuentan con información básica, incluyendo nombre, descripción preliminar, categoría, zona, edificio, planta e identificador QR, según corresponda.

No se registraron coordenadas físicas inventadas ni modelos 3D o fotografías ficticias.

La información multimedia y las posiciones dentro del mapa deberán ser completadas por los equipos correspondientes.

No se insertaron eventos ficticios dentro del catálogo inicial.

Los salones y los salones de fondo se registraron como grupos de instalaciones, debido a que todavía no se han definido sus identificadores individuales.

## 10. Verificación de variables de entorno

Archivos correspondientes:

- .env.example
- .env
- .gitignore

Se preparó una plantilla de configuración para establecer la conexión con Supabase.

El archivo .env.example contiene las siguientes variables:

```env
SUPABASE_URL=https://TU_PROYECTO.supabase.co
SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

Se creó una copia local denominada .env para almacenar los valores correspondientes al proyecto compartido.

### 10.1. Verificación de archivos ignorados

Se ejecutó el siguiente comando desde la terminal:

```bash
git check-ignore -v .env
```

Resultado obtenido:

```text
.gitignore:2:.env       .env
```

También se ejecutó:

```bash
git status --short
```

Resultado obtenido:

```text
?? .env.example
?? .gitignore
?? docs/
?? supabase/
```

El archivo .env no apareció entre los archivos pendientes de seguimiento, lo que confirma que se encuentra excluido mediante .gitignore.

### 10.2. Resultados

| Verificación | Estado |
|---|---|
| Creación de .env.example | Correcto |
| Creación del archivo local .env | Correcto |
| Exclusión de .env mediante .gitignore | Correcto |
| Disponibilidad de .env.example para Git | Correcto |
| Validación de conexión utilizando las variables | Pendiente |

La verificación realizada confirma la configuración de los archivos locales, pero no comprueba todavía la conexión efectiva con Supabase.

## 11. Resumen general de resultados

| Componente | Resultado obtenido | Estado |
|---|---|---|
| Modelo relacional | Cinco tablas creadas. | Verificado |
| Autenticación | Creación automática de perfiles. | Verificado |
| Roles | Visitante y administrador disponibles. | Verificado |
| Seguridad RLS | 14 políticas creadas. | Verificado |
| Pruebas iniciales de seguridad | Siete de siete pruebas correctas. | Verificado |
| Storage | Dos buckets configurados. | Verificado |
| Seguridad de Storage | Cuatro políticas creadas. | Configurado |
| Realtime | Dos tablas habilitadas. | Configurado |
| Clasificación de lugares | Campos de ubicación disponibles. | Verificado |
| Catálogo inicial | 21 lugares registrados. | Verificado |
| Variables de entorno | Archivo local excluido de Git. | Verificado |
| Autenticación desde clientes externos | Sin realizar. | Pendiente |
| Pruebas funcionales de Storage | Sin realizar. | Pendiente |
| Pruebas funcionales de Realtime | Sin realizar. | Pendiente |
| Pruebas adicionales de seguridad | Sin realizar. | Pendiente |
| Integración entre aplicaciones | Sin realizar. | Pendiente |

Se utiliza el estado Configurado cuando se ha comprobado la existencia de una configuración, pero todavía no se han realizado las pruebas funcionales correspondientes.

## 12. Pruebas pendientes para continuar el Sprint 1

Las siguientes actividades se proponen para continuar el desarrollo y validar la infraestructura implementada.

### 12.1. Autenticación

- Establecer conexión con Supabase desde un cliente externo.
- Registrar un usuario utilizando correo electrónico, contraseña y nombre.
- Verificar la generación automática del perfil.
- Comprobar el inicio y cierre de sesión.
- Recuperar el perfil del usuario autenticado.
- Identificar correctamente su rol.
- Comprobar el procedimiento de recuperación de contraseña.

### 12.2. Seguridad

- Verificar que un visitante no pueda consultar los favoritos de otro usuario.
- Comprobar la inserción y eliminación de favoritos propios.
- Verificar que no se puedan registrar favoritos duplicados.
- Comprobar que no se puedan agregar lugares inactivos como favoritos.
- Verificar que un visitante únicamente consulte su propio historial.
- Comprobar que el administrador pueda consultar el historial general.
- Verificar que no se puedan insertar visitas directamente desde clientes autenticados.
- Comprobar los permisos de creación, modificación y eliminación de eventos.
- Verificar que un visitante no pueda modificar lugares.
- Comprobar los permisos administrativos de modificación y eliminación de lugares.
- Validar el comportamiento de usuarios desactivados.
- Comprobar que los usuarios no autenticados no puedan acceder a las tablas públicas mediante la API.

### 12.3. Almacenamiento

- Subir una imagen utilizando una sesión administrativa.
- Subir un modelo GLB utilizando una sesión administrativa.
- Comprobar que un visitante no pueda subir archivos.
- Verificar las restricciones de tamaño.
- Verificar las restricciones de tipos MIME.
- Recuperar las URLs públicas de los archivos.
- Comprobar la modificación y eliminación de archivos como administrador.
- Verificar que un visitante no pueda modificar ni eliminar archivos.

### 12.4. Realtime

- Implementar una suscripción de prueba.
- Registrar o modificar un lugar desde una sesión administrativa.
- Verificar que otro cliente autenticado reciba el cambio.
- Comprobar la actualización de eventos.
- Verificar el comportamiento cuando un lugar se desactiva o elimina.

### 12.5. Integridad del modelo relacional

- Comprobar que no se puedan registrar códigos QR duplicados.
- Verificar las restricciones de coordenadas geográficas.
- Verificar las restricciones de coordenadas normalizadas.
- Comprobar que no se permitan zonas o plantas inválidas.
- Verificar que la fecha de finalización de un evento no sea anterior a su inicio.
- Comprobar las restricciones de las llaves foráneas.
- Verificar la actualización automática del campo updated_at.

## 13. Continuidad del trabajo

Juan de Dios realizó la configuración inicial del proyecto, la implementación de los scripts SQL y las verificaciones documentadas en las secciones anteriores.

Se propone que Joel continúe con las pruebas de integración externa, la validación de los permisos restantes y la revisión general del backend.

Los resultados de las nuevas pruebas deberán agregarse a este documento conforme se realicen.

No se deberán marcar como correctas las pruebas que todavía no hayan sido ejecutadas.

Cualquier modificación estructural a la base de datos deberá quedar respaldada mediante un archivo SQL dentro del repositorio.

## 14. Conclusiones

Las pruebas realizadas permitieron comprobar la creación del modelo relacional, la generación automática de perfiles, la asignación de roles y el funcionamiento de las restricciones principales de seguridad.

También se verificó la configuración de los servicios de almacenamiento y sincronización en tiempo real, además del registro de 21 lugares correspondientes a las instalaciones del campus UPIIT.

Los resultados obtenidos son satisfactorios para la etapa inicial del Sprint 1.

La infraestructura se encuentra implementada y disponible para continuar con las pruebas funcionales y el desarrollo de los siguientes sprints.

La validación completa del backend requerirá comprobar la conexión desde clientes externos, las operaciones de almacenamiento, la recepción de cambios en tiempo real y los permisos específicos que todavía se encuentran pendientes.


## 15. Validación funcional del backend desde clientes externos

Como continuación de las actividades realizadas por Juan de Dios, Joel llevó a cabo las pruebas funcionales del backend el 2 de diciembre de 2026, con el objetivo de verificar el funcionamiento de los servicios de Supabase desde un cliente externo.

Para realizar estas comprobaciones se desarrollaron ocho scripts en Python, utilizando el SDK de Supabase. Las pruebas se ejecutaron desde PowerShell en Windows, mediante un entorno virtual independiente.

### 15.1. Entorno de pruebas

| Herramienta | Versión |
|---|---|
| Sistema operativo | Windows |
| Terminal | PowerShell |
| Git | 2.54.0 |
| Python | 3.12.3 |
| Pip | 24.0 al iniciar la configuración |
| Supabase Python SDK | 2.34.1 |
| Python-dotenv | 1.2.4 |

Las variables de conexión se almacenaron en un archivo .env local, excluido del repositorio mediante el archivo .gitignore. Las contraseñas se solicitaron durante la ejecución de los programas, evitando incorporarlas directamente en el código fuente.

### 15.2. Conexión externa y autenticación

Archivo: tests/01_conexion.py

Se realizaron dos ejecuciones utilizando las cuentas de visitante y administrador previamente configuradas.

En ambos casos se estableció correctamente la conexión con Supabase, se inició sesión, se recuperó el perfil correspondiente y se identificó el rol asignado al usuario.

También se comprobó que ambos usuarios activos pudieran consultar los 21 lugares registrados en el catálogo del campus y cerrar sesión correctamente.

Resultado: satisfactorio para ambas cuentas.

### 15.3. Seguridad y permisos

Archivo: tests/02_seguridad.py

Se realizaron nueve comprobaciones relacionadas con las políticas de seguridad y los permisos asignados a cada rol.

| Comprobación | Resultado |
|---|---|
| Consulta del perfil propio del visitante | Correcto |
| Restricción de consulta de perfiles ajenos | Correcto |
| Bloqueo de modificación del rol del visitante | Correcto |
| Bloqueo de creación de lugares por el visitante | Correcto |
| Consulta administrativa de perfiles | Correcto |
| Creación de lugares por el administrador | Correcto |
| Actualización de lugares por el administrador | Correcto |
| Bloqueo de modificación directa del rol administrativo | Correcto |
| Eliminación del registro temporal | Correcto |

Resultado: 9 de 9 comprobaciones exitosas.

Las operaciones no autorizadas fueron rechazadas mediante el código 42501 de PostgreSQL.

### 15.4. Favoritos, eventos e historial

Archivo: tests/03_funcionalidades.py

Se verificaron las operaciones de inserción, consulta y eliminación de favoritos propios, así como las restricciones para acceder a favoritos pertenecientes a otros usuarios.

También se comprobó el acceso a las tablas de eventos e historial de visitas mediante sesiones autenticadas.

La solicitud de inserción directa en la tabla de visitas fue rechazada mediante el código 42501.

Los registros temporales de favoritos se eliminaron al finalizar la ejecución.

Resultado: 14 de 14 comprobaciones ejecutadas exitosamente.

Durante esta prueba las tablas de eventos e historial no contenían registros. Por esta razón, las restricciones de visibilidad correspondientes se comprobaron posteriormente mediante pruebas complementarias.

### 15.5. Integridad de datos y acceso anónimo

Archivo: tests/04_integridad.py

Se comprobaron las restricciones implementadas en el modelo relacional, utilizando registros temporales.

Las comprobaciones incluyeron:

- Visibilidad de lugares activos e inactivos.
- Restricción de códigos QR duplicados.
- Validación de latitud y longitud.
- Validación de coordenadas normalizadas.
- Validación de zonas y plantas del edificio.
- Creación y actualización de eventos por administradores.
- Visibilidad de eventos activos e inactivos.
- Restricciones de fechas de los eventos.
- Validación de referencias mediante llaves foráneas.
- Bloqueo del acceso anónimo a las cinco tablas principales.

| Código PostgreSQL | Restricción comprobada |
|---|---|
| 42501 | Permisos insuficientes |
| 23505 | Restricción de unicidad |
| 23514 | Restricción CHECK |
| 23503 | Restricción de llave foránea |

Resultado: 27 de 27 comprobaciones exitosas.

Al finalizar, se eliminaron los lugares y eventos temporales y se verificó que el catálogo conservara sus 21 lugares activos originales.

### 15.6. Registro y estado de usuarios

Archivo: tests/05_usuarios.py

Se registró una cuenta temporal mediante correo electrónico y contraseña. Se comprobó la recepción y confirmación del correo, así como el inicio de sesión posterior.

Las pruebas permitieron verificar la creación automática del perfil, la recuperación del nombre proporcionado durante el registro, la asignación predeterminada del rol visitor y la activación inicial del usuario.

Posteriormente se modificó el nombre del perfil y se comprobó el acceso al catálogo.

Mediante el SQL Editor de Supabase se desactivó temporalmente el perfil para comprobar las restricciones correspondientes. Finalmente, se reactivó la cuenta y se verificó la recuperación del acceso al catálogo.

Resultado: 17 de 17 comprobaciones exitosas.

La desactivación del perfil restringe el acceso a los datos mediante las políticas RLS, pero no equivale necesariamente al bloqueo de la autenticación en Supabase Auth.

Asimismo, las consultas sobre tablas vacías no constituyen por sí solas una demostración completa de sus restricciones de visibilidad.

### 15.7. Pruebas funcionales de Storage

Archivo: tests/06_storage.py

Se realizaron pruebas funcionales sobre los buckets place-images y place-models.

Para evitar utilizar archivos externos, el programa generó una imagen PNG y un archivo GLB mínimo como datos de prueba.

| Operación | place-images | place-models |
|---|---|---|
| Subida administrativa | Correcto | Correcto |
| Consulta de archivos por visitantes | Correcto | Correcto |
| Descarga de archivos | Correcto | Correcto |
| Acceso mediante URL pública | Correcto | Correcto |
| Bloqueo de subida por visitantes | Correcto | Correcto |
| Bloqueo de actualización por visitantes | Correcto | Correcto |
| Bloqueo de eliminación por visitantes | Correcto | Correcto |
| Actualización administrativa | Correcto | Correcto |
| Eliminación administrativa | Correcto | Correcto |
| Limpieza de archivos temporales | Correcto | Correcto |

Resultado: 20 de 20 comprobaciones exitosas.

Las operaciones de escritura no autorizadas fueron rechazadas mediante respuestas HTTP 403.

Se comprobó que las URLs públicas permiten descargar los archivos sin autenticación, conforme a la configuración establecida para ambos buckets.

Los archivos temporales fueron eliminados después de las pruebas.

Esta ejecución no incluyó pruebas específicas de los límites máximos de almacenamiento, el rechazo de tipos MIME no permitidos ni la representación visual de modelos tridimensionales.

### 15.8. Pruebas funcionales de Realtime

Archivo: tests/07_realtime.py

Se utilizaron dos clientes independientes de Supabase para simular la comunicación entre un panel administrativo y una aplicación móvil.

El cliente administrador realizó operaciones de inserción y actualización, mientras que el cliente visitante permaneció suscrito a los cambios de PostgreSQL.

| Comprobación | Resultado |
|---|---|
| Conexión al canal Realtime | Correcto |
| Recepción de INSERT en places | Correcto |
| Recepción de UPDATE en places | Correcto |
| Recepción de INSERT en events | Correcto |
| Recepción de UPDATE en events | Correcto |
| Eliminación de la suscripción | Correcto |
| Eliminación del evento temporal | Correcto |
| Eliminación del lugar temporal | Correcto |
| Conservación del catálogo original | Correcto |

Resultado: 9 de 9 comprobaciones exitosas.

Se confirmó que un cliente autenticado puede recibir automáticamente las notificaciones de inserción y actualización realizadas por otro cliente.

Este resultado proporciona una base funcional para la sincronización del contenido entre el panel web y la aplicación móvil.

### 15.9. Privacidad del historial de visitas

Se realizó una prueba complementaria desde el SQL Editor de Supabase.

Se insertaron temporalmente dos registros de visitas pertenecientes a usuarios diferentes. Posteriormente se simularon sesiones autenticadas con los roles de visitante y administrador.

Se comprobó que el visitante únicamente pudiera consultar sus propias visitas y que el administrador pudiera consultar los registros de ambos usuarios.

La prueba se ejecutó dentro de una transacción y finalizó mediante rollback, evitando incorporar estadísticas ficticias al historial.

Resultado: satisfactorio.

La implementación de un mecanismo controlado para registrar visitas desde aplicaciones externas corresponde al Sprint 3.

### 15.10. Recuperación de contraseña

Archivo: tests/08_recuperacion.py

Se solicitó un correo de recuperación de contraseña para la cuenta temporal registrada durante las pruebas de autenticación.

La solicitud inicial fue aceptada y se recibió el correo correspondiente. Sin embargo, no se completó la extracción de los tokens del enlace de recuperación.

Los intentos posteriores fueron rechazados mediante el código over_email_send_rate_limit y el estado HTTP 429, debido al límite de envío de correos del servicio de autenticación.

Resultado: validación parcial.

Se verificó el envío del correo de recuperación. La actualización efectiva de la contraseña y el inicio de sesión con la nueva contraseña quedaron pendientes de comprobación.

No se realizaron modificaciones a la configuración de autenticación para evitar afectar el funcionamiento del proyecto compartido.

## 16. Resumen de resultados funcionales

| Script | Comprobaciones exitosas | Comprobaciones ejecutadas | Fallidas |
|---|---:|---:|---:|
| 02_seguridad.py | 9 | 9 | 0 |
| 03_funcionalidades.py | 14 | 14 | 0 |
| 04_integridad.py | 27 | 27 | 0 |
| 05_usuarios.py | 17 | 17 | 0 |
| 06_storage.py | 20 | 20 | 0 |
| 07_realtime.py | 9 | 9 | 0 |
| Total | 96 | 96 | 0 |

El total anterior corresponde exclusivamente a las comprobaciones contabilizadas por los scripts 02 al 07.

Adicionalmente, se realizaron satisfactoriamente las dos ejecuciones de conexión externa del script 01 y la prueba complementaria de privacidad del historial mediante SQL.

La prueba de recuperación de contraseña se reporta de manera independiente debido a que su validación fue parcial.

## 17. Estado actualizado del backend

| Componente | Estado |
|---|---|
| Modelo relacional | Verificado |
| Conexión externa | Verificada |
| Registro y confirmación de correo | Verificado |
| Inicio y cierre de sesión | Verificado |
| Generación automática de perfiles | Verificada |
| Roles de usuario | Verificados |
| Políticas principales de seguridad | Verificadas |
| Favoritos | Verificados en las operaciones probadas |
| Eventos | Verificados en las operaciones probadas |
| Privacidad del historial | Verificada mediante SQL |
| Integridad de datos | Verificada en las restricciones probadas |
| Catálogo de 21 lugares | Verificado |
| Storage | Validado funcionalmente |
| Realtime | Validado para inserciones y actualizaciones |
| Recuperación de contraseña | Validación parcial |
| Gestión administrativa de usuarios desde aplicaciones | Pendiente de implementación |
| Registro controlado de visitas | Sprint 3 |
| Integración completa entre aplicaciones | Siguientes sprints |

Esta sección actualiza los estados y actividades pendientes descritos en las secciones anteriores del documento, conservándolas como evidencia de la etapa inicial del desarrollo.

## 18. Actividades complementarias pendientes

Aunque las pruebas principales obtuvieron resultados satisfactorios, se identificaron las siguientes actividades que podrán realizarse durante la integración del proyecto:

- Completar la recuperación de contraseña.
- Comprobar el rechazo de favoritos duplicados.
- Comprobar la restricción de favoritos asociados a lugares inactivos.
- Verificar específicamente el bloqueo de actualización y eliminación de lugares y eventos por visitantes.
- Verificar los límites máximos de tamaño de los archivos y las restricciones de tipos MIME.
- Comprobar el comportamiento de Realtime ante la desactivación y eliminación de registros.
- Verificar específicamente la actualización automática del campo updated_at.
- Implementar un mecanismo seguro para la gestión administrativa de usuarios desde el panel web.
- Implementar el registro controlado de visitas durante el Sprint 3.
- Realizar pruebas de integración entre el panel web, la aplicación móvil y el módulo de realidad aumentada.

Estas actividades no se consideran verificadas mediante las pruebas realizadas hasta el momento.

## 19. Reproducción de las pruebas

Los scripts desarrollados se encuentran dentro del directorio tests del repositorio.

Para ejecutarlos se requiere Python, las dependencias indicadas en tests/requirements.txt y un archivo .env con las variables de conexión correspondientes al proyecto Supabase.

En Windows se puede preparar el entorno mediante los siguientes comandos:

```powershell
py -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r tests\requirements.txt
```

Posteriormente se puede ejecutar cada archivo de prueba de manera independiente. Por ejemplo:

```powershell
.\.venv\Scripts\python.exe tests\01_conexion.py
```

Las credenciales deberán solicitarse a los responsables del backend por un medio privado.

Las pruebas que generan registros o archivos temporales deberán ejecutarse de manera coordinada para evitar interferencias con otros integrantes del equipo.

## 20. Conclusiones de la validación funcional

Las pruebas realizadas permitieron comprobar el funcionamiento de la infraestructura implementada durante el Sprint 1 desde clientes externos.

Se obtuvieron 96 comprobaciones exitosas de las 96 contabilizadas en los scripts principales de seguridad, funcionalidades, integridad de datos, registro de usuarios, almacenamiento y sincronización en tiempo real.

Los resultados demostraron que la estructura desarrollada inicialmente por Juan de Dios funciona correctamente en las operaciones verificadas, por lo que no fue necesario modificar las migraciones SQL originales durante esta etapa.

Las pruebas desarrolladas por Joel permiten reproducir las comprobaciones y proporcionan una base para detectar posibles errores durante la integración de los siguientes sprints.

La infraestructura del backend se encuentra disponible para que los demás equipos continúen con el desarrollo del panel administrativo, el catálogo móvil, el sistema de códigos QR, el mapa y el módulo de realidad aumentada.

La validación completa del sistema dependerá de las pruebas complementarias pendientes y de la integración final de todos sus componentes.