# Sprint 4 - Módulo de realidad aumentada

## Información del proyecto

**Proyecto:** Guía interactiva del campus UPIIT.

**Institución:** Instituto Politécnico Nacional.

**Unidad académica:** Unidad Profesional Interdisciplinaria de Ingeniería Campus Tlaxcala.

**Materia:** Programación de Dispositivos Móviles.

**Integrantes:**

- Franz
- Diego

## 1. Objetivo

Desarrollar un módulo de realidad aumentada que permita consultar la información de los lugares del campus UPIIT y visualizar modelos tridimensionales mediante dispositivos móviles.

El módulo utiliza la infraestructura compartida de Supabase implementada durante el Sprint 1 y está preparado para integrarse con la aplicación móvil y el sistema de códigos QR desarrollados por los demás equipos.

## 2. Tecnologías utilizadas

| Tecnología | Función |
|---|---|
| HTML5 | Estructura de la interfaz |
| CSS3 | Diseño adaptable a dispositivos móviles |
| JavaScript | Lógica de funcionamiento |
| Node.js | Entorno de desarrollo |
| npm | Gestión de dependencias |
| Vite | Desarrollo y compilación |
| model-viewer | Visualización 3D y realidad aumentada |
| Supabase Auth | Autenticación de usuarios |
| Supabase Database | Consulta de lugares y perfiles |
| Supabase Storage | Almacenamiento de imágenes y modelos 3D |
| Cloudflare Tunnel | Pruebas temporales mediante HTTPS |
| Git | Control de versiones |
| GitHub | Repositorio y colaboración |

## 3. Arquitectura del módulo

El módulo WebAR funciona como una aplicación web independiente que utiliza el backend compartido del proyecto.

El flujo general de funcionamiento es el siguiente:

1. El usuario accede al módulo WebAR.
2. Inicia sesión mediante Supabase.
3. Se recupera su perfil y se comprueba que esté activo.
4. Se consulta el catálogo de lugares disponibles.
5. El usuario selecciona un lugar o recibe un identificador mediante QR.
6. Se recupera la información correspondiente desde Supabase.
7. Se carga la fotografía y el modelo tridimensional, cuando existen.
8. Se permite la visualización en realidad aumentada en dispositivos compatibles.

No fue necesario desarrollar una base de datos adicional ni modificar las políticas de seguridad establecidas durante el Sprint 1.

## 4. Estructura del módulo

```text
ar/
├── public/
├── src/
│   ├── main.js
│   ├── auth.js
│   ├── supabase.js
│   ├── places.js
│   └── style.css
├── .gitignore
├── index.html
├── package.json
├── package-lock.json
└── README.md
```

Las carpetas node_modules y dist se generan durante la instalación y compilación del proyecto.

El archivo .env.local debe crearse de manera local y no forma parte del repositorio.

### Descripción de los archivos

| Archivo | Descripción |
|---|---|
| index.html | Estructura de la interfaz, autenticación, selector de lugares y visualizador |
| main.js | Inicialización de las bibliotecas y módulos |
| supabase.js | Configuración del cliente de Supabase |
| auth.js | Autenticación, recuperación de perfiles y consulta inicial del catálogo |
| places.js | Consulta dinámica de lugares, manejo de códigos QR y contenido multimedia |
| style.css | Diseño institucional y adaptación a dispositivos móviles |
| package.json | Dependencias y comandos del proyecto |
| package-lock.json | Registro de las versiones de las dependencias |
| .gitignore | Exclusión de archivos locales y generados |
| README.md | Documentación técnica del módulo |

## 5. Requisitos

Para ejecutar el módulo se necesita:

- Git.
- Node.js y npm.
- Visual Studio Code o un editor de código equivalente.
- Navegador web actualizado.
- Conexión a internet.
- URL del proyecto compartido de Supabase.
- Publishable key del proyecto.
- Una cuenta de visitante autorizada.

Para utilizar realidad aumentada se requiere un dispositivo compatible y una conexión HTTPS cuando corresponda.

### Entorno utilizado durante el desarrollo

| Herramienta | Versión |
|---|---|
| Sistema operativo | Windows |
| Git | 2.56.0 |
| Node.js | 26.13.0 |
| npm | 11.20.0 |
| Vite | 8.4.1 |
| Cloudflared | 2026.12.0 |

## 6. Instalación del proyecto

Clonar el repositorio compartido:

```bash
git clone https://github.com/Franco-roca/campus_upiit.git
```

Entrar al repositorio:

```bash
cd campus_upiit
```

Cambiar a la rama del Sprint 4:

```bash
git switch sprint-4-ar
```

Actualizar los archivos:

```bash
git pull origin sprint-4-ar
```

Entrar al directorio del módulo:

```bash
cd ar
```

Instalar las dependencias:

```bash
npm ci
```

En Windows, si PowerShell restringe la ejecución del archivo npm.ps1, utilizar:

```powershell
npm.cmd ci
```

Las dependencias principales del módulo son:

- @google/model-viewer
- @supabase/supabase-js
- vite

Las versiones específicas se encuentran registradas en package.json y package-lock.json.

## 7. Configuración de Supabase

