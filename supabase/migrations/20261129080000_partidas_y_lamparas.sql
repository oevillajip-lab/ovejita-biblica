-- Partidas separadas por edad, Lámparas, premios solo la primera vez y
-- zonas del mapa que se abren con Talentos.
--
-- Partidas (una por grupo; no se mezclan):
--   ninos    De 3 a 11 años (kids_3_6 y kids_7_11 comparten partida)
--   jovenes  De 12 a 17 años
--   adultos  Desde 18 años
-- Cada partida tiene sus propios Pasos, Espigas, Talentos, Lámparas, mapa,
-- misiones, estadísticas de trivia y preguntas vistas. La ovejita (nombre,
-- personaje y ropa) es la misma en todas.
--
-- Lámparas: máximo 5, se recarga 1 cada 30 minutos, cada partida gasta 1.
-- Leer un capítulo de la Biblia da 1 por día y algunas misiones dan otra.
-- Con regalos se puede pasar de 5 (hasta 10), pero la recarga sola llega a 5.

-- ---------------------------------------------------------------------------
-- Partida actual del jugador (uso interno)
-- ---------------------------------------------------------------------------
create or replace function public.save_slot()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select case p.age_group
             when 'teens_12_17' then 'jovenes'
             when 'adults' then 'adultos'
             else 'ninos'
           end
    from public.profiles p where p.user_id = auth.uid()
  ), 'ninos');
$$;

