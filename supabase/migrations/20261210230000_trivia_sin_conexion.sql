-- Trivia y ¡A girar! sin conexión.
--
-- * trivia_lote(p_libros): un lote de preguntas con su respuesta para
--   guardar en el teléfono (cifrado): unas al azar de cada categoría (Trivia
--   y ¡A girar!) y las de los libros que pide la app (los del mundo actual
--   de la Aventura y los siguientes). Primero las que el jugador todavía no
--   acertó ni vio hace poco. Se ajusta en app_config.trivia_offline (activo,
--   por_categoria, por_libro, maximo, aviso_pocas, mundos_adelante), sin
--   compilar; aviso_pocas y mundos_adelante viajan con el lote a la app.
-- * sync_offline() acepta partidas 'trivia' y 'girar' jugadas sin conexión:
--   el servidor vuelve a corregir cada respuesta y paga como siempre, pero
--   sin racha, sin maratón y con un tope de pasos por día sin conexión
--   (economia.trivia.offline_pasos_dia).
--
-- Los desafíos y la liga no cambian: el servidor manda cada pregunta en el
-- momento y la cronometra; el lote del teléfono nunca se usa ahí.

insert into public.app_config (key, value)
values ('trivia_offline', '{"activo": true, "por_categoria": 25, "por_libro": 12, "maximo": 400, "aviso_pocas": 0.8, "mundos_adelante": 2}'::jsonb)
on conflict (key) do nothing;

update public.app_config
  set value = jsonb_set(value, '{trivia,offline_pasos_dia}', '60'::jsonb)
  where key = 'economia' and value ? 'trivia' and not (value -> 'trivia' ? 'offline_pasos_dia');

update public.app_config
  set value = jsonb_set(value, '{min_segundos}',
    coalesce(value -> 'min_segundos', '{}'::jsonb) || '{"trivia": 4, "girar": 4}'::jsonb)
  where key = 'offline' and not (value -> 'min_segundos' ? 'trivia');

-- Lote para jugar sin conexión.
create or replace function public.trivia_lote(p_libros text[] default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := coalesce((select value from public.app_config where key = 'trivia_offline'), '{}'::jsonb);
  my_slot text := public.save_slot();
  my_age public.age_group;
  por_cat integer := least(greatest(coalesce((cfg ->> 'por_categoria')::integer, 25), 0), 200);
  por_libro integer := least(greatest(coalesce((cfg ->> 'por_libro')::integer, 12), 0), 50);
  maximo integer := least(greatest(coalesce((cfg ->> 'maximo')::integer, 400), 0), 1000);
  ajustes jsonb := jsonb_build_object(
    'aviso_pocas', coalesce((cfg ->> 'aviso_pocas')::numeric, 0.8),
    'mundos_adelante', coalesce((cfg ->> 'mundos_adelante')::integer, 2));
  res jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if coalesce((cfg ->> 'activo')::boolean, true) is false then
    return jsonb_build_object('ok', true, 'preguntas', '[]'::jsonb, 'ajustes', ajustes);
  end if;
  select age_group into my_age from public.profiles where user_id = auth.uid();

  with base as (
    select tq.id, tq.question, tq.options, tq.correct_index, tq.reference,
           tq.explanation, tq.category, tq.format, tq.book,
           coalesce(s.correct_once, false) as acertada, s.last_seen
    from public.trivia_questions tq
    left join public.trivia_seen s
      on s.question_id = tq.id and s.user_id = auth.uid() and s.slot = my_slot
    where tq.enabled and (my_age is null or my_age = any (tq.age_groups))
  ), por_categoria as (
    select id from (
      select id, row_number() over (
        partition by category order by acertada, last_seen nulls first, random()) as n
      from base) x
    where n <= por_cat
  ), por_libro_q as (
    select id from (
      select id, row_number() over (
        partition by book order by acertada, last_seen nulls first, random()) as n
      from base where book = any (coalesce(p_libros, '{}'::text[]))) x
    where n <= por_libro
  ), elegidas as (
    -- Primero las de los mundos que siguen (sin esas no se avanza).
    select id from (
      select id, 0 as orden from por_libro_q
      union all
      select id, 1 from por_categoria where id not in (select id from por_libro_q)
    ) u
    order by orden
    limit maximo
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', b.id, 'p', b.question, 'o', b.options, 'c', b.correct_index,
           'r', b.reference, 'e', b.explanation, 'cat', b.category,
           'f', b.format, 'l', b.book)), '[]'::jsonb)
    into res
  from base b join elegidas e on e.id = b.id;

  return jsonb_build_object('ok', true, 'preguntas', res, 'ajustes', ajustes);
end;
$$;

