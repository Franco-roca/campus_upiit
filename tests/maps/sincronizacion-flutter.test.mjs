// Comprueba que los recursos del mapa en mobile/ son copias exactas de maps/flutter/
// y que los lugares de demostración coinciden con places.json y map_coordinates.json.
// Se omite en ramas sin la app Flutter (p. ej. sprint-3-qr-mapa).
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const hayMobile = fs.existsSync(path.join(RAIZ, 'mobile/pubspec.yaml'));
const leer = (p) => fs.readFileSync(p, 'utf8').replace(/\r\n/g, '\n');

test('mobile/ está sincronizado con maps/flutter/', { skip: !hayMobile && 'rama sin mobile/' }, async () => {
  const { destinos } = await import('../../scripts/sincronizar-mapa-flutter.mjs');
  for (const [destino, contenido] of Object.entries(destinos())) {
    assert.ok(fs.existsSync(destino), `falta ${destino}`);
    assert.equal(leer(destino), contenido, path.relative(RAIZ, destino));
  }
});

test('las 21 coordenadas corresponden 1:1 con el catálogo local de Sprint 2', { skip: !hayMobile && 'rama sin mobile/' }, async () => {
  const { comprobarCorrespondencias } = await import('../../scripts/sincronizar-mapa-flutter.mjs');
  assert.equal(comprobarCorrespondencias(), 21);
  // La app no mantiene un segundo catálogo local: solo asocia coordenadas.
  assert.equal(fs.existsSync(path.join(RAIZ, 'mobile/lib/features/map/data/campus_map_demo_places.dart')), false);
  const asociacion = leer(path.join(RAIZ, 'mobile/lib/features/map/data/map_demo_coordinates.dart'));
  assert.match(asociacion, /buildLocalSeedPlaces\(\)/);
  assert.match(asociacion, /CampusMapViews\.fallbackCoordinates/);
  // Las coordenadas que usa la app son exactamente las definitivas.
  const vistas = leer(path.join(RAIZ, 'mobile/lib/features/map/data/campus_map_views.dart'));
  const coords = JSON.parse(leer(path.join(RAIZ, 'maps/data/map_coordinates.json')));
  for (const p of coords.places) {
    const m = new RegExp(`'${p.qr_code}': <double>\\[([\\d.]+), ([\\d.]+)\\]`).exec(vistas);
    assert.ok(m, p.qr_code);
    assert.equal(+m[1], p.map_x);
    assert.equal(+m[2], p.map_y);
  }
});

test('pubspec registra assets/maps/ y flutter_svg', { skip: !hayMobile && 'rama sin mobile/' }, () => {
  const pubspec = leer(path.join(RAIZ, 'mobile/pubspec.yaml'));
  assert.match(pubspec, /^\s+- assets\/maps\/$/m);
  assert.match(pubspec, /^\s+flutter_svg: \^2\./m);
});
