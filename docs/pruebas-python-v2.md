# Sprint 1 V2 - Adaptacion de pruebas funcionales

Responsables: Joel y Juan de Dios

## Objetivo

Adaptar las pruebas funcionales del Sprint 1 para ejecutarlas
exclusivamente en el entorno local de Supabase, utilizando
usuarios ficticios y evitando conexiones al proyecto remoto.

## Entorno de desarrollo

- Sistema operativo: Windows.
- PowerShell 5.1.
- Python 3.12.3.
- pip 24.0.
- Supabase Python 2.34.1.
- Python dotenv 1.2.4.
- Git Bash 5.3.9.
- Memoria RAM disponible: 3.82 GB.
- WSL 2 instalado.

No se instalo Docker Desktop ni Ubuntu debido a las
limitaciones de recursos y a la estrategia de trabajo acordada.

## Actividades realizadas

- Adaptacion de las pruebas originales 01 a 09.
- Configuracion compartida para conexiones locales.
- Eliminacion de la dependencia del archivo .env original.
- Automatizacion de las credenciales de prueba.
- Adaptacion de la administracion de usuarios mediante RPC.
- Incorporacion de la prueba 12 de funciones administrativas.
- Creacion del ejecutor general de pruebas Python.
- Integracion con el ejecutor local de Supabase.
- Identificacion de usuarios y visitas temporales.
- Creacion de un mecanismo SQL de limpieza de usuarios.
- Normalizacion de saltos de linea mediante Git.

## Seguridad

La configuracion de Python restringe la URL base a:

http://127.0.0.1:55421

Las credenciales se reciben mediante variables de entorno.
No se incluyen contrasenas ni claves reales en el repositorio.

Se verifico que el archivo .env esta ignorado por Git y
no forma parte de los archivos versionados.

Los comandos SQL incorporados al ejecutor requieren
un contenedor local y la comprobacion de aislamiento.

## Resultados obtenidos en Windows

| Validacion | Resultado |
|---|---|
| Compilacion de archivos Python | Correcta |
| Sintaxis del ejecutor Bash | Correcta |
| Pruebas unitarias de configuracion | 6/6 |
| Revision de espacios con git diff --check | Sin errores |
| Revision de archivo .env | Ignorado y no versionado |

Las pruebas unitarias se ejecutaron sin conectarse a Supabase.

## Comprobaciones funcionales

| Prueba | Comprobaciones |
|---|---:|
| 01 - Conexion | 12 |
| 02 - Seguridad | 9 |
| 03 - Funcionalidades | 15 |
| 04 - Integridad | 27 |
| 05 - Usuarios | 17 |
| 06 - Storage | 20 |
| 07 - Realtime | 9 |
| 08 - Recuperacion | 6 |
| 12 - RPC administrativas | 15 |
| Total | 130 |

La prueba 09 de privacidad del historial se ejecuta
por separado dentro de PostgreSQL local.

## Ejecucion en un equipo con Supabase local

Preparar el entorno virtual de Python e instalar
las dependencias de tests/requirements.txt.

Ejecutar desde la raiz del repositorio:

    bash tests/sql/supabase_local.sh start
    bash tests/sql/supabase_local.sh verificar
    bash tests/sql/supabase_local.sh datos
    bash tests/sql/supabase_local.sh python-test
    bash tests/sql/supabase_local.sh historial

La recuperacion de contrasena se ejecuta automaticamente
mediante Mailpit y el flujo PKCE de Supabase Auth.

No requiere abrir el navegador ni introducir tokens manualmente.

Para ejecutar una prueba individual:

    bash tests/sql/supabase_local.sh python-test --solo 07_realtime.py
    bash tests/sql/supabase_local.sh python-test --solo 12_admin_usuarios.py
    bash tests/sql/supabase_local.sh python-test --solo 08_recuperacion.py

No compartir enlaces de recuperacion, tokens ni contrasenas.

## Limpieza

El comando limpiar-usuario requiere el correo exacto
de una cuenta temporal creada por las pruebas.

    bash tests/sql/supabase_local.sh limpiar-usuario CORREO_TEMPORAL

