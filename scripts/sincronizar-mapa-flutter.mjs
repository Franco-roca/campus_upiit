#!/usr/bin/env node
// Sincroniza los recursos del mapa desde maps/ hacia la app Flutter (mobile/).
// Solo módulos estándar.
//
//   node scripts/sincronizar-mapa-flutter.mjs              copia y genera
//   node scripts/sincronizar-mapa-flutter.mjs --comprobar  falla si mobile/ no está al día
//
// Fuente única: maps/flutter/ (generado por scripts/generar-svg-flutter.mjs a partir
// de los originales) y maps/data/. Destinos (no editar a mano):
//   mobile/assets/maps/<vista>.svg                          copia exacta de maps/flutter/svg/
//   mobile/lib/features/map/data/campus_map_views.dart      copia exacta de maps/flutter/
//   mobile/lib/features/map/data/campus_map_demo_places.dart  21 lugares del modo demostración
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { generarTodo } from './generar-svg-flutter.mjs';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const leerLF = (p) => fs.readFileSync(p, 'utf8').replace(/\r\n/g, '\n');
const rel = (p) => path.relative(RAIZ, p).replace(/\\/g, '/');
const VISTAS = ['campus_general', 'planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'];

const dartStr = (s) => (s === null || s === undefined ? 'null' : `'${String(s).replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`);
const dartNum = (n) => (n === null || n === undefined ? 'null' : Number.isInteger(n) ? n.toFixed(1) : String(n));

export function generarLugaresDemo() {
  const catalogo = JSON.parse(leerLF(path.join(RAIZ, 'maps/data/places.json')));
  const coords = JSON.parse(leerLF(path.join(RAIZ, 'maps/data/map_coordinates.json')));
  if (catalogo.places.length !== 21 || coords.places.length !== 21) throw new Error('se esperaban 21 lugares');
  const lineas = coords.places.map((c) => {
    const p = catalogo.places.find((x) => x.qr_code === c.qr_code);
    if (!p) throw new Error('lugar sin catálogo: ' + c.qr_code);
    if (p.zone !== c.zone || p.floor !== c.floor) throw new Error('zone/floor distintos: ' + c.qr_code);
    return `  MapPlace(
    id: ${dartStr('demo-' + c.qr_code)},
    qrCode: ${dartStr(c.qr_code)},
    name: ${dartStr(p.name)},
    category: ${dartStr(p.category)},
    zone: ${dartStr(c.zone)},
    building: ${dartStr(c.building)},
    floor: ${c.floor === null ? 'null' : c.floor},
    mapX: ${dartNum(c.map_x)},
    mapY: ${dartNum(c.map_y)},
  ),`;
  });
  return `// GENERADO por scripts/sincronizar-mapa-flutter.mjs. NO EDITAR A MANO: regenerar.
// Fuentes: maps/data/places.json (copia de supabase/seed.sql) y
// maps/data/map_coordinates.json (coordenadas definitivas v1, generadas ${coords.generado}).

import 'map_place.dart';

/// Los 21 lugares oficiales con sus coordenadas definitivas, EXCLUSIVAMENTE para el
/// modo demostración (SupabaseInitializer.isReady == false) y las pruebas.
///
/// No contienen fotografías, modelos 3D ni identificadores reales de Supabase.
/// Con Supabase configurado nunca se usan como sustituto si falla la consulta.
const List<MapPlace> campusMapDemoPlaces = <MapPlace>[
${lineas.join('\n')}
];
`;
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
  salida[path.join(RAIZ, 'mobile/lib/features/map/data/campus_map_demo_places.dart')] = generarLugaresDemo();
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
