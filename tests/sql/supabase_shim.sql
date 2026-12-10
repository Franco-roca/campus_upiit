-- ============================================================================
-- SOLO PRUEBAS en un PostgreSQL vacio y desechable (no Supabase).
-- Reproduce lo minimo de Supabase que usan 001, 002 y 003: roles anon y
-- authenticated, auth.users y auth.uid(). En Supabase (local o remoto) NO se
-- ejecuta: esos objetos ya existen.
-- ============================================================================

do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'anon') then
        create role anon nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'authenticated') then
        create role authenticated nologin;
    end if;
end $$;

create schema if not exists auth;

create table if not exists auth.users (
    id uuid primary key,
    email text,
    raw_user_meta_data jsonb not null default '{}'::jsonb
);

-- Igual que Supabase: el sujeto del JWT de la peticion.
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
    select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid;
$$;

grant usage on schema auth, public to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
