// Integridad de los planos aprobados y de los datos de coordenadas.
// Sustituye a la comparación con el último commit: es independiente de Git para el
// contenido (sha256 sobre texto normalizado a LF) y solo admite las revisiones
// gráficas autorizadas, comprobando que sean exactamente el cambio aprobado.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const leerLF = (rel) => fs.readFileSync(path.join(RAIZ, rel), 'utf8').replace(/\r\n/g, '\n');
const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');

/** Contenido aprobado vigente (texto con fin de línea LF). */
export const HASHES_APROBADOS = {
  'maps/svg/campus_general.svg': 'c68764a3025f2c20e0a3c766612c6e942a4a44072a758c41f59fc978645f746f',
  'maps/svg/planta_baja.svg': '51181f26952d4001a67ffca897d0c9c3598a84625a83c196a3cc7f178d07ece5',
  'maps/svg/planta_alta.svg': '7db9cd1e0011bad7948a5ccde0bf728f360d7484d9bbd4f4502c3cd68baa5172',
  'maps/svg/exterior.svg': '5d76c9262f55ed4fd2d12369f8273027ab92c8a5d212fd73f76f9ce470f747ac',
  'maps/svg/patio_maniobras.svg': '9e619a45ae129f46161f27d2bdd10c1476aa7ea8cdd1fa0d562d79b2890f3048',
  'maps/data/places.json': 'f79b7ec00add67b3f866d1f7db902f70613669fd55a56d242935bdc27b2b096c',
  'maps/data/map_coordinates.json': '8c223c6de5a15ffa3a69d58d5bd7342f0d1d4861619d1bcc1f38c48d81941d67',
};

/**
 * Revisiones exclusivamente gráficas autorizadas sobre un plano ya aprobado.
 * No cambian geometría, viewBox ni coordenadas (siguen en v1).
 */
export const REVISIONES_GRAFICAS = [
  {
    archivo: 'maps/svg/planta_baja.svg',
    // Aprobado originalmente sobre e17ac41a21c7…, que no está en ninguna rama. 9451e74 es el
    // mismo commit con el correo del autor reescrito: árbol idéntico (7ba0924f0a42…).
    base: '9451e74b5b0a2baa5f66d6927a9921da44a56255',
    fecha: '2026-12-07',
    motivo: 'La nota de esquina se superponía con «↑ Patio de maniobras»; se baja a la línea de la escala.',
    sustituciones: [
      [
        '<text class="pb-txt pb-nota" x="560" y="-26" style="text-anchor:end">Planta baja · esquema de orientación · coord. v1</text>',
        '<text class="pb-txt pb-nota" x="560" y="694" style="text-anchor:end">Planta baja · esquema de orientación · coord. v1</text>',
      ],
    ],
  },
];

/** Verifica sumas aprobadas y que cada revisión gráfica sea exactamente la autorizada. */
export function verificarIntegridad() {
  for (const [rel, hash] of Object.entries(HASHES_APROBADOS)) {
    assert.equal(sha256(leerLF(rel)), hash, `${rel} difiere del contenido aprobado`);
  }
  for (const r of REVISIONES_GRAFICAS) {
    const base = execFileSync('git', ['show', `${r.base}:${r.archivo}`], { cwd: RAIZ, encoding: 'utf8' }).replace(/\r\n/g, '\n');
    let esperado = base;
    for (const [antes, despues] of r.sustituciones) {
      assert.equal(esperado.split(antes).length, 2, `${r.archivo}: el texto original de la revisión no aparece una sola vez`);
      esperado = esperado.replace(antes, despues);
    }
    assert.equal(leerLF(r.archivo), esperado, `${r.archivo}: solo se admite la revisión gráfica autorizada sobre ${r.base}`);
  }
}