El proyecto utiliza la instancia compartida de Supabase configurada por Juan de Dios y Joel durante el Sprint 1.

Para establecer la conexión, crear manualmente un archivo llamado:

```text
ar/.env.local
```

Agregar las siguientes variables:

```dotenv
VITE_SUPABASE_URL=https://TU_PROYECTO.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
```

Sustituir los valores de ejemplo por la URL y la publishable key reales del proyecto.

Estos datos deben solicitarse a los responsables del Sprint 1 o recuperarse desde el panel de Supabase mediante una cuenta autorizada.

El repositorio principal contiene un archivo .env.example con la configuración de referencia del backend. Sin embargo, el módulo WebAR utiliza el prefijo VITE_ para acceder a las variables desde JavaScript.

No es necesario crear un archivo .env.example adicional dentro de ar.

### Consideraciones de seguridad

- No utilizar claves secretas.
- No utilizar la clave service_role.
- No almacenar contraseñas de usuarios en el archivo .env.local.
- No publicar el archivo .env.local en GitHub.
- Utilizar únicamente la publishable key destinada al frontend.
- Las variables con prefijo VITE_ son accesibles desde el navegador.

El archivo .env.local se encuentra excluido del control de versiones mediante la regla *.local de ar/.gitignore.

Para verificarlo, ejecutar desde la raíz del repositorio:

```powershell
git check-ignore -v ar/.env.local
```

## 8. Ejecución local

Desde el directorio ar, ejecutar:

```powershell
npm.cmd run dev
```

En sistemas donde npm funciona directamente:

```bash
npm run dev
```

Abrir la dirección indicada por Vite, normalmente:

```text
http://localhost:5173/
```

Introducir las credenciales de una cuenta autorizada.

Después de iniciar sesión, el sistema recupera el perfil del usuario y muestra los lugares activos del campus.

Si se modifica el archivo .env.local mientras Vite se encuentra ejecutándose, se recomienda reiniciar el servidor.

## 9. Autenticación de usuarios

La autenticación se realiza mediante Supabase Auth.

El módulo permite:

- Iniciar sesión mediante correo electrónico y contraseña.
- Recuperar el perfil del usuario.
- Consultar el rol asignado.
- Comprobar que el perfil se encuentre activo.
- Recuperar el catálogo de lugares disponibles.
- Cerrar sesión.
- Limpiar la información mostrada al cerrar sesión.
- Informar cuando las credenciales son incorrectas.

Actualmente la sesión no se conserva después de recargar la página.

Esta decisión se tomó durante la implementación inicial para facilitar las pruebas independientes del módulo.

La integración de la autenticación con la aplicación móvil deberá realizarse posteriormente en coordinación con el Sprint 2.

No se deben transmitir contraseñas ni tokens de autenticación mediante parámetros de URL.

## 10. Integración con la base de datos

El módulo utiliza las siguientes tablas del backend:

| Tabla | Uso |
|---|---|
| profiles | Consulta del perfil, rol y estado del usuario |
| places | Recuperación de información y contenido multimedia de los lugares |

### Campos utilizados de la tabla places

| Campo | Función |
|---|---|
| id | Identificador interno del lugar |
| name | Nombre |
| description | Descripción |
| category | Categoría |
| zone | Zona del campus |
| building | Edificio |
| floor | Planta del edificio |
| image_url | Dirección de la fotografía |
| model_url | Dirección del modelo tridimensional |
| qr_code | Identificador del código QR |
| active | Estado de disponibilidad |

El módulo consulta únicamente los lugares activos.

Se respetan las políticas de seguridad RLS implementadas durante el Sprint 1.

No se realizan modificaciones directas sobre las tablas de usuarios, favoritos, eventos o visitas.

## 11. Catálogo inicial

El backend cuenta con 21 lugares registrados inicialmente.

| Lugar | Identificador QR |
|---|---|
| Estacionamiento | estacionamiento |
| Entrada principal | entrada-principal |
| Patio principal | patio-principal |
| Entrada del edificio | entrada-edificio |
| Lobby | lobby |
| Laboratorio de electrónica | lab-electronica |
| Laboratorio de física | lab-fisica |
| Laboratorio de química | lab-quimica |
| Laboratorio de biología | lab-biologia |
| Baños de planta baja | banos-pb |
| Ventanillas | ventanillas |
| Laboratorio de cómputo 1 | lab-computo-1 |
| Laboratorio de cómputo 2 | lab-computo-2 |
| Laboratorio de cómputo 3 | lab-computo-3 |
| Sala de maestros | sala-maestros |
| Baños de planta alta | banos-pa |
| Baños del patio de maniobras | banos-patio-maniobras |
| Patio de maniobras | patio-maniobras |
| Pasillo | pasillo |
| Salones | salones |
| Salones de fondo | salones-fondo |

El catálogo se recupera directamente desde Supabase.

Por lo tanto, no es necesario modificar el código del módulo cuando se agrega un nuevo lugar activo a la base de datos.

## 12. Integración mediante códigos QR

El módulo recibe el identificador de un lugar mediante el parámetro qr de la URL.

Ejemplo:

```text
http://localhost:5173/?qr=lab-computo-1
```

