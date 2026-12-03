-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Archivo: 002_auth.sql
-- Descripcion: Automatizacion de perfiles y roles

begin;

-- 1. Funcion para crear el perfil de un nuevo usuario

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
    insert into public.profiles (
        id,
        name,
        role,
        active
    )
    values (
        new.id,
        coalesce(
            nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
            'Usuario'
        ),
        'visitor',
        true
    );

    return new;
end;
$$;


-- 2. Trigger para ejecutar la funcion al registrar un usuario

create trigger on_auth_user_created
after insert on auth.users
for each row
execute function public.handle_new_user();


-- 3. Funcion para verificar si un usuario es administrador

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select exists (
        select 1
        from public.profiles
        where id = auth.uid()
        and role = 'admin'
        and active = true
    );
$$;


-- 4. Funcion para actualizar la fecha de modificacion

create or replace function public.handle_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;


-- 5. Trigger para actualizar automaticamente los lugares

create trigger on_place_updated
before update on public.places
for each row
execute function public.handle_updated_at();


-- 6. Restringir la ejecucion directa de las funciones

revoke execute on function public.handle_new_user()
from public, anon, authenticated;

revoke execute on function public.is_admin()
from public, anon, authenticated;

grant execute on function public.is_admin()
to authenticated;

commit;