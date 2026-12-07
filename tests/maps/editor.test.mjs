// Pruebas del editor de coordenadas (Sprint 3) — solo módulos estándar de Node.
// Ejecutar desde la raíz del repositorio:  node --test tests/maps/
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { execSync } from 'node:child_process';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const require = createRequire(import.meta.url);
const N = require(path.join(RAIZ, 'maps', 'editor-nucleo.js'));
const datos = JSON.parse(fs.readFileSync(path.join(RAIZ, 'maps', 'data', 'places.json'), 'utf8'));
const PLACES = datos.places;
const VISTAS = datos.vistas;
const PLANOS = ['planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'];

// Coordenadas de prueba válidas para los 21 lugares (no son coordenadas definitivas).
const coordsCompletas = () => Object.fromEntries(PLACES.map((p, i) => [p.qr_code, { map_x: N.redondear(0.05 + i * 0.04), map_y: N.redondear(0.9 - i * 0.03) }]));

test('distribución del catálogo: 7 / 6 / 3 / 5 y 21 en total', () => {
  const c = (id) => N.lugaresDeVista(id, PLACES, VISTAS).length;
  assert.deepEqual(PLANOS.map(c), [7, 6, 3, 5]);
  assert.equal(PLACES.length, 21);
  assert.equal(N.lugaresDeVista('campus_general', PLACES, VISTAS).length, 0, 'el mapa general no tiene lugares');
});

test('sin identificadores duplicados y cada lugar en un plano', () => {
  assert.equal(new Set(PLACES.map((p) => p.qr_code)).size, 21);
  assert.deepEqual(N.validarCatalogo(PLACES, VISTAS), []);
});

test('building derivado coincide con supabase/seed.sql', () => {
  const seed = fs.readFileSync(path.join(RAIZ, 'supabase', 'seed.sql'), 'utf8').replace(/\r\n/g, '\n');
  for (const p of PLACES) {
    const m = seed.match(new RegExp("'(principal|[^']*)',\\n\\s*(null|\\d+),\\n\\s*'" + p.qr_code + "'")) || seed.match(new RegExp("null,\\n\\s*(null|\\d+),\\n\\s*'" + p.qr_code + "'"));
    const esperado = m && m[1] === 'principal' ? 'principal' : null;
    assert.equal(N.edificioDe(p), esperado, p.qr_code);
  }
});

test('planos con viewBox congelado (v1) y mapa general sin coordenadas', () => {
  for (const id of PLANOS) {
    assert.equal(VISTAS[id].viewBox_congelado, true, id);
    assert.equal(VISTAS[id].coordenadas_version, 1, id);
    const svg = fs.readFileSync(path.join(RAIZ, 'maps', VISTAS[id].svg), 'utf8');
    assert.ok(svg.includes(`viewBox="${VISTAS[id].viewBox}"`), id + ': viewBox del SVG = places.json');
  }
  assert.equal(VISTAS.campus_general.tipo, 'general');
});

test('normalización respecto al viewBox completo, incluido un origen desplazado', () => {
  const vb = { x: -50, y: 20, w: 640, h: 740 };
  assert.deepEqual(N.normalizar({ x: -50, y: 20 }, vb), { map_x: 0, map_y: 0 });
  assert.deepEqual(N.normalizar({ x: 590, y: 760 }, vb), { map_x: 1, map_y: 1 });
  const c = N.coordenadaDesdePunto({ x: 270, y: 390 }, vb);
  assert.deepEqual(c, { map_x: 0.5, map_y: 0.5 });
  const p = N.desnormalizar(c, vb);
  assert.ok(Math.abs(p.x - 270) < 1e-9 && Math.abs(p.y - 390) < 1e-9);
});

test('rechazo de coordenadas inválidas o fuera del plano', () => {
  const vb = N.parsearViewBox('0 0 640 740');
  assert.equal(N.coordenadaDesdePunto({ x: -0.01, y: 10 }, vb), null);
  assert.equal(N.coordenadaDesdePunto({ x: 10, y: 740.01 }, vb), null);
  for (const c of [null, {}, { map_x: 0.5 }, { map_x: 1.0001, map_y: 0.2 }, { map_x: -1e-9, map_y: 0.2 }, { map_x: NaN, map_y: 0.2 }, { map_x: '0.3', map_y: 0.2 }, { map_x: Infinity, map_y: 0 }]) {
    assert.equal(N.coordenadaValida(c), false, JSON.stringify(c));
  }
  assert.equal(N.coordenadaValida({ map_x: 0, map_y: 1 }), true);
  assert.throws(() => N.parsearViewBox('0 0 0 740'));
});

