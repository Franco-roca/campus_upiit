# Modelo de datos

Proyecto: Guía interactiva del campus UPIIT.

Sprint 1: Backend y autenticación.

Integrantes: Juan de Dios y Joel.

## 1. Introducción

La base de datos del proyecto se encuentra implementada en PostgreSQL mediante Supabase.

Se diseñó un modelo relacional que permite administrar usuarios, lugares del campus, favoritos, visitas y eventos. La información será compartida entre la aplicación móvil, el panel web administrativo y el módulo de realidad aumentada.

Los nombres de las tablas y campos se encuentran en inglés para mantener una nomenclatura uniforme durante el desarrollo.

## 2. Tablas del sistema

| Tabla | Descripción |
|---|---|
| auth.users | Usuarios registrados mediante Supabase Auth. |
| profiles | Información complementaria y roles de los usuarios. |
| places | Información de los lugares del campus. |
| favorites | Lugares favoritos de cada usuario. |
| visits | Registro e historial de visitas. |
| events | Eventos publicados dentro del campus. |

La tabla auth.users es administrada directamente por Supabase. Las cinco tablas restantes pertenecen al esquema public.

## 3. Tabla profiles

Almacena la información complementaria de los usuarios registrados.

El perfil se genera automáticamente cuando un usuario se registra mediante Supabase Auth.

| Campo | Tipo | Restricción | Descripción |
|---|---|---|---|
| id | uuid | PK, FK | Identificador asociado a auth.users. |
| name | text | NOT NULL | Nombre del usuario. |
| role | text | NOT NULL | Rol visitor o admin. |
| active | boolean | NOT NULL | Estado del usuario. |
| created_at | timestamptz | NOT NULL | Fecha de creación del perfil. |

Valores predeterminados:

- role: visitor.
- active: true.
- created_at: now().

El nombre será obtenido de los metadatos enviados durante el registro. Si no se proporciona un nombre válido, se asignará el valor Usuario.

Los usuarios no pueden modificar directamente su rol ni su estado.

## 4. Tabla places

Es la tabla principal del proyecto. Contiene la información necesaria para el catálogo, el mapa interactivo, los códigos QR y la realidad aumentada.

| Campo | Tipo | Restricción | Descripción |
|---|---|---|---|
| id | uuid | PK | Identificador único del lugar. |
| name | text | NOT NULL | Nombre del lugar. |
| description | text | NOT NULL | Descripción del lugar. |
| category | text | NOT NULL | Categoría del lugar. |
| image_url | text | NULL permitido | URL de la fotografía. |
| model_url | text | NULL permitido | URL del modelo 3D. |
| latitude | double precision | -90 a 90 | Latitud geográfica. |
| longitude | double precision | -180 a 180 | Longitud geográfica. |
| map_x | double precision | 0 a 1 | Posición horizontal en el plano. |
| map_y | double precision | 0 a 1 | Posición vertical en el plano. |
| qr_code | text | UNIQUE, NOT NULL | Identificador utilizado en el QR. |
| active | boolean | NOT NULL | Disponibilidad del lugar. |
| created_by | uuid | FK, NULL permitido | Usuario que registró el lugar. |
| created_at | timestamptz | NOT NULL | Fecha de creación. |
| updated_at | timestamptz | NOT NULL | Fecha de última modificación. |
| zone | text | NULL permitido | Zona general del campus. |
| building | text | NULL permitido | Edificio al que pertenece. |
| floor | integer | 0, 1 o NULL | Planta del edificio. |

El identificador id se genera automáticamente mediante gen_random_uuid().

El campo updated_at se actualiza automáticamente cuando se modifica un registro.

### 4.1. Categorías

Las categorías utilizadas en el catálogo inicial son:

| Valor | Descripción |
|---|---|
| estacionamiento | Espacios destinados a vehículos. |
| acceso | Entradas a las instalaciones. |
| area_comun | Espacios de uso común. |
| laboratorio | Laboratorios académicos. |
| sanitarios | Baños del campus. |
| administrativo | Áreas administrativas y docentes. |
| circulacion | Pasillos y zonas de circulación. |
| academico | Salones y espacios académicos. |

Estas categorías representan una convención del proyecto. Actualmente no existe una restricción SQL que limite el campo category exclusivamente a estos valores.

### 4.2. Zonas

El campo zone admite los siguientes valores:

| Valor | Descripción |
|---|---|
| exterior | Zona exterior del campus. |
| edificio_principal | Instalaciones del edificio principal. |
| patio_maniobras | Zona correspondiente al patio de maniobras. |

Los valores distintos a los anteriores no están permitidos por la restricción de la base de datos. También se permite NULL.

### 4.3. Plantas

| Valor de floor | Descripción |
|---|---|
| 0 | Planta baja. |
| 1 | Planta alta. |
| NULL | Lugar sin planta asignada. |

Para los lugares pertenecientes al edificio principal se utiliza el valor principal en el campo building.

### 4.4. Catálogo inicial

