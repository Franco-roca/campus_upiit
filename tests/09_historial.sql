-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1 V2: Privacidad del historial local
-- Responsable: Joel
-- Ejecutar exclusivamente en PostgreSQL local.

\set ON_ERROR_STOP on

begin;

-- Obtener los identificadores de las cuentas ficticias.

select set_config(
    'campus.test_visitor',
    (
        select p.id::text
        from public.profiles p
        join auth.users u on u.id = p.id
        where u.email = 'integracion-visitante@campus.test'
        and p.role = 'visitor'
        and p.active = true
    ),
    true
);

select set_config(
    'campus.test_admin',
    (
        select p.id::text
        from public.profiles p
        join auth.users u on u.id = p.id
        where u.email = 'integracion-admin@campus.test'
        and p.role = 'admin'
        and p.active = true
    ),
    true
);

do $$
begin
    if nullif(current_setting('campus.test_visitor', true), '') is null
       or nullif(current_setting('campus.test_admin', true), '') is null
    then
        raise exception 'Faltan los usuarios ficticios';
    end if;
end $$;

-- Crear visitas temporales.

insert into public.visits (user_id, place_id, method)
values
(
    current_setting('campus.test_visitor')::uuid,
    (select id from public.places
     where qr_code = 'estacionamiento'),
    'qr'
),
(
    current_setting('campus.test_admin')::uuid,
    (select id from public.places
     where qr_code = 'estacionamiento'),
    'map'
);

set local role authenticated;

-- Sesion del visitante.

select set_config(
    'request.jwt.claim.sub',
    current_setting('campus.test_visitor'),
    true
);

do $$
begin
    if not exists (
        select 1 from public.visits
        where user_id = auth.uid()
    ) then
        raise exception 'FALLO: historial propio';
    end if;

    if exists (
        select 1 from public.visits
        where user_id <> auth.uid()
    ) then
        raise exception 'FALLO: privacidad del historial';
    end if;

    raise notice 'CORRECTO: visitante consulta solo sus visitas';
end $$;

-- Sesion del administrador.

select set_config(
    'request.jwt.claim.sub',
    current_setting('campus.test_admin'),
    true
);

do $$
begin
    if not exists (
        select 1 from public.visits
        where user_id =
            current_setting('campus.test_visitor')::uuid
    ) then
        raise exception 'FALLO: acceso administrativo';
    end if;

    if not exists (
        select 1 from public.visits
        where user_id = auth.uid()
    ) then
        raise exception 'FALLO: historial administrativo';
    end if;

    raise notice 'CORRECTO: administrador consulta ambas visitas';
end $$;

reset role;

rollback;

select 'Pruebas de historial completadas' as resultado;
