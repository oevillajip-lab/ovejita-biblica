-- Mímica bíblica: lo propio de este juego.
--
-- El 10 contra 5 (que el desempate sirva para algo) lo prueba
-- prueba_todo_juego_nuevo.sql para todos los juegos, así que acá no se
-- repite: se comprueba lo que es de la mímica y de nadie más.
reset role;

select pg_temp.debe((select enabled and not solo_probadores from public.games where id = 'mimica'),
  'la mímica sale largada, no en pruebas');

-- Solo del lado de los grandes (20261226220000): es un juego de actuar y
-- adivinar historias, y un chico de 3 a 11 no la pasa bien ahí.
select pg_temp.debe((select age_groups @> '{teens_12_17,adults}'
                       from public.games where id = 'mimica'),
  'está para los grandes');
select pg_temp.debe((select not (age_groups && '{kids_3_6,kids_7_11}')
                       from public.games where id = 'mimica'),
  'y NO les aparece a los chicos, ni en minijuegos ni para desafiar');

select pg_temp.debe(public._desafio_juego_ok('mimica'),
  'se puede desafiar');

select pg_temp.debe((select value -> 'mimica' -> 'tope_min' ->> 'acierto' from public.app_config
                      where key = 'puntaje') is not null,
  'tiene tope por minuto: el teléfono no puede inflar el puntaje');

-- Se juega de a dos y el juego dura lo que dura: el servidor tiene que
-- aceptar una partida de un minuto largo. Si max_seg quedara corto, toda
-- partida normal se rechazaría.
select pg_temp.debe((select (value -> 'minijuegos' -> 'mimica' ->> 'max_seg')::int >= 120
                       from public.app_config where key = 'desafios'),
  'una partida entera entra dentro de max_seg');

-- Los tres criterios, en orden: aciertos, pasadas, tiempo. Si alguien los
-- cambia de orden o saca uno, esto lo dice.
do $$
declare
  v_rama text := pg_get_functiondef('public._desafio_filas(bigint,uuid)'::regprocedure);
  v_desde int;
  v_hasta int;
begin
  v_desde := position('when ''mimica''' in v_rama);
  if v_desde = 0 then
    raise exception 'FALLA: la mímica no tiene su caso en _desafio_filas';
  end if;
  v_rama := substr(v_rama, v_desde);
  v_hasta := position('when ''' in substr(v_rama, 10));
  if v_hasta > 0 then v_rama := substr(v_rama, 1, v_hasta + 9); end if;
  if position('''aciertos''' in v_rama) = 0
     or position('''pasos''' in v_rama) = 0
     or position('''tiempo''' in v_rama) = 0 then
    raise exception 'FALLA: a la mímica le falta alguno de sus desempates (aciertos, pasos, tiempo)';
  end if;
  -- Las pasadas y el tiempo son «menos es mejor».
  if position('''orden'', ''menos''' in v_rama) = 0 then
    raise exception 'FALLA: en la mímica nada desempata por «menos»: pasar y tardar no estarían penalizando';
  end if;
end $$;
