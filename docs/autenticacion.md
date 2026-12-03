# Autenticación y gestión de usuarios

Proyecto: Guía interactiva del campus UPIIT.

Sprint 1: Backend y autenticación.

Integrantes: Juan de Dios y Joel.

## 1. Introducción

El sistema de autenticación del proyecto se encuentra implementado mediante Supabase Auth, que proporciona los mecanismos necesarios para el registro de usuarios, inicio de sesión, gestión de contraseñas y administración de sesiones.

Se utiliza un sistema de autenticación compartido entre la aplicación móvil, el panel web administrativo y los demás componentes que requieran acceso a la base de datos.

La información complementaria de cada usuario se almacena en la tabla profiles.

Este documento proporciona instrucciones y ejemplos de integración para los siguientes equipos.

## 2. Configuración de la conexión

Para establecer una conexión con Supabase se necesitan dos valores:

| Variable | Descripción |
|---|---|
| SUPABASE_URL | Dirección del proyecto compartido. |
| SUPABASE_PUBLISHABLE_KEY | Clave pública utilizada por las aplicaciones cliente. |

En la raíz del repositorio se encuentra el archivo .env.example, que funciona como plantilla de configuración.

Se debe crear una copia local mediante el siguiente comando:

```bash
cp .env.example .env
```

Posteriormente, completar las variables con los valores correspondientes al proyecto:

```env
SUPABASE_URL=https://TU_PROYECTO.supabase.co
SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

Los responsables del backend proporcionarán estos valores a los demás integrantes.

El archivo .env se encuentra excluido del control de versiones mediante .gitignore.

Cada equipo deberá adaptar el manejo de las variables de entorno a la tecnología utilizada en su aplicación.

No se deben utilizar claves secretas, claves service_role ni contraseñas de PostgreSQL dentro de las aplicaciones cliente.

## 3. Conexión desde JavaScript

Los siguientes ejemplos utilizan la biblioteca oficial de Supabase para JavaScript, versión 2.

Esta biblioteca puede utilizarse en aplicaciones web desarrolladas con React, Vue o JavaScript.

### 3.1. Instalación de la biblioteca

Desde la terminal del proyecto web ejecutar:

```bash
npm install @supabase/supabase-js
```

### 3.2. Configuración del cliente

Se recomienda crear un archivo independiente denominado supabase.js para centralizar la conexión.

En caso de utilizar React con Vite, las variables de entorno deben contar con el prefijo VITE_.

```env
VITE_SUPABASE_URL=https://TU_PROYECTO.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

Estas variables deberán configurarse en el archivo .env correspondiente al proyecto web.

El archivo supabase.js tendrá el siguiente contenido:

```javascript
import { createClient } from '@supabase/supabase-js';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;

const supabaseKey =
    import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;

export const supabase = createClient(
    supabaseUrl,
    supabaseKey
);
```

Los demás archivos de la aplicación podrán importar el cliente cuando necesiten realizar operaciones de autenticación, base de datos o almacenamiento.

Las variables con prefijo VITE_ son accesibles desde el navegador. Por este motivo, únicamente deben contener la URL y la clave pública del proyecto.

## 4. Estructura de usuarios

La información de los usuarios se distribuye entre dos tablas.

| Tabla | Responsabilidad |
|---|---|
| auth.users | Autenticación, correo electrónico y administración de cuentas. |
| public.profiles | Nombre, rol, estado y fecha de creación del perfil. |

Ambas tablas se relacionan mediante el identificador UUID del usuario.

La tabla auth.users es administrada directamente por Supabase Auth.

No es necesario crear manualmente un registro en profiles cuando un usuario se registra, debido a que existe un trigger encargado de realizar esta operación.

## 5. Roles de usuario

Se establecieron dos roles dentro del sistema.

### 5.1. Visitante

Identificador del rol: visitor.

Es el rol asignado automáticamente a todos los usuarios nuevos.

Sus principales permisos son:

