-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1 V2: Limpieza de usuarios temporales
-- Ejecutar exclusivamente en PostgreSQL local.

\set ON_ERROR_STOP on

begin;

select set_config(
    'campus.test_email',
    :'correo_temporal',
    true
);

do $$
declare
    correo text;
    identificador uuid;
begin
    correo := current_setting('campus.test_email');

    if correo !~
        '^test-(usuarios|recuperacion|rpc)-[a-f0-9]{32}@campus[.]test$'
    then
        raise exception 'Correo temporal no autorizado';
    end if;

    select id into identificador
    from auth.users
    where email = correo;

    if identificador is null then
        raise notice 'La cuenta temporal no existe';
        return;
    end if;

    delete from auth.users
    where id = identificador
      and email = correo;

    if exists (
        select 1 from auth.users
        where id = identificador
    ) then
        raise exception 'FALLO: usuario no eliminado';
    end if;

    if exists (
        select 1 from public.profiles
        where id = identificador
    ) then
        raise exception 'FALLO: perfil no eliminado';
    end if;

    if exists (
        select 1 from public.favorites
        where user_id = identificador
    ) then
        raise exception 'FALLO: favoritos no eliminados';
    end if;

    if exists (
        select 1 from public.visits
        where user_id = identificador
    ) then
        raise exception 'FALLO: visitas no eliminadas';
    end if;

    raise notice 'CORRECTO: cuenta temporal eliminada';
end $$;

commit;
