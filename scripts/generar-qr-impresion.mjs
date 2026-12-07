#!/usr/bin/env node
// Hoja imprimible con los 21 códigos QR oficiales para pruebas físicas del
// escáner (Sprint 3).
//
// - Lugares: catálogo local de Sprint 2 (mobile/lib/features/catalog/data/
//   local_seed_places.dart), mismos qr_code que supabase/seed.sql.
// - Codificación: paquete Dart `qr` 3.0.3, el mismo que usa el panel
//   administrativo a través de qr_flutter (scripts/qr/). Contenido = qr_code.
// - Verificación: cada matriz se decodifica con scripts/qr/decodificar-qr.mjs
//   (independiente del codificador) y debe dar exactamente su qr_code.
// - Salida FUERA de Git (por defecto ~/Downloads/qr_campus_upiit): index.html
//   para imprimir, svg/<qr_code>.svg y manifiesto.json.
//
// Uso:  node scripts/generar-qr-impresion.mjs [carpeta de salida]
//       node scripts/generar-qr-impresion.mjs --comprobar   (solo verifica)
// Requiere el SDK de Dart (incluido en Flutter); usa la caché de pub sin red.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { decodificarMatriz } from './qr/decodificar-qr.mjs';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const HERRAMIENTA = path.join(RAIZ, 'scripts', 'qr');
const CATALOGO = path.join(RAIZ, 'mobile', 'lib', 'features', 'catalog', 'data', 'local_seed_places.dart');
const NIVEL = 'M'; // ~15 % de corrección: más tolerante a impresión y desgaste que L.
const FORMATO = /^[a-z0-9-]{1,64}$/;
const ZONAS = { exterior: 'Zona exterior', edificio_principal: 'Edificio principal', patio_maniobras: 'Patio de maniobras' };
const PLANTAS = { 0: 'Planta baja', 1: 'Planta alta' };

