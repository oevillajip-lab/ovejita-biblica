-- Juego sin conexión: el teléfono anota las partidas que se juegan sin
-- internet y, al volver la conexión, las manda con sync_offline. El servidor
-- es el único que decide premios: valida tiempos, descuenta Lámparas, aplica
-- los mismos topes que con conexión y registra lo sospechoso en
-- cheat_alerts (se avisa al administrador por correo y notificación).

-- Partidas recibidas desde el teléfono (una por id del teléfono: si se
-- reenvía la misma, se devuelve el mismo resultado sin volver a premiar).
create table public.offline_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  client_id text not null check (char_length(client_id) between 8 and 64),
  kind text not null,
  payload jsonb not null default '{}'::jsonb,
  started_at timestamptz,
  finished_at timestamptz,
  received_at timestamptz not null default now(),
  accepted boolean not null,
  reason text,
  result jsonb,
  unique (user_id, client_id)
);
create index offline_events_user_time on public.offline_events (user_id, slot, finished_at);
alter table public.offline_events enable row level security;
revoke all on public.offline_events from anon, authenticated;

-- Posibles trampas, para avisar al administrador.
create table public.cheat_alerts (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text,
  reason text not null,
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  -- Cuándo se avisó por correo y por notificación.
  notified_at timestamptz,
  pushed_at timestamptz
);
create index cheat_alerts_pending on public.cheat_alerts (created_at) where notified_at is null;
alter table public.cheat_alerts enable row level security;
revoke all on public.cheat_alerts from anon, authenticated;

-- Configuración privada del administrador (app_config es de lectura
-- pública, así que el correo no va ahí): solo la lee el servidor.
create table public.admin_config (
  key text primary key,
  value jsonb not null
);
alter table public.admin_config enable row level security;
revoke all on public.admin_config from anon, authenticated;

-- A quién avisar de posibles trampas: solo a esta cuenta.
insert into public.admin_config (key, value) values
  ('alertas', '{"usuario": "ozkrv1@gmail.com", "correo": "ozkrv1@gmail.com"}'::jsonb)
on conflict (key) do nothing;

-- Reglas de las partidas sin conexión.
insert into public.app_config (key, value) values
  ('offline', '{"dias_max": 7, "max_por_envio": 40, "max_minutos": 40,
                "min_segundos": {"parada": 15, "minijuego": 10, "biblia": 20},
                "saldo_tolerancia": 50}'::jsonb)
on conflict (key) do nothing;