revoke execute on function public.save_slot() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Tablas por partida. Lo que ya existía queda en la partida del grupo de edad
-- actual de cada jugador.
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array['wallets', 'player_progress', 'map_progress', 'daily_missions', 'trivia_stats', 'trivia_seen'] loop
    execute format(
      'alter table public.%I add column slot text not null default ''ninos'' check (slot in (''ninos'', ''jovenes'', ''adultos''))', t);
    execute format(
      'update public.%I x set slot = case p.age_group when ''teens_12_17'' then ''jovenes'' when ''adults'' then ''adultos'' else ''ninos'' end
         from public.profiles p where p.user_id = x.user_id', t);
    execute format('alter table public.%I drop constraint %I', t, t || '_pkey');
  end loop;
end $$;

alter table public.wallets add primary key (user_id, slot);
alter table public.player_progress add primary key (user_id, slot);
alter table public.map_progress add primary key (user_id, slot);
alter table public.daily_missions add primary key (user_id, slot, day, template_id);
alter table public.trivia_stats add primary key (user_id, slot);
alter table public.trivia_seen add primary key (user_id, slot, question_id);

alter table public.wallets
  add column lamps integer not null default 5 check (lamps between 0 and 10),
  add column lamps_at timestamptz not null default now(),
  add column bible_day date;

alter table public.map_progress add column zones_unlocked integer not null default 1 check (zones_unlocked >= 1);

alter table public.trivia_seen add column correct_once boolean not null default false;

-- La billetera que se crea al registrarse ya no choca con la nueva clave.
create or replace function public.create_wallet_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.wallets (user_id) values (new.id) on conflict do nothing;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Nivel: la curva sube más despacio.
-- El nivel L empieza en 100 * L * (L - 1) Pasos (2 = 200, 3 = 600, 4 = 1200...).
-- ---------------------------------------------------------------------------
create or replace function public.level_for_steps(s integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(1, floor((1 + sqrt(1 + greatest(s, 0) / 25.0)) / 2)::integer);
$$;

-- ---------------------------------------------------------------------------
-- Billetera de la partida actual con las Lámparas recargadas (uso interno)
-- ---------------------------------------------------------------------------
create or replace function public.my_wallet()
returns public.wallets
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  gained integer;
  refill constant interval := interval '30 minutes';
  lamps_max constant integer := 5;
begin
  insert into public.wallets (user_id, slot) values (auth.uid(), public.save_slot()) on conflict do nothing;
  select * into w from public.wallets where user_id = auth.uid() and slot = public.save_slot() for update;

  if w.lamps < lamps_max then
    gained := floor(extract(epoch from (now() - w.lamps_at)) / extract(epoch from refill))::integer;
    if gained > 0 then
      update public.wallets set
        lamps = least(lamps_max, lamps + gained),
        lamps_at = case when lamps + gained >= lamps_max then now() else lamps_at + gained * refill end
      where user_id = w.user_id and slot = w.slot
      returning * into w;
    end if;
  end if;
  return w;
end;
$$;

create or replace function public.lamp_info(w public.wallets)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'lamps', w.lamps,
    'lamps_max', 5,
    'next_lamp_in', case when w.lamps >= 5 then null
                         else greatest(0, 1800 - floor(extract(epoch from (now() - w.lamps_at)))::integer) end
  );
$$;

-- ---------------------------------------------------------------------------
-- Premios (uso interno). Ahora también puede dar Lámparas.
-- ---------------------------------------------------------------------------
drop function public.give_rewards(integer, integer, integer);

create or replace function public.give_rewards(p_steps integer, p_espigas integer, p_talentos integer, p_lamps integer default 0)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  total_steps integer;
  w public.wallets;
begin
  if auth.uid() is null then
    return null;
  end if;

  insert into public.player_progress (user_id, slot, steps) values (auth.uid(), public.save_slot(), greatest(p_steps, 0))
  on conflict (user_id, slot) do update
    set steps = public.player_progress.steps + greatest(p_steps, 0), updated_at = now()
  returning steps into total_steps;

  w := public.my_wallet();
  update public.wallets
    set espigas = espigas + greatest(p_espigas, 0),
        talentos = talentos + greatest(p_talentos, 0),
        lamps = least(10, lamps + greatest(p_lamps, 0)),
        lamps_at = case when lamps + greatest(p_lamps, 0) >= 5 then now() else lamps_at end
    where user_id = w.user_id and slot = w.slot
    returning * into w;

  return jsonb_build_object(
    'steps', total_steps,
    'level', public.level_for_steps(total_steps),
    'espigas', w.espigas,
    'talentos', w.talentos
  ) || public.lamp_info(w);
end;
$$;

-- ---------------------------------------------------------------------------
-- Partidas jugadas: cada una gasta una Lámpara. Los premios solo se dan
-- dentro de una partida empezada.
-- ---------------------------------------------------------------------------
create table public.plays (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  kind text not null check (kind in ('parada', 'trivia', 'girar', 'minijuego')),
  started_at timestamptz not null default now(),
  finished_at timestamptz
);

create index plays_user_recent on public.plays (user_id, slot, started_at desc);

alter table public.plays enable row level security;
revoke all on public.plays from anon, authenticated;

create or replace function public.start_play(p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  play_id bigint;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_kind not in ('parada', 'trivia', 'girar', 'minijuego') then
    return jsonb_build_object('ok', false, 'reason', 'bad_kind');
  end if;

  w := public.my_wallet();
  if w.lamps < 1 then
    return jsonb_build_object('ok', false, 'reason', 'no_lamps') || public.lamp_info(w);
  end if;

  update public.wallets set
    lamps = lamps - 1,
    lamps_at = case when lamps >= 5 then now() else lamps_at end
  where user_id = w.user_id and slot = w.slot
  returning * into w;

  insert into public.plays (user_id, slot, kind) values (auth.uid(), w.slot, p_kind)
  returning id into play_id;

  perform public.bump_missions('play', 1);

  return jsonb_build_object('ok', true, 'play_id', play_id) || public.lamp_info(w);
end;
$$;

-- ¿Hay una partida abierta de alguno de estos tipos? (uso interno)
create or replace function public.open_play(kinds text[])
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select id from public.plays
  where user_id = auth.uid() and slot = public.save_slot()
    and kind = any (kinds) and finished_at is null
    and started_at > now() - interval '40 minutes'
  order by started_at desc
  limit 1;
$$;

-- ---------------------------------------------------------------------------
-- Todo lo de la partida actual en una sola llamada
-- ---------------------------------------------------------------------------
create or replace function public.get_my_save()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  st integer;
  mp public.map_progress;
begin
  if auth.uid() is null then
    return null;
  end if;
  w := public.my_wallet();
  select steps into st from public.player_progress where user_id = auth.uid() and slot = w.slot;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = w.slot;
  return jsonb_build_object(
    'slot', w.slot,
    'steps', coalesce(st, 0),
    'level', public.level_for_steps(coalesce(st, 0)),
    'espigas', w.espigas,
    'talentos', w.talentos,
    'bible_read_today', coalesce(w.bible_day = public.game_day(), false),
    'map', jsonb_build_object(
      'stops_done', coalesce(mp.stops_done, 0),
      'stars', coalesce(mp.stars, '{}'::jsonb),
      'zones_unlocked', coalesce(mp.zones_unlocked, 1)
    )
  ) || public.lamp_info(w);
end;
$$;

-- ---------------------------------------------------------------------------
-- Leer un capítulo de la Biblia: 1 Lámpara por día
-- ---------------------------------------------------------------------------
create or replace function public.read_bible_chapter()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  totals jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  w := public.my_wallet();
  perform public.bump_missions('bible', 1);
  if w.bible_day = public.game_day() then
    return jsonb_build_object('ok', true, 'lamps_awarded', 0) || public.lamp_info(w);
  end if;
  update public.wallets set bible_day = public.game_day() where user_id = w.user_id and slot = w.slot;
  totals := public.give_rewards(0, 0, 0, 1);
  return jsonb_build_object('ok', true, 'lamps_awarded', 1) || totals;
end;
$$;

-- ---------------------------------------------------------------------------
-- Misiones diarias por partida (nuevos tipos: jugar, paradas y leer)
-- ---------------------------------------------------------------------------
alter table public.mission_templates drop constraint mission_templates_kind_check;
alter table public.mission_templates add constraint mission_templates_kind_check
  check (kind in ('trivia_answer', 'trivia_correct', 'trivia_streak', 'feed', 'play', 'stop', 'bible'));
alter table public.mission_templates add column reward_lamps integer not null default 0;

create or replace function public.ensure_daily_missions()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_age public.age_group;
  my_slot text := public.save_slot();
begin
  if auth.uid() is null then
    return;
  end if;
  if exists (select 1 from public.daily_missions
             where user_id = auth.uid() and slot = my_slot and day = public.game_day()) then
    return;
  end if;

  select age_group into my_age from public.profiles where user_id = auth.uid();

  insert into public.daily_missions (user_id, slot, day, template_id)
  select auth.uid(), my_slot, public.game_day(), t.id
  from (
    select distinct on (kind) id, kind
    from public.mission_templates
    where enabled and (my_age is null or my_age = any(age_groups))
    order by kind, random()
  ) t
  order by random()
  limit 3
  on conflict do nothing;
end;
$$;

create or replace function public.bump_missions(p_kind text, p_amount integer, p_absolute boolean default false)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return;
  end if;
  perform public.ensure_daily_missions();
  update public.daily_missions dm
    set progress = case when p_absolute then greatest(dm.progress, p_amount) else dm.progress + p_amount end
  from public.mission_templates t
  where dm.template_id = t.id
    and dm.user_id = auth.uid()
    and dm.slot = public.save_slot()
    and dm.day = public.game_day()
    and dm.claimed_at is null
    and t.kind = p_kind;
end;
$$;

create or replace function public.get_daily_missions()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;
  perform public.ensure_daily_missions();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', t.id,
      'kind', t.kind,
      'title', t.title,
      'goal', t.goal,
      'progress', least(dm.progress, t.goal),
      'claimed', dm.claimed_at is not null,
      'reward_steps', t.reward_steps,
      'reward_espigas', t.reward_espigas,
      'reward_talentos', t.reward_talentos,
      'reward_lamps', t.reward_lamps
    ) order by t.kind)
    from public.daily_missions dm
    join public.mission_templates t on t.id = dm.template_id
    where dm.user_id = auth.uid() and dm.slot = public.save_slot() and dm.day = public.game_day()
  ), '[]'::jsonb);
