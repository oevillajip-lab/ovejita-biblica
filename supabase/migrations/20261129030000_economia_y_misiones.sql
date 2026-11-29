-- Economía del juego y misiones diarias.
--
--   Pasos     Experiencia. Solo suben y marcan el nivel (Corderito ... Pastor).
--   Espigas   Alimento de la ovejita. Se ganan con misiones y se usan para darle de comer.
--   Talentos  Monedas. Se gastan para avanzar en el mapa y otras cosas
--             (a futuro también se podrán comprar).
--
-- Todo lo da y lo descuenta el servidor; la app solo puede leer.
-- Los nombres que ve el jugador están en app_config.economy.

-- ---------------------------------------------------------------------------
-- Día de juego (las misiones cambian a medianoche de Paraguay)
-- ---------------------------------------------------------------------------
create or replace function public.game_day()
returns date
language sql
stable
set search_path = ''
as $$
  select (now() at time zone 'America/Asuncion')::date;
$$;

-- ---------------------------------------------------------------------------
-- Pasos y nivel
-- ---------------------------------------------------------------------------
create table public.player_progress (
  user_id uuid primary key references auth.users (id) on delete cascade,
  steps integer not null default 0 check (steps >= 0),
  updated_at timestamptz not null default now()
);

alter table public.player_progress enable row level security;
revoke insert, update, delete on public.player_progress from anon, authenticated;

create policy "player_progress: ver el propio"
  on public.player_progress for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- El nivel L empieza en 50 * L * (L - 1) Pasos (2 = 100, 3 = 300, 4 = 600...).
create or replace function public.level_for_steps(s integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(1, floor((1 + sqrt(1 + greatest(s, 0) / 12.5)) / 2)::integer);
$$;

-- ---------------------------------------------------------------------------
-- Billetera: Talentos (antes "balance") y Espigas
-- ---------------------------------------------------------------------------
alter table public.wallets rename column balance to talentos;
alter table public.wallets add column espigas integer not null default 5 check (espigas >= 0);
-- Lo ganado antes en la trivia eran Pasos de prueba: se empieza de cero.
update public.wallets set talentos = 0;
-- Además de RLS, la app no tiene permiso de escritura sobre la billetera.
revoke insert, update, delete on public.wallets from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Premios (uso interno del servidor)
-- ---------------------------------------------------------------------------
create or replace function public.give_rewards(p_steps integer, p_espigas integer, p_talentos integer)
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

  insert into public.player_progress (user_id, steps) values (auth.uid(), greatest(p_steps, 0))
  on conflict (user_id) do update
    set steps = public.player_progress.steps + greatest(p_steps, 0), updated_at = now()
  returning steps into total_steps;

  insert into public.wallets (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  update public.wallets
    set espigas = espigas + greatest(p_espigas, 0),
        talentos = talentos + greatest(p_talentos, 0)
    where user_id = auth.uid()
    returning * into w;

  return jsonb_build_object(
    'steps', total_steps,
    'level', public.level_for_steps(total_steps),
    'espigas', w.espigas,
    'talentos', w.talentos
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Misiones diarias
-- ---------------------------------------------------------------------------
create table public.mission_templates (
  id text primary key,
  kind text not null check (kind in ('trivia_answer', 'trivia_correct', 'trivia_streak', 'feed')),
  goal integer not null check (goal > 0),
  title text not null,
  reward_steps integer not null default 0,
  reward_espigas integer not null default 0,
  reward_talentos integer not null default 0,
  age_groups public.age_group[] not null default '{kids_3_6,kids_7_11,teens_12_17,adults}',
  enabled boolean not null default true
);

alter table public.mission_templates enable row level security;

create policy "mission_templates: lectura pública"
  on public.mission_templates for select
  to authenticated
  using (enabled);

revoke insert, update, delete on public.mission_templates from anon, authenticated;

create table public.daily_missions (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  template_id text not null references public.mission_templates (id),
  progress integer not null default 0,
  claimed_at timestamptz,
  primary key (user_id, day, template_id)
);

alter table public.daily_missions enable row level security;
revoke insert, update, delete on public.daily_missions from anon, authenticated;

create policy "daily_missions: ver las propias"
  on public.daily_missions for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- Asigna las 3 misiones del día si todavía no tiene (una por tipo, al azar,
-- según su rango de edad).
create or replace function public.ensure_daily_missions()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_age public.age_group;
begin
  if auth.uid() is null then
    return;
  end if;
  if exists (select 1 from public.daily_missions where user_id = auth.uid() and day = public.game_day()) then
    return;
  end if;

  select age_group into my_age from public.profiles where user_id = auth.uid();

  insert into public.daily_missions (user_id, day, template_id)
  select auth.uid(), public.game_day(), t.id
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

-- Avanza las misiones de un tipo. Con absolute = true, el avance es el valor
-- más alto alcanzado (para rachas).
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
    and dm.day = public.game_day()
    and dm.claimed_at is null
    and t.kind = p_kind;
end;
$$;

-- Misiones de hoy para la app.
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
      'reward_talentos', t.reward_talentos
    ) order by t.kind)
    from public.daily_missions dm
    join public.mission_templates t on t.id = dm.template_id
    where dm.user_id = auth.uid() and dm.day = public.game_day()
  ), '[]'::jsonb);
