-- ¡A girar!: el desafiado siempre llega a jugar, y con las dos tarjetas
-- completas gana el que tardó menos.
--
-- Antes, si el retador juntaba las seis de una sentada, el desafío se daba
-- por terminado y el desafiado perdía sin haber respondido una sola
-- pregunta. Eso es lo que se comprueba acá.
insert into public.friendships (requester, addressee, status)
values (:'ana', :'caro', 'accepted') on conflict do nothing;
update public.profiles set age_group = 'adults' where user_id in (:'ana', :'caro');

create function pg_temp.responder(p_id bigint, quien uuid, bien boolean) returns jsonb language plpgsql as $$
declare t public.desafio_turnos; q public.trivia_questions;
begin
  perform set_config('request.jwt.claim.sub', quien::text, false);
  perform public.desafio_pregunta(p_id);
  select * into t from public.desafio_turnos where desafio_id = p_id and user_id = quien and respondida is null;
  select * into q from public.trivia_questions where id = t.pregunta_id;
  return public.desafio_responder(p_id, t.idx,
    case when bien then q.correct_index else (q.correct_index + 1) % array_length(q.options, 1) end);
end $$;

-- Acierta hasta juntar todas las tarjetas (o hasta que el desafío termine).
create function pg_temp.juntar_todas(p_id bigint, quien uuid) returns void language plpgsql as $$
declare i integer := 0; r jsonb;
begin
  loop
    r := pg_temp.responder(p_id, quien, true);
    i := i + 1;
    exit when (r ->> 'fin')::boolean or i > 200;
  end loop;
end $$;

-- ---------- 1. Juntar las seis no deja al otro afuera ----------
select pg_temp.como(:'ana');
create temp table d1 as select (public.desafio_crear(:'caro', 'girar') ->> 'id')::bigint as id;
select pg_temp.juntar_todas((select id from d1), :'ana');

select pg_temp.debe(cardinality(public._desafio_tarjetas((select id from d1), :'ana'))
  = cardinality(public._desafio_ruleta_categorias()), 'Ana juntó las seis tarjetas de una');
select pg_temp.debe((select estado from public.desafios where id = (select id from d1)) <> 'terminado',
  'el desafío NO termina: Caro todavía no jugó ninguna');
select pg_temp.debe((select ganador from public.desafios where id = (select id from d1)) is null,
  'y no hay ganador todavía');
select pg_temp.debe((select estado from public.desafios where id = (select id from d1)) = 'esperando',
  'le queda el turno a Caro');
select pg_temp.debe((select vence > now() + interval '23 hours' from public.desafios where id = (select id from d1)),
  'con sus 24 horas para jugarlo');
select pg_temp.debe(exists (select 1 from public.avisos
                             where user_id = :'caro' and cuerpo like '%juntó las%'),
  'y el aviso le dice lo que tiene que igualar');

-- Caro falla la primera: ahí sí pierde, y no se le devuelve el turno a quien
-- ya no puede sumar nada.
select pg_temp.debe((pg_temp.responder((select id from d1), :'caro', false) ->> 'fin')::boolean,
  'Caro falla y se termina su intento');
select pg_temp.debe((select estado from public.desafios where id = (select id from d1)) = 'terminado',
  'el desafío se resuelve ahí: no queda dando vueltas');
select pg_temp.debe((select ganador from public.desafios where id = (select id from d1)) = :'ana',
  'gana Ana, que había juntado las seis');

-- ---------- 2. Si los dos las juntan, gana el que tardó menos ----------
select pg_temp.como(:'ana');
create temp table d2 as select (public.desafio_crear(:'caro', 'girar') ->> 'id')::bigint as id;
select pg_temp.juntar_todas((select id from d2), :'ana');

-- Ana tardó: cada respuesta suya, al tope. (En la prueba las respuestas son
-- instantáneas, así que el tiempo se pone a mano.)
update public.desafio_turnos set servida = respondida - interval '12 seconds'
 where desafio_id = (select id from d2) and user_id = :'ana';

select pg_temp.juntar_todas((select id from d2), :'caro');
select pg_temp.debe(cardinality(public._desafio_tarjetas((select id from d2), :'caro'))
  = cardinality(public._desafio_ruleta_categorias()), 'Caro también junta las seis');
select pg_temp.debe((select estado from public.desafios where id = (select id from d2)) = 'terminado',
  'con los dos completos, el desafío se resuelve');
select pg_temp.debe((select ganador from public.desafios where id = (select id from d2)) = :'caro',
  'gana Caro, que tardó menos');

-- ---------- 3. En la ruleta, el tiempo pesa más que los aciertos ----------
-- La rueda puede repetir una categoría ya ganada, así que juntar las seis le
-- puede costar más aciertos a uno que a otro por suerte. Eso no puede
-- decidir un desafío.
do $$
declare
  v_filas jsonb := public._desafio_filas((select id from d2), (select retador from public.desafios where id = (select id from d2)));
  v_pos_t integer := null;
  v_pos_a integer := null;
  i integer;
begin
  for i in 0 .. jsonb_array_length(v_filas) - 1 loop
    if v_filas -> i ->> 'id' = 'tiempo' then v_pos_t := i; end if;
    if v_filas -> i ->> 'id' = 'aciertos' then v_pos_a := i; end if;
  end loop;
  if v_pos_t is null then
    raise exception 'FALLA: la ruleta no desempata por tiempo';
  end if;
  if v_pos_a is not null and (v_filas -> v_pos_a ->> 'orden') <> 'info' then
    raise exception 'FALLA: en la ruleta los aciertos siguen desempatando, y eso premia la suerte de la rueda';
  end if;
  if v_pos_a is not null and v_pos_a < v_pos_t then
    raise exception 'FALLA: los aciertos aparecen antes que el tiempo';
  end if;
end $$;

-- La trivia no se toca: ahí los aciertos sí son mérito, porque todos
-- responden las mismas preguntas y nadie gana ni pierde por dónde cayó una
-- rueda. El cambio es solo para la ruleta.
do $$
declare v_def text := pg_get_functiondef('public._desafio_filas(bigint,uuid)'::regprocedure);
  v_trivia text;
begin
  -- La rama de los que NO son ruleta tiene que seguir desempatando por
  -- aciertos. Es la que viene después del «else» del caso de la ruleta.
  v_trivia := substr(v_def, position('else jsonb_build_array(' in v_def));
  if position('''id'', ''aciertos'', ''valor'', aciertos, ''orden'', ''mas''' in v_trivia) = 0 then
    raise exception 'FALLA: la trivia dejó de desempatar por aciertos';
  end if;
end $$;