end;
$$;

create or replace function public.claim_mission(mission_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  dm public.daily_missions;
  t public.mission_templates;
  totals jsonb;
  my_slot text := public.save_slot();
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into dm from public.daily_missions
  where user_id = auth.uid() and slot = my_slot and day = public.game_day() and template_id = mission_id
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if dm.claimed_at is not null then
    return jsonb_build_object('ok', false, 'reason', 'already_claimed');
  end if;

  select * into t from public.mission_templates where id = mission_id;
  if dm.progress < t.goal then
    return jsonb_build_object('ok', false, 'reason', 'not_done');
  end if;

  update public.daily_missions set claimed_at = now()
  where user_id = auth.uid() and slot = my_slot and day = dm.day and template_id = mission_id;

  totals := public.give_rewards(t.reward_steps, t.reward_espigas, t.reward_talentos, t.reward_lamps);
  return jsonb_build_object(
    'ok', true,
    'reward_steps', t.reward_steps,
    'reward_espigas', t.reward_espigas,
    'reward_talentos', t.reward_talentos,
    'reward_lamps', t.reward_lamps
  ) || totals;
end;
$$;

insert into public.mission_templates (id, kind, goal, title, reward_steps, reward_espigas, reward_talentos, reward_lamps, age_groups) values
  ('jugar_3',    'play',  3, 'Juega 3 partidas',                20, 2, 0, 1, '{kids_3_6,kids_7_11,teens_12_17,adults}'),
  ('jugar_5',    'play',  5, 'Juega 5 partidas',                30, 2, 1, 1, '{kids_3_6,kids_7_11,teens_12_17,adults}'),
  ('parada_1',   'stop',  1, 'Completa una parada nueva',       20, 2, 1, 0, '{kids_3_6,kids_7_11,teens_12_17,adults}'),
  ('parada_2',   'stop',  2, 'Completa 2 paradas nuevas',       35, 3, 2, 0, '{kids_3_6,kids_7_11,teens_12_17,adults}'),
  ('leer_1',     'bible', 1, 'Lee un capítulo de la Biblia',    15, 1, 0, 1, '{kids_7_11,teens_12_17,adults}')
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Dar de comer con las Espigas de la partida actual
-- ---------------------------------------------------------------------------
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
  new_hunger integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into m from public.mascots where user_id = auth.uid() for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_mascot');
  end if;

  w := public.my_wallet();
  if w.espigas < 1 then
    return jsonb_build_object('ok', false, 'reason', 'no_food', 'espigas', w.espigas);
  end if;

  hunger_now := public.mascot_hunger_now(m);
  if hunger_now <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'full', 'hunger', 0, 'espigas', w.espigas);
  end if;

  new_hunger := greatest(0, hunger_now - 34);
  update public.mascots set hunger = new_hunger, last_fed_at = now() where user_id = auth.uid();
  update public.wallets set espigas = espigas - 1 where user_id = w.user_id and slot = w.slot returning * into w;

  perform public.bump_missions('feed', 1);

  return jsonb_build_object('ok', true, 'hunger', new_hunger, 'espigas', w.espigas, 'last_fed_at', now());
