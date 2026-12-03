# Guía de integración del backend

Proyecto: Guía interactiva del campus UPIIT.

Sprint 1: Backend y autenticación.

Integrantes: Juan de Dios y Joel.

## 1. Introducción

El backend del proyecto fue desarrollado mediante Supabase con la finalidad de proporcionar una infraestructura compartida para la aplicación móvil, el panel web administrativo y el módulo de realidad aumentada.

Este documento describe los recursos disponibles, las instrucciones de conexión, las responsabilidades de cada equipo y los ejemplos de operaciones que podrán utilizar durante el desarrollo de los siguientes sprints.

Todos los equipos deberán trabajar con el mismo proyecto de Supabase para mantener la información centralizada.

## 2. Arquitectura general

El sistema se encuentra dividido en cuatro componentes:

| Componente | Responsabilidad |
|---|---|
| Backend | Base de datos, autenticación, seguridad, almacenamiento y sincronización. |
| Aplicación móvil | Consulta de lugares, mapa, favoritos, historial, eventos y códigos QR. |
| Panel web | Administración de lugares, usuarios, eventos, archivos y estadísticas. |
| Realidad aumentada | Visualización de contenido informativo y modelos 3D. |

Los tres componentes cliente deberán conectarse al backend compartido cuando necesiten consultar o modificar información.

No es necesario crear servidores o bases de datos independientes para cada componente.

## 3. Distribución de equipos

| Sprint | Integrantes | Responsabilidad |
|---|---|---|
| Sprint 1 | Juan de Dios y Joel | Backend y autenticación. |
| Sprint 2 | Zahir, Cris y Edna | Panel web y catálogo de la aplicación móvil. |
| Sprint 3 | Soriano y Franco | Códigos QR, mapa, historial y estadísticas. |
| Sprint 4 | Franz y Diego | Realidad aumentada, integración y presentación final. |

Cada equipo deberá desarrollar sus funcionalidades respetando la estructura de datos y las políticas de seguridad establecidas.

## 4. Recursos disponibles

El Sprint 1 proporciona los siguientes recursos:

- Proyecto compartido de Supabase.
- Base de datos PostgreSQL.
- Sistema de autenticación mediante correo electrónico y contraseña.
- Creación automática de perfiles.
- Roles visitor y admin.
- Cinco tablas principales.
- Llaves primarias y foráneas.
- Restricciones e índices.
- 14 políticas RLS para las tablas públicas.
- Dos buckets de almacenamiento.
- Cuatro políticas de seguridad para Storage.
- Realtime habilitado para places y events.
- Catálogo inicial de 21 lugares del campus.
- Campos de ubicación, coordenadas y códigos QR.
- Scripts SQL para reconstruir la infraestructura.
- Documentación del modelo de datos.
- Guía de autenticación.
- Registro de pruebas realizadas y pendientes.

La configuración inicial se encuentra implementada. Las pruebas funcionales desde aplicaciones externas todavía se encuentran pendientes.

## 5. Configuración inicial para todos los equipos

### 5.1. Repositorio

El repositorio compartido se encuentra disponible en:

https://github.com/Franco-roca/campus_upiit

Para descargarlo:

```bash
git clone https://github.com/Franco-roca/campus_upiit.git
cd campus_upiit
```

Si ya se cuenta con una copia local, no es necesario clonarlo nuevamente.

Actualizar las referencias remotas:

```bash
git fetch origin
```

### 5.2. Rama del backend

El código del Sprint 1 se desarrolla en la rama:

```text
sprint-1-backend-auth
```

Para consultar las ramas disponibles:

```bash
git branch -a
```

Para revisar el contenido de la rama del backend, en caso de no contar con una rama local:

```bash
git switch --track origin/sprint-1-backend-auth
```

Si la rama local ya existe:

```bash
git switch sprint-1-backend-auth
git pull
```

Estos comandos permiten consultar el trabajo una vez que la rama y sus cambios estén publicados en GitHub.

Los demás equipos deberán incorporar el backend a sus ramas mediante una integración acordada. Se recomienda utilizar main como base común después de aprobar el Pull Request del Sprint 1.

No se deberá trabajar directamente sobre la rama del Sprint 1 sin coordinación con sus responsables.

### 5.3. Variables de conexión

Cada equipo necesitará los siguientes valores:

```env
SUPABASE_URL=https://TU_PROYECTO.supabase.co
SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

Estos valores serán proporcionados por Juan de Dios o Joel.

En el repositorio se incluye el archivo .env.example como plantilla.

Para crear una configuración local:

```bash
cp .env.example .env
```

Posteriormente, se deberán sustituir los valores de ejemplo.

Cada tecnología puede requerir una configuración diferente para cargar las variables.

No se deberán utilizar claves secretas ni claves service_role dentro de las aplicaciones cliente.

### 5.4. Acceso a Supabase

No es necesario que todos los integrantes tengan acceso administrativo al Dashboard de Supabase.

Las aplicaciones podrán conectarse utilizando la URL del proyecto, la clave pública y una sesión de usuario autenticado.

Los responsables del backend administrarán las configuraciones internas del proyecto.

### 5.5. Conexión desde JavaScript

Para los ejemplos de este documento se utiliza Supabase JS versión 2.

Instalar la biblioteca:

```bash
npm install @supabase/supabase-js
```

Ejemplo de conexión para un proyecto web que utiliza Vite:

```javascript
import { createClient } from '@supabase/supabase-js';

export const supabase = createClient(
    import.meta.env.VITE_SUPABASE_URL,
    import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY
);
```

El archivo .env del proyecto web deberá contener:

```env
VITE_SUPABASE_URL=https://TU_PROYECTO.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

Los ejemplos siguientes suponen que el cliente supabase ya fue configurado y que existe una sesión autenticada cuando la operación lo requiere.

Para Android, Flutter, React Native u otras tecnologías, los equipos deberán adaptar las operaciones utilizando una biblioteca compatible.

No es obligatorio utilizar JavaScript en la aplicación móvil.

## 6. Autenticación compartida

Todos los usuarios nuevos reciben automáticamente el rol visitor.

Después del inicio de sesión, la aplicación deberá consultar la tabla profiles para recuperar el nombre, rol y estado del usuario.

