# Resultados de infraestructura - Sprint 1 V2

Responsable de esta etapa: Juan de Dios.

## 1. Inicializacion

La instancia local se inicializo correctamente
con Supabase CLI 3.5.0 y PostgreSQL 17.12.

| Verificacion | Resultado |
|---|---|
| Migraciones aplicadas | 9 de 9 |
| Contenedores activos | 7 de 7 |
| Tablas principales | 5 de 5 |
| Tablas con RLS habilitada | 5 de 5 |
| Politicas RLS de tablas | 14 |
| Politicas de Storage | 4 |
| Buckets | 2 de 2 |

## 2. Storage

| Bucket | Visibilidad | Limite |
|---|---|---|
| place-images | Publico | 5 MiB |
| place-models | Publico | 20 MiB |

Se comprobo la creacion automatica de ambos buckets
y la reejecucion del procedimiento sin duplicarlos.

Se realizo una subida autenticada de un modelo GLB
ficticio y su posterior eliminacion.

Las pruebas exhaustivas de permisos de Storage
corresponden a la siguiente etapa de validacion.

## 3. Aislamiento

Inicialmente los puertos estaban publicados en todas
las interfaces de red.

La configuracion de una red Docker personalizada
no resolvio por si sola el problema en macOS.

Se corrigio mediante la configuracion Localhost by default
de Docker Desktop.

La salida de docker ps y lsof confirmo que los puertos
55421, 55422 y 55424 quedaron restringidos a
127.0.0.1 y ::1.

Se incorporo una comprobacion automatica de los puertos
publicados por Docker al script de infraestructura.

## 4. Registro de visitas

Las pruebas SQL y de concurrencia de register_visit
terminaron correctamente.

Se verificaron:

- Permisos de ejecucion.
- Rechazo de usuarios no autenticados e inactivos.
- Rechazo de instalaciones invalidas o inactivas.
- Deduplicacion dentro de 30 segundos.
- Independencia entre usuarios, lugares y metodos.
- Privacidad del historial mediante RLS.
- Liberacion de bloqueos tras COMMIT y ROLLBACK.
- Rechazo de niveles de aislamiento incompatibles.

Cinco solicitudes equivalentes concurrentes produjeron
un registro nuevo y cuatro respuestas de duplicado
con el mismo identificador de visita.

## 5. Estadisticas administrativas

Las pruebas SQL de admin_visit_stats terminaron
sin errores.

Se verificaron:

- Restriccion a administradores activos.
- Validacion de fechas.
- Limite de 366 dias.
- Agregacion de 2600 visitas sin truncamiento.
- Coincidencia con consultas SQL independientes.
- Manejo de la zona horaria de Ciudad de Mexico.
- Ausencia de datos personales en los resultados.

## 6. Pruebas PostgREST

| Funcion | Correctas | Total |
|---|---|---|
| register_visit | 11 | 11 |
| admin_visit_stats | 7 | 7 |
| Total | 18 | 18 |

Las dos suites terminaron correctamente.

## 7. Permisos de funciones

| Funcion | SECURITY DEFINER | anon | authenticated |
|---|---|---|---|
| admin_list_users | Si | No | Si |
| admin_update_user | Si | No | Si |
| admin_visit_stats | Si | No | Si |
| register_visit | Si | No | Si |
| visit_in_dedup_window | No | No | No |

El permiso EXECUTE para authenticated no implica acceso
administrativo automatico. Las funciones administrativas
realizan comprobaciones internas de rol y estado.

## 8. Datos ficticios

La carga inicial genero correctamente:

- 21 instalaciones.
- Dos perfiles activos.
- Dos eventos.
- Un archivo GLB.
- Ocho instalaciones asociadas al modelo ficticio.

## 9. Limpieza y reconstruccion

| Elemento | Inicial | Despues de limpiar |
|---|---|---|
| Instalaciones | 21 | 21 |
| Perfiles | 2 | 0 |
| Eventos | 2 | 0 |
| Visitas | 0 | 0 |
| Buckets | 2 | 2 |
| Archivos GLB | 1 | 0 |
| Lugares con modelo | 8 | 0 |

La consulta directa de PostgreSQL confirmo estos
resultados tras la limpieza.

La carga posterior de datos termino correctamente.

## 10. Alcance de los resultados

Los resultados corresponden al entorno local de macOS.

No se realizaron pruebas contra Supabase remoto.

Las 96 comprobaciones historicas de Sprint 1 no se
contabilizan como nuevas pruebas de Sprint 1 V2.

Las pruebas Python adaptadas al entorno local
fueron completadas posteriormente por Joel y Juan de Dios.

Se validaron 130 de 130 comprobaciones funcionales,
incluyendo autenticacion, seguridad, integridad,
administracion de usuarios, Storage, Realtime y
recuperacion automatica de cuenta.

Los resultados se detallan en pruebas-python-v2.md.

Joel sera responsable de esta siguiente etapa.

## Validacion funcional Python completada

Se integraron las pruebas adaptadas por Joel y se
ejecutaron en el entorno local de Juan de Dios.

| Validacion | Resultado |
|---|---|
| Pruebas funcionales Python | 130/130 |
| Scripts funcionales | 9/9 |
| Pruebas unitarias de configuracion | 8/8 |
| Validaciones de enlaces | 7/7 |
| Privacidad del historial SQL | Correcta |
| Recuperacion automatica PKCE | Correcta |
| Limpieza de cuentas temporales | Correcta |

Los resultados detallados se encuentran en
[pruebas-python-v2.md](pruebas-python-v2.md).

Estas comprobaciones son independientes de las pruebas
SQL y API de las migraciones candidatas 010 y 011.
