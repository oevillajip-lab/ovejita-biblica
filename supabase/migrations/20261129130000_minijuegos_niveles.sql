-- Minijuegos con niveles sin fin, mejoras compradas con Talentos y premios
-- con tope diario. Lecturas que dan Lámpara: varias por día (configurable).

insert into public.app_config (key, value) values
  ('minigames', '{
    "shop": {"honda": {"piedra": [15, 30, 50, 80]}},
    "caps": {"espigas_play": 5, "talentos_play": 3, "talentos_day": 12, "lamps_day": 2, "level_jump": 3}
  }'::jsonb),
  ('bible', '{"lamps_per_day": 3, "min_seconds": 40}'::jsonb)
on conflict (key) do update set value = excluded.value;

create table public.minigame_progress (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  game text not null,
  level integer not null default 1 check (level >= 1),
  best integer not null default 0,
  upgrades jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (user_id, slot, game)
);
alter table public.minigame_progress enable row level security;
revoke insert, update, delete on public.minigame_progress from anon, authenticated;
create policy "minigame_progress: ver el propio"
  on public.minigame_progress for select to authenticated
  using (user_id = (select auth.uid()));

alter table public.plays
  add column game text,
  add column got_espigas integer not null default 0,
  add column got_talentos integer not null default 0,
  add column got_lamps integer not null default 0;

alter table public.wallets add column bible_count integer not null default 0;

create or replace function public.get_minigames()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'progress', coalesce((
      select jsonb_object_agg(game, jsonb_build_object('level', level, 'best', best, 'upgrades', upgrades))
      from public.minigame_progress
      where user_id = auth.uid() and slot = public.save_slot()), '{}'::jsonb),
    'shop', (select value -> 'shop' from public.app_config where key = 'minigames')
  );
$$;

create or replace function public.buy_upgrade(p_game text, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  prices jsonb;
  tier integer;
  price integer;
  w public.wallets;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select value -> 'shop' -> p_game -> p_kind into prices from public.app_config where key = 'minigames';
  if prices is null then
    return jsonb_build_object('ok', false, 'reason', 'unknown');
  end if;
  insert into public.minigame_progress (user_id, slot, game) values (auth.uid(), my_slot, p_game)
  on conflict do nothing;
  select coalesce((upgrades ->> p_kind)::integer, 0) into tier
  from public.minigame_progress where user_id = auth.uid() and slot = my_slot and game = p_game for update;
  if tier >= jsonb_array_length(prices) then
    return jsonb_build_object('ok', false, 'reason', 'max');
  end if;
  price := (prices ->> tier)::integer;
  w := public.my_wallet();
  if w.talentos < price then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'price', price);
  end if;
  update public.wallets set talentos = talentos - price where user_id = w.user_id and slot = w.slot;
  update public.minigame_progress
    set upgrades = upgrades || jsonb_build_object(p_kind, tier + 1), updated_at = now()
    where user_id = auth.uid() and slot = my_slot and game = p_game;
  return jsonb_build_object('ok', true, 'tier', tier + 1) || public.give_rewards(0, 0, 0);
end;
$$;

create or replace function public.finish_minigame2(
  play_id bigint, earned_stars integer, p_game text,
  p_level integer, p_espigas integer, p_talentos integer, p_lamps integer default 0)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  pl public.plays;
  my_slot text := public.save_slot();
  caps jsonb;
  done_today integer;
  tal_today integer;
  lamps_today integer;
  pts integer := 0;
  esp integer;
  tal integer;
  lmp integer;
  cur integer;
  new_level integer;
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
  select value -> 'caps' into caps from public.app_config where key = 'minigames';

  select count(*), coalesce(sum(got_talentos), 0), coalesce(sum(got_lamps), 0)
    into done_today, tal_today, lamps_today
  from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and (p.finished_at at time zone 'America/Asuncion')::date = public.game_day();

  if done_today < 5 then
    pts := 3 + 2 * least(greatest(earned_stars, 0), 3);
  end if;
  esp := least(greatest(p_espigas, 0), (caps ->> 'espigas_play')::integer);
  tal := least(greatest(p_talentos, 0), (caps ->> 'talentos_play')::integer,
               greatest(0, (caps ->> 'talentos_day')::integer - tal_today));
  lmp := least(greatest(p_lamps, 0), 1, greatest(0, (caps ->> 'lamps_day')::integer - lamps_today));

  update public.plays
    set finished_at = now(), game = p_game, got_espigas = esp, got_talentos = tal, got_lamps = lmp
    where id = pl.id;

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

-- Leer (o ver una historia) da una Lámpara varias veces por día.
create or replace function public.read_bible_chapter()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  per_day integer;
  used integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  w := public.my_wallet();
  perform public.bump_missions('bible', 1);
  select coalesce((value ->> 'lamps_per_day')::integer, 1) into per_day from public.app_config where key = 'bible';
  used := case when w.bible_day = public.game_day() then w.bible_count else 0 end;
  if used >= per_day then
    return jsonb_build_object('ok', true, 'lamps_awarded', 0, 'reads_left', 0) || public.lamp_info(w);
  end if;
  update public.wallets set bible_day = public.game_day(), bible_count = used + 1
    where user_id = w.user_id and slot = w.slot;
  return jsonb_build_object('ok', true, 'lamps_awarded', 1, 'reads_left', per_day - used - 1)
         || public.give_rewards(0, 0, 0, 1);
end;
$$;

create or replace function public.bible_reads_left()
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  per_day integer;
begin
  if auth.uid() is null then return 0; end if;
  select * into w from public.wallets where user_id = auth.uid() and slot = public.save_slot();
  select coalesce((value ->> 'lamps_per_day')::integer, 1) into per_day from public.app_config where key = 'bible';
  return greatest(0, per_day - case when w.bible_day = public.game_day() then w.bible_count else 0 end);
end;
$$;

revoke execute on function public.get_minigames() from public, anon;
revoke execute on function public.buy_upgrade(text, text) from public, anon;
revoke execute on function public.finish_minigame2(bigint, integer, text, integer, integer, integer, integer) from public, anon;
revoke execute on function public.bible_reads_left() from public, anon;
grant execute on function public.get_minigames() to authenticated;
grant execute on function public.buy_upgrade(text, text) to authenticated;
grant execute on function public.finish_minigame2(bigint, integer, text, integer, integer, integer, integer) to authenticated;
grant execute on function public.bible_reads_left() to authenticated;

-- Minijuegos del inicio.
update public.games set enabled = false where id = 'oveja_perdida';
insert into public.games (id, name, enabled, age_groups, sort_order) values
  ('honda',      'La honda de David',   true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 30),
  ('corredora',  'La ovejita corredora', true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 32),
  ('rebano',     'Junta tu rebaño',      true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 34),
  ('viajera',    'La ovejita viajera',   true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 36),
  ('salta',      '¡Salta!',              true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 38),
  ('bloques',    'Bloques del templo',   true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 40),
  ('encuentra',  '¿Dónde está la ovejita?', true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 42),
  ('laberinto',  'El laberinto',         true, '{kids_3_6,kids_7_11,teens_12_17,adults}', 44)
on conflict (id) do update set enabled = true, name = excluded.name, sort_order = excluded.sort_order;