| Rol | Acceso principal |
|---|---|
| visitor | Funcionalidades de consulta de la aplicación móvil. |
| admin | Funcionalidades administrativas del panel web. |

El campo active permite identificar si el usuario se encuentra habilitado para utilizar las funcionalidades protegidas.

Las instrucciones completas de autenticación se encuentran disponibles en:

[Guía de autenticación](autenticacion.md)

No se deberá implementar otro sistema de usuarios ni almacenar contraseñas en las tablas públicas.

## 7. Modelo de datos compartido

Las tablas disponibles son:

| Tabla | Función | Equipos principales |
|---|---|---|
| profiles | Perfiles y roles. | Todos |
| places | Lugares del campus. | Sprint 2, 3 y 4 |
| favorites | Lugares favoritos. | Sprint 2 |
| visits | Historial y estadísticas. | Sprint 3 |
| events | Eventos del campus. | Sprint 2 |

El diccionario completo de campos, tipos de datos y restricciones se encuentra disponible en:

[Modelo de datos](modelo-datos.md)

Los equipos deberán utilizar los nombres de campos establecidos.

Cualquier cambio estructural deberá acordarse con los responsables del backend.

## 8. Sprint 2: Panel web y aplicación móvil

Integrantes:

- Zahir.
- Cris.
- Edna.

### 8.1. Recursos proporcionados

El equipo recibe:

- Sistema de autenticación.
- Perfiles y roles.
- Tabla places.
- Tabla favorites.
- Tabla events.
- Catálogo de 21 lugares.
- Bucket place-images.
- Bucket place-models.
- Políticas de seguridad administrativas.
- Realtime para lugares y eventos.

### 8.2. Actividades correspondientes

El equipo deberá desarrollar:

- Interfaz de registro e inicio de sesión.
- Navegación principal de la aplicación móvil.
- Panel web administrativo.
- Validación del rol administrativo.
- CRUD de lugares.
- Administración de fotografías y modelos 3D.
- Consulta del catálogo desde la aplicación móvil.
- Pantalla de información de cada lugar.
- Sistema de favoritos.
- Administración y consulta de eventos.
- Gestión de usuarios.
- Notificaciones de eventos.
- Suscripciones para actualizar el catálogo en tiempo real.

La gestión administrativa del estado o rol de los usuarios deberá coordinarse con el Sprint 1, ya que actualmente no existe una función pública autorizada para realizar esas operaciones desde el panel.

### 8.3. Consultar el catálogo de lugares

```javascript
export async function getPlaces() {
    const { data, error } = await supabase
        .from('places')
        .select('*')
        .eq('active', true)
        .order('name');

    if (error) {
        throw error;
    }

    return data;
}
```

Esta consulta recupera los lugares activos que el usuario tiene permiso de consultar.

Actualmente existen 21 lugares registrados.

### 8.4. Consultar un lugar por identificador

```javascript
export async function getPlaceById(placeId) {
    const { data, error } = await supabase
        .from('places')
        .select('*')
        .eq('id', placeId)
        .single();

    if (error) {
        throw error;
    }

    return data;
}
```

El identificador placeId corresponde al UUID de un lugar.

### 8.5. Crear un lugar

Esta operación requiere una sesión administrativa activa.

```javascript
export async function createPlace(place) {
    const { data: authData, error: authError } =
        await supabase.auth.getUser();

    if (authError) {
        throw authError;
    }

    if (!authData.user) {
        throw new Error('Usuario no autenticado');
    }

    const { data, error } = await supabase
        .from('places')
        .insert({
            name: place.name,
            description: place.description,
            category: place.category,
            zone: place.zone,
            building: place.building ?? null,
            floor: place.floor ?? null,
            qr_code: place.qr_code,
            image_url: place.image_url ?? null,
            model_url: place.model_url ?? null,
            active: true,
            created_by: authData.user.id
        })
        .select()
        .single();

    if (error) {
        throw error;
    }

    return data;
}
```

Ejemplo de información que puede enviarse:

```javascript
const place = {
    name: 'Nuevo lugar de prueba',
    description: 'Descripción del lugar',
    category: 'academico',
    zone: 'edificio_principal',
    building: 'principal',
    floor: 0,
    qr_code: 'nuevo-lugar-prueba'
};
```

Este registro es únicamente un ejemplo de integración.

No deberá incorporarse al catálogo real sin autorización.

### 8.6. Modificar un lugar

```javascript
export async function updatePlace(placeId, changes) {
    const allowedFields = [
        'name',
        'description',
        'category',
        'zone',
        'building',
        'floor',
        'image_url',
        'model_url',
        'latitude',
        'longitude',
        'map_x',
        'map_y',
        'active'
    ];

    const validChanges = Object.fromEntries(
        Object.entries(changes).filter(
            ([key]) => allowedFields.includes(key)
        )
    );

    if (Object.keys(validChanges).length === 0) {
        throw new Error('No existen campos para actualizar');
    }

    const { data, error } = await supabase
        .from('places')
        .update(validChanges)
        .eq('id', placeId)
        .select()
        .single();

    if (error) {
        throw error;
    }

    return data;
}
```

La función evita modificar accidentalmente campos como id, created_by o qr_code desde este formulario.

El campo updated_at se actualizará automáticamente mediante un trigger.

Los códigos QR existentes no deberán modificarse sin coordinación con el Sprint 3.

### 8.7. Desactivar un lugar

Se recomienda desactivar los lugares en lugar de eliminarlos permanentemente.

```javascript
export async function deactivatePlace(placeId) {
    return updatePlace(placeId, {
        active: false
    });
}
```

Esto permite conservar los registros históricos.

Los lugares inactivos dejarán de estar disponibles para los visitantes mediante las consultas normales del catálogo.

### 8.8. Eliminación permanente

Cuando sea necesario eliminar definitivamente un lugar, un administrador podrá utilizar:

```javascript
const { error } = await supabase
    .from('places')
    .delete()
    .eq('id', placeId);

if (error) {
    throw error;
}
```

La base de datos impedirá eliminar lugares que tengan visitas asociadas.

Esta operación deberá utilizarse únicamente cuando corresponda.

