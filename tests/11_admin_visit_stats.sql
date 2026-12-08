-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 3: Pruebas de admin_visit_stats (supabase/candidates/011_admin_visit_stats.sql)
-- Ejecutar SOLO en una base desechable (tests/sql/supabase_local.sh test).
-- Datos ficticios en 2030 y 2021; todo termina en ROLLBACK.
-- Cada cifra se compara con una consulta SQL independiente sobre public.visits.

\set ON_ERROR_STOP on

begin;

create function public.test_stats_error(p_sql text, p_state text)
returns void
language plpgsql
as $$
begin
    begin
        execute p_sql;
    exception when others then
        if sqlstate = p_state then
            return;
        end if;
        raise exception 'FALLO: % devolvio % (%), se esperaba %', p_sql, sqlstate, sqlerrm, p_state;
    end;
    raise exception 'FALLO: % no fallo (se esperaba %)', p_sql, p_state;
end;
$$;

grant execute on function public.test_stats_error(text, text) to anon, authenticated;

-- Usuarios: administrador activo, administrador inactivo, visitante y 40 visitantes generados.
insert into auth.users (id, email, raw_user_meta_data) values
    ('d1000000-0000-4000-8000-0000000000d1', 'stats-admin@test.invalid', '{"name": "Admin"}'),
    ('e1000000-0000-4000-8000-0000000000e1', 'stats-admin-inactivo@test.invalid', '{"name": "Admin inactivo"}'),
    ('f1000000-0000-4000-8000-0000000000f1', 'stats-visitante@test.invalid', '{"name": "Visitante"}');
insert into auth.users (id, email)
select ('c0000000-0000-4000-8000-' || lpad(g::text, 12, '0'))::uuid, 'stats-u' || g || '@test.invalid'
from generate_series(1, 40) g;

update public.profiles set role = 'admin'
where id in ('d1000000-0000-4000-8000-0000000000d1', 'e1000000-0000-4000-8000-0000000000e1');
update public.profiles set active = false where id = 'e1000000-0000-4000-8000-0000000000e1';

-- Lugares: P1-P5 activos, P6 inactivo con visitas, P7 activo sin zona y sin
-- visitas, P8 activo con una visita FUERA del periodo.
insert into public.places (id, name, description, category, qr_code, zone, active) values
    ('a1000000-0000-4000-8000-000000000001', 'Stats P1', '', 'laboratorio', 'stats-p1', 'exterior', true),
    ('a1000000-0000-4000-8000-000000000002', 'Stats P2', '', 'laboratorio', 'stats-p2', 'edificio_principal', true),
    ('a1000000-0000-4000-8000-000000000003', 'Stats P3', '', 'laboratorio', 'stats-p3', 'edificio_principal', true),
    ('a1000000-0000-4000-8000-000000000004', 'Stats P4', '', 'laboratorio', 'stats-p4', 'patio_maniobras', true),
    ('a1000000-0000-4000-8000-000000000005', 'Stats P5', '', 'laboratorio', 'stats-p5', null, true),
    ('a1000000-0000-4000-8000-000000000006', 'Stats P6 inactivo', '', 'laboratorio', 'stats-p6', 'exterior', true),
    ('a1000000-0000-4000-8000-000000000007', 'Stats P7', '', 'laboratorio', 'stats-p7', null, true),
    ('a1000000-0000-4000-8000-000000000008', 'Stats P8', '', 'laboratorio', 'stats-p8', 'exterior', true);

-- 2,600 visitas en octubre de 2030 (hora de Mexico): 100 por dia del 1 al 26;
-- del 27 al 31 no hay visitas. Usuario, lugar y metodo rotan.
insert into public.visits (user_id, place_id, method, visited_at)
select ('c0000000-0000-4000-8000-' || lpad((g % 40 + 1)::text, 12, '0'))::uuid,
       ('a1000000-0000-4000-8000-00000000000' || (g % 6 + 1))::uuid,
       (array['qr', 'map', 'ar'])[(g / 7) % 3 + 1],
       (('2030-10-01'::date + g / 100)::timestamp at time zone 'America/Mexico_City')
           + (g % 100) * interval '10 minutes'
from generate_series(0, 2599) g;

-- P6 se desactiva DESPUES de recibir sus visitas.
update public.places set active = false where id = 'a1000000-0000-4000-8000-000000000006';

-- P8: una visita fuera del periodo (septiembre).
insert into public.visits (user_id, place_id, method, visited_at) values
    ('c0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000008', 'qr', '2030-09-15 18:00:00+00');