Se registraron 21 lugares correspondientes a las instalaciones del campus.

#### Zona exterior

| Lugar | Código QR |
|---|---|
| Estacionamiento | estacionamiento |
| Entrada principal | entrada-principal |
| Patio principal | patio-principal |

#### Edificio principal: planta baja

| Lugar | Código QR |
|---|---|
| Entrada del edificio | entrada-edificio |
| Lobby | lobby |
| Laboratorio de electrónica | lab-electronica |
| Laboratorio de física | lab-fisica |
| Laboratorio de química | lab-quimica |
| Laboratorio de biología | lab-biologia |
| Baños de planta baja | banos-pb |

#### Edificio principal: planta alta

| Lugar | Código QR |
|---|---|
| Ventanillas | ventanillas |
| Laboratorio de cómputo 1 | lab-computo-1 |
| Laboratorio de cómputo 2 | lab-computo-2 |
| Laboratorio de cómputo 3 | lab-computo-3 |
| Sala de maestros | sala-maestros |
| Baños de planta alta | banos-pa |

#### Zona del patio de maniobras

| Lugar | Código QR |
|---|---|
| Baños del patio de maniobras | banos-patio-maniobras |
| Patio de maniobras | patio-maniobras |
| Pasillo | pasillo |
| Salones | salones |
| Salones de fondo | salones-fondo |

### 4.5. Coordenadas del mapa

Los campos latitude y longitude permiten almacenar coordenadas geográficas.

Los campos map_x y map_y permiten representar la posición de un lugar dentro de un plano del campus mediante valores normalizados entre 0 y 1.

Se propone utilizar la esquina superior izquierda como origen del plano.

- map_x = 0: extremo izquierdo.
- map_x = 1: extremo derecho.
- map_y = 0: extremo superior.
- map_y = 1: extremo inferior.

Los valores deberán ser establecidos por el equipo encargado del mapa interactivo.

Actualmente no se han registrado coordenadas físicas, ya que deben corresponder a la distribución real de las instalaciones.

### 4.6. Códigos QR

El campo qr_code almacena un identificador único asociado a cada lugar.

Se propone utilizar directamente este identificador como contenido del código QR.

Por ejemplo, el código QR del laboratorio de cómputo 1 contendrá:

lab-computo-1

Al escanearlo, la aplicación deberá buscar el registro correspondiente en la tabla places.

Las imágenes de los códigos QR serán generadas por el equipo encargado de esta funcionalidad.

### 4.7. Fotografías y modelos 3D

Los archivos multimedia se almacenan en Supabase Storage.

El campo image_url contiene la dirección de la fotografía del lugar.

El campo model_url contiene la dirección del modelo 3D asociado.

Ambos campos permiten valores NULL mientras los archivos correspondientes no hayan sido cargados.

Las aplicaciones deberán contemplar estos casos para evitar errores al mostrar los recursos.

### 4.8. Eliminación de lugares

Se recomienda desactivar los lugares mediante active = false en lugar de eliminarlos permanentemente.

La eliminación de un lugar con visitas asociadas se encuentra restringida por una llave foránea.

Esto permite conservar la información histórica del proyecto.

## 5. Tabla favorites

Permite relacionar a los usuarios con sus lugares favoritos.

| Campo | Tipo | Restricción | Descripción |
|---|---|---|---|
| user_id | uuid | PK, FK | Identificador del usuario. |
| place_id | uuid | PK, FK | Identificador del lugar. |
| created_at | timestamptz | NOT NULL | Fecha en la que se agregó el favorito. |

La llave primaria está compuesta por user_id y place_id.

Esto evita que un usuario pueda agregar dos veces el mismo lugar a su lista de favoritos.

Cada usuario activo puede consultar, agregar y eliminar únicamente sus propios favoritos.

Para agregar un favorito, el lugar debe encontrarse activo.

## 6. Tabla visits

Almacena el historial de visitas realizadas por los usuarios.

| Campo | Tipo | Restricción | Descripción |
|---|---|---|---|
| id | uuid | PK | Identificador de la visita. |
| user_id | uuid | FK, NOT NULL | Usuario que realizó la visita. |
| place_id | uuid | FK, NOT NULL | Lugar visitado. |
| method | text | NOT NULL | Método mediante el cual se registró la visita. |
| visited_at | timestamptz | NOT NULL | Fecha y hora de la visita. |

Los métodos permitidos son:

- qr: visita registrada mediante un código QR.
- map: visita registrada mediante el mapa.
- ar: visita registrada mediante el módulo de realidad aumentada.

El valor predeterminado de method es qr.

Los visitantes activos únicamente pueden consultar sus propias visitas.

Los administradores activos pueden consultar todos los registros para obtener estadísticas.

La inserción directa de visitas desde clientes autenticados se encuentra restringida. El Sprint 3 deberá implementar una función o API autorizada que registre las visitas de forma controlada.

## 7. Tabla events

Almacena la información de los eventos publicados dentro del campus.