end;
$$;

-- ---------------------------------------------------------------------------
-- Preguntas: formato, libro y regla de 7 días
-- ---------------------------------------------------------------------------
alter table public.trivia_questions
  add column format text not null default 'opciones'
    check (format in ('opciones', 'verdadero_falso', 'completar', 'quien_dijo')),
  add column book text;

create index trivia_questions_book on public.trivia_questions (book);

create or replace function public.mark_trivia_seen(ids bigint[])
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.trivia_seen (user_id, slot, question_id)
  select auth.uid(), public.save_slot(), unnest(ids)
  where auth.uid() is not null
  on conflict (user_id, slot, question_id) do update
    set times = public.trivia_seen.times + 1, last_seen = now();
$$;

-- Preguntas disponibles para el jugador: de su edad y no vistas en 7 días.
-- Primero las que nunca vio y después las vistas hace más tiempo.
-- p_books limita a ciertos libros (paradas del mapa); si no alcanzan, se
-- completa con otros libros y, solo para las paradas, con las vistas hace
-- menos tiempo para que la parada siempre se pueda jugar.
drop function public.get_trivia_round(integer);

create or replace function public.get_trivia_round(
  round_size integer default 5,
  p_books text[] default null,
  p_formats text[] default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_age public.age_group;
  my_slot text := public.save_slot();
  n integer := least(greatest(round_size, 1), 10);
  ids bigint[] := '{}';
  more bigint[];
  picked jsonb;
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;
  select age_group into my_age from public.profiles where user_id = auth.uid();

  -- 1) De esos libros, no vistas en 7 días.
  -- 2) De cualquier libro, no vistas en 7 días.
  -- 3) Solo paradas: las vistas hace más tiempo.
  for step in 1..3 loop
    exit when coalesce(array_length(ids, 1), 0) >= n;
    continue when step = 1 and p_books is null;
    continue when step = 3 and p_books is null;
    select array_agg(id) into more from (
      select tq.id
      from public.trivia_questions tq
      left join public.trivia_seen s on s.question_id = tq.id and s.user_id = auth.uid() and s.slot = my_slot
      where tq.enabled and my_age = any (tq.age_groups)
        and (p_formats is null or tq.format = any (p_formats))
        and (step <> 1 or tq.book = any (p_books))
        and (step = 3 or s.last_seen is null or s.last_seen < now() - interval '7 days')
        and not tq.id = any (ids)
      order by s.last_seen nulls first, random()
      limit n - coalesce(array_length(ids, 1), 0)
    ) x;
    ids := ids || coalesce(more, '{}');
  end loop;

  if coalesce(array_length(ids, 1), 0) = 0 then
    return '[]'::jsonb;
  end if;

  select jsonb_agg(jsonb_build_object(
           'id', tq.id, 'question', tq.question, 'options', tq.options,
           'reference', tq.reference, 'category', tq.category, 'format', tq.format)
           order by array_position(ids, tq.id))
    into picked
  from public.trivia_questions tq
  where tq.id = any (ids);

  perform public.mark_trivia_seen(ids);
  return picked;
