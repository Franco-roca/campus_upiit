-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Archivo: 005_realtime.sql
-- Descripcion: Sincronizacion en tiempo real

begin;

-- 1. Habilitar Realtime para lugares

do $$
begin
    if not exists (
        select 1
        from pg_publication_tables
        where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'places'
    ) then
        alter publication supabase_realtime
        add table public.places;
    end if;
end;
$$;


-- 2. Habilitar Realtime para eventos

do $$
begin
    if not exists (
        select 1
        from pg_publication_tables
        where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'events'
    ) then
        alter publication supabase_realtime
        add table public.events;
    end if;
end;
$$;

commit;


-- 3. Verificar las tablas habilitadas

select
    pubname,
    schemaname,
    tablename
from pg_publication_tables
where pubname = 'supabase_realtime'
and schemaname = 'public'
order by tablename;