-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 3: Pruebas de register_visit (supabase/candidates/010_visit_registration.sql)
-- Ejecutar SOLO en una base desechable (ver tests/10_register_visit.sh).
-- Todo ocurre en una transaccion que termina en ROLLBACK.
-- La concurrencia con conexiones independientes esta en tests/10_register_visit.sh.

\set ON_ERROR_STOP on

begin;

-- Ayudante: falla si la sentencia no termina con el SQLSTATE esperado.
create function public.test_expect_error(p_sql text, p_state text)
returns void
language plpgsql
as $$
declare
    v_ok boolean := false;
begin
    begin
        execute p_sql;
    exception when others then
        if sqlstate = p_state then
            v_ok := true;
        else
            raise exception 'FALLO: % devolvio % (%), se esperaba %',
                p_sql, sqlstate, sqlerrm, p_state;
        end if;
    end;
    if not v_ok then
        raise exception 'FALLO: % no fallo (se esperaba %)', p_sql, p_state;
    end if;
end;
$$;

grant execute on function public.test_expect_error(text, text) to anon, authenticated;

-- Datos: A y B visitantes activos, C inactivo, D administrador.
insert into auth.users (id, email, raw_user_meta_data) values
    ('a0000000-0000-4000-8000-00000000000a', 'a@test.invalid', '{"name": "Visitante A"}'),
    ('b0000000-0000-4000-8000-00000000000b', 'b@test.invalid', '{"name": "Visitante B"}'),
    ('c0000000-0000-4000-8000-00000000000c', 'c@test.invalid', '{"name": "Inactivo"}'),
    ('d0000000-0000-4000-8000-00000000000d', 'd@test.invalid', '{"name": "Admin"}');

update public.profiles set active = false where id = 'c0000000-0000-4000-8000-00000000000c';
update public.profiles set role = 'admin' where id = 'd0000000-0000-4000-8000-00000000000d';

insert into public.places (id, name, description, category, qr_code, active) values
    ('10000000-0000-4000-8000-000000000001', 'Lugar 1', '', 'laboratorio', 'test-lugar-1', true),
    ('20000000-0000-4000-8000-000000000002', 'Lugar 2', '', 'laboratorio', 'test-lugar-2', true),
    ('30000000-0000-4000-8000-000000000003', 'Cerrado', '', 'laboratorio', 'test-cerrado', false);


-- 1. Estructura y permisos

do $$
declare
    v_fn regprocedure := 'public.register_visit(uuid, text)'::regprocedure;
begin
    if not exists (
        select 1 from pg_proc
        where oid = v_fn and prosecdef and proconfig @> array['search_path=""']
    ) then
        raise exception 'FALLO: register_visit debe ser SECURITY DEFINER con search_path vacio';
    end if;
    -- proacl nulo significa privilegios por defecto, que incluyen a PUBLIC.
    if (select proacl is null from pg_proc where oid = v_fn)
        or exists (select 1 from pg_proc p, aclexplode(p.proacl) a where p.oid = v_fn and a.grantee = 0) then
        raise exception 'FALLO: PUBLIC puede ejecutar register_visit';
    end if;
    if has_function_privilege('anon', v_fn, 'execute') then
        raise exception 'FALLO: anon puede ejecutar register_visit';
    end if;
    if not has_function_privilege('authenticated', v_fn, 'execute') then
        raise exception 'FALLO: authenticated no puede ejecutar register_visit';
    end if;
    if has_table_privilege('authenticated', 'public.visits', 'insert')
        or has_table_privilege('authenticated', 'public.visits', 'update')
        or has_table_privilege('authenticated', 'public.visits', 'delete') then
        raise exception 'FALLO: authenticated puede escribir directamente en visits';
    end if;
    if not (select relrowsecurity from pg_class where oid = 'public.visits'::regclass) then
        raise exception 'FALLO: RLS desactivada en visits';
    end if;
    if has_function_privilege('anon', 'public.visit_in_dedup_window(timestamptz, timestamptz)', 'execute')
        or has_function_privilege('authenticated', 'public.visit_in_dedup_window(timestamptz, timestamptz)', 'execute') then
        raise exception 'FALLO: la funcion auxiliar es ejecutable por anon o authenticated';
    end if;
    -- Solo el propietario y authenticated; la auxiliar, solo el propietario.
    if exists (
        select 1 from pg_proc p, aclexplode(p.proacl) a
        where p.oid = v_fn and a.grantee <> p.proowner
        and pg_get_userbyid(a.grantee) <> 'authenticated'
    ) or exists (
        select 1 from pg_proc p, aclexplode(p.proacl) a
        where p.oid = 'public.visit_in_dedup_window(timestamptz, timestamptz)'::regprocedure
        and a.grantee <> p.proowner
    ) then
        raise exception 'FALLO: EXECUTE concedido a roles innecesarios';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role')
        and (has_function_privilege('service_role', v_fn, 'execute')
            or has_function_privilege('service_role', 'public.visit_in_dedup_window(timestamptz, timestamptz)', 'execute')) then
        raise exception 'FALLO: service_role conserva EXECUTE';
    end if;
    if to_regclass('public.idx_visits_dedup') is null then
        raise exception 'FALLO: falta idx_visits_dedup';
    end if;
    raise notice 'CORRECTO: SECURITY DEFINER, search_path, EXECUTE, RLS e indice';