Después de iniciar sesión, el módulo consulta automáticamente el lugar correspondiente.

También se incorporó un selector manual de lugares para facilitar las pruebas independientes del Sprint 4.

Cuando el usuario cambia de lugar mediante el selector, se actualiza el parámetro qr de la URL.

### Ejemplos de consulta

```text
http://localhost:5173/?qr=entrada-principal
http://localhost:5173/?qr=lab-computo-1
http://localhost:5173/?qr=lab-electronica
http://localhost:5173/?qr=lab-quimica
http://localhost:5173/?qr=lab-fisica
```

Si el identificador no existe o corresponde a un lugar no disponible, se muestra el siguiente mensaje:

```text
El lugar no existe o no está disponible.
```

La integración definitiva con el escáner de códigos QR deberá coordinarse con Soriano y Franco, responsables del Sprint 3.

El módulo recibe el identificador del QR, pero no realiza directamente el escaneo.

## 13. Almacenamiento de modelos tridimensionales

Los modelos se almacenan en el bucket place-models de Supabase Storage.

### Configuración del bucket

| Propiedad | Valor |
|---|---|
| Nombre | place-models |
| Acceso de lectura | Público |
| Tamaño máximo | 20 MB |
| Formato principal | GLB |
| Tipo MIME | model/gltf-binary |
| Tipo MIME alternativo | application/octet-stream |

Para asociar un modelo tridimensional con un lugar:

1. Obtener un archivo GLB válido.
2. Revisar el funcionamiento del modelo.
3. Comprobar su licencia y atribución.
4. Verificar que no supere el tamaño permitido.
5. Subir el archivo al bucket place-models mediante una cuenta autorizada.
6. Obtener la URL pública del archivo.
7. Registrar la URL en el campo model_url del lugar correspondiente.
8. Consultar nuevamente el lugar desde el módulo WebAR.

Ejemplo de estructura de almacenamiento:

```text
place-models/
├── laboratorio-computo/
├── laboratorio-electronica/
└── laboratorio-quimica/
```

Esta organización es una propuesta para los modelos definitivos.

No es necesario modificar el código JavaScript, HTML o CSS para incorporar nuevos modelos.

Cuando un lugar no cuenta con un modelo tridimensional, el sistema conserva disponible su ficha informativa.

## 14. Almacenamiento de fotografías

Las fotografías se recuperan mediante el campo image_url de la tabla places.

Para almacenar imágenes se utiliza el bucket place-images.

| Propiedad | Valor |
|---|---|
| Nombre | place-images |
| Acceso de lectura | Público |
| Tamaño máximo | 5 MB |
| Formatos permitidos | JPEG, PNG y WebP |

El módulo permite mostrar fotografías y modelos tridimensionales de manera independiente.

Si alguno de los recursos no se encuentra disponible, el sistema conserva la información del lugar.

Actualmente el módulo utiliza direcciones HTTPS completas para recuperar contenido multimedia.

La incorporación y validación de fotografías definitivas forma parte de las actividades pendientes.

## 15. Visualización tridimensional

Se utilizó la biblioteca model-viewer para implementar el visualizador 3D.

Las funcionalidades disponibles incluyen:

- Carga dinámica de modelos GLB.
- Rotación automática.
- Rotación manual.
- Acercamiento y alejamiento del modelo.
- Controles táctiles.
- Detección de carga correcta.
- Manejo de errores durante la carga.
- Visualización de modelos en realidad aumentada.

El visualizador permanece oculto cuando el lugar seleccionado no cuenta con un modelo asociado.

## 16. Realidad aumentada

El módulo permite colocar objetos virtuales sobre superficies físicas utilizando la cámara de un dispositivo móvil compatible.

Se configuraron los siguientes modos:

| Modo | Función |
|---|---|
| WebXR | Experiencia de realidad aumentada desde navegadores compatibles |
| Scene Viewer | Visualización de realidad aumentada en Android |
| Quick Look | Visualización de realidad aumentada en dispositivos iOS compatibles |

La disponibilidad depende del sistema operativo, navegador y características del dispositivo.

En dispositivos que no cuentan con soporte para realidad aumentada se mantiene disponible el visualizador tridimensional convencional.

La implementación actual permite colocar modelos sobre superficies físicas.

El código QR identifica el lugar, pero no realiza seguimiento espacial del marcador.

## 17. Compilación del proyecto

Para generar una versión compilada del módulo, ejecutar desde ar:

```powershell
npm.cmd run build
```

Los archivos generados se almacenan en:

```text
ar/dist/
```

Para ejecutar localmente la versión compilada:

```powershell
npm.cmd run preview -- --port 4173 --strictPort
```

La carpeta dist no se incluye en GitHub, ya que puede generarse nuevamente mediante el proceso de compilación.

Tampoco se incluye node_modules.

Durante las pruebas se obtuvo una compilación exitosa.

Vite mostró una advertencia relacionada con el tamaño del paquete JavaScript generado. Esta advertencia no impidió la compilación ni el funcionamiento del módulo.

La optimización del paquete queda como una posible mejora posterior.

## 18. Pruebas mediante HTTPS

Durante el desarrollo se utilizó Cloudflare Tunnel para acceder temporalmente al módulo desde un dispositivo móvil físico.

