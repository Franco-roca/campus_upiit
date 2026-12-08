// Proyecto: Guia interactiva del campus UPIIT
// admin_visit_stats por PostgREST contra Supabase LOCAL (tests/sql/supabase_local.sh api).
// Usuarios, lugares y visitas ficticios, creados y borrados por la propia prueba.
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import assert from 'node:assert/strict';

const api = process.env.API_URL;
const anon = process.env.ANON_KEY;
const db = process.env.DB_CONTAINER ?? 'supabase_db_campus_upiit';
assert.ok(anon, 'Falta ANON_KEY');
assert.ok(['127.0.0.1', 'localhost', '[::1]'].includes(new URL(api).hostname), `Rechazado: ${api} no es local`);

const sql = (q) => execFileSync('docker', ['exec', db, 'psql', '-U', 'postgres', '-d', 'postgres',
  '-X', '-q', '-tA', '-v', 'ON_ERROR_STOP=1', '-c', q], { encoding: 'utf8' }).trim();

async function pedir(ruta, { token, method = 'GET', body } = {}) {
  const res = await fetch(`${api}${ruta}`, {
    method,
    headers: { apikey: anon, Authorization: `Bearer ${token ?? anon}`, 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const texto = await res.text();
  return { status: res.status, json: texto ? JSON.parse(texto) : null };
}

const sufijo = randomUUID().slice(0, 8);
const correos = { admin: `api-stats-admin-${sufijo}@campus.test`, visitante: `api-stats-v-${sufijo}@campus.test` };
const lugares = [randomUUID(), randomUUID(), randomUUID()];
let n = 0;
const ok = (t) => { n++; console.log(`CORRECTO: ${t}`); };

async function alta(correo) {
  const r = await pedir('/auth/v1/signup', { method: 'POST', body: { email: correo, password: `Prueba-${randomUUID()}` } });
  assert.equal(r.status, 200, JSON.stringify(r.json));
  return { token: r.json.access_token, id: r.json.user.id };
}

const stats = (token, p_from, p_to) =>
  pedir('/rest/v1/rpc/admin_visit_stats', { token, method: 'POST', body: { p_from, p_to } });

try {
  const admin = await alta(correos.admin);
  const visitante = await alta(correos.visitante);
  sql(`update public.profiles set role = 'admin' where id = '${admin.id}'`);
  sql(`insert into public.places (id, name, description, category, qr_code, zone, active) values
       ('${lugares[0]}', 'API stats 1', '', 'laboratorio', 'api-s-${lugares[0]}', 'exterior', true),
       ('${lugares[1]}', 'API stats 2', '', 'laboratorio', 'api-s-${lugares[1]}', 'edificio_principal', true),
       ('${lugares[2]}', 'API stats 3', '', 'laboratorio', 'api-s-${lugares[2]}', null, true)`);
  // 2,500 visitas del visitante y el administrador en marzo de 2032 (hora de Mexico).
  sql(`insert into public.visits (user_id, place_id, method, visited_at)
       select (array['${admin.id}', '${visitante.id}']::uuid[])[g % 2 + 1],
              (array['${lugares[0]}', '${lugares[1]}']::uuid[])[g % 2 + 1],
              (array['qr', 'map', 'ar'])[g % 3 + 1],
              ('2032-03-01'::date::timestamp at time zone 'America/Mexico_City') + g * interval '15 minutes'
       from generate_series(0, 2499) g`);

  const r = await stats(admin.token, '2032-03-01', '2032-04-01');
  assert.equal(r.status, 200, JSON.stringify(r.json));
  const esperado = Number(sql(`select count(*) from public.visits where visited_at >= '2032-03-01'::timestamp at time zone 'America/Mexico_City'
    and visited_at < '2032-04-01'::timestamp at time zone 'America/Mexico_City'`));
  assert.equal(esperado, 2500);
  assert.equal(r.json.total_visits, esperado);
  assert.equal(r.json.unique_visitors, 2);
  assert.equal(r.json.by_day.length, 31);
  assert.equal(r.json.by_day.reduce((s, d) => s + d.visits, 0), esperado);
  assert.equal(Object.values(r.json.by_method).reduce((s, v) => s + v, 0), esperado);
  assert.ok(r.json.unvisited_active_places.some((p) => p.place_id === lugares[2]));
  assert.ok(!JSON.stringify(r.json).includes(admin.id) && !JSON.stringify(r.json).includes('@campus.test'));
  ok(`administrador: ${r.json.total_visits} visitas sin truncar, 2 visitantes únicos, 31 días, sin datos personales`);

  const visit = await stats(visitante.token, '2032-03-01', '2032-04-01');
  assert.equal(visit.json.code, '42501');
  ok(`visitante rechazado (${visit.status}, ${visit.json.code})`);

  const sinSesion = await stats(undefined, '2032-03-01', '2032-04-01');
  assert.equal(sinSesion.json.code, '42501');
  ok(`anónimo rechazado (${sinSesion.status}, ${sinSesion.json.code})`);

  for (const [desde, hasta, codigo] of [[null, '2032-04-01', '22004'], ['2032-04-01', '2032-03-01', '22023'], ['2032-01-01', '2033-01-03', '54000']]) {
    const e = await stats(admin.token, desde, hasta);
    assert.equal(e.json.code, codigo, JSON.stringify(e.json));
    ok(`parámetros ${desde}..${hasta} -> ${e.status} ${codigo}`);
  }

  sql(`update public.profiles set active = false where id = '${admin.id}'`);
  const inactivo = await stats(admin.token, '2032-03-01', '2032-04-01');
  assert.equal(inactivo.json.code, '42501');
  ok(`administrador inactivo rechazado (${inactivo.status}, ${inactivo.json.code})`);
  console.log(`admin_visit_stats por PostgREST: ${n} comprobaciones correctas`);
} finally {
  sql(`delete from auth.users where email in ('${correos.admin}', '${correos.visitante}');
       delete from public.places where id in ('${lugares.join("', '")}')`);
}
