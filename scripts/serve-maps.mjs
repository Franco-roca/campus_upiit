#!/usr/bin/env node
// Servidor local de pruebas para el visor de mapas (Sprint 3).
// - Solo módulos estándar de Node.js.
// - Escucha únicamente en 127.0.0.1.
// - Sirve exclusivamente el contenido de maps/ (GET/HEAD), sin listado de
//   directorios, sin archivos ocultos y con protección contra path traversal
//   (incluidos enlaces simbólicos que apunten fuera de maps/).
// Uso: node scripts/serve-maps.mjs [puerto]     (por defecto 8080)

import http from 'node:http';
import { promises as fs } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HOST = '127.0.0.1';
const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'maps');

const TIPOS = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml; charset=utf-8',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.md': 'text/plain; charset=utf-8'
};

const CABECERAS = {
  'X-Content-Type-Options': 'nosniff',
  'Cache-Control': 'no-store',
  'Referrer-Policy': 'no-referrer',
  'Content-Security-Policy': "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'"
};

function leerPuerto() {
  const valor = process.argv[2] ?? process.env.MAPS_PORT ?? '8080';
  const n = Number(valor);
  if (!Number.isInteger(n) || n < 1 || n > 65535) {
    console.error(`Puerto inválido: ${valor}`);
    process.exit(1);
  }
  return n;
}

function responder(res, estado, texto) {
  res.writeHead(estado, { ...CABECERAS, 'Content-Type': 'text/plain; charset=utf-8' });
  res.end(texto);
}

function dentroDeRaiz(raizReal, ruta) {
  return ruta === raizReal || ruta.startsWith(raizReal + path.sep);
}

// Devuelve la ruta absoluta segura del archivo solicitado o un código de error.
export async function resolverRuta(urlCruda, raiz = RAIZ) {
  let ruta;
  try {
    ruta = decodeURIComponent(new URL(urlCruda, 'http://localhost').pathname);
  } catch {
    return { error: 400 };
  }
  if (ruta.includes('\0') || ruta.includes('\\')) return { error: 400 };

  const segmentos = ruta.split('/').filter(Boolean);
  if (segmentos.some((s) => s === '..' || s.startsWith('.'))) return { error: 403 };

  const raizReal = await fs.realpath(raiz);
  let destino = path.resolve(raizReal, ...segmentos);
  if (!dentroDeRaiz(raizReal, destino)) return { error: 403 };

  let info;
  try {
    info = await fs.stat(destino);
    if (info.isDirectory()) {
      destino = path.join(destino, 'index.html');
      info = await fs.stat(destino);
    }
  } catch {
    return { error: 404 };
  }
  if (!info.isFile()) return { error: 404 };

  // Enlaces simbólicos: la ruta real también debe quedar dentro de maps/.
  const real = await fs.realpath(destino);
  if (!dentroDeRaiz(raizReal, real)) return { error: 403 };

  const tipo = TIPOS[path.extname(real).toLowerCase()];
  if (!tipo) return { error: 403 };
  return { ruta: real, tipo, tamano: info.size };
}

export function crearServidor(raiz = RAIZ) {
  return http.createServer(async (req, res) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.setHeader('Allow', 'GET, HEAD');
      return responder(res, 405, 'Método no permitido');
    }
    const r = await resolverRuta(req.url, raiz);
    if (r.error) {
      const textos = { 400: 'Solicitud inválida', 403: 'Acceso denegado', 404: 'No encontrado' };
      return responder(res, r.error, textos[r.error]);
    }
    try {
      const contenido = req.method === 'HEAD' ? null : await fs.readFile(r.ruta);
      res.writeHead(200, { ...CABECERAS, 'Content-Type': r.tipo, 'Content-Length': r.tamano });
      res.end(contenido);
    } catch {
      responder(res, 500, 'Error interno');
    }
  });
}

const esPrincipal = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (esPrincipal) {
  const puerto = leerPuerto();
  const servidor = crearServidor();
  servidor.on('error', (err) => {
    console.error(err.code === 'EADDRINUSE' ? `El puerto ${puerto} está ocupado. Usa otro: node scripts/serve-maps.mjs 8081` : err.message);
    process.exit(1);
  });
  servidor.listen(puerto, HOST, () => {
    console.log(`Visor de mapas UPIIT: http://${HOST}:${puerto}/`);
    console.log(`Sirviendo solo: ${RAIZ}`);
    console.log('Ctrl+C para detener.');
  });
}