end;
$$;

-- Cobrar el premio de una misión cumplida.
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
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into dm from public.daily_missions
  where user_id = auth.uid() and day = public.game_day() and template_id = mission_id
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
  where user_id = auth.uid() and day = dm.day and template_id = mission_id;

  totals := public.give_rewards(t.reward_steps, t.reward_espigas, t.reward_talentos);
  return jsonb_build_object(
    'ok', true,
    'reward_steps', t.reward_steps,
    'reward_espigas', t.reward_espigas,
    'reward_talentos', t.reward_talentos
  ) || totals;
end;
$$;

-- ---------------------------------------------------------------------------
-- Hambre y dar de comer
-- La panza se vacía sola: +4 de hambre por hora (llena -> vacía en ~25 h).
-- Cada espiga baja 34 de hambre (3 espigas la llenan).
-- ---------------------------------------------------------------------------
create or replace function public.mascot_hunger_now(m public.mascots)
returns integer
language sql
stable
set search_path = ''
as $$
  select least(100, m.hunger + floor(
    extract(epoch from (now() - coalesce(m.last_fed_at, m.created_at))) / 3600 * 4
  )::integer);
$$;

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

  insert into public.wallets (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  select * into w from public.wallets where user_id = auth.uid() for update;
  if w.espigas < 1 then
    return jsonb_build_object('ok', false, 'reason', 'no_food', 'espigas', w.espigas);
  end if;

  hunger_now := public.mascot_hunger_now(m);
  if hunger_now <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'full', 'hunger', 0, 'espigas', w.espigas);
  end if;

  new_hunger := greatest(0, hunger_now - 34);
  update public.mascots set hunger = new_hunger, last_fed_at = now() where user_id = auth.uid();
  update public.wallets set espigas = espigas - 1 where user_id = auth.uid() returning * into w;

  perform public.bump_missions('feed', 1);

  return jsonb_build_object('ok', true, 'hunger', new_hunger, 'espigas', w.espigas, 'last_fed_at', now());
end;
$$;

-- ---------------------------------------------------------------------------
-- Trivia: ahora da Pasos (experiencia), Espigas y avanza las misiones
--   Acierto: 10 Pasos + 2 por cada acierto seguido (hasta +10), y 1 Espiga
--            (hasta 10 Espigas por día con la trivia).
--   Error:   2 Pasos.
-- ---------------------------------------------------------------------------
alter table public.trivia_stats
  add column espigas_today integer not null default 0,
  add column espigas_day date;