end;
$$;

create or replace function public.get_trivia_question(p_category text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q record;
  my_age public.age_group;
  my_slot text := public.save_slot();
begin
  if auth.uid() is null then
    return null;
  end if;
  select age_group into my_age from public.profiles where user_id = auth.uid();

  select tq.id, tq.question, tq.options, tq.reference, tq.category, tq.format into q
  from public.trivia_questions tq
  left join public.trivia_seen s on s.question_id = tq.id and s.user_id = auth.uid() and s.slot = my_slot
  where tq.enabled and tq.category = p_category and my_age = any (tq.age_groups)
    and (s.last_seen is null or s.last_seen < now() - interval '7 days')
  order by s.last_seen nulls first, random()
  limit 1;

  if not found then
    return null;
  end if;
  perform public.mark_trivia_seen(array[q.id]);
  return jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options,
                            'reference', q.reference, 'category', q.category, 'format', q.format);
end;
$$;

-- ---------------------------------------------------------------------------
-- Responder: solo preguntas que el servidor mostró hace poco y dentro de una
-- partida empezada. El premio grande es solo la primera vez que se acierta
-- esa pregunta; después da 1 Paso.
--   Primer acierto: 10 Pasos + 2 por cada acierto seguido (hasta +10) y
--                   1 Espiga (hasta 10 por día).
--   Ya acertada antes: 1 Paso.   Error: nada.
-- ---------------------------------------------------------------------------
create or replace function public.answer_trivia(question_id bigint, choice smallint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.trivia_questions;
  st public.trivia_stats;
  seen public.trivia_seen;
  my_slot text := public.save_slot();
  is_correct boolean;
  first_correct boolean := false;
  new_streak integer;
  pts integer := 0;
  food integer := 0;
  food_today integer;
  totals jsonb;
  food_daily_cap constant integer := 10;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into q from public.trivia_questions where id = question_id and enabled;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select * into seen from public.trivia_seen s
  where s.user_id = auth.uid() and s.slot = my_slot and s.question_id = q.id
  for update;
  if not found or seen.last_seen < now() - interval '20 minutes' then
    return jsonb_build_object('ok', false, 'reason', 'not_served');
  end if;
  if public.open_play(array['trivia', 'girar', 'parada']) is null then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;

  is_correct := choice = q.correct_index;
  first_correct := is_correct and not seen.correct_once;

  insert into public.trivia_stats (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into st from public.trivia_stats where user_id = auth.uid() and slot = my_slot for update;

  new_streak := case when is_correct then st.current_streak + 1 else 0 end;
  if first_correct then
    pts := 10 + 2 * least(new_streak - 1, 5);
  elsif is_correct then
    pts := 1;
  end if;

  food_today := case when st.espigas_day = public.game_day() then st.espigas_today else 0 end;
  if first_correct and food_today < food_daily_cap then
    food := 1;
  end if;

  update public.trivia_seen set correct_once = correct_once or is_correct
  where user_id = auth.uid() and slot = my_slot and trivia_seen.question_id = q.id;

  update public.trivia_stats set
    espigas_today = food_today + food,
    espigas_day = public.game_day(),
    answered = answered + 1,
    correct = correct + case when is_correct then 1 else 0 end,
    current_streak = new_streak,
    best_streak = greatest(best_streak, new_streak),
    steps_earned_total = steps_earned_total + pts,
    updated_at = now()
  where user_id = auth.uid() and slot = my_slot;

  totals := public.give_rewards(pts, food, 0);

  perform public.bump_missions('trivia_answer', 1);
  if is_correct then
    perform public.bump_missions('trivia_correct', 1);
    perform public.bump_missions('trivia_streak', new_streak, true);
  end if;

  return jsonb_build_object(
    'ok', true,
    'correct', is_correct,
    'first_time', first_correct,
    'correct_index', q.correct_index,
    'explanation', q.explanation,
    'reference', q.reference,
    'streak', new_streak,
    'steps_awarded', pts,
    'espigas_awarded', food
  ) || totals;
end;
$$;

-- ---------------------------------------------------------------------------
-- Mapa: zonas, desafío final y apertura con Talentos
--   app_config.map.zone_stops = cantidad de paradas de cada zona; la última
--   parada de cada zona es su desafío final.
-- ---------------------------------------------------------------------------
insert into public.app_config (key, value, description) values
  ('map',
   '{"zone_stops": [6, 6, 6, 6, 7, 6, 5, 5, 5, 6, 5], "unlock_cost": 5}',
   'Paradas por zona (la última es el desafío final) y Talentos para abrir la zona siguiente.')
on conflict (key) do update set value = excluded.value, description = excluded.description;

-- Paradas que hay hasta el final de la zona n (n empieza en 1). Uso interno.
create or replace function public.stops_through_zone(n integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(c::integer), 0)::integer
  from public.app_config cfg,
       jsonb_array_elements_text(cfg.value -> 'zone_stops') with ordinality as z(c, i)
  where cfg.key = 'map' and z.i <= n;
$$;

drop function public.complete_stop(integer, integer);

create or replace function public.complete_stop(play_id bigint, stop_index integer, earned_stars integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  my_slot text := public.save_slot();
  stars_now integer := least(greatest(earned_stars, 0), 3);
  first_time boolean;
  is_final boolean := false;
  zone_end integer;
  r_steps integer := 0;
  r_food integer := 0;
  r_coins integer := 0;
  replays integer;
  totals jsonb;
  pl public.plays;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into pl from public.plays p
  where p.id = play_id and p.user_id = auth.uid() and p.slot = my_slot
    and p.kind = 'parada' and p.finished_at is null
    and p.started_at > now() - interval '40 minutes'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;

  insert into public.map_progress (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot for update;

  if stop_index < 0 or stop_index > mp.stops_done
     or stop_index >= public.stops_through_zone(mp.zones_unlocked) then
    return jsonb_build_object('ok', false, 'reason', 'locked', 'stops_done', mp.stops_done);
  end if;

  update public.plays set finished_at = now() where id = pl.id;

  -- ¿Es la última parada de su zona?
  for z in 1..30 loop
    zone_end := public.stops_through_zone(z);
    if stop_index < zone_end then
      is_final := stop_index = zone_end - 1;
      exit;
    end if;
  end loop;

  first_time := stop_index = mp.stops_done;
  replays := case when mp.replays_day = public.game_day() then mp.replays_today else 0 end;

  if first_time and stars_now >= 1 then
    if is_final then
      r_steps := 40 + 10 * stars_now;
      r_food := 3;
      r_coins := 3 + case when stars_now >= 3 then 2 else 0 end;
    else
      r_steps := 20 + 5 * stars_now;
      r_food := 1;
      r_coins := 1 + case when stars_now >= 3 then 1 else 0 end;
    end if;
  elsif not first_time and replays < 10 then
    r_steps := 2;
    replays := replays + 1;
  end if;

  update public.map_progress set
    stops_done = case when first_time and stars_now >= 1 then stops_done + 1 else stops_done end,
    stars = jsonb_set(stars, array[stop_index::text],
                      to_jsonb(greatest(coalesce((stars ->> stop_index::text)::integer, 0), stars_now))),
    replays_today = replays,
    replays_day = public.game_day(),
    updated_at = now()
  where user_id = auth.uid() and slot = my_slot
  returning * into mp;

  totals := public.give_rewards(r_steps, r_food, r_coins);
  if first_time and stars_now >= 1 then
    perform public.bump_missions('stop', 1);
  end if;

  return jsonb_build_object(
    'ok', true,
    'first_time', first_time and stars_now >= 1,
    'final', is_final,
    'stops_done', mp.stops_done,
    'zones_unlocked', mp.zones_unlocked,
    'stars', mp.stars,
    'steps_awarded', r_steps,
    'espigas_awarded', r_food,
    'talentos_awarded', r_coins
  ) || totals;
end;
$$;

-- Abre la zona siguiente: hay que terminar las zonas abiertas y pagar Talentos.
create or replace function public.unlock_zone()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  w public.wallets;
  my_slot text := public.save_slot();
  cost integer;
  zones integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select (value ->> 'unlock_cost')::integer, jsonb_array_length(value -> 'zone_stops')
    into cost, zones
  from public.app_config where key = 'map';

  insert into public.map_progress (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot for update;

  if mp.zones_unlocked >= zones then
    return jsonb_build_object('ok', false, 'reason', 'all_open');
  end if;
  if mp.stops_done < public.stops_through_zone(mp.zones_unlocked) then
    return jsonb_build_object('ok', false, 'reason', 'zone_not_done');
  end if;

  w := public.my_wallet();
  if w.talentos < cost then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'talentos', w.talentos, 'cost', cost);
  end if;

  update public.wallets set talentos = talentos - cost where user_id = w.user_id and slot = w.slot returning * into w;
  update public.map_progress set zones_unlocked = zones_unlocked + 1, updated_at = now()
  where user_id = auth.uid() and slot = my_slot
  returning * into mp;

  return jsonb_build_object('ok', true, 'zones_unlocked', mp.zones_unlocked, 'talentos', w.talentos, 'cost', cost);
end;
$$;

-- ---------------------------------------------------------------------------
-- Minijuegos del inicio (memoria, rompecabezas): unos pocos Pasos, con tope.
-- ---------------------------------------------------------------------------
create or replace function public.finish_minigame(play_id bigint, earned_stars integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  pl public.plays;
  my_slot text := public.save_slot();
  done_today integer;
  pts integer := 0;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into pl from public.plays p
  where p.id = play_id and p.user_id = auth.uid() and p.slot = my_slot
    and p.kind = 'minijuego' and p.finished_at is null
    and p.started_at > now() - interval '40 minutes'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;

  select count(*) into done_today from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and (p.finished_at at time zone 'America/Asuncion')::date = public.game_day();

  update public.plays set finished_at = now() where id = pl.id;

  if done_today < 5 then
    pts := 3 + 2 * least(greatest(earned_stars, 0), 3);
  end if;

  return jsonb_build_object('ok', true, 'steps_awarded', pts) || public.give_rewards(pts, 0, 0);
end;
$$;

-- ---------------------------------------------------------------------------
-- Permisos
-- ---------------------------------------------------------------------------
revoke execute on function public.my_wallet() from public, anon, authenticated;
revoke execute on function public.lamp_info(public.wallets) from public, anon, authenticated;
revoke execute on function public.give_rewards(integer, integer, integer, integer) from public, anon, authenticated;
revoke execute on function public.open_play(text[]) from public, anon, authenticated;
revoke execute on function public.stops_through_zone(integer) from public, anon, authenticated;
revoke execute on function public.mark_trivia_seen(bigint[]) from public, anon, authenticated;
revoke execute on function public.ensure_daily_missions() from public, anon, authenticated;
revoke execute on function public.bump_missions(text, integer, boolean) from public, anon, authenticated;

revoke execute on function public.start_play(text) from public, anon;
revoke execute on function public.get_my_save() from public, anon;
revoke execute on function public.read_bible_chapter() from public, anon;
revoke execute on function public.get_trivia_round(integer, text[], text[]) from public, anon;
revoke execute on function public.complete_stop(bigint, integer, integer) from public, anon;
revoke execute on function public.unlock_zone() from public, anon;
revoke execute on function public.finish_minigame(bigint, integer) from public, anon;
grant execute on function public.start_play(text) to authenticated;
grant execute on function public.get_my_save() to authenticated;
grant execute on function public.read_bible_chapter() to authenticated;
grant execute on function public.get_trivia_round(integer, text[], text[]) to authenticated;
grant execute on function public.complete_stop(bigint, integer, integer) to authenticated;
grant execute on function public.unlock_zone() to authenticated;
grant execute on function public.finish_minigame(bigint, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- Memoria y rompecabezas también para jóvenes y adultos (más difíciles).
-- ---------------------------------------------------------------------------
insert into public.games (id, name, enabled, age_groups, sort_order) values
  ('memoria',      'Memoria',      true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 10),
  ('rompecabezas', 'Rompecabezas', true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 20)
on conflict (id) do update set enabled = true, age_groups = excluded.age_groups;