No utilizar este comando sobre cuentas reales.

## Validacion funcional en macOS

La integracion y ejecucion funcional se realizaron en el
equipo de Juan de Dios con el entorno local de Supabase.

### Entorno utilizado

- macOS.
- Python 3.11.7.
- Supabase Python 2.34.1.
- HTTPX 0.28.1.
- Docker Engine 29.10.1.
- Node.js 24.23.0.
- npm 11.21.3.
- Supabase CLI 3.5.0.
- Mailpit para correo local.

### Resultados definitivos

| Prueba | Aprobadas | Total |
|---|---:|---:|
| 01 - Conexion | 12 | 12 |
| 02 - Seguridad | 9 | 9 |
| 03 - Funcionalidades | 15 | 15 |
| 04 - Integridad | 27 | 27 |
| 05 - Usuarios | 17 | 17 |
| 06 - Storage | 20 | 20 |
| 07 - Realtime | 9 | 9 |
| 08 - Recuperacion | 6 | 6 |
| 12 - RPC administrativas | 15 | 15 |
| Total | 130 | 130 |

Los nueve scripts aprobaron en una ejecucion integral.
La suite se ejecuto nuevamente despues de reforzar
los clientes HTTP, conservando los mismos resultados.

La prueba SQL 09 tambien fue aprobada por separado.

### Correcciones realizadas

Durante las primeras ejecuciones se identifico un fallo
en la recepcion del primer evento de Realtime.

Se incorporo una espera de dos segundos despues de
establecer la suscripcion y se agregaron mensajes de
diagnostico. Las ejecuciones posteriores aprobaron
las nueve comprobaciones de Realtime.

En la recuperacion de contrasena se identifico que
Supabase Auth utiliza el flujo PKCE. Se incorporo el
intercambio del codigo de autorizacion por una sesion,
utilizando el mismo cliente que solicito la recuperacion.

Se automatizo la consulta del correo mediante Mailpit,
sin imprimir codigos de autorizacion ni tokens.

### Seguridad de las conexiones

- URL base restringida al entorno local.
- Eliminacion de variables de proxy externas.
- Clientes HTTP sincronicos y asincronicos centralizados.
- Desactivacion de proxies y redirecciones automaticas.
- Validacion del destino de las solicitudes HTTP.
- Validacion de las URL publicas de Storage.
- Credenciales recibidas mediante variables de entorno.
- Exclusiones de Git verificadas.

Las ocho pruebas unitarias de configuracion y las siete
validaciones de enlaces fueron aprobadas.

### Limpieza automatica

El ejecutor identifica las cuentas temporales generadas
durante las pruebas y solicita su eliminacion mediante
PostgreSQL local.

Se verifico la limpieza tanto en ejecuciones exitosas
como en las ejecuciones fallidas observadas.

### Auditoria de datos

La auditoria realizada despues de la primera ejecucion
integral obtuvo los siguientes resultados:

| Elemento | Cantidad |
|---|---:|
| Usuarios | 2 |
| Perfiles | 2 |
| Lugares | 21 |
| Lugares activos | 21 |
| Eventos | 2 |
| Favoritos | 0 |
| Visitas | 0 |
| Buckets | 2 |
| Archivos Storage | 1 |
| Lugares con modelo 3D | 8 |

Los perfiles correspondientes al administrador y al
visitante ficticios permanecieron activos.

El unico archivo almacenado fue campus/cubo-prueba.glb.

## Limitaciones y pendientes

- La ejecucion funcional se valido en macOS.
- En Windows se realizaron comprobaciones estaticas
  y unitarias, sin ejecutar Supabase local.
- Las protecciones HTTP no constituyen un aislamiento
  absoluto de todas las conexiones de red.
- La espera de Realtime reduce el problema observado,
  pero no garantiza la ausencia de fallos de sincronizacion.
- Una interrupcion abrupta puede requerir limpieza manual.
- Los mensajes ficticios de Mailpit pueden permanecer
  en el servicio de correo local.
- Continuan pendientes los acuerdos de integracion
  con los sprints 2, 3 y 4.

No se realizaron operaciones sobre Supabase remoto.
