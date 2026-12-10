/*
 * Núcleo del editor de coordenadas (UPIIT, Sprint 3) — lógica pura, sin DOM ni dependencias.
 * Se usa igual en el navegador (window.EditorNucleo) y en Node (require) para las pruebas.
 *
 * Convención: map_x = (x − vb.x) / vb.w ; map_y = (y − vb.y) / vb.h, respecto al viewBox
 * COMPLETO y congelado de cada plano (incluye márgenes y cualquier desplazamiento del origen).
 * Origen arriba a la izquierda. Valores válidos: 0 ≤ map_x ≤ 1 y 0 ≤ map_y ≤ 1. Precisión: 6 decimales.
 */
(function (raiz) {
  'use strict';

  const FORMATO = 'upiit-map-coordinates';
  const VERSION_FORMATO = 1;
  const DECIMALES = 6;
  const QR_VALIDO = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;

  const redondear = (v) => Math.round(v * 1e6) / 1e6;

  function parsearViewBox(valor) {
    const n = String(valor || '').trim().split(/[\s,]+/).map(Number);
    if (n.length !== 4 || n.some((v) => !Number.isFinite(v)) || n[2] <= 0 || n[3] <= 0) {
      throw new Error('viewBox inválido: ' + valor);
    }
    return { x: n[0], y: n[1], w: n[2], h: n[3] };
  }

  // Punto en unidades del viewBox → coordenadas normalizadas (sin redondear).
  function normalizar(punto, vb) {
    return { map_x: (punto.x - vb.x) / vb.w, map_y: (punto.y - vb.y) / vb.h };
  }

  // Coordenadas normalizadas → punto en unidades del viewBox.
  function desnormalizar(c, vb) {
    return { x: vb.x + c.map_x * vb.w, y: vb.y + c.map_y * vb.h };
  }

  function numeroValido(v) { return typeof v === 'number' && Number.isFinite(v) && v >= 0 && v <= 1; }

  function coordenadaValida(c) { return !!c && numeroValido(c.map_x) && numeroValido(c.map_y); }

  // Convierte un punto del plano en coordenada guardable, o devuelve null si queda fuera del plano.
  function coordenadaDesdePunto(punto, vb) {
    const n = normalizar(punto, vb);
    if (!coordenadaValida(n)) return null;
    return { map_x: redondear(n.map_x), map_y: redondear(n.map_y) };
  }

  // Igual que seed.sql: building = 'principal' en el edificio principal y null en las demás zonas.
  function edificioDe(lugar) { return lugar.zone === 'edificio_principal' ? 'principal' : null; }

  // Planos individuales (excluye vistas de tipo general).
  function planos(vistas) {
    return Object.entries(vistas).filter(([, v]) => v.tipo !== 'general').map(([id, v]) => Object.assign({ id: id }, v));
  }

  function vistaDeLugar(lugar, vistas) {
    const p = planos(vistas).find((v) => v.zone === lugar.zone && v.floor === lugar.floor);
    return p ? p.id : null;
  }

  function lugaresDeVista(idVista, places, vistas) {
    const v = vistas[idVista];
    if (!v || v.tipo === 'general') return [];
    return places.filter((p) => p.zone === v.zone && p.floor === v.floor);
  }

  // Progreso por plano y global.
  function progreso(places, coords, vistas) {
    const porVista = {};
    let asignados = 0;
    for (const v of planos(vistas)) {
      const propios = lugaresDeVista(v.id, places, vistas);
      const n = propios.filter((p) => coordenadaValida(coords[p.qr_code])).length;
      porVista[v.id] = { titulo: v.titulo || v.id, asignados: n, total: propios.length };
      asignados += n;
    }
    return { porVista: porVista, asignados: asignados, total: places.length, completo: asignados === places.length };
  }

  // Comprobaciones del catálogo: 21 lugares, sin duplicados, cada uno en un plano.
  function validarCatalogo(places, vistas) {
    const errores = [];
    const qrs = places.map((p) => p.qr_code);
    if (new Set(qrs).size !== qrs.length) errores.push('Hay qr_code duplicados en el catálogo.');
    for (const p of places) {
      if (!QR_VALIDO.test(p.qr_code)) errores.push('qr_code con formato inválido: ' + p.qr_code);
      if (!vistaDeLugar(p, vistas)) errores.push('Lugar sin plano asociado: ' + p.qr_code);
    }
    return errores;
  }

  // Borrador guardado en localStorage.
  function crearBorrador(coords, fecha) {
    return { formato: FORMATO + '-borrador', version: VERSION_FORMATO, actualizado: fecha || new Date().toISOString(), coords: coords };
  }

  function leerBorrador(texto, places) {
    try {
      const b = JSON.parse(texto);
      if (!b || b.formato !== FORMATO + '-borrador' || b.version !== VERSION_FORMATO || typeof b.coords !== 'object') return {};
      const validos = new Set(places.map((p) => p.qr_code));
      const coords = {};
      for (const [qr, c] of Object.entries(b.coords)) {
        if (validos.has(qr) && coordenadaValida(c)) coords[qr] = { map_x: redondear(c.map_x), map_y: redondear(c.map_y) };
      }
      return coords;
    } catch (e) {
      return {};
    }
  }

  // Archivo exportable map_coordinates.json (21 lugares, con metadatos de cada plano).
  function generarExportacion(places, coords, vistas, fecha) {
    const meta = {};
    for (const v of planos(vistas)) {
      meta[v.id] = { titulo: v.titulo, svg: v.svg, zone: v.zone, floor: v.floor, viewBox: v.viewBox, viewBox_congelado: v.viewBox_congelado === true, coordenadas_version: v.coordenadas_version };
    }
    const prog = progreso(places, coords, vistas);
    return {
      formato: FORMATO,
      version: VERSION_FORMATO,
      generado: fecha || new Date().toISOString(),
      fuente_catalogo: 'maps/data/places.json (copia de supabase/seed.sql)',
      convencion: 'map_x = (x − viewBox.x) / viewBox.ancho; map_y = (y − viewBox.y) / viewBox.alto; viewBox completo y congelado de cada plano; origen arriba-izquierda; rango [0, 1]; ' + DECIMALES + ' decimales.',
      progreso: { asignados: prog.asignados, total: prog.total },
      vistas: meta,
      places: places.map((p) => {
        const c = coords[p.qr_code];
        const ok = coordenadaValida(c);
        return { qr_code: p.qr_code, zone: p.zone, building: edificioDe(p), floor: p.floor, map_x: ok ? redondear(c.map_x) : null, map_y: ok ? redondear(c.map_y) : null };
      })
    };
  }

  // Valida un archivo importado. No permite lugares nuevos ni sistemas de coordenadas distintos.
  function validarImportacion(datos, places, vistas) {
    const errores = [];
    if (!datos || typeof datos !== 'object') return { ok: false, errores: ['El archivo no contiene un objeto JSON.'], coords: {} };
    if (datos.formato !== FORMATO) errores.push('Formato no reconocido (se esperaba "' + FORMATO + '").');
    if (datos.version !== VERSION_FORMATO) errores.push('Versión de formato no compatible: ' + datos.version);
    if (!Array.isArray(datos.places)) errores.push('Falta la lista "places".');
    if (datos.vistas && typeof datos.vistas === 'object') {
      for (const v of planos(vistas)) {
        const m = datos.vistas[v.id];
        if (m && m.viewBox !== v.viewBox) errores.push('El viewBox de ' + v.id + ' (' + m.viewBox + ') no coincide con el congelado (' + v.viewBox + ').');
      }
    } else {
      errores.push('Faltan los metadatos "vistas" con el viewBox de cada plano.');
    }
    const catalogo = new Map(places.map((p) => [p.qr_code, p]));
    const vistos = new Set();
    const coords = {};
    for (const item of Array.isArray(datos.places) ? datos.places : []) {
      const qr = item && item.qr_code;
      const p = catalogo.get(qr);
      if (!p) { errores.push('Lugar no existente en el catálogo (no se permiten lugares nuevos): ' + qr); continue; }
      if (vistos.has(qr)) { errores.push('qr_code duplicado en el archivo: ' + qr); continue; }
      vistos.add(qr);
      if (item.zone !== p.zone || item.floor !== p.floor) errores.push('zone/floor de ' + qr + ' no coinciden con el catálogo.');
      if ('building' in item && item.building !== edificioDe(p)) errores.push('building de ' + qr + ' no coincide con el catálogo.');
      const vacio = item.map_x === null && item.map_y === null;
      if (vacio) continue;
      if (!coordenadaValida(item)) { errores.push('Coordenadas inválidas o fuera de [0, 1] en ' + qr + '.'); continue; }
      coords[qr] = { map_x: redondear(item.map_x), map_y: redondear(item.map_y) };
    }
    return { ok: errores.length === 0, errores: errores, coords: errores.length === 0 ? coords : {} };
  }

  // SQL revisable: actualiza SOLO map_x y map_y de los lugares existentes por qr_code.
  function generarSQL(places, coords, vistas, fecha) {
    const faltantes = places.filter((p) => !coordenadaValida(coords[p.qr_code])).map((p) => p.qr_code);
    if (faltantes.length) return { ok: false, faltantes: faltantes, sql: null };
    const errores = validarCatalogo(places, vistas);
    if (errores.length) return { ok: false, faltantes: [], errores: errores, sql: null };
    const n = places.length;
    const lit = (v) => (v === null ? 'null' : typeof v === 'number' ? String(v) : "'" + String(v).replace(/'/g, "''") + "'");
    const filas = places.map((p) => {
      const c = coords[p.qr_code];
      return `    (${lit(p.qr_code)}, ${lit(p.zone)}, ${p.floor === null ? 'null::integer' : p.floor}, ${c.map_x.toFixed(DECIMALES)}, ${c.map_y.toFixed(DECIMALES)})`;
    });
    const sql = `-- Proyecto: Guía interactiva del campus UPIIT · Sprint 3 (mapas)
-- Archivo generado por el editor de coordenadas (maps/) el ${fecha || new Date().toISOString()}
-- Actualiza EXCLUSIVAMENTE map_x y map_y de los ${n} lugares existentes, identificados por qr_code.
-- No inserta lugares ni modifica otros campos (el trigger handle_updated_at de places
-- actualizará updated_at automáticamente). Todo ocurre en una transacción: cualquier
-- validación fallida aborta la operación completa.
-- REVISAR ANTES DE EJECUTAR. No ejecutar contra Supabase sin coordinación con Sprint 1.
-- Sistemas de coordenadas: ${planos(vistas).map((v) => v.id + ' viewBox ' + v.viewBox + ' (v' + v.coordenadas_version + ')').join('; ')}

begin;

create temporary table tmp_map_coordinates (
    qr_code text primary key,
    zone text not null,
    floor integer,
    map_x double precision not null,
    map_y double precision not null
) on commit drop;

insert into tmp_map_coordinates (qr_code, zone, floor, map_x, map_y)
values
${filas.join(',\n')};

do $$
declare
    v_total integer;
    v_existentes integer;
    v_actualizados integer;
begin
    select count(*) into v_total from tmp_map_coordinates;
    if v_total <> ${n} then
        raise exception 'Se esperaban ${n} coordenadas y hay %', v_total;
    end if;

    if exists (
        select 1 from tmp_map_coordinates
        where map_x is null or map_y is null
           or map_x < 0 or map_x > 1 or map_y < 0 or map_y > 1
    ) then
        raise exception 'Hay coordenadas faltantes o fuera del rango [0, 1]';
    end if;

    select count(*) into v_existentes
    from public.places p
    join tmp_map_coordinates c on c.qr_code = p.qr_code
    where p.zone = c.zone and p.floor is not distinct from c.floor;
    if v_existentes <> ${n} then
        raise exception 'Solo % de los ${n} lugares esperados existen con su zone/floor; no se aplica ningún cambio', v_existentes;
    end if;

    update public.places p
    set map_x = c.map_x,
        map_y = c.map_y
    from tmp_map_coordinates c
    where p.qr_code = c.qr_code;

    get diagnostics v_actualizados = row_count;
    if v_actualizados <> ${n} then
        raise exception 'Se actualizaron % filas en lugar de ${n}; se revierte la transacción', v_actualizados;
    end if;
end $$;

commit;
`;
    return { ok: true, faltantes: [], sql: sql };
  }

  const api = {
    FORMATO, VERSION_FORMATO, DECIMALES, redondear, parsearViewBox, normalizar, desnormalizar,
    coordenadaValida, coordenadaDesdePunto, edificioDe, planos, vistaDeLugar, lugaresDeVista,
    progreso, validarCatalogo, crearBorrador, leerBorrador, generarExportacion, validarImportacion, generarSQL
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else raiz.EditorNucleo = api;
})(typeof window !== 'undefined' ? window : globalThis);
