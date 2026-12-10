-- ============================================================================
-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 2: Panel Web Administrativo
-- Archivo: 009_initial_admin.sql
-- Descripcion: Crea o promueve el usuario administrador inicial para pruebas
--              del Panel Web respetando las columnas reales de public.profiles
--              (id, name, role, active) y el trigger handle_new_user().
-- Correo: admin.pruebas@upiit.ipn.mx
-- Contrasena inicial: AdminUpiit2026!
-- ============================================================================

begin;

do $$
declare
    v_user_id uuid;
    v_email text := 'admin.pruebas@upiit.ipn.mx';
    v_password text := 'AdminUpiit2026!';
begin
    select id into v_user_id
    from auth.users
    where email = v_email
    limit 1;

    if v_user_id is null then
        v_user_id := gen_random_uuid();

        insert into auth.users (
            instance_id,
            id,
            aud,
            role,
            email,
            encrypted_password,
            email_confirmed_at,
            raw_app_meta_data,
            raw_user_meta_data,
            created_at,
            updated_at,
            confirmation_token,
            email_change,
            email_change_token_new,
            recovery_token
        )
        values (
            '00000000-0000-0000-0000-000000000000',
            v_user_id,
            'authenticated',
            'authenticated',
            v_email,
            extensions.crypt(v_password, extensions.gen_salt('bf')),
            now(),
            '{"provider":"email","providers":["email"]}'::jsonb,
            '{"name":"Administrador Inicial UPIIT"}'::jsonb,
            now(),
            now(),
            '',
            '',
            '',
            ''
        );
    end if;

    insert into public.profiles (id, name, role, active)
    values (v_user_id, 'Administrador Inicial UPIIT', 'admin', true)
    on conflict (id) do update
        set role = 'admin',
            active = true,
            name = coalesce(
                nullif(trim(public.profiles.name), ''),
                'Administrador Inicial UPIIT'
            );
end $$;

commit;
