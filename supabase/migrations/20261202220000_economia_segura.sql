-- Economía segura (etapa 0). Cierra los agujeros del análisis:
--  * La trivia: cada pregunta servida se responde una sola vez y una partida
--    tiene un tope de respuestas.
--  * Minijuegos: el juego tiene que existir (y no ser la trivia), las
--    estrellas valen de 0 a 3 también para la maratón y la Lámpara solo sale
--    si el sorteo del servidor la dio.
--  * Sin conexión: los topes del día son del día en que llega la partida (no
--    de la fecha del teléfono), no da Lámparas, no suma a maratones ni lleva
--    el multiplicador. Una partida que ya se cerró con conexión no se cobra
--    de nuevo ni levanta sospecha.
--  * Desafíos: abandonar sin haber jugado no regala la perla; el empate en
--    cero no da premio; el tiempo de un minijuego no puede ser menor que el
--    que midió el servidor.
--  * Cambiar de edad: sin PIN solo el primer día y, después, una vez cada
--    unos días (los probadores no tienen espera).
--  * Biblia: la lectura vieja sin reloj se cierra; el capítulo tiene que
--    existir y el tiempo depende de su largo.
--  * Mapa: una parada no se puede cerrar en menos de unos segundos.
--  * Alta: el teléfono ya no elige el hambre de la ovejita ni los datos
--    internos del cumpleaños.
--  * Todos los valores de la economía quedan en app_config 'economia'.

-- ---------------------------------------------------------------------------
-- Valores de la economía (se cambian sin compilar).
insert into public.app_config (key, value) values ('economia', $${
  "_ayuda": "Valores de la economía. Se cambian aquí, sin compilar.",
  "lamparas": {"max": 5, "recarga_min": 30},
  "trivia": {"pasos_primer_acierto": 10, "pasos_racha": 2, "racha_max": 5,
             "pasos_repetida": 1, "espigas_dia": 10, "respuestas_por_partida": 15},
  "paradas": {"segundos_min": 10,
              "pasos": 20, "pasos_estrella": 5, "espigas": 1, "talentos": 1, "talentos_3": 1,
              "final_pasos": 40, "final_pasos_estrella": 10, "final_espigas": 3,
              "final_talentos": 3, "final_talentos_3": 2,
              "repeticiones_dia": 10, "pasos_repeticion": 2},
  "minijuegos": {"partidas_con_pasos": 5, "pasos": 3, "pasos_estrella": 2},
  "lectura": {"palabras_por_segundo": 8, "segundos_min": 20, "segundos_max": 300,
              "segundos_historia": 20},
  "edad": {"horas_sin_pin": 24, "dias_entre_cambios": 7},
  "desafios": {"abandono_min_preguntas": 3,
               "abandono_min_segundos": {"honda": 30, "rebano": 30, "memoria": 15,
                                         "laberinto": 15, "bloques": 30},
               "tolerancia_tiempo_seg": 15}
}$$::jsonb)
on conflict (key) do nothing;

-- Premios de desafío: lo que se lleva el que ganó porque el otro abandonó
-- sin jugar (sin perla).
update public.app_config
  set value = jsonb_set(value, '{premios,abandono}', '{"espigas": 3}'::jsonb, true)
  where key = 'desafios' and not (value -> 'premios' ? 'abandono');

-- Un número de la economía (con su valor por defecto si falta).
create or replace function public._eco(p_ruta text[], p_defecto numeric)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select (c.value #>> p_ruta)::numeric
                   from public.app_config c where c.key = 'economia'), p_defecto);
$$;
revoke execute on function public._eco(text[], numeric) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Lámparas: máximo y recarga desde la economía.
create or replace function public.my_wallet()
returns public.wallets
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  gained integer;
  refill interval := make_interval(mins => public._eco('{lamparas,recarga_min}', 30)::integer);
  lamps_max integer := public._eco('{lamparas,max}', 5)::integer;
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
    'lamps_max', public._eco('{lamparas,max}', 5)::integer,
    'next_lamp_in', case when w.lamps >= public._eco('{lamparas,max}', 5)::integer then null
                         else greatest(0, public._eco('{lamparas,recarga_min}', 30)::integer * 60
                                          - floor(extract(epoch from (now() - w.lamps_at)))::integer) end
  );
$$;

create or replace function public.start_play(p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  play_id bigint;
  tester boolean := public.is_tester();
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_kind not in ('parada', 'trivia', 'girar', 'minijuego') then
    return jsonb_build_object('ok', false, 'reason', 'bad_kind');
  end if;

  w := public.my_wallet();
  if w.lamps < 1 and not tester then
    return jsonb_build_object('ok', false, 'reason', 'no_lamps') || public.lamp_info(w);
  end if;

  if not tester then
    update public.wallets set
      lamps = lamps - 1,
      lamps_at = case when lamps >= public._eco('{lamparas,max}', 5)::integer then now() else lamps_at end
    where user_id = w.user_id and slot = w.slot
    returning * into w;
  end if;

  insert into public.plays (user_id, slot, kind) values (auth.uid(), w.slot, p_kind)
  returning id into play_id;

  perform public.bump_missions('play', 1);

  return jsonb_build_object('ok', true, 'play_id', play_id, 'tester', tester) || public.lamp_info(w);
end;
$$;

create or replace function public.give_rewards(p_steps integer, p_espigas integer, p_talentos integer,
                                               p_lamps integer default 0)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  total_steps integer;
  w public.wallets;
  tope integer := coalesce((public.lamparas_cfg() ->> 'tope')::integer, 12);
  lamps_max integer := public._eco('{lamparas,max}', 5)::integer;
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
        lamps = least(greatest(tope, lamps), lamps + greatest(p_lamps, 0)),
        lamps_at = case when lamps + greatest(p_lamps, 0) >= lamps_max then now() else lamps_at end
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
-- Partidas: el día del premio es el del servidor cuando se cobra.
alter table public.plays
  add column premio_dia date,
  add column respuestas integer not null default 0;

-- Minijuego. p_en_linea = false cuando llega por la carga sin conexión.
drop function public._finish_minigame(bigint, timestamptz, integer, text, integer, integer, integer, integer);
create function public._finish_minigame(p_play_id bigint, p_finished timestamptz, earned_stars integer,
                                        p_game text, p_level integer, p_espigas integer,
                                        p_talentos integer, p_lamps integer,
                                        p_en_linea boolean default true)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  day date := public.game_day();
  caps jsonb;
  done_today integer;
  tal_today integer;
  esp_today integer;
  sorteo boolean;
  stars integer := least(greatest(coalesce(earned_stars, 0), 0), 3);
  pts integer := 0;
  esp integer;
  tal integer;
  lmp integer := 0;
  cur integer;
  new_level integer;
  mult numeric := 1;
  v_game text := left(coalesce(p_game, ''), 40);
begin
  -- El juego tiene que existir, ser un minijuego y estar disponible.
  if v_game = 'trivia' or not exists (select 1 from public.games g where g.id = v_game) then
    update public.plays set finished_at = p_finished, game = v_game, premio_dia = day where id = p_play_id;
    return jsonb_build_object('ok', false, 'reason', 'juego_invalido');
  end if;
  if exists (select 1 from public.games g where g.id = v_game and g.estado <> 'disponible') then
    update public.plays set finished_at = p_finished, game = v_game, premio_dia = day where id = p_play_id;
    return jsonb_build_object('ok', false, 'reason', 'juego_no_disponible');
  end if;
  select value -> 'caps' into caps from public.app_config where key = 'minigames';

  -- Topes del día: cuenta lo cobrado hoy (día del servidor), sin importar
  -- la fecha que diga el teléfono.
  select count(*), coalesce(sum(got_talentos), 0), coalesce(sum(got_espigas), 0)
    into done_today, tal_today, esp_today
  from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and coalesce(p.premio_dia, (p.finished_at at time zone 'America/Asuncion')::date) = day;
  select lamp_drop into sorteo from public.plays where id = p_play_id;

  if done_today < public._eco('{minijuegos,partidas_con_pasos}', 5) then
    pts := public._eco('{minijuegos,pasos}', 3)::integer
           + public._eco('{minijuegos,pasos_estrella}', 2)::integer * stars;
  end if;
  esp := least(greatest(coalesce(p_espigas, 0), 0), (caps ->> 'espigas_play')::integer,
               greatest(0, coalesce((caps ->> 'espigas_day')::integer, 25) - esp_today));
  tal := least(greatest(coalesce(p_talentos, 0), 0), (caps ->> 'talentos_play')::integer,
               greatest(0, (caps ->> 'talentos_day')::integer - tal_today));
  -- La Lámpara solo si el sorteo del servidor la dio (y con conexión).
  if p_en_linea and sorteo is true then
    lmp := least(greatest(coalesce(p_lamps, 0), 0), 1,
                 greatest(0, coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2)
                             - public._lamparas_juego_hoy(p_play_id)));
  end if;

  update public.plays
    set finished_at = p_finished, game = v_game, premio_dia = day,
        got_espigas = esp, got_talentos = tal, got_lamps = lmp
    where id = p_play_id;

  insert into public.minigame_progress (user_id, slot, game) values (auth.uid(), my_slot, v_game)
  on conflict do nothing;
  select level into cur from public.minigame_progress
  where user_id = auth.uid() and slot = my_slot and game = v_game for update;
  -- No se puede saltar más de unos pocos niveles por partida.
  new_level := greatest(cur, least(greatest(coalesce(p_level, 1), 1), cur + (caps ->> 'level_jump')::integer));
  update public.minigame_progress
    set level = new_level, best = greatest(best, new_level), updated_at = now()
    where user_id = auth.uid() and slot = my_slot and game = v_game;

  -- Maratón y multiplicador: solo con conexión (la hora es la del servidor).
  if p_en_linea then
    perform public._evento_sumar(v_game, stars + 1);
    mult := public._evento_mult(v_game);
  end if;
  pts := round(pts * mult);
  esp := round(esp * mult);
  tal := round(tal * mult);

  return jsonb_build_object('ok', true, 'steps_awarded', pts, 'espigas_awarded', esp,
                            'talentos_awarded', tal, 'lamps_awarded', lmp, 'level', new_level,
                            'multiplicador', mult)
         || public.give_rewards(pts, esp, tal, lmp);
