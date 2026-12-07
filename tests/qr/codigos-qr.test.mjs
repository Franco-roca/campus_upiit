// Pruebas sin dependencias de la herramienta de códigos QR imprimibles (Sprint 3).
// Las matrices fijas se generaron con scripts/qr (paquete qr 3.0.3, nivel M),
// el mismo codificador del panel administrativo.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import test from 'node:test';

import { leerLugares } from '../../scripts/generar-qr-impresion.mjs';
import { decodificarMatriz, palabraFormato } from '../../scripts/qr/decodificar-qr.mjs';

const LOBBY = [
  '111111100001101111111',
  '100000100001001000001',
  '101110101111101011101',
  '101110101111101011101',
  '101110101100101011101',
  '100000101101001000001',
  '111111101010101111111',
  '000000001110000000000',
  '101111100111001111100',
  '001011011111111001001',
  '011010110100101101010',
  '000100001011111001100',
  '010110111110100100011',
  '000000001100100100101',
  '111111100101010010010',
  '100000101100000111110',
  '101110101101010010010',
  '101110101111111100100',
  '101110101000101100000',
  '100000100001111001100',
  '111111101110100111010'
];

const LAB_FISICA = [
  '111111100010001111111',
  '100000100101101000001',
  '101110101010001011101',
  '101110101110101011101',
  '101110101111101011101',
  '100000101110101000001',
  '111111101010101111111',
  '000000001101100000000',
  '101111100110101111100',
  '110011011000101110101',
  '110001111001010001110',
  '111111011110010011100',
  '000111100111001100011',
  '000000001101100010101',
  '111111100110111000010',
  '100000101001110000101',
  '101110101110101110001',
  '101110101010100111000',
  '101110101111010001100',
  '100000100100000111100',
  '111111101101000000010'
];

const invertir = (filas, r, c) => filas.map((f, i) => (i === r ? f.slice(0, c) + (f[c] === '1' ? '0' : '1') + f.slice(c + 1) : f));

test('decodifica matrices del codificador del panel exactamente como su qr_code', () => {
  assert.deepEqual(decodificarMatriz(LOBBY), { texto: 'lobby', version: 1, nivel: 'M', mascara: 2 });
  assert.equal(decodificarMatriz(LAB_FISICA).texto, 'lab-fisica');
});

test('rechaza módulos de datos alterados (Reed-Solomon) y formato alterado', () => {
  assert.throws(() => decodificarMatriz(invertir(LOBBY, 12, 12)), /Reed-Solomon/);
  assert.throws(() => decodificarMatriz(invertir(LOBBY, 8, 2)), /formato/);
  assert.throws(() => decodificarMatriz(LOBBY.slice(1)), /no cuadrada|Tamaño/);
});

test('palabras de formato BCH conocidas (ISO/IEC 18004, tabla C.1)', () => {
  assert.equal(palabraFormato(1, 0), 0b111011111000100); // L, máscara 0
  assert.equal(palabraFormato(0, 0), 0b101010000010010); // M, máscara 0
  assert.equal(palabraFormato(3, 0), 0b011010101011111); // Q, máscara 0
  assert.equal(palabraFormato(2, 0), 0b001011010001001); // H, máscara 0
});

test('la hoja usa los 21 qr_code oficiales del catálogo, iguales a las coordenadas del mapa', () => {
  const lugares = leerLugares();
  assert.equal(lugares.length, 21);
  const coords = JSON.parse(fs.readFileSync(new URL('../../maps/data/map_coordinates.json', import.meta.url), 'utf8'));
  const claves = new Set(coords.places.map((p) => p.qr_code));
  assert.equal(claves.size, 21);
  assert.deepEqual(new Set(lugares.map((l) => l.qrCode)), claves);
  for (const l of lugares) {
    assert.match(l.qrCode, /^[a-z0-9-]{1,64}$/);
    assert.ok(l.name.length > 0);
    assert.equal(l.active, true);
  }
});
