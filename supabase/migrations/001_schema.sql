-- Proyecto: Guia interactiva del campus UPIIT
-- Sprint 1: Backend y autenticacion
-- Integrantes: Juan de Dios y Joel
-- Archivo: 001_schema.sql
-- Descripcion: Creacion del modelo relacional

begin;

-- 1. Perfiles de usuarios

create table public.profiles (
    id uuid primary key
        references auth.users(id) on delete cascade,

    name text not null,

    role text not null default 'visitor'
        check (role in ('visitor', 'admin')),

    active boolean not null default true,

    created_at timestamptz not null default now()
);


-- 2. Lugares del campus

create table public.places (
    id uuid primary key default gen_random_uuid(),

    name text not null,
    description text not null,
    category text not null,

    image_url text,
    model_url text,

    latitude double precision
        check (latitude between -90 and 90),

    longitude double precision
        check (longitude between -180 and 180),

    map_x double precision
        check (map_x between 0 and 1),

    map_y double precision
        check (map_y between 0 and 1),

    qr_code text not null unique,

    active boolean not null default true,

    created_by uuid
        references public.profiles(id)
        on delete set null,

    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);


-- 3. Lugares favoritos

create table public.favorites (
    user_id uuid not null
        references public.profiles(id)
        on delete cascade,

    place_id uuid not null
        references public.places(id)
        on delete cascade,

    created_at timestamptz not null default now(),

    primary key (user_id, place_id)
);


-- 4. Registro e historial de visitas

create table public.visits (
    id uuid primary key default gen_random_uuid(),

    user_id uuid not null
        references public.profiles(id)
        on delete cascade,

    place_id uuid not null
        references public.places(id)
        on delete restrict,

    method text not null default 'qr'
        check (method in ('qr', 'map', 'ar')),

    visited_at timestamptz not null default now()
);


-- 5. Eventos del campus

create table public.events (
    id uuid primary key default gen_random_uuid(),

    title text not null,
    description text not null,

    place_id uuid
        references public.places(id)
        on delete set null,

    start_date timestamptz not null,
    end_date timestamptz,

    image_url text,

    active boolean not null default true,

    created_by uuid
        references public.profiles(id)
        on delete set null,

    created_at timestamptz not null default now(),

    check (end_date is null or end_date >= start_date)
);


-- 6. Indices para optimizar consultas

create index idx_favorites_place
    on public.favorites(place_id);

create index idx_visits_user
    on public.visits(user_id);

create index idx_visits_place
    on public.visits(place_id);

create index idx_visits_date
    on public.visits(visited_at);

create index idx_events_place
    on public.events(place_id);

create index idx_events_start_date
    on public.events(start_date);


-- 7. Activacion de seguridad RLS

alter table public.profiles enable row level security;
alter table public.places enable row level security;
alter table public.favorites enable row level security;
alter table public.visits enable row level security;
alter table public.events enable row level security;

commit;