### 8.9. Agregar favoritos

```javascript
export async function addFavorite(placeId) {
    const { data, error: authError } =
        await supabase.auth.getUser();

    if (authError) {
        throw authError;
    }

    if (!data.user) {
        throw new Error('Usuario no autenticado');
    }

    const { error } = await supabase
        .from('favorites')
        .insert({
            user_id: data.user.id,
            place_id: placeId
        });

    if (error) {
        throw error;
    }
}
```

Cada usuario únicamente puede registrar sus propios favoritos.

La base de datos evita que un mismo usuario agregue dos veces el mismo lugar.

### 8.10. Consultar favoritos

```javascript
export async function getFavorites() {
    const { data, error } = await supabase
        .from('favorites')
        .select(`
            place_id,
            created_at,
            places (
                id,
                name,
                description,
                image_url
            )
        `)
        .order('created_at', {
            ascending: false
        });

    if (error) {
        throw error;
    }

    return data.filter(item => item.places !== null);
}
```

Las políticas RLS se encargan de restringir los resultados a los favoritos del usuario autenticado.

Los lugares inactivos pueden no estar disponibles en la relación places.

### 8.11. Eliminar favoritos

```javascript
export async function removeFavorite(placeId) {
    const { data, error: authError } =
        await supabase.auth.getUser();

    if (authError) {
        throw authError;
    }

    if (!data.user) {
        throw new Error('Usuario no autenticado');
    }

    const { error } = await supabase
        .from('favorites')
        .delete()
        .eq('user_id', data.user.id)
        .eq('place_id', placeId);

    if (error) {
        throw error;
    }
}
```

### 8.12. Consultar eventos próximos

```javascript
export async function getUpcomingEvents() {
    const { data, error } = await supabase
        .from('events')
        .select('*')
        .eq('active', true)
        .gte('start_date', new Date().toISOString())
        .order('start_date');

    if (error) {
        throw error;
    }

    return data;
}
```

La tabla events se encuentra disponible, pero todavía no contiene eventos iniciales proporcionados por el equipo.

### 8.13. Registrar eventos

Los administradores activos pueden registrar eventos.

```javascript
export async function createEvent(event) {
    const { data: authData, error: authError } =
        await supabase.auth.getUser();

    if (authError) {
        throw authError;
    }

    if (!authData.user) {
        throw new Error('Usuario no autenticado');
    }

    const { data, error } = await supabase
        .from('events')
        .insert({
            title: event.title,
            description: event.description,
            place_id: event.place_id ?? null,
            start_date: event.start_date,
            end_date: event.end_date ?? null,
            image_url: event.image_url ?? null,
            active: true,
            created_by: authData.user.id
        })
        .select()
        .single();

    if (error) {
        throw error;
    }

    return data;
}
```

Las fechas deberán enviarse en un formato compatible con ISO 8601.

La fecha de finalización no puede ser anterior a la fecha de inicio.

### 8.14. Notificaciones

El backend proporciona la tabla events y su configuración Realtime.

Sin embargo, Realtime no sustituye un sistema de notificaciones push cuando la aplicación se encuentra cerrada.

El equipo deberá implementar las notificaciones utilizando una tecnología compatible con la plataforma móvil.

Una posible alternativa es Firebase Cloud Messaging.

La integración de notificaciones push todavía no se encuentra implementada.

### 8.15. Entregables del Sprint 2

- Panel web administrativo funcional.
- Registro e inicio de sesión desde las aplicaciones.
- CRUD de lugares.
- Carga de fotografías y modelos.
- Catálogo móvil conectado a Supabase.
- Consulta de información de los lugares.
- Sistema de favoritos.
- Administración de eventos.
- Notificaciones.
- Actualización del catálogo mediante Realtime.
- Gestión de usuarios, coordinada con el Sprint 1.
- Documentación de implementación y pruebas.

## 9. Sprint 3: Códigos QR, mapa y estadísticas

Integrantes:

- Soriano.
- Franco.

### 9.1. Recursos proporcionados

El equipo recibe:

- Tabla places.
- Catálogo inicial de 21 lugares.
- Campo qr_code con identificadores únicos.
- Clasificación por zona, edificio y planta.
- Campos latitude y longitude.
- Campos map_x y map_y.
- Tabla visits.
- Relaciones entre usuarios y lugares.
- Políticas de consulta del historial.
- Acceso administrativo a registros de visitas.

### 9.2. Actividades correspondientes

El equipo deberá desarrollar:

- Plano o mapa interactivo del campus.
- Identificación de zonas y plantas.
- Ubicación real de los puntos de interés.
- Generación de códigos QR.
- Escaneo de códigos QR desde la aplicación móvil.
- Consulta del lugar identificado.
- Función o API para registrar visitas.
- Pantalla de historial.
- Estadísticas generales.
- Integración con el panel administrativo.
- Comunicación con el módulo de realidad aumentada.

### 9.3. Consultar lugares por zona

```javascript
export async function getPlacesByZone(zone) {
    const { data, error } = await supabase
        .from('places')
        .select('*')
        .eq('zone', zone)
        .eq('active', true)
        .order('name');

    if (error) {
        throw error;
    }

    return data;
}
```

Zonas disponibles:

- exterior.
- edificio_principal.
- patio_maniobras.

### 9.4. Consultar lugares por planta

```javascript
export async function getPlacesByFloor(floor) {
    const { data, error } = await supabase
        .from('places')
        .select('*')
        .eq('zone', 'edificio_principal')
        .eq('floor', floor)
        .eq('active', true)
        .order('name');

    if (error) {
        throw error;
    }

    return data;
}
```

Valores correspondientes:

- 0: planta baja.
- 1: planta alta.

### 9.5. Implementación del mapa

La tabla places proporciona dos alternativas para representar la ubicación de un lugar.

| Campo | Función |
|---|---|
| latitude | Latitud geográfica. |
| longitude | Longitud geográfica. |
| map_x | Posición horizontal dentro de un plano. |
| map_y | Posición vertical dentro de un plano. |

Se propone utilizar un plano interactivo del campus, debido a que permite representar las plantas del edificio y los espacios interiores.

