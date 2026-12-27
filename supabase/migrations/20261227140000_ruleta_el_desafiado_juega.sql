-- La ruleta: el desafiado siempre juega, y con las dos tarjetas completas
-- gana el que tardó menos.
--
-- Estaba mal de dos maneras.
--
-- 1. Si el retador juntaba las seis tarjetas de una sentada, el desafío se
--    daba por terminado ahí mismo y el desafiado perdía SIN HABER JUGADO una
--    sola pregunta. Ahora juntar las seis no cierra nada si el otro todavía
--    no respondió ninguna: le pasa el turno con un aviso que le dice lo que
--    tiene que igualar. Si falla una, pierde; si también junta las seis,
--    desempata el tiempo.
--    Y al revés: si el que va segundo falla cuando el otro ya tiene las
--    seis, se resuelve ahí. Devolverle el turno a quien ya no puede sumar
--    nada dejaría el desafío dando vueltas sin poder terminar.
--
-- 2. Al comparar, los aciertos pesaban más que el tiempo. En la ruleta eso
--    premia la suerte: la rueda puede caer en una categoría que ya ganaste,
--    así que juntar las seis le puede costar nueve aciertos a uno y seis a
--    otro sin que ninguno juegue mejor. Ahora la ruleta compara tarjetas y
--    después tiempo; los aciertos quedan a la vista como dato, sin
--    desempatar. La trivia no se toca: ahí los aciertos sí son mérito.

