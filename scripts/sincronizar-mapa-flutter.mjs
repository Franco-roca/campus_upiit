#!/usr/bin/env node
// Sincroniza los recursos del mapa desde maps/ hacia la app Flutter (mobile/).
// Solo módulos estándar.
//
//   node scripts/sincronizar-mapa-flutter.mjs              copia
//   node scripts/sincronizar-mapa-flutter.mjs --comprobar  falla si mobile/ no está al día
//
// Fuente única: maps/flutter/ (generado por scripts/generar-svg-flutter.mjs a partir
// de los originales) y maps/data/. Destinos (no editar a mano):
//   mobile/assets/maps/<vista>.svg                          copia exacta de maps/flutter/svg/
//   mobile/lib/features/map/data/campus_map_views.dart      copia exacta de maps/flutter/
// Además verifica la correspondencia 1:1 por qr_code entre las 21 coordenadas y el
// catálogo local de Sprint 2 (la asociación ocurre en map_demo_coordinates.dart).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { generarTodo } from './generar-svg-flutter.mjs';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const leerLF = (p) => fs.readFileSync(p, 'utf8').replace(/\r\n/g, '\n');
const rel = (p) => path.relative(RAIZ, p).replace(/\\/g, '/');
const VISTAS = ['campus_general', 'planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'];

/**
 * Verifica que las coordenadas definitivas (maps/data/map_coordinates.json)
 * correspondan una a una, por qr_code, con el catálogo local de Sprint 2
 * (mobile/lib/features/catalog/data/local_seed_places.dart). La app las asocia
 * en tiempo de ejecución (map_demo_coordinates.dart) solo en modo demostración;
 * aquí no se genera otro catálogo.
 */
export function comprobarCorrespondencias() {
  const coords = JSON.parse(leerLF(path.join(RAIZ, 'maps/data/map_coordinates.json'))).places.map((p) => p.qr_code);
  const semilla = path.join(RAIZ, 'mobile/lib/features/catalog/data/local_seed_places.dart');
  const qrLocales = [...leerLF(semilla).matchAll(/qrCode: '([^']+)'/g)].map((m) => m[1]);
  const repetidos = qrLocales.filter((q, i) => qrLocales.indexOf(q) !== i);
  if (repetidos.length) throw new Error('qr_code repetidos en el catálogo local: ' + repetidos.join(', '));
  const faltan = coords.filter((q) => !qrLocales.includes(q));
  const sobran = qrLocales.filter((q) => !coords.includes(q));
  if (faltan.length || sobran.length || coords.length !== 21) {
    throw new Error(`correspondencia incompleta: faltan [${faltan}] sobran [${sobran}]`);
  }
  return coords.length;
}

export function destinos() {
  const { archivos } = generarTodo();
  const salida = {};
  for (const id of VISTAS) {
    const fuente = path.join(RAIZ, 'maps/flutter/svg', id + '.svg');
    const contenido = leerLF(fuente);
    if (contenido !== archivos[path.join('svg', id + '.svg')]) throw new Error(`${rel(fuente)} está desactualizado: ejecuta node scripts/generar-svg-flutter.mjs`);
    salida[path.join(RAIZ, 'mobile/assets/maps', id + '.svg')] = contenido;
  }
  const vistasDart = leerLF(path.join(RAIZ, 'maps/flutter/campus_map_views.dart'));
  if (vistasDart !== archivos['campus_map_views.dart']) throw new Error('maps/flutter/campus_map_views.dart está desactualizado');
  salida[path.join(RAIZ, 'mobile/lib/features/map/data/campus_map_views.dart')] = vistasDart;
  comprobarCorrespondencias();
  return salida;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (!fs.existsSync(path.join(RAIZ, 'mobile/pubspec.yaml'))) {
    console.error('No existe mobile/: esta rama no contiene la app Flutter.');
    process.exit(1);
  }
  const comprobar = process.argv.includes('--comprobar');
  let distintos = 0;
  for (const [destino, contenido] of Object.entries(destinos())) {
    const actual = fs.existsSync(destino) ? leerLF(destino) : null;
    if (actual === contenido) continue;
    if (comprobar) { distintos++; console.log('DESACTUALIZADO: ' + rel(destino)); continue; }
    fs.mkdirSync(path.dirname(destino), { recursive: true });
    fs.writeFileSync(destino, contenido);
    console.log('escrito: ' + rel(destino));
  }
  if (comprobar) {
    console.log(distintos ? `${distintos} archivo(s) desactualizado(s): ejecuta node scripts/sincronizar-mapa-flutter.mjs` : 'mobile/ está sincronizado con maps/flutter/');
    process.exit(distintos ? 1 : 0);
  }
  console.log('listo');
}
