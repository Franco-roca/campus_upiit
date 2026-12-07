# Mapas interactivos UPIIT — Sprint 3 (prototipo)

Prototipo independiente, sin dependencias (HTML, CSS, JS y SVG nativos).
Estado: **planta baja aprobada** (distribución esquemática, revisión visual v2) con el **sistema de coordenadas v1 congelado**. Las dimensiones siguen siendo aproximadas y hay detalles pendientes de verificar en sitio.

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

## Estructura

| Archivo | Contenido |
|---|---|
| `svg/planta_baja.svg` | Geometría base editable, por capas, **sin marcadores** |
| `index.html`, `visor.css`, `visor.js` | Visor: plano completo, zoom (rueda, pellizco, botones, teclas), desplazamiento, coordenadas del cursor, cuadrícula de 1 m, resaltado de los lugares oficiales |
| `data/places.json` | Copia de solo lectura de los 21 lugares de `supabase/seed.sql`, con clave `qr_code` y `map_x/map_y` en `null` |
| `../scripts/serve-maps.mjs` | Servidor local de pruebas |

### Capas del SVG

- `#capa-espacios`
- `#capa-escaleras`
- `#capa-bordes`
- `#contorno`
- `#capa-puertas`
- `#capa-etiquetas`
- `#escala`

Los 7 espacios oficiales de planta baja llevan `data-qr`: `entrada-edificio` (puerta), `lobby`, `lab-electronica`, `lab-fisica`, `lab-quimica`, `lab-biologia` y `banos-pb`. Ningún otro espacio lleva `data-qr`. El salón 104, Enfermería, Red de Género, Recursos Financieros, los salones 101–103, las escaleras, la rampa y los escalones son solo visuales.

La capa interactiva (resaltado, y en el futuro los marcadores) vive en el visor, en `#capa-dinamica`, separada del SVG base.

## Coordenadas

- `map_x = x / 640` y `map_y = y / 740`, respecto al **viewBox completo** `0 0 640 740`, márgenes incluidos. Origen arriba a la izquierda.
- El visor inserta el SVG base en identidad y calcula la posición con la inversa de `getScreenCTM()`. Por eso el resultado no depende del zoom, del desplazamiento ni del `preserveAspectRatio`.
- Escala esquemática: 20 unidades = 1 m. El edificio está desplazado (40, 40), con 2 m de margen.
- **Planta baja: sistema de coordenadas v1 CONGELADO.**

  | Parámetro | Valor |
  |---|---|
  | viewBox | `0 0 640 740` (min-x 0, min-y 0, ancho 640, alto 740) |
  | Origen del edificio | (40, 40) unidades: grupo `#edificio` con `translate(40 40)` |
  | Escala esquemática | 20 unidades = 1 m |
  | Edificio | 560 × 660 unidades (≈ 28 × 33 m esquemáticos) |
  | Fórmula | `map_x = x / 640`, `map_y = y / 740` |

  No se deben cambiar el viewBox, el origen ni la escala. Si en algún momento hiciera falta, se crearía una versión 2 y habría que recalcular cualquier coordenada guardada. `places.json` lo marca con `viewBox_congelado: true` y `coordenadas_version: 1`. `map_x` y `map_y` siguen vacíos hasta que exista el editor de coordenadas.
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

## Pendientes

- Verificación en sitio de los detalles marcados como pendientes (escalera ↕ y estacionamiento, medidas no tomadas, rampa y escalones).
- Siguientes vistas: planta alta, exterior, patio corregido.
- Editor de puntos y exportación JSON / SQL revisable.
- Pruebas automatizadas en `tests/maps/`.
