# Mapas interactivos UPIIT — Sprint 3 (prototipo)

Prototipo independiente, sin dependencias (HTML, CSS, JS y SVG nativos).
Estado: **etapa gráfica y etapa de coordenadas terminadas.** Los 21 lugares tienen coordenadas definitivas v1, asignadas a mano con el editor (`data/map_coordinates.json` y `exports/update_map_coordinates.sql`, sin aplicar todavía en Supabase). Los cinco mapas están aprobados como **planos esquemáticos** de orientación: no son planos arquitectónicos ni topográficos. Las dimensiones siguen siendo aproximadas y hay discrepancias pendientes de verificación física, documentadas más abajo para cada plano.

### Planos y versiones

| Vista | Archivo | viewBox (congelado) | Coordenadas | Geometría aprobada | Commit | Lugares oficiales |
|---|---|---|---|---|---|---|
| Mapa general | `svg/campus_general.svg` | `0 0 920 630` | Sin coordenadas de lugares (solo navegación) | v2 · navegación esquemática, sin escala geográfica | f45268b | 0 (no duplica lugares) |
| Planta baja | `svg/planta_baja.svg` | `0 0 640 740` | v1 · 7/7 asignadas | v2 (revisión visual) + revisión gráfica 1 (nota) | e17ac41 | 7 |
| Planta alta | `svg/planta_alta.svg` | `0 0 640 780` | v1 · 6/6 asignadas | v3 (oficinas uniformes) | 769ed48 | 6 |
| Zona exterior | `svg/exterior.svg` | `0 0 1000 560` | v1 · 3/3 asignadas | v5 (rampa pegada al patio) | e36520a | 3 |
| Patio de maniobras | `svg/patio_maniobras.svg` | `0 0 1000 320` | v1 · 5/5 asignadas | v2 (Salones en U) | 183c9cc | 5 |

Total: **21 lugares oficiales** (7 / 6 / 3 / 5), los mismos de `supabase/seed.sql`. El encabezado del visor marca las vistas aprobadas como **"Plano esquemático"**.

## Uso

```bash
node scripts/serve-maps.mjs          # http://127.0.0.1:8080/
node scripts/serve-maps.mjs 8081     # otro puerto si 8080 está ocupado
```

El servidor (`scripts/serve-maps.mjs`):

- usa solo módulos estándar de Node;
- escucha únicamente en `127.0.0.1`;
- sirve exclusivamente `maps/` con GET/HEAD;
- rechaza archivos ocultos, `..`, barras invertidas, bytes nulos, enlaces simbólicos que salgan de `maps/` y extensiones fuera de una lista permitida;
- no lista directorios.

Abrir `index.html` directamente con `file://` no funciona, porque el visor carga el SVG con `fetch`.

El selector del encabezado alterna entre **Mapa general**, **Planta baja**, **Planta alta**, **Zona exterior** y **Patio de maniobras**. El visor abre el Mapa general por defecto.

En el Mapa general, un clic sobre una zona (o Enter/espacio con el foco en ella) abre su plano: "Patio de maniobras", "Zona exterior", y los botones "Planta alta" y "Planta baja" dentro del edificio. Arrastrar el mapa lo desplaza sin navegar. El panel lateral lista las cuatro zonas con su número de lugares oficiales e indica que se puede seleccionar una zona para abrir su plano. En esta vista la **cuadrícula de 1 m está deshabilitada** y la lectura en metros muestra "no aplica", porque la relación métrica entre zonas no está verificada. El selector y la navegación desde el mapa actualizan `?vista=`. También se puede abrir una planta directamente con `?vista=planta_alta` (la URL solo lleva el identificador de la vista, nunca tokens).

Al cambiar de planta, el visor:

- carga el SVG correspondiente;
- actualiza el título y el estado del viewBox;
- muestra solo los lugares oficiales de esa planta;
- reinicia el zoom, el desplazamiento y el resaltado;
- calcula las coordenadas con el viewBox de esa planta.

La configuración de cada vista (SVG, zona, planta, viewBox, origen, escala y lugares esperados) está en `data/places.json → vistas`, que es la única fuente.

## Estructura