Este procedimiento permitió probar la realidad aumentada mediante una conexión HTTPS.

### Instalación de Cloudflare Tunnel en Windows

```powershell
winget install --id Cloudflare.cloudflared -e
```

Comprobar la instalación:

```powershell
cloudflared --version
```

Si PowerShell no reconoce el comando después de instalarlo, reiniciar Visual Studio Code o actualizar las variables de entorno de la sesión actual.

### Generación del túnel

Primero compilar el proyecto:

```powershell
npm.cmd run build
```

En una terminal ejecutar:

```powershell
cloudflared tunnel --url http://localhost:4173
```

Copiar la dirección HTTPS generada.

En una segunda terminal, dentro de ar, ejecutar:

```powershell
$url = Read-Host "Pega el enlace completo de Cloudflare"

$env:__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS = ([uri]$url).Host

npm.cmd run preview -- --port 4173 --strictPort
```

Mantener ambas terminales abiertas durante las pruebas.

Abrir la dirección HTTPS desde un teléfono compatible.

Para consultar directamente un lugar, agregar su identificador:

```text
https://DOMINIO-TEMPORAL.trycloudflare.com/?qr=lab-computo-1
```

La dirección cambia cada vez que se genera un nuevo túnel temporal.

### Consideraciones

- El túnel es público y temporal.
- No constituye el alojamiento definitivo del proyecto.
- No utilizar cuentas administrativas durante estas pruebas.
- No exponer información privada.
- Cerrar ambas terminales al finalizar las pruebas.

## 19. Pruebas funcionales realizadas

Responsable: Franz.

Fecha de validación: 5 de diciembre de 2026.

### Entorno y compilación

| Prueba | Resultado |
|---|---|
| Instalación de dependencias | Satisfactorio |
| Ejecución del servidor Vite | Satisfactorio |
| Compilación del proyecto | Satisfactorio |
| Generación del túnel HTTPS | Satisfactorio |
| Acceso desde un dispositivo móvil | Satisfactorio |

### Autenticación y conexión

| Prueba | Resultado |
|---|---|
| Conexión con Supabase | Satisfactorio |
| Inicio de sesión como visitante | Satisfactorio |
| Recuperación del perfil | Satisfactorio |
| Recuperación del rol visitor | Satisfactorio |
| Consulta de los 21 lugares | Satisfactorio |
| Rechazo de contraseña incorrecta | Satisfactorio |
| Cierre de sesión | Satisfactorio |
| Limpieza de la información al cerrar sesión | Satisfactorio |
| Solicitud de autenticación al recargar | Satisfactorio |

### Consulta dinámica de lugares

| Prueba | Resultado |
|---|---|
| Selección manual de lugares | Satisfactorio |
| Consulta del laboratorio de cómputo | Satisfactorio |
| Consulta del laboratorio de química | Satisfactorio |
| Consulta del laboratorio de electrónica | Satisfactorio |
| Consulta de la entrada principal | Satisfactorio |
| Recepción de identificadores mediante URL | Satisfactorio |
| Manejo de códigos QR inexistentes | Satisfactorio |
| Cambio rápido entre lugares | Satisfactorio |
| Visualización de lugares sin modelo 3D | Satisfactorio |

### Modelos tridimensionales y realidad aumentada

| Prueba | Resultado |
|---|---|
| Visualización inicial de un modelo externo | Satisfactorio |
| Carga de un modelo GLB en Supabase | Satisfactorio |
| Asociación de un modelo con un lugar | Satisfactorio |
| Recuperación dinámica desde Storage | Satisfactorio |
| Visualización del modelo en el navegador | Satisfactorio |
| Acceso al módulo desde el celular | Satisfactorio |
| Activación de realidad aumentada | Satisfactorio |
| Colocación del modelo en una superficie física | Satisfactorio |
| Regreso al visualizador tridimensional | Satisfactorio |

### Interfaz

| Prueba | Resultado |
|---|---|
| Aplicación de estilos institucionales | Satisfactorio |
| Adaptación a pantallas pequeñas | Satisfactorio |
| Presentación de fichas informativas | Satisfactorio |
| Conservación de las funcionalidades después del rediseño | Satisfactorio |

Los resultados corresponden a las pruebas manuales realizadas y reportadas durante el desarrollo.

Actualmente no se dispone de una suite de pruebas automatizadas para el módulo WebAR.

## 20. Prueba integral con Supabase Storage

Para comprobar la recuperación de modelos tridimensionales se utilizó temporalmente el archivo Astronaut.glb.

Fuente:

https://modelviewer.dev/shared-assets/models/Astronaut.glb

Modelo de prueba atribuido a Poly bajo licencia CC BY 2.0:

https://creativecommons.org/licenses/by/2.0/

El archivo se almacenó temporalmente en:

```text
place-models/ar-tests/Astronaut.glb
```

Se creó un registro de prueba con las siguientes características:

| Campo | Valor |
|---|---|
| Nombre | Prueba temporal WebAR - Franz |
| Identificador QR | test-ar-franz |
| Categoría | laboratorio |
| Zona | edificio_principal |
| Planta | 1 |
| Estado | Activo |

