#!/usr/bin/env node
// Genera las versiones derivadas de los cinco planos para flutter_svg y la
// configuración de las cinco vistas del mapa móvil. Solo módulos estándar.
//
//   node scripts/generar-svg-flutter.mjs              escribe maps/flutter/
//   node scripts/generar-svg-flutter.mjs --comprobar  verifica que maps/flutter/ esté al día
//
// Los originales de maps/svg/ y las coordenadas de maps/data/ solo se leen.
// Transformaciones (todas equivalentes en el render del navegador):
//   1. Reglas CSS de <style> (solo selectores de una clase) y atributos style=""
//      -> atributos de presentación, con la misma cascada (CSS > atributo; style > CSS).
//   2. Rellenos <pattern> (solo sobre <rect>) -> color de fondo + polígonos
//      exactos de cada franja de la trama, recortados al rectángulo.
//   3. <tspan dy="..."> -> y absoluta.
//   4. Símbolos sin glifo en Roboto (▸ ↑ ↓ ↕) en textos visibles -> polígonos del mismo
//      color, colocados según la alineación del texto con las métricas de
//      scripts/datos/roboto-metricas.json (el resto del texto no cambia).
//   5. Se eliminan class, style, <style>, <pattern> y <defs> vacíos.
// No cambian viewBox, width/height, ids, data-* ni geometría.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const MAPS = path.join(RAIZ, 'maps');
const SALIDA = path.join(MAPS, 'flutter');
const ORDEN = ['campus_general', 'planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'];
const ASSET_BASE = 'assets/maps/';

const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');
const num = (n) => { const r = Math.round(n * 1000) / 1000; return String(Object.is(r, -0) ? 0 : r); };
// Con core.autocrlf=true un clon en Windows puede tener CRLF: se normaliza a LF al leer
// para que el contenido, los sha256 y --comprobar no dependan del sistema.
const leerLF = (p) => fs.readFileSync(p, 'utf8').replace(/\r\n/g, '\n');
function fallo(msg) { throw new Error('generar-svg-flutter: ' + msg); }

// ---------- XML mínimo (los SVG del proyecto son simples y bien formados) ----------
export function parsearXML(src) {
  let i = 0;
  const raiz = { type: 'doc', children: [] };
  const pila = [raiz];
  const top = () => pila[pila.length - 1];
  while (i < src.length) {
    if (src.startsWith('<!--', i)) {
      const f = src.indexOf('-->', i); if (f < 0) fallo('comentario sin cerrar');
      top().children.push({ type: 'raw', raw: src.slice(i, f + 3) }); i = f + 3;
    } else if (src.startsWith('<?', i)) {
      const f = src.indexOf('?>', i);
      top().children.push({ type: 'raw', raw: src.slice(i, f + 2) }); i = f + 2;
    } else if (src.startsWith('</', i)) {
      const f = src.indexOf('>', i);
      const nombre = src.slice(i + 2, f).trim();
      const el = pila.pop();
      if (!el || el.name !== nombre) fallo(`cierre inesperado </${nombre}>`);
      i = f + 1;
    } else if (src[i] === '<') {
      const m = /^<([A-Za-z][\w:-]*)/.exec(src.slice(i, i + 80));
      if (!m) fallo('etiqueta inválida en ' + i);
      const el = { type: 'el', name: m[1], attrs: [], children: [] };
      i += m[0].length;
      const reAttr = /\s*([^\s=\/>]+)\s*=\s*"([^"]*)"/y;
      for (;;) {
        reAttr.lastIndex = i;
        const a = reAttr.exec(src);
        if (!a) break;
        el.attrs.push([a[1], a[2]]); i = reAttr.lastIndex;
      }
      const resto = /^\s*(\/?)>/.exec(src.slice(i, i + 40));
      if (!resto) fallo(`etiqueta <${el.name}> mal cerrada`);
      i += resto[0].length;
      top().children.push(el);
      if (resto[1] !== '/') pila.push(el); else el.cerrada = true;
    } else {
      const f = src.indexOf('<', i);
      const fin = f < 0 ? src.length : f;
      top().children.push({ type: 'raw', raw: src.slice(i, fin) }); i = fin;
    }
  }
  if (pila.length !== 1) fallo('elementos sin cerrar');
  return raiz;
}
const esc = (v) => v.replace(/"/g, '&quot;');
export function serializar(n) {
  if (n.type === 'doc') return n.children.map(serializar).join('');
  if (n.type === 'raw') return n.raw;
  const attrs = n.attrs.map(([k, v]) => ` ${k}="${esc(v)}"`).join('');
  if (!n.children.length && n.cerrada) return `<${n.name}${attrs}/>`;
  return `<${n.name}${attrs}>${n.children.map(serializar).join('')}</${n.name}>`;
}
export const attr = (el, k) => { const a = el.attrs.find((x) => x[0] === k); return a ? a[1] : undefined; };
const setAttr = (el, k, v) => { const a = el.attrs.find((x) => x[0] === k); if (a) a[1] = v; else el.attrs.push([k, v]); };
const delAttr = (el, k) => { el.attrs = el.attrs.filter((x) => x[0] !== k); };
export function* recorrer(n, padres = []) {
  if (n.type === 'el') yield [n, padres];
  for (const c of n.children || []) if (c.type !== 'raw') yield* recorrer(c, n.type === 'el' ? [...padres, n] : padres);
}
const elementos = (n) => (n.children || []).filter((c) => c.type === 'el');

// ---------- CSS ----------
function parsearDeclaraciones(txt) {
  return txt.split(';').map((d) => d.trim()).filter(Boolean).map((d) => {
    const p = d.indexOf(':'); if (p < 0) fallo('declaración inválida: ' + d);
    return [d.slice(0, p).trim(), d.slice(p + 1).trim()];
  });
}
function parsearCSS(css) {
  const reglas = [];
  const re = /\.([\w-]+)\s*\{([^}]*)\}/g;
  let m;
  while ((m = re.exec(css))) reglas.push({ clase: m[1], decl: parsearDeclaraciones(m[2]) });
  if (css.replace(re, '').trim()) fallo('CSS con selectores no soportados: ' + css.replace(re, '').trim().slice(0, 80));
  return reglas;
}
const PROPIEDADES = new Set(['fill', 'stroke', 'stroke-width', 'stroke-linejoin', 'stroke-linecap', 'stroke-dasharray',
  'stroke-opacity', 'fill-opacity', 'opacity', 'font-family', 'font-size', 'font-weight', 'font-style', 'letter-spacing', 'text-anchor']);
