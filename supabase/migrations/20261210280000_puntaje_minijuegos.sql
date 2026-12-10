-- Puntaje y ranking de los minijuegos.
--
-- Cada juego cuenta lo que hizo en la partida (bloques rotos, espigas,
-- filas, ovejas...). El servidor lo convierte en puntos con app_config
-- 'puntaje' (cuánto vale cada cosa) y no acepta más de lo posible en el
-- tiempo que duró la partida (tope por minuto de cada cosa): así no se
-- puede inflar el récord. Guarda por juego y categoría (niños / mayores)
-- el récord (lo más alto en una partida) y el total acumulado. Sin conexión
-- la cuenta viaja con la partida (sync_offline) y se anota al volver.

insert into public.app_config (key, value) values ('puntaje', '{
  "_ayuda": "Puntos de los minijuegos. Por juego: puntos = cuánto vale cada cosa que se hace; tope_min = cuántas de esa cosa se aceptan como mucho por minuto de partida (lo que pase de ahí no suma: evita trampas). Sin tope_min se usa tope_min_comun.",
  "tope_min_comun": 120,
  "honda": {"puntos": {"bloque": 10, "golpe": 20, "goliat": 200, "espiga": 10}, "tope_min": {"goliat": 6}},
  "bloques": {"puntos": {"pieza": 10, "fila": 100}, "tope_min": {"pieza": 90, "fila": 40}},
  "viajera": {"puntos": {"caja": 10, "espiga": 10, "talento": 50, "meta": 200}, "tope_min": {"meta": 6}},
  "salta": {"puntos": {"espiga": 10, "talento": 50, "meta": 200}, "tope_min": {"meta": 6}},
  "figura": {"puntos": {"pieza": 10, "figura": 100}, "tope_min": {"figura": 20}},
  "rebano": {"puntos": {"oveja": 50, "espiga": 10}, "tope_min": {"oveja": 30}},
  "encuentra": {"puntos": {"encontrada": 100}, "tope_min": {"encontrada": 30}},
  "laberinto": {"puntos": {"espiga": 10, "salida": 200}, "tope_min": {"salida": 6}}
}'::jsonb)
on conflict (key) do nothing;

alter table public.plays add column if not exists puntos integer;

create table if not exists public.minijuego_puntajes (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  juego text not null,
  record integer not null default 0,
  record_at timestamptz,
  total bigint not null default 0,
  partidas integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key (user_id, slot, juego)
);
-- Solo por funciones (ranking_juego): nadie lee ni escribe directo.
alter table public.minijuego_puntajes enable row level security;
create index if not exists minijuego_puntajes_record on public.minijuego_puntajes (slot, juego, record desc);
create index if not exists minijuego_puntajes_total on public.minijuego_puntajes (slot, juego, total desc);