La URL pública del modelo se registró en el campo model_url.

El módulo recuperó correctamente el lugar y mostró el modelo tridimensional sin realizar modificaciones adicionales en el código.

Posteriormente se realizaron pruebas de realidad aumentada desde un dispositivo móvil mediante una conexión HTTPS.

Este modelo se utilizó exclusivamente para validar el funcionamiento técnico y no forma parte del contenido definitivo del campus.

## 21. Limpieza de los datos temporales

Después de finalizar las pruebas se eliminó el registro temporal creado en Supabase.

La consulta utilizada fue:

```sql
delete from public.places
where id = 'bc999fc5-aa2d-42bc-88e1-18d3d1d1ce17'
and qr_code = 'test-ar-franz'
and name = 'Prueba temporal WebAR - Franz'
returning id, name, qr_code;
```

La consulta devolvió una fila correspondiente al registro temporal.

Esta consulta se conserva únicamente como documentación histórica de la prueba.

No es necesario ejecutarla nuevamente.

El modelo temporal también fue retirado de Storage según la limpieza reportada.

Para comprobar el estado final del catálogo se utilizó:

```sql
select
    count(*) as total_lugares,
    count(*) filter (where active) as lugares_activos,
    count(*) filter (
        where qr_code = 'test-ar-franz'
    ) as registros_temporales
from public.places;
```

### Resultado obtenido

| Lugares totales | Lugares activos | Registros temporales |
|---|---|---|
| 21 | 21 | 0 |

El catálogo regresó a su cantidad original de lugares.

No se modificaron las migraciones, tablas ni políticas de seguridad del Sprint 1.

## 22. Manejo de errores

Durante la implementación se contemplaron los siguientes escenarios:

| Escenario | Comportamiento |
|---|---|
| Credenciales incorrectas | Se informa el error de autenticación |
| Usuario desactivado | Se rechaza el acceso al catálogo |
| Configuración de Supabase inválida | Se informa el problema de configuración |
| QR inexistente | Se informa que el lugar no está disponible |
| Lugar inactivo | No se recupera como lugar disponible |
| Lugar sin fotografía | Se mantiene la ficha informativa |
| Lugar sin modelo | Se informa que no cuenta con modelo 3D |
| Error de carga del modelo | Se informa el error y se oculta el visualizador |
| Error al recuperar información | Se informa que la consulta no pudo completarse |
| Dispositivo sin soporte AR | Se mantiene la visualización 3D |
| Cambio rápido de lugar | Se descartan las respuestas de consultas anteriores |
| Cierre de sesión | Se limpia el catálogo y la información recuperada |

No todos los escenarios anteriores han sido probados individualmente en condiciones controladas.

Las pruebas verificadas se encuentran registradas en la sección de validación funcional.

## 23. Seguridad

El módulo utiliza las políticas de seguridad del backend compartido.

Las principales consideraciones son:

- Autenticación mediante Supabase Auth.
- Comprobación del estado del perfil.
- Consulta de lugares activos.
- Uso de la publishable key del proyecto.
- Exclusión de archivos de configuración local de Git.
- Validación de direcciones HTTPS para contenido multimedia.
- Presentación de información mediante textContent.
- Limpieza de datos al cerrar sesión.
- Control de consultas pendientes al cambiar de lugar.

El acceso a la base de datos depende de las políticas RLS implementadas durante el Sprint 1.

El módulo no realiza escrituras directas sobre la tabla visits.

El registro de visitas deberá coordinarse con el Sprint 3 para utilizar un mecanismo autorizado y evitar registros duplicados.

## 24. Limitaciones actuales

- La sesión no se conserva después de recargar la página.
- La autenticación compartida con la aplicación móvil está pendiente.
- Los modelos definitivos del campus todavía deben incorporarse.
- La recuperación de fotografías definitivas requiere validación.
- No se ha comprobado la compatibilidad con todos los dispositivos Android e iOS.
- El QR identifica el lugar, pero no realiza seguimiento espacial del marcador.
- El contenido se actualiza cuando se vuelve a consultar el lugar.
- No se implementó una suscripción Realtime dentro del módulo.
- La integración con el escáner físico de códigos QR está pendiente.
- El registro de visitas depende de la implementación del Sprint 3.
- El alojamiento HTTPS definitivo está pendiente.
- La optimización del paquete JavaScript queda como una posible mejora.
- Las pruebas realizadas hasta el momento son manuales.

## 25. Trabajo realizado por Franz

Durante la primera etapa del Sprint 4 se realizó lo siguiente:

- Configuración del entorno de desarrollo en Windows.
- Creación y publicación de la rama sprint-4-ar.
- Instalación de Vite y dependencias.
- Organización de la estructura del módulo WebAR.
- Implementación del visualizador tridimensional.
- Configuración de los modos de realidad aumentada.
- Pruebas iniciales desde un dispositivo físico.
- Configuración de un túnel HTTPS.
- Conexión con el backend compartido de Supabase.
- Implementación de autenticación.
- Recuperación del perfil del usuario.
- Consulta dinámica del catálogo.
- Integración mediante identificadores QR.
- Implementación del selector manual de lugares.
- Recuperación de información y contenido multimedia.
- Manejo de errores y contenido faltante.
- Implementación del diseño institucional.
- Adaptación a dispositivos móviles.
- Pruebas de integración con Supabase Storage.
- Pruebas integrales de realidad aumentada.
- Limpieza de los registros temporales.
- Elaboración de la documentación técnica.

