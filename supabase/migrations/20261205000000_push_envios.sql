-- Registro de cada aviso al teléfono (push): a quién, de qué, cuántos
-- teléfonos lo recibieron y, si no salió, por qué (sin teléfono registrado,
-- error de Firebase). Así se puede saber si a alguien le llegó.
create table if not exists public.push_envios (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  tipo text not null default '',
  telefonos integer not null default 0,
  enviados integer not null default 0,
  motivo text,
  creado timestamptz not null default now()
);
create index if not exists push_envios_user_idx on public.push_envios (user_id, creado desc);
alter table public.push_envios enable row level security;
revoke all on public.push_envios from anon, authenticated;
