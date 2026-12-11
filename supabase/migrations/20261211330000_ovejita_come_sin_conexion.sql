-- La ovejita come sin conexión y, bien alimentada, da un poco más.
--
-- 1) Sin conexión el teléfono le da de comer con su hora y lo que tiene
--    guardado; la comida llega con las partidas sin conexión (kind 'comida')
--    y el servidor la aplica a esa hora con la misma regla (_comer_en). Si
--    para entonces ya había comido o no le alcanzan las espigas, no cuenta.
-- 2) Con la panza bien llena (hambre hasta 'bien_alimentada'), cada premio
--    de avance suma 'premio_pct' por ciento más (give_rewards). Con hambre,
--    lo normal: no se pierde nada.

update public.app_config
   set value = jsonb_build_object('bien_alimentada', 40, 'premio_pct', 20) || value
 where key = 'hambre';

-- Darle de comer a la hora p_cuando (ahora, o la del teléfono sin conexión).
create or replace function public._comer_en(p_cuando timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.mascots;
  w public.wallets;
  hunger_then integer;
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
  -- Ya comió después (con conexión o en otra comida): esta no cuenta.
  if m.last_fed_at is not null and m.last_fed_at >= p_cuando then
    return jsonb_build_object('ok', false, 'reason', 'full', 'hunger', 0, 'espigas', w.espigas, 'cost', cost);
  end if;
  hunger_then := least(100, m.hunger + floor(
    extract(epoch from (p_cuando - coalesce(m.last_fed_at, m.created_at))) / 3600
    * coalesce((public.hambre_cfg() ->> 'por_hora')::numeric, 5))::integer);
  if hunger_then <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'full', 'hunger', 0, 'espigas', w.espigas, 'cost', cost);
  end if;
  if w.espigas < cost then
    return jsonb_build_object('ok', false, 'reason', 'no_food', 'espigas', w.espigas, 'cost', cost);
  end if;

  update public.mascots set hunger = 0, last_fed_at = p_cuando where user_id = auth.uid();
  update public.wallets set espigas = espigas - cost where user_id = w.user_id and slot = w.slot returning * into w;
  perform public.bump_missions('feed', 1);

  return jsonb_build_object('ok', true, 'hunger', 0, 'espigas', w.espigas, 'cost', cost, 'last_fed_at', p_cuando);
end;
$$;
revoke execute on function public._comer_en(timestamptz) from public, anon, authenticated;

-- Con conexión: la misma regla, ahora.
create or replace function public.feed_mascot()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public._comer_en(now());
$$;
revoke execute on function public.feed_mascot() from public, anon;
grant execute on function public.feed_mascot() to authenticated;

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
  m public.mascots;
  extra integer := 0;
begin
  if auth.uid() is null then
    return null;
  end if;
  -- Partida sin conexión de un juego con premios apagados
  -- (app_config.offline.premios): cuenta el avance, no paga.
  if current_setting('ovi.sin_premios', true) = 'on' then
    p_steps := 0;
    p_espigas := 0;
    p_talentos := 0;
    p_lamps := 0;
  end if;

  -- La ovejita bien alimentada (hambre hasta hambre.bien_alimentada) suma
  -- un poco más a lo que se avanza (hambre.premio_pct). Con hambre, lo
  -- normal: nunca se pierde nada.
  if p_steps > 0 then
    select * into m from public.mascots where user_id = auth.uid();
    if found and public.mascot_hunger_now(m)
                 <= coalesce((public.hambre_cfg() ->> 'bien_alimentada')::integer, 40) then
      extra := ceil(p_steps * coalesce((public.hambre_cfg() ->> 'premio_pct')::numeric, 20) / 100)::integer;
      p_steps := p_steps + extra;
    end if;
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
    'pasos_ovejita', extra,
    'steps', total_steps,
    'level', public.level_for_steps(total_steps),
    'espigas', w.espigas,
    'talentos', w.talentos
  ) || public.lamp_info(w);
end;
$$;