Las coordenadas map_x y map_y admiten valores entre 0 y 1.

La convención propuesta utiliza la esquina superior izquierda como origen.

```text
map_x = 0       Extremo izquierdo
map_x = 1       Extremo derecho
map_y = 0       Extremo superior
map_y = 1       Extremo inferior
```

Para calcular una posición dentro de la imagen:

```javascript
const positionX = place.map_x * imageWidth;
const positionY = place.map_y * imageHeight;
```

Las dimensiones utilizadas deben corresponder al área real en la que se dibuja el plano, considerando su escalado y posibles márgenes.

Los valores todavía no se encuentran registrados.

El equipo deberá obtener las ubicaciones reales y actualizar los registros mediante una sesión administrativa.

### 9.6. Actualizar coordenadas

```javascript
export async function updateMapPosition(
    placeId,
    mapX,
    mapY
) {
    const { data, error } = await supabase
        .from('places')
        .update({
            map_x: mapX,
            map_y: mapY
        })
        .eq('id', placeId)
        .select('id, name, map_x, map_y')
        .single();

    if (error) {
        throw error;
    }

    return data;
}
```

Esta operación requiere permisos administrativos.

Los valores deberán corresponder al plano utilizado.

### 9.7. Contenido de los códigos QR

Cada lugar cuenta con un identificador único en el campo qr_code.

Se propone utilizar directamente dicho identificador como contenido del código QR.

Ejemplos:

| Lugar | Contenido del QR |
|---|---|
| Estacionamiento | estacionamiento |
| Entrada principal | entrada-principal |
| Lobby | lobby |
| Laboratorio de electrónica | lab-electronica |
| Laboratorio de cómputo 1 | lab-computo-1 |
| Laboratorio de cómputo 2 | lab-computo-2 |
| Laboratorio de cómputo 3 | lab-computo-3 |
| Patio de maniobras | patio-maniobras |

El catálogo completo se encuentra en modelo-datos.md.

Los códigos QR deberán generarse utilizando los identificadores ya establecidos.

No es necesario crear otra tabla para almacenar los códigos QR.

La convención definitiva deberá acordarse con el Sprint 4 para que ambos módulos interpreten correctamente el contenido escaneado.

### 9.8. Buscar un lugar mediante QR

```javascript
export async function getPlaceByQR(qrContent) {
    const { data, error } = await supabase
        .from('places')
        .select('*')
        .eq('qr_code', qrContent.trim())
        .eq('active', true)
        .maybeSingle();

    if (error) {
        throw error;
    }

    if (!data) {
        throw new Error(
            'Código QR no reconocido o lugar no disponible'
        );
    }

    return data;
}
```

Después de recuperar el lugar, la aplicación podrá mostrar:

- Nombre.
- Descripción.
- Fotografía.
- Ubicación.
- Modelo 3D, cuando se encuentre disponible.

### 9.9. Registro de visitas

La tabla visits contiene los siguientes campos:

| Campo | Función |
|---|---|
| id | Identificador de la visita. |
| user_id | Usuario que realizó la visita. |
| place_id | Lugar visitado. |
| method | Método de registro. |
| visited_at | Fecha y hora. |

Los métodos permitidos son:

- qr.
- map.
- ar.

La inserción directa de visitas desde los clientes autenticados se encuentra restringida intencionalmente.

El Sprint 3 deberá implementar una función PostgreSQL mediante RPC, una Supabase Edge Function o una API autorizada para registrar las visitas.

La función deberá:

1. Verificar que exista un usuario autenticado.
2. Obtener el identificador del usuario desde su sesión.
3. Comprobar que el perfil se encuentre activo.
4. Verificar que el lugar exista y se encuentre activo.
5. Validar el método de registro.
6. Insertar la visita con la fecha generada por el servidor.
7. Devolver el resultado de la operación.
8. Evitar registros repetidos provocados por lecturas accidentales del mismo código.

No deberá confiarse en un user_id enviado arbitrariamente desde la aplicación.

Tampoco se deberán utilizar claves privadas dentro del cliente para insertar visitas.

Se propone utilizar el nombre register_visit para la futura función.

Una posible interfaz de llamada sería:

```javascript
const { data, error } = await supabase.rpc(
    'register_visit',
    {
        p_place_id: placeId,
        p_method: 'qr'
    }
);

if (error) {
    throw error;
}
```

Este código es una propuesta de integración.

La función register_visit todavía no existe y deberá ser implementada por el Sprint 3 en coordinación con los responsables del backend.

El registro de un escaneo QR representa una interacción con el lugar, pero no garantiza por sí mismo la presencia física del visitante.

### 9.10. Consultar historial de visitas

```javascript
export async function getVisitHistory() {
    const { data: authData, error: authError } =
        await supabase.auth.getUser();

    if (authError) {
        throw authError;
    }

    if (!authData.user) {
        throw new Error('Usuario no autenticado');
    }

    const { data, error } = await supabase
        .from('visits')
        .select(`
            id,
            method,
            visited_at,
            places (
                id,
                name,
                image_url
            )
        `)
        .eq('user_id', authData.user.id)
        .order('visited_at', {
            ascending: false
        });

    if (error) {
        throw error;
    }

    return data;
}
```

Si un lugar se encuentra inactivo, la información relacionada puede no estar disponible para el visitante.

La interfaz deberá contemplar estos casos sin eliminar el registro histórico.

### 9.11. Estadísticas generales

El equipo deberá utilizar los registros de visits para calcular indicadores como:

- Número total de visitas.
- Lugares más visitados.
- Visitas por día.
- Visitas por zona.
- Visitas por método.
- Cantidad de usuarios visitantes.

Ejemplo de consulta SQL para obtener los lugares más visitados:

```sql
select
    p.id,
    p.name,
    count(v.id) as total_visits
from public.places p
left join public.visits v
    on p.id = v.place_id
group by p.id, p.name
order by total_visits desc;
```

Ejemplo de visitas por zona:

```sql
select
    p.zone,
    count(v.id) as total_visits
from public.visits v
inner join public.places p
    on v.place_id = p.id
group by p.zone
order by total_visits desc;
```

Estas consultas deberán ejecutarse mediante un contexto administrativo autorizado.

