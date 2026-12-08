-- ============================================================================
-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 3: Registro seguro de visitas
-- Archivo: 010_visit_registration.sql (CANDIDATA)
-- Estado: NO APLICAR. Numeracion pendiente de coordinacion con Sprint 1.
--         Vive en supabase/candidates/ para que ninguna herramienta de
--         migraciones la ejecute por accidente.
-- Depende de: 001_schema.sql, 002_auth.sql, 003_security.sql.
-- Descripcion: register_visit(p_place_id uuid, p_method text) returns jsonb.
--   - Usuario: solo auth.uid(). Sin parametros de usuario ni de fecha.
--   - visited_at: reloj de PostgreSQL tomado DESPUES del bloqueo.
--   - Deduplicacion: 30 s por (usuario, lugar, metodo); a los 30 s exactos ya
--     se registra otra visita.
--   - Una lectura QR registra una interaccion con el lugar; no demuestra
--     presencia fisica.
-- ============================================================================

begin;

-- 1. Indice de la consulta de deduplicacion (los indices de 001 son de una
--    sola columna y no cubren usuario + lugar + metodo + fecha).

create index if not exists idx_visits_dedup
    on public.visits (user_id, place_id, method, visited_at desc);


-- 2. Ventana de deduplicacion: una sola definicion, usada por register_visit
--    y verificable en el limite exacto sin esperar 30 s reales.

create or replace function public.visit_in_dedup_window(
    p_previous timestamptz,
    p_reference timestamptz
)
returns boolean
language sql
immutable
set search_path = ''
as $$
    select p_previous > p_reference - interval '30 seconds';
$$;

-- service_role tambien: Supabase se lo concede por defecto y no lo necesita.
do $$
begin
    revoke execute on function public.visit_in_dedup_window(timestamptz, timestamptz)
    from public, anon, authenticated;
    if exists (select 1 from pg_catalog.pg_roles where rolname = 'service_role') then
        revoke execute on function public.visit_in_dedup_window(timestamptz, timestamptz)
        from service_role;
    end if;
end $$;


-- 3. Registro de visitas
--
-- SECURITY DEFINER es necesario: authenticated NO tiene INSERT sobre
-- public.visits ni existe una politica RLS de insercion (003_security.sql), a
-- proposito, para que nadie inserte sin estas validaciones. RLS sigue activa
-- para todos los demas accesos.
--
-- Codigos de error estables (SQLSTATE -> VisitFailureReason en Flutter):
--   28000 sin sesion                       -> notAuthenticated
--   0A000 nivel de aislamiento distinto de READ COMMITTED -> unknown
--   42501 perfil inexistente o inactivo    -> permissionDenied
--   22023 metodo no permitido              -> invalidMethod
--   P0002 lugar inexistente o inactivo     -> placeUnavailable
--
-- Resultado:
--   {"status": "registered" | "duplicate", "visit_id": uuid, "visited_at": timestamptz}
--   En "duplicate", visit_id y visited_at son los de la visita ya existente.
--
-- Requiere READ COMMITTED (el nivel por defecto de PostgREST): cada consulta
-- posterior al bloqueo toma una instantanea nueva y ve la visita, el perfil y el
-- lugar tal como los dejo la transaccion anterior. Otros niveles: 0A000.

create or replace function public.register_visit(
    p_place_id uuid,
    p_method text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
    v_uid uuid := auth.uid();
    v_now timestamptz;
    v_visit_id uuid;
    v_visited_at timestamptz;
begin
    if v_uid is null then
        raise exception 'Se requiere una sesion autenticada'
            using errcode = '28000';
    end if;

    -- REPEATABLE READ / SERIALIZABLE fijan la instantanea antes del bloqueo y
    -- no verian la visita recien confirmada (duplicados comprobados).
    if pg_catalog.current_setting('transaction_isolation') <> 'read committed' then
        raise exception 'register_visit requiere READ COMMITTED'
            using errcode = '0A000';
    end if;

    -- Serializa solicitudes equivalentes hasta el COMMIT o ROLLBACK. Una
    -- colision del hash solo serializa de mas; nunca omite una comprobacion.
    -- Con argumentos nulos la clave es nula y no se bloquea (se rechazan abajo).
    perform pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended(
            v_uid::text || ':' || p_place_id::text || ':' || p_method,
            0
        )
    );

    -- Validaciones DESPUES del bloqueo (no quedan obsoletas durante la espera)
    -- y con FOR SHARE: una desactivacion concurrente espera a este COMMIT.
    perform 1
    from public.profiles
    where id = v_uid
    and active = true
    for share;

    if not found then
        raise exception 'El perfil no existe o esta inactivo'
            using errcode = '42501';
    end if;

    if p_method is null or p_method not in ('qr', 'map', 'ar') then
        raise exception 'Metodo de visita no permitido'
            using errcode = '22023';
    end if;

    -- Inexistente e inactivo responden igual: no revela lugares ocultos.
    perform 1
    from public.places
    where id = p_place_id
    and active = true
    for share;

    if not found then
        raise exception 'La instalacion no esta disponible'
            using errcode = 'P0002';
    end if;

    -- now() seria el inicio de la transaccion; el instante debe ser posterior
    -- al bloqueo para no quedar antes de la visita que se acaba de confirmar.
    v_now := pg_catalog.clock_timestamp();

    select id, visited_at
    into v_visit_id, v_visited_at
    from public.visits
    where user_id = v_uid
    and place_id = p_place_id
    and method = p_method
    and public.visit_in_dedup_window(visited_at, v_now)
    order by visited_at desc
    limit 1;

    if found then
        return pg_catalog.jsonb_build_object(
            'status', 'duplicate',
            'visit_id', v_visit_id,
            'visited_at', v_visited_at
        );
    end if;

    insert into public.visits (user_id, place_id, method, visited_at)
    values (v_uid, p_place_id, p_method, v_now)
    returning id, visited_at
    into v_visit_id, v_visited_at;

    return pg_catalog.jsonb_build_object(
        'status', 'registered',
        'visit_id', v_visit_id,
        'visited_at', v_visited_at
    );
end;
$$;

-- Sin service_role: sin sesion de usuario siempre terminaria en 28000 y la app
-- nunca lo usa.
do $$
begin
    revoke execute on function public.register_visit(uuid, text)
    from public, anon, authenticated;
    if exists (select 1 from pg_catalog.pg_roles where rolname = 'service_role') then
        revoke execute on function public.register_visit(uuid, text)
        from service_role;
    end if;
end $$;

grant execute on function public.register_visit(uuid, text)
to authenticated;

commit;