revoke execute on function public.trivia_lote(text[]) from public, anon;
grant execute on function public.trivia_lote(text[]) to authenticated;

-- Corrige y paga las respuestas de una partida de preguntas jugada sin
-- conexión (la llama sync_offline).
create or replace function public._trivia_offline(p_play bigint, p_fin timestamptz, p_respuestas jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  my_age public.age_group;
  a jsonb;
  q public.trivia_questions;
  qid bigint;
  opcion integer;
  bien boolean;
  ya_acertada boolean;
  vistas bigint[] := '{}';
  n integer := 0;
  correctas integer := 0;
  pts integer := 0;
  food integer := 0;
  food_today integer;
  hoy_pasos integer;
  tope integer := public._eco('{trivia,offline_pasos_dia}', 60)::integer;
  max_resp integer := public._eco('{trivia,respuestas_por_partida}', 15)::integer;
  st public.trivia_stats;
  totals jsonb;
begin
  if jsonb_typeof(p_respuestas) is distinct from 'array' or jsonb_array_length(p_respuestas) = 0 then
    return jsonb_build_object('ok', false, 'reason', 'sin_respuestas');
  end if;
  if jsonb_array_length(p_respuestas) > max_resp then
    return jsonb_build_object('ok', false, 'reason', 'partida_llena');
  end if;
  select age_group into my_age from public.profiles where user_id = auth.uid();

  -- Lo ganado sin conexión en las últimas 24 horas (para el tope).
  select coalesce(sum((e.result ->> 'steps_awarded')::integer), 0) into hoy_pasos
  from public.offline_events e
  where e.user_id = auth.uid() and e.slot = my_slot and e.accepted
    and e.kind in ('trivia', 'girar') and e.finished_at > now() - interval '1 day';

  insert into public.trivia_stats (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into st from public.trivia_stats where user_id = auth.uid() and slot = my_slot for update;
  food_today := case when st.espigas_day = public.game_day() then st.espigas_today else 0 end;

  for a in select x from jsonb_array_elements(p_respuestas) as t(x) loop
    qid := (a ->> 'q')::bigint;
    opcion := (a ->> 'o')::integer;
    continue when qid is null or qid = any (vistas);
    vistas := vistas || qid;
    select * into q from public.trivia_questions
      where id = qid and enabled and (my_age is null or my_age = any (age_groups));
    continue when not found;
    n := n + 1;
    bien := opcion = q.correct_index;
    select s.correct_once into ya_acertada from public.trivia_seen s
      where s.user_id = auth.uid() and s.slot = my_slot and s.question_id = qid;
    if bien then
      correctas := correctas + 1;
      if not coalesce(ya_acertada, false) then
        pts := pts + public._eco('{trivia,pasos_primer_acierto}', 10)::integer;
        if food_today + food < public._eco('{trivia,espigas_dia}', 10) then
          food := food + 1;
        end if;
      else
        pts := pts + public._eco('{trivia,pasos_repetida}', 1)::integer;
      end if;
    end if;
    insert into public.trivia_seen (user_id, slot, question_id, last_seen, correct_once, respondida)
    values (auth.uid(), my_slot, qid, p_fin, bien, true)
    on conflict (user_id, slot, question_id) do update
      set correct_once = public.trivia_seen.correct_once or excluded.correct_once,
          last_seen = greatest(public.trivia_seen.last_seen, excluded.last_seen),
          respondida = true;
  end loop;

  if n = 0 then
    return jsonb_build_object('ok', false, 'reason', 'sin_respuestas');
  end if;
  pts := least(pts, greatest(tope - hoy_pasos, 0));

  update public.trivia_stats set
    espigas_today = food_today + food,
    espigas_day = public.game_day(),
    answered = answered + n,
    correct = correct + correctas,
    steps_earned_total = steps_earned_total + pts,
    updated_at = now()
  where user_id = auth.uid() and slot = my_slot;

  update public.plays set finished_at = p_fin, respuestas = n where id = p_play;

  totals := public.give_rewards(pts, food, 0);
  perform public.bump_missions('trivia_answer', n);
  if correctas > 0 then
    perform public.bump_missions('trivia_correct', correctas);
  end if;

  return jsonb_build_object(
    'ok', true, 'respondidas', n, 'correctas', correctas,
    'steps_awarded', pts, 'espigas_awarded', food) || totals;
end;
$$;

revoke execute on function public._trivia_offline(bigint, timestamptz, jsonb) from public, anon, authenticated;

-- sync_offline: igual que antes (20261206210000_aprobar_parada), más las
-- partidas 'trivia' y 'girar'.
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

      if coalesce(ya_cerrada, false) then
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

          -- Sin conexión: sin Lámparas, sin maratón y sin multiplicador.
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