-- Convierte la cuenta de una partida en puntos (con los topes) y la anota.
create or replace function public._puntaje_anotar(p_play_id bigint, p_conteo jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  pl public.plays;
  cfg jsonb := coalesce((select value from public.app_config where key = 'puntaje'), '{}'::jsonb);
  juego_cfg jsonb;
  tope_comun numeric;
  minutos numeric;
  e record;
  cuantos integer;
  vale integer;
  tope integer;
  pts bigint := 0;
  fila public.minijuego_puntajes;
  antes integer;
begin
  select * into pl from public.plays where id = p_play_id for update;
  if not found or pl.user_id is distinct from auth.uid() then
    return jsonb_build_object('ok', false, 'reason', 'no_es_tuya');
  end if;
  if pl.kind <> 'minijuego' or pl.finished_at is null or pl.game is null then
    return jsonb_build_object('ok', false, 'reason', 'sin_terminar');
  end if;
  if pl.puntos is not null then
    return jsonb_build_object('ok', false, 'reason', 'ya_anotada', 'puntos', pl.puntos);
  end if;
  juego_cfg := cfg -> pl.game;
  if juego_cfg is null or jsonb_typeof(p_conteo) is distinct from 'object' then
    return jsonb_build_object('ok', false, 'reason', 'sin_puntaje');
  end if;
  tope_comun := coalesce((cfg ->> 'tope_min_comun')::numeric, 120);
  minutos := greatest(extract(epoch from pl.finished_at - pl.started_at), 1) / 60.0;

  for e in select key, value from jsonb_each(p_conteo) loop
    vale := (juego_cfg -> 'puntos' ->> e.key)::integer;
    continue when vale is null or jsonb_typeof(e.value) <> 'number';
    cuantos := greatest(least((e.value #>> '{}')::numeric, 1000000), 0)::integer;
    tope := ceil(coalesce((juego_cfg -> 'tope_min' ->> e.key)::numeric, tope_comun) * minutos)::integer;
    pts := pts + least(cuantos, tope)::bigint * vale;
  end loop;
  pts := least(pts, 2000000000);

  update public.plays set puntos = pts where id = pl.id;
  insert into public.minijuego_puntajes (user_id, slot, juego)
    values (pl.user_id, pl.slot, pl.game)
  on conflict do nothing;
  select record into antes from public.minijuego_puntajes
    where user_id = pl.user_id and slot = pl.slot and juego = pl.game for update;
  update public.minijuego_puntajes set
    record = greatest(record, pts::integer),
    record_at = case when pts > record then pl.finished_at else record_at end,
    total = total + pts,
    partidas = partidas + 1,
    updated_at = now()
  where user_id = pl.user_id and slot = pl.slot and juego = pl.game
  returning * into fila;

  return jsonb_build_object(
    'ok', true, 'puntos', pts, 'record', fila.record, 'total', fila.total,
    'partidas', fila.partidas, 'nuevo_record', pts > antes and pts > 0);
end;
$$;
revoke execute on function public._puntaje_anotar(bigint, jsonb) from public, anon, authenticated;

-- Lo llama la app al terminar un minijuego con conexión.
create or replace function public.puntaje_anotar(p_play_id bigint, p_conteo jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  return public._puntaje_anotar(p_play_id, p_conteo);
end;
$$;
revoke execute on function public.puntaje_anotar(bigint, jsonb) from public, anon;
grant execute on function public.puntaje_anotar(bigint, jsonb) to authenticated;

-- Ranking de un juego en mi categoría (niños / mayores): por récord (lo más
-- alto en una partida) o por total acumulado. Por páginas, de arriba abajo.
create or replace function public.ranking_juego(p_juego text, p_tipo text default 'record',
                                                p_desde integer default 0, p_cuantos integer default 50)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with base as (
    select mp.user_id,
           case when p_tipo = 'total' then mp.total else mp.record end as valor,
           mp.record, mp.total, mp.partidas
    from public.minijuego_puntajes mp
    where mp.juego = p_juego
      and mp.slot = public.save_slot()
      and public._mismo_grupo(mp.user_id, auth.uid())
      and not public._fuera_de_competencia(mp.user_id)
      and mp.partidas > 0
  ),
  puestos as (
    select b.*, rank() over (order by b.valor desc) as puesto from base b
  )
  select jsonb_build_object(
    'juego', p_juego,
    'tipo', case when p_tipo = 'total' then 'total' else 'record' end,
    'cuantos', (select count(*) from puestos),
    'lista', coalesce((
      select jsonb_agg(fila order by (fila ->> 'puesto')::integer, fila ->> 'nombre')
      from (
        select jsonb_build_object(
          'puesto', x.puesto,
          'pid', x.user_id,
          'nombre', left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
          'personaje', coalesce(m.character_id, 'ovejita'),
          'color', p.avatar_color,
          'valor', x.valor,
          'es_yo', x.user_id = auth.uid()) as fila
        from puestos x
        join public.profiles p on p.user_id = x.user_id
        left join public.mascots m on m.user_id = x.user_id
        order by x.puesto, x.user_id
        offset greatest(p_desde, 0)
        limit least(greatest(p_cuantos, 1), 100)
      ) t), '[]'::jsonb),
    'yo', (select jsonb_build_object('puesto', x.puesto, 'valor', x.valor, 'record', x.record,
                                     'total', x.total, 'partidas', x.partidas)
           from puestos x where x.user_id = auth.uid())
  )
  where auth.uid() is not null;
$$;
revoke execute on function public.ranking_juego(text, text, integer, integer) from public, anon;
grant execute on function public.ranking_juego(text, text, integer, integer) to authenticated;

-- sync_offline: igual que antes, más el puntaje de los minijuegos.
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
      elsif k not in ('parada', 'minijuego', 'biblia', 'trivia', 'girar') or min_secs is null then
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