// Reproduce la transformación de pantalla del visor: <svg preserveAspectRatio="xMidYMid meet">
// con un viewBox de cámara (zoom/desplazamiento) dentro de un contenedor de ancho × alto píxeles.
function pantallaAPlano(sx, sy, camara, ancho, alto) {
  const k = Math.min(ancho / camara.w, alto / camara.h);
  const tx = (ancho - camara.w * k) / 2 - camara.x * k;
  const ty = (alto - camara.h * k) / 2 - camara.y * k;
  return { x: (sx - tx) / k, y: (sy - ty) / k };
}
function planoAPantalla(px, py, camara, ancho, alto) {
  const k = Math.min(ancho / camara.w, alto / camara.h);
  const tx = (ancho - camara.w * k) / 2 - camara.x * k;
  const ty = (alto - camara.h * k) / 2 - camara.y * k;
  return { x: px * k + tx, y: py * k + ty };
}

test('la coordenada guardada no depende del zoom, del desplazamiento ni del tamaño de ventana', () => {
  for (const id of PLANOS) {
    const vb = N.parsearViewBox(VISTAS[id].viewBox);
    const objetivo = { x: vb.x + vb.w * 0.37, y: vb.y + vb.h * 0.61 };
    const esperado = N.coordenadaDesdePunto(objetivo, vb);
    const camaras = [
      { ...vb },                                                        // plano completo
      { x: vb.x + 100, y: vb.y + 80, w: vb.w / 2.46, h: vb.h / 2.46 },  // zoom 246 %
      { x: vb.x - 200, y: vb.y - 150, w: vb.w * 2, h: vb.h * 2 },       // zoom 50 %, desplazado
      { x: vb.x + 300, y: vb.y + 10, w: vb.w / 8, h: vb.h / 8 }         // zoom 800 %
    ];
    for (const cam of camaras) for (const [ancho, alto] of [[1225, 735], [800, 600], [390, 844]]) {
      const s = planoAPantalla(objetivo.x, objetivo.y, cam, ancho, alto);
      const c = N.coordenadaDesdePunto(pantallaAPlano(s.x, s.y, cam, ancho, alto), vb);
      assert.deepEqual(c, esperado, `${id} cámara ${JSON.stringify(cam)} ventana ${ancho}×${alto}`);
    }
  }
});

test('la punta del marcador coincide con la coordenada registrada', () => {
  for (const id of PLANOS) {
    const vb = N.parsearViewBox(VISTAS[id].viewBox);
    const c = { map_x: 0.123456, map_y: 0.654321 };
    const p = N.desnormalizar(c, vb);
    assert.deepEqual(N.coordenadaDesdePunto(p, vb), c);
  }
});

test('persistencia del borrador: guardado y lectura, ignorando datos inválidos', () => {
  const coords = { lobby: { map_x: 0.2, map_y: 0.3 }, 'lab-fisica': { map_x: 0.4, map_y: 0.5 } };
  const texto = JSON.stringify(N.crearBorrador(coords, '2026-12-07T00:00:00Z'));
  assert.deepEqual(N.leerBorrador(texto, PLACES), coords);
  const sucio = JSON.stringify(N.crearBorrador({ lobby: { map_x: 0.2, map_y: 0.3 }, inventado: { map_x: 0.1, map_y: 0.1 }, 'lab-fisica': { map_x: 2, map_y: 0.1 } }));
  assert.deepEqual(N.leerBorrador(sucio, PLACES), { lobby: { map_x: 0.2, map_y: 0.3 } });
  assert.deepEqual(N.leerBorrador('no es json', PLACES), {});
  assert.deepEqual(N.leerBorrador(JSON.stringify({ formato: 'otro', version: 1, coords: {} }), PLACES), {});
});

test('exportación JSON: 21 lugares con los campos pedidos y metadatos de cada plano', () => {
  const coords = { lobby: { map_x: 0.1234567, map_y: 0.7654321 } };
  const ex = N.generarExportacion(PLACES, coords, VISTAS, '2026-12-07T00:00:00Z');
  assert.equal(ex.formato, 'upiit-map-coordinates');
  assert.equal(ex.places.length, 21);
  for (const p of ex.places) assert.deepEqual(Object.keys(p), ['qr_code', 'zone', 'building', 'floor', 'map_x', 'map_y']);
  assert.deepEqual(ex.places.find((p) => p.qr_code === 'lobby'), { qr_code: 'lobby', zone: 'edificio_principal', building: 'principal', floor: 0, map_x: 0.123457, map_y: 0.765432 });
  assert.equal(ex.places.find((p) => p.qr_code === 'estacionamiento').map_x, null);
  assert.deepEqual(Object.keys(ex.vistas), PLANOS);
  for (const id of PLANOS) assert.equal(ex.vistas[id].viewBox, VISTAS[id].viewBox);
  assert.deepEqual(ex.progreso, { asignados: 1, total: 21 });
});

test('importación JSON: ida y vuelta sin pérdida', () => {
  const coords = coordsCompletas();
  const ex = JSON.parse(JSON.stringify(N.generarExportacion(PLACES, coords, VISTAS)));
  const r = N.validarImportacion(ex, PLACES, VISTAS);
  assert.equal(r.ok, true, r.errores.join(' '));
  assert.deepEqual(r.coords, coords);
});