- Consultar lugares activos del campus.
- Consultar eventos activos.
- Consultar su propio perfil.
- Modificar su nombre.
- Agregar y eliminar sus propios favoritos.
- Consultar su historial de visitas.
- Consultar los archivos multimedia disponibles.

No puede crear, modificar ni eliminar lugares o eventos.

Tampoco puede modificar directamente su rol ni su estado.

### 5.2. Administrador

Identificador del rol: admin.

Es el usuario encargado de administrar el contenido del sistema.

Sus principales permisos son:

- Consultar lugares activos e inactivos.
- Registrar nuevos lugares.
- Modificar lugares existentes.
- Eliminar lugares cuando las restricciones de la base de datos lo permitan.
- Crear, modificar y eliminar eventos.
- Consultar los perfiles de los usuarios.
- Consultar los registros generales de visitas.
- Subir, modificar y eliminar archivos de los buckets establecidos.

La modificación del rol o estado de otros usuarios desde el panel web todavía requiere una función administrativa autorizada.

Los administradores de la aplicación no son necesariamente administradores de la organización de Supabase.

## 6. Registro de usuarios

El registro se realizará mediante correo electrónico, contraseña y nombre.

El nombre deberá enviarse mediante los metadatos del usuario utilizando el campo name.

Ejemplo:

```javascript
import { supabase } from './supabase.js';

export async function registerUser(
    name,
    email,
    password
) {
    const { data, error } =
        await supabase.auth.signUp({
            email: email,
            password: password,
            options: {
                data: {
                    name: name
                }
            }
        });

    if (error) {
        throw error;
    }

    return data;
}
```

### 6.1. Proceso de registro

1. El usuario proporciona su nombre, correo electrónico y contraseña.
2. La aplicación envía los datos a Supabase Auth.
3. Supabase crea el registro correspondiente en auth.users.
4. El trigger on_auth_user_created ejecuta la función handle_new_user().
5. La función crea automáticamente el perfil en public.profiles.
6. Se asigna el rol visitor.
7. Se establece el estado active con valor true.

Si el nombre no se proporciona correctamente, el sistema asignará el nombre Usuario.

### 6.2. Confirmación de correo electrónico

Dependiendo de la configuración de Supabase Auth, el usuario podrá necesitar confirmar su dirección de correo electrónico antes de iniciar sesión.

Si la confirmación está habilitada, el registro puede devolver un usuario sin una sesión activa.

La aplicación deberá contemplar este comportamiento y mostrar un mensaje indicando que el usuario debe confirmar su correo.

No se deberá asumir que un registro exitoso implica automáticamente una sesión iniciada.

Las pruebas de confirmación de correo electrónico desde clientes externos todavía se encuentran pendientes.

## 7. Inicio de sesión

Los usuarios podrán iniciar sesión mediante su correo electrónico y contraseña.

Ejemplo:

```javascript
import { supabase } from './supabase.js';

export async function loginUser(email, password) {
    const { data, error } =
        await supabase.auth.signInWithPassword({
            email: email,
            password: password
        });

    if (error) {
        throw error;
    }

    return data;
}
```

Cuando el inicio de sesión es correcto, Supabase proporciona la información del usuario y su sesión.

Posteriormente, la aplicación deberá recuperar el perfil correspondiente para determinar su rol y estado.

No se deberá permitir el acceso a las funcionalidades administrativas únicamente por haber iniciado sesión correctamente.

## 8. Recuperación del usuario autenticado

Para recuperar la información del usuario autenticado se puede utilizar el método getUser().

```javascript
import { supabase } from './supabase.js';

export async function getCurrentUser() {
    const { data, error } =
        await supabase.auth.getUser();

    if (error) {
        throw error;
    }

    return data.user;
}
```

El identificador del usuario se encuentra disponible mediante:

```javascript
user.id
```

Este identificador corresponde al campo id de la tabla profiles.