Para incorporarlas al panel web, se recomienda implementar funciones RPC que comprueben los permisos correspondientes.

Las funciones de estadísticas todavía no se encuentran implementadas.

### 9.12. Entregables del Sprint 3

- Plano interactivo del campus.
- Coordenadas reales de los lugares.
- Navegación entre zonas y plantas.
- Códigos QR correspondientes al catálogo.
- Escáner QR funcional.
- Consulta de lugares mediante QR.
- Función o API de registro de visitas.
- Historial de visitas.
- Estadísticas integradas al panel administrativo.
- Conexión con el módulo de realidad aumentada.
- Documentación y pruebas.

## 10. Sprint 4: Realidad aumentada

Integrantes:

- Franz.
- Diego.

### 10.1. Recursos proporcionados

El equipo recibe:

- Tabla places.
- Catálogo inicial del campus.
- Campo description.
- Campo image_url.
- Campo model_url.
- Campo qr_code.
- Bucket place-models.
- Bucket place-images.
- URLs públicas para archivos multimedia.
- Autenticación compartida.

### 10.2. Actividades correspondientes

El equipo deberá desarrollar:

- Selección de los lugares que tendrán contenido de realidad aumentada.
- Obtención o elaboración de modelos 3D.
- Preparación de archivos en formato GLB.
- Visualización de modelos 3D.
- Implementación de realidad aumentada.
- Integración con los códigos QR.
- Recuperación de información de los lugares.
- Manejo de lugares sin modelos disponibles.
- Pruebas de compatibilidad con dispositivos móviles.
- Integración y pulido del proyecto.
- Coordinación de la presentación final.

### 10.3. Tecnología propuesta

Se propone utilizar model-viewer como alternativa para implementar la visualización de modelos 3D y funciones de realidad aumentada mediante tecnologías web.

Esta tecnología permite cargar modelos compatibles y utilizar mecanismos de realidad aumentada disponibles en determinados dispositivos.

La elección definitiva deberá realizarse considerando la compatibilidad de la aplicación móvil y los dispositivos utilizados durante la demostración.

Mostrar un modelo 3D en pantalla no equivale necesariamente a utilizar realidad aumentada.

El equipo deberá comprobar el funcionamiento de la experiencia AR y su relación con los códigos QR del recorrido.

### 10.4. Consultar lugares con modelos 3D

```javascript
export async function getPlacesWithModels() {
    const { data, error } = await supabase
        .from('places')
        .select('id, name, description, model_url, qr_code')
        .not('model_url', 'is', null)
        .eq('active', true);

    if (error) {
        throw error;
    }

    return data;
}
```

Actualmente los lugares no cuentan con modelos 3D registrados.

Esta consulta devolverá información una vez que se hayan cargado los modelos y actualizado los registros.

### 10.5. Consultar información mediante QR

```javascript
export async function getARPlace(qrCode) {
    const { data, error } = await supabase
        .from('places')
        .select(`
            id,
            name,
            description,
            image_url,
            model_url,
            qr_code
        `)
        .eq('qr_code', qrCode)
        .eq('active', true)
        .maybeSingle();

    if (error) {
        throw error;
    }

    if (!data) {
        throw new Error('Lugar no disponible');
    }

    return data;
}
```

La aplicación deberá utilizar la información obtenida para mostrar el contenido correspondiente.

### 10.6. Visualización de un modelo

Ejemplo básico de una interfaz utilizando model-viewer:

```html
<model-viewer
    id="campus-model"
    alt="Modelo del campus UPIIT"
    camera-controls
    auto-rotate
    ar
    ar-modes="webxr scene-viewer quick-look"
    style="width: 100%; height: 400px;">
</model-viewer>
```

La biblioteca model-viewer deberá instalarse o importarse previamente.

Una vez recuperado el lugar, puede asignarse la dirección del modelo:

```javascript
const viewer = document.getElementById('campus-model');

if (place.model_url) {
    viewer.src = place.model_url;
    viewer.hidden = false;
} else {
    viewer.hidden = true;
}
```

La disponibilidad de la experiencia AR depende del dispositivo, navegador, formato del modelo y configuración de la página.

Para determinados dispositivos iOS puede ser necesario preparar un archivo USDZ compatible con Quick Look.

La implementación deberá realizarse utilizando un entorno seguro HTTPS cuando la tecnología empleada lo requiera.

### 10.7. Lugares sin modelo 3D

No todos los lugares del catálogo necesitan contar inicialmente con un modelo.

Cuando model_url sea NULL, el módulo deberá mostrar una alternativa informativa, como:

- Nombre del lugar.
- Descripción.
- Fotografía.
- Información complementaria.

Si se utiliza una ficha como contenido AR, deberá mostrarse mediante una experiencia de realidad aumentada real y no únicamente como una pantalla informativa convencional.

### 10.8. Integración con la aplicación móvil

Se proponen dos alternativas:

Alternativa 1:

- La aplicación móvil escanea el código QR.
- Consulta el lugar en Supabase.
- Recupera el modelo y la información.
- Envía al módulo AR los datos necesarios.
- El módulo visualiza el contenido.

Alternativa 2:

- La aplicación móvil identifica el código QR.
- Abre el módulo AR.
- El módulo utiliza su propia sesión autenticada.
- Consulta directamente el lugar en Supabase.

La primera alternativa puede simplificar la integración, debido a que las tablas públicas del proyecto requieren autenticación.

Los modelos almacenados en Storage cuentan con URLs públicas, por lo que pueden recuperarse sin una sesión adicional si ya se conoce su dirección.

No se deberán transmitir tokens de acceso mediante parámetros de URL.

La estrategia definitiva deberá acordarse con los equipos de la aplicación móvil y códigos QR.

### 10.9. Entregables del Sprint 4

- Modelos 3D disponibles.
- Módulo de visualización.
- Experiencia de realidad aumentada funcional.
- Integración con los lugares del catálogo.
- Integración con códigos QR.
- Manejo de lugares sin modelos.
- Pruebas en dispositivos compatibles.
- Demostración de funcionamiento integral.
- Documentación del módulo.
- Presentación final coordinada con los demás equipos.

## 11. Integración con Supabase Storage