## 26. Actividades pendientes para Diego

Durante la segunda etapa del Sprint 4 se deberán completar las siguientes actividades:

### Contenido tridimensional

- Seleccionar los lugares que tendrán modelos 3D.
- Obtener modelos GLB representativos de las instalaciones.
- Verificar las licencias correspondientes.
- Registrar las atribuciones de los modelos.
- Optimizar el tamaño de los archivos cuando sea necesario.
- Subir los modelos definitivos a Supabase Storage.
- Asociar los modelos con los lugares correspondientes.
- Incorporar fotografías en coordinación con el Sprint 2.

### Validación

- Comprobar la carga de todos los modelos definitivos.
- Verificar la recuperación de fotografías.
- Realizar pruebas complementarias en dispositivos móviles.
- Comprobar la compatibilidad de realidad aumentada.
- Registrar evidencias de funcionamiento.
- Corregir los problemas detectados.

### Integración

- Coordinar la apertura del módulo desde la aplicación móvil.
- Coordinar la autenticación compartida con el Sprint 2.
- Coordinar la recepción de identificadores con el Sprint 3.
- Coordinar el registro de visitas y estadísticas.
- Definir el alojamiento HTTPS definitivo.
- Comprobar la comunicación entre los componentes del proyecto.

### Entrega

- Actualizar la documentación con los resultados finales.
- Registrar los cambios en GitHub.
- Preparar el Pull Request del Sprint 4.
- Participar en la integración general del proyecto.
- Preparar la demostración y presentación final.

## 27. Acuerdos con los demás equipos

| Equipo | Actividad de coordinación |
|---|---|
| Sprint 1 - Juan de Dios y Joel | Configuración del backend y políticas de seguridad |
| Sprint 2 - Zahir, Cris y Edna | Aplicación móvil, panel administrativo, autenticación y gestión de contenido |
| Sprint 3 - Soriano y Franco | Códigos QR, mapa y registro de visitas |
| Sprint 4 - Franz y Diego | Realidad aumentada, modelos tridimensionales, validación e integración |

La implementación del módulo se realizó de manera independiente para permitir el desarrollo paralelo de los diferentes sprints.

La integración definitiva deberá realizarse mediante acuerdos entre los equipos, evitando duplicar funcionalidades.

## 28. Control de versiones

Repositorio:

https://github.com/Franco-roca/campus_upiit

Rama de desarrollo:

```text
sprint-4-ar
```

Los cambios del módulo se encuentran organizados dentro de la carpeta ar.

Los archivos locales de configuración y las dependencias generadas no deben incluirse en los commits.

Se debe continuar el desarrollo sobre la rama sprint-4-ar hasta completar las actividades correspondientes al Sprint 4.

La integración con main deberá coordinarse con los responsables del repositorio.

## 29. Referencias técnicas

- Documentación de Vite: https://vite.dev/
- Documentación de model-viewer: https://modelviewer.dev/
- Documentación de Supabase: https://supabase.com/docs
- Supabase JavaScript: https://supabase.com/docs/reference/javascript/introduction
- Cloudflare Tunnel: https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/
- Documentación de Git: https://git-scm.com/doc

## 30. Conclusión

Durante la primera etapa del Sprint 4 se implementó un módulo WebAR funcional conectado con la infraestructura compartida del proyecto.

El sistema permite autenticar usuarios, recuperar la información de los lugares del campus, consultar registros mediante identificadores QR y visualizar modelos tridimensionales almacenados en Supabase.

Las pruebas realizadas permitieron validar la visualización de modelos y su colocación en el entorno físico mediante un dispositivo móvil compatible.

La implementación constituye una base funcional para incorporar los modelos definitivos y continuar con la integración de la aplicación móvil, el panel administrativo y el sistema de códigos QR.

Las actividades restantes serán desarrolladas durante la segunda etapa del Sprint 4 y la integración general del proyecto.
---

## Integración de modelos 3D y despliegue - Diego

### Objetivo

Complementar el módulo WebAR desarrollado por Franz mediante
la incorporación de modelos tridimensionales representativos
de las instalaciones del campus UPIIT.

### Actividades realizadas

- Configuración del entorno de desarrollo.
- Validación de la conexión con Supabase.
- Obtención de modelos tridimensionales en formato GLB.
- Validación estructural y visual de los modelos.
- Desarrollo de un visualizador temporal de pruebas.
- Almacenamiento de modelos en Supabase Storage.
- Asociación de modelos con los lugares del campus.
- Corrección del modelo del laboratorio de biología.
- Pruebas de realidad aumentada en dispositivos móviles.
- Configuración temporal de HTTPS mediante Cloudflare.
- Despliegue del módulo WebAR en Vercel.
- Incorporación de créditos y licencias.

### Modelos incorporados

