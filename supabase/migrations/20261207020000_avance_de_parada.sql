-- El avance adentro de una parada, para poder salir y volver.
--
-- Hasta ahora una parada eran tres pruebas seguidas y había que terminarlas
-- de una sentada: si salías, perdías todo. Ahora una parada es una secuencia
-- de actividades que arma el servidor (por ejemplo seis preguntas, un juego,
-- cinco preguntas y otro juego), y cada actividad terminada queda guardada
-- apenas termina. Se sale cuando se quiere y se vuelve donde quedó.

-- ---------------------------------------------------------------------------
-- De qué está hecha una parada.
--
-- `secuencia` es la lista de actividades en orden. Cada una es:
--   "pregunta" -> una ronda de preguntas
--   "juego"    -> el juego que toque de la rueda de esa parada
-- Cambiando esta lista se alarga o se acorta una parada sin compilar la app.
update public.app_config
   set value = value || jsonb_build_object(
     'parada', jsonb_build_object(
       'secuencia', jsonb_build_object(
         'adultos', jsonb_build_array(
           'pregunta','pregunta','pregunta','pregunta','pregunta','pregunta',
           'juego',
           'pregunta','pregunta','pregunta','pregunta','pregunta',
           'juego'),
         'ninos', jsonb_build_array(
           'pregunta','pregunta','pregunta',
           'juego',
           'pregunta','pregunta','pregunta',
           'juego')
       ),
       -- Cuántas actividades puede guardar una parada, por las dudas.
       'maximo', 40
     ))
 where key = 'aventura';

-- ---------------------------------------------------------------------------
-- Lo que ya hizo cada jugador adentro de una parada sin terminar.
create table if not exists public.map_parada_avance (
  user_id uuid not null references auth.users(id) on delete cascade,
  slot text not null,
  parada integer not null,
  -- [{"j": "trivia", "e": 2}, ...] en el orden en que se fueron haciendo.
  hechas jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (user_id, slot, parada)
);

alter table public.map_parada_avance enable row level security;

create policy "cada uno ve su avance"
  on public.map_parada_avance for select
  using ((select auth.uid()) = user_id);

-- Se escribe solo por la función de abajo, nunca a mano desde el teléfono.
revoke insert, update, delete on public.map_parada_avance from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Guardar una actividad terminada.
--
-- Devuelve cuántas van y cuántas faltan, así la app dibuja la barra sin
-- tener que saber de cuántas es la parada.
create or replace function public.parada_avance(p_parada integer, p_prueba jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  tope integer := coalesce((public._avn('{parada,maximo}', '40'))::integer, 40);
  largo integer;
  fila public.map_parada_avance;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_parada is null or p_parada < 0 then
    return jsonb_build_object('ok', false, 'reason', 'mala_parada');
  end if;
  -- Solo la actividad en sí: lo que venga de más se descarta.
  if jsonb_typeof(p_prueba) <> 'object' or p_prueba ->> 'j' is null then
    return jsonb_build_object('ok', false, 'reason', 'mala_prueba');
  end if;

  insert into public.map_parada_avance (user_id, slot, parada, hechas)
  values (auth.uid(), my_slot, p_parada, '[]'::jsonb)
  on conflict (user_id, slot, parada) do nothing;

  select * into fila from public.map_parada_avance
   where user_id = auth.uid() and slot = my_slot and parada = p_parada
   for update;

  largo := jsonb_array_length(fila.hechas);
  if largo >= tope then
    return jsonb_build_object('ok', false, 'reason', 'lleno', 'hechas', largo);
  end if;

  update public.map_parada_avance
     set hechas = fila.hechas || jsonb_build_array(jsonb_build_object(
           'j', p_prueba ->> 'j',
           'e', least(greatest(coalesce((p_prueba ->> 'e')::integer, 0), 0), 3))),
         updated_at = now()
   where user_id = auth.uid() and slot = my_slot and parada = p_parada
  returning * into fila;

  return jsonb_build_object('ok', true,
                            'hechas', jsonb_array_length(fila.hechas));
end;
$$;

-- ---------------------------------------------------------------------------
-- Lo que lleva hecho en una parada, para retomarla donde quedó.
create or replace function public.parada_retomar(p_parada integer)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select jsonb_build_object('hechas', a.hechas)
       from public.map_parada_avance a
      where a.user_id = auth.uid() and a.slot = public.save_slot()
        and a.parada = p_parada),
    jsonb_build_object('hechas', '[]'::jsonb));
$$;

-- ---------------------------------------------------------------------------
-- Al cerrar una parada se borra su avance: ya cumplió su trabajo.
--
-- Vale tanto si se aprobó como si no: si no se aprobó, se vuelve a empezar.
-- permite-borrar: map_parada_avance
create or replace function public._parada_avance_limpiar(p_parada integer)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.map_parada_avance
   where user_id = auth.uid() and slot = public.save_slot()
     and parada = p_parada;
$$;
revoke execute on function public._parada_avance_limpiar(integer)
  from public, anon, authenticated;

-- complete_stop limpia el avance de esa parada al cerrarla.
create or replace function public.complete_stop(play_id bigint, stop_index integer, earned_stars integer,
                                                pruebas jsonb default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  pl public.plays;
  res jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into pl from public.plays p
  where p.id = play_id and p.user_id = auth.uid() and p.slot = public.save_slot()
    and p.kind = 'parada' and p.finished_at is null
    and p.started_at > now() - interval '40 minutes'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;
  if now() - pl.started_at < make_interval(secs => public._eco('{paradas,segundos_min}', 10)) then
    return jsonb_build_object('ok', false, 'reason', 'muy_rapido');
  end if;
  res := public._complete_stop(pl.id, now(), stop_index, earned_stars, true, pruebas);
  if coalesce((res ->> 'ok')::boolean, false) then
    perform public._parada_avance_limpiar(stop_index);
    if pl.lamp_drop is true
       and public._lamparas_juego_hoy(pl.id)
           < coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2) then
      update public.plays set got_lamps = 1 where id = pl.id;
      res := res || jsonb_build_object('lamps_awarded', 1) || public.give_rewards(0, 0, 0, 1);
    end if;
  end if;
  return res;
end;
$$;