Se encuentran disponibles los siguientes buckets:

| Bucket | Contenido | Límite por archivo |
|---|---|---|
| place-images | Fotografías de lugares y eventos. | 5 MB |
| place-models | Modelos 3D. | 20 MB |

Tipos MIME permitidos:

- image/jpeg.
- image/png.
- image/webp.
- model/gltf-binary.
- application/octet-stream.

Ambos buckets son públicos.

Las operaciones de escritura se encuentran restringidas mediante las políticas administrativas.

### 11.1. Organización propuesta de archivos

Se recomienda utilizar el UUID del lugar para organizar los archivos.

```text
place-images/
    UUID_DEL_LUGAR/
        UUID_DEL_ARCHIVO.jpg

place-models/
    UUID_DEL_LUGAR/
        UUID_DEL_ARCHIVO.glb
```

Para las imágenes de eventos se propone:

```text
place-images/
    events/
        UUID_DEL_EVENTO/
            UUID_DEL_ARCHIVO.jpg
```

Esta organización es una convención propuesta para evitar nombres duplicados y facilitar el mantenimiento.

### 11.2. Subir una fotografía

Ejemplo para una aplicación web:

```javascript
export async function uploadPlaceImage(placeId, file) {
    const allowedTypes = {
        'image/jpeg': 'jpg',
        'image/png': 'png',
        'image/webp': 'webp'
    };

    const extension = allowedTypes[file.type];

    if (!extension) {
        throw new Error('Formato de imagen no permitido');
    }

    if (file.size > 5 * 1024 * 1024) {
        throw new Error('La imagen supera el tamaño permitido');
    }

    const path =
        `${placeId}/${crypto.randomUUID()}.${extension}`;

    const { data, error } = await supabase.storage
        .from('place-images')
        .upload(path, file, {
            contentType: file.type,
            upsert: false
        });

    if (error) {
        throw error;
    }

    const { data: publicData } = supabase.storage
        .from('place-images')
        .getPublicUrl(data.path);

    return {
        path: data.path,
        url: publicData.publicUrl
    };
}
```

La función requiere una sesión administrativa.

### 11.3. Asociar una fotografía con un lugar

Después de subir el archivo, deberá actualizarse el campo image_url.

```javascript
const image = await uploadPlaceImage(placeId, file);

const { data, error } = await supabase
    .from('places')
    .update({
        image_url: image.url
    })
    .eq('id', placeId)
    .select()
    .single();

if (error) {
    throw error;
}
```

La subida del archivo y la actualización de la tabla son operaciones independientes.

Si la actualización de la tabla falla después de subir el archivo, la aplicación deberá manejar el error y eliminar el archivo que quedó sin asociar, cuando corresponda.

### 11.4. Subir un modelo 3D

```javascript
export async function uploadPlaceModel(placeId, file) {
    if (!file.name.toLowerCase().endsWith('.glb')) {
        throw new Error('El modelo debe tener formato GLB');
    }

    if (file.size > 20 * 1024 * 1024) {
        throw new Error('El modelo supera el tamaño permitido');
    }

    const path =
        `${placeId}/${crypto.randomUUID()}.glb`;

    const { data, error } = await supabase.storage
        .from('place-models')
        .upload(path, file, {
            contentType: 'model/gltf-binary',
            upsert: false
        });

    if (error) {
        throw error;
    }

    const { data: publicData } = supabase.storage
        .from('place-models')
        .getPublicUrl(data.path);

    return {
        path: data.path,
        url: publicData.publicUrl
    };
}
```

La validación del nombre y tamaño del archivo no garantiza que su contenido corresponda realmente a un modelo GLB válido.

El equipo deberá verificar que los modelos puedan cargarse correctamente en el visualizador.

### 11.5. Asociar un modelo con un lugar

```javascript
const model = await uploadPlaceModel(placeId, file);

const { data, error } = await supabase
    .from('places')
    .update({
        model_url: model.url
    })
    .eq('id', placeId)
    .select()
    .single();

if (error) {
    throw error;
}
```

El campo model_url almacenará la dirección pública del archivo.

### 11.6. Eliminar archivos

Ejemplo:

```javascript
const { error } = await supabase.storage
    .from('place-images')
    .remove([filePath]);

if (error) {
    throw error;
}
```

La variable filePath debe contener la ruta interna del archivo dentro del bucket y no su URL pública completa.

Antes de eliminar un archivo, se deberá verificar que no se encuentre utilizado por otro registro.

Al reemplazar una fotografía o modelo, se recomienda:

1. Subir el nuevo archivo.
2. Actualizar el registro correspondiente.
3. Verificar que la nueva URL funciona.
4. Eliminar el archivo anterior si ya no se utiliza.

Eliminar un registro de places no elimina automáticamente sus archivos de Storage.

### 11.7. Consideraciones de almacenamiento

- Utilizar fotografías optimizadas.
- Evitar modelos 3D excesivamente pesados.
- No almacenar información personal.
- No utilizar Storage para contraseñas o documentos privados.
- No duplicar archivos innecesariamente.
- Mantener actualizados los campos image_url y model_url.
- Conservar las políticas administrativas.
- Verificar el consumo del almacenamiento gratuito.

## 12. Integración con Supabase Realtime

Realtime se encuentra habilitado para:

- places.
- events.

Su finalidad es mantener actualizada la información entre el panel web y las aplicaciones cliente.

### 12.1. Suscripción a lugares

```javascript
export function subscribeToPlaces(
    onChange,
    onStatus
) {
    return supabase
        .channel('campus-places-changes')
        .on(
            'postgres_changes',
            {
                event: '*',
                schema: 'public',
                table: 'places'
            },
            payload => {
                onChange(payload);
            }
        )
        .subscribe(status => {
            if (onStatus) {
                onStatus(status);
            }
        });
}
```

Ejemplo de uso:

```javascript
const placesChannel = subscribeToPlaces(
    async () => {
        try {
            const places = await getPlaces();

            // Actualizar el estado del catálogo.
            console.log(places);

        } catch (error) {
            console.error(error.message);
        }
    },
    status => {
        console.log('Estado de Realtime:', status);
    }
);
```