end $$;


-- 2. Limite exacto de la ventana (misma funcion que usa register_visit)

do $$
declare
    t timestamptz := '2026-12-07 15:00:00+00';
begin
    if public.visit_in_dedup_window(t - interval '30 seconds', t) then
        raise exception 'FALLO: a los 30 s exactos debe permitirse un registro nuevo';
    end if;
    if not public.visit_in_dedup_window(t - interval '29.999999 seconds', t) then
        raise exception 'FALLO: 1 microsegundo antes de 30 s es duplicado';
    end if;
    if public.visit_in_dedup_window(t - interval '31 seconds', t) then
        raise exception 'FALLO: despues de 30 s no es duplicado';
    end if;
    if not public.visit_in_dedup_window(t, t) then
        raise exception 'FALLO: el mismo instante es duplicado';
    end if;
    raise notice 'CORRECTO: limite exacto de la ventana';
end $$;


-- 3. anon y sesiones no validas

set local role anon;
select set_config('request.jwt.claim.sub', '', true);
select public.test_expect_error(
    $q$select public.register_visit('10000000-0000-4000-8000-000000000001', 'qr')$q$, '42501');
select public.test_expect_error($q$select count(*) from public.visits$q$, '42501');

set local role authenticated;
select public.test_expect_error(
    $q$select public.register_visit('10000000-0000-4000-8000-000000000001', 'qr')$q$, '28000');

select set_config('request.jwt.claim.sub', 'c0000000-0000-4000-8000-00000000000c', true);
select public.test_expect_error(
    $q$select public.register_visit('10000000-0000-4000-8000-000000000001', 'qr')$q$, '42501');

-- Usuario sin perfil.
select set_config('request.jwt.claim.sub', 'e0000000-0000-4000-8000-00000000000e', true);
select public.test_expect_error(
    $q$select public.register_visit('10000000-0000-4000-8000-000000000001', 'qr')$q$, '42501');

do $$ begin raise notice 'CORRECTO: anon, sin sesion, inactivo y sin perfil rechazados'; end $$;


-- 4. Metodos e instalaciones (usuario A)

select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-00000000000a', true);

select public.test_expect_error(
    $q$select public.register_visit('10000000-0000-4000-8000-000000000001', 'nfc')$q$, '22023');
select public.test_expect_error(
    $q$select public.register_visit('10000000-0000-4000-8000-000000000001', 'QR')$q$, '22023');
select public.test_expect_error(
    $q$select public.register_visit('10000000-0000-4000-8000-000000000001', null)$q$, '22023');
select public.test_expect_error(
    $q$select public.register_visit('30000000-0000-4000-8000-000000000003', 'qr')$q$, 'P0002');
select public.test_expect_error(
    $q$select public.register_visit('99999999-0000-4000-8000-000000000009', 'qr')$q$, 'P0002');
select public.test_expect_error(
    $q$select public.register_visit(null, 'qr')$q$, 'P0002');

do $$ begin raise notice 'CORRECTO: metodo invalido e instalacion inactiva o inexistente'; end $$;


