// Pruebas de las coordenadas definitivas v1 (maps/data/map_coordinates.json)
// y del SQL revisable (maps/exports/update_map_coordinates.sql).
// Sin dependencias: node --test tests/maps/
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const leer = (r) => fs.readFileSync(path.join(RAIZ, r), 'utf8');
const N = createRequire(import.meta.url)(path.join(RAIZ, 'maps', 'editor-nucleo.js'));

const json = JSON.parse(leer('maps/data/map_coordinates.json'));
const sql = leer('maps/exports/update_map_coordinates.sql');
const catalogo = JSON.parse(leer('maps/data/places.json'));
const places = catalogo.places;
const vistas = catalogo.vistas;
const seed = leer('supabase/seed.sql');

test('21 lugares, 7/6/3/5, sin duplicados y los mismos de seed.sql', () => {
  assert.equal(json.places.length, 21);
  const qrs = json.places.map((p) => p.qr_code);
  assert.equal(new Set(qrs).size, 21);
  assert.deepEqual([...qrs].sort(), places.map((p) => p.qr_code).sort());
  for (const q of qrs) assert.ok(seed.includes(`'${q}'`), `${q} no aparece en seed.sql`);
  const n = (z, f) => json.places.filter((p) => p.zone === z && p.floor === f).length;
  assert.deepEqual([n('edificio_principal', 0), n('edificio_principal', 1), n('exterior', null), n('patio_maniobras', null)], [7, 6, 3, 5]);
});

test('coordenadas completas, en [0, 1] y con 6 decimales como máximo', () => {
  assert.deepEqual(json.progreso, { asignados: 21, total: 21 });
  for (const p of json.places) {
    for (const k of ['map_x', 'map_y']) {
      assert.equal(typeof p[k], 'number', `${p.qr_code}.${k}`);
      assert.ok(p[k] >= 0 && p[k] <= 1, `${p.qr_code}.${k} fuera de rango`);
      assert.equal(Number(p[k].toFixed(6)), p[k]);
    }
  }
});

test('zone, building, floor, viewBox y versión coinciden con catálogo y SVG', () => {
  assert.deepEqual(N.validarImportacion(json, places, vistas).errores || [], []);
  assert.deepEqual(Object.keys(json.vistas).sort(), ['exterior', 'patio_maniobras', 'planta_alta', 'planta_baja']);
  for (const [id, v] of Object.entries(json.vistas)) {
    const vbSvg = leer(path.join('maps', v.svg)).match(/<svg[^>]*viewBox="([^"]+)"/)[1];
    assert.equal(v.viewBox, vbSvg, id);
    assert.equal(v.viewBox, vistas[id].viewBox, id);
    assert.equal(v.coordenadas_version, 1);
    assert.equal(vistas[id].coordenadas_version, 1);
  }
});

test('el SQL contiene exactamente las coordenadas del JSON y es el que genera el núcleo', () => {
  const filas = [...sql.matchAll(/\('([a-z0-9-]+)', '([a-z_]+)', (null::integer|\d+), ([0-9.]+), ([0-9.]+)\)/g)];
  assert.equal(filas.length, 21);
  for (const [, qr, zone, floor, x, y] of filas) {
    const p = json.places.find((q) => q.qr_code === qr);
    assert.ok(p, qr);
    assert.equal(zone, p.zone);
    assert.equal(floor, p.floor === null ? 'null::integer' : String(p.floor));
    assert.equal(Number(x), p.map_x);
    assert.equal(Number(y), p.map_y);
  }
  const fecha = sql.match(/el (\d{4}-\d\d-\d\dT[\d:.]+Z)/)[1];
  const coords = Object.fromEntries(json.places.map((p) => [p.qr_code, { map_x: p.map_x, map_y: p.map_y }]));
  const g = N.generarSQL(places, coords, vistas, fecha);
  assert.equal(typeof g === 'string' ? g : g.sql, sql);
});

test('el SQL solo actualiza map_x/map_y en una transacción y valida 21 filas', () => {
  const s = sql.replace(/--.*$/gm, '').toLowerCase();
  assert.match(s, /^\s*begin;/);
  assert.match(s, /commit;\s*$/);
  assert.equal((s.match(/update\s+public\.places/g) || []).length, 1);
  assert.match(s, /set map_x = c\.map_x,\s*map_y = c\.map_y\s+from tmp_map_coordinates/);
  assert.doesNotMatch(s, /insert\s+into\s+public\.|\bdelete\b|\btruncate\b|\balter\b|drop\s+table/);
  assert.doesNotMatch(s, /image_url|model_url|latitude|longitude|\bactive\b|description/);
  assert.match(s, /v_existentes <> 21/);
  assert.match(s, /row_count/);
  assert.match(s, /v_actualizados <> 21/);
});