También deberá utilizarse para relacionar al usuario con sus favoritos y registros de visitas.

## 9. Recuperación del perfil

Después de iniciar sesión, se deberá consultar la tabla profiles para obtener la información complementaria del usuario.

```javascript
import { supabase } from './supabase.js';

export async function getCurrentProfile() {
    const { data: authData, error: authError } =
        await supabase.auth.getUser();

    if (authError) {
        throw authError;
    }

    const user = authData.user;

    if (!user) {
        throw new Error('No existe un usuario autenticado');
    }

    const { data, error } = await supabase
        .from('profiles')
        .select('id, name, role, active, created_at')
        .eq('id', user.id)
        .single();

    if (error) {
        throw error;
    }

    return data;
}
```

Ejemplo de respuesta:

```json
{
    "id": "UUID_DEL_USUARIO",
    "name": "Usuario",
    "role": "visitor",
    "active": true,
    "created_at": "FECHA_DE_CREACION"
}
```

El perfil contiene la información necesaria para determinar las funcionalidades disponibles dentro de la aplicación.

## 10. Validación de roles y estado

La aplicación deberá verificar el campo role para determinar si el usuario es visitante o administrador.

También deberá verificar el campo active antes de permitir el acceso a las funcionalidades del sistema.

Ejemplo:

```javascript
import { supabase } from './supabase.js';

export async function validateAccess() {
    const profile = await getCurrentProfile();

    if (!profile.active) {
        const { error } = await supabase.auth.signOut();

        if (error) {
            throw error;
        }

        throw new Error('El usuario se encuentra desactivado');
    }

    if (profile.role === 'admin') {
        return 'admin';
    }

    if (profile.role === 'visitor') {
        return 'visitor';
    }

    throw new Error('Rol de usuario no reconocido');
}
```

Este ejemplo supone que la función getCurrentProfile() se encuentra disponible en el mismo archivo o ha sido importada correctamente.

### 10.1. Aplicación móvil

La aplicación móvil deberá permitir el acceso a las funcionalidades correspondientes a los visitantes autenticados y activos.

Los usuarios podrán consultar lugares, eventos, favoritos e historial, de acuerdo con sus permisos.

### 10.2. Panel web administrativo

El panel web deberá comprobar que el usuario tenga el rol admin y se encuentre activo.

Si un visitante intenta acceder al panel, la aplicación deberá impedir el acceso a las funcionalidades administrativas.

Esta validación permite controlar la navegación de la interfaz.

Sin embargo, la seguridad real de las operaciones se encuentra implementada mediante las políticas RLS de la base de datos.

Ocultar botones o pantallas administrativas no sustituye las políticas de seguridad.

## 11. Flujo completo de inicio de sesión

El siguiente ejemplo combina el inicio de sesión con la recuperación del perfil y la validación del estado del usuario.

```javascript
export async function loginWithProfile(email, password) {
    await loginUser(email, password);

    try {
        const profile = await getCurrentProfile();

        if (!profile.active) {
            throw new Error('El usuario se encuentra desactivado');
        }

        return {
            id: profile.id,
            name: profile.name,
            role: profile.role,
            active: profile.active
        };

    } catch (error) {
        await supabase.auth.signOut();
        throw error;
    }
}
```

Las funciones utilizadas en este ejemplo deberán encontrarse disponibles en el archivo correspondiente.

El resultado podrá utilizarse para determinar la pantalla que debe mostrar la aplicación después del inicio de sesión.

La aplicación deberá verificar adicionalmente que el rol sea compatible con la plataforma utilizada.

## 12. Cierre de sesión

Para cerrar la sesión del usuario se utilizará el método signOut().

```javascript
import { supabase } from './supabase.js';

export async function logoutUser() {
    const { error } = await supabase.auth.signOut();

    if (error) {
        throw error;
    }
}
```

Después de cerrar sesión, la aplicación deberá:

