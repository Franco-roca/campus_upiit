-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Descripcion: Politicas de almacenamiento

begin;

-- Eliminar versiones anteriores de nuestras politicas

drop policy if exists "campus_storage_select" on storage.objects;
drop policy if exists "campus_storage_insert" on storage.objects;
drop policy if exists "campus_storage_update" on storage.objects;
drop policy if exists "campus_storage_delete" on storage.objects;

-- Permitir consultar archivos a usuarios activos

create policy "campus_storage_select"
on storage.objects
for select
to authenticated
using (
    bucket_id in ('place-images', 'place-models')
    and public.is_active_user()
);

-- Permitir subir archivos a administradores

create policy "campus_storage_insert"
on storage.objects
for insert
to authenticated
with check (
    bucket_id in ('place-images', 'place-models')
    and public.is_admin()
);

-- Permitir modificar archivos a administradores

create policy "campus_storage_update"
on storage.objects
for update
to authenticated
using (
    bucket_id in ('place-images', 'place-models')
    and public.is_admin()
)
with check (
    bucket_id in ('place-images', 'place-models')
    and public.is_admin()
);

-- Permitir eliminar archivos a administradores

create policy "campus_storage_delete"
on storage.objects
for delete
to authenticated
using (
    bucket_id in ('place-images', 'place-models')
    and public.is_admin()
);

commit;

-- Verificar las politicas creadas

select policyname, cmd, roles
from pg_policies
where schemaname = 'storage'
and tablename = 'objects'
and policyname like 'campus_storage_%'
order by policyname;