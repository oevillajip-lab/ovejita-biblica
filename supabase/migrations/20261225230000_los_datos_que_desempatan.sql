-- El servidor guarda, de cada partida de desafío, SOLO los datos que ese juego
-- usa, como números enteros (v_datos). Lo que el teléfono mande de más se
-- tira: es la misma idea que el tope por minuto, no fiarse de lo que llega.
--
-- Esa lista tenía tres juegos de menos, y por eso dos desempates estaban
-- muertos sin que se notara:
--
--   crucigrama  manda «ayudas», que es su tercer desempate. Sin esto llegaba
--               siempre 0 y dos jugadores con las mismas palabras y el mismo
--               tiempo empataban, aunque uno hubiera pedido cuatro ayudas y
--               el otro una.
--   salta       manda «corazones», que es su segundo desempate (20261224200000).
--               Pasaba lo mismo: llegaba 0 y el criterio no decidía nunca.
--               El desafío igual se resolvía por altura y tiempo, así que el
--               fallo no se veía desde afuera.
--   sopa        manda «palabras», que no desempata (ya está en puntos) pero
--               sirve para comprobar que el teléfono informa lo mismo en los
--               dos lados.
--
-- Con los datos entran sus topes (corazones hasta 3, ayudas hasta 99), pero
-- NINGUNO exige que el dato venga: un teléfono con una versión vieja del juego
-- pierde ese desempate, nunca la partida.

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
    when 'salta' then jsonb_build_object('corazones', public._dato(p_datos, 'corazones'))
    when 'sopa' then jsonb_build_object('palabras', public._dato(p_datos, 'palabras'))
    when 'crucigrama' then jsonb_build_object('palabras', public._dato(p_datos, 'palabras'),
                                              'ayudas', public._dato(p_datos, 'ayudas'))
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
    -- Topes nada más, nunca «tiene que venir»: un dato que falta no puede
    -- anular una partida. Si un teléfono quedó con una versión vieja del
    -- juego y no manda las ayudas, pierde ese desempate, no la partida.
    -- (Probado: exigir que las palabras informadas coincidieran con los
    -- puntos tiraba abajo los desafíos de sopa que no mandaban el dato.)
    when 'salta' then public._dato(v_datos, 'corazones') <= 3
    when 'crucigrama' then public._dato(v_datos, 'ayudas') <= 99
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

