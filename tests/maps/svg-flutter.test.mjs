// Pruebas de los SVG derivados para flutter_svg y de la configuración de las cinco vistas.
// Sin dependencias: node --test tests/maps/
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { verificarIntegridad } from './integridad-svg.mjs';
import { fileURLToPath } from 'node:url';
import { generarTodo, parsearXML, recorrer, attr, franjasDeTrama, SIMBOLOS, colocarSimbolo, anchoTexto } from '../../scripts/generar-svg-flutter.mjs';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
// Normaliza CRLF -> LF (core.autocrlf en Windows), igual que el generador.
const leer = (r) => fs.readFileSync(path.join(RAIZ, r), 'utf8').replace(/\r\n/g, '\n');
const sha = (s) => crypto.createHash('sha256').update(s).digest('hex');
const VISTAS = ['campus_general', 'planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'];
const { archivos } = generarTodo();
const derivado = (id) => leer(`maps/flutter/svg/${id}.svg`);
const original = (id) => leer(`maps/svg/${id}.svg`);
const raiz = (src) => parsearXML(src).children.find((c) => c.type === 'el' && c.name === 'svg');
const todos = (src) => [...recorrer(raiz(src))].map(([el, padres]) => ({ el, padres }));
const cfg = JSON.parse(leer('maps/flutter/campus_map_views.json'));

test('maps/flutter/ es reproducible: el script genera exactamente los archivos versionados', () => {
  for (const [rel, contenido] of Object.entries(archivos)) {
    assert.equal(leer(path.join('maps/flutter', rel)), contenido, rel);
  }
});

test('los originales y las coordenadas no se modifican (salvo la revisión gráfica autorizada)', () => {
  verificarIntegridad();
  for (const v of cfg.vistas) assert.equal(v.sha256_original, sha(original(v.id)), v.id);
});