end;
$$;
revoke execute on function public._finish_minigame(bigint, timestamptz, integer, text, integer, integer, integer, integer, boolean)
  from public, anon, authenticated;

-- Parada del mapa.
drop function public._complete_stop(bigint, timestamptz, integer, integer);
create function public._complete_stop(p_play_id bigint, p_finished timestamptz, stop_index integer,
                                      earned_stars integer, p_en_linea boolean default true)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  my_slot text := public.save_slot();
  stars_now integer := least(greatest(coalesce(earned_stars, 0), 0), 3);
  day date := public.game_day();
  first_time boolean;
  is_final boolean := false;
  zone_end integer;
  r_steps integer := 0;
  r_food integer := 0;
  r_coins integer := 0;
  replays integer;
  mult numeric := 1;
  totals jsonb;
begin
  insert into public.map_progress (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot for update;

  if stop_index is null or stop_index < 0 or stop_index > mp.stops_done
     or stop_index >= public.stops_through_zone(mp.zones_unlocked) then
    return jsonb_build_object('ok', false, 'reason', 'locked', 'stops_done', mp.stops_done);
  end if;

  update public.plays set finished_at = p_finished, premio_dia = day where id = p_play_id;

  -- ¿Es la última parada de su zona?
  for z in 1..30 loop
    zone_end := public.stops_through_zone(z);
    if stop_index < zone_end then
      is_final := stop_index = zone_end - 1;
      exit;
    end if;
  end loop;

  first_time := stop_index = mp.stops_done;
  replays := case when mp.replays_day = day then mp.replays_today else 0 end;

  if first_time and stars_now >= 1 then
    if is_final then
      r_steps := public._eco('{paradas,final_pasos}', 40)::integer
                 + public._eco('{paradas,final_pasos_estrella}', 10)::integer * stars_now;
      r_food := public._eco('{paradas,final_espigas}', 3)::integer;
      r_coins := public._eco('{paradas,final_talentos}', 3)::integer
                 + case when stars_now >= 3 then public._eco('{paradas,final_talentos_3}', 2)::integer else 0 end;
    else
      r_steps := public._eco('{paradas,pasos}', 20)::integer
                 + public._eco('{paradas,pasos_estrella}', 5)::integer * stars_now;
      r_food := public._eco('{paradas,espigas}', 1)::integer;
      r_coins := public._eco('{paradas,talentos}', 1)::integer
                 + case when stars_now >= 3 then public._eco('{paradas,talentos_3}', 1)::integer else 0 end;
    end if;
  elsif not first_time and replays < public._eco('{paradas,repeticiones_dia}', 10) then
    r_steps := public._eco('{paradas,pasos_repeticion}', 2)::integer;
    replays := replays + 1;
  end if;

  update public.map_progress set
    stops_done = case when first_time and stars_now >= 1 then stops_done + 1 else stops_done end,
    stars = jsonb_set(stars, array[stop_index::text],
                      to_jsonb(greatest(coalesce((stars ->> stop_index::text)::integer, 0), stars_now))),
    replays_today = replays,
    replays_day = day,
    updated_at = now()
  where user_id = auth.uid() and slot = my_slot
  returning * into mp;

  -- El multiplicador de la aventura vale con conexión.
  if p_en_linea then
    mult := public._evento_mult('aventura');
  end if;
  r_steps := round(r_steps * mult);
  r_food := round(r_food * mult);
  r_coins := round(r_coins * mult);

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
    'talentos_awarded', r_coins,
    'multiplicador', mult
  ) || totals;
end;
$$;
revoke execute on function public._complete_stop(bigint, timestamptz, integer, integer, boolean)
  from public, anon, authenticated;

-- Cerrar una parada con conexión: no antes de unos segundos.
create or replace function public.complete_stop(play_id bigint, stop_index integer, earned_stars integer)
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
  res := public._complete_stop(pl.id, now(), stop_index, earned_stars, true);
  if coalesce((res ->> 'ok')::boolean, false) and pl.lamp_drop is true
     and public._lamparas_juego_hoy(pl.id)
         < coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2) then
    update public.plays set got_lamps = 1 where id = pl.id;
    res := res || jsonb_build_object('lamps_awarded', 1) || public.give_rewards(0, 0, 0, 1);
  end if;
  return res;
end;
$$;

create or replace function public.finish_minigame2(play_id bigint, earned_stars integer, p_game text,
                                                   p_level integer, p_espigas integer, p_talentos integer,
                                                   p_lamps integer default 0)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  pl public.plays;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into pl from public.plays p
  where p.id = play_id and p.user_id = auth.uid() and p.slot = public.save_slot()
    and p.kind = 'minijuego' and p.finished_at is null
    and p.started_at > now() - interval '40 minutes'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;
  return public._finish_minigame(pl.id, now(), earned_stars, p_game, p_level,
                                 p_espigas, p_talentos, p_lamps, true);
end;
$$;

-- ---------------------------------------------------------------------------
-- Trivia: cada pregunta servida se responde una vez.
alter table public.trivia_seen add column respondida boolean not null default false;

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
    set times = public.trivia_seen.times + 1, last_seen = now(), respondida = false;
$$;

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
  v_play bigint;
  v_juego text;
  v_respuestas integer;
  mult numeric;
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
  -- Ya respondida en esta entrega: no se puede volver a responder.
  if seen.respondida then
    return jsonb_build_object('ok', false, 'reason', 'ya_respondida');
  end if;
  v_play := public.open_play(array['trivia', 'girar', 'parada']);
  if v_play is null then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;
  -- Una partida (una Lámpara) tiene un tope de respuestas.
  update public.plays set respuestas = respuestas + 1 where id = v_play
    returning respuestas into v_respuestas;
  if v_respuestas > public._eco('{trivia,respuestas_por_partida}', 15) then
    return jsonb_build_object('ok', false, 'reason', 'partida_llena');
  end if;
  select case p.kind when 'parada' then 'aventura' else p.kind end into v_juego
  from public.plays p where p.id = v_play;

  is_correct := choice = q.correct_index;
  first_correct := is_correct and not seen.correct_once;

  insert into public.trivia_stats (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into st from public.trivia_stats where user_id = auth.uid() and slot = my_slot for update;

  new_streak := case when is_correct then st.current_streak + 1 else 0 end;
  if first_correct then
    pts := public._eco('{trivia,pasos_primer_acierto}', 10)::integer
           + public._eco('{trivia,pasos_racha}', 2)::integer
             * least(new_streak - 1, public._eco('{trivia,racha_max}', 5)::integer);
  elsif is_correct then
    pts := public._eco('{trivia,pasos_repetida}', 1)::integer;
  end if;

  food_today := case when st.espigas_day = public.game_day() then st.espigas_today else 0 end;
  if first_correct and food_today < public._eco('{trivia,espigas_dia}', 10) then
    food := 1;
  end if;

  update public.trivia_seen set correct_once = correct_once or is_correct, respondida = true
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

  -- Maratón: cuenta lo ganado sin el multiplicador; el premio sí lo lleva.
  perform public._evento_sumar(v_juego, pts);
  mult := public._evento_mult(v_juego);
  pts := round(pts * mult);
  food := round(food * mult);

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
    'espigas_awarded', food,
    'multiplicador', mult
  ) || totals;
end;
$$;