| Archivo | Lugares asociados |
|---|---|
| computadora.glb | Laboratorios de cómputo 1, 2 y 3 |
| escritorio.glb | Salones y salones de fondo |
| microscopio-v2.glb | Laboratorio de biología |
| osciloscopio.glb | Laboratorio de electrónica |
| pendulo.glb | Laboratorio de física |

Los modelos representan equipamiento característico de los
lugares y no reproducciones exactas de las instalaciones.

### Almacenamiento

Los archivos definitivos se encuentran en Supabase Storage,
dentro del bucket place-models y la carpeta campus.

La asociación se realiza mediante el campo model_url
de la tabla places.

No fue necesario modificar la estructura de la base de datos
ni las políticas de seguridad implementadas en el Sprint 1.

### Resultados obtenidos

| Concepto | Resultado |
|---|---|
| Lugares registrados | 21 |
| Lugares activos | 21 |
| Modelos 3D definitivos | 5 |
| Lugares con modelo 3D | 8 |
| Lugares sin modelo 3D | 13 |
| Pruebas de realidad aumentada reportadas | 5 de 5 |
| Despliegue HTTPS | Satisfactorio |

### Despliegue en producción

El módulo fue publicado mediante Vercel CLI utilizando
los archivos compilados por Vite.

URL de producción:

https://campus-upiit-ar.vercel.app

Ejemplo de acceso mediante identificador QR:

https://campus-upiit-ar.vercel.app/?qr=lab-biologia

El despliegue no depende de un servidor local ni de
un túnel temporal de Cloudflare.

Las actualizaciones del código requieren una nueva
compilación y un despliegue manual en Vercel.

### Licencias

Las fuentes y licencias de los modelos utilizados
se encuentran documentadas en CREDITOS.md.

### Actividades pendientes de integración

- Recuperación y validación de fotografías del Sprint 2.
- Integración con la aplicación móvil.
- Integración con el escáner QR del Sprint 3.
- Coordinación de la autenticación entre aplicaciones.
- Coordinación del registro de visitas.
- Pruebas integrales del sistema.
- Documentación y presentación final del proyecto.

Estas actividades deberán realizarse en coordinación
con los demás integrantes del equipo.

### Conclusión

El módulo de realidad aumentada se encuentra implementado,
desplegado y validado de manera independiente.

La infraestructura desarrollada permite recuperar información
y modelos tridimensionales directamente desde Supabase.

El módulo está disponible para continuar con la integración
general de los componentes del proyecto.


---

## Integracion y validacion de modelos 3D - Sprint 4 V2

Responsable: Diego.

### Objetivo

Validar los modelos tridimensionales incorporados durante
la primera entrega del Sprint 4 con las nuevas correcciones
del modulo WebAR desarrolladas por Franz.

Adicionalmente, se automatizo la integracion de los modelos
en Supabase local para facilitar la reproduccion de las
pruebas por parte de los integrantes del equipo.

### Actividades realizadas

- Actualizacion del repositorio con el commit 185263d.
- Recuperacion de los cinco modelos GLB originales.
- Validacion de las cabeceras glTF version 2.0.
- Generacion de huellas digitales SHA-256.
- Configuracion de WSL 2 y Docker Desktop.
- Implementacion del entorno local del Sprint 1 V2.
- Verificacion del aislamiento de los puertos de Docker.
- Carga de modelos definitivos en Supabase Storage local.
- Verificacion de integridad despues de la descarga.
- Asociacion de los modelos con ocho instalaciones.
- Pruebas de visualizacion tridimensional.
- Pruebas fisicas de realidad aumentada en Android.
- Automatizacion de la integracion local.

### Entorno de pruebas

| Componente | Configuracion |
|---|---|
| Sistema operativo | Windows |
| Node.js | 24.23.0 |
| npm | 11.21.3 |
| Docker | 29.10.1 |
| Docker Compose | 5.8.1 |
| Supabase CLI | 3.5.0 |
| Backend local | Sprint 1 V2, commit be461d3 |
| API local | http://127.0.0.1:55421 |
| Servidor WebAR | http://127.0.0.1:5173 |
| Dispositivo movil | Xiaomi Redmi Note 9S |
| Navegador movil | Google Chrome |
| Conexion movil | USB mediante ADB reverse |

### Validacion de los modelos

| Archivo | Bytes | Cabecera GLB | SHA-256 |
|---|---:|---|---|
| computadora.glb | 1808120 | Correcta | Correcto |
| escritorio.glb | 1269316 | Correcta | Correcto |
| microscopio-v2.glb | 1662612 | Correcta | Correcto |
| osciloscopio.glb | 2537808 | Correcta | Correcto |
| pendulo.glb | 1509276 | Correcta | Correcto |

La validacion SHA-256 permitio comprobar que los archivos
recuperados desde Storage eran identicos a los originales.

### Asociacion de instalaciones

| Identificador QR | Modelo |
|---|---|
| lab-computo-1 | computadora.glb |
| lab-computo-2 | computadora.glb |
| lab-computo-3 | computadora.glb |
| lab-electronica | osciloscopio.glb |
| lab-biologia | microscopio-v2.glb |
| lab-fisica | pendulo.glb |
| salones | escritorio.glb |
| salones-fondo | escritorio.glb |

### Automatizacion