| Campo | Tipo | Restricción | Descripción |
|---|---|---|---|
| id | uuid | PK | Identificador del evento. |
| title | text | NOT NULL | Título del evento. |
| description | text | NOT NULL | Descripción del evento. |
| place_id | uuid | FK, NULL permitido | Lugar asociado al evento. |
| start_date | timestamptz | NOT NULL | Fecha de inicio. |
| end_date | timestamptz | NULL permitido | Fecha de finalización. |
| image_url | text | NULL permitido | URL de la imagen del evento. |
| active | boolean | NOT NULL | Estado del evento. |
| created_by | uuid | FK, NULL permitido | Usuario que registró el evento. |
| created_at | timestamptz | NOT NULL | Fecha de creación. |

La fecha de finalización no puede ser anterior a la fecha de inicio.

Los visitantes activos pueden consultar eventos activos.

Los administradores activos pueden consultar y administrar todos los eventos.

Esta tabla proporciona la información que utilizará el sistema de notificaciones.

La implementación del envío de notificaciones corresponde al equipo encargado de dicha funcionalidad.

## 8. Relaciones entre tablas

| Tabla de origen | Campo | Tabla relacionada | Campo relacionado |
|---|---|---|---|
| profiles | id | auth.users | id |
| places | created_by | profiles | id |
| favorites | user_id | profiles | id |
| favorites | place_id | places | id |
| visits | user_id | profiles | id |
| visits | place_id | places | id |
| events | place_id | places | id |
| events | created_by | profiles | id |

### Comportamiento al eliminar registros

- Al eliminar un usuario de auth.users, se elimina su perfil asociado.
- Al eliminar un perfil, se eliminan sus favoritos y visitas.
- Al eliminar un perfil, los campos created_by asociados quedan en NULL.
- Al eliminar un lugar, se eliminan sus registros de favoritos.
- Un lugar con visitas asociadas no puede eliminarse directamente.
- Al eliminar un lugar sin visitas, los eventos asociados conservan su información, pero su campo place_id queda en NULL.

## 9. Índices

Se implementaron índices para facilitar las consultas sobre las tablas.

| Índice | Campo o campos |
|---|---|
| idx_favorites_place | favorites.place_id |
| idx_visits_user | visits.user_id |
| idx_visits_place | visits.place_id |
| idx_visits_date | visits.visited_at |
| idx_events_place | events.place_id |
| idx_events_start_date | events.start_date |
| idx_places_zone | places.zone |
| idx_places_building_floor | places.building, places.floor |

Las llaves primarias y las restricciones UNIQUE también generan sus respectivos índices.

## 10. Consultas de ejemplo

### Consultar los lugares activos

```sql
select *
from public.places
where active = true
order by name;
```

### Consultar los lugares de planta baja

```sql
select id, name, category, qr_code
from public.places
where zone = 'edificio_principal'
and floor = 0
and active = true;
```

### Consultar los lugares de planta alta

```sql
select id, name, category, qr_code
from public.places
where zone = 'edificio_principal'
and floor = 1
and active = true;
```

### Consultar un lugar mediante su código QR

```sql
select *
from public.places
where qr_code = 'lab-computo-1'
and active = true;
```

### Consultar los lugares con modelos 3D

```sql
select id, name, model_url
from public.places
where model_url is not null
and active = true;
```

### Consultar los favoritos del usuario autenticado

```sql
select p.id, p.name, p.image_url
from public.favorites f
inner join public.places p
    on f.place_id = p.id
where f.user_id = auth.uid()
and p.active = true;
```

### Consultar el historial del usuario autenticado

```sql
select p.name, v.method, v.visited_at
from public.visits v
inner join public.places p
    on v.place_id = p.id
where v.user_id = auth.uid()
order by v.visited_at desc;
```

Si un lugar visitado se encuentra inactivo, las políticas de acceso a places pueden impedir que el visitante recupere su nombre mediante esta consulta.

### Consultar las estadísticas generales

```sql
select
    p.name,
    count(v.id) as total_visits
from public.places p
left join public.visits v
    on p.id = v.place_id
group by p.id, p.name
order by total_visits desc;
```

Esta consulta proporciona estadísticas generales cuando se ejecuta desde un contexto administrativo autorizado.

Las consultas que utilizan auth.uid() requieren una sesión autenticada. Su ejecución directa desde SQL Editor no representa automáticamente la sesión de un visitante.

## 11. Consideraciones para los siguientes equipos

- Utilizar los nombres de tablas y campos establecidos en este documento.
- No crear una base de datos independiente para cada aplicación.
- No almacenar contraseñas en tablas públicas.
- No utilizar claves privadas en aplicaciones cliente.
- Contemplar los campos que permiten valores NULL.
- Respetar los identificadores QR registrados.
- Utilizar los UUID para relacionar registros.
- Mantener las políticas RLS activadas.
- Coordinar cualquier modificación al modelo de datos con los responsables del backend.
- Guardar las modificaciones estructurales mediante nuevos archivos SQL.