La función getPlaces corresponde al ejemplo de consulta del catálogo.

La aplicación deberá adaptar la actualización de datos a su mecanismo de estado o interfaz gráfica.

### 12.2. Suscripción a eventos

```javascript
const eventsChannel = supabase
    .channel('campus-events-changes')
    .on(
        'postgres_changes',
        {
            event: '*',
            schema: 'public',
            table: 'events'
        },
        async () => {
            try {
                const events = await getUpcomingEvents();

                // Actualizar la lista de eventos.
                console.log(events);

            } catch (error) {
                console.error(error.message);
            }
        }
    )
    .subscribe();
```

### 12.3. Cancelar suscripciones

Cuando una pantalla deje de utilizar una suscripción o el usuario cierre sesión, deberá eliminarse el canal correspondiente.

```javascript
await supabase.removeChannel(placesChannel);
await supabase.removeChannel(eventsChannel);
```

### 12.4. Consideraciones de sincronización

Las aplicaciones deberán realizar una consulta inicial para recuperar los registros existentes.

Las suscripciones se utilizarán para detectar cambios posteriores.

También deberá volver a consultarse la información cuando:

- Se restablezca la conexión.
- Se ingrese nuevamente a una pantalla.
- Se recupere una sesión.
- El usuario solicite actualizar el catálogo.
- La aplicación regrese al primer plano.

Cuando un lugar cambia de activo a inactivo, es posible que un visitante no reciba el evento de actualización debido a que pierde el permiso de lectura sobre ese registro.

Por este motivo, no se debe depender exclusivamente de los eventos Realtime para retirar lugares inactivos del catálogo.

Se recomienda complementar la suscripción con consultas de actualización al backend.

Los eventos DELETE tienen un tratamiento particular en Realtime y no deben utilizarse como mecanismo de autorización.

La recepción efectiva de cambios todavía deberá comprobarse desde clientes externos.

## 13. Flujo de funcionamiento integral

El escenario principal para la demostración del proyecto será el siguiente:

1. Un administrador inicia sesión en el panel web.
2. El panel recupera su perfil y verifica su rol.
3. El administrador selecciona un lugar del campus.
4. Modifica la descripción o fotografía.
5. Si existe un modelo 3D, lo carga en Storage.
6. El panel actualiza los campos correspondientes de places.
7. La aplicación móvil recibe o consulta los cambios.
8. Un visitante inicia sesión.
9. Consulta el catálogo de lugares.
10. Selecciona un lugar dentro del mapa.
11. Escanea el código QR correspondiente.
12. La aplicación recupera la información del lugar.
13. Se registra la visita mediante la función autorizada.
14. El visitante visualiza el contenido de realidad aumentada, cuando se encuentre disponible.
15. La visita aparece en su historial.
16. El administrador consulta las estadísticas actualizadas.

Este flujo representa el objetivo final de integración de los cuatro sprints.

Actualmente se encuentra implementada la infraestructura inicial del backend. Los demás componentes todavía deberán desarrollar sus interfaces y operaciones correspondientes.

## 14. Responsabilidades compartidas

Todos los equipos deberán:

- Utilizar el mismo backend.
- Respetar los nombres de tablas y campos.
- Utilizar UUID para identificar registros.
- Mantener las políticas RLS habilitadas.
- Utilizar sesiones autenticadas.
- Manejar correctamente los errores.
- Contemplar campos con valores NULL.
- Evitar la creación de registros duplicados.
- Trabajar en sus ramas correspondientes.
- Documentar los cambios realizados.
- Coordinar las modificaciones del modelo relacional.
- Realizar pruebas antes de integrar su código.
- Evitar subir credenciales privadas al repositorio.

No deberán realizar cambios directamente en la configuración del backend sin informar a sus responsables.

## 15. Organización propuesta de ramas

| Rama | Responsabilidad |
|---|---|
| main | Versión integrada y estable. |
| sprint-1-backend-auth | Backend y autenticación. |
| sprint-2-web-catalogo | Panel web y catálogo móvil. |
| sprint-3-qr-mapa | Códigos QR, mapa y estadísticas. |
| sprint-4-ar | Realidad aumentada. |

Los nombres de las ramas de los sprints 2, 3 y 4 son propuestas.

Cada equipo deberá confirmar o comunicar el nombre de su rama.

Se recomienda utilizar Pull Requests para revisar e integrar cambios en main.

Antes de comenzar una sesión de trabajo, cada integrante deberá actualizar su rama y revisar el estado del repositorio.

```bash
git status
git pull
```

No se recomienda utilizar comandos que eliminen cambios o sobrescriban el historial compartido sin autorización.

## 16. Modificaciones futuras del backend

Si algún equipo necesita agregar una tabla, campo, índice, función o política, deberá comunicarlo a Juan de Dios o Joel.

Las modificaciones deberán respaldarse mediante nuevos archivos SQL.

Ejemplos de archivos que podrían agregarse posteriormente:

```text
007_visit_registration.sql
008_user_administration.sql
009_visit_statistics.sql
```

Estos archivos son propuestas y todavía no existen.

No deberán modificarse las migraciones previamente ejecutadas sin considerar el estado de la base de datos compartida.

Las migraciones actuales se administran manualmente mediante SQL Editor.

En caso de adoptar Supabase CLI posteriormente, se deberá revisar la nomenclatura de las migraciones y sincronizar el historial antes de aplicarlas automáticamente.

## 17. Actividades pendientes del Sprint 1

La implementación inicial fue realizada por Juan de Dios.

Para completar la validación del Sprint 1, se propone que Joel continúe con las siguientes actividades.

### 17.1. Conexión externa

- Obtener la URL y la clave pública.
- Configurar un cliente de pruebas.
- Verificar que se establece la conexión.
- Recuperar los lugares existentes mediante una sesión autenticada.

### 17.2. Autenticación

- Probar el registro desde un cliente externo.
- Verificar la creación automática del perfil.
- Probar inicio y cierre de sesión.
- Recuperar el perfil del usuario.
- Comprobar los roles visitor y admin.
- Verificar el comportamiento de usuarios desactivados.
- Probar confirmación de correo y recuperación de contraseña.
- Revisar la configuración de redirecciones y envío de correos.

