-- Control de que un juego nuevo esté ENTERO antes de salir.
--
-- Esta prueba existe porque el mismo tipo de fallo pasó cinco veces, y cada
-- vez por una pieza distinta que nadie revisaba:
--
--   la sopa          invisible, por quedar en modo pruebas
--   tres juegos      tarjeta en blanco, por no tener portada
--   sopa, rompe…     empataban siempre, por no tener su caso de desempate
--   ¡Salta!          desempate por corazones muerto, porque el servidor no
--                    guardaba ese dato
--   el crucigrama    invisible otra vez, por lo mismo que la sopa
--
-- Ninguna de esas se arregla acordándose. Acá se recorren TODOS los juegos
-- configurados y se exige cada pieza. Si mañana se agrega uno y le falta algo,
-- esta prueba se cae en la subida y no llega a producción.
--
-- Todo lo que revisa es de servidor y contenido: nada de esto necesita
-- compilar el APK.
reset role;

-- ---------------------------------------------------------------------
-- 1. Nada queda en modo pruebas.
--
-- La app baja la lista de juegos una sola vez al arrancar, y si esa consulta
-- sale antes de que la sesión esté lista el servidor no sabe quién pregunta:
-- un juego con solo_probadores no se lo muestra a NADIE, ni al probador. O
-- sea que el modo pruebas hoy no sirve para probar; solo esconde el juego.
-- ---------------------------------------------------------------------
select pg_temp.debe(not exists (
    select 1 from public.games where enabled and solo_probadores),
  'ningún juego encendido quedó en modo pruebas (si no, no lo ve nadie)');

-- ---------------------------------------------------------------------
-- 2. Todo juego web encendido tiene portada y se puede desafiar.
--
-- Sin portada la app dibuja una tarjeta vacía. Y un juego nuevo tiene que
-- poder jugarse solo Y desafiarse: si no está en la lista de desafíos, queda
-- a medias.
-- ---------------------------------------------------------------------
do $$
declare g record;
begin
  for g in select id, config from public.games
            where enabled and config ? 'web' loop
    if coalesce(g.config -> 'web' ->> 'portada', '') = '' then
      raise exception 'FALLA: el juego «%» no tiene portada: la app dibuja una tarjeta vacía', g.id;
    end if;
    -- O se puede desafiar, o está escrito por qué no. Lo que no se acepta es
    -- que quede afuera sin que nadie lo haya decidido: así se perdieron tres
    -- juegos en los desafíos sin que se notara.
    if not public._desafio_juego_ok(g.id) and not (g.config -> 'web' ->> 'sin_desafio')::boolean is true then
      raise exception 'FALLA: al juego «%» no se lo puede desafiar y no dice por qué. O se agrega a app_config desafios.juegos, o se le pone config.web.sin_desafio con su motivo', g.id;
    end if;
    if (g.config -> 'web' ->> 'sin_desafio')::boolean is true
       and coalesce(g.config -> 'web' ->> 'sin_desafio_por_que', '') = '' then
      raise exception 'FALLA: el juego «%» está marcado sin desafío pero sin motivo escrito', g.id;
    end if;
    if not exists (select 1 from public.app_config
                    where key = 'puntaje' and value -> g.id ? 'tope_min') then
      raise exception 'FALLA: el juego «%» no tiene tope por minuto en app_config.puntaje: se le puede inflar el puntaje', g.id;
    end if;
  end loop;
end $$;
select pg_temp.debe(true, 'todo juego web tiene portada, desafío y tope de puntaje');

-- ---------------------------------------------------------------------
-- 3. Todo minijuego de desafío sabe decir quién ganó.
--
-- _desafio_filas termina en «else: ninguno». Un juego sin su caso cae ahí, los
-- dos jugadores reciben una lista vacía, iguales, y empatan siempre aunque uno
-- haya hecho el doble. Pasó con la sopa, el rompecabezas y ¡Salta! a la vez.
-- ---------------------------------------------------------------------
do $$
declare
  j record;
  v_ana uuid := (select id from auth.users limit 1);
  v_caro uuid := (select id from auth.users offset 1 limit 1);
  v_id bigint;
  v_filas jsonb;
begin
  for j in select e ->> 'id' as id, e ->> 'tipo' as tipo
             from public.app_config, jsonb_array_elements(value -> 'juegos') e
            where key = 'desafios' loop
    if j.tipo is distinct from 'mini' then
      continue;
    end if;
    insert into public.desafios (juego, retador, rival, preguntas, categorias)
    values (j.id, v_ana, v_caro, '{}', '{}')
    returning id into v_id;
    -- Dos marcas distintas: uno el doble que el otro, mismo tiempo.
    insert into public.desafio_marcas (desafio_id, user_id, empezado, terminado, ms, puntos, extra, completo, datos)
    values (v_id, v_ana, now() - interval '60 seconds', now(), 60000, 10, 10, true, '{}'),
           (v_id, v_caro, now() - interval '60 seconds', now(), 60000, 5, 20, false, '{}');

    v_filas := public._desafio_filas(v_id, v_ana);
    if v_filas is null or jsonb_array_length(v_filas) = 0 then
      raise exception 'FALLA: el minijuego «%» no tiene su caso en _desafio_filas: los dos jugadores empatan siempre', j.id;
    end if;
    -- Y alguno de sus criterios tiene que distinguirlos: si todos dan lo
    -- mismo con 10 contra 5, el desempate no mira nada de la partida.
    if public._desafio_filas(v_id, v_ana) = public._desafio_filas(v_id, v_caro) then
      raise exception 'FALLA: en «%» dos partidas muy distintas (10 contra 5) dan el mismo resultado: no hay forma de ganar', j.id;
    end if;
    delete from public.desafio_marcas where desafio_id = v_id;
    delete from public.desafios where id = v_id;
  end loop;
