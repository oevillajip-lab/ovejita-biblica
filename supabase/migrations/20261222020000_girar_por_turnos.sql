-- ¡A girar! por turnos, como un juego de ruleta de verdad:
--  * cada vez que te toca, la ruleta gira para vos (categoría al azar) y te
--    da una pregunta de esa categoría que nadie vio en el desafío;
--  * acertar te da la tarjeta de esa categoría y seguís girando; fallar le
--    pasa el turno al otro (que tiene ruleta.turno_horas para jugar);
--  * gana el primero que junta una tarjeta de cada categoría.
-- La pregunta da ruleta.giro_seg segundos más (lo que dura el giro).
-- Trivia sigue igual: las mismas preguntas para los dos.

update public.app_config
   set value = value || jsonb_build_object('ruleta', jsonb_build_object(
         'categorias', jsonb_build_array('antiguo', 'nuevo', 'personajes', 'milagros', 'libros'),
         'turno_horas', 24, 'giro_seg', 4, 'max_preguntas', 120))
 where key = 'desafios' and not value ? 'ruleta';

-- ¿Es un juego de ruleta? (desafios.juegos: "ruleta": true).
create or replace function public._desafio_es_ruleta(p_juego text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select (j ->> 'ruleta')::boolean
                     from jsonb_array_elements(public._desafio_cfg() -> 'juegos') j
                    where j ->> 'id' = p_juego), false);
$$;
revoke execute on function public._desafio_es_ruleta(text) from public, anon, authenticated;

create or replace function public._desafio_ruleta_categorias()
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array(select jsonb_array_elements_text(public._desafio_cfg() -> 'ruleta' -> 'categorias')),
                  array['antiguo', 'nuevo', 'personajes', 'milagros', 'libros']);
$$;
revoke execute on function public._desafio_ruleta_categorias() from public, anon, authenticated;

