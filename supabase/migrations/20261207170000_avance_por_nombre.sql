-- El avance se guarda por nombre, no por posición.
--
-- Hasta ahora el avance era un número: map_progress.stops_done contaba
-- paradas y stars se guardaba por índice global ({"29": 2}). Eso no puede
-- representar «terminé el mundo 5 pero no el 3», y peor: al insertar un mundo
-- en el medio se corren todos los números de ahí en adelante, así que las
-- estrellas pasan a describir paradas que el jugador nunca jugó y las del
-- mundo nuevo quedan dadas por hechas.
--
-- Ya pasó: al insertar «caida» (posición 2) y «babel» (posición 4) se corrió
-- el avance de todos. Esta migración lo reconstruye con el orden viejo.
--
-- De acá en adelante la verdad es map_paradas_hechas, por nombre de mundo y
-- número de parada dentro de ese mundo. map_progress queda como copia
-- calculada, para que todo lo que ya la lee siga funcionando.

create table if not exists public.map_paradas_hechas (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  zona text not null,
  -- Número de parada dentro de su mundo, desde 0.
  parada integer not null check (parada >= 0),
  -- 1 a 3. Null = se sabe que la hizo pero no con cuántas estrellas (pasa
  -- con lo reconstruido de antes de esta migración).
  estrellas smallint check (estrellas between 1 and 3),
  hecha_en timestamptz not null default now(),
  primary key (user_id, slot, zona, parada)
);

comment on table public.map_paradas_hechas is
  'Paradas hechas, por nombre de mundo: insertar un mundo no las mueve.';

create index if not exists map_paradas_hechas_zona_idx
  on public.map_paradas_hechas (user_id, slot, zona);

alter table public.map_paradas_hechas enable row level security;

drop policy if exists "lee sus paradas" on public.map_paradas_hechas;
create policy "lee sus paradas" on public.map_paradas_hechas
  for select using (user_id = auth.uid());

-- Escribe solo el servidor (complete_stop y sync_offline son definer).
revoke insert, update, delete on public.map_paradas_hechas
  from anon, authenticated;

-- ---------------------------------------------------------------------------
-- El orden de los mundos de antes de insertar «caida» y «babel», con las
-- paradas que tenía cada uno. Se usa solo para reconstruir lo ya guardado.
create or replace function public._orden_viejo()
returns table (nro integer, zona text, paradas integer, desde integer)
language sql
immutable
set search_path = ''
as $$
  with lista(nro, zona, paradas) as (
    values (1, 'eden', 6), (2, 'diluvio', 6), (3, 'abraham', 6),
           (4, 'egipto', 6), (5, 'sinai', 7), (6, 'desierto', 6),
           (7, 'jerico', 5), (8, 'jueces', 6), (9, 'david', 5),
           (10, 'elias', 6), (11, 'profetas', 6), (12, 'belen', 5),
           (13, 'galilea', 6), (14, 'pascua', 5), (15, 'iglesia', 6),
           (16, 'pablo', 6), (17, 'apocalipsis', 6)
  )
  select nro, zona, paradas,
         coalesce(sum(paradas) over (order by nro
           rows between unbounded preceding and 1 preceding), 0)::integer
  from lista;
$$;

-- ---------------------------------------------------------------------------
-- Reconstrucción. Tres fuentes, de la más precisa a la menos:
--   1. stars: estrellas por índice global del orden viejo.
--   2. stops_done: las paradas antes de ese número estaban hechas.
--   3. map_zonas_jugadas: esos mundos estaban completos (los que se
--      desbloquearon con Talentos y se jugaron fuera de orden).
-- Donde no se sabe con cuántas estrellas, queda null: no se inventa.
do $$
begin
  -- 1. Las estrellas guardadas.
  insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
  select mp.user_id, mp.slot, o.zona, (k.clave::integer - o.desde),
         least(greatest((mp.stars ->> k.clave)::integer, 1), 3)
    from public.map_progress mp
    cross join lateral jsonb_object_keys(coalesce(mp.stars, '{}'::jsonb)) as k(clave)
    join public._orden_viejo() o
      on k.clave::integer >= o.desde and k.clave::integer < o.desde + o.paradas
  on conflict (user_id, slot, zona, parada) do nothing;

  -- 2. Todo lo anterior a stops_done estaba hecho.
  insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
  select mp.user_id, mp.slot, o.zona, n.i, null
    from public.map_progress mp
    join public._orden_viejo() o on o.desde < mp.stops_done
    cross join lateral generate_series(0, o.paradas - 1) as n(i)
   where o.desde + n.i < mp.stops_done
  on conflict (user_id, slot, zona, parada) do nothing;

  -- 3. Los mundos marcados como jugados estaban completos.
  insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
  select j.user_id, j.slot, j.zona, n.i, null
    from public.map_zonas_jugadas j
    join public._orden_viejo() o on o.zona = j.zona
    cross join lateral generate_series(0, o.paradas - 1) as n(i)
  on conflict (user_id, slot, zona, parada) do nothing;
end
$$;