create or replace function public.sync_offline(p_events jsonb, p_wallet jsonb DEFAULT '{}'::jsonb)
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
  con_lampara constant text[] := array['parada', 'minijuego', 'trivia', 'girar'];
  sin_premios boolean;
  suspect_reasons constant text[] :=
    array['futuro', 'demasiado_rapido', 'superpuesto', 'id_reusado', 'tipo_invalido', 'formato_invalido'];
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  -- De a un envío por jugador: si la app manda lo mismo dos veces a la vez
  -- (al abrir se cruzan dos envíos), el segundo espera al primero y
  -- encuentra lo ya anotado, en vez de chocar con «ya existe».
  perform pg_advisory_xact_lock(hashtextextended('sync_offline:' || auth.uid()::text, 0));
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
      if k = any (con_lampara) and e ? 'play_id' then
        select p.id, p.finished_at is not null into own_play, ya_cerrada from public.plays p
        where p.id = (e ->> 'play_id')::bigint and p.user_id = auth.uid()
          and p.slot = my_slot and p.kind = k
          and p.started_at > now() - interval '2 days'
        for update;
      end if;
      st := (e ->> 'started_at')::timestamptz;
      fin := (e ->> 'finished_at')::timestamptz;
      min_secs := (cfg -> 'min_segundos' ->> k)::integer;

      if k = 'puntaje' then
        -- El puntaje de una partida que terminó con conexión pero no llegó
        -- a anotarse (se cortó la señal justo): no pasa por los controles
        -- de tiempo, la partida ya está cerrada en el servidor.
        why := null;
      elsif coalesce(ya_cerrada, false) then
        -- Se cerró con conexión y solo se perdió la respuesta: ya cobrada.
        why := 'ya_recibida';
      elsif char_length(cid) < 8 or st is null or fin is null then
        why := 'formato_invalido';
      elsif k not in ('parada', 'minijuego', 'biblia', 'trivia', 'girar', 'comida')
            or (min_secs is null and k <> 'comida') then
        why := 'tipo_invalido';
      elsif fin > now() + interval '2 minutes' or st > fin then
        why := 'futuro';
      elsif st < now() - make_interval(days => (cfg ->> 'dias_max')::integer) then
        why := 'muy_viejo';
      elsif extract(epoch from fin - st) < min_secs then
        why := 'demasiado_rapido';
      elsif k in ('trivia', 'girar')
            and extract(epoch from fin - st) < 2 * jsonb_array_length(coalesce(e -> 'respuestas', '[]'::jsonb)) then
        -- Cada respuesta lleva al menos un par de segundos.
        why := 'demasiado_rapido';
      elsif fin - st > make_interval(mins => (cfg ->> 'max_minutos')::integer) then
        why := 'demasiado_largo';
      elsif k = any (con_lampara)
            and not (coalesce(cfg -> 'juegos', to_jsonb(con_lampara)) ? k) then
        -- Ese juego no se permite sin conexión (app_config.offline.juegos).
        why := 'no_permitido_sin_conexion';
      elsif k = any (con_lampara) and exists (
        select 1 from public.plays p
        where p.user_id = auth.uid() and p.slot = my_slot
          and p.kind = any (con_lampara)
          and p.id is distinct from own_play
          and tstzrange(p.started_at, coalesce(p.finished_at, p.started_at + interval '40 minutes'))
              && tstzrange(st, fin)
      ) then
        why := 'superpuesto';
      end if;

      if why is null and k = any (con_lampara) then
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

          -- Sin conexión: sin Lámparas, sin maratón y sin multiplicador. Con
          -- los premios de ese juego apagados (app_config.offline.premios),
          -- cuenta el avance pero no paga (give_rewards lo lee).
          sin_premios := coalesce((cfg -> 'premios' ->> k)::boolean, true) is false;
          perform set_config('ovi.sin_premios', case when sin_premios then 'on' else 'off' end, true);
          if k = 'parada' then
            res := public._complete_stop(pid, fin, (e ->> 'stop_index')::integer,
                                         coalesce((e ->> 'stars')::integer, 0), false,
                                         e -> 'pruebas');
          elsif k in ('trivia', 'girar') then
            res := public._trivia_offline(pid, fin, coalesce(e -> 'respuestas', '[]'::jsonb));
          else
            res := public._finish_minigame(
              pid, fin, coalesce((e ->> 'stars')::integer, 0), left(e ->> 'game', 40),
              coalesce((e ->> 'level')::integer, 1), coalesce((e ->> 'espigas')::integer, 0),
              coalesce((e ->> 'talentos')::integer, 0), 0, false);
          end if;
          perform set_config('ovi.sin_premios', 'off', true);
          if sin_premios then
            res := res || jsonb_build_object('steps_awarded', 0, 'espigas_awarded', 0,
                                             'talentos_awarded', 0, 'lamps_awarded', 0,
                                             'sin_premios', true);
          end if;
          ok := coalesce((res ->> 'ok')::boolean, false);
          -- El puntaje del minijuego (ranking): lo recalcula el servidor.
          if ok and k = 'minijuego' and e ? 'conteo' then
            res := res || jsonb_build_object(
              'puntaje', public._puntaje_anotar(pid, e -> 'conteo'));
          end if;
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
      elsif why is null and k = 'puntaje' then
        res := public._puntaje_anotar((e ->> 'play_id')::bigint, e -> 'conteo');
        ok := coalesce((res ->> 'ok')::boolean, false)
              or res ->> 'reason' = 'ya_anotada';
        why := case when ok then null else coalesce(res ->> 'reason', 'rechazada') end;
      elsif why is null and k = 'comida' then
        -- La ovejita comió sin conexión (a la hora del teléfono): misma regla
        -- que con conexión, a esa hora; las espigas se descuentan ahora.
        res := public._comer_en(fin);
        ok := coalesce((res ->> 'ok')::boolean, false);
        why := case when ok then null else coalesce(res ->> 'reason', 'rechazada') end;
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
