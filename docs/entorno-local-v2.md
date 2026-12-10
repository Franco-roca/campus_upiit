# Entorno local de desarrollo y pruebas - Sprint 1 V2

## 1. Objetivo

Proporcionar un entorno reproducible para validar el backend
del proyecto Campus UPIIT sin depender de Supabase remoto
ni utilizar credenciales de produccion.

## 2. Requisitos

- Git.
- Docker Desktop.
- Node.js y npm.
- Python para las pruebas funcionales.
- Bash (Git Bash en Windows).

La version utilizada de Supabase CLI es 3.5.0.
No se requiere instalarla globalmente.

## 3. Entorno validado

Las pruebas de infraestructura se realizaron en macOS
con arquitectura ARM64.

Versiones verificadas:

- Docker Engine: 29.10.1.
- Supabase CLI: 3.5.0.
- PostgreSQL: 17.12.
- Node.js: 24.23.0.
- npm: 11.21.3.

La reproduccion en Windows queda pendiente de validacion
por parte de Joel.

## 4. Configuracion de Docker Desktop

Antes de iniciar Supabase, abrir Docker Desktop.

En Settings > Resources > Network, seleccionar
Localhost by default en Port binding behavior,
si la version instalada ofrece esta opcion.

Aplicar los cambios y reiniciar Docker Desktop.

Esta configuracion modifica el comportamiento
predeterminado de publicacion de puertos.

En macOS fue necesaria para conseguir el aislamiento
efectivo de los servicios.

No continuar si los puertos quedan expuestos a la red.

## 5. Rama de trabajo

Trabajar exclusivamente en:

sprint-1-backend-auth

En Windows se recomienda utilizar Git Bash para ejecutar
los scripts de infraestructura.

Ubicarse en la raiz del repositorio antes de ejecutar
los siguientes comandos.

## 6. Preparacion e inicio

Preparar la configuracion:

    bash tests/sql/supabase_local.sh prepare

Iniciar los servicios:

    bash tests/sql/supabase_local.sh start

Verificar el aislamiento:

    bash tests/sql/supabase_local.sh verificar

El directorio de trabajo se genera fuera del repositorio:

    ~/.cache/campus_upiit/supabase-local/

La configuracion y los datos locales no se versionan.

## 7. Servicios

Los servicios utilizados son:

- PostgreSQL.
- Supabase Auth.
- PostgREST.
- Storage.
- Realtime.
- Kong.
- Mailpit.

Puertos publicados:

- API: http://127.0.0.1:55421
- PostgreSQL: 127.0.0.1:55422
- Mailpit: http://127.0.0.1:55424

Los puertos deben permanecer restringidos a localhost.

## 8. Cargar datos ficticios

Ejecutar:

    bash tests/sql/supabase_local.sh datos

El procedimiento genera:

- 21 instalaciones del catalogo.
- Un administrador ficticio.
- Un visitante ficticio.
- Dos eventos ficticios.
- Un archivo GLB de prueba.
- Ocho instalaciones asociadas al modelo ficticio.

Las coordenadas se cargan solamente cuando el archivo
correspondiente de Sprint 3 esta disponible.

El modelo GLB generado es un cubo de prueba.
No representa los modelos definitivos del campus.

## 9. Credenciales locales

Los usuarios ficticios son:

- integracion-admin@campus.test
- integracion-visitante@campus.test

La contrasena se genera automaticamente y se conserva
en el archivo externo al repositorio:

    ~/.cache/campus_upiit/supabase-local/.demo-password

No utilizar el archivo .env del entorno remoto.

Las pruebas Python deberan obtener su configuracion
desde variables de entorno exclusivamente locales.

No compartir ni versionar el contenido de .demo-password.

## 10. Ejecutar pruebas SQL

    bash tests/sql/supabase_local.sh test

Este comando ejecuta las pruebas de register_visit,
concurrencia y admin_visit_stats.

## 11. Ejecutar pruebas PostgREST

    bash tests/sql/supabase_local.sh api

Se validan las funciones de registro de visitas y
estadisticas administrativas mediante solicitudes HTTP.

## 12. Limpieza de datos ficticios

    bash tests/sql/supabase_local.sh limpiar-datos

El procedimiento elimina los usuarios de integracion,
sus datos asociados, los dos eventos ficticios y
el modelo GLB correspondiente.

Se conservan las instalaciones y los buckets.

La limpieza fue validada sobre el entorno local
generado por estos scripts.

No esta destinada a entornos de produccion.

Para reconstruir los datos:

    bash tests/sql/supabase_local.sh datos

## 13. Detener los servicios

    bash tests/sql/supabase_local.sh stop

Este comando conserva los datos locales.

El comando reset elimina los volumenes del proyecto
y solo debe utilizarse cuando se requiera reconstruir
deliberadamente el entorno desde cero.

## 14. Verificaciones adicionales en Windows

Joel debera comprobar:

- Disponibilidad de Git Bash.
- Funcionamiento de Docker Desktop.
- Compatibilidad de las rutas de archivos.
- Aislamiento de los puertos publicados.
- Disponibilidad de Python y las dependencias de pruebas.
- Configuracion de credenciales exclusivamente locales.

Las pruebas Python originales se adaptaran sin reducir
las verificaciones de seguridad existentes.

## 15. Restricciones

No ejecutar supabase link ni supabase db push.

No utilizar credenciales heredadas de la migracion 009.

No publicar secretos, contrasenas ni tokens.

No modificar ramas de otros sprints durante esta etapa.

## Ejecucion de pruebas Python

Crear un entorno virtual e instalar las dependencias.

En macOS o Linux:

    python3 -m venv .venv
    source .venv/bin/activate
    python -m pip install -r tests/requirements.txt

Con Supabase local iniciado:

    bash tests/sql/supabase_local.sh verificar
    bash tests/sql/supabase_local.sh datos
    bash tests/sql/supabase_local.sh python-test
    bash tests/sql/supabase_local.sh historial

El comando python-test ejecuta los nueve scripts
funcionales, incluyendo la recuperacion automatica.

Para ejecutar Realtime de forma individual:

    bash tests/sql/supabase_local.sh python-test --solo 07_realtime.py

Las cuentas temporales identificadas por el ejecutor
se eliminan automaticamente mediante SQL local.

La ejecucion funcional completa fue validada en macOS.
La reproduccion integral en Windows no fue realizada.
