#!/usr/bin/env node
// Extrae de los TTF de Roboto (la fuente que usa Flutter) los anchos de avance de
// los caracteres que aparecen en los textos de los planos, y la lista de
// caracteres que Roboto no contiene. Solo módulos estándar.
//
//   node scripts/extraer-metricas-roboto.mjs <carpeta-con-roboto-regular.ttf-y-roboto-bold.ttf>
//   (en este equipo: C:\src\flutter\bin\cache\artifacts\material_fonts)
//
// Escribe scripts/datos/roboto-metricas.json, que usa generar-svg-flutter.mjs para
// colocar las figuras que sustituyen a los símbolos sin glifo en Roboto. Se versiona
// para que el generador sea reproducible sin el SDK de Flutter.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

function leerTTF(ruta) {
  const b = fs.readFileSync(ruta);
  const n = b.readUInt16BE(4);
  const t = {};
  for (let i = 0; i < n; i++) {
    const o = 12 + i * 16;
    t[b.toString('latin1', o, o + 4)] = b.readUInt32BE(o + 8);
  }
  const upm = b.readUInt16BE(t.head + 18);
  const numHM = b.readUInt16BE(t.hhea + 34);
  const mapa = new Map();
  const nSub = b.readUInt16BE(t.cmap + 2);
  for (let i = 0; i < nSub; i++) {
    const plat = b.readUInt16BE(t.cmap + 4 + i * 8), enc = b.readUInt16BE(t.cmap + 6 + i * 8);
    const so = t.cmap + b.readUInt32BE(t.cmap + 8 + i * 8);
    if (b.readUInt16BE(so) !== 4 || plat !== 3 || (enc !== 1 && enc !== 10)) continue;
    const segX2 = b.readUInt16BE(so + 6);
    const ends = so + 14, starts = ends + segX2 + 2, deltas = starts + segX2, ranges = deltas + segX2;
    for (let s = 0; s < segX2 / 2; s++) {
      const end = b.readUInt16BE(ends + s * 2), start = b.readUInt16BE(starts + s * 2);
      const delta = b.readInt16BE(deltas + s * 2), ro = b.readUInt16BE(ranges + s * 2);
      for (let c = start; c <= end && c !== 0xffff; c++) {
        let g = ro === 0 ? (c + delta) & 0xffff : b.readUInt16BE(ranges + s * 2 + ro + (c - start) * 2);
        if (ro !== 0 && g) g = (g + delta) & 0xffff;
        if (g) mapa.set(c, g);
      }
    }
  }
  return {
    tiene: (ch) => mapa.has(ch.codePointAt(0)),
    ancho: (ch) => +(b.readUInt16BE(t.hmtx + 4 * Math.min(mapa.get(ch.codePointAt(0)), numHM - 1)) / upm).toFixed(5),
  };
}

const carpeta = process.argv[2];
if (!carpeta) { console.error('Uso: node scripts/extraer-metricas-roboto.mjs <carpeta de Roboto>'); process.exit(1); }
const fuentes = { normal: leerTTF(path.join(carpeta, 'roboto-regular.ttf')), negrita: leerTTF(path.join(carpeta, 'roboto-bold.ttf')) };

// Caracteres de los textos visibles de los cinco originales
const caracteres = new Set();
for (const f of fs.readdirSync(path.join(RAIZ, 'maps/svg'))) {
  const src = fs.readFileSync(path.join(RAIZ, 'maps/svg', f), 'utf8').replace(/<!--[\s\S]*?-->/g, '');
  for (const m of src.matchAll(/<(text|tspan)\b[^>]*>([^<]*)/g)) for (const ch of m[2]) caracteres.add(ch);
}
const lista = [...caracteres].filter((ch) => ch.trim()).sort();
lista.unshift(' ');
const salida = { fuente: 'Roboto (artefactos material_fonts del SDK de Flutter)', unidades: 'em', anchos: {}, sin_glifo: [] };
for (const [peso, f] of Object.entries(fuentes)) {
  salida.anchos[peso] = {};
  for (const ch of lista) if (f.tiene(ch)) salida.anchos[peso][ch] = f.ancho(ch);
}
salida.sin_glifo = lista.filter((ch) => !fuentes.normal.tiene(ch));
const destino = path.join(RAIZ, 'scripts/datos/roboto-metricas.json');
fs.mkdirSync(path.dirname(destino), { recursive: true });
fs.writeFileSync(destino, JSON.stringify(salida, null, 2) + '\n');
console.log(`escrito ${path.relative(RAIZ, destino)}: ${lista.length} caracteres; sin glifo en Roboto: ${salida.sin_glifo.join(' ')}`);