-- Segundos para responder una pregunta (en la ruleta, más lo del giro).
create or replace function public._desafio_seg(p_juego text, p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select public._desafio_segundos(p_user)
         + case when public._desafio_es_ruleta(p_juego)
                then coalesce((public._desafio_cfg() -> 'ruleta' ->> 'giro_seg')::integer, 4) else 0 end;
$$;
revoke execute on function public._desafio_seg(text, uuid) from public, anon, authenticated;

-- Las tarjetas de un jugador: las categorías en que acertó.
create or replace function public._desafio_tarjetas(p_id bigint, p_user uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array(
    select distinct q.category from public.desafio_turnos t
      join public.trivia_questions q on q.id = t.pregunta_id
     where t.desafio_id = p_id and t.user_id = p_user and t.correcta
       and q.category = any (public._desafio_ruleta_categorias())
     order by 1), '{}');
$$;
revoke execute on function public._desafio_tarjetas(bigint, uuid) from public, anon, authenticated;

create or replace function public._desafio_nuevo(me uuid, p_rival uuid, p_juego text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._desafio_cfg();
  a1 public.age_group;
  a2 public.age_group;
  maximo integer := coalesce((cfg ->> 'preguntas_max')::integer, 30);
  ids bigint[];
  cats text[];
  nuevo bigint;
begin
  if (select count(*) from public.desafios d
      where d.retador = me and d.estado in ('retador', 'esperando', 'rival'))
     >= coalesce((cfg ->> 'cola_max')::integer, 3) then
    return jsonb_build_object('ok', false, 'reason', 'queue_full');
  end if;
  -- Minijuego: sin preguntas; los dos juegan el mismo escenario (semilla)
  -- con la dificultad del grupo de edad (niños o mayores).
  if public._desafio_es_mini(p_juego) then
    insert into public.desafios (juego, retador, rival, preguntas, categorias, semilla, nivel_edad)
    values (p_juego, me, p_rival, '{}', '{}', floor(random() * 2147483647)::integer,
            case public._grupo_edad(me) when 'ninos' then 1 else 2 end)
    returning id into nuevo;
    return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
  end if;
  select age_group into a1 from public.profiles where user_id = me;
  select age_group into a2 from public.profiles where user_id = p_rival;
  if a1 = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  -- Ruleta: sin lista armada; cada uno gira y recibe su pregunta en el
  -- momento (desafio_pregunta).
  if public._desafio_es_ruleta(p_juego) then
    insert into public.desafios (juego, retador, rival, preguntas, categorias)
    values (p_juego, me, p_rival, '{}', '{}') returning id into nuevo;
    return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
  end if;
  -- Preguntas que sirvan para las dos edades; si no alcanzan, para alguna.
  select array_agg(id), array_agg(category) into ids, cats from (
    select tq.id, tq.category from public.trivia_questions tq
    where tq.enabled and tq.format in ('opciones', 'verdadero_falso')
      and a1 = any (tq.age_groups) and a2 = any (tq.age_groups)
    order by random() limit maximo
  ) x;
  if coalesce(array_length(ids, 1), 0) < maximo then
    select array_agg(id), array_agg(category) into ids, cats from (
      select tq.id, tq.category from public.trivia_questions tq
      where tq.enabled and tq.format in ('opciones', 'verdadero_falso')
        and (a1 = any (tq.age_groups) or a2 = any (tq.age_groups))
      order by random() limit maximo
    ) x;
  end if;
  if coalesce(array_length(ids, 1), 0) = 0 then
    return jsonb_build_object('ok', false, 'reason', 'no_questions');
  end if;

  insert into public.desafios (juego, retador, rival, preguntas, categorias)
  values (p_juego, me, p_rival, ids, cats) returning id into nuevo;
  return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
end;
$$;
revoke execute on function public._desafio_nuevo(uuid, uuid, text) from public, anon, authenticated;

create or replace function public.desafio_pregunta(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
  t public.desafio_turnos;
  q public.trivia_questions;
  seg integer := public._desafio_segundos(auth.uid());
  maximo integer;
  hechas integer;
  aciertos integer;
  cats text[] := public._desafio_ruleta_categorias();
  cat text;
  edad public.age_group;
begin
  perform public._desafio_barrer(me);
  select * into d from public.desafios where id = p_id for update;
  if not found or me not in (d.retador, d.rival) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if d.estado = 'esperando' and me = d.rival then
    update public.desafios set estado = 'rival' where id = p_id returning * into d;
  end if;
  if not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn', 'estado', d.estado);
  end if;
  -- Ruleta: gira para mí ahora (categoría al azar) y me da una pregunta de
  -- esa categoría que nadie vio en este desafío. Gana quien junta primero
  -- una tarjeta (un acierto) de cada categoría.
  if public._desafio_es_ruleta(d.juego) then
    seg := public._desafio_seg(d.juego, me);
    select * into t from public.desafio_turnos
      where desafio_id = p_id and user_id = me and respondida is null
      order by idx desc limit 1;
    if not found then
      if (select count(*) from public.desafio_turnos where desafio_id = p_id)
         >= coalesce((public._desafio_cfg() -> 'ruleta' ->> 'max_preguntas')::integer, 120) then
        perform public._desafio_resolver(p_id);
        return jsonb_build_object('ok', false, 'reason', 'done');
      end if;
      select age_group into edad from public.profiles where user_id = me;
      cat := cats[1 + floor(random() * cardinality(cats))::integer];
      select * into q from public.trivia_questions tq
        where tq.enabled and tq.format in ('opciones', 'verdadero_falso') and tq.category = cat
          and edad = any (tq.age_groups)
          and not exists (select 1 from public.desafio_turnos x where x.desafio_id = p_id and x.pregunta_id = tq.id)
        order by random() limit 1;
      if q.id is null then
        -- Sin más de esa categoría: otra cualquiera de la ruleta.
        select * into q from public.trivia_questions tq
          where tq.enabled and tq.format in ('opciones', 'verdadero_falso') and tq.category = any (cats)
            and edad = any (tq.age_groups)
            and not exists (select 1 from public.desafio_turnos x where x.desafio_id = p_id and x.pregunta_id = tq.id)
          order by random() limit 1;
      end if;
      if q.id is null then
        perform public._desafio_resolver(p_id);
        return jsonb_build_object('ok', false, 'reason', 'done');
      end if;
      select count(*) into hechas from public.desafio_turnos where desafio_id = p_id and user_id = me;
      insert into public.desafio_turnos (desafio_id, user_id, idx, pregunta_id)
      values (p_id, me, hechas, q.id)
      returning * into t;
    end if;
    select * into q from public.trivia_questions where id = t.pregunta_id;
    return jsonb_build_object(
      'ok', true,
      'idx', t.idx,
      'numero', t.idx + 1,
      'maximo', cardinality(cats),
      'aciertos', cardinality(public._desafio_tarjetas(p_id, me)),
      'pregunta', q.question,
      'opciones', to_jsonb(q.options),
      'categoria', q.category,
      'ruleta', true,
      'tarjetas', to_jsonb(public._desafio_tarjetas(p_id, me)),
      'tarjetas_rival', to_jsonb(public._desafio_tarjetas(p_id,
                          case when me = d.retador then d.rival else d.retador end)),
      'segundos', public._desafio_segundos(me),
      'restante', greatest(0, seg - extract(epoch from (now() - t.servida)))::numeric(6, 1)
    );
  end if;

  maximo := coalesce(array_length(d.preguntas, 1), 0);
  aciertos := case when me = d.retador then d.retador_aciertos else d.rival_aciertos end;

  select * into t from public.desafio_turnos
    where desafio_id = p_id and user_id = me and respondida is null
    order by idx desc limit 1;
  if not found then
    select count(*) into hechas from public.desafio_turnos where desafio_id = p_id and user_id = me;
    if hechas >= maximo then
      perform public._desafio_fin_turno(p_id, me);
      return jsonb_build_object('ok', false, 'reason', 'done');
    end if;
    insert into public.desafio_turnos (desafio_id, user_id, idx, pregunta_id)
    values (p_id, me, hechas, d.preguntas[hechas + 1])
    returning * into t;
  end if;

  select * into q from public.trivia_questions where id = t.pregunta_id;
  return jsonb_build_object(
    'ok', true,
    'idx', t.idx,
    'numero', t.idx + 1,
    'maximo', maximo,
    'aciertos', aciertos,
    'pregunta', q.question,
    'opciones', to_jsonb(q.options),
    'categoria', d.categorias[t.idx + 1],
    'segundos', seg,
    'restante', greatest(0, seg - extract(epoch from (now() - t.servida)))::numeric(6, 1)
  );
end;
$$;
revoke all on function public.desafio_pregunta(bigint) from public, anon;
grant execute on function public.desafio_pregunta(bigint) to authenticated;

create or replace function public.desafio_responder(p_id bigint, p_idx integer, p_opcion integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
  t public.desafio_turnos;
  q public.trivia_questions;
  a_tiempo boolean;
  bien boolean;
  aciertos integer;
  fin boolean;
begin
  select * into d from public.desafios where id = p_id for update;
  if not found or not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn');
  end if;
  select * into t from public.desafio_turnos
    where desafio_id = p_id and user_id = me and idx = p_idx for update;
  if not found or t.respondida is not null then
    return jsonb_build_object('ok', false, 'reason', 'not_served');
  end if;
  select * into q from public.trivia_questions where id = t.pregunta_id;
  a_tiempo := t.servida + make_interval(secs => public._desafio_seg(d.juego, me)
                + coalesce((public._desafio_cfg() ->> 'gracia')::integer, 3)) >= now();
  bien := a_tiempo and p_opcion = q.correct_index;
  update public.desafio_turnos set opcion = p_opcion, correcta = bien, respondida = now()
    where desafio_id = p_id and user_id = me and idx = p_idx;

  if bien then
    if me = d.retador then
      update public.desafios set retador_aciertos = retador_aciertos + 1 where id = p_id
        returning retador_aciertos into aciertos;
    else
      update public.desafios set rival_aciertos = rival_aciertos + 1 where id = p_id
        returning rival_aciertos into aciertos;
    end if;
  else
    aciertos := case when me = d.retador then d.retador_aciertos else d.rival_aciertos end;
  end if;
  if public._desafio_es_ruleta(d.juego) then
    -- Ruleta: acertar da la tarjeta de su categoría y se sigue girando;
    -- con todas, gana. Fallar le pasa el turno al otro.
    if bien and cardinality(public._desafio_tarjetas(p_id, me)) >= cardinality(public._desafio_ruleta_categorias()) then
      perform public._desafio_resolver(p_id);
      fin := true;
    elsif not bien then
      perform public._desafio_fin_turno(p_id, me);
      fin := true;
    else
      fin := false;
    end if;
    return jsonb_build_object(
      'ok', true,
      'correcta', bien,
      'a_tiempo', a_tiempo,
      'correct_index', q.correct_index,
      'explicacion', q.explanation,
      'referencia', q.reference,
      'aciertos', cardinality(public._desafio_tarjetas(p_id, me)),
      'tarjetas', to_jsonb(public._desafio_tarjetas(p_id, me)),
      'fin', fin
    ) || case when fin then public.desafio_ver(p_id) else '{}'::jsonb end;
  end if;
  fin := not bien or p_idx + 1 >= coalesce(array_length(d.preguntas, 1), 0);
  if fin then
    perform public._desafio_fin_turno(p_id, me);
  end if;
  return jsonb_build_object(
    'ok', true,
    'correcta', bien,
    'a_tiempo', a_tiempo,
    'correct_index', q.correct_index,
    'explicacion', q.explanation,
    'referencia', q.reference,
    'aciertos', aciertos,
    'fin', fin
  ) || case when fin then public.desafio_ver(p_id) else '{}'::jsonb end;
end;
$$;
revoke all on function public.desafio_responder(bigint, integer, integer) from public, anon;
grant execute on function public.desafio_responder(bigint, integer, integer) to authenticated;

create or replace function public._desafio_fin_turno(p_id bigint, p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  horas integer := coalesce((public._desafio_cfg() -> 'ruleta' ->> 'turno_horas')::integer, 24);
  otro uuid;
begin
  select * into d from public.desafios where id = p_id for update;
  -- Ruleta: el turno pasa al otro (con turno_horas para jugar). La primera
  -- vez el desafío le llega como nuevo; después, «¡Te toca!».
  if public._desafio_es_ruleta(d.juego) then
    if d.estado = 'retador' and p_user = d.retador then
      if not exists (select 1 from public.desafio_turnos where desafio_id = p_id and user_id = d.rival) then
        update public.desafios set estado = 'esperando', enviado = now(),
          vence = now() + make_interval(hours => horas) where id = p_id;
        return;
      end if;
      update public.desafios set estado = 'rival', vence = now() + make_interval(hours => horas) where id = p_id;
      otro := d.rival;
    elsif d.estado = 'rival' and p_user = d.rival then
      update public.desafios set estado = 'retador', vence = now() + make_interval(hours => horas) where id = p_id;
      otro := d.retador;
    else
      return;
    end if;
    perform public._aviso(otro, 'desafio', '¡Te toca!',
      public._desafio_nombre(p_user) || ' falló en ¡A girar!. ¡Gira tú!',
      jsonb_build_object('desafio_id', p_id));
    return;
  end if;
  if d.estado = 'retador' and p_user = d.retador then
    update public.desafios set
      estado = 'esperando', enviado = now(),
      vence = now() + make_interval(hours => coalesce((public._desafio_cfg() ->> 'vence_horas')::integer, 24))
    where id = p_id;
  elsif d.estado = 'rival' and p_user = d.rival then
    perform public._desafio_resolver(p_id);
  end if;
end;
$$;
revoke execute on function public._desafio_fin_turno(bigint, uuid) from public, anon, authenticated;

create or replace function public._desafio_barrer(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t record;
  mini jsonb := public._desafio_cfg() -> 'minijuegos';
  gracia integer := coalesce((public._desafio_cfg() ->> 'gracia')::integer, 3);
begin
  for t in
    select dt.desafio_id, dt.user_id, dt.idx
    from public.desafio_turnos dt
    join public.desafios d on d.id = dt.desafio_id
    where (d.retador = p_user or d.rival = p_user)
      and d.estado in ('retador', 'rival')
      and dt.respondida is null
      and dt.servida + make_interval(secs => public._desafio_seg(d.juego, dt.user_id) + gracia) < now()
  loop
    update public.desafio_turnos set correcta = false, respondida = now()
      where desafio_id = t.desafio_id and user_id = t.user_id and idx = t.idx;
    perform public._desafio_fin_turno(t.desafio_id, t.user_id);
  end loop;

  -- Minijuego empezado y nunca terminado (se cerró la app sin avisar):
  -- pasado su tiempo máximo cuenta como no terminado.
  for t in
    select dm.desafio_id, dm.user_id
    from public.desafio_marcas dm
    join public.desafios d on d.id = dm.desafio_id
    where (d.retador = p_user or d.rival = p_user)
      and d.estado in ('retador', 'rival')
      and dm.terminado is null
      and dm.empezado + make_interval(secs => coalesce((mini -> d.juego ->> 'max_seg')::integer, 600) + 60) < now()
  loop
    update public.desafio_marcas set terminado = now(), completo = false, valor = 0
      where desafio_id = t.desafio_id and user_id = t.user_id;
    perform public._desafio_fin_turno(t.desafio_id, t.user_id);
  end loop;

  -- Ruleta: el que tenía el turno no jugó en su tiempo: pierde (como
  -- abandonar).
  for t in
    select d.id, case when d.estado = 'retador' then d.retador else d.rival end as quien
    from public.desafios d
    where (d.retador = p_user or d.rival = p_user) and d.estado in ('retador', 'rival')
      and d.vence is not null and d.vence < now() and public._desafio_es_ruleta(d.juego)
      and not exists (select 1 from public.desafio_turnos dt where dt.desafio_id = d.id and dt.respondida is null)
  loop
    perform public._desafio_resolver(t.id, t.quien);
  end loop;

  -- Vencidos: con su aviso al que desafió.
  for t in
    select d.id from public.desafios d
    where (d.retador = p_user or d.rival = p_user) and d.estado = 'esperando' and d.vence < now()
  loop
    perform public._desafio_vencer(t.id);
  end loop;

  -- El retador empezó pero nunca respondió nada en 2 horas: se anula.
  update public.desafios d set estado = 'anulado', terminado = now()
    where (d.retador = p_user or d.rival = p_user) and d.estado = 'retador'
      and d.creado < now() - interval '2 hours'
      and not exists (select 1 from public.desafio_turnos dt where dt.desafio_id = d.id)
      and not exists (select 1 from public.desafio_marcas dm where dm.desafio_id = d.id);
end;
$$;
revoke execute on function public._desafio_barrer(uuid) from public, anon, authenticated;

create or replace function public._desafio_filas(p_id bigint, p_user uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  m public.desafio_marcas;
  tope numeric;
  aciertos integer;
  tiempo bigint;
  respondidas integer;
  ok boolean;
  v_ms bigint;
begin
  select * into d from public.desafios where id = p_id;
  if not found then
    return '[]'::jsonb;
  end if;

  if not public._desafio_es_mini(d.juego) then
    -- Preguntas: aciertos y, si empatan, el que respondió más rápido (el
    -- tiempo sale de cuándo se sirvió y se respondió cada pregunta).
    aciertos := case when p_user = d.retador then d.retador_aciertos else d.rival_aciertos end;
    tope := public._desafio_segundos(p_user) + coalesce((public._desafio_cfg() ->> 'gracia')::integer, 3);
    select count(*),
           coalesce(sum(least(extract(epoch from (coalesce(t.respondida, t.servida + make_interval(secs => tope)) - t.servida)),
                              tope) * 1000), 0)::bigint
      into respondidas, tiempo
    from public.desafio_turnos t
    where t.desafio_id = p_id and t.user_id = p_user;
    return jsonb_build_array(
      jsonb_build_object('id', 'valida', 'valor', case when respondidas > 0 then 1 else 0 end,
                         'orden', 'oculta', 'k', case when respondidas > 0 then 1 else 0 end))
      -- Ruleta: primero las tarjetas (categorías ganadas).
      || case when public._desafio_es_ruleta(d.juego) then jsonb_build_array(
           jsonb_build_object('id', 'tarjetas', 'valor', cardinality(public._desafio_tarjetas(p_id, p_user)),
                              'orden', 'mas', 'k', cardinality(public._desafio_tarjetas(p_id, p_user))))
         else '[]'::jsonb end
      || jsonb_build_array(
      jsonb_build_object('id', 'aciertos', 'valor', aciertos, 'orden', 'mas', 'k', aciertos),
      jsonb_build_object('id', 'tiempo', 'valor', tiempo, 'orden', 'menos', 'k', -tiempo),
      jsonb_build_object('id', 'preguntas', 'valor', respondidas, 'orden', 'info'));
  end if;

  select * into m from public.desafio_marcas
    where desafio_id = p_id and user_id = p_user and terminado is not null;
  if not found then
    return jsonb_build_array(jsonb_build_object('id', 'valida', 'valor', 0, 'orden', 'oculta', 'k', 0));
  end if;
  ok := coalesce(m.completo, false) and coalesce(m.valor, 0) > 0
        or (d.juego in ('bloques', 'honda', 'rebano') and coalesce(m.completo, false));
  v_ms := coalesce(m.ms, 0);

  return jsonb_build_array(
    jsonb_build_object('id', 'valida', 'valor', case when ok then 1 else 0 end,
                       'orden', 'oculta', 'k', case when ok then 1 else 0 end))
  || case d.juego
    when 'laberinto' then jsonb_build_array(
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos', 'k', case when ok then -v_ms else 0 end),
      jsonb_build_object('id', 'corazones', 'valor', coalesce(m.extra, 0), 'orden', 'mas', 'k', coalesce(m.extra, 0)),
      jsonb_build_object('id', 'espigas', 'valor', public._dato(m.datos, 'espigas'), 'orden', 'mas',
                         'k', public._dato(m.datos, 'espigas')))
    when 'memoria' then jsonb_build_array(
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos', 'k', case when ok then -v_ms else 0 end),
      jsonb_build_object('id', 'intentos', 'valor', coalesce(m.extra, 0), 'orden', 'menos', 'k', -coalesce(m.extra, 0)),
      jsonb_build_object('id', 'parejas', 'valor', public._dato(m.datos, 'parejas'), 'orden', 'info'))
    when 'bloques' then jsonb_build_array(
      jsonb_build_object('id', 'aguanto', 'valor', v_ms, 'orden', 'mas', 'k', case when ok then v_ms / 100 else 0 end),
      jsonb_build_object('id', 'filas', 'valor', coalesce(m.extra, 0), 'orden', 'mas', 'k', coalesce(m.extra, 0)),
      jsonb_build_object('id', 'piezas', 'valor', public._dato(m.datos, 'piezas'), 'orden', 'mas',
                         'k', public._dato(m.datos, 'piezas')))
    when 'honda' then jsonb_build_array(
      jsonb_build_object('id', 'puntos', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'piedras', 'valor', coalesce(m.extra, 0), 'orden', 'menos', 'k', -coalesce(m.extra, 0)),
      jsonb_build_object('id', 'golpes', 'valor', public._dato(m.datos, 'golpes'), 'orden', 'menos',
                         'k', -public._dato(m.datos, 'golpes')),
      jsonb_build_object('id', 'pedradas', 'valor', public._dato(m.datos, 'pedradas'), 'orden', 'info'))
    when 'rebano' then jsonb_build_array(
      jsonb_build_object('id', 'ovejas', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'ultima', 'valor', public._dato(m.datos, 'ultima_ms'), 'orden', 'menos',
                         'k', case when coalesce(m.puntos, 0) > 0 then -public._dato(m.datos, 'ultima_ms') else 0 end),
      jsonb_build_object('id', 'promedio', 'valor',
                         case when coalesce(m.puntos, 0) > 0
                              then public._dato(m.datos, 'ultima_ms') / m.puntos else 0 end,
                         'orden', 'info'))
    else '[]'::jsonb
  end;
end;
$$;
revoke execute on function public._desafio_filas(bigint, uuid) from public, anon, authenticated;

create or replace function public.desafio_ver(p_id bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id,
    'juego', d.juego,
    'soy_retador', d.retador = auth.uid(),
    'otro', o.uid,
    'otro_nombre', public._desafio_nombre(o.uid),
    'otro_personaje', coalesce(m.character_id, 'ovejita'),
    'otro_color', p.avatar_color,
    'estado', d.estado,
    'mis_aciertos', case when d.retador = auth.uid() then d.retador_aciertos else d.rival_aciertos end,
    'sus_aciertos', case when d.estado = 'terminado'
                         then case when d.retador = auth.uid() then d.rival_aciertos else d.retador_aciertos end end,
    'resultado', case when d.estado <> 'terminado' then null
                      when d.empate then 'empate'
                      when d.ganador = auth.uid() then 'gane' else 'perdi' end,
    'abandono', case when d.abandono is null then null
                     when d.abandono = auth.uid() then 'yo' else 'otro' end,
    'premio', case when d.retador = auth.uid() then d.premio_retador else d.premio_rival end,
    'cobrado', case when d.retador = auth.uid() then d.cobrado_retador else d.cobrado_rival end,
    'perlas', coalesce((select pe.ganadas from public.perlas pe
                        where pe.user_id = auth.uid() and pe.grupo = public._grupo_edad(auth.uid())), 0),
    'mi_marca', (select public._desafio_marca_json(dm) from public.desafio_marcas dm
                 where dm.desafio_id = d.id and dm.user_id = auth.uid() and dm.terminado is not null),
    'su_marca', case when d.estado = 'terminado' then
                  (select public._desafio_marca_json(dm) from public.desafio_marcas dm
                   where dm.desafio_id = d.id and dm.user_id = o.uid and dm.terminado is not null) end,
    'marcador', public._desafio_marcador(d.id, auth.uid()),
    'vence', d.vence,
    -- Ruleta: las tarjetas de cada uno se ven durante todo el desafío.
    'mis_tarjetas', case when public._desafio_es_ruleta(d.juego)
                         then to_jsonb(public._desafio_tarjetas(d.id, auth.uid())) end,
    'sus_tarjetas', case when public._desafio_es_ruleta(d.juego)
                         then to_jsonb(public._desafio_tarjetas(d.id, o.uid)) end,
    'creado', d.creado,
    'revancha_de', d.revancha_de,
    'revancha_id', (select r.id from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado' limit 1),
    'revancha_hasta', case
      when d.estado = 'terminado' and d.rival = auth.uid() and d.revancha_de is null
           and not exists (select 1 from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado')
           and d.creado + make_interval(hours => coalesce((public._desafio_cfg() ->> 'mismo_amigo_horas')::integer, 24)) > now()
      then d.creado + make_interval(hours => coalesce((public._desafio_cfg() ->> 'mismo_amigo_horas')::integer, 24))
    end
  )
  from public.desafios d
  cross join lateral (select case when d.retador = auth.uid() then d.rival else d.retador end as uid) o
  left join public.profiles p on p.user_id = o.uid
  left join public.mascots m on m.user_id = o.uid
  where d.id = p_id and auth.uid() in (d.retador, d.rival);
$$;
revoke all on function public.desafio_ver(bigint) from public, anon;
grant execute on function public.desafio_ver(bigint) to authenticated;

-- ¡A girar! es de ruleta.
update public.app_config
   set value = jsonb_set(value, '{juegos}', (
     select jsonb_agg(case when j ->> 'id' = 'girar'
                           then j || '{"ruleta": true, "reglas": "Gira la ruleta y responde: si aciertas, ganas la tarjeta de esa categoría y vuelves a girar; si fallas, le toca a tu rival. Gana el primero que junta las tarjetas de todas las categorías. Cada turno tiene 24 horas."}'::jsonb
                           else j end order by i)
       from jsonb_array_elements(value -> 'juegos') with ordinality t(j, i)))
 where key = 'desafios' and jsonb_typeof(value -> 'juegos') = 'array';
