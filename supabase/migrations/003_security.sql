-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Archivo: 003_security.sql
-- Descripcion: Politicas de seguridad y permisos

begin;

-- 1. Funcion para verificar si un usuario esta activo

create or replace function public.is_active_user()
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
        and active = true
    );
$$;

revoke execute on function public.is_active_user()
from public, anon, authenticated;

grant execute on function public.is_active_user()
to authenticated;


-- 2. Permisos generales de las tablas

revoke all privileges on table
    public.profiles,
    public.places,
    public.favorites,
    public.visits,
    public.events
from public, anon, authenticated;

grant select on public.profiles to authenticated;
grant update (name) on public.profiles to authenticated;

grant select, insert, update, delete
on public.places to authenticated;

grant select, insert, delete
on public.favorites to authenticated;

grant select
on public.visits to authenticated;

grant select, insert, update, delete
on public.events to authenticated;


-- 3. Politicas de perfiles

-- Cada usuario puede consultar su propio perfil
-- Los administradores pueden consultar todos

create policy "profiles_select"
on public.profiles
for select
to authenticated
using (
    id = auth.uid()
    or public.is_admin()
);

-- Los usuarios activos pueden modificar su nombre

create policy "profiles_update_own"
on public.profiles
for update
to authenticated
using (
    id = auth.uid()
    and public.is_active_user()
)
with check (
    id = auth.uid()
    and public.is_active_user()
);


-- 4. Politicas de lugares

-- Los visitantes pueden consultar lugares activos

create policy "places_select"
on public.places
for select
to authenticated
using (
    public.is_active_user()
    and (active = true or public.is_admin())
);

-- Solo los administradores pueden crear lugares

create policy "places_insert"
on public.places
for insert
to authenticated
with check (public.is_admin());

-- Solo los administradores pueden modificar lugares

create policy "places_update"
on public.places
for update
to authenticated
using (public.is_admin())
with check (public.is_admin());

-- Solo los administradores pueden eliminar lugares

create policy "places_delete"
on public.places
for delete
to authenticated
using (public.is_admin());


-- 5. Politicas de favoritos

-- Cada usuario puede consultar sus favoritos

create policy "favorites_select"
on public.favorites
for select
to authenticated
using (
    user_id = auth.uid()
    and public.is_active_user()
);

-- Cada usuario puede agregar lugares activos
-- a su lista de favoritos

create policy "favorites_insert"
on public.favorites
for insert
to authenticated
with check (
    user_id = auth.uid()
    and public.is_active_user()
    and exists (
        select 1
        from public.places
        where id = place_id
        and active = true
    )
);

-- Cada usuario puede eliminar sus favoritos

create policy "favorites_delete"
on public.favorites
for delete
to authenticated
using (
    user_id = auth.uid()
    and public.is_active_user()
);


-- 6. Politicas del historial de visitas

-- Los usuarios pueden consultar su historial
-- Los administradores pueden consultar todas las visitas

create policy "visits_select"
on public.visits
for select
to authenticated
using (
    public.is_active_user()
    and (
        user_id = auth.uid()
        or public.is_admin()
    )
);


-- 7. Politicas de eventos

-- Los visitantes pueden consultar eventos activos

create policy "events_select"
on public.events
for select
to authenticated
using (
    public.is_active_user()
    and (active = true or public.is_admin())
);

-- Solo los administradores pueden crear eventos

create policy "events_insert"
on public.events
for insert
to authenticated
with check (public.is_admin());

-- Solo los administradores pueden modificar eventos

create policy "events_update"
on public.events
for update
to authenticated
using (public.is_admin())
with check (public.is_admin());

-- Solo los administradores pueden eliminar eventos

create policy "events_delete"
on public.events
for delete
to authenticated
using (public.is_admin());

commit;