CREATE OR REPLACE FUNCTION public.desafio_responder(p_id bigint, p_idx integer, p_opcion integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  d public.desafios;
  t public.desafio_turnos;
  q public.trivia_questions;
  a_tiempo boolean;
  bien boolean;
  aciertos integer;
  fin boolean;
  v_otro uuid;
  v_todas integer;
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
    -- fallar le pasa el turno al otro.
    --
    -- Juntar las seis NO termina el desafío si el otro todavía no jugó
    -- ninguna. Antes sí: el que desafiaba las juntaba de una sentada y el
    -- desafiado perdía sin haber tocado la pantalla. Ahora le toca y tiene
    -- que igualarlo de una: si falla una, pierde; si también junta las seis,
    -- gana el que tardó menos.
    v_otro := case when me = d.retador then d.rival else d.retador end;
    v_todas := cardinality(public._desafio_ruleta_categorias());
    if bien and cardinality(public._desafio_tarjetas(p_id, me)) >= v_todas then
      if exists (select 1 from public.desafio_turnos
                  where desafio_id = p_id and user_id = v_otro and respondida is not null) then
        perform public._desafio_resolver(p_id);
      else
        update public.desafios
           set estado = case when me = d.retador then 'esperando' else 'rival' end,
               enviado = now(),
               vence = now() + make_interval(hours =>
                 coalesce((public._desafio_cfg() -> 'ruleta' ->> 'turno_horas')::integer, 24))
         where id = p_id;
        perform public._aviso(v_otro, 'desafio', '¡Te toca!',
          public._desafio_nombre(me) || ' juntó las ' || v_todas ||
          ' tarjetas de una. Para ganarle tenés que hacer lo mismo, y más rápido.',
          jsonb_build_object('desafio_id', p_id));
      end if;
      fin := true;
    elsif not bien then
      -- Si el otro ya juntó todas, fallar es perder: devolverle el turno a
      -- quien ya no puede sumar nada dejaría el desafío dando vueltas.
      if cardinality(public._desafio_tarjetas(p_id, v_otro)) >= v_todas then
        perform public._desafio_resolver(p_id);
      else
        perform public._desafio_fin_turno(p_id, me);
      end if;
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
$function$

;

CREATE OR REPLACE FUNCTION public._desafio_filas(p_id bigint, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
      -- Ruleta: primero las tarjetas (categorías ganadas), y después el
      -- tiempo. Los aciertos NO desempatan acá: la rueda puede repetir una
      -- categoría que ya tenés, así que juntar las seis le puede costar más
      -- aciertos a uno que a otro por pura suerte de rueda. Premiar eso
      -- sería premiar la suerte. Quedan a la vista como dato.
      || case when public._desafio_es_ruleta(d.juego) then jsonb_build_array(
           jsonb_build_object('id', 'tarjetas', 'valor', cardinality(public._desafio_tarjetas(p_id, p_user)),
                              'orden', 'mas', 'k', cardinality(public._desafio_tarjetas(p_id, p_user))),
           jsonb_build_object('id', 'tiempo', 'valor', tiempo, 'orden', 'menos', 'k', -tiempo),
           jsonb_build_object('id', 'aciertos', 'valor', aciertos, 'orden', 'info'),
           jsonb_build_object('id', 'preguntas', 'valor', respondidas, 'orden', 'info'))
         else jsonb_build_array(
      jsonb_build_object('id', 'aciertos', 'valor', aciertos, 'orden', 'mas', 'k', aciertos),
      jsonb_build_object('id', 'tiempo', 'valor', tiempo, 'orden', 'menos', 'k', -tiempo),
      jsonb_build_object('id', 'preguntas', 'valor', respondidas, 'orden', 'info')) end;
  end if;

  select * into m from public.desafio_marcas
    where desafio_id = p_id and user_id = p_user and terminado is not null;
  if not found then
    return jsonb_build_array(jsonb_build_object('id', 'valida', 'valor', 0, 'orden', 'oculta', 'k', 0));
  end if;
  ok := coalesce(m.completo, false) and coalesce(m.valor, 0) > 0
        or (d.juego in ('bloques', 'honda', 'rebano') and coalesce(m.completo, false))
        -- Juegos donde no terminar NO invalida la marca: encontrar 5 palabras
        -- de 6 es una marca legítima, solo peor que encontrar las 6. Vale
        -- cualquier partida que el servidor haya aceptado.
        or (d.juego in ('sopa', 'rompecabezas', 'salta', 'crucigrama') and coalesce(m.valor, 0) > 0);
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
    when 'sopa' then jsonb_build_array(
      jsonb_build_object('id', 'palabras', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos',
                         'k', case when ok then -v_ms else 0 end))
    -- Crucigrama: palabras completas; si empatan, el que tardó menos; y si
    -- aun así empatan, el que pidió menos ayudas. Las ayudas van últimas a
    -- propósito: es un desempate, no un castigo, así que pedir el versículo
    -- nunca te hace perder contra alguien que completó menos palabras.
    when 'crucigrama' then jsonb_build_array(
      jsonb_build_object('id', 'palabras', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos',
                         'k', case when ok then -v_ms else 0 end),
      jsonb_build_object('id', 'ayudas', 'valor', public._dato(m.datos, 'ayudas'), 'orden', 'menos',
                         'k', case when ok then -public._dato(m.datos, 'ayudas') else 0 end))
    when 'mimica' then jsonb_build_array(
      jsonb_build_object('id', 'aciertos', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'pasos', 'valor', coalesce(m.extra, 0), 'orden', 'menos',
                         'k', case when ok then -coalesce(m.extra, 0) else 0 end),
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos',
                         'k', case when ok then -v_ms else 0 end))
    when 'rompecabezas' then jsonb_build_array(
      jsonb_build_object('id', 'piezas', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'cambios', 'valor', coalesce(m.extra, 0), 'orden', 'menos',
                         'k', case when ok then -coalesce(m.extra, 0) else 0 end),
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos',
                         'k', case when ok then -v_ms else 0 end))
    when 'salta' then jsonb_build_array(
      jsonb_build_object('id', 'altura', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'corazones', 'valor', public._dato(m.datos, 'corazones'), 'orden', 'mas',
                         'k', case when ok then public._dato(m.datos, 'corazones') else 0 end),
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos',
                         'k', case when ok then -v_ms else 0 end))
    else '[]'::jsonb
  end;
end;
$function$;
