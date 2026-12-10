# Seguridad y gestion de credenciales - Sprint 1 V2

## 1. Objetivo

Establecer un procedimiento seguro para la configuracion
del backend, la creacion de usuarios administrativos y
la ejecucion de pruebas en un entorno local.

## 2. Credenciales heredadas

Durante la revision de la rama de integracion se identifico
la migracion 009_initial_admin.sql como un archivo que
contiene credenciales heredadas.

Esta migracion no se incorpora al entorno local del Sprint 1 V2.
Tampoco se reproducen sus credenciales en la documentacion
ni en los scripts de pruebas.

No se modifica el historial de Git ni se realizan cambios
sobre migraciones previamente aplicadas en otros entornos.

## 3. Administrador inicial

Para configurar un administrador inicial en un entorno
autorizado se propone el siguiente procedimiento:

1. Crear el usuario mediante Supabase Auth.
2. Utilizar una contrasena segura y exclusiva.
3. Verificar la creacion automatica de su perfil.
4. Asignar el rol admin mediante una operacion administrativa
   autorizada.
5. Comprobar que el perfil se encuentre activo.
6. Validar los permisos administrativos.

La contrasena no debe almacenarse en migraciones SQL,
archivos versionados ni aplicaciones cliente.

Este procedimiento para entornos compartidos queda sujeto
a autorizacion del responsable del proyecto.

## 4. Usuarios locales de prueba

El entorno local utiliza los siguientes usuarios ficticios:

- integracion-admin@campus.test
- integracion-visitante@campus.test

La contrasena se genera mediante el modulo crypto de Node.js
y se almacena fuera del repositorio en:

~/.cache/campus_upiit/supabase-local/.demo-password

En sistemas compatibles se establecen permisos 600 para
el archivo.

Las credenciales no se imprimen durante la carga de datos.

## 5. Aislamiento del entorno

Los servicios locales utilizan los puertos:

- API: 55421.
- PostgreSQL: 55422.
- Mailpit: 55424.

Se utiliza una red Docker exclusiva denominada
campus_upiit_local.

En macOS fue necesario configurar Docker Desktop con
la opcion Localhost by default dentro de Resources > Network.

Se verifico mediante docker ps y lsof que los puertos
publicados utilizan exclusivamente 127.0.0.1 y ::1.

El script incorpora una comprobacion automatica de los
puertos publicados por Docker.

La configuracion de Docker Desktop afecta el comportamiento
predeterminado de publicacion de puertos del equipo.

## 6. Acceso a Storage

Los buckets place-images y place-models conservan su
configuracion publica original.

La descarga mediante URL publica no requiere autenticacion.

Las politicas de escritura, actualizacion y eliminacion
se restringen a administradores activos.

Los archivos sensibles no deben almacenarse en estos buckets.

## 7. Acciones pendientes de coordinacion

- Confirmar si la migracion 009 fue aplicada anteriormente.
- Rotar las credenciales heredadas si fueron utilizadas.
- Acordar el procedimiento definitivo de creacion del
  administrador inicial.
- Confirmar los requisitos de visibilidad de Storage.
- Validar la configuracion local en Windows.

Estas actividades seran coordinadas por Joel con los
responsables de los demas sprints.

## 8. Restricciones

Durante esta etapa no se realizaron operaciones contra
Supabase remoto.

No se utilizaron las credenciales heredadas ni se ejecutaron
comandos supabase link o supabase db push.

## Refuerzo de conexiones Python

Se centralizo la creacion de clientes sincronicos y
asincronicos mediante tests/config_local.py.

Las solicitudes HTTP se restringen a la API local,
sin proxies externos ni redirecciones automaticas.

Las URL publicas de Storage se validan antes de
realizar solicitudes de descarga.

La recuperacion de contrasena utiliza Mailpit y PKCE,
sin exponer contrasenas ni tokens en la salida normal.

Estas medidas fueron validadas funcionalmente mediante
los nueve scripts Python del Sprint 1 V2.

No representan una garantia de aislamiento absoluto
de red ni sustituyen las politicas RLS de Supabase.

Las credenciales locales no deben reutilizarse en
produccion ni incorporarse al repositorio.
