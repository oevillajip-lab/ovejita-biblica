-- Hambre con más compromiso: la panza se vacía más rápido, desde cierto
-- punto tiene hambre y después se pone triste; cada comida cuesta varias
-- espigas y la llena. Los minijuegos dan un máximo de espigas por día.
-- Todos los números están en app_config ('hambre' y 'minigames'), así se
-- ajustan sin compilar.

insert into public.app_config (key, value) values ('hambre', '{
  "por_hora": 5,
  "con_hambre": 60,
  "triste": 80,
  "comida_espigas": 3,
  "avisos": ["08:00", "12:30", "19:30"]
}')
on conflict (key) do nothing;

update public.app_config
  set value = jsonb_set(value, '{caps,espigas_day}', '25', true)
  where key = 'minigames' and value -> 'caps' -> 'espigas_day' is null;

create or replace function public.hambre_cfg()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value from public.app_config where key = 'hambre'), '{}'::jsonb);
$$;
revoke execute on function public.hambre_cfg() from public, anon, authenticated;

create or replace function public.mascot_hunger_now(m public.mascots)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select least(100, m.hunger + floor(
    extract(epoch from (now() - coalesce(m.last_fed_at, m.created_at))) / 3600
    * coalesce((public.hambre_cfg() ->> 'por_hora')::numeric, 5)
  )::integer);
$$;
revoke execute on function public.mascot_hunger_now(public.mascots) from public, anon, authenticated;

-- Dar de comer: una comida cuesta 'comida_espigas' y deja la panza llena.
create or replace function public.feed_mascot()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.mascots;
  w public.wallets;
  hunger_now integer;
  cost integer := greatest(1, coalesce((public.hambre_cfg() ->> 'comida_espigas')::integer, 3));
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into m from public.mascots where user_id = auth.uid() for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_mascot');
  end if;

  w := public.my_wallet();
  hunger_now := public.mascot_hunger_now(m);
  if hunger_now <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'full', 'hunger', 0, 'espigas', w.espigas, 'cost', cost);
  end if;
  if w.espigas < cost then
    return jsonb_build_object('ok', false, 'reason', 'no_food', 'espigas', w.espigas, 'cost', cost);
  end if;

  update public.mascots set hunger = 0, last_fed_at = now() where user_id = auth.uid();
  update public.wallets set espigas = espigas - cost where user_id = w.user_id and slot = w.slot returning * into w;

  perform public.bump_missions('feed', 1);

  return jsonb_build_object('ok', true, 'hunger', 0, 'espigas', w.espigas, 'cost', cost, 'last_fed_at', now());
end;
$$;
revoke execute on function public.feed_mascot() from public, anon;
grant execute on function public.feed_mascot() to authenticated;