-- Limites de zona horaria: 2030-12-01 00:00 en Mexico = 06:00 UTC (sin horario de verano).
insert into public.visits (user_id, place_id, method, visited_at) values
    ('c0000000-0000-4000-8000-000000000002', 'a1000000-0000-4000-8000-000000000001', 'qr', '2030-12-01 05:59:59.999999+00'),
    ('c0000000-0000-4000-8000-000000000002', 'a1000000-0000-4000-8000-000000000001', 'map', '2030-12-01 06:00:00+00'),
    -- 2021: con horario de verano, 2021-07-01 00:00 en Mexico = 05:00 UTC.
    ('c0000000-0000-4000-8000-000000000003', 'a1000000-0000-4000-8000-000000000001', 'qr', '2021-07-01 04:59:59+00'),
    ('c0000000-0000-4000-8000-000000000003', 'a1000000-0000-4000-8000-000000000001', 'ar', '2021-07-01 05:00:00+00');


-- 1. Estructura y permisos efectivos

do $$
declare
    f regprocedure := 'public.admin_visit_stats(date, date)'::regprocedure;
begin
    if not (select prosecdef from pg_proc where oid = f) then
        raise exception 'FALLO: admin_visit_stats debe ser SECURITY DEFINER (rendimiento medido)';
    end if;
    if not (select proconfig @> array['search_path=""'] from pg_proc where oid = f) then
        raise exception 'FALLO: search_path no es vacio';
    end if;
    if (select proacl is null from pg_proc where oid = f)
        or exists (select 1 from pg_proc p, aclexplode(p.proacl) a
                   where p.oid = f and a.grantee <> p.proowner
                   and pg_get_userbyid(a.grantee) <> 'authenticated') then
        raise exception 'FALLO: EXECUTE concedido a roles innecesarios (incluido PUBLIC)';
    end if;
    if has_function_privilege('anon', f, 'execute') then
        raise exception 'FALLO: anon puede ejecutar admin_visit_stats';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role')
        and has_function_privilege('service_role', f, 'execute') then
        raise exception 'FALLO: service_role puede ejecutar admin_visit_stats';
    end if;
    if not has_function_privilege('authenticated', f, 'execute') then
        raise exception 'FALLO: authenticated no puede ejecutar admin_visit_stats';
    end if;
    if not (select relrowsecurity from pg_class where oid = 'public.visits'::regclass) then
        raise exception 'FALLO: RLS desactivada en visits';
    end if;
    raise notice 'CORRECTO: SECURITY DEFINER, search_path vacio y EXECUTE solo para authenticated';
end $$;


-- 2. Acceso

set local role anon;
select set_config('request.jwt.claim.sub', '', true);
select public.test_stats_error($q$select public.admin_visit_stats('2030-10-01', '2030-11-01')$q$, '42501');

set local role authenticated;
select public.test_stats_error($q$select public.admin_visit_stats('2030-10-01', '2030-11-01')$q$, '28000');

select set_config('request.jwt.claim.sub', 'f1000000-0000-4000-8000-0000000000f1', true);
select public.test_stats_error($q$select public.admin_visit_stats('2030-10-01', '2030-11-01')$q$, '42501');

select set_config('request.jwt.claim.sub', 'e1000000-0000-4000-8000-0000000000e1', true);
select public.test_stats_error($q$select public.admin_visit_stats('2030-10-01', '2030-11-01')$q$, '42501');

do $$ begin raise notice 'CORRECTO: anon, sin sesion, visitante y administrador inactivo rechazados'; end $$;


-- 3. Parametros (administrador activo)

select set_config('request.jwt.claim.sub', 'd1000000-0000-4000-8000-0000000000d1', true);

select public.test_stats_error($q$select public.admin_visit_stats(null, '2030-11-01')$q$, '22004');
select public.test_stats_error($q$select public.admin_visit_stats('2030-10-01', null)$q$, '22004');
select public.test_stats_error($q$select public.admin_visit_stats('2030-11-01', '2030-10-01')$q$, '22023');
select public.test_stats_error($q$select public.admin_visit_stats('2030-10-01', '2030-10-01')$q$, '22023');
select public.test_stats_error($q$select public.admin_visit_stats('2030-01-01', '2031-01-03')$q$, '54000');

do $$
begin
    -- 366 dias exactos (2028 es bisiesto) se aceptan.
    if jsonb_array_length(public.admin_visit_stats('2028-01-01', '2029-01-01') -> 'by_day') <> 366 then
        raise exception 'FALLO: 366 dias deben aceptarse con 366 entradas diarias';
    end if;
    raise notice 'CORRECTO: nulos (22004), invertido o vacio (22023), mas de 366 dias (54000), 366 aceptado';