/** Lee los lugares del catálogo local de Sprint 2. */
export function leerLugares() {
  const fuente = fs.readFileSync(CATALOGO, 'utf8');
  const bloques = fuente.split(/\n\s*Place\(/).slice(1);
  const campo = (b, n) => {
    const m = b.match(new RegExp(`\\n\\s*${n}: (?:'((?:[^'\\\\]|\\\\.)*)'|(null|-?\\d+|true|false))`));
    if (!m) throw new Error(`Campo ${n} no encontrado`);
    return m[1] !== undefined ? m[1].replace(/\\'/g, "'") : m[2] === 'null' ? null : m[2];
  };
  const lugares = bloques.map((b) => ({
    qrCode: campo(b, 'qrCode'),
    name: campo(b, 'name'),
    zone: campo(b, 'zone'),
    floor: campo(b, 'floor') === null ? null : Number(campo(b, 'floor')),
    active: campo(b, 'active') === 'true',
  }));
  const codigos = lugares.map((l) => l.qrCode);
  if (lugares.length !== 21) throw new Error(`Se esperaban 21 lugares y hay ${lugares.length}`);
  if (new Set(codigos).size !== 21) throw new Error('qr_code repetidos');
  for (const c of codigos) if (!FORMATO.test(c)) throw new Error(`qr_code con formato inválido: ${c}`);
  return lugares;
}

function dart(args) {
  // En Windows dart es un .bat y requiere shell; los argumentos son palabras
  // fijas o qr_code ya validados con ^[a-z0-9-]{1,64}$, sin caracteres especiales.
  for (const a of args) if (!/^[a-zA-Z0-9./-]+$/.test(a)) throw new Error(`Argumento no permitido: ${a}`);
  const r = spawnSync(['dart', ...args].join(' '), { cwd: HERRAMIENTA, encoding: 'utf8', shell: true, maxBuffer: 64 * 1024 * 1024 });
  if (r.status !== 0) throw new Error(`dart ${args.join(' ')} falló:\n${r.stderr || r.stdout}`);
  return r.stdout;
}

/** Matrices de los códigos con el paquete qr (mismo codificador del panel). */
export function generarMatrices(codigos) {
  if (!fs.existsSync(path.join(HERRAMIENTA, '.dart_tool', 'package_config.json'))) {
    dart(['pub', 'get', '--offline']);
  }
  return JSON.parse(dart(['run', 'bin/matrices.dart', NIVEL, ...codigos]));
}

function svg(filas, modulo = 10, margen = 4) {
  const n = filas.length;
  const lado = (n + 2 * margen) * modulo;
  const rects = [];
  filas.forEach((fila, r) => {
    for (let c = 0; c < n;) {
      if (fila[c] !== '1') { c++; continue; }
      let fin = c;
      while (fin < n && fila[fin] === '1') fin++;
      rects.push(`<rect x="${(c + margen) * modulo}" y="${(r + margen) * modulo}" width="${(fin - c) * modulo}" height="${modulo}"/>`);
      c = fin;
    }
  });
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${lado} ${lado}" shape-rendering="crispEdges"><rect width="${lado}" height="${lado}" fill="#fff"/><g fill="#000">${rects.join('')}</g></svg>`;
}

const html = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

function hoja(lugares, matrices, fecha) {
  const tarjetas = lugares.map((l) => {
    const ubicacion = [ZONAS[l.zone] ?? 'Campus UPIIT', l.floor === null ? null : PLANTAS[l.floor]].filter(Boolean).join(' · ');
    return `<figure class="tarjeta">${svg(matrices[l.qrCode].filas)}<figcaption><strong>${html(l.name)}</strong><code>${html(l.qrCode)}</code><span>${html(ubicacion)}</span></figcaption></figure>`;
  }).join('\n');
  return `<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><title>Códigos QR oficiales · Campus UPIIT (pruebas)</title>
<style>
@page { size: A4; margin: 10mm; }
* { box-sizing: border-box; }
body { font-family: system-ui, "Segoe UI", Roboto, sans-serif; color: #111; margin: 0; padding: 10mm; }
header { margin-bottom: 6mm; } h1 { font-size: 16pt; margin: 0 0 2mm; } p { margin: 0; font-size: 9pt; color: #444; }
.rejilla { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6mm; }
.tarjeta { margin: 0; border: 0.3mm dashed #999; border-radius: 3mm; padding: 4mm; text-align: center; break-inside: avoid; page-break-inside: avoid; }
.tarjeta svg { width: 45mm; height: 45mm; display: block; margin: 0 auto 2mm; }
figcaption { display: flex; flex-direction: column; gap: 1mm; font-size: 9pt; }
figcaption strong { font-size: 10.5pt; } code { font-size: 10pt; background: #f1f1f1; padding: 0.5mm 1.5mm; border-radius: 1mm; align-self: center; }
@media print { body { padding: 0; } .tarjeta:nth-child(12n) { break-after: page; } }
</style></head><body>
<header><h1>Códigos QR oficiales de las instalaciones · Campus UPIIT</h1>
<p>Material de PRUEBA del escáner (Sprint 3). Contenido de cada QR: el identificador <code>qr_code</code> oficial. Corrección de errores ${NIVEL}. Generado el ${fecha} con el paquete qr 3.0.3 (mismo codificador del panel administrativo) y verificado con un decodificador independiente. Imprimir al 100 %, sin ajustar a la página.</p></header>
<main class="rejilla">
${tarjetas}
</main></body></html>
`;
}

function main() {
  const comprobar = process.argv.includes('--comprobar');
  const salida = path.resolve(process.argv.slice(2).find((a) => !a.startsWith('--')) ?? path.join(os.homedir(), 'Downloads', 'qr_campus_upiit'));
  if (!comprobar && (salida === RAIZ || salida.startsWith(RAIZ + path.sep))) {
    throw new Error('La salida debe quedar fuera del repositorio (se generan archivos de impresión).');
  }
  const lugares = leerLugares();
  const matrices = generarMatrices(lugares.map((l) => l.qrCode));
  const verificados = lugares.map((l) => {
    const d = decodificarMatriz(matrices[l.qrCode].filas);
    if (d.texto !== l.qrCode) throw new Error(`${l.qrCode} se decodifica como "${d.texto}"`);
    if (d.nivel !== NIVEL || d.version !== matrices[l.qrCode].version || d.mascara !== matrices[l.qrCode].mascara) {
      throw new Error(`${l.qrCode}: formato inesperado ${JSON.stringify(d)}`);
    }
    return { ...l, version: d.version, nivel: d.nivel, mascara: d.mascara, decodificado: d.texto };
  });
  console.log(`21/21 códigos QR se decodifican exactamente como su qr_code (nivel ${NIVEL}, versiones ${[...new Set(verificados.map((v) => v.version))].join(', ')}).`);
  if (comprobar) return;

  const fecha = new Date().toISOString().slice(0, 10);
  fs.mkdirSync(path.join(salida, 'svg'), { recursive: true });
  for (const l of lugares) fs.writeFileSync(path.join(salida, 'svg', `${l.qrCode}.svg`), svg(matrices[l.qrCode].filas));
  fs.writeFileSync(path.join(salida, 'index.html'), hoja(lugares, matrices, fecha));
  fs.writeFileSync(path.join(salida, 'manifiesto.json'), JSON.stringify({ generado: fecha, nivel: NIVEL, codificador: 'qr 3.0.3 (Dart)', lugares: verificados }, null, 2));
  console.log(`Hoja imprimible: ${path.join(salida, 'index.html')}`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try { main(); } catch (e) { console.error(e.message); process.exit(1); }
}
