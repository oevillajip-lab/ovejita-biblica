-- Los desafíos de la sopa, el rompecabezas y ¡Salta! SIEMPRE terminaban en
-- empate, aunque uno hubiera ganado con claridad.
--
-- El ganador no sale del número que guarda la marca, sino de una lista de
-- criterios escrita juego por juego acá (_desafio_filas), que termina en
-- «else: ninguno». Los tres juegos nuevos caían en ese «else»: las dos
-- listas quedaban vacías, iguales, y el servidor declaraba empate.
--
-- Ahora tienen los suyos:
--   sopa          palabras encontradas, y si empatan, menos tiempo
--   rompecabezas  piezas en su lugar, menos cambios, menos tiempo
--   salta         altura, corazones que le quedaron, menos tiempo
--
-- Y para los tres, no terminar NO invalida la marca: encontrar 5 palabras de
-- 6 es una marca legítima, solo peor que encontrar las 6. (En el laberinto o
-- memoria sí hace falta terminar: una carrera a medias no se puede comparar.)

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
        or (d.juego in ('bloques', 'honda', 'rebano') and coalesce(m.completo, false))
        -- Juegos donde no terminar NO invalida la marca: encontrar 5 palabras
        -- de 6 es una marca legítima, solo peor que encontrar las 6. Vale
        -- cualquier partida que el servidor haya aceptado.
        or (d.juego in ('sopa', 'rompecabezas', 'salta') and coalesce(m.valor, 0) > 0);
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
$$;
revoke execute on function public._desafio_filas(bigint, uuid) from public, anon, authenticated;
