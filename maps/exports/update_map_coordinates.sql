-- Proyecto: Guía interactiva del campus UPIIT · Sprint 3 (mapas)
-- Archivo generado por el editor de coordenadas (maps/) el 2026-12-07T15:23:24.904Z
-- Actualiza EXCLUSIVAMENTE map_x y map_y de los 21 lugares existentes, identificados por qr_code.
-- No inserta lugares ni modifica otros campos (el trigger handle_updated_at de places
-- actualizará updated_at automáticamente). Todo ocurre en una transacción: cualquier
-- validación fallida aborta la operación completa.
-- REVISAR ANTES DE EJECUTAR. No ejecutar contra Supabase sin coordinación con Sprint 1.
-- Sistemas de coordenadas: planta_baja viewBox 0 0 640 740 (v1); planta_alta viewBox 0 0 640 780 (v1); exterior viewBox 0 0 1000 560 (v1); patio_maniobras viewBox 0 0 1000 320 (v1)

begin;

create temporary table tmp_map_coordinates (
    qr_code text primary key,
    zone text not null,
    floor integer,
    map_x double precision not null,
    map_y double precision not null
) on commit drop;

insert into tmp_map_coordinates (qr_code, zone, floor, map_x, map_y)
values
    ('estacionamiento', 'exterior', null::integer, 0.716505, 0.700821),
    ('entrada-principal', 'exterior', null::integer, 0.400000, 0.594487),
    ('patio-principal', 'exterior', null::integer, 0.484142, 0.410714),
    ('entrada-edificio', 'edificio_principal', 0, 0.635478, 0.926296),
    ('lobby', 'edificio_principal', 0, 0.429451, 0.853942),
    ('lab-electronica', 'edificio_principal', 0, 0.574295, 0.661717),
    ('lab-fisica', 'edificio_principal', 0, 0.574295, 0.526728),
    ('lab-quimica', 'edificio_principal', 0, 0.700408, 0.470572),
    ('lab-biologia', 'edificio_principal', 0, 0.704154, 0.640119),
    ('banos-pb', 'edificio_principal', 0, 0.701657, 0.293466),
    ('ventanillas', 'edificio_principal', 1, 0.498026, 0.579644),
    ('lab-computo-1', 'edificio_principal', 1, 0.576994, 0.336663),
    ('lab-computo-2', 'edificio_principal', 1, 0.573046, 0.223272),
    ('lab-computo-3', 'edificio_principal', 1, 0.174254, 0.195194),
    ('sala-maestros', 'edificio_principal', 1, 0.174254, 0.371220),
    ('banos-pa', 'edificio_principal', 1, 0.700712, 0.342063),
    ('banos-patio-maniobras', 'patio_maniobras', null::integer, 0.923625, 0.495449),
    ('patio-maniobras', 'patio_maniobras', null::integer, 0.801942, 0.305320),
    ('pasillo', 'patio_maniobras', null::integer, 0.660194, 0.612763),
    ('salones', 'patio_maniobras', null::integer, 0.566343, 0.337682),
    ('salones-fondo', 'patio_maniobras', null::integer, 0.256958, 0.329591);

do $$
declare
    v_total integer;
    v_existentes integer;
    v_actualizados integer;
begin
    select count(*) into v_total from tmp_map_coordinates;
    if v_total <> 21 then
        raise exception 'Se esperaban 21 coordenadas y hay %', v_total;
    end if;

    if exists (
        select 1 from tmp_map_coordinates
        where map_x is null or map_y is null
           or map_x < 0 or map_x > 1 or map_y < 0 or map_y > 1
    ) then
        raise exception 'Hay coordenadas faltantes o fuera del rango [0, 1]';
    end if;

    select count(*) into v_existentes
    from public.places p
    join tmp_map_coordinates c on c.qr_code = p.qr_code
    where p.zone = c.zone and p.floor is not distinct from c.floor;
    if v_existentes <> 21 then
        raise exception 'Solo % de los 21 lugares esperados existen con su zone/floor; no se aplica ningún cambio', v_existentes;
    end if;

    update public.places p
    set map_x = c.map_x,
        map_y = c.map_y
    from tmp_map_coordinates c
    where p.qr_code = c.qr_code;

    get diagnostics v_actualizados = row_count;
    if v_actualizados <> 21 then
        raise exception 'Se actualizaron % filas en lugar de 21; se revierte la transacción', v_actualizados;
    end if;
end $$;

commit;