- Regresar a la pantalla de inicio de sesión.
- Limpiar la información del perfil almacenada localmente.
- Cancelar las suscripciones activas que ya no sean necesarias.
- Evitar que permanezcan visibles datos privados del usuario anterior.

## 13. Modificación del nombre del usuario

Los usuarios activos pueden modificar únicamente el nombre de su propio perfil.

Ejemplo:

```javascript
import { supabase } from './supabase.js';

export async function updateProfileName(name) {
    const user = await getCurrentUser();

    if (!user) {
        throw new Error('Usuario no autenticado');
    }

    const cleanName = name.trim();

    if (!cleanName) {
        throw new Error('El nombre no puede estar vacío');
    }

    const { data, error } = await supabase
        .from('profiles')
        .update({
            name: cleanName
        })
        .eq('id', user.id)
        .select('id, name')
        .single();

    if (error) {
        throw error;
    }

    return data;
}
```

No se deberán enviar los campos role, active o created_at dentro de una operación de actualización de perfil.

Los permisos de PostgreSQL impiden que los usuarios autenticados modifiquen directamente estas columnas.

## 14. Recuperación de contraseña

Supabase Auth proporciona mecanismos para recuperar contraseñas mediante correo electrónico.

La aplicación deberá contar con una pantalla en la que el usuario pueda solicitar la recuperación.

### 14.1. Solicitud de recuperación

```javascript
import { supabase } from './supabase.js';

export async function requestPasswordReset(
    email,
    redirectUrl
) {
    const { error } =
        await supabase.auth.resetPasswordForEmail(
            email,
            {
                redirectTo: redirectUrl
            }
        );

    if (error) {
        throw error;
    }
}
```

La dirección de redirección deberá configurarse previamente dentro del apartado de URLs autorizadas de Supabase Auth.

En una aplicación móvil será necesario adaptar la redirección al mecanismo de enlaces profundos utilizado por la plataforma.

### 14.2. Establecimiento de una nueva contraseña

Una vez que el usuario haya accedido al enlace de recuperación y se haya establecido la sesión correspondiente, se podrá actualizar su contraseña.

```javascript
import { supabase } from './supabase.js';

export async function updatePassword(newPassword) {
    const { error } = await supabase.auth.updateUser({
        password: newPassword
    });

    if (error) {
        throw error;
    }
}
```

El flujo completo de recuperación deberá incluir la configuración de las redirecciones, la recepción del enlace y una pantalla para establecer la nueva contraseña.

Esta funcionalidad todavía no ha sido validada desde un cliente externo.

También será necesario revisar la configuración y las limitaciones del servicio de envío de correos del proyecto.

## 15. Asignación de administradores

Todos los usuarios nuevos reciben inicialmente el rol visitor.

No se permite que los usuarios seleccionen su rol durante el registro.

Para convertir un usuario registrado en administrador durante la etapa de desarrollo, los responsables autorizados del backend deberán ejecutar una consulta desde SQL Editor.

```sql
update public.profiles
set role = 'admin'
where id = (
    select id
    from auth.users
    where email = 'CORREO_DEL_USUARIO'
)
returning id, name, role, active;
```

Esta operación deberá realizarse únicamente cuando se haya autorizado al usuario correspondiente.

El administrador deberá existir previamente en Supabase Auth y contar con un perfil generado correctamente.

No se deberá ejecutar esta consulta directamente desde las aplicaciones cliente.

Tampoco se deberán compartir credenciales administrativas con todos los integrantes del proyecto.

## 16. Desactivación de usuarios

El campo active permite controlar si un usuario puede utilizar las funcionalidades protegidas del sistema.

Para desactivar un usuario desde un entorno autorizado se puede utilizar la siguiente consulta:

```sql
update public.profiles
set active = false
where id = 'UUID_DEL_USUARIO';
```

Para volver a activarlo:

```sql
update public.profiles
set active = true
where id = 'UUID_DEL_USUARIO';
```