test('importación JSON: rechaza lugares nuevos, duplicados, rangos, viewBox y zone distintos', () => {
  const base = () => JSON.parse(JSON.stringify(N.generarExportacion(PLACES, coordsCompletas(), VISTAS)));
  const casos = [
    ['lugar nuevo', (d) => d.places.push({ qr_code: 'cafeteria', zone: 'exterior', building: null, floor: null, map_x: 0.1, map_y: 0.1 })],
    ['duplicado', (d) => d.places.push({ ...d.places[0] })],
    ['fuera de rango', (d) => { d.places[3].map_x = 1.2; }],
    ['coordenada a medias', (d) => { d.places[4].map_y = null; }],
    ['viewBox distinto', (d) => { d.vistas.planta_baja.viewBox = '0 0 640 700'; }],
    ['zone distinta', (d) => { d.places[0].zone = 'patio_maniobras'; }],
    ['formato', (d) => { d.formato = 'otro'; }],
    ['sin vistas', (d) => { delete d.vistas; }]
  ];
  for (const [nombre, mutar] of casos) {
    const d = base(); mutar(d);
    const r = N.validarImportacion(d, PLACES, VISTAS);
    assert.equal(r.ok, false, nombre);
    assert.deepEqual(r.coords, {}, nombre + ': no aplica nada si hay errores');
  }
});

test('progreso por plano y global', () => {
  const pr = N.progreso(PLACES, { lobby: { map_x: 0.1, map_y: 0.1 }, 'patio-maniobras': { map_x: 0.5, map_y: 0.5 } }, VISTAS);
  assert.equal(pr.asignados, 2);
  assert.equal(pr.total, 21);
  assert.deepEqual(PLANOS.map((id) => `${pr.porVista[id].asignados}/${pr.porVista[id].total}`), ['1/7', '0/6', '0/3', '1/5']);
  assert.equal(N.progreso(PLACES, coordsCompletas(), VISTAS).completo, true);
});

test('SQL: no se genera si faltan coordenadas', () => {
  const coords = coordsCompletas();
  delete coords['banos-pa'];
  const r = N.generarSQL(PLACES, coords, VISTAS);
  assert.equal(r.ok, false);
  assert.deepEqual(r.faltantes, ['banos-pa']);
});

test('SQL: transacción, validaciones y actualización exclusiva de map_x y map_y', () => {
  const coords = coordsCompletas();
  const { ok, sql } = N.generarSQL(PLACES, coords, VISTAS, '2026-12-07T00:00:00Z');
  assert.equal(ok, true);
  const ejecutable = sql.split('\n').filter((l) => !l.trim().startsWith('--')).join('\n');
  assert.match(ejecutable, /^\s*begin;/m);
  assert.match(ejecutable, /^commit;\s*$/m);
  assert.ok(ejecutable.indexOf('begin;') < ejecutable.indexOf('update public.places') && ejecutable.indexOf('update public.places') < ejecutable.indexOf('commit;'));
  assert.doesNotMatch(ejecutable, /insert\s+into\s+public\.places/i, 'no inserta lugares');
  assert.doesNotMatch(ejecutable, /delete\s+from/i);
  const set = ejecutable.match(/update public\.places p\s+set([\s\S]*?)from/)[1];
  assert.deepEqual(set.split(',').map((s) => s.trim().split(/\s*=\s*/)[0]), ['map_x', 'map_y'], 'solo map_x y map_y');
  assert.match(ejecutable, /where p\.qr_code = c\.qr_code/);
  assert.match(ejecutable, /if v_total <> 21 then\s+raise exception/);
  assert.match(ejecutable, /map_x < 0 or map_x > 1 or map_y < 0 or map_y > 1/);
  assert.match(ejecutable, /if v_existentes <> 21 then\s+raise exception/);
  assert.match(ejecutable, /get diagnostics v_actualizados = row_count;\s+if v_actualizados <> 21 then\s+raise exception/);
  const filas = [...ejecutable.matchAll(/^\s+\('([a-z0-9-]+)', '([a-z_]+)', (null::integer|\d), (\d\.\d{6}), (\d\.\d{6})\)/gm)];
  assert.equal(filas.length, 21);
  assert.deepEqual(filas.map((f) => f[1]), PLACES.map((p) => p.qr_code));
  for (const f of filas) {
    const p = PLACES.find((x) => x.qr_code === f[1]);
    assert.equal(f[2], p.zone);
    assert.equal(f[3], p.floor === null ? 'null::integer' : String(p.floor));
    assert.equal(Number(f[4]), coords[p.qr_code].map_x);
    assert.equal(Number(f[5]), coords[p.qr_code].map_y);
  }
});

test('los cinco SVG aprobados no tienen marcadores ni cambios pendientes', () => {
  for (const id of [...PLANOS, 'campus_general']) {
    const svg = fs.readFileSync(path.join(RAIZ, 'maps', VISTAS[id].svg), 'utf8');
    assert.doesNotMatch(svg, /class="marcador|<marker|map_x/, id);
  }
  const diff = execSync('git diff --name-only HEAD -- maps/svg', { cwd: RAIZ }).toString().trim();
  assert.equal(diff, '', 'los SVG aprobados no cambiaron respecto al último commit');
});