create or replace function public._finish_minigame(
  p_play_id bigint, p_finished timestamptz, earned_stars integer, p_game text,
  p_level integer, p_espigas integer, p_talentos integer, p_lamps integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  day date := (p_finished at time zone 'America/Asuncion')::date;
  caps jsonb;
  done_today integer;
  tal_today integer;
  esp_today integer;
  sorteo boolean;
  pts integer := 0;
  esp integer;
  tal integer;
  lmp integer;
  cur integer;
  new_level integer;
begin
  select value -> 'caps' into caps from public.app_config where key = 'minigames';

  select count(*), coalesce(sum(got_talentos), 0), coalesce(sum(got_espigas), 0)
    into done_today, tal_today, esp_today
  from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and (p.finished_at at time zone 'America/Asuncion')::date = day;
  select lamp_drop into sorteo from public.plays where id = p_play_id;

  if done_today < 5 then
    pts := 3 + 2 * least(greatest(earned_stars, 0), 3);
  end if;
  -- Tope diario de espigas: hay que volver a jugar cada día para comer.
  esp := least(greatest(p_espigas, 0), (caps ->> 'espigas_play')::integer,
               greatest(0, coalesce((caps ->> 'espigas_day')::integer, 25) - esp_today));
  tal := least(greatest(p_talentos, 0), (caps ->> 'talentos_play')::integer,
               greatest(0, (caps ->> 'talentos_day')::integer - tal_today));
  lmp := case when sorteo is false then 0
              else least(greatest(p_lamps, 0), 1,
                         greatest(0, coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2)
                                     - public._lamparas_juego_hoy(p_play_id))) end;

  update public.plays
    set finished_at = p_finished, game = p_game, got_espigas = esp, got_talentos = tal, got_lamps = lmp
    where id = p_play_id;

  insert into public.minigame_progress (user_id, slot, game) values (auth.uid(), my_slot, p_game)
  on conflict do nothing;
  select level into cur from public.minigame_progress
  where user_id = auth.uid() and slot = my_slot and game = p_game for update;
  -- No se puede saltar más de unos pocos niveles por partida.
  new_level := greatest(cur, least(greatest(p_level, 1), cur + (caps ->> 'level_jump')::integer));
  update public.minigame_progress
    set level = new_level, best = greatest(best, new_level), updated_at = now()
    where user_id = auth.uid() and slot = my_slot and game = p_game;

  return jsonb_build_object('ok', true, 'steps_awarded', pts, 'espigas_awarded', esp,
                            'talentos_awarded', tal, 'lamps_awarded', lmp, 'level', new_level)
         || public.give_rewards(pts, esp, tal, lmp);
end;
$$;
revoke execute on function public._finish_minigame(bigint, timestamptz, integer, text, integer, integer, integer, integer) from public, anon, authenticated;

-- Avisos de hambre: a la mañana, al mediodía y a la noche (hora de
-- Paraguay), solo a quien tiene la ovejita con hambre, una vez por franja.
create table public.hunger_notices (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  franja smallint not null,
  sent_at timestamptz not null default now(),
  primary key (user_id, day, franja)
);
alter table public.hunger_notices enable row level security;
-- Sin políticas: solo la usa la función de abajo.

-- Franja de aviso de ahora (0, 1 o 2) si estamos dentro de la hora
-- siguiente a uno de los horarios; si no, null.
create or replace function public.hambre_franja_actual()
returns smallint
language sql
stable
security definer
set search_path = ''
as $$
  select (i - 1)::smallint
  from jsonb_array_elements_text(
         coalesce(public.hambre_cfg() -> 'avisos', '["08:00","12:30","19:30"]'::jsonb)
       ) with ordinality as a(hora, i)
  where (now() at time zone 'America/Asuncion')::time
        between a.hora::time and a.hora::time + interval '59 minutes'
  limit 1;
$$;
revoke execute on function public.hambre_franja_actual() from public, anon, authenticated;

-- A quiénes avisar ahora: anota el aviso (para no repetirlo) y devuelve
-- jugador, nombre de la ovejita y si está triste. Solo la llama el servidor.
create or replace function public.hambre_por_avisar()
returns table (user_id uuid, nombre text, triste boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  franja smallint := public.hambre_franja_actual();
  hoy date := (now() at time zone 'America/Asuncion')::date;
  cfg jsonb := public.hambre_cfg();
begin
  if franja is null then
    return;
  end if;
  return query
  with candidatos as (
    select m.user_id, m.name, public.mascot_hunger_now(m) as h
    from public.mascots m
    where exists (select 1 from public.push_tokens t where t.user_id = m.user_id)
  ),
  nuevos as (
    insert into public.hunger_notices (user_id, day, franja)
    select c.user_id, hoy, franja from candidatos c
    where c.h >= coalesce((cfg ->> 'con_hambre')::integer, 60)
    on conflict do nothing
    returning hunger_notices.user_id
  )
  select c.user_id, c.name, c.h >= coalesce((cfg ->> 'triste')::integer, 80)
  from candidatos c join nuevos n on n.user_id = c.user_id;
end;
$$;
revoke execute on function public.hambre_por_avisar() from public, anon, authenticated;
grant execute on function public.hambre_por_avisar() to service_role;