-- ---------------------------------------------------------------------------
-- Partidas sin conexión.
create or replace function public.sync_offline(p_events jsonb, p_wallet jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb;
  my_slot text := public.save_slot();
  tester boolean := public.is_tester();
  e jsonb;
  prev public.offline_events;
  cid text;
  k text;
  st timestamptz;
  fin timestamptz;
  min_secs integer;
  w public.wallets;
  pid bigint;
  own_play bigint;
  ya_cerrada boolean;
  res jsonb;
  ok boolean;
  why text;
  suspicious text[] := '{}';
  results jsonb := '[]'::jsonb;
  accepted_count integer := 0;
  suspect_reasons constant text[] :=
    array['futuro', 'demasiado_rapido', 'superpuesto', 'id_reusado', 'tipo_invalido', 'formato_invalido'];
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select value into cfg from public.app_config where key = 'offline';

  if jsonb_typeof(p_events) <> 'array' then
    return jsonb_build_object('ok', false, 'reason', 'bad_events');
  end if;
  if jsonb_array_length(p_events) > (cfg ->> 'max_por_envio')::integer then
    insert into public.cheat_alerts (user_id, slot, reason, detail)
    values (auth.uid(), my_slot, 'demasiadas_partidas',
            jsonb_build_object('cantidad', jsonb_array_length(p_events)));
  end if;

  -- De la más vieja a la más nueva (así las paradas quedan en orden).
  for e in
    select x from jsonb_array_elements(p_events) with ordinality as t(x, n)
    order by (x ->> 'finished_at') nulls last, n
    limit (cfg ->> 'max_por_envio')::integer
  loop
    ok := false;
    why := null;
    res := null;
    cid := left(coalesce(e ->> 'id', ''), 64);
    k := e ->> 'kind';

    -- Reenvío de una partida ya recibida: mismo resultado, sin premiar dos
    -- veces. Si el contenido cambió, alguien reusó el id.
    select * into prev from public.offline_events
      where user_id = auth.uid() and client_id = cid;
    if found then
      if prev.payload = e then
        results := results || jsonb_build_object(
          'id', cid, 'ok', prev.accepted, 'reason', prev.reason, 'result', prev.result);
      else
        suspicious := array_append(suspicious, 'id_reusado');
        results := results || jsonb_build_object('id', cid, 'ok', false, 'reason', 'id_reusado');
      end if;
      continue;
    end if;

    begin
      own_play := null;
      ya_cerrada := false;
      if k in ('parada', 'minijuego') and e ? 'play_id' then
        select p.id, p.finished_at is not null into own_play, ya_cerrada from public.plays p
        where p.id = (e ->> 'play_id')::bigint and p.user_id = auth.uid()
          and p.slot = my_slot and p.kind = k
          and p.started_at > now() - interval '2 days'
        for update;
      end if;
      st := (e ->> 'started_at')::timestamptz;
      fin := (e ->> 'finished_at')::timestamptz;
      min_secs := (cfg -> 'min_segundos' ->> k)::integer;

      if coalesce(ya_cerrada, false) then
        -- Se cerró con conexión y solo se perdió la respuesta: ya cobrada.
        why := 'ya_recibida';
      elsif char_length(cid) < 8 or st is null or fin is null then
        why := 'formato_invalido';
      elsif k not in ('parada', 'minijuego', 'biblia') or min_secs is null then
        why := 'tipo_invalido';
      elsif fin > now() + interval '2 minutes' or st > fin then
        why := 'futuro';
      elsif st < now() - make_interval(days => (cfg ->> 'dias_max')::integer) then
        why := 'muy_viejo';
      elsif extract(epoch from fin - st) < min_secs then
        why := 'demasiado_rapido';
      elsif fin - st > make_interval(mins => (cfg ->> 'max_minutos')::integer) then
        why := 'demasiado_largo';
      elsif k in ('parada', 'minijuego') and exists (
        select 1 from public.plays p
        where p.user_id = auth.uid() and p.slot = my_slot
          and p.kind in ('parada', 'minijuego')
          and p.id is distinct from own_play
          and tstzrange(p.started_at, coalesce(p.finished_at, p.started_at + interval '40 minutes'))
              && tstzrange(st, fin)
      ) then
        why := 'superpuesto';
      end if;

      if why is null and k in ('parada', 'minijuego') then
        -- Gasta una Lámpara como al empezar con conexión (salvo que la
        -- partida haya empezado con conexión y ya la haya pagado).
        w := public.my_wallet();
        if own_play is null and w.lamps < 1 and not tester then
          why := 'sin_lamparas';
        else
          if own_play is not null then
            pid := own_play;
          elsif not tester then
            update public.wallets set
              lamps = lamps - 1,
              lamps_at = case when lamps >= public._eco('{lamparas,max}', 5)::integer then now() else lamps_at end
            where user_id = w.user_id and slot = w.slot;
          end if;
          if own_play is null then
            insert into public.plays (user_id, slot, kind, started_at)
            values (auth.uid(), my_slot, k, st)
            returning id into pid;
            perform public.bump_missions('play', 1);
          end if;

          -- Sin conexión: sin Lámparas, sin maratón y sin multiplicador.
          if k = 'parada' then
            res := public._complete_stop(pid, fin, (e ->> 'stop_index')::integer,
                                         coalesce((e ->> 'stars')::integer, 0), false);
          else
            res := public._finish_minigame(
              pid, fin, coalesce((e ->> 'stars')::integer, 0), left(e ->> 'game', 40),
              coalesce((e ->> 'level')::integer, 1), coalesce((e ->> 'espigas')::integer, 0),
              coalesce((e ->> 'talentos')::integer, 0), 0, false);
          end if;
          ok := coalesce((res ->> 'ok')::boolean, false);
          if not ok then
            why := coalesce(res ->> 'reason', 'rechazada');
            -- La Lámpara se devuelve si la partida no valió.
            if not tester and own_play is null then
              update public.wallets set lamps = lamps + 1
              where user_id = w.user_id and slot = w.slot;
            end if;
            update public.plays set finished_at = fin where id = pid;
          end if;
        end if;
      elsif why is null and k = 'biblia' then
        -- La lectura sin conexión queda anotada, pero sin Lámpara: el reloj
        -- de la lectura es el del servidor.
        ok := true;
        res := jsonb_build_object('ok', true, 'lamps_awarded', 0);
      end if;
    exception when others then
      ok := false;
      why := 'formato_invalido';
      res := null;
    end;

    insert into public.offline_events
      (user_id, slot, client_id, kind, payload, started_at, finished_at, accepted, reason, result)
    values (auth.uid(), my_slot, cid, coalesce(k, ''), e, st, fin, ok, why, res);

    if ok then
      accepted_count := accepted_count + 1;
    elsif why = any (suspect_reasons) then
      suspicious := array_append(suspicious, why);
    end if;
    results := results || jsonb_build_object('id', cid, 'ok', ok, 'reason', why, 'result', res);
  end loop;

  if cardinality(suspicious) > 0 then
    insert into public.cheat_alerts (user_id, slot, reason, detail)
    values (auth.uid(), my_slot, 'partidas_sospechosas',
            jsonb_build_object('motivos', to_jsonb(suspicious), 'aceptadas', accepted_count));
  end if;

  -- El saldo que mostraba el teléfono no puede superar el real.
  w := public.my_wallet();
  if coalesce((p_wallet ->> 'espigas')::integer, 0) > w.espigas + (cfg ->> 'saldo_tolerancia')::integer
     or coalesce((p_wallet ->> 'talentos')::integer, 0) > w.talentos + (cfg ->> 'saldo_tolerancia')::integer then
    insert into public.cheat_alerts (user_id, slot, reason, detail)
    values (auth.uid(), my_slot, 'saldo_alterado',
            jsonb_build_object('telefono', p_wallet,
                               'servidor', jsonb_build_object('espigas', w.espigas, 'talentos', w.talentos)));
  end if;

  return jsonb_build_object('ok', true, 'results', results, 'accepted', accepted_count);
end;
$$;

-- ---------------------------------------------------------------------------
-- Desafíos.
-- ¿El que abandonó llegó a jugar de verdad? (medido por el servidor)
create or replace function public._desafio_jugo(p_id bigint, p_user uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  m public.desafio_marcas;
begin
  select * into d from public.desafios where id = p_id;
  if public._desafio_es_mini(d.juego) then
    select * into m from public.desafio_marcas where desafio_id = p_id and user_id = p_user;
    if not found then
      return false;
    end if;
    return extract(epoch from (coalesce(m.terminado, now()) - m.empezado))
      >= public._eco(array['desafios', 'abandono_min_segundos', d.juego], 30);
  end if;
  return (select count(*) from public.desafio_turnos t
          where t.desafio_id = p_id and t.user_id = p_user and t.respondida is not null)
         >= public._eco('{desafios,abandono_min_preguntas}', 3);
end;
$$;
revoke execute on function public._desafio_jugo(bigint, uuid) from public, anon, authenticated;

create or replace function public._desafio_resolver(p_id bigint, p_abandono uuid default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  premio jsonb;
  v_ganador uuid;
  cmp integer;
begin
  select * into d from public.desafios where id = p_id for update;
  if d.estado in ('terminado', 'rechazado', 'vencido', 'anulado') then
    return;
  end if;
  if p_abandono is not null then
    v_ganador := case when p_abandono = d.retador then d.rival else d.retador end;
    -- La perla solo si el que abandonó llegó a jugar; si no, un premio chico.
    if public._desafio_jugo(p_id, p_abandono) then
      premio := public._desafio_premio(0, 1) || '{"perla": 1}';
    else
      premio := coalesce(public._desafio_cfg() -> 'premios' -> 'abandono', '{}'::jsonb);
    end if;
    update public.desafios set
      estado = 'terminado', terminado = now(), abandono = p_abandono, ganador = v_ganador,
      premio_retador = case when v_ganador = d.retador then premio else null end,
      premio_rival = case when v_ganador = d.rival then premio else null end,
      cobrado_retador = v_ganador <> d.retador,
      cobrado_rival = v_ganador <> d.rival
    where id = p_id;
    if premio ? 'perla' then
      perform public._desafio_perla(v_ganador);
    end if;
    return;
  end if;
  cmp := public._desafio_comparar(p_id);
  if cmp = 0 then
    -- Empate en cero (nadie acertó o nadie terminó): sin premio.
    premio := case when greatest(d.retador_aciertos, d.rival_aciertos) > 0
                   then public._desafio_cfg() -> 'premios' -> 'empate' end;
    update public.desafios set
      estado = 'terminado', terminado = now(), empate = true,
      premio_retador = premio, premio_rival = premio
    where id = p_id;
    return;
  end if;
  v_ganador := case when cmp > 0 then d.retador else d.rival end;
  premio := public._desafio_premio(least(d.retador_aciertos, d.rival_aciertos),
                                   greatest(d.retador_aciertos, d.rival_aciertos));
  update public.desafios set
    estado = 'terminado', terminado = now(), ganador = v_ganador,
    premio_retador = premio || case when v_ganador = d.retador then '{"perla": 1}'::jsonb else '{}'::jsonb end,
    premio_rival = premio || case when v_ganador = d.rival then '{"perla": 1}'::jsonb else '{}'::jsonb end
  where id = p_id;
  perform public._desafio_perla(v_ganador);
end;
$$;

-- Minijuego de desafío: el tiempo informado no puede ser mucho menor que el
-- que midió el servidor entre empezar y terminar.
create or replace function public.desafio_mini_terminar(p_id bigint, p_ms integer, p_puntos integer,
                                                        p_extra integer, p_completo boolean,
                                                        p_datos jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
  m public.desafio_marcas;
  c jsonb;
  pared numeric;
  ok boolean := true;
  v integer;
  v_ms integer := greatest(coalesce(p_ms, 0), 0);
  v_puntos integer := greatest(coalesce(p_puntos, 0), 0);
  v_extra integer := least(greatest(coalesce(p_extra, 0), 0), 999);
  v_datos jsonb := '{}'::jsonb;
  tolerancia numeric := public._eco('{desafios,tolerancia_tiempo_seg}', 15) * 1000;
begin
  select * into d from public.desafios where id = p_id for update;
  if not found or not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn');
  end if;
  select * into m from public.desafio_marcas where desafio_id = p_id and user_id = me for update;
  if not found or m.terminado is not null then
    return jsonb_build_object('ok', false, 'reason', 'not_started');
  end if;
  c := coalesce(public._desafio_cfg() -> 'minijuegos' -> d.juego, '{}'::jsonb);
  pared := extract(epoch from (now() - m.empezado)) * 1000;

  -- Solo los datos que usa cada juego, como números enteros.
  v_datos := case d.juego
    when 'laberinto' then jsonb_build_object('espigas', public._dato(p_datos, 'espigas'))
    when 'memoria' then jsonb_build_object('parejas', public._dato(p_datos, 'parejas'))
    when 'bloques' then jsonb_build_object('piezas', public._dato(p_datos, 'piezas'))
    when 'honda' then jsonb_build_object('golpes', public._dato(p_datos, 'golpes'),
                                         'pedradas', public._dato(p_datos, 'pedradas'))
    when 'rebano' then jsonb_build_object('ultima_ms', public._dato(p_datos, 'ultima_ms'))
    else '{}'::jsonb
  end;

  if d.juego in ('honda', 'rebano') then
    -- Un minuto de juego: no se puede terminar antes.
    ok := pared >= coalesce((c ->> 'segundos')::integer, 60) * 1000 - 3000
          and v_puntos <= coalesce((c ->> 'max_puntos')::integer, 3000);
  else
    ok := v_ms <= pared + 5000
          and v_ms >= pared - tolerancia
          and pared <= (coalesce((c ->> 'max_seg')::integer, 600) + 60) * 1000
          and (d.juego = 'bloques' or not coalesce(p_completo, false)
               or v_ms >= coalesce((c ->> 'min_seg')::integer, 5) * 1000);
  end if;
  -- Datos imposibles.
  ok := ok and case d.juego
    when 'laberinto' then public._dato(v_datos, 'espigas') <= 200 and v_extra <= 3
    when 'memoria' then public._dato(v_datos, 'parejas') <= v_extra
    when 'bloques' then public._dato(v_datos, 'piezas') <= 5000
                        and public._dato(v_datos, 'piezas') * 4 >= v_extra * 8
    when 'honda' then public._dato(v_datos, 'pedradas') <= v_extra
                      and public._dato(v_datos, 'golpes') <= 999
    when 'rebano' then public._dato(v_datos, 'ultima_ms') <= coalesce((c ->> 'segundos')::integer, 60) * 1000
                       and (v_puntos = 0 or public._dato(v_datos, 'ultima_ms') >= v_puntos * 500)
    else true
  end;

  v := case
    when not ok then 0
    when d.juego in ('laberinto', 'memoria') then
      case when coalesce(p_completo, false) then (1000000000 / greatest(v_ms, 1))::integer else 0 end
    when d.juego = 'bloques' then
      (least(v_ms, coalesce((c ->> 'max_seg')::integer, 900) * 1000) / 100) * 1000 + v_extra
    when d.juego = 'rebano' then v_puntos * 1000
    else v_puntos * 1000 + 999 - v_extra
  end;
  update public.desafio_marcas set
    terminado = now(), ms = v_ms, puntos = v_puntos, extra = v_extra, datos = v_datos,
    completo = ok and coalesce(p_completo, d.juego in ('bloques', 'honda', 'rebano')), valor = v
  where desafio_id = p_id and user_id = me;
  if me = d.retador then
    update public.desafios set retador_aciertos = v where id = p_id;
  else
    update public.desafios set rival_aciertos = v where id = p_id;
  end if;
  perform public._desafio_fin_turno(p_id, me);
  return jsonb_build_object('ok', true, 'valida', ok) || public.desafio_ver(p_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- Cambiar de edad: sin PIN solo el primer día; con PIN, una vez cada unos
-- días. Los probadores no tienen espera.
alter table public.profiles add column edad_cambiada timestamptz;

create or replace function public.change_age_group(pin text, new_group public.age_group)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  ctl public.parental_controls;
  p public.profiles;
  tester boolean := public.is_tester();
  espera interval := make_interval(days => public._eco('{edad,dias_entre_cambios}', 7)::integer);
  con_pin boolean;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into p from public.profiles where user_id = auth.uid() for update;
  if p.age_group = new_group then
    return jsonb_build_object('ok', true);
  end if;
  select * into ctl from public.parental_controls where user_id = auth.uid() for update;
  con_pin := found;
  if con_pin then
    if ctl.locked_until is not null and ctl.locked_until > now() then
      return jsonb_build_object('ok', false, 'reason', 'locked', 'locked_until', ctl.locked_until);
    end if;
    if pin is null or extensions.crypt(pin, ctl.pin_hash) <> ctl.pin_hash then
      update public.parental_controls
        set failed_attempts = failed_attempts + 1,
            locked_until = case when failed_attempts + 1 >= 5 then now() + interval '10 minutes' end,
            updated_at = now()
        where user_id = auth.uid();
      return jsonb_build_object('ok', false, 'reason', 'wrong_pin',
                                'attempts_left', greatest(0, 4 - ctl.failed_attempts));
    end if;
  elsif not tester
        and p.created_at < now() - make_interval(hours => public._eco('{edad,horas_sin_pin}', 24)::integer) then
    return jsonb_build_object('ok', false, 'reason', 'pin_requerido');
  end if;
  if not tester and p.edad_cambiada is not null and p.edad_cambiada > now() - espera then
    return jsonb_build_object('ok', false, 'reason', 'espera', 'libre_desde', p.edad_cambiada + espera);
  end if;
  if con_pin then
    update public.parental_controls
      set failed_attempts = 0, locked_until = null, updated_at = now()
      where user_id = auth.uid();
  end if;
  update public.profiles
    set age_group = new_group, updated_at = now(),
        edad_cambiada = case when p.created_at < now() - interval '1 hour' then now() end
    where user_id = auth.uid();
  return jsonb_build_object('ok', true);
end;
$$;

-- ---------------------------------------------------------------------------
-- Biblia: capítulos que existen, con su largo (de la RV1909).
create table public.biblia_capitulos (
  libro text not null,
  capitulo integer not null,
  palabras integer not null check (palabras > 0),
  primary key (libro, capitulo)
);
alter table public.biblia_capitulos enable row level security;
create policy "biblia_capitulos: leer" on public.biblia_capitulos for select to authenticated using (true);

insert into public.biblia_capitulos (libro, capitulo, palabras) values
('GEN',1,754),
('GEN',2,556),
('GEN',3,598),
('GEN',4,586),
('GEN',5,480),
('GEN',6,526),
('GEN',7,567),
('GEN',8,553),
('GEN',9,599),
('GEN',10,496),
('GEN',11,587),
('GEN',12,479),
('GEN',13,416),
('GEN',14,576),
('GEN',15,412),
('GEN',16,379),
('GEN',17,611),
('GEN',18,774),
('GEN',19,1010),
('GEN',20,460),
('GEN',21,678),
('GEN',22,560),
('GEN',23,477),
('GEN',24,1608),
('GEN',25,653),
('GEN',26,782),
('GEN',27,1108),
('GEN',28,556),
('GEN',29,769),
('GEN',30,938),
('GEN',31,1307),
('GEN',32,708),
('GEN',33,464),
('GEN',34,713),
('GEN',35,628),
('GEN',36,848),
('GEN',37,839),
('GEN',38,743),
('GEN',39,590),
('GEN',40,558),
('GEN',41,1295),
('GEN',42,884),
('GEN',43,855),
('GEN',44,772),
('GEN',45,681),
('GEN',46,732),
('GEN',47,928),
('GEN',48,598),
('GEN',49,662),
('GEN',50,637),
('EXO',1,413),
('EXO',2,577),
('EXO',3,663),
('EXO',4,777),
('EXO',5,553),
('EXO',6,703),
('EXO',7,628),
('EXO',8,866),
('EXO',9,868),
('EXO',10,793),
('EXO',11,283),
('EXO',12,1224),
('EXO',13,568),
('EXO',14,854),
('EXO',15,615),
('EXO',16,912),
('EXO',17,420),
('EXO',18,660),
('EXO',19,596),
('EXO',20,503),
('EXO',21,716),
('EXO',22,639),
('EXO',23,724),
('EXO',24,425),
('EXO',25,812),
('EXO',26,832),
('EXO',27,502),
('EXO',28,1014),
('EXO',29,1164),
('EXO',30,793),
('EXO',31,397),
('EXO',32,919),
('EXO',33,623),
('EXO',34,920),
('EXO',35,750),
('EXO',36,867),
('EXO',37,658),
('EXO',38,741),
('EXO',39,952),
('EXO',40,695),
('LEV',1,419),
('LEV',2,380),
('LEV',3,430),
('LEV',4,937),
('LEV',5,565),
('LEV',6,731),
('LEV',7,898),
('LEV',8,928),
('LEV',9,551),
('LEV',10,564),
('LEV',11,970),
('LEV',12,202),
('LEV',13,1584),
('LEV',14,1455),
('LEV',15,847),
('LEV',16,972),
('LEV',17,451),
('LEV',18,583),
('LEV',19,717),
('LEV',20,719),
('LEV',21,483),
('LEV',22,731),
('LEV',23,931),
('LEV',24,469),
('LEV',25,1281),
('LEV',26,1044),
('LEV',27,765),
('NUM',1,1165),
('NUM',2,645),
('NUM',3,1120),
('NUM',4,1250),
('NUM',5,786),
('NUM',6,620),
('NUM',7,1658),
('NUM',8,616),
('NUM',9,606),
('NUM',10,752),
('NUM',11,923),
('NUM',12,318),
('NUM',13,672),
('NUM',14,1053),
('NUM',15,880),
('NUM',16,1195),
('NUM',17,314),
('NUM',18,943),
('NUM',19,614),
('NUM',20,691),
('NUM',21,809),
('NUM',22,1055),
('NUM',23,662),
('NUM',24,542),
('NUM',25,408),
('NUM',26,1312),
('NUM',27,532),
('NUM',28,605),
('NUM',29,763),
('NUM',30,441),
('NUM',31,1107),
('NUM',32,950),
('NUM',33,813),
('NUM',34,559),
('NUM',35,809),
('NUM',36,423),
('DEU',1,1080),
('DEU',2,907),
('DEU',3,735),
('DEU',4,1364),
('DEU',5,772),
('DEU',6,553),
('DEU',7,739),
('DEU',8,514),
('DEU',9,808),
('DEU',10,526),
('DEU',11,830),
('DEU',12,913),
('DEU',13,535),
('DEU',14,584),
('DEU',15,587),
('DEU',16,599),
('DEU',17,583),
('DEU',18,490),
('DEU',19,555),
('DEU',20,520),
('DEU',21,625),
('DEU',22,762),
('DEU',23,544),
('DEU',24,547),
('DEU',25,452),
('DEU',26,582),
('DEU',27,513),
('DEU',28,1767),
('DEU',29,753),
('DEU',30,603),
('DEU',31,882),
('DEU',32,1129),
('DEU',33,662),
('DEU',34,286),
('JOS',1,523),
('JOS',2,698),
('JOS',3,509),
('JOS',4,618),
('JOS',5,513),
('JOS',6,806),
('JOS',7,830),
('JOS',8,1079),
('JOS',9,727),
('JOS',10,1237),
('JOS',11,666),
('JOS',12,479),
('JOS',13,819),
('JOS',14,445),
('JOS',15,991),
('JOS',16,246),
('JOS',17,600),
('JOS',18,737),
('JOS',19,918),
('JOS',20,291),
('JOS',21,986),
('JOS',22,1212),
('JOS',23,493),
('JOS',24,954),
('JDG',1,894),
('JDG',2,619),
('JDG',3,791),
('JDG',4,692),
('JDG',5,685),
('JDG',6,1141),
('JDG',7,864),
('JDG',8,890),
('JDG',9,1527),
('JDG',10,456),
('JDG',11,1071),
('JDG',12,363),
('JDG',13,682),
('JDG',14,629),
('JDG',15,544),
('JDG',16,991),
('JDG',17,360),
('JDG',18,931),
('JDG',19,973),
('JDG',20,1292),
('JDG',21,668),
('RUT',1,576),
('RUT',2,665),
('RUT',3,445),
('RUT',4,576),
('1SA',1,692),
('1SA',2,975),
('1SA',3,482),
('1SA',4,669),
('1SA',5,379),
('1SA',6,670),
('1SA',7,465),
('1SA',8,463),
('1SA',9,875),
('1SA',10,764),
('1SA',11,425),
('1SA',12,703),
('1SA',13,634),
('1SA',14,1482),
('1SA',15,894),
('1SA',16,633),
('1SA',17,1585),
('1SA',18,765),
('1SA',19,656),
('1SA',20,1144),
('1SA',21,438),
('1SA',22,722),
('1SA',23,772),
('1SA',24,616),
('1SA',25,1328),
('1SA',26,772),
('1SA',27,364),
('1SA',28,734),
('1SA',29,384),
('1SA',30,865),
('1SA',31,326),
('2SA',1,624),
('2SA',2,838),
('2SA',3,1062),
('2SA',4,407),
('2SA',5,558),
('2SA',6,634),
('2SA',7,793),
('2SA',8,439),
('2SA',9,384),
('2SA',10,571),
('2SA',11,740),
('2SA',12,885),
('2SA',13,1054),
('2SA',14,1020),
('2SA',15,992),
('2SA',16,669),
('2SA',17,877),
('2SA',18,1036),
('2SA',19,1358),
('2SA',20,777),
('2SA',21,723),
('2SA',22,784),
('2SA',23,802),
('2SA',24,740),
('1KI',1,1385),
('1KI',2,1372),
('1KI',3,793),
('1KI',4,710),
('1KI',5,490),
('1KI',6,966),
('1KI',7,1468),
('1KI',8,1985),
('1KI',9,772),
('1KI',10,791),
('1KI',11,1168),
('1KI',12,922),
('1KI',13,1001),
('1KI',14,903),
('1KI',15,900),
('1KI',16,967),
('1KI',17,611),
('1KI',18,1247),
('1KI',19,662),
('1KI',20,1320),
('1KI',21,794),
('1KI',22,1396),
('2KI',1,566),
('2KI',2,701),
('2KI',3,746),
('2KI',4,1199),
('2KI',5,872),
('2KI',6,908),
('2KI',7,761),
('2KI',8,879),
('2KI',9,1088),
('2KI',10,1093),
('2KI',11,674),
('2KI',12,652),
('2KI',13,709),
('2KI',14,812),
('2KI',15,1005),
('2KI',16,623),
('2KI',17,1151),
('2KI',18,1074),
('2KI',19,1028),
('2KI',20,567),
('2KI',21,725),
('2KI',22,643),
('2KI',23,1364),
('2KI',24,544),
('2KI',25,890),
('1CH',1,619),
('1CH',2,824),
('1CH',3,334),
('1CH',4,828),
('1CH',5,626),
('1CH',6,1272),
('1CH',7,734),
('1CH',8,442),
('1CH',9,891),
('1CH',10,345),
('1CH',11,837),
('1CH',12,874),
('1CH',13,354),
('1CH',14,305),
('1CH',15,637),
('1CH',16,765),
('1CH',17,694),
('1CH',18,387),
('1CH',19,583),
('1CH',20,262),
('1CH',21,798),
('1CH',22,549),
('1CH',23,634),
('1CH',24,503),
('1CH',25,503),
('1CH',26,713),
('1CH',27,728),
('1CH',28,775),
('1CH',29,921),
('2CH',1,478),
('2CH',2,588),
('2CH',3,449),
('2CH',4,535),
('2CH',5,442),
('2CH',6,1315),
('2CH',7,671),
('2CH',8,523),
('2CH',9,844),
('2CH',10,487),
('2CH',11,469),
('2CH',12,437),
('2CH',13,593),
('2CH',14,403),
('2CH',15,463),
('2CH',16,439),
('2CH',17,407),
('2CH',18,934),
('2CH',19,328),
('2CH',20,1078),
('2CH',21,600),
('2CH',22,419),
('2CH',23,704),
('2CH',24,827),
('2CH',25,855),
('2CH',26,670),
('2CH',27,228),
('2CH',28,817),
('2CH',29,986),
('2CH',30,811),
('2CH',31,685),
('2CH',32,987),
('2CH',33,702),
('2CH',34,1134),
('2CH',35,855),
('2CH',36,683),
('EZR',1,341),
('EZR',2,927),
('EZR',3,486),
('EZR',4,675),
('EZR',5,536),
('EZR',6,727),
('EZR',7,756),
('EZR',8,902),
('EZR',9,580),
('EZR',10,856),
('NEH',1,352),
('NEH',2,611),
('NEH',3,833),
('NEH',4,623),
('NEH',5,566),
('NEH',6,505),
('NEH',7,1054),
('NEH',8,629),
('NEH',9,1229),
('NEH',10,618),
('NEH',11,709),
('NEH',12,890),
('NEH',13,861),
('EST',1,701),
('EST',2,759),
('EST',3,533),
('EST',4,491),
('EST',5,440),
('EST',6,458),
('EST',7,329),
('EST',8,624),
('EST',9,935),
('EST',10,92),
('JOB',1,563),
('JOB',2,346),
('JOB',3,374),
('JOB',4,311),
('JOB',5,432),
('JOB',6,407),
('JOB',7,337),
('JOB',8,308),
('JOB',9,477),
('JOB',10,326),
('JOB',11,289),
('JOB',12,402),
('JOB',13,377),
('JOB',14,349),
('JOB',15,481),
('JOB',16,312),
('JOB',17,219),
('JOB',18,281),
('JOB',19,434),
('JOB',20,423),
('JOB',21,483),
('JOB',22,397),
('JOB',23,228),
('JOB',24,419),
('JOB',25,82),
('JOB',26,188),
('JOB',27,321),
('JOB',28,400),
('JOB',29,362),
('JOB',30,450),
('JOB',31,591),
('JOB',32,340),
('JOB',33,480),
('JOB',34,549),
('JOB',35,222),
('JOB',36,483),
('JOB',37,378),
('JOB',38,551),
('JOB',39,531),
('JOB',40,262),
('JOB',41,451),
('JOB',42,393),
('PSA',1,118),
('PSA',2,165),
('PSA',3,126),
('PSA',4,142),
('PSA',5,216),
('PSA',6,149),
('PSA',7,291),
('PSA',8,168),
('PSA',9,318),
('PSA',10,313),
('PSA',11,128),
('PSA',12,136),
('PSA',13,89),
('PSA',14,130),
('PSA',15,99),
('PSA',16,181),
('PSA',17,263),
('PSA',18,764),
('PSA',19,264),
('PSA',20,140),
('PSA',21,202),
('PSA',22,502),
('PSA',23,105),
('PSA',24,165),
('PSA',25,309),
('PSA',26,167),
('PSA',27,291),
('PSA',28,184),
('PSA',29,162),
('PSA',30,191),
('PSA',31,446),
('PSA',32,201),
('PSA',33,309),
('PSA',34,308),
('PSA',35,446),
('PSA',36,195),
('PSA',37,606),
('PSA',38,327),
('PSA',39,229),
('PSA',40,336),
('PSA',41,221),
('PSA',42,264),
('PSA',43,113),
('PSA',44,405),
('PSA',45,316),
('PSA',46,188),
('PSA',47,129),
('PSA',48,215),
('PSA',49,317),
('PSA',50,351),
('PSA',51,304),
('PSA',52,173),
('PSA',53,139),
('PSA',54,122),
('PSA',55,365),
('PSA',56,210),
('PSA',57,203),
('PSA',58,179),
('PSA',59,309),
('PSA',60,203),
('PSA',61,121),
('PSA',62,215),
('PSA',63,189),
('PSA',64,158),
('PSA',65,245),
('PSA',66,280),
('PSA',67,96),
('PSA',68,624),
('PSA',69,599),
('PSA',70,93),
('PSA',71,399),
('PSA',72,316),
('PSA',73,375),
('PSA',74,373),
('PSA',75,149),
('PSA',76,182),
('PSA',77,293),
('PSA',78,1065),
('PSA',79,251),
('PSA',80,277),
('PSA',81,251),
('PSA',82,103),
('PSA',83,249),
('PSA',84,213),
('PSA',85,187),
('PSA',86,277),
('PSA',87,101),
('PSA',88,281),
('PSA',89,739),
('PSA',90,284),
('PSA',91,228),
('PSA',92,215),
('PSA',93,83),
('PSA',94,309),
('PSA',95,156),
('PSA',96,198),
('PSA',97,175),
('PSA',98,142),
('PSA',99,142),
('PSA',100,77),
('PSA',101,158),
('PSA',102,435),
('PSA',103,331),
('PSA',104,505),
('PSA',105,564),
('PSA',106,668),
('PSA',107,571),
('PSA',108,174),
('PSA',109,449),
('PSA',110,125),
('PSA',111,145),
('PSA',112,145),
('PSA',113,109),
('PSA',114,96),
('PSA',115,233),
('PSA',116,235),
('PSA',117,24),
('PSA',118,361),
('PSA',119,2123),
('PSA',120,78),
('PSA',121,96),
('PSA',122,122),
('PSA',123,86),
('PSA',124,104),
('PSA',125,99),
('PSA',126,87),
('PSA',127,104),
('PSA',128,90),
('PSA',129,100),
('PSA',130,99),
('PSA',131,62),
('PSA',132,236),
('PSA',133,64),
('PSA',134,45),
('PSA',135,297),
('PSA',136,344),
('PSA',137,146),
('PSA',138,145),
('PSA',139,356),
('PSA',140,210),
('PSA',141,185),
('PSA',142,138),
('PSA',143,216),
('PSA',144,264),
('PSA',145,298),
('PSA',146,154),
('PSA',147,274),
('PSA',148,191),
('PSA',149,119),
('PSA',150,63),
('PRO',1,455),
('PRO',2,288),
('PRO',3,472),
('PRO',4,368),
('PRO',5,329),
('PRO',6,501),
('PRO',7,375),
('PRO',8,534),
('PRO',9,237),
('PRO',10,485),
('PRO',11,482),
('PRO',12,451),
('PRO',13,382),
('PRO',14,530),
('PRO',15,511),
('PRO',16,503),
('PRO',17,452),
('PRO',18,364),
('PRO',19,443),
('PRO',20,451),
('PRO',21,453),
('PRO',22,454),
('PRO',23,504),
('PRO',24,515),
('PRO',25,462),
('PRO',26,436),
('PRO',27,435),
('PRO',28,474),
('PRO',29,390),
('PRO',30,565),
('PRO',31,418),
('ECC',1,362),
('ECC',2,675),
('ECC',3,484),
('ECC',4,347),
('ECC',5,495),
('ECC',6,284),
('ECC',7,565),
('ECC',8,483),
('ECC',9,538),
('ECC',10,382),
('ECC',11,263),
('ECC',12,341),
('SOL',1,302),
('SOL',2,324),
('SOL',3,247),
('SOL',4,334),
('SOL',5,350),
('SOL',6,254),
('SOL',7,253),
('SOL',8,313),
('ISA',1,638),
('ISA',2,487),
('ISA',3,513),
('ISA',4,178),
('ISA',5,767),
('ISA',6,340),
('ISA',7,614),
('ISA',8,477),
('ISA',9,514),
('ISA',10,780),
('ISA',11,447),
('ISA',12,118),
('ISA',13,481),
('ISA',14,727),
('ISA',15,212),
('ISA',16,348),
('ISA',17,372),
('ISA',18,220),
('ISA',19,619),
('ISA',20,158),
('ISA',21,356),
('ISA',22,572),
('ISA',23,384),
('ISA',24,500),
('ISA',25,300),
('ISA',26,429),
('ISA',27,323),
('ISA',28,728),
('ISA',29,611),
('ISA',30,899),
('ISA',31,274),
('ISA',32,373),
('ISA',33,512),
('ISA',34,419),
('ISA',35,241),
('ISA',36,604),
('ISA',37,981),
('ISA',38,500),
('ISA',39,236),
('ISA',40,691),
('ISA',41,664),
('ISA',42,566),
('ISA',43,589),
('ISA',44,750),
('ISA',45,648),
('ISA',46,283),
('ISA',47,368),
('ISA',48,508),
('ISA',49,703),
('ISA',50,323),
('ISA',51,633),
('ISA',52,360),
('ISA',53,325),
('ISA',54,432),
('ISA',55,334),
('ISA',56,299),
('ISA',57,491),
('ISA',58,437),
('ISA',59,539),
('ISA',60,573),
('ISA',61,317),
('ISA',62,313),
('ISA',63,494),
('ISA',64,266),
('ISA',65,675),
('ISA',66,692),
('JER',1,462),
('JER',2,905),
('JER',3,686),
('JER',4,761),
('JER',5,705),
('JER',6,716),
('JER',7,858),
('JER',8,604),
('JER',9,702),
('JER',10,578),
('JER',11,653),
('JER',12,452),
('JER',13,655),
('JER',14,585),
('JER',15,586),
('JER',16,610),
('JER',17,737),
('JER',18,553),
('JER',19,480),
('JER',20,501),
('JER',21,426),
('JER',22,744),
('JER',23,1038),
('JER',24,297),
('JER',25,1035),
('JER',26,689),
('JER',27,674),
('JER',28,475),
('JER',29,838),
('JER',30,611),
('JER',31,1093),
('JER',32,1270),
('JER',33,740),
('JER',34,718),
('JER',35,597),
('JER',36,983),
('JER',37,566),
('JER',38,856),
('JER',39,483),
('JER',40,618),
('JER',41,593),
('JER',42,647),
('JER',43,402),
('JER',44,1098),
('JER',45,130),
('JER',46,696),
('JER',47,180),
('JER',48,1037),
('JER',49,1014),
('JER',50,1219),
('JER',51,1551),
('JER',52,977),
('LAM',1,657),
('LAM',2,714),
('LAM',3,702),
('LAM',4,509),
('LAM',5,270),
('EZE',1,754),
('EZE',2,231),
('EZE',3,702),
('EZE',4,460),
('EZE',5,528),
('EZE',6,417),
('EZE',7,650),
('EZE',8,560),
('EZE',9,371),
('EZE',10,585),
('EZE',11,628),
('EZE',12,678),
('EZE',13,622),
('EZE',14,665),
('EZE',15,180),
('EZE',16,1589),
('EZE',17,662),
('EZE',18,751),
('EZE',19,304),
('EZE',20,1388),
('EZE',21,803),
('EZE',22,733),
('EZE',23,1189),
('EZE',24,641),
('EZE',25,459),
('EZE',26,588),
('EZE',27,798),
('EZE',28,685),
('EZE',29,611),
('EZE',30,605),
('EZE',31,587),
('EZE',32,884),
('EZE',33,941),
('EZE',34,796),
('EZE',35,328),
('EZE',36,1013),
('EZE',37,745),
('EZE',38,653),
('EZE',39,785),
('EZE',40,1372),
('EZE',41,714),
('EZE',42,534),
('EZE',43,775),
('EZE',44,870),
('EZE',45,746),
('EZE',46,717),
('EZE',47,672),
('EZE',48,1005),
('DAN',1,562),
('DAN',2,1413),
('DAN',3,955),
('DAN',4,1189),
('DAN',5,932),
('DAN',6,867),
('DAN',7,884),
('DAN',8,768),
('DAN',9,911),
('DAN',10,580),
('DAN',11,1232),
('DAN',12,335),
('HOS',1,300),
('HOS',2,552),
('HOS',3,129),
('HOS',4,375),
('HOS',5,304),
('HOS',6,199),
('HOS',7,345),
('HOS',8,257),
('HOS',9,402),
('HOS',10,353),
('HOS',11,248),
('HOS',12,284),
('HOS',13,348),
('HOS',14,196),
('JOE',1,422),
('JOE',2,797),
('JOE',3,486),
('AMO',1,366),
('AMO',2,381),
('AMO',3,347),
('AMO',4,373),
('AMO',5,564),
('AMO',6,341),
('AMO',7,390),
('AMO',8,337),
('AMO',9,468),
('OBA',1,562),
('JON',1,418),
('JON',2,196),
('JON',3,242),
('JON',4,297),
('MIC',1,369),
('MIC',2,331),
('MIC',3,299),
('MIC',4,383),
('MIC',5,358),
('MIC',6,369),
('MIC',7,468),
('NAH',1,340),
('NAH',2,293),
('NAH',3,436),
('HAB',1,361),
('HAB',2,505),
('HAB',3,431),
('ZEP',1,479),
('ZEP',2,412),
('ZEP',3,492),
('HAG',1,402),
('HAG',2,613),
('ZEC',1,549),
('ZEC',2,280),
('ZEC',3,267),
('ZEC',4,311),
('ZEC',5,276),
('ZEC',6,354),
('ZEC',7,329),
('ZEC',8,630),
('ZEC',9,441),
('ZEC',10,326),
('ZEC',11,420),
('ZEC',12,414),
('ZEC',13,267),
('ZEC',14,673),
('MAL',1,416),
('MAL',2,494),
('MAL',3,512),
('MAL',4,167),
('MAT',1,462),
('MAT',2,555),
('MAT',3,369),
('MAT',4,481),
('MAT',5,957),
('MAT',6,727),
('MAT',7,549),
('MAT',8,670),
('MAT',9,751),
('MAT',10,845),
('MAT',11,635),
('MAT',12,1011),
('MAT',13,1217),
('MAT',14,656),
('MAT',15,685),
('MAT',16,617),
('MAT',17,560),
('MAT',18,776),
('MAT',19,627),
('MAT',20,682),
('MAT',21,989),
('MAT',22,752),
('MAT',23,819),
('MAT',24,920),
('MAT',25,881),
('MAT',26,1455),
('MAT',27,1229),
('MAT',28,401),
('MAR',1,811),
('MAR',2,631),
('MAR',3,596),
('MAR',4,806),
('MAR',5,837),
('MAR',6,1171),
('MAR',7,738),
('MAR',8,729),
('MAR',9,1017),
('MAR',10,1029),
('MAR',11,665),
('MAR',12,954),
('MAR',13,714),
('MAR',14,1419),
('MAR',15,821),
('MAR',16,385),
('LUK',1,1372),
('LUK',2,1002),
('LUK',3,809),
('LUK',4,895),
('LUK',5,833),
('LUK',6,1074),
('LUK',7,1086),
('LUK',8,1277),
('LUK',9,1335),
('LUK',10,892),
('LUK',11,1171),
('LUK',12,1194),
('LUK',13,748),
('LUK',14,724),
('LUK',15,629),
('LUK',16,691),
('LUK',17,652),
('LUK',18,758),
('LUK',19,885),
('LUK',20,829),
('LUK',21,701),
('LUK',22,1261),
('LUK',23,1018),
('LUK',24,973),
('JOH',1,932),
('JOH',2,454),
('JOH',3,725),
('JOH',4,1005),
('JOH',5,920),
('JOH',6,1337),
('JOH',7,907),
('JOH',8,1139),
('JOH',9,749),
('JOH',10,744),
('JOH',11,996),
('JOH',12,1027),
('JOH',13,749),
('JOH',14,634),
('JOH',15,553),
('JOH',16,657),
('JOH',17,577),
('JOH',18,847),
('JOH',19,923),
('JOH',20,644),
('JOH',21,587),
('ACT',1,598),
('ACT',2,912),
('ACT',3,599),
('ACT',4,783),
('ACT',5,907),
('ACT',6,333),
('ACT',7,1292),
('ACT',8,783),
('ACT',9,929),
('ACT',10,1021),
('ACT',11,619),
('ACT',12,571),
('ACT',13,1117),
('ACT',14,572),
('ACT',15,851),
('ACT',16,852),
('ACT',17,791),
('ACT',18,600),
('ACT',19,885),
('ACT',20,805),
('ACT',21,932),
('ACT',22,669),
('ACT',23,797),
('ACT',24,567),
('ACT',25,614),
('ACT',26,741),
('ACT',27,899),
('ACT',28,718),
('ROM',1,682),
('ROM',2,590),
('ROM',3,544),
('ROM',4,516),
('ROM',5,493),
('ROM',6,458),
('ROM',7,546),
('ROM',8,883),
('ROM',9,657),
('ROM',10,432),
('ROM',11,759),
('ROM',12,387),
('ROM',13,318),
('ROM',14,507),
('ROM',15,668),
('ROM',16,528),
('1CO',1,596),
('1CO',2,341),
('1CO',3,424),
('1CO',4,439),
('1CO',5,296),
('1CO',6,457),
('1CO',7,885),
('1CO',8,294),
('1CO',9,595),
('1CO',10,603),
('1CO',11,638),
('1CO',12,546),
('1CO',13,252),
('1CO',14,746),
('1CO',15,1046),
('1CO',16,411),
('2CO',1,553),
('2CO',2,335),
('2CO',3,384),
('2CO',4,397),
('2CO',5,429),
('2CO',6,329),
('2CO',7,406),
('2CO',8,514),
('2CO',9,337),
('2CO',10,400),
('2CO',11,639),
('2CO',12,516),
('2CO',13,306),
('GAL',1,436),
('GAL',2,520),
('GAL',3,594),
('GAL',4,571),
('GAL',5,435),
('GAL',6,341),
('EPH',1,466),
('EPH',2,435),
('EPH',3,405),
('EPH',4,603),
('EPH',5,546),
('EPH',6,454),
('PHI',1,580),
('PHI',2,563),
('PHI',3,445),
('PHI',4,436),
('COL',1,640),
('COL',2,489),
('COL',3,450),
('COL',4,352),
('1TH',1,250),
('1TH',2,459),
('1TH',3,277),
('1TH',4,359),
('1TH',5,417),
('2TH',1,280),
('2TH',2,353),
('2TH',3,322),
('1TI',1,424),
('1TI',2,239),
('1TI',3,277),
('1TI',4,297),
('1TI',5,471),
('1TI',6,474),
('2TI',1,391),
('2TI',2,474),
('2TI',3,286),
('2TI',4,410),
('TIT',1,330),
('TIT',2,250),
('TIT',3,309),
('PHM',1,407),
('HEB',1,312),
('HEB',2,432),
('HEB',3,338),
('HEB',4,351),
('HEB',5,290),
('HEB',6,391),
('HEB',7,571),
('HEB',8,346),
('HEB',9,693),
('HEB',10,715),
('HEB',11,829),
('HEB',12,655),
('HEB',13,483),
('JAM',1,522),
('JAM',2,508),
('JAM',3,364),
('JAM',4,334),
('JAM',5,441),
('1PE',1,576),
('1PE',2,519),
('1PE',3,508),
('1PE',4,431),
('1PE',5,295),
('2PE',1,475),
('2PE',2,563),
('2PE',3,456),
('1JO',1,219),
('1JO',2,679),
('1JO',3,508),
('1JO',4,484),
('1JO',5,493),
('2JO',1,282),
('3JO',1,288),
('JUD',1,586),
('REV',1,571),
('REV',2,761),
('REV',3,594),
('REV',4,340),
('REV',5,412),
('REV',6,503),
('REV',7,480),
('REV',8,389),
('REV',9,561),
('REV',10,321),
('REV',11,576),
('REV',12,488),
('REV',13,509),
('REV',14,632),
('REV',15,248),
('REV',16,536),
('REV',17,512),
('REV',18,734),
('REV',19,604),
('REV',20,450),
('REV',21,687),
('REV',22,538);

alter table public.lecturas add column segundos integer;

-- Segundos de lectura de un capítulo según su largo.
create or replace function public._segundos_capitulo(p_libro text, p_capitulo integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select least(public._eco('{lectura,segundos_max}', 300),
               greatest(public._eco('{lectura,segundos_min}', 20),
                        ceil(c.palabras / greatest(public._eco('{lectura,palabras_por_segundo}', 8), 1))))::integer
  from public.biblia_capitulos c
  where c.libro = p_libro and c.capitulo = p_capitulo;
$$;
revoke execute on function public._segundos_capitulo(text, integer) from public, anon, authenticated;

create or replace function public.empezar_lectura(p_tipo text, p_ref text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  c record;
  nuevo bigint;
  segs integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_tipo not in ('capitulo', 'historia') or p_ref is null
     or char_length(p_ref) not between 1 and 120 then
    return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
  end if;
  if p_tipo = 'capitulo' then
    c := public._capitulo(p_ref);
    segs := public._segundos_capitulo(c.libro, c.capitulo);
    if segs is null then
      return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
    end if;
  else
    segs := public._eco('{lectura,segundos_historia}', 20)::integer;
  end if;
  insert into public.lecturas (user_id, slot, tipo, ref, segundos)
    values (auth.uid(), public.save_slot(), p_tipo, p_ref, segs)
    returning id into nuevo;
  return jsonb_build_object('ok', true, 'id', nuevo, 'segundos', segs);
end;
$$;

create or replace function public.terminar_lectura(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public.lamparas_cfg();
  l public.lecturas;
  w public.wallets;
  c record;
  segs integer;
  por_dia integer := coalesce((cfg ->> 'lectura_por_dia')::integer, 5);
  usadas integer;
  repetida boolean := false;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into l from public.lecturas
  where id = p_id and user_id = auth.uid() and slot = public.save_slot()
    and finished_at is null and started_at > now() - interval '2 hours'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_lectura');
  end if;
  segs := coalesce(l.segundos,
                   case when l.tipo = 'capitulo'
                        then coalesce((cfg ->> 'segundos_capitulo')::integer, 25)
                        else coalesce((cfg ->> 'segundos_historia')::integer, 20) end);
  -- Un par de segundos de margen por la demora de la red.
  if now() - l.started_at < make_interval(secs => greatest(segs - 2, 1)) then
    return jsonb_build_object('ok', false, 'reason', 'muy_rapido');
  end if;

  if l.tipo = 'capitulo' then
    c := public._capitulo(l.ref);
    -- Queda marcado en la Biblia de esta partida (también si se leyó al
    -- quedarse sin Lámparas).
    insert into public.bible_chapters_read (user_id, slot, libro, capitulo)
      values (auth.uid(), l.slot, c.libro, c.capitulo)
      on conflict do nothing;
    -- Un capítulo ya leído antes (con premio) no vuelve a dar Lámpara.
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.slot = l.slot and x.tipo = 'capitulo'
        and x.ref = l.ref and x.lampara and x.id <> l.id
    ) into repetida;
  else
    -- Vista: queda en el álbum de esta partida.
    insert into public.historias_vistas (user_id, slot, ref)
      values (auth.uid(), l.slot, l.ref)
      on conflict do nothing;
    -- La misma historia no da dos Lámparas el mismo día.
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.slot = l.slot and x.tipo = 'historia'
        and x.ref = l.ref and x.lampara and x.id <> l.id
        and (x.finished_at at time zone 'America/Asuncion')::date = public.game_day()
    ) into repetida;
  end if;

  update public.lecturas set finished_at = now() where id = l.id;
  perform public.bump_missions('bible', 1);

  w := public.my_wallet();
  usadas := case when w.bible_day = public.game_day() then w.bible_count else 0 end;
  if repetida or usadas >= por_dia then
    return jsonb_build_object('ok', true, 'lamps_awarded', 0,
                              'quedan', greatest(0, por_dia - usadas),
                              'reason', case when repetida then 'repetida' else 'tope' end)
           || public.lamp_info(w);
  end if;
  update public.wallets set bible_day = public.game_day(), bible_count = usadas + 1
    where user_id = w.user_id and slot = w.slot;
  update public.lecturas set lampara = true where id = l.id;
  return jsonb_build_object('ok', true, 'lamps_awarded', 1, 'quedan', por_dia - usadas - 1)
         || public.give_rewards(0, 0, 0, 1);
end;
$$;

-- La lectura vieja, sin reloj, ya no se puede llamar desde la app.
revoke execute on function public.read_bible_chapter() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Alta: el teléfono solo elige lo que le corresponde.
revoke insert on public.profiles from anon, authenticated;
grant insert (user_id, age_group, display_name, avatar_color, cumple_dia, cumple_mes, avisos_mensajes)
  on public.profiles to authenticated;
revoke insert on public.mascots from anon, authenticated;
grant insert (user_id, character_id, name, equipped_accessories) on public.mascots to authenticated;

-- Un cumpleaños elegido al crear el perfil cuenta como guardado ese día.
create or replace function public._perfil_cumple_alta()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.cumple_dia is not null then
    new.cumple_guardado := now();
  end if;
  return new;
end;
$$;
create trigger profiles_cumple_alta before insert on public.profiles
  for each row execute function public._perfil_cumple_alta();
