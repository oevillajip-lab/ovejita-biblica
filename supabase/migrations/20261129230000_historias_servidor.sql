-- Historias en el servidor: se suman sin compilar. Las carga la tarea
-- "Contenido" desde contenido/historias.json del repositorio.
create table public.stories (
  id text primary key,
  zona text not null,
  titulo text not null check (char_length(titulo) <= 60),
  fondo text not null,
  momentos jsonb not null,
  enabled boolean not null default true,
  sort integer not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.stories enable row level security;
create policy "stories: ver las activas"
  on public.stories for select
  to anon, authenticated
  using (enabled);

-- Para saber qué accesorios vienen de la carpeta contenido/ (y no del APK).
alter table public.accessory_catalog add column if not exists origen text not null default 'app';
