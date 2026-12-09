-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1 V2: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Descripcion: Aprovisionamiento reproducible de Storage.
-- Conserva las politicas definidas en 004_storage.sql.
-- Configuracion original, pendiente de confirmacion con Sprint 4.

begin;

-- Bucket para imagenes de las instalaciones.

insert into storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
values (
    'place-images',
    'place-images',
    true,
    5242880,
    array[
        'image/jpeg',
        'image/png',
        'image/webp'
    ]::text[]
)
on conflict (id) do update
set
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Bucket para modelos tridimensionales.

insert into storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
values (
    'place-models',
    'place-models',
    true,
    20971520,
    array[
        'model/gltf-binary',
        'application/octet-stream'
    ]::text[]
)
on conflict (id) do update
set
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

commit;

-- Verificacion de la configuracion.

select
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
from storage.buckets
where id in ('place-images', 'place-models')
order by id;
