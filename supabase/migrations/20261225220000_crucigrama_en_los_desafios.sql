-- El crucigrama entra en los desafíos.
--
-- Se puede desafiar porque los dos jugadores reciben el MISMO crucigrama: el
-- juego saca todo de Ovi.azar(), que en un desafío va con la semilla del
-- servidor, y el nivel lo pone el servidor. También el banco de letras: las
-- fichas de cada palabra se sortean al armar la partida y en orden de
-- palabra, no al elegirla, así que no dependen de en qué orden toca cada uno.
--
-- Y hay que decirle al servidor quién gana: el ganador no sale del número de
-- la marca, sino de una lista de criterios escrita juego por juego en
-- _desafio_filas, que termina en «else: ninguno». Sin su caso, el crucigrama
-- caería ahí y los dos tendrían listas vacías, iguales: empate siempre,
-- aunque uno hubiera completado el doble (ya pasó con la sopa, el
-- rompecabezas y ¡Salta!, ver 20261224240000).
--
-- Criterios: palabras completas, después menos tiempo, después menos ayudas.
--
-- No terminar NO invalida la marca: completar 5 palabras de 7 es una marca
-- legítima, solo peor que completar las 7.

update public.app_config
   set value = jsonb_set(value, '{juegos}', (value -> 'juegos') || jsonb_build_array(
         jsonb_build_object(
           'id', 'crucigrama', 'tipo', 'mini', 'marca', 'puntos',
           'unidad', jsonb_build_array('palabra', 'palabras'),
           'nombre', 'Crucigrama', 'corto', 'El cruci',
           'reglas', 'Los dos reciben el mismo crucigrama y las mismas pistas. Gana el que completa más palabras. Si empatan, el que tardó menos; y si siguen empatados, el que usó menos ayudas.')))
 where key = 'desafios'
   and value ? 'juegos'
   and not exists (
     select 1 from jsonb_array_elements(value -> 'juegos') j where j ->> 'id' = 'crucigrama');

-- Ajustes del desafío (app_config desafios.minijuegos): los que la app le
-- pasa al juego como Ovi.desafio, iguales para los dos.
--
-- Solo podés desafiar a alguien de tu mismo grupo de edad, pero dentro del
-- grupo uno puede estar en nivel 1 y el otro en 14. Por eso el nivel lo fija
-- el servidor: así los dos reciben el MISMO crucigrama.
--
-- Con nivel 3, un adulto recibe 6 palabras en una grilla de hasta 9 y unos
-- 4 minutos; un chico de 3 a 6, 4 palabras cortas. Para hacerlo más fácil o
-- más difícil se cambia este número, sin compilar ni rearmar nada.
--
-- min_seg y max_seg son el control del servidor: una partida más corta que
-- min_seg con todas las palabras completas no se acepta (es imposible), y
-- una más larga que max_seg tampoco.
update public.app_config
   set value = jsonb_set(value, '{minijuegos,crucigrama}',
         '{"nivel": 3, "min_seg": 20, "max_seg": 400}'::jsonb, true)
 where key = 'desafios';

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
