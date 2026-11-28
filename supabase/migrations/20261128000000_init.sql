-- Migración inicial: configuración remota, catálogo de juegos y personajes,
-- perfil del jugador, su mascota y su billetera de Pasos.
-- Todas las tablas tienen RLS activado.

-- ---------------------------------------------------------------------------
-- Rangos de edad
-- ---------------------------------------------------------------------------
create type public.age_group as enum ('kids_3_6', 'kids_7_11', 'teens_12_17', 'adults');

-- ---------------------------------------------------------------------------
-- Configuración remota (solo lectura para la app)
-- Claves esperadas: main_character, currency, features
-- ---------------------------------------------------------------------------
create table public.app_config (
  key text primary key,
  value jsonb not null,
  description text,
  updated_at timestamptz not null default now()
);

alter table public.app_config enable row level security;

create policy "app_config: lectura pública"
  on public.app_config for select
  to anon, authenticated
  using (true);

-- ---------------------------------------------------------------------------
-- Catálogo de minijuegos (solo lectura para la app)
-- ---------------------------------------------------------------------------
create table public.games (
  id text primary key,                         -- igual al id del módulo en la app
  name text not null,
  enabled boolean not null default false,      -- apagar/encender sin publicar versión
  age_groups public.age_group[] not null default '{kids_3_6,kids_7_11,teens_12_17,adults}',
  sort_order integer not null default 100,
  config jsonb not null default '{}'::jsonb,   -- parámetros propios del juego
  updated_at timestamptz not null default now()
);

alter table public.games enable row level security;

create policy "games: lectura pública"
  on public.games for select
  to anon, authenticated
  using (true);

-- ---------------------------------------------------------------------------
-- Personajes disponibles (solo lectura para la app)
-- ---------------------------------------------------------------------------
create table public.characters (
  id text primary key,                         -- igual a la carpeta assets/characters/<id>
  name text not null,
  enabled boolean not null default true,
  is_selectable_as_main boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table public.characters enable row level security;

create policy "characters: lectura pública"
  on public.characters for select
  to anon, authenticated
  using (true);

-- ---------------------------------------------------------------------------
-- Perfil del jugador (cada usuario solo ve y edita el suyo)
-- ---------------------------------------------------------------------------
create table public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  display_name text check (char_length(display_name) <= 40),
  age_group public.age_group not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "profiles: ver el propio"
  on public.profiles for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "profiles: crear el propio"
  on public.profiles for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "profiles: editar el propio"
  on public.profiles for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Mascota del jugador (la ovejita u otro personaje)
-- La apariencia la edita el usuario; los estados (hambre, ánimo) los cambia el servidor.
-- ---------------------------------------------------------------------------
create table public.mascots (
  user_id uuid primary key references auth.users (id) on delete cascade,
  character_id text not null references public.characters (id),
  name text not null check (char_length(name) between 1 and 30),
  skin_tone text not null default 'tono_3',
  equipped_accessories jsonb not null default '{}'::jsonb,  -- { "cabeza": "gorro_lana", ... }
  hunger smallint not null default 0 check (hunger between 0 and 100),
  last_fed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.mascots enable row level security;

create policy "mascots: ver la propia"
  on public.mascots for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "mascots: crear la propia"
  on public.mascots for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "mascots: editar la propia"
  on public.mascots for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- El usuario solo puede cambiar nombre, tono y accesorios. Hambre y comida
-- quedan reservadas al servidor.
revoke update on public.mascots from authenticated;
grant update (name, skin_tone, equipped_accessories, updated_at) on public.mascots to authenticated;

-- ---------------------------------------------------------------------------
-- Billetera de Pasos (el usuario la ve; solo el servidor la modifica)
-- ---------------------------------------------------------------------------
create table public.wallets (
  user_id uuid primary key references auth.users (id) on delete cascade,
  balance integer not null default 0 check (balance >= 0),
  updated_at timestamptz not null default now()
);

alter table public.wallets enable row level security;

create policy "wallets: ver la propia"
  on public.wallets for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- Sin políticas de insert/update/delete: solo las funciones del servidor
-- (con la clave secreta) pueden cambiar el saldo.

-- ---------------------------------------------------------------------------
-- Mantener updated_at al día
-- ---------------------------------------------------------------------------
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger app_config_touch before update on public.app_config
  for each row execute function public.touch_updated_at();
create trigger games_touch before update on public.games
  for each row execute function public.touch_updated_at();
create trigger characters_touch before update on public.characters
  for each row execute function public.touch_updated_at();
create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();
create trigger mascots_touch before update on public.mascots
  for each row execute function public.touch_updated_at();
create trigger wallets_touch before update on public.wallets
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Crear la billetera automáticamente al registrarse
-- ---------------------------------------------------------------------------
create or replace function public.create_wallet_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.wallets (user_id) values (new.id)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created_wallet
  after insert on auth.users
  for each row execute function public.create_wallet_for_new_user();
