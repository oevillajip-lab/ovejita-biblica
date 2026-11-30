-- Recursos del juego en el servidor (imágenes de personajes, escenas, mapas,
-- juegos y sus archivos de armado). Los carga la tarea "Contenido" desde la
-- carpeta contenido/recursos/ y el juego los descarga en segundo plano.
--
-- clave: ruta lógica que usa el juego (por ejemplo
--        'assets/personajes/abraham.png').
-- grupo: 'base' se descarga al instalar; 'zona-N' cuando se desbloquea esa
--        zona del mapa.
-- Lo que se borra de la carpeta se borra de esta tabla (no queda basura).
create table public.recursos (
  clave text primary key,
  url text not null,
  hash text not null,
  bytes integer not null check (bytes > 0),
  grupo text not null default 'base',
  orden integer not null default 1000,
  updated_at timestamptz not null default now()
);
alter table public.recursos enable row level security;
create policy "recursos: ver todos"
  on public.recursos for select
  to anon, authenticated
  using (true);