Se incorporaron los siguientes archivos:

- integrar-modelos-local.ps1
- integracion-modelos-local.sql

El script PowerShell valida los archivos GLB, comprueba
el aislamiento del entorno local, autentica al administrador
de pruebas, carga los modelos y verifica su integridad.

Posteriormente, el script SQL realiza las asociaciones
mediante una transaccion y comprueba los ocho resultados.

El procedimiento fue ejecutado correctamente sobre un
entorno que ya contenia los modelos, sin generar registros
adicionales de lugares.

### Reproduccion del procedimiento

Requisitos:

- Docker Desktop en funcionamiento.
- Entorno Supabase local del Sprint 1 V2.
- Catalogo y usuarios locales de integracion preparados.
- Los cinco archivos GLB originales.
- PowerShell y Git Bash.

Desde la carpeta ar, ejecutar:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\integrar-modelos-local.ps1" -ModelsDir "RUTA_DE_MODELOS" -IntegrationDir "RUTA_DE_INTEGRACION"
```

Las rutas deben corresponder a las carpetas de cada
integrante del equipo.

Las credenciales se recuperan del entorno local y no
se encuentran escritas directamente en los scripts.

Los archivos GLB se proporcionan por separado del
repositorio, junto con sus creditos correspondientes.

### Pruebas fisicas

Las pruebas fueron realizadas por Diego en un Xiaomi
Redmi Note 9S mediante Google Chrome y conexion USB.

| Modelo | Visualizacion 3D | Realidad aumentada |
|---|---|---|
| Computadora | Correcta | Correcta |
| Escritorio | Correcta | Correcta |
| Microscopio | Correcta | Correcta |
| Osciloscopio | Correcta | Correcta |
| Pendulo de Newton | Correcta | Correcta |

Durante las pruebas se revisaron visualmente los colores,
materiales, orientacion, escala y colocacion de los modelos
sobre superficies reales.

Los resultados corresponden a las pruebas fisicas
reportadas por el responsable.

### Resultados finales del entorno local

| Concepto | Resultado |
|---|---:|
| Lugares registrados | 21 |
| Lugares con modelo | 8 |
| Modelos definitivos unicos | 5 |
| Lugares sin modelo | 13 |
| Archivos definitivos verificados | 5 |
| Aislamiento de puertos | Correcto |

### Seguridad

Durante esta etapa no se realizaron modificaciones
en Supabase remoto ni en el despliegue de Vercel.

El primer arranque fue detenido por la comprobacion de seguridad.
Tras configurar Docker Desktop, se verifico el aislamiento
de los puertos antes de cargar los datos.

No se incorporaron contrasenas, tokens ni claves
privadas al repositorio.

### Rendimiento de descarga de los modelos

Se realizaron cinco descargas consecutivas de cada
modelo desde Supabase Storage local, utilizando
PowerShell y Measure-Command.

En total se completaron 25 descargas.

| Modelo | Pruebas | Promedio (ms) | Minimo (ms) | Maximo (ms) |
|---|---:|---:|---:|---:|
| computadora.glb | 5 | 1464.56 | 1376.40 | 1579.10 |
| escritorio.glb | 5 | 1063.00 | 1025.88 | 1091.89 |
| microscopio-v2.glb | 5 | 1686.22 | 1597.41 | 1839.34 |
| osciloscopio.glb | 5 | 2183.08 | 2092.50 | 2296.19 |
| pendulo.glb | 5 | 1299.37 | 1210.81 | 1382.10 |

El promedio general fue de 1539.25 milisegundos.

El escritorio escolar registro el menor tiempo
promedio de descarga, mientras que el osciloscopio
presento el mayor tiempo promedio.

Todas las descargas finalizaron en menos de
2.3 segundos.

Los resultados corresponden exclusivamente al entorno
local e incluyen el procesamiento de las solicitudes
en PowerShell. No representan el tiempo de renderizado
en dispositivos moviles ni el rendimiento en produccion.

### Prueba final de reproducibilidad

Se ejecuto nuevamente el procedimiento automatizado
de integracion de modelos en Supabase local.

La transaccion SQL finalizo correctamente y se
obtuvieron los siguientes resultados:

| Concepto | Resultado |
|---|---:|
| Lugares registrados | 21 |
| Lugares con modelo | 8 |
| Modelos unicos | 5 |
| Lugares sin modelo | 13 |
| Transaccion SQL | Correcta |

La automatizacion permite establecer las asociaciones
sin realizar modificaciones manuales en cada lugar.

Esta validacion se realizo sobre una instancia local
existente. No equivale a una instalacion completamente
nueva de Supabase.

### Actividades pendientes

- Validacion adicional desde una instancia completamente nueva.
- Integracion completa con Flutter y el escaner QR.
- Coordinacion del despliegue definitivo mediante HTTPS.
- Integracion general y presentacion del proyecto.

### Conclusion

Las pruebas realizadas permitieron comprobar que los cinco
modelos tridimensionales definitivos son compatibles con
las correcciones del modulo WebAR del Sprint 4 V2.

La automatizacion facilita la reproduccion de las pruebas
locales y reduce las operaciones manuales necesarias para
integrar los modelos en Supabase.
