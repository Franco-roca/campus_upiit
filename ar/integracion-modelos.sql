-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 4: Integracion de modelos tridimensionales
-- Responsable: Diego
--
-- Requisito: los cinco archivos GLB deben existir en Storage.
-- Bucket: place-models
-- Carpeta: campus

begin;

update public.places as p
set model_url =
    'https://btpmaqbumidsjkdbvyko.supabase.co/storage/v1/object/public/place-models/campus/'
    || m.archivo

from (
    values
        ('lab-computo-1', 'computadora.glb'),
        ('lab-computo-2', 'computadora.glb'),
        ('lab-computo-3', 'computadora.glb'),
        ('lab-electronica', 'osciloscopio.glb'),
        ('lab-biologia', 'microscopio-v2.glb'),
        ('lab-fisica', 'pendulo.glb'),
        ('salones', 'escritorio.glb'),
        ('salones-fondo', 'escritorio.glb')
) as m(qr, archivo)

where p.qr_code = m.qr
and p.active = true
and p.model_url is null;

commit;

-- Verificacion de los lugares asociados

select
    name,
    qr_code,
    model_url
from public.places
where active = true
and model_url is not null
order by name;

-- Verificacion general del catalogo

select
    count(*) as total_lugares,
    count(*) filter (where active = true) as lugares_activos,
    count(*) filter (
        where active = true and model_url is not null
    ) as lugares_con_modelo,
    count(distinct model_url) filter (
        where active = true
    ) as modelos_unicos,
    count(*) filter (
        where active = true and model_url is null
    ) as lugares_sin_modelo
from public.places;