La desactivación del perfil no elimina la cuenta de Supabase Auth ni invalida automáticamente todas las sesiones existentes.

Las políticas RLS utilizan las funciones is_active_user() e is_admin() para restringir las operaciones de usuarios desactivados.

Un usuario desactivado todavía puede consultar su propio perfil, lo que permite que la aplicación identifique su estado.

Los archivos almacenados en buckets públicos continúan siendo accesibles mediante sus URLs públicas.

La validación funcional de este comportamiento se encuentra pendiente.

## 17. Funciones auxiliares del backend

Se implementaron las siguientes funciones para facilitar la gestión de usuarios y las políticas de seguridad.

| Función | Responsabilidad |
|---|---|
| handle_new_user() | Genera automáticamente el perfil de un usuario nuevo. |
| is_admin() | Comprueba si el usuario autenticado es un administrador activo. |
| is_active_user() | Comprueba si el usuario autenticado cuenta con un perfil activo. |
| handle_updated_at() | Actualiza la fecha de modificación de los lugares. |

Las funciones handle_new_user() e is_admin() se encuentran definidas en 002_auth.sql.

La función is_active_user() se encuentra definida en 003_security.sql.

La función handle_updated_at() también se encuentra definida en 002_auth.sql, junto con el trigger correspondiente a la tabla places.

Estas funciones forman parte de la infraestructura compartida del backend.

Los equipos no necesitan crear nuevamente estas funciones.

## 18. Manejo de errores

Las aplicaciones deberán manejar los errores proporcionados por Supabase y mostrar mensajes comprensibles para el usuario.

| Situación | Comportamiento recomendado |
|---|---|
| Credenciales incorrectas | Mostrar un mensaje indicando que no fue posible iniciar sesión. |
| Correo sin confirmar | Solicitar al usuario que confirme su correo. |
| Contraseña inválida | Informar los requisitos establecidos para la contraseña. |
| Usuario desactivado | Impedir el acceso a las funcionalidades protegidas. |
| Rol no autorizado | Denegar el acceso a la sección correspondiente. |
| Perfil no disponible | Informar que no fue posible recuperar la información del usuario. |
| Error 42501 | Identificar que la operación no cuenta con los permisos necesarios. |
| Error de conexión | Permitir que el usuario vuelva a intentar la operación. |

No se deberán mostrar contraseñas, tokens, claves privadas ni información interna innecesaria dentro de los mensajes de error.

Los errores de permisos no deberán solucionarse desactivando RLS ni otorgando permisos generales a los usuarios autenticados.

## 19. Usuarios de prueba

Durante la implementación inicial se crearon dos usuarios para verificar el comportamiento de los roles.

| Correo | Rol |
|---|---|
| visitante@campus.test | visitor |
| admin@campus.test | admin |

Ambos usuarios se encuentran activos.

Estas cuentas fueron creadas exclusivamente para realizar pruebas durante el desarrollo.

Las contraseñas deberán solicitarse de manera privada a los responsables del backend o deberán crearse nuevas cuentas de prueba autorizadas.

No se almacenarán contraseñas en el repositorio.

Las direcciones con dominio campus.test son cuentas de prueba y no deben utilizarse para comprobar la recepción de correos electrónicos.

Para probar la confirmación de correo o recuperación de contraseña deberán utilizarse direcciones válidas y accesibles.

## 20. Consideraciones de seguridad

Los siguientes equipos deberán respetar las siguientes indicaciones:

- Utilizar únicamente la clave pública de Supabase en las aplicaciones cliente.
- No almacenar contraseñas en la tabla profiles.
- No almacenar contraseñas en el código fuente.
- No asignar roles administrativos durante el registro.
- No utilizar los metadatos modificables del usuario como fuente de autorización.
- Consultar el rol desde la tabla profiles.
- Verificar el estado active del usuario.
- Mantener las políticas RLS habilitadas.
- No modificar las políticas existentes sin consultar a los responsables del backend.
- No utilizar claves privadas para solucionar errores de permisos.
- Utilizar los mecanismos de almacenamiento de sesión apropiados para cada plataforma.
- Cerrar las sesiones y limpiar los datos locales cuando corresponda.