### 17.3. Seguridad

- Verificar los permisos de favoritos.
- Verificar los permisos de historial.
- Verificar los permisos de eventos.
- Probar modificación y eliminación de lugares.
- Comprobar restricciones para usuarios no autenticados.
- Verificar las restricciones de integridad del modelo relacional.
- Coordinar una función autorizada para la gestión administrativa de usuarios.

### 17.4. Almacenamiento

- Subir una imagen utilizando una sesión administrativa.
- Subir un modelo GLB utilizando una sesión administrativa.
- Verificar que un visitante no pueda subir archivos.
- Comprobar las restricciones de tamaño y formatos.
- Recuperar las URLs públicas.
- Verificar la modificación y eliminación de archivos.
- Eliminar los archivos utilizados exclusivamente para pruebas.

### 17.5. Realtime

- Crear una suscripción desde un cliente externo.
- Modificar un lugar utilizando una sesión administrativa.
- Verificar que otro cliente reciba el cambio.
- Comprobar las actualizaciones de eventos.
- Verificar el comportamiento al desactivar un lugar.
- Restaurar los registros modificados durante las pruebas.

### 17.6. Documentación

- Agregar los resultados obtenidos a pruebas.md.
- Documentar cualquier incidencia.
- Incorporar las correcciones realizadas.
- Revisar los ejemplos de integración.
- Confirmar el funcionamiento de los componentes pendientes.
- Preparar el Pull Request del Sprint 1.

Se recomienda utilizar usuarios, registros y archivos destinados exclusivamente a pruebas para evitar modificaciones innecesarias sobre el catálogo real.

## 18. Lista de verificación para Joel

### Conexión y autenticación

- [ ] Conectar un cliente externo a Supabase.
- [ ] Registrar un usuario de prueba.
- [ ] Verificar la creación automática de su perfil.
- [ ] Probar el inicio de sesión.
- [ ] Probar el cierre de sesión.
- [ ] Verificar el rol y estado del usuario.
- [ ] Probar confirmación y recuperación por correo.

### Seguridad

- [ ] Verificar favoritos propios.
- [ ] Verificar privacidad de favoritos ajenos.
- [ ] Verificar historial propio.
- [ ] Verificar consulta administrativa del historial.
- [ ] Comprobar los permisos de eventos.
- [ ] Verificar usuarios desactivados.
- [ ] Comprobar las restricciones de usuarios no autenticados.
- [ ] Verificar las restricciones de integridad pendientes.

### Storage

- [ ] Subir una fotografía como administrador.
- [ ] Subir un modelo GLB como administrador.
- [ ] Intentar subir un archivo como visitante.
- [ ] Verificar las URLs públicas.
- [ ] Comprobar los límites de tamaño.
- [ ] Comprobar los formatos permitidos.
- [ ] Probar modificación y eliminación de archivos.
- [ ] Eliminar los archivos temporales de prueba.

### Realtime

- [ ] Establecer una suscripción.
- [ ] Recibir cambios de lugares.
- [ ] Recibir cambios de eventos.
- [ ] Verificar actualizaciones entre clientes.
- [ ] Comprobar el comportamiento de lugares inactivos.

### Entrega

- [ ] Actualizar pruebas.md.
- [ ] Documentar las incidencias encontradas.
- [ ] Revisar los scripts SQL.
- [ ] Verificar que no existan credenciales privadas en GitHub.
- [ ] Realizar commit y push de las correcciones.
- [ ] Preparar el Pull Request.
- [ ] Informar a los siguientes equipos sobre la disponibilidad del backend.

## 19. Estado actual de los componentes

| Componente | Estado |
|---|---|
| Proyecto Supabase | Creado |
| Modelo relacional | Implementado |
| Autenticación y perfiles | Implementados |
| Roles | Verificados |
| Seguridad básica RLS | Verificada mediante siete pruebas |
| Buckets | Configurados |
| Políticas de Storage | Configuradas |
| Realtime | Configurado |
| Catálogo inicial | 21 lugares registrados |
| Coordenadas físicas | Pendientes |
| Fotografías | Pendientes |
| Modelos 3D | Pendientes |
| Eventos reales | Pendientes |
| API de registro de visitas | Pendiente |
| Funciones de estadísticas | Pendientes |
| Gestión administrativa de usuarios desde el panel | Pendiente |
| Notificaciones push | Pendientes |
| Panel web | Responsabilidad del Sprint 2 |
| Aplicación móvil | Responsabilidad del Sprint 2 y 3 |
| Mapa y escáner QR | Responsabilidad del Sprint 3 |
| Realidad aumentada | Responsabilidad del Sprint 4 |
| Pruebas funcionales externas | Pendientes |

Los ejemplos de código incluidos en este documento sirven como referencia para los equipos.

Todavía no se han ejecutado como parte de una aplicación externa y deberán adaptarse a las tecnologías utilizadas.

## 20. Documentación relacionada

- [README del backend](../supabase/README.md)
- [Modelo de datos](modelo-datos.md)
- [Autenticación](autenticacion.md)
- [Pruebas del backend](pruebas.md)

## 21. Referencias

Documentación oficial de Supabase:

- Introducción: https://supabase.com/docs
- JavaScript: https://supabase.com/docs/reference/javascript/introduction
- Autenticación: https://supabase.com/docs/guides/auth
- Consultas: https://supabase.com/docs/reference/javascript/select
- Seguridad RLS: https://supabase.com/docs/guides/database/postgres/row-level-security
- Storage: https://supabase.com/docs/guides/storage
- Realtime: https://supabase.com/docs/guides/realtime/postgres-changes

Documentación de model-viewer:

- https://modelviewer.dev/

## 22. Conclusiones

El Sprint 1 proporciona una infraestructura compartida para el desarrollo de la guía interactiva del campus UPIIT.

La base de datos, autenticación, almacenamiento, políticas de seguridad y sincronización se encuentran configurados.

Los siguientes equipos podrán utilizar los recursos existentes para desarrollar sus funcionalidades sin necesidad de reconstruir el backend.

La coordinación entre los cuatro sprints será fundamental para mantener la consistencia de la información y lograr una demostración funcional de punta a punta.
