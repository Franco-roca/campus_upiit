-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Archivo: 006_places_location.sql
-- Descripcion: Clasificacion de lugares por ubicacion

begin;

-- Agregar campos de ubicacion

alter table public.places
add column zone text,
add column building text,
add column floor integer;

-- Validar las zonas del campus

alter table public.places
add constraint places_zone_check
check (
    zone in (
        'exterior',
        'edificio_principal',
        'patio_maniobras'
    )
);

-- Validar las plantas del edificio

alter table public.places
add constraint places_floor_check
check (floor in (0, 1));

-- Indices para consultas por ubicacion

create index idx_places_zone
on public.places(zone);

create index idx_places_building_floor
on public.places(building, floor);

commit;