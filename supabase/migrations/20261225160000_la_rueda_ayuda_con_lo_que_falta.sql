-- La rueda de ¡A girar! favorece las categorías que te faltan.
--
-- Hasta ahora elegía una de las cinco completamente al azar, sin mirar
-- cuáles ya tenías ganadas: con cuatro ganadas, la última caía el 20 % de
-- las veces (cinco giros de promedio, y a veces quince). Ahora las que
-- faltan pesan más, y cuantas más tengas, más pesan las que te quedan.
--
-- Esto es solo del servidor: la app recibe la categoría ya decidida y hace
-- girar la rueda hasta ahí.

-- Qué categoría sale en la rueda. Antes era pareja: una de las cinco al
-- azar, sin mirar cuáles ya ganó el jugador. Por eso pasaba lo de siempre:
-- te falta UNA y la rueda te sigue dando las que ya tenés. Con cuatro
-- ganadas, la última caía el 20 % de las veces: cinco giros de promedio, y
-- rachas de quince.
--
-- Ahora las ganadas pesan 1 y las que faltan pesan «empuje» elevado a las
-- ganadas. Al principio casi no se nota (con una ganada, 21,8 % contra 20 %)
-- y aprieta al final (con cuatro, la última cae el 68 %: giro y medio). La
-- idea es que no sea eterna, pero tampoco obvia.
--
-- El empuje está en la configuración (desafios.ruleta.empuje): si queda muy
-- fácil o muy difícil se mueve ese número, sin compilar. Con 1 vuelve a ser
-- pareja, como antes.
create or replace function public._desafio_ruleta_elegir(p_ganadas text[])
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  cats text[] := public._desafio_ruleta_categorias();
  tengo text[] := coalesce(p_ganadas, '{}'::text[]);
  empuje numeric := greatest(coalesce((public._desafio_cfg() -> 'ruleta' ->> 'empuje')::numeric, 1.7), 1);
  ganadas integer;
  peso numeric;
  suma numeric := 0;
  corte numeric;
  acum numeric := 0;
  c text;
begin
  if cats is null or cardinality(cats) = 0 then
    return null;
  end if;
  -- Solo cuentan las ganadas que están en la rueda.
  select count(*) into ganadas from unnest(cats) x where x = any (tengo);
  peso := power(empuje, ganadas);
  foreach c in array cats loop
    suma := suma + case when c = any (tengo) then 1 else peso end;
  end loop;
  corte := random() * suma;
  foreach c in array cats loop
    acum := acum + case when c = any (tengo) then 1 else peso end;
    if corte < acum then
      return c;
    end if;
  end loop;
  return cats[cardinality(cats)];
end;
$$;
revoke execute on function public._desafio_ruleta_elegir(text[]) from public, anon, authenticated;

-- El empuje de la rueda, para poder moverlo sin compilar.
update public.app_config
   set value = jsonb_set(value, '{ruleta,empuje}', '1.7'::jsonb, true)
 where key = 'desafios';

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
  -- Ruleta: gira para mí ahora (la categoría la elige
  -- _desafio_ruleta_elegir, que favorece las que me faltan) y una pregunta de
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
      -- La rueda ya no es pareja: las categorías que al jugador le faltan
      -- pesan más, y cuantas más tenga, más pesan las que le quedan.
      cat := public._desafio_ruleta_elegir(public._desafio_tarjetas(p_id, me));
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
