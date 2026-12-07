-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 2: Administracion segura de usuarios desde el Panel Web
-- Archivo: 008_user_administration.sql
-- Descripcion: Funciones RPC seguras (SECURITY DEFINER) para que un
--              administrador activo liste usuarios y actualice rol o estado
--              sin debilitar las politicas RLS ni los permisos de columnas.

begin;

-- 1. Listar usuarios con su correo electronico (solo para administradores activos)

create or replace function public.admin_list_users()
returns table (
    id uuid,
    name text,
    email text,
    role text,
    active boolean,
    created_at timestamptz,
    email_confirmed_at timestamptz,
    last_sign_in_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
    if not public.is_admin() then
        raise exception 'Acceso denegado: se requiere rol de administrador activo'
            using errcode = '42501';
    end if;

    return query
    select
        p.id,
        p.name,
        coalesce(u.email::text, '') as email,
        p.role,
        p.active,
        p.created_at,
        u.email_confirmed_at,
        u.last_sign_in_at
    from public.profiles p
    left join auth.users u
        on u.id = p.id
    order by p.created_at desc;
end;
$$;

revoke execute on function public.admin_list_users()
from public, anon, authenticated;

grant execute on function public.admin_list_users()
to authenticated;


-- 2. Actualizar rol o estado activo de otro usuario (solo para administradores activos)

create or replace function public.admin_update_user(
    p_user_id uuid,
    p_role text default null,
    p_active boolean default null
)
returns public.profiles
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_updated public.profiles;
begin
    if not public.is_admin() then
        raise exception 'Acceso denegado: se requiere rol de administrador activo'
            using errcode = '42501';
    end if;

    if p_user_id is null then
        raise exception 'El identificador del usuario es obligatorio';
    end if;

    if p_user_id = auth.uid() then
        raise exception 'No puedes modificar tu propio rol o estado activo desde este panel';
    end if;

    if p_role is not null and p_role not in ('visitor', 'admin') then
        raise exception 'Rol invalido: debe ser visitor o admin';
    end if;

    if p_role is null and p_active is null then
        raise exception 'Debes especificar al menos un cambio (rol o estado)';
    end if;

    update public.profiles
    set
        role = coalesce(p_role, role),
        active = coalesce(p_active, active)
    where id = p_user_id
    returning * into v_updated;

    if not found then
        raise exception 'No se encontro el perfil solicitado';
    end if;

    return v_updated;
end;
$$;

revoke execute on function public.admin_update_user(uuid, text, boolean)
from public, anon, authenticated;

grant execute on function public.admin_update_user(uuid, text, boolean)
to authenticated;

commit;