-- 5. No se puede elegir usuario ni fecha, ni eludir el RPC

select public.test_expect_error(
    $q$select public.register_visit(p_place_id => '10000000-0000-4000-8000-000000000001',
        p_method => 'qr', p_user_id => 'b0000000-0000-4000-8000-00000000000b')$q$, '42883');
select public.test_expect_error(
    $q$select public.register_visit(p_place_id => '10000000-0000-4000-8000-000000000001',
        p_method => 'qr', p_visited_at => now() - interval '1 day')$q$, '42883');
select public.test_expect_error(
    $q$insert into public.visits (user_id, place_id, method)
       values (auth.uid(), '10000000-0000-4000-8000-000000000001', 'qr')$q$, '42501');
select public.test_expect_error(
    $q$insert into public.visits (user_id, place_id, method)
       values ('b0000000-0000-4000-8000-00000000000b', '10000000-0000-4000-8000-000000000001', 'qr')$q$, '42501');
select public.test_expect_error($q$update public.visits set visited_at = now()$q$, '42501');
select public.test_expect_error($q$delete from public.visits$q$, '42501');

do $$ begin raise notice 'CORRECTO: sin usuario ni fecha elegibles y sin escritura directa'; end $$;


-- 6. Registro, duplicado e independencia

do $$
declare
    r jsonb;
    r2 jsonb;
    v public.visits;
begin
    r := public.register_visit('10000000-0000-4000-8000-000000000001', 'qr');
    if r ->> 'status' <> 'registered' then
        raise exception 'FALLO: primer registro: %', r;
    end if;

    select * into v from public.visits where id = (r ->> 'visit_id')::uuid;
    if v.id is null then raise exception 'FALLO: A no lee su propia visita'; end if;
    if v.user_id <> auth.uid() then raise exception 'FALLO: usuario distinto de auth.uid()'; end if;
    if v.method <> 'qr' then raise exception 'FALLO: metodo'; end if;
    if v.visited_at <> (r ->> 'visited_at')::timestamptz then raise exception 'FALLO: visited_at devuelto'; end if;
    if v.visited_at < now() or v.visited_at > clock_timestamp() then
        raise exception 'FALLO: visited_at no viene del reloj del servidor';
    end if;

    r2 := public.register_visit('10000000-0000-4000-8000-000000000001', 'qr');
    if r2 ->> 'status' <> 'duplicate' or r2 ->> 'visit_id' <> r ->> 'visit_id'
        or r2 ->> 'visited_at' <> r ->> 'visited_at' then
        raise exception 'FALLO: duplicado dentro de 30 s: %', r2;
    end if;

    if public.register_visit('10000000-0000-4000-8000-000000000001', 'map') ->> 'status' <> 'registered' then
        raise exception 'FALLO: otro metodo debe registrar';
    end if;
    if public.register_visit('20000000-0000-4000-8000-000000000002', 'qr') ->> 'status' <> 'registered' then
        raise exception 'FALLO: otra instalacion debe registrar';
    end if;
    if (select count(*) from public.visits) <> 3 then
        raise exception 'FALLO: A deberia tener 3 visitas';
    end if;
    raise notice 'CORRECTO: registro, duplicado e independencia de lugar y metodo';
end $$;

select set_config('request.jwt.claim.sub', 'b0000000-0000-4000-8000-00000000000b', true);

do $$
begin
    if public.register_visit('10000000-0000-4000-8000-000000000001', 'qr') ->> 'status' <> 'registered' then
        raise exception 'FALLO: otro usuario debe registrar';
    end if;
    if exists (select 1 from public.visits where user_id <> auth.uid()) then
        raise exception 'FALLO: B lee visitas ajenas';
    end if;
    if (select count(*) from public.visits) <> 1 then
        raise exception 'FALLO: B deberia ver solo su visita';
    end if;
    raise notice 'CORRECTO: independencia entre usuarios y RLS de historial ajeno';
end $$;


-- 7. Ventana con el reloj real: despues de 30 s, 29.9 s y 30 s

reset role;
update public.visits set visited_at = visited_at - interval '31 seconds'
where user_id = 'a0000000-0000-4000-8000-00000000000a'
and place_id = '10000000-0000-4000-8000-000000000001' and method = 'qr';