create or replace function public.answer_trivia(question_id bigint, choice smallint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.trivia_questions;
  st public.trivia_stats;
  is_correct boolean;
  new_streak integer;
  pts integer;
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

  is_correct := choice = q.correct_index;

  insert into public.trivia_stats (user_id) values (auth.uid()) on conflict (user_id) do nothing;
  select * into st from public.trivia_stats where user_id = auth.uid() for update;

  new_streak := case when is_correct then st.current_streak + 1 else 0 end;
  pts := case when is_correct then 10 + 2 * least(new_streak - 1, 5) else 2 end;

  food_today := case when st.espigas_day = public.game_day() then st.espigas_today else 0 end;
  if is_correct and food_today < food_daily_cap then
    food := 1;
  end if;

  update public.trivia_stats set
    espigas_today = food_today + food,
    espigas_day = public.game_day(),
    answered = answered + 1,
    correct = correct + case when is_correct then 1 else 0 end,
    current_streak = new_streak,
    best_streak = greatest(best_streak, new_streak),
    steps_earned_total = steps_earned_total + pts,
    updated_at = now()
  where user_id = auth.uid();

  totals := public.give_rewards(pts, food, 0);

  perform public.bump_missions('trivia_answer', 1);
  if is_correct then
    perform public.bump_missions('trivia_correct', 1);
    perform public.bump_missions('trivia_streak', new_streak, true);
  end if;

  return jsonb_build_object(
    'ok', true,
    'correct', is_correct,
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
-- Permisos: la app solo puede llamar a las funciones públicas
-- ---------------------------------------------------------------------------
revoke execute on function public.give_rewards(integer, integer, integer) from public, anon, authenticated;
revoke execute on function public.ensure_daily_missions() from public, anon, authenticated;
revoke execute on function public.bump_missions(text, integer, boolean) from public, anon, authenticated;
revoke execute on function public.mascot_hunger_now(public.mascots) from public, anon, authenticated;

revoke execute on function public.get_daily_missions() from public, anon;
revoke execute on function public.claim_mission(text) from public, anon;
revoke execute on function public.feed_mascot() from public, anon;
revoke execute on function public.answer_trivia(bigint, smallint) from public, anon;
grant execute on function public.get_daily_missions() to authenticated;
grant execute on function public.claim_mission(text) to authenticated;
grant execute on function public.feed_mascot() to authenticated;
grant execute on function public.answer_trivia(bigint, smallint) to authenticated;

-- ---------------------------------------------------------------------------
-- Misiones iniciales
-- ---------------------------------------------------------------------------
insert into public.mission_templates (id, kind, goal, title, reward_steps, reward_espigas, reward_talentos, age_groups) values
  ('responder_5',  'trivia_answer',  5,  'Responde 5 preguntas',       15, 2, 0, '{kids_7_11,teens_12_17,adults}'),
  ('responder_10', 'trivia_answer',  10, 'Responde 10 preguntas',      25, 3, 1, '{kids_7_11,teens_12_17,adults}'),
  ('acertar_3',    'trivia_correct', 3,  'Acierta 3 preguntas',        20, 2, 0, '{kids_7_11,teens_12_17,adults}'),
  ('acertar_8',    'trivia_correct', 8,  'Acierta 8 preguntas',        40, 3, 2, '{kids_7_11,teens_12_17,adults}'),
  ('racha_3',      'trivia_streak',  3,  'Acierta 3 seguidas',         25, 2, 1, '{kids_7_11,teens_12_17,adults}'),
  ('racha_5',      'trivia_streak',  5,  'Acierta 5 seguidas',         40, 3, 2, '{kids_7_11,teens_12_17,adults}'),
  ('comer_1',      'feed',           1,  'Dale de comer a tu ovejita', 10, 0, 1, '{kids_3_6,kids_7_11,teens_12_17,adults}'),
  ('comer_2',      'feed',           2,  'Dale de comer 2 veces',      15, 1, 2, '{kids_3_6,kids_7_11,teens_12_17,adults}')
on conflict (id) do nothing;

-- Nombres que ve el jugador (se pueden cambiar sin publicar otra versión).
insert into public.app_config (key, value, description) values
  ('economy',
   '{"steps": "Pasos", "steps_long": "Pasos del Peregrino", "food": "Espigas", "coins": "Talentos",
     "levels": ["Corderito", "Oyente", "Caminante", "Peregrino", "Explorador", "Sembrador", "Pescador", "Mensajero", "Sabio", "Pastor"]}',
   'Nombres de Pasos (experiencia), alimento, monedas y de cada nivel.')
on conflict (key) do update set value = excluded.value, description = excluded.description;

delete from public.app_config where key = 'currency';