end $$;


-- 4. Octubre de 2030: mas de 2,000 visitas, comparado con SQL independiente

do $$
declare
    r jsonb := public.admin_visit_stats('2030-10-01', '2030-11-01');
    t_ini timestamptz := '2030-10-01'::timestamp at time zone 'America/Mexico_City';
    t_fin timestamptz := '2030-11-01'::timestamp at time zone 'America/Mexico_City';
    esperado int;
    e record;
    suma int;
begin
    -- Las consultas independientes corren como propietario (sin RLS).
    perform set_config('role', 'postgres', true);
    select count(*) into esperado from public.visits where visited_at >= t_ini and visited_at < t_fin;
    perform set_config('role', 'authenticated', true);

    if esperado <> 2600 or (r ->> 'total_visits')::int <> esperado then
        raise exception 'FALLO: total % (independiente %)', r ->> 'total_visits', esperado;
    end if;
    if (r ->> 'unique_visitors')::int <> 40 then
        raise exception 'FALLO: visitantes unicos % (se esperaban 40)', r ->> 'unique_visitors';
    end if;
    if r ->> 'from' <> '2030-10-01' or r ->> 'to' <> '2030-11-01' or r ->> 'timezone' <> 'America/Mexico_City' then
        raise exception 'FALLO: eco del periodo: %', r - 'by_day' - 'by_place' - 'top_places';
    end if;

    -- Metodos: tres claves, coinciden con SQL y suman el total.
    perform set_config('role', 'postgres', true);
    for e in select method, count(*)::int c from public.visits
             where visited_at >= t_ini and visited_at < t_fin group by method loop
        if (r -> 'by_method' ->> e.method)::int <> e.c then
            raise exception 'FALLO: metodo % = % (independiente %)', e.method, r -> 'by_method' ->> e.method, e.c;
        end if;
    end loop;
    perform set_config('role', 'authenticated', true);
    select sum(value::int) into suma from jsonb_each_text(r -> 'by_method');
    if suma <> 2600 or (select count(*) from jsonb_object_keys(r -> 'by_method')) <> 3 then
        raise exception 'FALLO: by_method no suma el total o no tiene 3 claves: %', r -> 'by_method';
    end if;

    -- Lugares: cada uno coincide con SQL; P6 (inactivo) incluido con active=false.
    perform set_config('role', 'postgres', true);
    for e in select place_id, count(*)::int c from public.visits
             where visited_at >= t_ini and visited_at < t_fin group by place_id loop
        if (select (x ->> 'visits')::int from jsonb_array_elements(r -> 'by_place') x
            where x ->> 'place_id' = e.place_id::text) is distinct from e.c then
            raise exception 'FALLO: lugar % no coincide con SQL (%)', e.place_id, e.c;
        end if;
    end loop;
    perform set_config('role', 'authenticated', true);
    select sum((x ->> 'visits')::int) into suma from jsonb_array_elements(r -> 'by_place') x;
    if suma <> 2600 or jsonb_array_length(r -> 'by_place') <> 6 then
        raise exception 'FALLO: by_place suma % con % lugares', suma, jsonb_array_length(r -> 'by_place');
    end if;
    if not exists (select 1 from jsonb_array_elements(r -> 'by_place') x
                   where x ->> 'name' = 'Stats P6 inactivo' and x ->> 'active' = 'false'
                   and (x ->> 'visits')::int = (r ->> 'inactive_place_visits')::int
                   and (x ->> 'visits')::int > 0) then
        raise exception 'FALLO: visitas historicas del lugar inactivo';
    end if;
    if (r -> 'top_places') <> (select jsonb_agg(x order by o) from jsonb_array_elements(r -> 'by_place') with ordinality t(x, o) where o <= 10) then
        raise exception 'FALLO: top_places no son los primeros de by_place';
    end if;

    -- Zonas: coinciden con SQL (incluida la zona nula) y suman el total.
    perform set_config('role', 'postgres', true);
    for e in select p.zone, count(*)::int c from public.visits v join public.places p on p.id = v.place_id
             where v.visited_at >= t_ini and v.visited_at < t_fin group by p.zone loop
        if (select (x ->> 'visits')::int from jsonb_array_elements(r -> 'by_zone') x
            where (x ->> 'zone') is not distinct from e.zone) is distinct from e.c then
            raise exception 'FALLO: zona % no coincide con SQL (%)', e.zone, e.c;
        end if;
    end loop;
    perform set_config('role', 'authenticated', true);
    select sum((x ->> 'visits')::int) into suma from jsonb_array_elements(r -> 'by_zone') x;
    if suma <> 2600 then raise exception 'FALLO: by_zone suma %', suma; end if;

    -- Dias: 31 entradas, del 27 al 31 en cero, suman el total.
    if jsonb_array_length(r -> 'by_day') <> 31
        or (r -> 'by_day' -> 0 ->> 'date') <> '2030-10-01'
        or (r -> 'by_day' -> 30 ->> 'date') <> '2030-10-31'
        or (r -> 'by_day' -> 0 ->> 'visits')::int <> 100
        or exists (select 1 from jsonb_array_elements(r -> 'by_day') with ordinality t(x, o)
                   where o >= 27 and (x ->> 'visits')::int <> 0) then
        raise exception 'FALLO: by_day: %', r -> 'by_day';
    end if;
    select sum((x ->> 'visits')::int) into suma from jsonb_array_elements(r -> 'by_day') x;
    if suma <> 2600 then raise exception 'FALLO: by_day suma %', suma; end if;

    -- Activas sin visitas EN EL PERIODO: P7 y P8 (P8 tiene una visita en
    -- septiembre); nunca P6 (inactiva) ni las visitadas.
    if not (r -> 'unvisited_active_places') @> '[{"name": "Stats P7"}, {"name": "Stats P8"}]'
        or (r -> 'unvisited_active_places') @> '[{"name": "Stats P6 inactivo"}]'
        or (r -> 'unvisited_active_places') @> '[{"name": "Stats P1"}]' then
        raise exception 'FALLO: unvisited_active_places: %', r -> 'unvisited_active_places';
    end if;

    -- Sin datos personales.
    if r::text ~ 'c0000000-0000-4000-8000|@test\.invalid|user_id|email' then
        raise exception 'FALLO: el resultado contiene datos de usuarios';
    end if;
    raise notice 'CORRECTO: 2600 visitas sin truncar; unicos, metodo, lugar, zona y dia coinciden con SQL independiente';
    raise notice 'CORRECTO: lugar inactivo contado; activas sin visitas segun el periodo; sin datos personales';