end $$;
select pg_temp.debe(true, 'todo minijuego de desafío distingue al ganador del perdedor');

-- ---------------------------------------------------------------------
-- 4. Si un desempate lee un dato de la partida, el servidor tiene que
--    guardarlo.
--
-- desafio_mini_terminar guarda SOLO los datos que cada juego declara; lo demás
-- lo tira. Si el desempate de un juego lee m.datos pero el juego no está en
-- esa lista, el criterio recibe 0 siempre y no decide nunca. Así estuvo el
-- desempate por corazones de ¡Salta!, sin que se notara desde afuera.
--
-- Se compara el texto de las dos funciones: cada juego que use m.datos en
-- _desafio_filas tiene que tener su rama en desafio_mini_terminar.
-- ---------------------------------------------------------------------
do $$
declare
  j text;
  v_filas text := pg_get_functiondef('public._desafio_filas(bigint,uuid)'::regprocedure);
  v_guarda text := pg_get_functiondef('public.desafio_mini_terminar(bigint,integer,integer,integer,boolean,jsonb)'::regprocedure);
  v_rama text;
  v_desde int;
  v_hasta int;
  v_usan text[] := '{}';
begin
  for j in select e ->> 'id' from public.app_config, jsonb_array_elements(value -> 'juegos') e
            where key = 'desafios' and e ->> 'tipo' = 'mini' loop
    v_desde := position('when ''' || j || '''' in v_filas);
    if v_desde = 0 then
      continue;
    end if;
    -- La rama del juego: desde su «when» hasta el siguiente.
    v_rama := substr(v_filas, v_desde);
    v_hasta := position('when ''' in substr(v_rama, 10));
    if v_hasta > 0 then
      v_rama := substr(v_rama, 1, v_hasta + 8);
    end if;
    if v_rama like '%m.datos%' then
      v_usan := v_usan || j;
      if position('when ''' || j || '''' in v_guarda) = 0 then
        raise exception 'FALLA: el desempate de «%» lee datos de la partida, pero desafio_mini_terminar no los guarda: siempre le van a llegar en 0', j;
      end if;
    end if;
  end loop;
  -- Que el control no quede vacío: si el texto de la función cambia de forma
  -- y el rastreo deja de encontrar nada, esto avisa en vez de pasar siempre.
  if not ('salta' = any (v_usan)) then
    raise exception 'FALLA: el rastreo no encontró que ¡Salta! use datos de la partida; revisar este control, está mirando mal';
  end if;
end $$;
select pg_temp.debe(true, 'los datos que usa cada desempate se guardan de verdad');

-- ---------------------------------------------------------------------
-- 5. La lista de juegos gratis no puede nombrar juegos que no existen.
--
-- Tenía «oveja_perdida», que no es el id de nada (el real es «oveja»), y por
-- eso ese regalo nunca se dio: un id mal escrito no falla, simplemente no
-- hace nada. Se permiten girar y parada, que son modos sin fila en games y
-- justamente por eso no tienen candado.
-- ---------------------------------------------------------------------
do $$
declare j text;
begin
  for j in select i from public.app_config, jsonb_array_elements_text(value -> 'iniciales') i
            where key = 'desbloqueos' loop
    if j not in ('girar', 'parada', 'todos')
       and not exists (select 1 from public.games g where g.id = j) then
      raise exception 'FALLA: la lista de juegos gratis nombra «%», que no es el id de ningún juego', j;
    end if;
  end loop;
end $$;
select pg_temp.debe(true, 'todos los juegos gratis de entrada existen de verdad');

-- ---------------------------------------------------------------------
-- 6. Un juego limitado por edad tiene que estar limitado de verdad.
--
-- ¿Dónde está la ovejita? y Arma la figura son solo para chicos hasta 11: de
-- 12 en adelante no tienen que aparecer en minijuegos. Y como todo juego
-- encendido, necesitan su portada, que es lo que les faltaba y lo que hacía
-- que salieran tarjetas en blanco.
-- ---------------------------------------------------------------------
do $$
declare g record;
begin
  for g in select id, age_groups, config from public.games
            where id in ('encuentra', 'figura') and enabled loop
    if 'teens_12_17' = any (g.age_groups) or 'adults' = any (g.age_groups) then
      raise exception 'FALLA: «%» tendría que ser solo para chicos hasta 11 años', g.id;
    end if;
    if not ('kids_3_6' = any (g.age_groups) and 'kids_7_11' = any (g.age_groups)) then
      raise exception 'FALLA: «%» tiene que estar para las dos franjas de chicos', g.id;
    end if;
  end loop;
end $$;
select pg_temp.debe(true, 'los juegos de chicos están limitados a los chicos');
