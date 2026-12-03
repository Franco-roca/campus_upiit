-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Prueba de privacidad del historial
-- Responsable: Joel

begin;

insert into public.visits (user_id, place_id, method)
values
(
    '1658127a-d581-43e3-a488-0c623ededca1',
    (select id from public.places
     where qr_code = 'estacionamiento'),
    'qr'
),
(
    '8fa27768-ad88-4cc9-bfd9-938d3646a1a2',
    (select id from public.places
     where qr_code = 'estacionamiento'),
    'map'
);

set local role authenticated;

-- Sesion del visitante

select set_config(
    'request.jwt.claim.sub',
    '1658127a-d581-43e3-a488-0c623ededca1',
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

-- Sesion del administrador

select set_config(
    'request.jwt.claim.sub',
    '8fa27768-ad88-4cc9-bfd9-938d3646a1a2',
    true
);

do $$
begin
    if not exists (
        select 1 from public.visits
        where user_id =
        '1658127a-d581-43e3-a488-0c623ededca1'
    ) then
        raise exception 'FALLO: acceso administrativo';
    end if;

    if not exists (
        select 1 from public.visits
        where user_id = auth.uid()
    ) then
        raise exception 'FALLO: historial del administrador';
    end if;

    raise notice 'CORRECTO: administrador consulta ambas visitas';
end $$;

reset role;

rollback;

select 'Pruebas de historial completadas' as resultado;