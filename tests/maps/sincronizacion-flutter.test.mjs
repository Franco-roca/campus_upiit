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

test('los 21 lugares de demostración llevan las coordenadas definitivas', { skip: !hayMobile && 'rama sin mobile/' }, () => {
  const dart = leer(path.join(RAIZ, 'mobile/lib/features/map/data/campus_map_demo_places.dart'));
  const coords = JSON.parse(leer(path.join(RAIZ, 'maps/data/map_coordinates.json')));
  assert.equal((dart.match(/^  MapPlace\(/gm) || []).length, 21);
  for (const p of coords.places) {
    const bloque = new RegExp(`qrCode: '${p.qr_code}',[\\s\\S]*?mapX: ([\\d.]+),\\s*mapY: ([\\d.]+),`).exec(dart);
    assert.ok(bloque, p.qr_code);
    assert.equal(+bloque[1], p.map_x);
    assert.equal(+bloque[2], p.map_y);
  }
});

test('pubspec registra assets/maps/ y flutter_svg', { skip: !hayMobile && 'rama sin mobile/' }, () => {
  const pubspec = leer(path.join(RAIZ, 'mobile/pubspec.yaml'));
  assert.match(pubspec, /^\s+- assets\/maps\/$/m);
  assert.match(pubspec, /^\s+flutter_svg: \^2\./m);
});
