// Proyecto: Guia interactiva del campus UPIIT
// Datos FICTICIOS para la prueba integral de los cuatro sprints en Supabase LOCAL.
// Uso (desde tests/sql/supabase_local.sh datos|limpiar-datos):
//   node tests/sql/datos_integracion.mjs cargar|limpiar
// Variables: API_URL, ANON_KEY, DB_CONTAINER y CAMPUS_DEMO_CLAVE obligatoria.
// - Catalogo: supabase/seed.sql (Sprint 1) y coordenadas del mapa (Sprint 3).
// - Usuarios: integracion-admin@campus.test (admin) e integracion-visitante@campus.test.
// - Sprint 4: bucket publico place-models y un modelo GLB ficticio (cubo generado),
//   asociado a los mismos qr_code que ar/integracion-modelos.sql, con URL local.
// Nunca usa service_role, Supabase remoto ni las credenciales de la migracion 009.
import { execFileSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

const api = process.env.API_URL;
const anon = process.env.ANON_KEY;
const db = process.env.DB_CONTAINER ?? 'supabase_db_campus_upiit';
assert.ok(anon, 'Falta ANON_KEY');
assert.ok(api, 'Falta API_URL');

assert.ok(
  ['http://127.0.0.1:55421', 'http://localhost:55421'].includes(api),
  'Solo se permite la API local del proyecto Campus UPIIT'
);

assert.equal(
  db,
  'supabase_db_campus_upiit',
  'Contenedor no autorizado'
);

const raiz = fileURLToPath(new URL('../../', import.meta.url));
const correos = { admin: 'integracion-admin@campus.test', visitante: 'integracion-visitante@campus.test' };
const modelo = 'campus/cubo-prueba.glb';
// Los mismos lugares que ar/integracion-modelos.sql (Sprint 4).
const conModelo = ['lab-computo-1', 'lab-computo-2', 'lab-computo-3', 'lab-electronica',
  'lab-biologia', 'lab-fisica', 'salones', 'salones-fondo'];

const sql = (q) => execFileSync('docker', ['exec', db, 'psql', '-U', 'postgres', '-d', 'postgres',
  '-X', '-q', '-tA', '-v', 'ON_ERROR_STOP=1', '-c', q], { encoding: 'utf8' }).trim();
const sqlArchivo = (ruta) => {
  execFileSync('docker', ['cp', ruta, `${db}:/tmp/campus-datos.sql`]);
  execFileSync('docker', ['exec', db, 'psql', '-U', 'postgres', '-d', 'postgres', '-X', '-q',
    '-v', 'ON_ERROR_STOP=1', '-f', '/tmp/campus-datos.sql'], { stdio: 'ignore' });
};

async function auth(ruta, body) {
  const r = await fetch(`${api}/auth/v1/${ruta}`, {
    method: 'POST', redirect: 'error', headers: { apikey: anon, 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  });
  return { status: r.status, json: await r.json() };
}

async function sesion(correo, clave) {
  let r = await auth('token?grant_type=password', {
    email: correo,
    password: clave
  });

  if (r.status !== 200) {
    await auth('signup', {
      email: correo,
      password: clave
    });

    r = await auth('token?grant_type=password', {
      email: correo,
      password: clave
    });
  }

  assert.equal(r.status, 200, `No fue posible autenticar a ${correo}`);
  assert.ok(r.json.access_token, 'No se obtuvo una sesion valida');

  return r.json.access_token;
}

/// Cubo de 0.5 m con normales (glTF 2.0 binario). Modelo de prueba, no del campus.
function cuboGlb() {
  const pos = [], nor = [], idx = [];
  const caras = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
  for (const n of caras) {
    const u = n[0] ? [0, 1, 0] : n[1] ? [0, 0, 1] : [1, 0, 0];
    const v = n[0] ? [0, 0, 1] : n[1] ? [1, 0, 0] : [0, 1, 0];
    const s = n[0] + n[1] + n[2]; // +1 o -1: invierte el orden en las caras negativas
    const base = pos.length / 3;
    for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
      for (let k = 0; k < 3; k++) pos.push(0.25 * (n[k] + a * u[k] + b * v[k]));
      nor.push(...n);
    }
    idx.push(...(s > 0 ? [0, 1, 2, 0, 2, 3] : [0, 2, 1, 0, 3, 2]).map((i) => base + i));
  }
  const f32 = (a) => Buffer.from(new Float32Array(a).buffer);
  const bin = Buffer.concat([f32(pos), f32(nor), Buffer.from(new Uint16Array(idx).buffer)]);
  const json = {
    asset: { version: '2.0', generator: 'campus_upiit datos_integracion' },
    scene: 0, scenes: [{ nodes: [0] }], nodes: [{ mesh: 0, name: 'Cubo de prueba' }],
    meshes: [{ primitives: [{ attributes: { POSITION: 0, NORMAL: 1 }, indices: 2, material: 0 }] }],
    materials: [{ pbrMetallicRoughness: { baseColorFactor: [0.66, 0.2, 0.37, 1], metallicFactor: 0, roughnessFactor: 0.6 } }],
    buffers: [{ byteLength: bin.length }],
    bufferViews: [
      { buffer: 0, byteOffset: 0, byteLength: pos.length * 4, target: 34962 },
      { buffer: 0, byteOffset: pos.length * 4, byteLength: nor.length * 4, target: 34962 },
      { buffer: 0, byteOffset: pos.length * 8, byteLength: idx.length * 2, target: 34963 },
    ],
    accessors: [
      { bufferView: 0, componentType: 5126, count: pos.length / 3, type: 'VEC3', min: [-0.25, -0.25, -0.25], max: [0.25, 0.25, 0.25] },
      { bufferView: 1, componentType: 5126, count: nor.length / 3, type: 'VEC3' },
      { bufferView: 2, componentType: 5123, count: idx.length, type: 'SCALAR' },
    ],
  };
  const pad = (b, c) => Buffer.concat([b, Buffer.alloc((4 - (b.length % 4)) % 4, c)]);
  const j = pad(Buffer.from(JSON.stringify(json)), 0x20);
  const d = pad(bin, 0);
  const cab = Buffer.alloc(12);
  cab.writeUInt32LE(0x46546c67, 0); cab.writeUInt32LE(2, 4); cab.writeUInt32LE(12 + 8 + j.length + 8 + d.length, 8);
  const trozo = (b, tipo) => { const h = Buffer.alloc(8); h.writeUInt32LE(b.length, 0); h.writeUInt32LE(tipo, 4); return Buffer.concat([h, b]); };
  return Buffer.concat([cab, trozo(j, 0x4e4f534a), trozo(d, 0x004e4942)]);
}

async function cargar() {
  const clave = process.env.CAMPUS_DEMO_CLAVE;

  assert.ok(
    clave && clave.length >= 16,
    'Configura CAMPUS_DEMO_CLAVE con al menos 16 caracteres'
  );

  if (sql("select count(*) from public.places where qr_code = 'estacionamiento'") === '0') {
    sqlArchivo(`${raiz}supabase/seed.sql`);
  }
  const coordenadas = `${raiz}maps/exports/update_map_coordinates.sql`;

  if (existsSync(coordenadas)) {
    sqlArchivo(coordenadas);
  } else {
    console.log('Coordenadas de Sprint 3 no disponibles; se conserva el catalogo base.');
  }

  const admin = await sesion(correos.admin, clave);
  await sesion(correos.visitante, clave);
  const id = (correo) => `(select id from auth.users where email = '${correo}')`;
  sql(`update public.profiles set role = 'admin', name = 'Administrador de prueba' where id = ${id(correos.admin)};
       update public.profiles set name = 'Visitante de prueba' where id = ${id(correos.visitante)}`);

  sqlArchivo(`${raiz}supabase/provisioning/storage_buckets.sql`);

  const up = await fetch(`${api}/storage/v1/object/place-models/${modelo}`, {
    method: 'POST',
    redirect: 'error',
    headers: { apikey: anon, Authorization: `Bearer ${admin}`, 'Content-Type': 'model/gltf-binary', 'x-upsert': 'true' },
    body: cuboGlb(),
  });
  assert.ok(up.ok, `subida del modelo: ${up.status} ${await up.text()}`);
  const url = `${api}/storage/v1/object/public/place-models/${modelo}`;
  sql(`update public.places set model_url = '${url}'
    where qr_code in ('${conModelo.join("', '")}')
    and (model_url is null or model_url = '${url}')`);

  sql(`delete from public.events
       where created_by = ${id(correos.admin)}
       and title in (
         '[Prueba] Taller de electrónica',
         '[Prueba] Visita guiada'
       )
       and description = 'Evento ficticio para la prueba integral.';
       insert into public.events (title, description, place_id, start_date, end_date, created_by)
       select '[Prueba] ' || t, 'Evento ficticio para la prueba integral.', p.id, now() + d * interval '1 day',
              now() + d * interval '1 day' + interval '2 hours', ${id(correos.admin)}
       from (values ('Taller de electrónica', 'lab-electronica', 2), ('Visita guiada', 'entrada-principal', 5)) e(t, qr, d)
       join public.places p on p.qr_code = e.qr`);

  const [lugares, coords, modelos, eventos] = sql(`select (select count(*) from public.places), (select count(*) from public.places where map_x is not null),
    (select count(*) from public.places where model_url = '${url}'), (select count(*) from public.events where title like '[Prueba] %')`).split('|');
  console.log(`Lugares: ${lugares} (con coordenadas: ${coords}, con modelo 3D de prueba: ${modelos}); eventos de prueba: ${eventos}`);
  console.log(`Modelo GLB de prueba: ${url}`);
  console.log(`Usuarios: ${correos.admin} (admin) y ${correos.visitante} (visitante)`);
  console.log('Credenciales obtenidas de la configuracion local; no se muestran.');
}

async function limpiar() {
  const clave = process.env.CAMPUS_DEMO_CLAVE;

  assert.ok(
    clave && clave.length >= 16,
    'Se requiere la contrasena local de pruebas'
  );

  const r = await auth('token?grant_type=password', {
    email: correos.admin,
    password: clave
  });

  assert.equal(r.status, 200, 'No se pudo autenticar al administrador de prueba');
  assert.ok(r.json.access_token, 'Sesion no disponible');

  const idAdmin = `(select id from auth.users where email = '${correos.admin}')`;

  assert.equal(
    sql(`select count(*) from public.profiles
         where id = ${idAdmin}
         and role = 'admin' and active = true`),
    '1',
    'Se requiere un administrador de prueba activo'
  );

  const objeto = sql(`select count(*) from storage.objects
    where bucket_id = 'place-models'
    and name = '${modelo}'`);

  if (objeto !== '0') {
    const respuesta = await fetch(
      `${api}/storage/v1/object/place-models/${modelo}`,
      {
        method: 'DELETE',
        redirect: 'error',
        headers: {
          apikey: anon,
          Authorization: `Bearer ${r.json.access_token}`
        }
      }
    );

    assert.ok(respuesta.ok, `Error al eliminar el GLB: ${respuesta.status}`);
  }

  const url = `${api}/storage/v1/object/public/place-models/${modelo}`;

  sql(`
    begin;

    update public.places
    set model_url = null
    where model_url = '${url}'
    and qr_code in ('${conModelo.join("', '")}');

    delete from public.events
    where created_by = ${idAdmin}
    and title in (
      '[Prueba] Taller de electrónica',
      '[Prueba] Visita guiada'
    )
    and description = 'Evento ficticio para la prueba integral.';

    delete from auth.users
    where email in (
      '${correos.admin}',
      '${correos.visitante}'
    );

    commit;
  `);

  console.log('Datos ficticios eliminados.');
  console.log('El catalogo y los buckets se conservan.');

  const lugares = sql('select count(*) from public.places');
  console.log(`Instalaciones conservadas: ${lugares}`);
}

await ({ cargar, limpiar }[process.argv[2]] ?? (() => { throw new Error('Uso: cargar|limpiar'); }))();
