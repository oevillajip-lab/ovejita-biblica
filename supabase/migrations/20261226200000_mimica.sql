-- Mímica bíblica: el primer juego para jugar DE A DOS, juntos, con un solo
-- teléfono. En HTML (juegos-html/mimica/ →
-- contenido/recursos/assets/juegos_web/mimica/). No va en el APK.
--
-- El que tiene el teléfono lee la escena y la actúa sin hablar; el otro
-- adivina en voz alta. Dos botones: ACERTÓ y PASO. Antes de empezar, el
-- juego muestra una pantalla que avisa que hace falta alguien al lado, y el
-- reloj recién arranca cuando tocan «¡Listos!». Ese aviso vive dentro del
-- juego a propósito: dentro de la app la portada la pone la app, así que un
-- aviso puesto en la intro no lo vería nadie.
--
-- Sale LARGADO (solo_probadores = false), como manda la regla: un juego en
-- pruebas no lo ve nadie, ni el probador, porque la app pide la lista de
-- juegos antes de identificarse.
--
-- Las escenas salen de contenido (juegos.json → mimica): los chicos (3 a 11)
-- ven solo las «faciles», de una sola acción; los grandes, esas y el
-- «resto». Agregar o sacar escenas no necesita compilar ni tocar esto.
--
-- Protección igual que el resto: el juego solo CUENTA aciertos; los puntos
-- los calcula el servidor con app_config.puntaje.mimica, con tope por
-- minuto, así no se puede inflar el récord.

insert into public.games (id, name, enabled, solo_probadores, age_groups, sort_order, config)
values ('mimica', 'Mímica bíblica', true, false,
        '{kids_3_6,kids_7_11,teens_12_17,adults}', 37,
        jsonb_build_object(
          'nuevo_hasta', '2027-03-31',
          'web', jsonb_build_object(
            'nombre', 'Mímica bíblica',
            'descripcion', 'Para jugar de a dos, juntos. Uno actúa la escena sin hablar y el otro adivina.',
            'portada', 'lado/ovejita-cabeza-guino.png',
            'horizontal', false,
            'estrellas', jsonb_build_array('Nueve escenas', 'Seis escenas', 'Tres escenas'))))
on conflict (id) do update
   set name = excluded.name,
       enabled = excluded.enabled,
       age_groups = excluded.age_groups,
       sort_order = excluded.sort_order,
       config = public.games.config || excluded.config;

-- Cuánto vale un acierto y cuántos se aceptan por minuto. Una pareja rápida
-- saca unos 15 en 60 segundos; 30 por minuto deja lugar de sobra para el que
-- juega muy rápido y corta cualquier número inventado.
update public.app_config
   set value = value || '{"mimica": {"puntos": {"acierto": 30}, "tope_min": {"acierto": 30}}}'::jsonb
 where key = 'puntaje';

-- Entra en los desafíos. Se puede desafiar porque las dos parejas reciben
-- LAS MISMAS escenas en el MISMO orden: el juego las revuelve con
-- Ovi.azar(), que en un desafío va con la semilla del servidor.
update public.app_config
   set value = jsonb_set(value, '{juegos}', (value -> 'juegos') || jsonb_build_array(
         jsonb_build_object(
           'id', 'mimica', 'tipo', 'mini', 'marca', 'puntos',
           'unidad', jsonb_build_array('escena', 'escenas'),
           'nombre', 'Mímica bíblica', 'corto', 'La mímica',
           'reglas', 'Se juega de a dos, juntos: uno actúa y el otro adivina. Las dos parejas reciben las mismas escenas. Gana la que acierta más. Si empatan, la que pasó menos veces; y si siguen empatadas, la que tardó menos.')))
 where key = 'desafios'
   and value ? 'juegos'
   and not exists (
     select 1 from jsonb_array_elements(value -> 'juegos') j where j ->> 'id' = 'mimica');

-- Control del servidor: una partida más corta que min_seg con muchos
-- aciertos es imposible, y una más larga que max_seg tampoco se acepta. No
-- lleva «nivel» porque el juego no cambia con el nivel: la única diferencia
-- es la edad, que decide qué escenas entran.
update public.app_config
   set value = jsonb_set(value, '{minijuegos,mimica}',
         '{"min_seg": 10, "max_seg": 150}'::jsonb, true)
 where key = 'desafios';

-- Quién gana: aciertos, después menos pasadas, después menos tiempo. Sin su
-- caso acá, la mímica caería en el «else» y las dos parejas tendrían listas
-- vacías e iguales: empate siempre, aunque una hubiera sacado el doble.
-- Las pasadas viajan en marca.extra, así que no hace falta tocar el
-- whitelist de datos de desafio_mini_terminar.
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