function normalizarValor(prop, v) {
  if (prop === 'font-family') return v.replace(/["']/g, '').replace(/\s*,\s*/g, ', ');
  if (/^-?[\d.]+px$/.test(v)) return v.slice(0, -2);
  return v;
}

// ---------- Tramas ----------
function parsearPatron(el) {
  const w = +attr(el, 'width'), h = +attr(el, 'height');
  if (attr(el, 'patternUnits') !== 'userSpaceOnUse') fallo('patrón sin userSpaceOnUse: ' + attr(el, 'id'));
  if (attr(el, 'x') || attr(el, 'y')) fallo('patrón con desplazamiento no soportado');
  let ang = 0;
  const t = attr(el, 'patternTransform');
  if (t) { const m = /^rotate\(\s*(-?[\d.]+)\s*\)$/.exec(t.trim()); if (!m) fallo('patternTransform no soportado: ' + t); ang = +m[1]; }
  const hijos = elementos(el);
  const fondo = hijos.find((c) => c.name === 'rect');
  const linea = hijos.find((c) => c.name === 'line');
  if (hijos.length !== 2 || !fondo || !linea) fallo('patrón con contenido no soportado: ' + attr(el, 'id'));
  if (+(attr(fondo, 'x') || 0) !== 0 || +(attr(fondo, 'y') || 0) !== 0 || +attr(fondo, 'width') !== w || +attr(fondo, 'height') !== h) fallo('fondo del patrón no cubre la tesela');
  const [x1, y1, x2, y2] = ['x1', 'y1', 'x2', 'y2'].map((k) => +(attr(linea, k) || 0));
  const sw = +attr(linea, 'stroke-width');
  let eje, centro, periodo;
  if (y1 === y2 && Math.min(x1, x2) <= 0 && Math.max(x1, x2) >= w) { eje = 'v'; centro = y1; periodo = h; }
  else if (x1 === x2 && Math.min(y1, y2) <= 0 && Math.max(y1, y2) >= h) { eje = 'u'; centro = x1; periodo = w; }
  else fallo('línea de patrón no soportada: ' + attr(el, 'id'));
  // El contenido de cada tesela se recorta a la tesela: la franja visible es [centro−sw/2, centro+sw/2] ∩ [0, periodo].
  const a = Math.max(0, centro - sw / 2), b = Math.min(periodo, centro + sw / 2);
  return { id: attr(el, 'id'), ang, fondo: attr(fondo, 'fill'), color: attr(linea, 'stroke'), eje, a, b, periodo };
}
const rotar = ([x, y], grados) => { const r = grados * Math.PI / 180, c = Math.cos(r), s = Math.sin(r); return [x * c - y * s, x * s + y * c]; };
function recortar(poli, k, signo, limite) { // conserva signo*(p[k] - limite) >= 0
  const out = [];
  for (let i = 0; i < poli.length; i++) {
    const P = poli[i], Q = poli[(i + 1) % poli.length];
    const dp = signo * (P[k] - limite), dq = signo * (Q[k] - limite);
    if (dp >= 0) out.push(P);
    if ((dp >= 0) !== (dq >= 0)) { const t = dp / (dp - dq); out.push([P[0] + t * (Q[0] - P[0]), P[1] + t * (Q[1] - P[1])]); }
  }
  return out;
}
const area = (p) => Math.abs(p.reduce((s, P, i) => { const Q = p[(i + 1) % p.length]; return s + P[0] * Q[1] - Q[0] * P[1]; }, 0)) / 2;
export function franjasDeTrama(patron, x, y, w, h) {
  const esquinas = [[x, y], [x + w, y], [x + w, y + h], [x, y + h]].map((p) => rotar(p, -patron.ang));
  const k = patron.eje === 'u' ? 0 : 1;
  const vals = esquinas.map((p) => p[k]);
  const min = Math.min(...vals), max = Math.max(...vals);
  const poligonos = [];
  for (let n = Math.floor((min - patron.b) / patron.periodo); n <= Math.ceil((max - patron.a) / patron.periodo); n++) {
    let p = recortar(esquinas, k, 1, patron.a + n * patron.periodo);
    if (p.length) p = recortar(p, k, -1, patron.b + n * patron.periodo);
    if (p.length >= 3 && area(p) > 1e-6) poligonos.push(p.map((q) => rotar(q, patron.ang)));
  }
  return poligonos;
}

// ---------- Símbolos sin glifo en Roboto ----------
// Roboto (la fuente de Flutter) no contiene ▸ ↑ ↓ ↕: Flutter web los dibuja como
// recuadros hasta que descarga una fuente de respaldo. Se sustituyen por figuras.
// Figuras en em: origen en el borde izquierdo del símbolo sobre la línea base
// (y negativa hacia arriba). `avance` es el ancho que ocupa el símbolo.
export const SIMBOLOS = {
  '↑': { avance: 0.6, puntos: [[0.3, -0.76], [0.52, -0.5], [0.345, -0.5], [0.345, 0.02], [0.255, 0.02], [0.255, -0.5], [0.08, -0.5]] },
  '↓': { avance: 0.6, puntos: [[0.3, 0.02], [0.52, -0.24], [0.345, -0.24], [0.345, -0.76], [0.255, -0.76], [0.255, -0.24], [0.08, -0.24]] },
  '↕': { avance: 0.6, puntos: [[0.3, -0.82], [0.52, -0.58], [0.345, -0.58], [0.345, -0.12], [0.52, -0.12], [0.3, 0.12], [0.08, -0.12], [0.255, -0.12], [0.255, -0.58], [0.08, -0.58]] },
  '▸': { avance: 0.6, puntos: [[0.14, -0.54], [0.5, -0.33], [0.14, -0.12]] },
};
let metricasRoboto = null;
function metricas() {
  if (!metricasRoboto) metricasRoboto = JSON.parse(leerLF(path.join(RAIZ, 'scripts', 'datos', 'roboto-metricas.json')));
  return metricasRoboto;
}
/** Ancho en em de [texto] en Roboto (sin interletraje). */
export function anchoTexto(texto, negrita) {
  const tabla = metricas().anchos[negrita ? 'negrita' : 'normal'];
  let total = 0;
  for (const ch of texto) {
    if (tabla[ch] === undefined) fallo(`carácter sin métrica de Roboto: "${ch}" (ejecuta scripts/extraer-metricas-roboto.mjs)`);
    total += tabla[ch];
  }
  return total;
}
function heredado(el, padres, k) {
  for (const n of [el, ...[...padres].reverse()]) { const v = attr(n, k); if (v !== undefined) return v; }
  return undefined;
}
/**
 * Coloca el símbolo y el resto del texto. La posición del texto depende solo del
 * avance del símbolo y del espacio; la de la figura usa además el ancho del texto.
 */
export function colocarSimbolo({ x, anchor, alInicio, avance, espacio, anchoResto }) {
  const G = avance, s = espacio, T = anchoResto;
  if (alInicio) {
    if (anchor === 'start') return { textoX: x + G + s, simboloX: x };
    if (anchor === 'middle') { const tx = x + (G + s) / 2; return { textoX: tx, simboloX: tx - T / 2 - s - G }; }
    return { textoX: x, simboloX: x - T - s - G };
  }
  if (anchor === 'start') return { textoX: x, simboloX: x + T + s };
  if (anchor === 'middle') { const tx = x - (G + s) / 2; return { textoX: tx, simboloX: tx + T / 2 + s }; }
  return { textoX: x - G - s, simboloX: x - G };
}
function convertirSimbolos(svg, nombre) {
  const reSimbolo = new RegExp(`[${Object.keys(SIMBOLOS).join('')}]`, 'u');
  const textos = [...recorrer(svg)].filter(([el]) => el.name === 'text');
  for (const [el, padres] of textos) {
    const contenido = el.children.map((c) => (c.type === 'raw' ? c.raw : '\u0000')).join('');
    if (!reSimbolo.test(contenido)) continue;
    if (elementos(el).some((c) => c.name !== 'title')) fallo(`símbolo en un texto con tspan en ${nombre}: no soportado`);
    if (heredado(el, padres, 'letter-spacing')) fallo(`símbolo en un texto con letter-spacing en ${nombre}`);
    const chars = [...contenido.trim()];
    const alInicio = reSimbolo.test(chars[0]);
    const alFinal = reSimbolo.test(chars[chars.length - 1]);
    if (alInicio === alFinal || chars.filter((c) => reSimbolo.test(c)).length !== 1) fallo(`símbolo en posición no soportada en ${nombre}: "${contenido}"`);
    const simbolo = alInicio ? chars[0] : chars[chars.length - 1];
    const sinSimbolo = alInicio ? chars.slice(1) : chars.slice(0, -1);
    const conEspacio = alInicio ? sinSimbolo[0] === ' ' : sinSimbolo[sinSimbolo.length - 1] === ' ';
    const resto = sinSimbolo.join('').trim();
    const tam = +(heredado(el, padres, 'font-size') ?? 16);
    const peso = String(heredado(el, padres, 'font-weight') ?? 'normal');
    const negrita = peso === 'bold' || (+peso >= 600);
    const anchor = heredado(el, padres, 'text-anchor') ?? 'start';
    const relleno = heredado(el, padres, 'fill') ?? '#000000';
    const def = SIMBOLOS[simbolo];
    const { textoX, simboloX } = colocarSimbolo({
      x: +(attr(el, 'x') ?? 0), anchor, alInicio,
      avance: def.avance * tam,
      espacio: conEspacio ? anchoTexto(' ', negrita) * tam : 0,
      anchoResto: anchoTexto(resto, negrita) * tam,
    });
    const y = +(attr(el, 'y') ?? 0);
    setAttr(el, 'x', num(textoX));
    el.children = [{ type: 'raw', raw: resto }];
    const figura = { type: 'el', name: 'polygon', cerrada: true, children: [], attrs: [
      ['points', def.puntos.map(([px, py]) => num(simboloX + px * tam) + ',' + num(y + py * tam)).join(' ')],
      ['fill', relleno], ['stroke', 'none'], ['data-simbolo', simbolo],
    ] };
    const padre = padres[padres.length - 1];
    const i = padre.children.indexOf(el);
    const transform = attr(el, 'transform');
    if (transform) {
      // La figura comparte el sistema de coordenadas del texto, incluida su transformación.
      delAttr(el, 'transform');
      padre.children[i] = { type: 'el', name: 'g', attrs: [['transform', transform]], children: [el, figura] };
    } else {
      padre.children.splice(i + 1, 0, figura);
    }
  }
}

// ---------- Derivación de un SVG ----------
const GEOMETRIA_RECT = ['x', 'y', 'width', 'height', 'rx', 'ry'];
export function derivar(fuente, nombre) {
  const doc = parsearXML(fuente);
  const svg = elementos(doc).find((e) => e.name === 'svg');
  if (!svg) fallo('sin <svg> raíz');
  const reglas = [], patrones = new Map();
  for (const [el] of recorrer(svg)) {
    if (el.name === 'style') reglas.push(...parsearCSS(el.children.map((c) => c.raw || '').join('')));
    if (el.name === 'pattern') patrones.set(attr(el, 'id'), parsearPatron(el));
  }
  const conTrama = [];
  for (const [el, padres] of recorrer(svg)) {
    if (['style', 'pattern', 'defs', 'title'].includes(el.name) || padres.some((p) => p.name === 'pattern' || p.name === 'style')) continue;
    const clases = (attr(el, 'class') || '').split(/\s+/).filter(Boolean);
    const decl = [];
    for (const r of reglas) if (clases.includes(r.clase)) decl.push(...r.decl);
    if (attr(el, 'style')) decl.push(...parsearDeclaraciones(attr(el, 'style')));
    for (const [p, v] of decl) {
      if (!PROPIEDADES.has(p)) fallo(`propiedad CSS no soportada "${p}" en ${nombre}`);
      setAttr(el, p, normalizarValor(p, v));
    }
    for (const [k, v] of el.attrs) {
      if (PROPIEDADES.has(k)) { const nv = normalizarValor(k, v); if (nv !== v) setAttr(el, k, nv); }
    }
    delAttr(el, 'class'); delAttr(el, 'style');
    const relleno = attr(el, 'fill');
    if (relleno && /^url\(/.test(relleno)) {
      const id = /^url\(#([^)]+)\)$/.exec(relleno)?.[1];
      if (!patrones.has(id)) fallo('relleno con referencia desconocida: ' + relleno);
      if (el.name !== 'rect' || attr(el, 'transform')) fallo('trama sobre un elemento no soportado en ' + nombre);
      if (attr(el, 'stroke') === undefined) fallo('elemento con trama sin stroke explícito en ' + nombre);
      conTrama.push([el, padres[padres.length - 1], patrones.get(id)]);
    }
  }
  // Rellenos con trama -> grupo: fondo + franjas + contorno
  for (const [el, padre, pat] of conTrama) {
    const g = { type: 'el', name: 'g', attrs: [], children: [] };
    const fondo = { type: 'el', name: 'rect', attrs: [], children: [], cerrada: true };
    const contorno = { type: 'el', name: 'rect', attrs: [], children: [], cerrada: true };
    for (const [k, v] of el.attrs) {
      if (GEOMETRIA_RECT.includes(k)) { fondo.attrs.push([k, v]); contorno.attrs.push([k, v]); }
      else if (k.startsWith('stroke')) contorno.attrs.push([k, v]);
      else if (k !== 'fill') g.attrs.push([k, v]);
    }
    fondo.attrs.push(['fill', pat.fondo], ['stroke', 'none']);
    contorno.attrs.push(['fill', 'none']);
    g.children.push(...el.children.filter((c) => c.type === 'el'), fondo);
    const [x, y, w, h] = ['x', 'y', 'width', 'height'].map((k) => +(attr(el, k) || 0));
    if (attr(el, 'rx') || attr(el, 'ry')) fallo('trama sobre rectángulo redondeado no soportada');
    for (const p of franjasDeTrama(pat, x, y, w, h)) {
      g.children.push({ type: 'el', name: 'polygon', cerrada: true, children: [],
        attrs: [['points', p.map((q) => num(q[0]) + ',' + num(q[1])).join(' ')], ['fill', pat.color], ['stroke', 'none']] });
    }
    if (attr(el, 'stroke') !== 'none') g.children.push(contorno);
    padre.children[padre.children.indexOf(el)] = g;
  }
  // tspan dy -> y absoluta
  for (const [el] of recorrer(svg)) {
    if (el.name !== 'text') continue;
    let yActual = attr(el, 'y') !== undefined ? +attr(el, 'y') : null;
    for (const t of elementos(el)) {
      if (t.name !== 'tspan') continue;
      if (attr(t, 'y') !== undefined) yActual = +attr(t, 'y');
      const dy = attr(t, 'dy');
      if (dy !== undefined) {
        if (!/^-?[\d.]+$/.test(dy.trim()) || yActual === null) fallo('dy no soportado en ' + nombre);
        yActual += +dy; delAttr(t, 'dy'); setAttr(t, 'y', num(yActual));
      }
    }
  }
  // Símbolos sin glifo en Roboto -> figuras vectoriales
  convertirSimbolos(svg, nombre);
  // Quitar <style>, <pattern> y <defs> vacíos
  const limpiar = (n) => {
    if (!n.children) return;
    n.children = n.children.filter((c) => !(c.type === 'el' && (c.name === 'style' || c.name === 'pattern')));
    n.children.forEach(limpiar);
    n.children = n.children.filter((c) => !(c.type === 'el' && c.name === 'defs' && !elementos(c).length));
  };
  limpiar(svg);
  // Quitar líneas que quedaron vacías
  const salida = serializar(doc).replace(/\n[ \t]*(?=\n)/g, '');
  const cabecera = `<!--
  DERIVADO para flutter_svg por scripts/generar-svg-flutter.mjs. NO EDITAR A MANO: regenerar.
  Fuente: maps/svg/${nombre}.svg (sha256 ${sha256(fuente)}).
  Mismo viewBox, tamaño, ids, data-*, etiquetas y geometría que el original. Estilos en línea,
  tramas convertidas en polígonos, tspan con y absoluta y símbolos ▸ ↑ ↓ ↕ dibujados
  como polígonos (Roboto no los contiene). Sin <style>, <pattern>, class ni style.
-->
`;
  const fin = salida.indexOf('?>') + 2;
  return salida.slice(0, fin) + '\n' + cabecera + salida.slice(fin).replace(/^\n/, '');
}

// ---------- Zonas de navegación del mapa general ----------
function puntosDePath(d) {
  const tokens = d.match(/[A-Za-z]|-?\d*\.?\d+(?:e-?\d+)?/g) || [];
  const pts = []; let cmd = null, cur = [0, 0], i = 0;
  const n = () => +tokens[i++];
  while (i < tokens.length) {
    if (/[A-Za-z]/.test(tokens[i])) cmd = tokens[i++];
    if (cmd !== cmd.toUpperCase() && cmd !== 'z') fallo('comando relativo no soportado en path de navegación: ' + cmd);
    if (cmd === 'Z' || cmd === 'z') continue;
    const tam = { M: 2, L: 2, H: 1, V: 1, Q: 4, C: 6, S: 4, T: 2 }[cmd];
    if (!tam) fallo('comando de path no soportado: ' + cmd);
    const v = Array.from({ length: tam }, n);
    if (cmd === 'H') cur = [v[0], cur[1]]; else if (cmd === 'V') cur = [cur[0], v[0]];
    else { for (let k = 0; k < v.length; k += 2) pts.push([v[k], v[k + 1]]); cur = [v[v.length - 2], v[v.length - 1]]; }
    pts.push(cur);
  }
  return pts;
}
function zonasNavegacion(fuente) {
  const svg = elementos(parsearXML(fuente)).find((e) => e.name === 'svg');
  const zonas = [];
  for (const [el, padres] of recorrer(svg)) {
    const destino = attr(el, 'data-vista-destino');
    if (!destino) continue;
    if ([el, ...padres].some((p) => attr(p, 'transform'))) fallo('zona de navegación con transform');
    // La zona táctil es el rectángulo envolvente del contorno: la primera forma del grupo.
    // Con curvas se usan también los puntos de control, así que la caja nunca queda corta.
    const pts = [];
    const contorno = [...recorrer(el)].map(([h]) => h).find((h) => h.name === 'path' || h.name === 'rect');
    if (!contorno) fallo('zona de navegación sin contorno: ' + attr(el, 'id'));
    if (contorno.name === 'path') pts.push(...puntosDePath(attr(contorno, 'd')));
    else { const [x, y, w, hh] = ['x', 'y', 'width', 'height'].map((k) => +(attr(contorno, k) || 0)); pts.push([x, y], [x + w, y + hh]); }
    const xs = pts.map((p) => p[0]), ys = pts.map((p) => p[1]);
    const x = Math.min(...xs), y = Math.min(...ys);
    zonas.push({ id: attr(el, 'id'), vista_destino: destino, etiqueta: attr(el, 'aria-label') || null,
      rect: { x: +num(x), y: +num(y), ancho: +num(Math.max(...xs) - x), alto: +num(Math.max(...ys) - y) } });
  }
  // Las zonas más pequeñas primero: tienen prioridad al tocar
  return zonas.sort((a, b) => a.rect.ancho * a.rect.alto - b.rect.ancho * b.rect.alto);
}

// ---------- Configuración de vistas ----------
function generarConfiguracion(fuentes, derivados) {
  const catalogo = JSON.parse(fs.readFileSync(path.join(MAPS, 'data', 'places.json'), 'utf8'));
  const coords = JSON.parse(fs.readFileSync(path.join(MAPS, 'data', 'map_coordinates.json'), 'utf8'));
  const vistas = ORDEN.map((id) => {
    const v = catalogo.vistas[id];
    if (!v || !v.viewBox_congelado) fallo('vista sin viewBox congelado: ' + id);
    const vbSvg = /<svg[^>]*viewBox="([^"]+)"/.exec(derivados[id])[1];
    if (vbSvg !== v.viewBox) fallo('viewBox distinto en ' + id);
    const [x, y, ancho, alto] = v.viewBox.split(/\s+/).map(Number);
    const general = v.tipo === 'general';
    if (!general) {
      const vc = coords.vistas[id];
      if (!vc || vc.viewBox !== v.viewBox || vc.coordenadas_version !== v.coordenadas_version) fallo('metadatos de coordenadas distintos en ' + id);
    }
    const lugares = general ? [] : coords.places.filter((p) => p.zone === v.zone && p.floor === v.floor)
      .map((p) => ({ qr_code: p.qr_code, map_x: p.map_x, map_y: p.map_y }));
    if (lugares.length !== v.lugares_esperados) fallo(`lugares esperados en ${id}: ${v.lugares_esperados}, hay ${lugares.length}`);
    return {
      id, titulo: v.titulo, tipo: general ? 'general' : 'plano', solo_navegacion: general,
      asset: ASSET_BASE + id + '.svg', svg_derivado: 'flutter/svg/' + id + '.svg', svg_original: v.svg,
      sha256_original: sha256(fuentes[id]), sha256_derivado: sha256(derivados[id]),
      viewBox: { x, y, ancho, alto }, relacion_aspecto: +(ancho / alto).toFixed(6),
      zone: v.zone, floor: v.floor, coordenadas_version: v.coordenadas_version, lugares_esperados: v.lugares_esperados,
      zonas_navegacion: general ? zonasNavegacion(fuentes[id]) : [],
      coordenadas_respaldo: lugares,
    };
  });
  return {
    formato: 'upiit-campus-map-views', version: 1,
    generado_por: 'scripts/generar-svg-flutter.mjs',
    fuentes: { vistas: 'maps/data/places.json', coordenadas: 'maps/data/map_coordinates.json', coordenadas_generadas: coords.generado },
    convencion_marcador: 'La punta del marcador va en (map_x · ancho, map_y · alto) del plano completo dibujado con la relación de aspecto del viewBox.',
    nota_coordenadas_respaldo: 'Copia de map_coordinates.json EXCLUSIVAMENTE para el modo demostración (SupabaseInitializer.isReady == false) y las pruebas. Con Supabase configurado, los marcadores se leen de places.map_x/map_y; si la consulta falla se muestra el error con opción de reintentar y nunca se sustituyen en silencio por estos datos locales.',
    nota_compatibilidad: 'Compatibilidad comprobada solo en navegador. La compatibilidad definitiva de los SVG con flutter_svg y del código Dart generado requiere una prueba real en Flutter (flutter analyze, flutter test y render en dispositivo).',
    vistas,
  };
}

const dartStr = (s) => s === null || s === undefined ? 'null' : `'${String(s).replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`;
const dartNum = (n) => (Number.isInteger(n) ? n.toFixed(1) : String(n));
function generarDart(cfg) {
  const vistas = cfg.vistas.map((v) => `    CampusMapView(
      id: ${dartStr(v.id)},
      title: ${dartStr(v.titulo)},
      asset: ${dartStr(v.asset)},
      viewBox: CampusMapViewBox(${[v.viewBox.x, v.viewBox.y, v.viewBox.ancho, v.viewBox.alto].map(dartNum).join(', ')}),
      navigationOnly: ${v.solo_navegacion},
      zone: ${dartStr(v.zone)},
      floor: ${v.floor === null ? 'null' : v.floor},
      coordinatesVersion: ${v.coordenadas_version === null ? 'null' : v.coordenadas_version},
      expectedPlaces: ${v.lugares_esperados},
      hotspots: <CampusMapHotspot>[${v.zonas_navegacion.map((z) => `
        CampusMapHotspot(targetViewId: ${dartStr(z.vista_destino)}, label: ${dartStr(z.etiqueta)}, left: ${dartNum(z.rect.x)}, top: ${dartNum(z.rect.y)}, width: ${dartNum(z.rect.ancho)}, height: ${dartNum(z.rect.alto)}),`).join('')}${v.zonas_navegacion.length ? '\n      ' : ''}],
    ),`).join('\n');
  const respaldo = cfg.vistas.flatMap((v) => v.coordenadas_respaldo)
    .map((p) => `    ${dartStr(p.qr_code)}: <double>[${dartNum(p.map_x)}, ${dartNum(p.map_y)}],`).join('\n');
  return `// GENERADO por scripts/generar-svg-flutter.mjs. NO EDITAR A MANO: regenerar.
// Fuentes: maps/data/places.json (vistas y viewBox congelados) y
// maps/data/map_coordinates.json (coordenadas definitivas v1).
// Destino previsto: mobile/lib/features/map/data/campus_map_views.dart (Sprint 3).
// PENDIENTE: la compatibilidad definitiva de este código y de los SVG derivados
// requiere una prueba real en Flutter (flutter analyze, flutter test y render en dispositivo).

/// viewBox congelado de un plano, en unidades del SVG.
class CampusMapViewBox {
  const CampusMapViewBox(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;

  double get aspectRatio => width / height;
}

/// Zona táctil del mapa general que abre otra vista (solo navegación).
class CampusMapHotspot {
  const CampusMapHotspot({
    required this.targetViewId,
    required this.label,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final String targetViewId;
  final String? label;
  final double left;
  final double top;
  final double width;
  final double height;

  /// [x] e [y] en unidades del viewBox.
  bool contains(double x, double y) =>
      x >= left && x <= left + width && y >= top && y <= top + height;
}

/// Una de las cinco vistas del mapa móvil.
class CampusMapView {
  const CampusMapView({
    required this.id,
    required this.title,
    required this.asset,
    required this.viewBox,
    required this.navigationOnly,
    required this.zone,
    required this.floor,
    required this.coordinatesVersion,
    required this.expectedPlaces,
    required this.hotspots,
  });

  final String id;
  final String title;
  final String asset;
  final CampusMapViewBox viewBox;
  final bool navigationOnly;
  final String? zone;
  final int? floor;
  final int? coordinatesVersion;
  final int expectedPlaces;
  final List<CampusMapHotspot> hotspots;

  /// Un lugar se dibuja en esta vista si coinciden zone y floor (nunca en el mapa general).
  bool showsPlace(String? placeZone, int? placeFloor) =>
      !navigationOnly && placeZone == zone && placeFloor == floor;
}

class CampusMapViews {
  CampusMapViews._();

  static const String generalId = 'campus_general';

  static const List<CampusMapView> all = <CampusMapView>[
${vistas}
  ];

  static CampusMapView? byId(String id) {
    for (final view in all) {
      if (view.id == id) return view;
    }
    return null;
  }

  /// Vista donde se ubica un lugar según su zone y floor, o null si no tiene plano.
  static CampusMapView? forPlace(String? zone, int? floor) {
    for (final view in all) {
      if (view.showsPlace(zone, floor)) return view;
    }
    return null;
  }

  /// Coordenadas definitivas v1 EXCLUSIVAMENTE para el modo demostración
  /// (SupabaseInitializer.isReady == false) y las pruebas.
  /// Con Supabase configurado los marcadores se leen de places.map_x / map_y; si la
  /// consulta falla se muestra el error y se ofrece reintentar: nunca usar estos
  /// datos en silencio como sustituto.
  static const Map<String, List<double>> fallbackCoordinates = <String, List<double>>{
${respaldo}
  };
}
`;
}

// ---------- Programa ----------
export function generarTodo() {
  const fuentes = {}, derivados = {};
  for (const id of ORDEN) {
    fuentes[id] = leerLF(path.join(MAPS, 'svg', id + '.svg'));
    derivados[id] = derivar(fuentes[id], id);
  }
  const cfg = generarConfiguracion(fuentes, derivados);
  const archivos = {};
  for (const id of ORDEN) archivos[path.join('svg', id + '.svg')] = derivados[id];
  archivos['campus_map_views.json'] = JSON.stringify(cfg, null, 2) + '\n';
  archivos['campus_map_views.dart'] = generarDart(cfg);
  return { archivos, cfg, fuentes, derivados };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { archivos } = generarTodo();
  const comprobar = process.argv.includes('--comprobar');
  let distintos = 0;
  for (const [rel, contenido] of Object.entries(archivos)) {
    const destino = path.join(SALIDA, rel);
    const actual = fs.existsSync(destino) ? leerLF(destino) : null;
    if (comprobar) {
      if (actual !== contenido) { distintos++; console.log('DESACTUALIZADO: maps/flutter/' + rel.replace(/\\/g, '/')); }
    } else if (actual !== contenido) {
      fs.mkdirSync(path.dirname(destino), { recursive: true });
      fs.writeFileSync(destino, contenido);
      console.log('escrito: maps/flutter/' + rel.replace(/\\/g, '/'));
    }
  }
  if (comprobar) {
    console.log(distintos ? `${distintos} archivo(s) desactualizado(s)` : 'maps/flutter/ está al día');
    process.exit(distintos ? 1 : 0);
  }
  console.log('listo');
}