end $$;


-- 5. Periodo sin visitas

do $$
declare
    r jsonb := public.admin_visit_stats('2031-03-01', '2031-03-08');
    activas int;
begin
    perform set_config('role', 'postgres', true);
    select count(*) into activas from public.places where active;
    perform set_config('role', 'authenticated', true);
    if (r ->> 'total_visits')::int <> 0 or (r ->> 'unique_visitors')::int <> 0
        or r -> 'by_place' <> '[]' or r -> 'by_zone' <> '[]' or r -> 'top_places' <> '[]'
        or r -> 'by_method' <> '{"qr": 0, "map": 0, "ar": 0}'
        or jsonb_array_length(r -> 'by_day') <> 7
        or exists (select 1 from jsonb_array_elements(r -> 'by_day') x where (x ->> 'visits')::int <> 0)
        or jsonb_array_length(r -> 'unvisited_active_places') <> activas
        or (r ->> 'inactive_place_visits')::int <> 0 then
        raise exception 'FALLO: periodo vacio: %', r;
    end if;
    raise notice 'CORRECTO: periodo sin visitas: ceros, 7 dias y todas las activas sin visitas';
end $$;


-- 6. Limites de dia en America/Mexico_City

do $$
declare
    r jsonb;
begin
    r := public.admin_visit_stats('2030-12-01', '2030-12-02');
    if (r ->> 'total_visits')::int <> 1 or (r -> 'by_method' ->> 'map')::int <> 1
        or r -> 'by_day' <> '[{"date": "2030-12-01", "visits": 1}]' then
        raise exception 'FALLO: 2030-12-01 local debe empezar a las 06:00 UTC: %', r - 'unvisited_active_places';
    end if;
    r := public.admin_visit_stats('2030-11-30', '2030-12-01');
    if (r ->> 'total_visits')::int <> 1 or (r -> 'by_method' ->> 'qr')::int <> 1 then
        raise exception 'FALLO: 05:59:59.999999 UTC pertenece al 30 de noviembre local: %', r - 'unvisited_active_places';
    end if;
    r := public.admin_visit_stats('2021-07-01', '2021-07-02');
    if (r ->> 'total_visits')::int <> 1 or (r -> 'by_method' ->> 'ar')::int <> 1 then
        raise exception 'FALLO: con horario de verano (2021) el dia local empieza a las 05:00 UTC: %', r - 'unvisited_active_places';
    end if;
    raise notice 'CORRECTO: limites semiabiertos en hora de Mexico (2030 sin horario de verano, 2021 con el)';
end $$;

rollback;
