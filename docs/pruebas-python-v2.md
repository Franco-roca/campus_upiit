# Sprint 1 V2 - Adaptacion de pruebas funcionales

Responsable: Joel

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

## Comprobaciones funcionales previstas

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

Para incluir la recuperacion de contrasena:

    bash tests/sql/supabase_local.sh python-test --incluir-recuperacion

La recuperacion requiere obtener el enlace desde
el servicio de correo local de Supabase.

No compartir enlaces de recuperacion, tokens ni contrasenas.

## Limpieza

El comando limpiar-usuario requiere el correo exacto
de una cuenta temporal creada por las pruebas.

    bash tests/sql/supabase_local.sh limpiar-usuario CORREO_TEMPORAL

No utilizar este comando sobre cuentas reales.

## Limitaciones y pendientes

- Validar las 130 comprobaciones funcionales en Supabase local.
- Validar la prueba SQL de privacidad del historial.
- Confirmar los codigos de error de las RPC.
- Validar el mecanismo SQL de limpieza.
- Completar la limpieza automatica ante fallos.
- Automatizar completamente la recuperacion de contrasena.
- Verificar que las solicitudes HTTP no utilicen proxies externos.
- Coordinar la ejecucion funcional con Juan de Dios.
- Coordinar los contratos de integracion con los otros sprints.

No se realizaron operaciones sobre Supabase remoto.
Las comprobaciones funcionales previstas no se reportan
como aprobadas hasta obtener evidencia de su ejecucion.
