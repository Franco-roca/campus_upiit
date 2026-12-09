-- ============================================================================
-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 3: Estadisticas administrativas de visitas
-- Archivo: 011_admin_visit_stats.sql (CANDIDATA)
-- Estado: NO APLICAR en remoto. Numeracion pendiente de coordinacion con
--         Sprint 1 (igual que la candidata 010, de la que no depende).
-- Depende de: 001_schema.sql, 002_auth.sql (is_admin), 003_security.sql (RLS),
--             006_places_location.sql (zone).
--
-- admin_visit_stats(p_from date, p_to date) returns jsonb
--   Periodo: dias de calendario de America/Mexico_City, semiabierto
--   [p_from, p_to). p_to es el dia SIGUIENTE al ultimo incluido. Los limites
--   se convierten a timestamptz como medianoche local (correcto con cualquier
--   cambio de horario historico de la zona).
--   1 <= p_to - p_from <= 366 dias.
--
-- Errores (SQLSTATE):
--   28000 sin sesion
--   42501 no es administrador activo (visitante, inactivo o sin perfil);
--         anon ni siquiera tiene EXECUTE (42501 de PostgreSQL)
--   22004 p_from o p_to nulos
--   22023 rango vacio o invertido (p_to <= p_from)
--   54000 rango mayor de 366 dias
--
-- Resultado (todas las cifras del mismo instante: una sola sentencia):
-- {
--   "from": "2026-11-08", "to": "2026-12-08", "timezone": "America/Mexico_City",
--   "total_visits": 0, "unique_visitors": 0,
--   "by_method": {"qr": 0, "map": 0, "ar": 0},
--   "by_zone":  [{"zone": "exterior" | null, "visits": 0}],          -- desc
--   "by_place": [{"place_id", "name", "zone", "active", "visits"}],    -- desc, todas con visitas
--   "top_places": primeros 10 de by_place,
--   "by_day":   [{"date": "YYYY-MM-DD", "visits": 0}],                 -- cada dia, con ceros
--   "unvisited_active_places": [{"place_id", "name", "zone"}],        -- activas sin visitas EN EL PERIODO
--   "inactive_place_visits": 0                                         -- visitas del periodo a lugares hoy inactivos
-- }
-- Las visitas a instalaciones hoy inactivas SI cuentan en todos los totales
-- (by_place las marca con "active": false). Las instalaciones con visitas no
-- se pueden borrar (visits.place_id ... on delete restrict).
-- No devuelve correos, nombres ni ids de usuarios: solo conteos.
-- ============================================================================

begin;

-- SECURITY DEFINER, justificado por medicion (Supabase local, 50,000 visitas):
-- como INVOKER, la politica visits_select evalua is_active_user() e is_admin()
-- en CADA fila (366 dias: 431 ms; 30 dias: 37 ms); como DEFINER, 34 ms y 4 ms.
-- La seguridad es equivalente: para un administrador, RLS se reduce al mismo
-- predicado (usuario activo y administrador) que esta funcion comprueba una vez
-- al inicio, y solo devuelve conteos agregados. RLS no se toca para nada mas.
create or replace function public.admin_visit_stats(
    p_from date,
    p_to date
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
    v_tz constant text := 'America/Mexico_City';
    v_start timestamptz;
    v_end timestamptz;
begin
    if auth.uid() is null then
        raise exception 'Se requiere una sesion autenticada'
            using errcode = '28000';
    end if;

    if not public.is_admin() then
        raise exception 'Se requiere un administrador activo'
            using errcode = '42501';
    end if;

    if p_from is null or p_to is null then
        raise exception 'El periodo requiere fecha inicial y final'
            using errcode = '22004';
    end if;

    if p_to <= p_from then
        raise exception 'El periodo esta vacio o invertido'
            using errcode = '22023';
    end if;

    if p_to - p_from > 366 then
        raise exception 'El periodo no puede superar 366 dias'
            using errcode = '54000';
    end if;

    v_start := p_from::timestamp at time zone v_tz;
    v_end := p_to::timestamp at time zone v_tz;

    return (
        with periodo as (
            select v.user_id, v.place_id, v.method,
                   (v.visited_at at time zone v_tz)::date as dia
            from public.visits v
            where v.visited_at >= v_start
            and v.visited_at < v_end
        ),
        por_lugar as (
            select p.id, p.name, p.zone, p.active, count(*)::int as visits
            from periodo
            join public.places p on p.id = periodo.place_id
            group by p.id
        ),
        por_dia as (
            select d::date as dia, count(periodo.dia)::int as visits
            from pg_catalog.generate_series(p_from, p_to - 1, interval '1 day') d
            left join periodo on periodo.dia = d::date
            group by d
        )
        select pg_catalog.jsonb_build_object(
            'from', p_from,
            'to', p_to,
            'timezone', v_tz,
            'total_visits', (select count(*) from periodo),
            'unique_visitors', (select count(distinct user_id) from periodo),
            'by_method', (
                select pg_catalog.jsonb_object_agg(m.method, coalesce(c.visits, 0))
                from (values ('qr'), ('map'), ('ar')) m(method)
                left join (
                    select method, count(*)::int as visits from periodo group by method
                ) c on c.method = m.method
            ),
            'by_zone', coalesce((
                select pg_catalog.jsonb_agg(
                    pg_catalog.jsonb_build_object('zone', zone, 'visits', visits)
                    order by visits desc, zone nulls last
                )
                from (select zone, sum(visits)::int as visits from por_lugar group by zone) z
            ), '[]'::jsonb),
            'by_place', coalesce((
                select pg_catalog.jsonb_agg(
                    pg_catalog.jsonb_build_object(
                        'place_id', id, 'name', name, 'zone', zone,
                        'active', active, 'visits', visits
                    )
                    order by visits desc, name, id
                )
                from por_lugar
            ), '[]'::jsonb),
            'top_places', coalesce((
                select pg_catalog.jsonb_agg(
                    pg_catalog.jsonb_build_object(
                        'place_id', id, 'name', name, 'zone', zone,
                        'active', active, 'visits', visits
                    )
                    order by visits desc, name, id
                )
                from (select * from por_lugar order by visits desc, name, id limit 10) t
            ), '[]'::jsonb),
            'by_day', (
                select pg_catalog.jsonb_agg(
                    pg_catalog.jsonb_build_object('date', dia, 'visits', visits)
                    order by dia
                )
                from por_dia
            ),
            'unvisited_active_places', coalesce((
                select pg_catalog.jsonb_agg(
                    pg_catalog.jsonb_build_object('place_id', p.id, 'name', p.name, 'zone', p.zone)
                    order by p.name, p.id
                )
                from public.places p
                where p.active
                and not exists (select 1 from por_lugar pl where pl.id = p.id)
            ), '[]'::jsonb),
            'inactive_place_visits', coalesce(
                (select sum(visits)::int from por_lugar where not active), 0
            )
        )
    );
end;
$$;

revoke execute on function public.admin_visit_stats(date, date)
from public, anon, authenticated;

do $$
begin
    if exists (select 1 from pg_catalog.pg_roles where rolname = 'service_role') then
        revoke execute on function public.admin_visit_stats(date, date) from service_role;
    end if;
end $$;

grant execute on function public.admin_visit_stats(date, date)
to authenticated;

commit;
