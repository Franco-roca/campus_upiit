// Proyecto: Guia interactiva del campus UPIIT
// register_visit por PostgREST contra Supabase LOCAL (tests/sql/supabase_local.sh api).
// Usuarios y lugar ficticios, creados y borrados por la propia prueba.
// Entorno: API_URL y ANON_KEY (claves locales de `supabase status`); DB_CONTAINER.
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import assert from 'node:assert/strict';

const api = process.env.API_URL;
const anon = process.env.ANON_KEY;
const db = process.env.DB_CONTAINER ?? 'supabase_db_campus_upiit';
assert.ok(anon, 'Falta ANON_KEY');
const host = new URL(api).hostname;
assert.ok(['127.0.0.1', 'localhost', '[::1]'].includes(host), `Rechazado: ${api} no es local`);

const sql = (q) => execFileSync('docker', ['exec', db, 'psql', '-U', 'postgres', '-d', 'postgres',
  '-X', '-q', '-tA', '-v', 'ON_ERROR_STOP=1', '-c', q], { encoding: 'utf8' }).trim();

async function pedir(ruta, { token, method = 'GET', body } = {}) {
  const res = await fetch(`${api}${ruta}`, {
    method,
    headers: {
      apikey: anon,
      Authorization: `Bearer ${token ?? anon}`,
      'Content-Type': 'application/json',
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const texto = await res.text();
  return { status: res.status, json: texto ? JSON.parse(texto) : null };
}

const sufijo = randomUUID().slice(0, 8);
const correos = [`api-a-${sufijo}@campus.test`, `api-b-${sufijo}@campus.test`];
const lugar = randomUUID();
const cerrado = randomUUID();
const resultados = [];
const ok = (texto) => { resultados.push(texto); console.log(`CORRECTO: ${texto}`); };

async function alta(correo) {
  const r = await pedir('/auth/v1/signup', { method: 'POST', body: { email: correo, password: `Prueba-${randomUUID()}` } });
  assert.equal(r.status, 200, `alta ${correo}: ${JSON.stringify(r.json)}`);
  return { token: r.json.access_token, id: r.json.user.id };
}

try {
  sql(`insert into public.places (id, name, description, category, qr_code, active) values
       ('${lugar}', 'API abierto', '', 'laboratorio', 'api-${lugar}', true),
       ('${cerrado}', 'API cerrado', '', 'laboratorio', 'api-${cerrado}', false)`);
  const a = await alta(correos[0]);
  const b = await alta(correos[1]);

  const rpc = (token, p_place_id, p_method = 'qr') =>
    pedir('/rest/v1/rpc/register_visit', { token, method: 'POST', body: { p_place_id, p_method } });

  const r1 = await rpc(a.token, lugar);
  assert.equal(r1.status, 200, JSON.stringify(r1.json));
  assert.equal(r1.json.status, 'registered');
  assert.ok(r1.json.visit_id && r1.json.visited_at);
  ok(`registered (${r1.status}) visit_id y visited_at presentes`);

  const r2 = await rpc(a.token, lugar);
  assert.equal(r2.json.status, 'duplicate');
  assert.equal(r2.json.visit_id, r1.json.visit_id);
  assert.equal(r2.json.visited_at, r1.json.visited_at);
  ok(`duplicate (${r2.status}) con el mismo visit_id y visited_at`);

  const propias = await pedir('/rest/v1/visits?select=id,user_id,method', { token: a.token });
  assert.equal(propias.status, 200);
  assert.deepEqual(propias.json.map((v) => v.id), [r1.json.visit_id]);
  assert.equal(propias.json[0].user_id, a.id);
  ok('A lee su historial (1 visita propia)');

  const ajenas = await pedir(`/rest/v1/visits?select=id&user_id=eq.${a.id}`, { token: b.token });
  assert.equal(ajenas.status, 200);
  assert.deepEqual(ajenas.json, []);
  ok('B no ve el historial de A (RLS: 0 filas)');

  const directa = await pedir('/rest/v1/visits', {
    token: a.token, method: 'POST', body: { user_id: a.id, place_id: lugar, method: 'qr' },
  });
  assert.ok([401, 403].includes(directa.status), JSON.stringify(directa));
  assert.equal(directa.json.code, '42501');
  ok(`insercion directa rechazada (${directa.status}, ${directa.json.code})`);

  const ajena = await pedir('/rest/v1/visits', {
    token: b.token, method: 'POST', body: { user_id: a.id, place_id: lugar, method: 'qr' },
  });
  assert.equal(ajena.json.code, '42501');
  ok(`insercion a nombre de otro usuario rechazada (${ajena.status}, ${ajena.json.code})`);

  const sinSesion = await rpc(undefined, lugar);
  assert.ok([401, 403].includes(sinSesion.status), JSON.stringify(sinSesion));
  assert.equal(sinSesion.json.code, '42501');
  ok(`llamada no autenticada (anon) rechazada (${sinSesion.status}, ${sinSesion.json.code})`);

  const metodo = await rpc(a.token, lugar, 'nfc');
  assert.equal(metodo.json.code, '22023');
  ok(`metodo invalido -> ${metodo.status} ${metodo.json.code}`);

  const inactivo = await rpc(a.token, cerrado);
  assert.equal(inactivo.json.code, 'P0002');
  ok(`lugar inactivo -> ${inactivo.status} ${inactivo.json.code}`);

  const extra = await pedir('/rest/v1/rpc/register_visit', {
    token: a.token, method: 'POST', body: { p_place_id: lugar, p_method: 'map', p_user_id: b.id },
  });
  assert.ok(extra.status >= 400, JSON.stringify(extra));
  ok(`un parametro p_user_id se rechaza (${extra.status}, ${extra.json.code})`);

  assert.equal(sql(`select count(*) from public.visits where place_id in ('${lugar}', '${cerrado}')`), '1');
  ok('en la base hay exactamente 1 visita');
  console.log(`register_visit por PostgREST: ${resultados.length} comprobaciones correctas`);
} finally {
  sql(`delete from auth.users where email in ('${correos.join("', '")}');
       delete from public.places where id in ('${lugar}', '${cerrado}')`);
}
