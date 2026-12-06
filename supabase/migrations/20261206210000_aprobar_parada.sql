-- Aprobar una parada: lo decide el servidor, no la app.
--
-- Antes la app mandaba una sola nota: el promedio redondeado de sus pruebas.
-- Con eso una prueba buena tapaba dos fracasos ((3+0+0)/3 = 1 estrella) y la
-- historia, que da 3 solo por mirarla, alcanzaba para avanzar sin acertar
-- nada. Ahora la app manda el detalle de cada prueba y el servidor saca la
-- nota y decide, con las exigencias en app_config para poder apretar o
-- aflojar la dificultad sin compilar la app.

-- ---------------------------------------------------------------------------
-- Exigencias para aprobar una parada.
insert into public.app_config (key, value)
values ('aventura', jsonb_build_object(
  'aprobar', jsonb_build_object(
    -- Pruebas que no suman nota: se miran, no se juegan.
    'no_puntua', jsonb_build_array('historia'),
    -- Cada prueba que puntúa tiene que llegar por lo menos a esto.
    'minimo_prueba', 1,
    -- Y la parada entera tiene que llegar por lo menos a esto.
    'minimo_estrellas', 1
  )
))
on conflict (key) do update
  set value = public.app_config.value || excluded.value;

-- Lee una exigencia de la aventura.
create or replace function public._avn(p_ruta text[], p_defecto jsonb)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select c.value #> p_ruta
                   from public.app_config c where c.key = 'aventura'), p_defecto);
$$;
revoke execute on function public._avn(text[], jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- La nota de la parada a partir del detalle de sus pruebas.
--
-- p_pruebas llega como [{"j": "trivia", "e": 2}, ...]: «j» es el tipo de
-- prueba y «e» sus estrellas. Devuelve null si no hay detalle (app vieja),
-- para que el llamador use la nota que mandó la app.
create or replace function public._parada_nota(p_pruebas jsonb)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  no_puntua jsonb := public._avn('{aprobar,no_puntua}', jsonb_build_array('historia'));
  min_prueba integer := coalesce((public._avn('{aprobar,minimo_prueba}', '1'))::integer, 1);
  min_total integer := coalesce((public._avn('{aprobar,minimo_estrellas}', '1'))::integer, 1);
  p jsonb;
  estrellas integer;
  suma integer := 0;
  cuantas integer := 0;
  nota integer;
begin
  if p_pruebas is null or jsonb_typeof(p_pruebas) <> 'array' then
    return null;
  end if;

  for p in select * from jsonb_array_elements(p_pruebas) loop
    -- Las pruebas que no puntúan no suman ni restan.
    if no_puntua ? coalesce(p ->> 'j', '') then
      continue;
    end if;
    estrellas := least(greatest(coalesce((p ->> 'e')::integer, 0), 0), 3);
    -- Una sola prueba por debajo del mínimo voltea la parada entera: así no
    -- se puede fallar todo y pasar porque otra prueba salió bien.
    if estrellas < min_prueba then
      return 0;
    end if;
    suma := suma + estrellas;
    cuantas := cuantas + 1;
  end loop;

  -- Parada sin ninguna prueba que puntúe (solo historia): se aprueba.
  if cuantas = 0 then
    return min_total;
  end if;

  -- Hacia abajo, no redondeado: 2 de 3 pruebas bien no es «casi todo bien».
  nota := suma / cuantas;
  if nota < min_total then
    return 0;
  end if;
  return nota;
end;
$$;
revoke execute on function public._parada_nota(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- _complete_stop recibe el detalle y saca la nota cuando viene.
--
-- Las firmas viejas se van: con el parámetro nuevo opcional quedarían dos
-- funciones buenas para la misma llamada y Postgres no sabría cuál usar.
drop function public._complete_stop(bigint, timestamptz, integer, integer, boolean);
create or replace function public._complete_stop(p_play_id bigint, p_finished timestamptz, stop_index integer,
                                      earned_stars integer, p_en_linea boolean default true,
                                      p_pruebas jsonb default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  my_slot text := public.save_slot();
  nota integer := public._parada_nota(p_pruebas);
  stars_now integer;
  day date := public.game_day();
  first_time boolean;
  is_final boolean := false;
  zone_end integer;
  zona_n integer;
  r_steps integer := 0;
  r_food integer := 0;
  r_coins integer := 0;
  replays integer;
  mult numeric := 1;
  totals jsonb;
begin
  -- Con detalle manda el servidor; sin detalle (app vieja) vale lo que mandó.
  stars_now := least(greatest(coalesce(nota, earned_stars, 0), 0), 3);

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
      zona_n := z;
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

  -- Zona terminada: queda anotada y, si las que siguen ya las había jugado
  -- (antes de que se reordenara el mapa), se saltan solas.
  if first_time and stars_now >= 1 and is_final then
    insert into public.map_zonas_jugadas (user_id, slot, zona)
      select auth.uid(), my_slot, public._zona_id(zona_n) where public._zona_id(zona_n) is not null
    on conflict do nothing;
    perform public._zonas_saltar(auth.uid(), my_slot);
    select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot;
  end if;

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
    perform public.bump_missions('zona_' || coalesce(public._zona_id(zona_n), '?'), 1);
  end if;
  perform public._logros_revisar(auth.uid(), my_slot);

  return jsonb_build_object(
    'ok', true,
    'stars', stars_now,
    'stops_done', mp.stops_done,
    'zones_unlocked', mp.zones_unlocked,
    'first_time', first_time,
    'is_final', is_final,
    'pasos_awarded', r_steps,
    'espigas_awarded', r_food,
    'talentos_awarded', r_coins,
    'multiplicador', mult
  ) || totals;
end;
$$;
revoke execute on function public._complete_stop(bigint, timestamptz, integer, integer, boolean, jsonb)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Cerrar una parada con conexión: ahora con el detalle de las pruebas.
drop function public.complete_stop(bigint, integer, integer);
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
  if coalesce((res ->> 'ok')::boolean, false) and pl.lamp_drop is true
     and public._lamparas_juego_hoy(pl.id)
         < coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2) then
    update public.plays set got_lamps = 1 where id = pl.id;
    res := res || jsonb_build_object('lamps_awarded', 1) || public.give_rewards(0, 0, 0, 1);
  end if;
  return res;
end;
$$;

-- ---------------------------------------------------------------------------
-- La cola sin conexión también manda el detalle de las pruebas.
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
                                         coalesce((e ->> 'stars')::integer, 0), false,
                                         e -> 'pruebas');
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