| Archivo | Contenido |
|---|---|
| `svg/planta_baja.svg` | Planta baja: geometría base editable, por capas, **sin marcadores** (coordenadas v1) |
| `svg/planta_alta.svg` | Planta alta: mismo estilo, capas y simbología, **sin marcadores** (coordenadas v1) |
| `svg/exterior.svg` | Zona exterior (patio principal), versión 5: mismo estilo, **sin marcadores** (coordenadas v1) |
| `svg/patio_maniobras.svg` | Patio de maniobras y salones: mismo estilo visual, **sin marcadores**, compatible con flutter_svg (coordenadas v1) |
| `svg/campus_general.svg` | Mapa general de navegación: geometría simplificada derivada de los cuatro planos, **sin `data-qr`**, compatible con flutter_svg (aprobado para navegación esquemática) |
| `editor-nucleo.js` | Núcleo del editor de coordenadas: lógica pura sin DOM (normalización, validación, progreso, importación, exportación JSON y SQL). Se usa igual en el navegador y en las pruebas de Node |
| `editor.js` | Interfaz del modo Edición: marcadores, panel, borrador en localStorage, deshacer, importación y exportación |
| `../tests/maps/editor.test.mjs` | Pruebas sin dependencias: `node --test tests/maps/` |
| `index.html`, `visor.css`, `visor.js` | Visor: plano completo, zoom (rueda, pellizco, botones, teclas), desplazamiento, coordenadas del cursor, cuadrícula de 1 m, resaltado de los lugares oficiales |
| `data/places.json` | Copia de solo lectura de los 21 lugares de `supabase/seed.sql`, con clave `qr_code` y `map_x/map_y` en `null`. Es el catálogo de referencia del editor; las coordenadas definitivas viven en `map_coordinates.json` |
| `data/map_coordinates.json` | **Coordenadas definitivas v1** de los 21 lugares, exportadas por el editor el 2026-12-07 (asignación manual). Fuente de verdad de `map_x/map_y` para Supabase y la futura app Flutter |
| `exports/update_map_coordinates.sql` | SQL revisable generado por el editor con esas mismas coordenadas. **No se ha ejecutado** |
| `../tests/maps/coordenadas.test.mjs` | Pruebas de las coordenadas definitivas (catálogo, rangos, viewBox, JSON = SQL, estructura del SQL) |
| `../scripts/serve-maps.mjs` | Servidor local de pruebas |
| `flutter/svg/*.svg` | **Derivados** de los cinco planos para flutter_svg (generados, no editar a mano) |
| `flutter/campus_map_views.json` | Configuración generada de las cinco vistas (viewBox, assets, zonas de navegación del mapa general, coordenadas de respaldo) |
| `flutter/campus_map_views.dart` | La misma configuración como constantes Dart, lista para copiar a `mobile/lib/features/map/data/` |
| `../scripts/generar-svg-flutter.mjs` | Generador reproducible de `flutter/` a partir de `svg/` y `data/` (`--comprobar` verifica que esté al día) |
| `../scripts/extraer-metricas-roboto.mjs`, `../scripts/datos/roboto-metricas.json` | Anchos de Roboto y caracteres sin glifo, para colocar las figuras que sustituyen a ▸ ↑ ↓ ↕ |
| `../scripts/sincronizar-mapa-flutter.mjs` | Copia `flutter/svg/` y `campus_map_views.dart` a `mobile/` y comprueba que las 21 coordenadas corresponden 1:1, por `qr_code`, con el catálogo local de Sprint 2 (`--comprobar` verifica la sincronización) |
| `comparar-flutter.html`, `comparar-flutter.js` | Comparación visual píxel a píxel entre originales y derivados (http://127.0.0.1:8080/comparar-flutter.html) |
| `../tests/maps/svg-flutter.test.mjs` | Pruebas de los derivados y de la configuración |

### Capas del SVG

En planta alta se añaden `#capa-barandales`, `#mural-huelum` y `#ventanillas-atencion`. Ninguna planta tiene `#capa-bordes`.

- `#capa-espacios`
- `#capa-escaleras`
- `#capa-bordes`
- `#contorno`
- `#capa-puertas`
- `#capa-etiquetas`
- `#escala`

Los 7 espacios oficiales de planta baja llevan `data-qr`: `entrada-edificio` (puerta), `lobby`, `lab-electronica`, `lab-fisica`, `lab-quimica`, `lab-biologia` y `banos-pb`. Ningún otro espacio lleva `data-qr`. El salón 104, Enfermería, Red de Género, Recursos Financieros, los salones 101–103, las escaleras, la rampa y los escalones son solo visuales.

Los 6 espacios oficiales de planta alta llevan `data-qr`: `ventanillas`, `lab-computo-1`, `lab-computo-2`, `lab-computo-3`, `sala-maestros` y `banos-pa`. El resto de los espacios de planta alta son solo visuales: consultorio, oficinas, Dirección, salón 111, el vacío, el mural y las escaleras.

Los 5 espacios oficiales del patio de maniobras llevan `data-qr`: `patio-maniobras` (patio), `banos-patio-maniobras` (baños), `pasillo` (pasillo principal de ≈27 m), `salones` (primer bloque, en el propio polígono en U) y `salones-fondo` (bloque del fondo, en un rectángulo sin relleno que abarca sus dos filas y su pasillo central). Escalera, filas de aulas, zona de mesas y punto de reunión son solo visuales.

**Resaltado:** el visor resalta cada lugar con una copia de su propia geometría en la capa dinámica, así que sigue el contorno real (patio, rampa, polígonos). Si el lugar es un grupo sin una forma principal (por ejemplo, la entrada principal del campus), usa el rectángulo envolvente. Los SVG y los sistemas de coordenadas no cambian.

La capa interactiva (resaltado, y en el futuro los marcadores) vive en el visor, en `#capa-dinamica`, separada del SVG base.

## Coordenadas

- `map_x = x / ancho_viewBox` y `map_y = y / alto_viewBox`, respecto al **viewBox completo de la planta correspondiente**, márgenes incluidos. Origen arriba a la izquierda.
- El visor inserta el SVG base en identidad y calcula la posición con la inversa de `getScreenCTM()`. Por eso el resultado no depende del zoom, del desplazamiento ni del `preserveAspectRatio`.
- Escala esquemática: 20 unidades = 1 m en ambas plantas.
- **Planta baja: sistema de coordenadas v1 CONGELADO.**

  | Parámetro | Valor |
  |---|---|
  | viewBox | `0 0 640 740` (min-x 0, min-y 0, ancho 640, alto 740) |
  | Origen del edificio | (40, 40) unidades: grupo `#edificio` con `translate(40 40)` |
  | Escala esquemática | 20 unidades = 1 m |
  | Edificio | 560 × 660 unidades (≈ 28 × 33 m esquemáticos) |
  | Fórmula | `map_x = x / 640`, `map_y = y / 740` |

  No se deben cambiar el viewBox, el origen ni la escala. Si en algún momento hiciera falta, se crearía una versión 2 y habría que recalcular cualquier coordenada guardada. `places.json` lo marca con `viewBox_congelado: true` y `coordenadas_version: 1`. `map_x` y `map_y` siguen vacíos hasta que exista el editor de coordenadas.
- **Planta alta: sistema de coordenadas v1 CONGELADO.**

  | Parámetro | Valor |
  |---|---|
  | viewBox | `0 0 640 780` |
  | Origen del edificio | (40, 80) unidades: deja 4 m de margen superior para la escalera exterior |
  | Escala esquemática | 20 unidades = 1 m |
  | Edificio | 560 × 660 unidades (≈ 28 × 33 m, el mismo marco que planta baja) |
  | Fórmula | `map_x = x / 640`, `map_y = y / 780` |

  Las mismas reglas que en planta baja: no se cambian el viewBox, el origen ni la escala sin crear una versión 2. `places.json` lo marca con `viewBox_congelado: true` y `coordenadas_version: 1`. `map_x` y `map_y` siguen vacíos.

- **Referencia geométrica común:** las dos plantas usan el mismo marco del edificio, de 28 × 33 m con la misma escala. Dentro del grupo `#edificio`, una coordenada local representa el mismo punto físico en las dos plantas. Para pasar de planta baja a planta alta en coordenadas del viewBox: `(x, y)_PA = (x, y)_PB + (0, 40)`. Las escaleras principal y secundaria tienen exactamente las mismas coordenadas locales en las dos plantas, y una comprobación automática lo verifica.
- **Zona exterior: sistema de coordenadas v1 CONGELADO.**

  | Parámetro | Valor |
  |---|---|
  | viewBox | `0 0 1000 560` |
  | Origen de la zona | (40, 80) unidades: grupo `#zona` con `translate(40 80)`; es la esquina superior izquierda de la caja del patio |
  | Escala esquemática | 8 unidades = 1 m (distinta de las plantas, que usan 20) |
  | Región | Patio ≈ 106 × 37 m de caja envolvente: la silueta de la versión 1 (referencia del levantamiento: 107 × 35 m). La rampa y la carretera quedan fuera del patio, abajo |
  | Fórmula | `map_x = x / 1000`, `map_y = y / 560` |

  Las mismas reglas que en las plantas: no se cambian el viewBox, el origen ni la escala sin crear una versión 2. `places.json` lo marca con `viewBox_congelado: true` y `coordenadas_version: 1`. `map_x` y `map_y` siguen vacíos.

- **Patio de maniobras: sistema de coordenadas v1 CONGELADO.**

  | Parámetro | Valor |
  |---|---|
  | viewBox | `0 0 1000 320` |
  | Origen de la zona | (40, 50) unidades: grupo `#zona` con `translate(40 50)`; es la esquina superior izquierda de la región |
  | Escala esquemática | 9 unidades = 1 m |
  | Región | ≈ 101.4 × 18 m (salones y patio); el edificio se dibuja debajo como referencia |
  | Referencia común con el edificio | La esquina noroeste del edificio está en (73.4, 18) m de la zona: `x_edificio = X − 73.4`, `y_edificio = Y − 18` |
  | Fórmula | `map_x = x / 1000`, `map_y = y / 320` |

  Las mismas reglas que en las otras vistas: no se cambian el viewBox, el origen ni la escala sin crear una versión 2. `places.json` lo marca con `viewBox_congelado: true` y `coordenadas_version: 1`. `map_x` y `map_y` siguen vacíos.

  La zona exterior no comparte marco con el edificio. Las coordenadas de cada vista solo valen para su propio viewBox.
- Abrir el mapa no registra visitas ni escribe en Supabase.

## Decisiones geométricas (planta baja)

Fuentes: croquis original `references/planta_baja.webp` (distribución, lados y puertas) y medidas de `MAP_SPEC.md`. **El croquis no está a escala**, así que las medidas escritas mandan en las dimensiones generales y el croquis manda en la distribución.

Ejes en metros desde la esquina superior izquierda del edificio. Arriba del dibujo es el lado del patio de maniobras. La orientación geográfica es desconocida, por lo que **no hay flecha de norte**.

| Elemento | x (m) | y (m) | Base |
|---|---|---|---|
| Contorno del edificio | 0–28 | 0–33 | Suma de medidas (aprox.) |
| Pasillo 3 (izquierda) | 0–3 | 0–26 | 3 m de ancho (MAP_SPEC); junto a la zona de mesas queda ≈1.5 m libre |
| Salones 101 / 102 | 3–9 / 9–17 | 0–5 | Distribución del croquis; anchos **esquemáticos** (ver v2) |
| Pasillo 2 | 3–17 | 5–8 | 3 m (supuesto, igual que P1 y P3) |
| Salones 103 / 104 | 3–9 / 9–17 | 8–13 | Igual que 101 / 102 |
| Zona de mesas | 1.5–9 | 13–26 | 13 m de largo (MAP_SPEC); se extiende a la izquierda del 103 (croquis); ancho **esquemático** |
| Lab. Física / Electrónica | 9–17 | 13–19.5 / 19.5–26 | Mismo tamaño que Química y Microbiología (revisión v2) |
| Pasillo 1 (derecha) | 17–20 | 0–26 | 3 m de ancho |
| Enfermería | 20–28 | 0–4.5 | Sin medidas; mayor que Red de Género (revisión v2) |
| Red de Género | 20–28 | 4.5–7 | Sin medidas; más pequeña que Enfermería, frente al inicio de P2 |
| Baños PB | 20–28 | 7–13 | 6 × 8 m (MAP_SPEC), conservado |
| Química / Microbiología (Biología) | 20–28 | 13–19.5 / 19.5–26 | Mismo tamaño que Física y Electrónica |
| Lobby = explanada | 0–20 | 26–33 | 20 × 7 m (MAP_SPEC), conservado, más una franja hasta la escalera |
| Recursos Financieros | 20–28 | 26–29.5 | Sin medidas; posición según croquis |
| Separación Rec. Fin. / escalera | 20–28 | 29.5–30.3 | Pequeña separación visible en el croquis (circulación del lobby) |
| Escalera ↕ | 24.5–28 | 30.3–33 | Esquina inferior derecha del croquis; tamaño sin medir |
| Entrada del edificio | 17.75–19.25 | 33 | Centro de la puerta a 6 m del borde izquierdo de la escalera, como la cota del croquis |
| Salida al patio por P3 / P1 | ≈1.2–2.2 / ≈17.6–18.6 | 0 | Muro superior, según croquis |

Otras decisiones:

- **Muro alineado:** el muro entre 103 y 104 (y entre 101 y 102) continúa como muro entre la zona de mesas y los laboratorios (x = 9 m), como pidió el revisor.
- **Laboratorios equivalentes:** Física, Electrónica, Química y Microbiología miden igual en el esquema (8 × 6.5 m). El tamaño sale de las restricciones del dibujo, **no es una medida confirmada**: los dos laboratorios del bloque central reparten los 13 m de la zona de mesas, y la columna derecha mantiene 8 m de fondo, igual que los baños.
- **Puertas:** todas tienen ancho esquemático de 1 m (la entrada, 1.5 m). Su posición a lo largo de cada muro se trasladó en proporción desde el croquis. El sentido de giro dibujado es ilustrativo.
- **Escaleras principales:** dentro de la zona de mesas, en el tercio izquierdo y a unos 5 m del borde norte de la zona, según croquis y texto. El tamaño (2 × 2.4 m) es esquemático.
- **Acceso a la zona de mesas:** la rampa y los 3 escalones están juntos en la esquina inferior izquierda de la zona (grupo `#acceso-mesas`). La rampa queda junto al borde poniente y los escalones sobre el borde hacia el lobby. Se dibujan **sin altura ni sentido** de subida o bajada.
- **Borde de la zona de mesas:** las líneas discontinuas reproducen la línea parcial del croquis (lado de P3, desde unos 4 m hacia el lobby) y el borde hacia el lobby. La parte superior queda abierta hacia P3.
- **Etiquetas:** el 104 se rotula "104 — Laboratorio de Innovación" y es solo visual. Microbiología se rotula "Microbiología (Biología)" y conserva `lab-biologia`.

### Cambios de la versión 2 (tras la primera revisión visual)

1. La rampa y los 3 escalones se juntaron como acceso a la zona de mesas.
2. Los cuatro laboratorios quedaron del mismo tamaño. Para ello se movió de x = 10 m a x = 9 m el muro alineado 101|102, 103|104 y mesas|laboratorios. En consecuencia, 101 y 103 quedan en ≈6 m de ancho y 102 y 104 en ≈8 m. MAP_SPEC indica "no inferir que los cuatro salones tienen iguales medidas", y en el croquis se ven parecidos: son anchos esquemáticos.
3. Red de Género se redujo respecto a Enfermería (2.5 m frente a 4.5 m, esquemáticos).
4. La zona de mesas se extiende 1.5 m a la izquierda del muro del 103, como en el croquis.
5. Se añadió la pequeña separación entre Recursos Financieros y la escalera ↕.
6. La entrada se ajustó para que su centro quede a 6 m de la escalera, como en la cota del croquis (antes los 6 m se medían desde el borde de la puerta).
7. Los baños (6 × 8 m) y el lobby (20 × 7 m) conservan sus dimensiones.

### Revisión gráfica 1 de planta baja (2026-12-07)

- **Cambio:** solo la `y` de la nota `Planta baja · esquema de orientación · coord. v1` (`#capa-etiquetas`), de −26 a **694** en coordenadas locales: pasa de la esquina superior derecha a la inferior derecha, en la línea base de la escala «5 m (aprox.)».
- **Motivo:** en la esquina superior se superponía con «↑ Patio de maniobras», la etiqueta de la puerta superior del Pasillo 1. Ahora ambas se leen completas.
- **Lo que no cambia:** la geometría, los accesos, el viewBox `0 0 640 740`, la versión 1 del sistema de coordenadas, la versión de geometría (v2) y las 21 coordenadas. Es una revisión exclusivamente gráfica.
- **Verificación:** visor web, modo Edición (sin bloqueo de viewBox, 21/21), comparador y app Flutter. La nota no toca la escala, «Entrada del edificio» ni su marcador, y no se recorta en el viewBox.
- **Integridad:** `tests/maps/integridad-svg.mjs` fija el sha256 aprobado de los cinco SVG y de los datos. Para planta baja comprueba además que el archivo sea exactamente el aprobado en `e17ac41` con esta única sustitución. La prueba lee esa base de `9451e74`, que contiene el mismo árbol (`7ba0924f0a42…`) y es accesible desde cualquier clon: `e17ac41` es el mismo commit antes de reescribir el correo del autor y no pertenece a ninguna rama.

## Discrepancias documentadas

1. **Proporción general.** El croquis es más ancho que profundo (unos 1.2 : 1). Las medidas dan 28 m de ancho por unos 33 m de fondo. La escala de 6 m dibujada implicaría unos 16 m de ancho total.
2. **Pasillo 1.** Se declaran 28 m, pero sus tramos suman 5 + 4 + 5 + 3 + 5 = 22 m. En el esquema mide 26 m (de la explanada al muro superior).
3. **Pasillo 3.** Se declaran 28 m, pero sus tramos suman 5 + 5 + 8 = 18 m más el tramo junto a 101 / 103. En el esquema mide 26 m. Junto a la zona de mesas su paso libre se reduce a ≈1.5 m, porque la zona invade la franja del pasillo según el croquis. El ancho real no está medido.
4. **Laboratorios.** MAP_SPEC estima 5 × 8 m. El esquema usa 8 × 6.5 m para los cuatro, porque dos laboratorios deben cubrir los 13 m de la zona de mesas.
5. **Zona de mesas.** Se declaran 13 × 9 m. En el esquema mide 7.5 × 13 m (x 1.5–9).
6. **Salones 101–104.** Los "5 × 7 m estimados" no se conservan en ancho: quedan en 6 m y 8 m, por la alineación con el muro de los laboratorios.
7. **Distancias a puertas a lo largo de P1, desde la explanada.**
   - Lado derecho: Microbiología ≈3.5 m, Química ≈10 m, Baños ≈16 m. El texto indica 5, 9 y 14 m.
   - Lado izquierdo: Electrónica ≈2.5 m, Física ≈7.6 m.
   - Se priorizaron el tamaño de los espacios y la posición relativa de las puertas en el croquis.
8. **Escalera ↕.** Queda **pendiente** confirmar si también conecta con el estacionamiento subterráneo o si existe otro acceso. No se dibujó ninguna escalera adicional.
9. **Sin medidas.** No hay dimensiones de Enfermería, Red de Género, Recursos Financieros, escaleras, rampa, escalones, la separación junto a la escalera, ancho de puertas ni grosor de muros. En el esquema los muros son líneas, sin grosor real.
10. **Símbolo tipo árbol** sobre la salida de P3 en el croquis: no se interpretó ni se dibujó.

## Decisiones geométricas (planta alta, aprobada)

Fuentes: croquis original `references/planta_alta.webp` y medidas de `MAP_SPEC.md`. Se usa el mismo marco de 28 × 33 m que en planta baja. El croquis de planta alta conserva la orientación del de planta baja: no está espejado. La escalera principal queda a la izquierda, junto a la zona de mesas, y la secundaria en la esquina inferior derecha.

Los pasillos cambian de nombre respecto a planta baja:

- El Pasillo 1 de planta alta (izquierda) queda sobre el Pasillo 3 de planta baja.
- El Pasillo 3 de planta alta (derecha) queda sobre el Pasillo 1 de planta baja.

| Elemento | x (m) | y (m) | Base |
|---|---|---|---|
| Pasillo 1 (izquierda) | 0–3 | 4–26 | 3 m (supuesto, igual que en planta baja) |
| Consultorio psicológico | 0–3 | 0–4 | ≈ 3 × 4 m (MAP_SPEC), al fondo del Pasillo 1 |
| 113 — Cómputo 3 / 112 — Sala de maestros | 3–10 | 0–7 / 7–14 | ≈ 7 × 7 m cada uno (MAP_SPEC) |
| Cómputo 2 / Cómputo 1 | 10–17 | 0–7 / 7–14 | Croquis; mismo módulo de 7 m |
| Vacío sobre la zona de mesas | 3–11.4 | 14–26 | Proporción del croquis; con barandal, **no transitable** |
| Escalera principal | 3.5–5.5 | 17.2–19.6 | **Idéntica a planta baja**. Su llegada (x 3–3.5, transitable) conecta con el Pasillo 1; el hueco tiene barandal a ambos lados y en su extremo, y queda separado del vacío |
| Ventanillas | 11.4–17 | 14–26 | Croquis; acceso desde el Pasillo 2 y 3 ventanas hacia el Pasillo 3 |
| Pasillo 2 (horizontal, inferior) | 0–28 | 26–29 | 3 m (supuesto) |
| Recursos Materiales y Servicios | 0–9 | ≈26.8–33 | Muro superior **curvo** (transición entre P1 y P2, croquis): sale del muro izquierdo en y ≈ 26.8 y llega en curva a y = 29 hacia x ≈ 4.5; luego sigue recto. Termina a 6 m del inicio del Pasillo 2 (x = 3). La curvatura es esquemática |
| Dirección | 9–21 | 29–33 | Unos 12 m de largo. Muro recto hasta su puerta (x ≈ 14.8), **tramo curvo corto** hasta (15.6, 29.35), **diagonal** hasta (20.6, 32.1) y **tramo final** curvo y casi vertical hasta el muro inferior en x = 21 (croquis) |
| Mural Huélum | ≈0.3–2.4 | ≈26.9–28.2 | Sobre el muro curvo que se ve al final del Pasillo 1 |
| Pasillo 3 (derecha) | 17–20 | 0–26 | 3 m (supuesto) |
| Columna derecha, de abajo hacia arriba | 20–28 | 26 → 0 | **Las 5 oficinas administrativas consecutivas tienen el mismo tamaño** (≈2.96 × 8 m cada una, revisión v3): Subd. Académica 26–23.04 · Subd. Administrativa 23.04–20.08 · U. Informática 20.08–17.12 · UPIS 17.12–14.16 · Subd. Serv. Educativos 14.16–11.2. Encima, con las proporciones del croquis y sin igualar: Baños PA 11.2–6.8 · Capital Humano 6.8–4.9 · Salón 111 4.9–0 |
| Escalera secundaria ↕ | 24.5–28 | 30.3–33 | **Idéntica a planta baja**, alcanzada desde el final del Pasillo 2 |
| Escalera exterior | ≈17.5–19.7 | −3.2 a −1.3 | Fuera del muro superior, al final del Pasillo 3; forma y desarrollo sin verificar |

Cómo encajan las medidas de MAP_SPEC en el esquema:

- **Pasillo 1**, medido desde la escalera principal: puerta del 112 a ≈7 m, puerta del 113 a ≈6.6 m más y fin del pasillo a ≈7.6 m (el texto dice 7, 7 y 8 m).
- **Pasillo 2**, medido desde x = 3: fin de Recursos Materiales a 6 m, puerta de Dirección a ≈11 m, puerta de Ventanillas a ≈13 m, fin de Dirección a 18 m y escalera secundaria a ≈21.5 m. El texto da 6, 11, 13, 18 y 22 m.
- **Pasillo 3:** las distancias se miden desde el eje del Pasillo 2 (y = 27.5), igual que en el levantamiento, que parte de la puerta de Ventanillas.
- **Ventanillas:** el texto dice "lado por confirmar". Las tres ventanas se dibujan en el muro de Ventanillas que da al Pasillo 3, como en el croquis, con centros en y ≈ 19.9, 17.6 y 15.6 m. En el croquis, las ventanas y la columna derecha comparten eje vertical, y el levantamiento lo confirma:
  - la 1.ª ventana queda frente a Subd. Administrativa;
  - la puerta de Informática queda entre la 2.ª y la 3.ª, más cerca de la 2.ª;
  - las ventanas terminan junto a UPIS.
- **Puertas enfrentadas:** Cómputo 1 queda frente a Baños PA (y ≈ 9.8–10.8) y Cómputo 2 frente a Capital Humano (y ≈ 5.3–6.3), como indica el levantamiento.
- **Salón 111:** tiene puerta desde el Pasillo 3 (y ≈ 2.2–3.2), en la parte media-baja del muro, como en el croquis.
- **Puertas:** ancho esquemático de 1 m. El sentido de giro es ilustrativo.

### Cambios de la versión 2 de planta alta (tras la primera revisión visual)

1. Recursos Materiales tiene ahora el muro curvo de la transición entre el Pasillo 1 y el Pasillo 2. El mural Huélum se recolocó sobre esa curva.
2. Dirección conserva la diagonal y suma el tramo curvo previo y el tramo final hacia el muro inferior. El final del Pasillo 2 hacia la escalera ↕ sigue ese mismo borde.
3. La escalera principal tiene una llegada transitable al Pasillo 1, con barandal a ambos lados y en su extremo. El vacío está marcado `data-transitable="no"`.
4. Las oficinas de la derecha se ajustaron a las proporciones del croquis. Las puertas, las ventanillas y las puertas de Cómputo 1 y 2 se recolocaron para mantener la correspondencia del levantamiento.
5. La puerta del Salón 111 desde el Pasillo 3 ya existía y se verificó.

### Cambios de la versión 3 de planta alta

1. Las 5 oficinas consecutivas del lado derecho del Pasillo 3 se igualaron en altura y proporción: Subd. Académica, Subd. Administrativa, Unidad de Informática, UPIS y Subd. de Servicios Educativos.
   - Ocupan el mismo tramo que antes (y 11.2–26 m), repartido en 5 partes de ≈2.96 m.
   - Ese tamaño coincide prácticamente con los "3 m por tramo" del levantamiento, pero sigue siendo esquemático.
2. Las puertas se recolocaron dentro de cada oficina y conservan la correspondencia con las ventanillas, que no se movieron:
   - Subd. Administrativa frente a la 1.ª ventanilla;
   - Informática entre la 2.ª y la 3.ª, más cerca de la 2.ª;
   - UPIS al final de las ventanillas.
3. No cambiaron Baños PA, Capital Humano, Salón 111, Ventanillas, los pasillos, las escaleras, el vacío, los laboratorios ni las demás oficinas. Se comprobó comparando contra la versión 2.

### Comprobación de alineación entre plantas (marco común en metros)

La comparación se hace en metros desde la esquina superior izquierda del edificio: a cada coordenada se le resta el `translate` del grupo `#edificio` y se divide entre la escala. Así no depende de los viewBox.

| Elemento | Planta baja | Planta alta | Resultado |
|---|---|---|---|
| Escalera principal | x 3.5–5.5, y 17.2–19.6 | x 3.5–5.5, y 17.2–19.6 | Coincide (desviación 0.00 m) |
| Escalera secundaria ↕ | x 24.5–28, y 30.3–33 | x 24.5–28, y 30.3–33 | Coincide (desviación 0.00 m) |
| Zona de mesas (PB) / vacío (PA) | x 1.5–9, y 13–26 (97.5 m²) | x 3–11.4, y 14–26 (100.8 m²) | Intersección x 3–9, y 14–26 = 72 m²: 71 % del vacío y 74 % de la zona de mesas |
| Pasillo izquierdo (PB P3 / PA P1) | x 0–3 | x 0–3 | Mismo ancho y posición |
| Pasillo derecho (PB P1 / PA P3) | x 17–20 | x 17–20 | Mismo ancho y posición |
| Salida norte (PB P1 / escalera exterior PA) | x 17.6–18.6 | x 18–19 | Desfase de 0.4 m |

La escalera principal queda dentro del vacío de planta alta y dentro de la zona de mesas de planta baja.

Las coordenadas normalizadas de un mismo elemento cambian entre plantas solo porque los viewBox son distintos. Por ejemplo, la escalera principal está en (0.1719, 0.5189) en planta baja y en (0.1719, 0.5436) en planta alta.

Discrepancias del vacío:

- Una franja de 2.4 m del vacío (x 9–11.4) queda sobre los laboratorios de Física y Electrónica de planta baja.
- Una franja de 1.5 m de la zona de mesas (x 1.5–3) queda bajo el Pasillo 1 de planta alta.
- Una franja de 1 m de la zona de mesas (y 13–14) queda bajo 112 y Cómputo 1.

No se corrigió sin autorización. La opción sería alinear el borde derecho del vacío con el muro x = 9 de planta baja, pero eso ensancharía Ventanillas respecto al croquis.

## Discrepancias documentadas (planta alta)

1. **Largo del Pasillo 3.** El levantamiento suma unos 29 m (3+3+3+3+3+7+3+4). Dentro del marco común solo hay ≈27.5 m, desde el eje del Pasillo 2 hasta el muro superior. Con las oficinas igualadas (v3), las puertas quedan a estas distancias del eje del Pasillo 2 (entre paréntesis, lo que dice el texto): Subd. Académica 3.0 m (3) · Subd. Administrativa 6.8 (6) · Informática 9.8 (9) · UPIS 11.9 (12) · Serv. Educativos 14.8 (15) · Baños y Cómputo 1 17.2 (≈15) · Capital Humano y Cómputo 2 21.7 (22) · inicio del Salón 111 22.6 (25) · fin 27.5 (29).
2. **Muro de Ventanillas hacia el Pasillo 3.** Por el levantamiento mide ≈15 m (5 tramos de 3 m); en el esquema mide 12 m, de y = 14 a y = 26.
3. **Tamaños en la columna derecha.** Las 5 oficinas administrativas son iguales entre sí (≈2.96 m), por indicación del revisor. Baños, Capital Humano y Salón 111 conservan la proporción del croquis. En el croquis las oficinas no se ven iguales: se priorizó la corrección del revisor. Ninguna medida es real. En el croquis la columna baja hasta la mitad del Pasillo 2; en el esquema termina en el borde del pasillo (y = 26) para dejarlo libre.
4. **Fondo de Recursos Materiales y Dirección.** El croquis sugiere ≈5 m; el marco común deja 4 m (y = 29–33).
5. **Largo del Pasillo 2.** Se declaran 20 m. En el esquema van ≈21.5 m desde el Pasillo 1 hasta la escalera secundaria.
6. **Recursos Materiales.** En el croquis empieza en el muro izquierdo, bajo el final del Pasillo 1. Con eso mide 9 m de largo, o 6 m contados desde el inicio del Pasillo 2.
7. **Vacío frente a la zona de mesas de planta baja.** Coinciden en un 71–74 % (ver "Comprobación de alineación entre plantas"). Hay que verificar en sitio.
8. **Lados de la columna derecha.** La descripción original pone en el lado derecho la primera ventanilla y el final del muro de Ventanillas. Se siguió el croquis: ventanas en el muro de Ventanillas (izquierda) y oficinas a la derecha.
9. **Escalera exterior.** Solo se sabe que está al final del Pasillo 3, fuera del muro superior. No se conocen su forma, su desarrollo ni el punto exacto donde llega al patio.
10. **Muro de Ventanillas.** El levantamiento lo hace terminar frente a Subd. de Servicios Educativos (y ≈ 11.2–13.2). En el esquema termina en y = 14, en el muro de Cómputo 1: ≈1 m de diferencia.
11. **Curvas de Recursos Materiales y Dirección.** El radio y el punto de inicio salen de la proporción del croquis. No están medidos.
12. **Sin medidas.** No hay dimensiones de Cómputo 1 y 2, el salón 111, ninguna de las oficinas, Dirección, Recursos Materiales, el vacío, las escaleras ni el grosor de muros.

## Decisiones geométricas (zona exterior, aprobada, versión 5)

Prioridades de esta versión, fijadas por el revisor:

1. La **silueta del patio de la versión 1**, más limpia y uniforme.
2. Las correcciones de detalle posteriores: rampa fuera del patio, conectada a la carretera, y foro y edificio mejor ubicados.
3. El estilo de los demás planos.

Referencias:

- `references/exterior_1.webp`: croquis; silueta y proporciones.
- `references/exterior_3_rampa.jpg`: satelital completa, rotada rígidamente +10°; posición relativa del foro, el edificio y las áreas verdes.
- `references/exterior_4_rampa_detalle.png`: forma de la rampa.

| Elemento | Posición (m, caja del patio) | Base |
|---|---|---|
| Patio principal (`patio-principal`) | x 0–106, y 0–37 | **Silueta de la versión 1**, con los mismos puntos: borde superior casi horizontal, **lado derecho recto** (≈34 m) con la esquina inferior redondeada, borde inferior con la entrada y **extremo izquierdo curvo**. Único cambio: el tramo superior frente al edificio es recto (y = 1.8) para que las escalinatas arranquen de él |
| Edificio principal | x 20.6–48.6, frente en y = 1.8 | **Referencia visual** arriba del patio, alineada con sus ejes. Ancho esquemático de 28 m (planta baja), con la puerta centrada en las escalinatas. Se dibuja recortado arriba |
| Acceso al edificio | Puerta de PB en x 38.35–39.85 | **Escalinatas curvas unidas al frente del edificio**, que bajan hacia el patio. Solo visual |
| Foro al aire libre | Centro (81.6, 11.0), diámetro 17 m | En la parte derecha del patio, cerca del borde superior. Gradas de 125° a 290°. Solo visual |
| Rampa del estacionamiento (`estacionamiento`) | Tramo 1 pegado al borde inferior derecho del patio (x 62–84); tramo 2 hasta la carretera (y = 48, x ≈ 96–112.5) | **Fuera del patio, pero adyacente a él (v5)**: el muro superior del primer tramo corre a lo largo del borde inferior derecho, con su misma inclinación (≈3.3°) y una holgura de 0.15 m que cubre el trazo del contorno. Así la rampa nace junto al límite del patio sin invadirlo. El segundo tramo baja a ≈22.6° y desemboca en la carretera inferior. Polígono de concreto gris con **dos muros laterales rectos y paralelos**, con el mismo quiebre (≈19°). Ancho ≈6.5 m y largo ≈53 m, esquemáticos. Sin cajones, sin sentido de circulación y sin conexión peatonal con el patio |
| Carretera | Banda horizontal **debajo del patio**, x 24–114, y 48–54.5 | **Referencia esquemática**, alineada con el patio, solo para entender el acceso vehicular. Su geometría no está medida. Sin `data-qr` |
| Entrada principal del campus (`entrada-principal`) | Borde inferior, x 41.5–47.7 (posición de la versión 1) | Croquis. No se dibuja ningún camino hacia la carretera, porque no está confirmado |
| Áreas verdes | Abajo a la izquierda y junto al foro | Esquemáticas, con 3 árboles representativos |

Cambio de la versión 5: la rampa se reubicó para quedar **pegada** al borde inferior derecho del patio, sin entrar en él, y conectada con la carretera inferior. El patio y la carretera no cambiaron.

Cambios de la versión 4 respecto a la versión 3:

- Se recuperó la silueta de la versión 1: sin el entrante del edificio, sin el borde inferior quebrado y con el lado derecho recto.
- La carretera pasó de una banda vertical a la derecha a una banda horizontal debajo del patio.
- La rampa conserva su forma recta con quiebre, pero ahora baja desde el borde inferior derecho del patio y desemboca en la carretera inferior.
- Se conservaron las posiciones corregidas del foro y del edificio y las escalinatas unidas al acceso.

## Discrepancias documentadas (zona exterior)

1. **Proporción satelital frente al levantamiento.** Se mantiene la silueta de la versión 1 (≈106 × 37 m). Con escala uniforme, la satelital rotada sugiere un patio de ≈45–55 m de alto en su parte media y derecha, y ≈60 m si se incluye todo el trazo verde. El levantamiento registra 35 m. Se priorizó el croquis, por indicación del revisor, y la diferencia queda **pendiente de verificación física**. El trazo verde incluye zonas que no son explanada, como la azotea y las terrazas.
2. **Compresión vertical de las posiciones.** Al llevar las posiciones relativas al marco de 107 × 35 m, las distancias verticales entre elementos quedan ≈38 % más cortas que con la escala horizontal. La forma de los elementos no se deformó.
3. **Posición del foro.** MAP_SPEC dice "a la izquierda del croquis", pero el croquis y las capturas lo ponen a la **derecha**. Se siguieron las capturas.
4. **Tamaño del foro.** La satelital sugiere ≈26 m de diámetro; dentro del marco del croquis se usaron 17 m, y no está medido.
5. **Rampa.** Su largo, ancho y el ángulo exacto del quiebre salen de la proporción de las capturas, no de mediciones. Tampoco se conocen el sentido de circulación ni la conexión exacta con la calle.
6. **Carretera.** Es solo una banda horizontal esquemática debajo del patio. Su trazo real, que en la satelital es diagonal, y su distancia exacta al patio no se reprodujeron.
7. **Edificio.** Se usó el ancho esquemático de 28 m de planta baja; el frente aparente en la satelital mide ≈21–24 m sin las estructuras blancas laterales.
8. **Elementos no dibujados.** No se dibujaron las estructuras blancas curvas del edificio, el muro o banca blanca junto al borde superior (aquí solo se insinúa con el tramo diagonal del perímetro) ni los pequeños volúmenes cerca del extremo izquierdo de la rampa. No se puede confirmar su función.
9. **Escalera ↕ de planta baja.** Sigue pendiente confirmar si también conecta con el estacionamiento subterráneo.

## Decisiones geométricas (patio de maniobras, aprobado)

Referencias:

- `references/patio_frames.jpg`: croquis completo.
- `references/patio_correccion.webp`: **prioritaria** para la zona de mesas y el punto de reunión.
- Recorrido descrito en `MAP_SPEC.md`.
- `references/patio_aerea.webp`: satelital inclinada ≈ −32°; se usó solo como referencia cualitativa (sin copiar su rotación). Confirma dos bloques de dos filas con un pasillo cubierto al centro, un pasillo transversal entre bloques y el bloque del fondo de ≈ doble de largo.

**Orientación:** el croquis dibuja el edificio abajo, con la salida del Pasillo 3 a la izquierda del patio y la del Pasillo 1 a la derecha. Es la misma orientación que en planta baja, cuyas salidas al patio están en su muro superior. No se rotó nada, y no hay flecha de norte.

| Elemento | Posición (m, zona) | Base |
|---|---|---|
| Patio de maniobras (`patio-maniobras`) | X 73.4–101.4 (largo del edificio, 28 m), Y 0–18 | Espacio abierto al norte del edificio. Profundidad esquemática, igual a la altura de los bloques de salones (como en el croquis). Su contorno queda abierto hacia el pasillo principal; el bloque Salones cierra su lado oeste |
| Salidas de planta baja | P3 en X 74.6–75.6 y P1 en X 91.0–92.0, sobre el muro norte (Y = 18) | **Mismas coordenadas que en planta baja** (x 1.2–2.2 y 17.6–18.6 m). La posición exacta de la salida P1 está por comprobar |
| Escalera exterior | X 90.9–93.1, Y 14.8–16.7 | **Misma posición que en planta alta** (x 17.5–19.7, y −3.2 a −1.3 m). Desde la salida P3, queda a la derecha |
| Baños (`banos-patio-maniobras`) | X 95.4–101.4, Y 13–18 | Más a la derecha que la escalera. Tamaño esquemático |
| Pasillo principal (`pasillo`) | Y 15–18, desde la salida P3 hacia la izquierda | **≈27 m** desde la salida P3 hasta el giro (X 48.1). Los Salones quedan a la derecha (al norte). Su extremo oeste se curva hacia la zona de mesas, como la línea curva del croquis de corrección |
| Pasillo de ≈6 m | X 46.6–49.6, Y 9–15 | Al girar a la derecha al final del pasillo principal. Llega al pasillo central. Ancho esquemático de 3 m |
| Salones (`salones`) | X 49.6–73.4 (≈23.8 m), Y 0–15 | A la derecha al final del pasillo de 6 m. **Una sola estructura continua en forma de U** (revisión v2): brazo superior (Y 0–6), brazo inferior (Y 9–15) y tramo de unión en el extremo derecho (X 67.4–73.4, ancho esquemático de 6 m, igual que los brazos). La **circulación interior** (X 49.6–67.4, Y 6–9) queda abierta al oeste, **frente al pasillo de 6 m**, que es por donde se accede. Sin aulas individuales ni rótulos de fila |
| Salones de fondo (`salones-fondo`) | X 0–49.6 (≈49.6 m, **≈2.1×** Salones), Y 0–15 | A la izquierda. Dos filas a ambos lados del pasillo central |
| Punto de reunión | X 43.4–49.6, Y 0–6 | **Extremo de la fila superior de Salones de fondo**, al norte del pasillo de 6 m (corrección). Simbología verde: círculo con cuatro flechas, como en el croquis. Solo visual; **no es un plano oficial de evacuación** |
| Zona de mesas | X 40.6–46.6, Y 9–15 | **Extremo de la fila inferior de Salones de fondo**, junto al pasillo de 6 m y frente al final del pasillo principal. Lado opuesto del pasillo central respecto al punto de reunión. Solo visual |
| Edificio principal | X 73.4–101.4, debajo de Y 18 | Referencia recortada, del largo de planta baja |

- **Cambio de la versión 2:** el primer bloque Salones dejó de ser dos filas independientes. Ahora es una U continua abierta hacia el pasillo de 6 m, con la circulación interior. El pasillo central llega solo hasta la abertura de la U, y el contorno del patio ya no tiene abertura hacia él. Salones de fondo no cambió.
- **Filas de aulas (Salones de fondo):** cada fila se dibuja como un bloque continuo, sin subdividir. La cantidad de aulas y sus números no están verificados, y los cuadros del croquis varían entre fotogramas. Se rotulan "cantidad por verificar".
- **Compatibilidad con Flutter:** a diferencia de los tres planos aprobados, este SVG no usa `<style>`, clases CSS, `<pattern>`, máscaras, filtros ni `<use>`. Todos los estilos van como atributos en línea, y los peldaños son líneas explícitas, para una futura integración con flutter_svg e InteractiveViewer. Los tres planos aprobados no se modificaron; sus versiones derivadas para móvil están en `flutter/svg/` (ver "Versiones para Flutter").

## Discrepancias documentadas (patio de maniobras)

1. **Profundidades sin medir.** Las filas de aulas (6 m), el pasillo central (3 m), el pasillo principal (3 m) y el patio (18 m) son esquemáticas. Solo están medidos los ≈27 m del pasillo principal y los ≈6 m del pasillo secundario. Los 6 m coinciden con la profundidad de la fila inferior.
2. **Largo de los bloques.** Salones (≈23.8 m) se deduce de los 27 m del recorrido; Salones de fondo (≈49.6 m) sale de la relación "≈ doble". Ninguno está medido. En la U de Salones, el ancho del tramo de unión (6 m) y el de la circulación interior (3 m) también son esquemáticos.
3. **Escalera exterior frente a la salida P1.** Para conservar la alineación con planta alta, la escalera queda casi frente a la salida P1 de planta baja. Su forma, el sentido de bajada y su relación con esa salida están por verificar.
4. **Baños.** En el croquis aparecen junto a la salida P1, un poco al norte de la escalera. Se siguió la descripción del recorrido ("más a la derecha"), así que quedan al este de la escalera. Su tamaño es esquemático.
5. **Punto de reunión.** Su celda se dibuja en la fila superior, justo al norte del pasillo de 6 m, como en la corrección. En el croquis esa celda es algo más ancha que el pasillo.
6. **Satelital.** Su escala, su rotación y la posición de un gran edificio circular cercano no se usaron. Solo se usó la disposición de filas y pasillos.

## Mapa general (vista de navegación, aprobada)

Es una vista esquemática que muestra la relación entre la zona exterior, el edificio principal (con sus dos plantas) y el patio de maniobras, y sirve para abrir cada plano. **No reemplaza ni modifica los planos individuales**: sus viewBox y coordenadas no cambiaron.

| Parámetro | Valor |
|---|---|
| viewBox | `0 0 920 630` (congelado; aprobado para navegación esquemática) |
| Escala | Sin escala gráfica (v2). Internamente 5 unidades ≈ 1 m, solo como referencia de construcción |
| Marco común | Metros del edificio principal: su esquina noroeste es el origen y está en (407, 150) unidades |

**Cómo se dedujo la alineación entre zonas**, a partir de los planos aprobados:

- **Zona exterior ↔ edificio:** `x = X_exterior − 20.6`, `y = Y_exterior + 31.2`. La puerta de planta baja está en x 17.75–19.25 en planta baja y en x 38.35–39.85 en el exterior: el desfase es exacto. El borde superior del patio principal (y = 1.8) coincide con el muro sur del edificio (y = 33).
- **Patio de maniobras ↔ edificio:** `x = X_patio − 73.4`, `y = Y_patio − 18`. Es la misma referencia de las salidas de PB y la escalera exterior de PA.
- **Planta baja y planta alta:** comparten la huella del edificio (28 × 33 m). Se dibujan como **un solo edificio** con dos botones de acceso, no como dos edificios.

**Cambios de la versión 2:**

- **Patio de maniobras:** Salones de fondo pasa a dos filas con su pasillo central y el pasillo de 6 m. Se conserva la U de Salones con su circulación interior. Se añaden, simplificados, la zona de mesas, el punto de reunión (verde) y la escalera exterior.
- **Conexiones:** solo los accesos del edificio, tomados de planta baja: las salidas P3 y P1 en el muro norte (al patio de maniobras) y la entrada en el muro sur (al patio principal). No se dibujan rutas.
- **Zona exterior:** se recuperan las escalinatas curvas unidas a la entrada del edificio, las gradas del foro (los radios de los arcos se escalan, no se trasladan) y las áreas verdes con sus árboles.
- **Sin cambios:** la rampa, la carretera y la entrada principal conservan su forma y ubicación. Una comprobación lo verifica contra la versión 1 del mapa general.
- **Escala:** se eliminó la escala gráfica.

**Geometría:** el generador lee los SVG aprobados y transforma su geometría a este marco, sin copiar ni redibujar los planos:

- de la zona exterior: el contorno del patio principal, el foro con sus gradas, las escalinatas, las áreas verdes, la rampa, la carretera y la entrada principal;
- del patio de maniobras: los bloques de salones (U y dos filas), los pasillos, el patio, la zona de mesas, el punto de reunión, la escalera exterior y los baños;
- de planta baja: las posiciones de sus tres accesos.

Una comprobación automática verifica que el foro y los baños caen en la posición transformada exacta.

**Lugares:** el mapa general **no tiene `data-qr`**. Los 21 lugares oficiales siguen solo en sus planos. Las zonas seleccionables usan `data-vista-destino`: son controles de navegación accesibles por teclado (`role="button"`, `tabindex`, `aria-label`), no registros de Supabase ni identificadores QR.

**Aproximaciones:**

1. La relación entre la zona exterior y el patio de maniobras solo se deduce a través del edificio. No se verificó con la satelital.
2. La zona exterior hereda la compresión vertical de su plano (ver "Discrepancias documentadas (zona exterior)"). Las distancias norte-sur del exterior son relativas, no medidas.
3. Arriba queda el patio de maniobras y abajo la zona exterior. No hay flecha de norte ni orientación geográfica.
4. El edificio usa la huella esquemática de planta baja (28 × 33 m).

## Editor de coordenadas

El visor tiene dos modos, en el selector del encabezado: **Visualización** y **Edición**. La edición solo existe en los cuatro planos individuales. El Mapa general sigue siendo solo de navegación: no tiene coordenadas de lugares y en él el botón Edición está bloqueado.

### Cómo usarlo

1. Arranca el servidor (`node scripts/serve-maps.mjs`) y abre http://127.0.0.1:8080/.
2. Elige un plano: Planta baja, Planta alta, Zona exterior o Patio de maniobras.
3. Pulsa **Edición**. El panel muestra el progreso (por plano y total sobre 21), un buscador por nombre o `qr_code` y los lugares oficiales de ese plano (● con coordenadas, ○ sin coordenadas).
4. Selecciona un lugar y **haz clic en el plano** para colocar su marcador. La punta inferior del marcador es exactamente la coordenada registrada.
5. **Arrastra el marcador** para ajustarlo. Arrastrar fuera del marcador desplaza el mapa, como siempre; la rueda o el pellizco hacen zoom.
6. Botones del panel:
   - **Deshacer** (también Ctrl+Z): revierte el último cambio; guarda hasta 100 pasos.
   - **Eliminar**: quita las coordenadas del lugar seleccionado.
   - **Restablecer**: devuelve el lugar al valor que tenía al abrir el editor o tras la última importación.
7. **Marcadores** (casilla del encabezado): muestra u oculta la capa. Mientras está oculta no se colocan ni se arrastran marcadores.
8. El borrador se guarda **automáticamente** en el navegador (`localStorage`, clave `upiit-mapas-borrador-v1`) y sobrevive a recargas y cambios de vista.
9. **Exportar JSON** genera `map_coordinates.json`. **Importar JSON** carga un archivo con ese formato (se puede deshacer). **Exportar SQL** genera `map_coordinates.sql`, solo cuando los 21 lugares tienen coordenadas. **Vaciar borrador** pide una segunda pulsación de confirmación y se puede deshacer.

### Sistema de coordenadas

- `map_x = (x − viewBox.x) / viewBox.ancho` y `map_y = (y − viewBox.y) / viewBox.alto`, con el **viewBox completo y congelado** de cada plano. Incluye los márgenes y cualquier desplazamiento del origen. El origen está arriba a la izquierda.
- **Conversión del cursor:** el punto se convierte con la inversa de `getScreenCTM()` del lienzo. Por eso el zoom, el desplazamiento y el tamaño de la ventana no alteran las coordenadas guardadas.
- **Validación:** se rechaza cualquier punto fuera de [0, 1]. Al arrastrar fuera del plano, el marcador se pinta en rojo y, al soltar, vuelve a su posición.
- **Precisión:** 6 decimales (≈0.0006 unidades en un plano de 1000 unidades), tanto en pantalla como en el JSON y el SQL.
- **Bloqueo de seguridad:** si el viewBox del SVG cargado no coincide con el congelado en `places.json`, la edición queda bloqueada.
- **Gestos:** clic corto en el plano = colocar; arrastrar un marcador = ajustar; arrastrar el plano = desplazar; clic corto sobre un marcador = seleccionarlo.
- **Marcadores:** viven en `#capa-marcadores`, una capa dinámica del visor. Los SVG aprobados no se modifican. No se pueden crear lugares ni `qr_code` nuevos.

### Formato de `map_coordinates.json`

```json
{
  "formato": "upiit-map-coordinates",
  "version": 1,
  "generado": "…",
  "progreso": { "asignados": 0, "total": 21 },
  "vistas": { "planta_baja": { "viewBox": "0 0 640 740", "coordenadas_version": 1, "zone": "edificio_principal", "floor": 0 } },
  "places": [ { "qr_code": "lobby", "zone": "edificio_principal", "building": "principal", "floor": 0, "map_x": null, "map_y": null } ]
}
```

- **Lugares y metadatos:** incluye los 21 lugares (`map_x` y `map_y` en `null` si faltan) y el viewBox y la versión de cada plano.
- **building:** sigue a `seed.sql`: `"principal"` en el edificio principal y `null` en las demás zonas. Una prueba lo verifica contra `seed.sql`.
- **La importación rechaza** lugares que no existen en el catálogo, `qr_code` duplicados, `zone`/`floor`/`building` distintos, coordenadas fuera de rango o incompletas y viewBox distintos de los congelados. Si hay un error, no aplica nada.
- **places.json no se modifica nunca:** sigue siendo la referencia del catálogo original.

### SQL (`map_coordinates.sql`)

- Se ejecuta dentro de una transacción (`begin … commit`). Carga las 21 coordenadas en una tabla temporal (`on commit drop`).
- Valida, y aborta con `raise exception` si algo falla, que:
  - haya exactamente 21 filas;
  - todas tengan coordenadas dentro de [0, 1];
  - los 21 lugares existan en `public.places` con su `zone` y `floor`;
  - el UPDATE afecte exactamente a 21 filas.
- Solo hace `update public.places set map_x, map_y … where qr_code = …`. No inserta, no borra y no toca otros campos. El trigger `handle_updated_at` actualizará `updated_at` automáticamente.
- **No se ejecuta** desde el editor. Debe revisarse y coordinarse con Sprint 1 antes de aplicarlo en Supabase.

### Pruebas

- `node --test tests/maps/` (16 pruebas, sin dependencias):
  - distribución 7 / 6 / 3 / 5 y ausencia de duplicados;
  - `building` frente a `seed.sql` y viewBox congelados;
  - normalización con origen desplazado y rechazo de coordenadas inválidas;
  - independencia del zoom, el desplazamiento y el tamaño de ventana (simulando la transformación `xMidYMid meet`) y punta del marcador;
  - persistencia del borrador, exportación JSON e importación con sus rechazos;
  - progreso y generación del SQL;
  - los SVG aprobados no tienen marcadores ni cambios pendientes.
- **Navegador:**
  - colocación con clic exacto: la punta del marcador coincide con el punto del clic;
  - coordenadas estables con zoom al 246 % y desplazamiento;
  - arrastre válido, arrastre rechazado fuera del plano, Ctrl+Z y botón Deshacer;
  - casilla Marcadores, Eliminar y Restablecer;
  - persistencia tras recargar y cambio de vista sin pérdida;
  - importación y exportación, y SQL bloqueado mientras faltan lugares;
  - regresión de las cinco vistas.

## Coordenadas definitivas (v1)

Asignadas manualmente por el equipo con el editor el 2026-12-07; ninguna se calculó automáticamente. Los archivos se copiaron sin cambios desde la exportación del editor (mismo SHA-256 que los originales).

| Vista | qr_code | map_x | map_y |
|---|---|---|---|
| Planta baja | entrada-edificio | 0.635478 | 0.926296 |
| Planta baja | lobby | 0.429451 | 0.853942 |
| Planta baja | lab-electronica | 0.574295 | 0.661717 |
| Planta baja | lab-fisica | 0.574295 | 0.526728 |
| Planta baja | lab-quimica | 0.700408 | 0.470572 |
| Planta baja | lab-biologia | 0.704154 | 0.640119 |
| Planta baja | banos-pb | 0.701657 | 0.293466 |
| Planta alta | ventanillas | 0.498026 | 0.579644 |
| Planta alta | lab-computo-1 | 0.576994 | 0.336663 |
| Planta alta | lab-computo-2 | 0.573046 | 0.223272 |
| Planta alta | lab-computo-3 | 0.174254 | 0.195194 |
| Planta alta | sala-maestros | 0.174254 | 0.371220 |
| Planta alta | banos-pa | 0.700712 | 0.342063 |
| Zona exterior | estacionamiento | 0.716505 | 0.700821 |
| Zona exterior | entrada-principal | 0.400000 | 0.594487 |
| Zona exterior | patio-principal | 0.484142 | 0.410714 |
| Patio de maniobras | banos-patio-maniobras | 0.923625 | 0.495449 |
| Patio de maniobras | patio-maniobras | 0.801942 | 0.305320 |
| Patio de maniobras | pasillo | 0.660194 | 0.612763 |
| Patio de maniobras | salones | 0.566343 | 0.337682 |
| Patio de maniobras | salones-fondo | 0.256958 | 0.329591 |

### Validación (2026-12-07)

- 21 lugares, distribución 7 / 6 / 3 / 5, sin `qr_code` duplicados; el conjunto coincide con `seed.sql` y `places.json`.
- Sin coordenadas nulas; todas en [0, 1] con 6 decimales como máximo.
- `zone`, `building` y `floor` coinciden con el catálogo (`building = 'principal'` solo en el edificio principal).
- Los viewBox y la versión 1 del JSON coinciden con los cuatro SVG aprobados y con `places.json`. El mapa general no tiene coordenadas.
- Las 21 coordenadas del JSON son idénticas a las del SQL. Además, el SQL es byte a byte el que genera `editor-nucleo.js` con esas coordenadas.
- `validarImportacion` del núcleo no reporta errores.
- **Comprobación geométrica en el navegador (informativa):** 17 marcadores caen dentro del relleno de su espacio. Los otros 4 son decisiones de colocación, no errores, y no se modificaron:
  - `entrada-edificio` está dentro del símbolo de la puerta (que no tiene relleno);
  - `entrada-principal` está entre los dos postes del acceso, ≈2 m por encima de ellos;
  - `banos-patio-maniobras` está ≈1 m por fuera del borde superior del bloque de baños, del lado del patio (posible acceso);
  - `salones` está en la circulación interior abierta de la U, no sobre los brazos de aulas.

### SQL (`exports/update_map_coordinates.sql`)

- Una transacción `begin … commit` con tabla temporal `on commit drop`.
- Un único `update public.places set map_x, map_y … where qr_code = …`. No inserta, no borra y no toca `image_url`, `model_url`, `name`, `latitude`, `longitude`, `active` ni otros campos; el trigger `on_place_updated` actualiza `updated_at`.
- Aborta si no hay 21 filas, si una coordenada falta o está fuera de rango, si alguno de los 21 lugares no existe con su `zone`/`floor` o si el UPDATE no afecta exactamente 21 filas.
- Compatible con las migraciones 001 y 006: `qr_code text unique`, `map_x`/`map_y double precision` con `check between 0 and 1`, `zone text`, `floor integer`. No depende de las migraciones 008/009 de Sprint 2.
- Compatible con `ar/integracion-modelos.sql` de Sprint 4: aquel solo escribe `model_url` y este solo `map_x`/`map_y`; pueden aplicarse en cualquier orden.
- **No se ha ejecutado.** Lo aplica Sprint 1 (o quien se acuerde) en el editor SQL de Supabase, tras revisarlo. Mientras tanto, nadie debe guardar desde el panel web un lugar abierto antes de la aplicación: su formulario reenvía `map_x`/`map_y` completos y sobrescribiría los valores.

## Versiones para Flutter (`flutter/`)

Los cinco originales de `svg/` siguen siendo la fuente y no se tocan. `node scripts/generar-svg-flutter.mjs` produce versiones equivalentes sin las funciones que flutter_svg soporta mal:

| Transformación | Planta baja | Planta alta | Exterior | Patio | General |
|---|---|---|---|---|---|
| CSS de `<style>` y `style=""` → atributos en línea (misma cascada) | sí | sí | sí | — | — |
| `<pattern>` → fondo + polígonos exactos de cada franja, recortados al rectángulo | escalera, rampa | escalera, vacío | — | — | — |
| `<tspan dy>` → `y` absoluta | sí | sí | — | — | — |
| Símbolos sin glifo en Roboto (▸ ↑ ↓ ↕) → polígonos del mismo color | ↑ ×2, ↕ | ↕, ↓ | — | ↑ ×2 | ▸ ×4 |
| `font-size` y similares sin `px`; `font-family` sin comillas | sí | sí | sí | — | — |

Patio y general ya eran compatibles: su derivado solo añade la cabecera "DERIVADO". Se conservan el viewBox, el tamaño, los ids, los `data-*` (incluidos `data-qr` y `data-vista-destino`), los títulos, los textos y su posición, y toda la geometría. Las coordenadas no cambian porque el viewBox es idéntico.

- **Reproducible:** `node scripts/generar-svg-flutter.mjs --comprobar` sale con error si `flutter/` no coincide con lo que generaría el script. El script falla en lugar de adivinar si encuentra selectores CSS, tramas o propiedades que no sabe convertir.
- **Configuración** (`campus_map_views.json` y `.dart`): se genera a partir de `data/places.json` (vistas congeladas) y `data/map_coordinates.json`. Incluye:
  - cinco vistas en orden (general, PB, PA, exterior, patio), cada una con asset propuesto `assets/maps/<id>.svg`, viewBox, relación de aspecto, `zone`/`floor`, versión de coordenadas, lugares esperados y sha256 del original y del derivado;
  - para el mapa general, las cuatro zonas táctiles (rectángulo envolvente del contorno de cada `data-vista-destino`; las más pequeñas tienen prioridad);
  - las 21 coordenadas como **respaldo** para el modo demostración y las pruebas. En la app los marcadores se leen de Supabase.
- **Símbolos ▸ ↑ ↓ ↕:** Roboto, la fuente de Flutter, no los contiene (`scripts/datos/roboto-metricas.json`, columna `sin_glifo`). Flutter web los mostraba como recuadros hasta descargar una fuente de respaldo, y flutter_svg conservaba el dibujo erróneo en caché. El generador los sustituye por polígonos del mismo color (`data-simbolo`). La figura se coloca según la alineación del texto (inicio, centro o final) con los anchos de Roboto, y el texto conserva su alineación desplazado solo por el ancho del símbolo y del espacio. Los títulos (`<title>`) y los demás caracteres (· — ≈ × y acentos), que sí existen en Roboto, no cambian. Las métricas se extraen una vez con `node scripts/extraer-metricas-roboto.mjs <carpeta de Roboto>` y se versionan, así el generador no necesita el SDK de Flutter.
  - **Comprobado en un Chrome sin interfaz con perfil nuevo** (sin caché): desde la primera carga de cada vista se ven todos los símbolos, y la app solo descarga Roboto, sin fuentes de respaldo.
- **Comparación visual** en Chrome (escala 2×, umbral 8/255; "notables" > 64/255):

  | Vista | Píxeles distintos | Notables | Dif. máx. | Dónde |
  |---|---|---|---|---|
  | General | 0.163 % | 0.120 % | 226 | Etiquetas con ▸ |
  | Planta baja | 0.155 % | 0.066 % | 170 | Etiquetas con ↑ y ↕, y suavizado de la rampa |
  | Planta alta | 0.129 % | 0.010 % | 170 | Etiquetas con ↕ y ↓, y suavizado del vacío |
  | Exterior | 0 | 0 | 0 | — |
  | Patio | 0.197 % | 0.111 % | 212 | Etiquetas con ↑ |

  Fuera de las etiquetas con símbolo, las únicas diferencias son de suavizado en las tramas diagonales. En esas etiquetas la diferencia es esperada: Chrome dibuja el texto con Segoe UI, más ancho que Roboto, y la figura se calcula para Roboto, así que en Chrome el texto se desplaza unas décimas de unidad respecto al original. Ampliadas, las figuras tienen el mismo tamaño, color y posición que los símbolos originales. En Flutter, con Roboto, la colocación es exacta.
- **Por confirmar con Flutter**, que no está instalado en este equipo. La compatibilidad definitiva de los SVG derivados y del código Dart generado (`campus_map_views.dart`) **requiere una prueba real en Flutter**: `flutter analyze`, `flutter test` y el render en un dispositivo. Puntos a revisar:
  - el render real de flutter_svg;
  - la fuente `system-ui`, que en Android cae a Roboto;
  - `letter-spacing` y `font-style` en las etiquetas de pasillo;
  - las figuras que sustituyen a ▸ ↑ ↓ ↕ (ya verificadas en Chrome) en un dispositivo Android;
  - los textos rotados.

### Estrategia de integración con CampusMapSlot

**Estado (2026-12-07): implementado** en la rama `sprint-3-integracion-flutter`, en `mobile/lib/features/map/` (`data/`, `state/`, `widgets/`, `pages/`), con pruebas en `mobile/test/map/`. Los recursos se copian con `node scripts/sincronizar-mapa-flutter.mjs`. Los controles de zoom van en una franja bajo el plano, o en una columna lateral en áreas bajas y anchas, nunca encima del plano. La ficha es provisional y las visitas, favoritos y AR quedan para los módulos correspondientes. Los pasos siguientes describen el diseño aplicado.

**Actualización (2026-12-07): integración con el catálogo de Sprint 2.** El mapa usa el modelo `Place` y la misma instancia de `PlacesController` que Explorar y Perfil (sin segunda fuente ni segundo canal Realtime). `CampusMapController` guarda solo el estado visual. En modo demostración, `map_demo_coordinates.dart` añade las coordenadas definitivas a los 21 lugares locales de Sprint 2 por `qr_code`, conservando sus ids. En modo conectado solo se usan las coordenadas de Supabase. Al tocar un marcador se abre la ficha compartida `PlaceDetailPage` (favoritos incluidos, sin "Ver en el mapa"). La ficha del catálogo ofrece "Ver en el mapa" (`CampusMapFocusPage`) si el lugar está activo, tiene coordenadas válidas y pertenece a uno de los cuatro planos. Se eliminaron `MapPlace`, `MapPlacesSource`, la ficha provisional y los lugares de demostración generados. Si falla una actualización, incluso silenciosa (Realtime o volver a la app), `PlacesController` conserva la última lista real y registra el error. El mapa avisa entonces de que los datos podrían estar desactualizados y ofrece Reintentar; sin datos previos muestra el error, nunca la copia local. Una consulta iniciada antes de cerrar sesión no restaura datos de la sesión anterior.

**Pantallas compactas y Android (2026-12-07):**

- **Controles:** en áreas bajas y anchas (teléfono en horizontal) los controles van en una rejilla de 3 × 2 botones de 40 dp a la derecha del plano (alejar, nivel, acercar, plano completo, marcadores). Cabe desde 80 dp de alto y, si el espacio fuera menor, se reduce entera en lugar de recortar botones. En el resto, una franja bajo el plano.
- **Marcadores adaptados:** la escala inicial del pin es `lado corto del plano dibujado / 260`, limitada entre 0.6 y 1. Depende solo del tamaño a escala 1, así que no cambia con el zoom. El área táctil nunca baja de 40 × 40 dp y la punta sigue en el borde inferior central, sin perder el anclaje. Se aplica también a los planos horizontales mostrados en un teléfono vertical.
- **Mostrar u ocultar marcadores:** un botón en los cuatro planos individuales, no en el mapa general. Solo cambia la visibilidad y se conserva al cambiar de plano; no altera datos, coordenadas ni posiciones.
- **Android:** `compileSdk = 37` y AGP 9.1.1, porque `flutter_local_notifications` 23 y `androidx.core` 1.19 exigen la API 37.
- **Prueba reproducible en dispositivo físico:** `flutter drive --profile --no-dds --driver=test_driver/integration_test.dart --target=integration_test/mapa_dispositivo_test.dart -d <dispositivo>`. Cubre Sprint 2, las cinco vistas, las zonas táctiles, los conteos, el anclaje, la ficha, el zoom, el pellizco, ocultar marcadores, la orientación horizontal y el tema oscuro, y reporta tiempos de cuadro. Validada en un Huawei DUB-LX3 (Android 8.1, API 27).

1. **Copia al proyecto móvil, cuando se integre la rama de Sprint 2:**
   - `flutter/svg/*.svg` → `mobile/assets/maps/`, declarado en `pubspec.yaml` como `assets/maps/`;
   - `flutter/campus_map_views.dart` → `mobile/lib/features/map/data/`.

   `maps/` sigue siendo la fuente: si cambia un plano, se regenera y se vuelve a copiar.
2. **Clase y constructor:** `CampusMapSlot` conserva `const CampusMapSlot({super.key})`, porque AppShell la crea así. Las cinco fichas de vista sustituyen a las tres actuales, con el mismo estilo de `context.palette`.
3. **Plano:** cada plano va en `InteractiveViewer` → `AspectRatio(view.viewBox.aspectRatio)` → `LayoutBuilder` → `Stack`, con el `SvgPicture.asset(view.asset)` al fondo y los marcadores encima. La punta de cada marcador va en `(map_x · ancho, map_y · alto)`. El marcador mantiene su tamaño en pantalla dividiendo entre la escala del `TransformationController`. El plano y los marcadores se mueven juntos.
4. **Mapa general:** solo navegación. Un toque se convierte a unidades del viewBox; si cae en una `CampusMapHotspot` se abre esa vista. También se añaden botones accesibles (`Semantics`) con las mismas cuatro vistas. No muestra lugares.
5. **Datos:** los lugares vienen de la capa común de lugares (pendiente de acordar con Sprint 2):
   - cada vista muestra los lugares con `view.showsPlace(zone, floor)` y `map_x`/`map_y`;
   - los lugares sin coordenadas o de zonas sin plano van a una lista "Sin ubicación en el plano";
   - sin `.env` (modo demostración, `SupabaseInitializer.isReady == false`) se usa `CampusMapViews.fallbackCoordinates`;
   - **con Supabase configurado nunca se usan los datos locales en silencio:** si la consulta falla, el mapa muestra el error con un botón de reintento. Las coordenadas locales son solo un respaldo del modo demostración.
6. **Ficha y visitas:** al tocar un marcador se abre la ficha compartida (pendiente); el mapa no tiene ficha propia. La visita `map` solo se registra con la acción explícita de esa ficha (RPC de Franco), nunca al navegar.
7. **"Ver en el mapa"** desde la ficha o el escáner abre el mismo widget como ruta enfocada en el lugar. Así no hace falta modificar AppShell para cambiar de pestaña.
8. **Tema oscuro:** el plano se muestra siempre sobre una tarjeta clara, porque los colores del SVG son fijos. Marcadores y controles usan `context.palette`.
9. **Pruebas Flutter (las corre quien tenga Flutter):**
   - posición del marcador de `lab-fisica` para un tamaño dado;
   - las zonas táctiles abren la vista correcta;
   - las vistas sin lugares no fallan;
   - comparación visual del render con `comparar-flutter.html`.

## Pendientes

- Verificación en sitio de los detalles marcados como pendientes (escalera ↕ y estacionamiento, medidas no tomadas, rampa y escalones).
- **Verificación física de la superposición vacío (PA) / zona de mesas (PB)**: coinciden en un 71–74 %. Se conservan el vacío y Ventanillas tal como se aprobaron; solo se ajustarán tras medir en sitio.
- Verificación en sitio de la escalera exterior, las curvas de Recursos Materiales y Dirección, y los tamaños de las oficinas de planta alta.
- La rampa del estacionamiento ya está ubicada: fuera del patio, junto a su límite inferior derecho, y conecta con la carretera inferior (capturas satelitales delimitada y ampliada). Falta verificar en sitio sus dimensiones, el sentido de circulación y su unión con la calle, y elegir el punto exacto del marcador `estacionamiento`.
- Verificar en sitio la altura real del patio (35 m del levantamiento frente a ≈45–55 m que sugiere la satelital).
- Verificación en sitio del patio de maniobras: profundidades de filas, pasillos y patio; largo de los bloques; ancho del tramo de unión y de la circulación interior de la U; posición de la salida P1; forma de la escalera exterior y tamaño de los baños.
- Revisar `exports/update_map_coordinates.sql` con Sprint 1 y acordar quién lo aplica y cuándo; después, verificar en Supabase que los 21 lugares tienen `map_x`/`map_y`.
- Acordar con Sprint 2 que el panel web no sobrescriba las coordenadas (ver la sección SQL) y quién es el dueño de `map_x`/`map_y` para lugares futuros.
- Integración en Flutter dentro de `CampusMapSlot` (cinco vistas, marcadores superpuestos) siguiendo la estrategia anterior, en coordinación con Sprint 2, y comprobación real de los derivados con flutter_svg.
- Si una verificación en sitio obliga a cambiar la geometría de un plano, crear una versión 2 de su viewBox y volver a colocar sus marcadores con el editor.