select set_config('request.jwt.claim.sub', 'a0000000-0000-4000-8000-00000000000a', true);
set local role authenticated;

do $$
declare
    r jsonb;
begin
    r := public.register_visit('10000000-0000-4000-8000-000000000001', 'qr');
    if r ->> 'status' <> 'registered' then
        raise exception 'FALLO: pasados 30 s debe registrar: %', r;
    end if;
    raise notice 'CORRECTO: nuevo registro pasados 30 s';
end $$;

-- La visita mas reciente se mueve a 29.9 s y luego a 30 s antes de la llamada.
reset role;
update public.visits set visited_at = clock_timestamp() - interval '29.9 seconds'
where id = (select id from public.visits
            where user_id = 'a0000000-0000-4000-8000-00000000000a'
            and place_id = '10000000-0000-4000-8000-000000000001' and method = 'qr'
            order by visited_at desc limit 1);
set local role authenticated;

do $$
begin
    if public.register_visit('10000000-0000-4000-8000-000000000001', 'qr') ->> 'status' <> 'duplicate' then
        raise exception 'FALLO: a 29.9 s debe ser duplicado';
    end if;
end $$;

reset role;
update public.visits set visited_at = clock_timestamp() - interval '30 seconds'
where id = (select id from public.visits
            where user_id = 'a0000000-0000-4000-8000-00000000000a'
            and place_id = '10000000-0000-4000-8000-000000000001' and method = 'qr'
            order by visited_at desc limit 1);
set local role authenticated;

do $$
begin
    if public.register_visit('10000000-0000-4000-8000-000000000001', 'qr') ->> 'status' <> 'registered' then
        raise exception 'FALLO: con 30 s cumplidos debe registrar';
    end if;
    raise notice 'CORRECTO: 29.9 s duplica y 30 s registra con el reloj del servidor';
end $$;


-- 8. search_path del invocador: una tabla temporal "visits" no se usa

reset role;
select set_config('request.jwt.claim.sub', 'b0000000-0000-4000-8000-00000000000b', true);
set local role authenticated;
create temp table visits (id uuid, user_id uuid, place_id uuid, method text, visited_at timestamptz);
set local search_path = pg_temp, public;

do $$
declare
    r jsonb;
begin
    r := public.register_visit('20000000-0000-4000-8000-000000000002', 'qr');
    if r ->> 'status' <> 'registered' then
        raise exception 'FALLO: registro con search_path alterado: %', r;
    end if;
    if exists (select 1 from pg_temp.visits) then
        raise exception 'FALLO: register_visit escribio en la tabla temporal del invocador';
    end if;
    if not exists (select 1 from public.visits where id = (r ->> 'visit_id')::uuid) then
        raise exception 'FALLO: la visita no esta en public.visits';
    end if;
    raise notice 'CORRECTO: el search_path del invocador no altera register_visit';
end $$;

reset search_path;


-- 9. Inactivo y administrador (politica visits_select)

reset role;
insert into public.visits (user_id, place_id, method)
values ('c0000000-0000-4000-8000-00000000000c', '10000000-0000-4000-8000-000000000001', 'qr');

select set_config('request.jwt.claim.sub', 'c0000000-0000-4000-8000-00000000000c', true);
set local role authenticated;

do $$
begin
    if exists (select 1 from public.visits) then
        raise exception 'FALLO: un usuario inactivo lee visitas';
    end if;
    raise notice 'CORRECTO: un usuario inactivo no lee ni su historial';
end $$;

select set_config('request.jwt.claim.sub', 'd0000000-0000-4000-8000-00000000000d', true);

do $$
begin
    if not exists (select 1 from public.visits where user_id = 'a0000000-0000-4000-8000-00000000000a')
        or not exists (select 1 from public.visits where user_id = 'b0000000-0000-4000-8000-00000000000b') then
        raise exception 'FALLO: el administrador debe leer todas las visitas';
    end if;
    if public.register_visit('20000000-0000-4000-8000-000000000002', 'ar') ->> 'status' <> 'registered' then
        raise exception 'FALLO: un administrador activo tambien registra';
    end if;
    raise notice 'CORRECTO: el administrador lee todas las visitas';
end $$;

rollback;