-- ---------------------------------------------------------------------------
-- Núcleo de una parada terminada: lo usan complete_stop (con conexión) y
-- sync_offline (sin conexión). p_finished es cuándo se terminó: define el
-- día de los topes.
-- ---------------------------------------------------------------------------
create or replace function public._complete_stop(
  p_play_id bigint, p_finished timestamptz, stop_index integer, earned_stars integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  my_slot text := public.save_slot();
  stars_now integer := least(greatest(earned_stars, 0), 3);
  day date := (p_finished at time zone 'America/Asuncion')::date;
  first_time boolean;
  is_final boolean := false;
  zone_end integer;
  r_steps integer := 0;
  r_food integer := 0;
  r_coins integer := 0;
  replays integer;
  totals jsonb;
begin
  insert into public.map_progress (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot for update;

  if stop_index < 0 or stop_index > mp.stops_done
     or stop_index >= public.stops_through_zone(mp.zones_unlocked) then
    return jsonb_build_object('ok', false, 'reason', 'locked', 'stops_done', mp.stops_done);
  end if;

  update public.plays set finished_at = p_finished where id = p_play_id;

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
    replays_day = day,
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

create or replace function public.complete_stop(play_id bigint, stop_index integer, earned_stars integer)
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
    and p.kind = 'parada' and p.finished_at is null
    and p.started_at > now() - interval '40 minutes'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;
  return public._complete_stop(pl.id, now(), stop_index, earned_stars);
end;
$$;

-- ---------------------------------------------------------------------------
-- Núcleo de un minijuego terminado (mismos topes con o sin conexión; el día
-- de los topes es el de p_finished).
-- ---------------------------------------------------------------------------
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
  lamps_today integer;
  pts integer := 0;
  esp integer;
  tal integer;
  lmp integer;
  cur integer;
  new_level integer;
begin
  select value -> 'caps' into caps from public.app_config where key = 'minigames';

  select count(*), coalesce(sum(got_talentos), 0), coalesce(sum(got_lamps), 0)
    into done_today, tal_today, lamps_today
  from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and (p.finished_at at time zone 'America/Asuncion')::date = day;

  if done_today < 5 then
    pts := 3 + 2 * least(greatest(earned_stars, 0), 3);
  end if;
  esp := least(greatest(p_espigas, 0), (caps ->> 'espigas_play')::integer);
  tal := least(greatest(p_talentos, 0), (caps ->> 'talentos_play')::integer,
               greatest(0, (caps ->> 'talentos_day')::integer - tal_today));
  lmp := least(greatest(p_lamps, 0), 1, greatest(0, (caps ->> 'lamps_day')::integer - lamps_today));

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
                                 p_espigas, p_talentos, p_lamps);
end;
$$;

-- ---------------------------------------------------------------------------
-- Partidas jugadas sin conexión.
--
-- p_events: lista de {id, kind ('parada' | 'minijuego' | 'biblia'),
--   started_at, finished_at, ...datos de la partida}. Si la partida empezó
--   con conexión y se cortó al terminar, trae play_id: se termina esa misma
--   partida (ya pagó su Lámpara).
-- p_wallet: lo que el teléfono mostraba ({espigas, talentos}), para detectar
--   saldos tocados.
-- Devuelve el resultado de cada partida y los totales finales.
-- ---------------------------------------------------------------------------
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
      if k in ('parada', 'minijuego') and e ? 'play_id' then
        select p.id into own_play from public.plays p
        where p.id = (e ->> 'play_id')::bigint and p.user_id = auth.uid()
          and p.slot = my_slot and p.kind = k and p.finished_at is null
          and p.started_at > now() - interval '2 days'
        for update;
      end if;
      st := (e ->> 'started_at')::timestamptz;
      fin := (e ->> 'finished_at')::timestamptz;
      min_secs := (cfg -> 'min_segundos' ->> k)::integer;

      if char_length(cid) < 8 or st is null or fin is null then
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
              lamps_at = case when lamps >= 5 then now() else lamps_at end
            where user_id = w.user_id and slot = w.slot;
          end if;
          if own_play is null then
            insert into public.plays (user_id, slot, kind, started_at)
            values (auth.uid(), my_slot, k, st)
            returning id into pid;
            perform public.bump_missions('play', 1);
          end if;

          if k = 'parada' then
            res := public._complete_stop(pid, fin, (e ->> 'stop_index')::integer,
                                         coalesce((e ->> 'stars')::integer, 0));
          else
            res := public._finish_minigame(
              pid, fin, coalesce((e ->> 'stars')::integer, 0), left(e ->> 'game', 40),
              coalesce((e ->> 'level')::integer, 1), coalesce((e ->> 'espigas')::integer, 0),
              coalesce((e ->> 'talentos')::integer, 0), coalesce((e ->> 'lamps')::integer, 0));
          end if;
          ok := coalesce((res ->> 'ok')::boolean, false);
          if not ok then
            why := coalesce(res ->> 'reason', 'rechazada');
            -- La Lámpara se devuelve si la partida no valió.
            if not tester and own_play is null then
              update public.wallets set lamps = least(10, lamps + 1)
              where user_id = w.user_id and slot = w.slot;
            end if;
            update public.plays set finished_at = fin where id = pid;
          end if;
        end if;
      elsif why is null and k = 'biblia' then
        res := public.read_bible_chapter();
        ok := coalesce((res ->> 'ok')::boolean, false);
        if not ok then
          why := coalesce(res ->> 'reason', 'rechazada');
        end if;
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

-- Cuenta del administrador (la única que recibe los avisos de trampa).
create or replace function public.admin_alert_user()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select u.id from auth.users u
  where lower(u.email) = lower((select value ->> 'usuario' from public.admin_config where key = 'alertas'))
  limit 1;
$$;
revoke execute on function public.admin_alert_user() from public, anon, authenticated;
grant execute on function public.admin_alert_user() to service_role;

revoke execute on function public._complete_stop(bigint, timestamptz, integer, integer) from public, anon, authenticated;
revoke execute on function public._finish_minigame(bigint, timestamptz, integer, text, integer, integer, integer, integer) from public, anon, authenticated;
revoke execute on function public.sync_offline(jsonb, jsonb) from public, anon;
grant execute on function public.sync_offline(jsonb, jsonb) to authenticated;