La seguridad del sistema no depende exclusivamente de las validaciones realizadas en las interfaces.

Las políticas RLS y los permisos de PostgreSQL son los responsables de controlar las operaciones realizadas sobre los registros.

## 21. Integración con la aplicación móvil

El equipo responsable de la aplicación móvil deberá utilizar una biblioteca compatible con su tecnología para conectarse a Supabase.

Independientemente de la biblioteca utilizada, el flujo deberá ser el mismo:

1. Configurar la URL y la clave pública del proyecto.
2. Implementar el registro de usuarios.
3. Enviar el nombre mediante los metadatos con el campo name.
4. Implementar el inicio de sesión.
5. Recuperar el identificador del usuario autenticado.
6. Consultar su registro en profiles.
7. Validar su rol y estado.
8. Permitir el acceso a las funcionalidades correspondientes.
9. Implementar el cierre de sesión.

No se necesita crear otro sistema de autenticación ni una base de datos independiente.

La implementación específica de las pantallas corresponde al equipo responsable de la aplicación móvil.

## 22. Integración con el módulo de realidad aumentada

El módulo de realidad aumentada utilizará la información registrada en la tabla places.

Los modelos 3D se encontrarán disponibles mediante URLs públicas almacenadas en el campo model_url.

Si el módulo necesita consultar directamente la tabla places mediante Supabase, deberá contar con una sesión autenticada, debido a las políticas RLS implementadas.

Otra alternativa consiste en que la aplicación móvil recupere previamente la información del lugar y proporcione al módulo de realidad aumentada los datos necesarios.

No se deberán transferir tokens de acceso mediante parámetros de URL.

La estrategia definitiva de comunicación entre la aplicación móvil y el módulo de realidad aumentada deberá acordarse entre los equipos correspondientes.

## 23. Estado actual de la implementación

| Funcionalidad | Estado |
|---|---|
| Supabase Auth | Configurado |
| Tabla profiles | Implementada |
| Creación automática de perfiles | Verificada |
| Asignación predeterminada del rol visitor | Verificada |
| Asignación autorizada del rol admin | Verificada |
| Identificación de roles mediante funciones SQL | Verificada |
| Protección contra modificación directa de roles | Verificada |
| Registro desde un cliente externo | Pendiente de prueba |
| Inicio de sesión desde un cliente externo | Pendiente de prueba |
| Recuperación del perfil mediante SDK | Pendiente de prueba |
| Cierre de sesión | Pendiente de prueba |
| Confirmación de correo electrónico | Pendiente de prueba |
| Recuperación de contraseña | Pendiente de prueba |
| Comportamiento de usuarios desactivados | Pendiente de prueba |
| Integración con las interfaces | Pendiente |

Los ejemplos de código incluidos en este documento sirven como referencia para la integración con Supabase.

Todavía no se han ejecutado como parte de una aplicación externa.

Los resultados de las pruebas deberán registrarse posteriormente en docs/pruebas.md.

## 24. Referencias

Documentación oficial de Supabase:

- Autenticación: https://supabase.com/docs/guides/auth
- Registro de usuarios: https://supabase.com/docs/reference/javascript/auth-signup
- Inicio de sesión: https://supabase.com/docs/reference/javascript/auth-signinwithpassword
- Recuperación del usuario: https://supabase.com/docs/reference/javascript/auth-getuser
- Gestión de usuarios: https://supabase.com/docs/guides/auth/managing-user-data
- Recuperación de contraseña: https://supabase.com/docs/reference/javascript/auth-resetpasswordforemail
- Actualización de usuarios: https://supabase.com/docs/reference/javascript/auth-updateuser
- Row Level Security: https://supabase.com/docs/guides/database/postgres/row-level-security