test('los derivados solo usan elementos y atributos de presentación compatibles', () => {
  const ELEMENTOS = new Set(['svg', 'g', 'title', 'rect', 'path', 'line', 'polyline', 'polygon', 'circle', 'ellipse', 'text', 'tspan']);
  for (const id of VISTAS) {
    for (const { el } of todos(derivado(id))) {
      assert.ok(ELEMENTOS.has(el.name), `${id}: <${el.name}> no permitido`);
      for (const [k, v] of el.attrs) {
        assert.ok(!['class', 'style', 'dy', 'dx'].includes(k), `${id}: atributo ${k}`);
        assert.doesNotMatch(v, /url\(/, `${id}: referencia url() en ${k}`);
        if (/^(font-size|stroke-width|letter-spacing)$/.test(k)) assert.match(v, /^-?[\d.]+$/, `${id}: ${k}="${v}" con unidades`);
      }
    }
    assert.doesNotMatch(derivado(id).replace(/<!--[\s\S]*?-->/g, ''), /<style|<pattern|<defs|<use|<mask|<filter|<image|<foreignObject|<marker/);
  }
});

test('viewBox, tamaño y atributos de la raíz son idénticos', () => {
  for (const id of VISTAS) {
    const a = raiz(original(id)), b = raiz(derivado(id));
    assert.deepEqual(b.attrs, a.attrs, id);
  }
});

test('se conservan ids, data-qr, data-vista-destino y data-categoria en el mismo orden', () => {
  for (const id of VISTAS) {
    for (const k of ['id', 'data-qr', 'data-vista-destino', 'data-categoria']) {
      // Los <pattern> se eliminan a propósito (se convierten en polígonos): sus ids no cuentan.
      const lista = (src) => todos(src).filter(({ el }) => el.name !== 'pattern').map(({ el }) => attr(el, k)).filter((v) => v !== undefined);
      assert.deepEqual(lista(derivado(id)), lista(original(id)), `${id}: ${k}`);
    }
  }
});

const RE_SIMBOLO = /[▸↑↓↕]/u;
const textoDe = (el) => el.children.map((c) => c.raw ?? c.children.map((x) => x.raw).join('')).join('|');

test('las etiquetas conservan texto, posición y transformación (salvo los símbolos convertidos)', () => {
  const textos = (src) => todos(src).filter(({ el }) => el.name === 'text').map(({ el, padres }) => ({
    texto: textoDe(el).replace(/s*[▸↑↓↕]s*/u, ' ').trim(),
    x: RE_SIMBOLO.test(textoDe(el)) ? 'símbolo' : attr(el, 'x'), y: attr(el, 'y'),
    transform: attr(el, 'transform') ?? padres.map((p) => attr(p, 'transform')).filter(Boolean).pop(),
    conSimbolo: RE_SIMBOLO.test(textoDe(el)),
  }));
  for (const id of VISTAS) {
    const o = textos(original(id)), d = textos(derivado(id));
    assert.equal(d.length, o.length, id);
    for (let i = 0; i < o.length; i++) {
      assert.equal(d[i].texto, o[i].texto, id);
      assert.equal(d[i].y, o[i].y, id);
      if (!o[i].conSimbolo) { assert.equal(d[i].x, o[i].x, id); assert.equal(d[i].transform, o[i].transform, id); }
    }
  }
  // tspan: la y absoluta reproduce la suma de dy del original
  const t = todos(derivado('planta_baja')).find(({ el }) => el.name === 'text' && attr(el, 'y') === '198').el;
  assert.deepEqual(t.children.filter((c) => c.name === 'tspan').map((s) => attr(s, 'y')), ['212', '223']);
});

test('la geometría del original aparece completa y en orden en el derivado', () => {
  const GEOM = ['x', 'y', 'width', 'height', 'rx', 'd', 'points', 'cx', 'cy', 'r', 'x1', 'y1', 'x2', 'y2', 'transform'];
  const firma = (el) => el.name + ':' + GEOM.map((k) => attr(el, k) ?? '').join(',');
  for (const id of VISTAS) {
    const fo = todos(original(id)).filter(({ el, padres }) => !['svg', 'g', 'title', 'text', 'tspan', 'style', 'defs', 'pattern'].includes(el.name) && !padres.some((p) => p.name === 'pattern')).map(({ el }) => firma(el));
    const fd = todos(derivado(id)).filter(({ el }) => !['svg', 'g', 'title', 'text', 'tspan'].includes(el.name)).map(({ el }) => firma(el));
    let j = 0;
    for (const f of fo) { while (j < fd.length && fd[j] !== f) j++; assert.ok(j < fd.length, `${id}: falta ${f}`); j++; }
  }
});

test('los estilos de la CSS original quedan como atributos con el mismo valor', () => {
  const el = (id, idEl) => todos(derivado(id)).find(({ el }) => attr(el, 'id') === idEl).el;
  const fisica = el('planta_baja', 'esp-lab-fisica');
  assert.equal(attr(fisica, 'fill'), '#d9e7f5');
  assert.equal(attr(fisica, 'stroke'), '#5d5558');
  assert.equal(attr(fisica, 'stroke-width'), '1.4');
  const vacio = el('planta_alta', 'esp-vacio-mesas');
  assert.equal(vacio.name, 'g');
  assert.equal(attr(vacio, 'data-transitable'), 'no');
  assert.ok(vacio.children.some((c) => c.name === 'title'));
  assert.ok(vacio.children.filter((c) => c.name === 'polygon').length > 20);
});

test('las tramas se convierten en franjas exactas recortadas al rectángulo', () => {
  // Escalera: franjas horizontales de 0.9 cada 6 unidades
  const esc = { ang: 0, eje: 'v', a: 0.05, b: 0.95, periodo: 6 };
  const f = franjasDeTrama(esc, 490, 606, 70, 54);
  assert.equal(f.length, 9);
  assert.deepEqual(f[0].map((p) => p.map((n) => +n.toFixed(3))), [[560, 606.05], [560, 606.95], [490, 606.95], [490, 606.05]]);
  // Rampa: franjas a 45° de 0.4 visibles por tesela de 5 -> cubren 8 % del área
  const rampa = { ang: 45, eje: 'u', a: 0, b: 0.4, periodo: 5 };
  const area = (p) => Math.abs(p.reduce((s, P, i) => { const Q = p[(i + 1) % p.length]; return s + P[0] * Q[1] - Q[0] * P[1]; }, 0)) / 2;
  const cubierto = franjasDeTrama(rampa, 10, 474, 20, 44).reduce((s, p) => s + area(p), 0);
  assert.ok(Math.abs(cubierto / (20 * 44) - 0.08) < 0.01, String(cubierto / 880));
  for (const p of franjasDeTrama(rampa, 10, 474, 20, 44)) for (const [x, y] of p) assert.ok(x >= 10 - 1e-9 && x <= 30 + 1e-9 && y >= 474 - 1e-9 && y <= 518 + 1e-9);
});

test('configuración: cinco vistas con viewBox congelado y el mapa general solo de navegación', () => {
  const catalogo = JSON.parse(leer('maps/data/places.json'));
  assert.deepEqual(cfg.vistas.map((v) => v.id), VISTAS);
  for (const v of cfg.vistas) {
    assert.equal([v.viewBox.x, v.viewBox.y, v.viewBox.ancho, v.viewBox.alto].join(' '), catalogo.vistas[v.id].viewBox);
    assert.equal(v.sha256_derivado, sha(derivado(v.id)));
    assert.equal(v.asset, `assets/maps/${v.id}.svg`);
  }
  const g = cfg.vistas[0];
  assert.equal(g.solo_navegacion, true);
  assert.equal(g.coordenadas_respaldo.length, 0);
  assert.deepEqual(g.zonas_navegacion.map((z) => z.vista_destino).sort(), ['exterior', 'patio_maniobras', 'planta_alta', 'planta_baja']);
  for (const z of g.zonas_navegacion) {
    assert.ok(z.rect.x >= 0 && z.rect.y >= 0 && z.rect.x + z.rect.ancho <= 920 && z.rect.y + z.rect.alto <= 630, z.id);
  }
  assert.deepEqual(cfg.vistas.slice(1).map((v) => v.lugares_esperados), [7, 6, 3, 5]);
});

test('configuración: coordenadas de respaldo idénticas a map_coordinates.json', () => {
  const coords = JSON.parse(leer('maps/data/map_coordinates.json'));
  // Respaldo solo para el modo demostración: nunca sustituto silencioso con Supabase conectado
  assert.match(cfg.nota_coordenadas_respaldo, /EXCLUSIVAMENTE para el modo demostración/);
  assert.match(cfg.nota_coordenadas_respaldo, /nunca se sustituyen en silencio/);
  assert.match(cfg.nota_compatibilidad, /prueba real en Flutter/);
  const enCfg =cfg.vistas.flatMap((v) => v.coordenadas_respaldo.map((p) => ({ ...p, vista: v })));
  assert.equal(enCfg.length, 21);
  for (const p of coords.places) {
    const c = enCfg.find((x) => x.qr_code === p.qr_code);
    assert.ok(c, p.qr_code);
    assert.equal(c.map_x, p.map_x); assert.equal(c.map_y, p.map_y);
    assert.equal(c.vista.zone, p.zone); assert.equal(c.vista.floor, p.floor);
  }
});

test('el archivo Dart generado refleja la configuración y está balanceado', () => {
  const dart = leer('maps/flutter/campus_map_views.dart');
  assert.equal((dart.match(/^ {4}CampusMapView\(/gm) || []).length, 5);
  assert.equal((dart.match(/CampusMapHotspot\(targetViewId:/g) || []).length, 4);
  const coords = JSON.parse(leer('maps/data/map_coordinates.json'));
  for (const p of coords.places) {
    const m = new RegExp(`'${p.qr_code}': <double>\\[([\\d.]+), ([\\d.]+)\\]`).exec(dart);
    assert.ok(m, p.qr_code);
    assert.equal(+m[1], p.map_x); assert.equal(+m[2], p.map_y);
  }
  const sinCadenas = dart.replace(/'(?:[^'\\]|\\.)*'/g, "''").replace(/\/\/.*$/gm, '');
  for (const [a, b] of [['(', ')'], ['[', ']'], ['{', '}']]) {
    assert.equal(sinCadenas.split(a).length, sinCadenas.split(b).length, `${a}${b} desbalanceados`);
  }
});

test('símbolos ▸ ↑ ↓ ↕: ningún texto visible los conserva y cada uno es un polígono', () => {
  const metricas = JSON.parse(leer('scripts/datos/roboto-metricas.json'));
  assert.deepEqual([...metricas.sin_glifo].sort(), ['↑', '↓', '↕', '▸']);
  let convertidos = 0;
  for (const id of VISTAS) {
    const visibles = todos(derivado(id)).filter(({ el, padres }) => ['text', 'tspan'].includes(el.name) && !padres.some((p) => p.name === 'title'));
    for (const { el } of visibles) {
      for (const c of el.children) {
        if (c.type !== 'raw') continue;
        assert.doesNotMatch(c.raw, RE_SIMBOLO, id);
        // Todo carácter visible existe en Roboto: Flutter no necesita fuentes de respaldo.
        for (const ch of c.raw) if (ch.trim()) assert.ok(metricas.anchos.normal[ch] !== undefined, `${id}: "${ch}" sin glifo en Roboto`);
      }
    }
    const originales = todos(original(id)).filter(({ el, padres }) => el.name === 'text' && !padres.some((p) => p.name === 'title') && RE_SIMBOLO.test(textoDe(el)));
    const poligonos = todos(derivado(id)).filter(({ el }) => attr(el, 'data-simbolo'));
    assert.equal(poligonos.length, originales.length, id);
    for (const { el, padres } of poligonos) {
      const padre = padres[padres.length - 1];
      const i = padre.children.indexOf(el);
      const texto = padre.children.slice(0, i).reverse().find((c) => c.type === 'el');
      assert.equal(texto.name, 'text', id);
      assert.equal(attr(el, 'fill'), attr(texto, 'fill') ?? attr(padre, 'fill'), id);
      assert.equal(attr(el, 'points').split(' ').length, SIMBOLOS[attr(el, 'data-simbolo')].puntos.length);
      convertidos++;
    }
    // Los títulos (no visibles) y otros caracteres especiales no se tocan.
    const titulos = (src) => todos(src).filter(({ el }) => el.name === 'title').map(({ el }) => textoDe(el));
    assert.deepEqual(titulos(derivado(id)), titulos(original(id)), id);
  }
  assert.equal(convertidos, 11);
});

test('colocación de símbolos según la alineación del texto', () => {
  const base = { x: 100, avance: 6, espacio: 2, anchoResto: 40 };
  // Final y centrado: el conjunto [texto + espacio + símbolo] sigue centrado en x.
  let r = colocarSimbolo({ ...base, anchor: 'middle', alInicio: false });
  assert.equal(r.textoX - 20, 100 - (40 + 2 + 6) / 2);
  assert.equal(r.simboloX + 6, 100 + (40 + 2 + 6) / 2);
  // Inicio y alineado a la izquierda: el símbolo empieza en x.
  r = colocarSimbolo({ ...base, anchor: 'start', alInicio: true });
  assert.deepEqual(r, { textoX: 108, simboloX: 100 });
  // Inicio y alineado a la derecha: el texto termina en x.
  r = colocarSimbolo({ ...base, anchor: 'end', alInicio: true });
  assert.deepEqual(r, { textoX: 100, simboloX: 52 });
  // Final y alineado a la derecha: el símbolo termina en x.
  r = colocarSimbolo({ ...base, anchor: 'end', alInicio: false });
  assert.deepEqual(r, { textoX: 92, simboloX: 94 });
  // Ejemplo real: "Planta alta ▸" del mapa general (centrado en 477, 10.5, peso 600).
  const fs = 10.5, ancho = anchoTexto('Planta alta', true) * fs;
  const d = colocarSimbolo({ x: 477, anchor: 'middle', alInicio: false, avance: 0.6 * fs, espacio: anchoTexto(' ', true) * fs, anchoResto: ancho });
  const g = todos(derivado('campus_general')).find(({ el }) => el.name === 'text' && textoDe(el) === 'Planta alta').el;
  assert.equal(+attr(g, 'x'), Math.round(d.textoX * 1000) / 1000);
});
