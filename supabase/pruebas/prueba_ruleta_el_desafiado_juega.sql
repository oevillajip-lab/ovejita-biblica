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

-- ---------- 3. El orden del desempate: tarjetas, tiempo, aciertos ----------
-- Gana el que junta las categorías, no el que responde más. Por eso el
-- tiempo tiene que pesar MÁS que los aciertos: si los aciertos fueran antes,
-- ganaría el que tuvo peor suerte de rueda (más repetidas = más aciertos),
-- no el que jugó mejor.
-- Los aciertos entran terceros, y ahí sí suman: con las mismas tarjetas y el
-- mismo tiempo, responder más preguntas es haber sido más rápido por
-- pregunta con peor suerte.
do $$
declare
  v_filas jsonb := public._desafio_filas((select id from d2), (select retador from public.desafios where id = (select id from d2)));
  v_pos_tarjetas integer := null;
  v_pos_tiempo integer := null;
  v_pos_aciertos integer := null;
  i integer;
begin
  for i in 0 .. jsonb_array_length(v_filas) - 1 loop
    if v_filas -> i ->> 'id' = 'tarjetas' then v_pos_tarjetas := i; end if;
    if v_filas -> i ->> 'id' = 'tiempo' then v_pos_tiempo := i; end if;
    if v_filas -> i ->> 'id' = 'aciertos' then v_pos_aciertos := i; end if;
  end loop;
  if v_pos_tarjetas is null or v_pos_tiempo is null or v_pos_aciertos is null then
    raise exception 'FALLA: a la ruleta le falta alguno de sus tres criterios';
  end if;
  if not (v_pos_tarjetas < v_pos_tiempo and v_pos_tiempo < v_pos_aciertos) then
    raise exception 'FALLA: el orden no es tarjetas, tiempo, aciertos';
  end if;
  if (v_filas -> v_pos_tarjetas ->> 'orden') <> 'mas' then
    raise exception 'FALLA: las tarjetas no mandan';
  end if;
  if (v_filas -> v_pos_tiempo ->> 'orden') <> 'menos' then
    raise exception 'FALLA: el tiempo no desempata por menos';
  end if;
  if (v_filas -> v_pos_aciertos ->> 'orden') <> 'mas' then
    raise exception 'FALLA: los aciertos no desempatan en tercer lugar';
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

-- ---------- 4. Empate: premio para los dos, y NUNCA perlas ----------
-- Si empatan en tarjetas, en tiempo y en aciertos, es empate y los dos
-- cobran lo mismo. Las perlas son del ganador y no se reparten: un empate no
-- puede fabricarlas de a dos.
select pg_temp.debe(not ((select value -> 'premios' -> 'empate' from public.app_config
                           where key = 'desafios') ? 'perla'),
  'el premio de empate no trae perlas');
select pg_temp.debe(((select value -> 'premios' -> 'empate' from public.app_config
                       where key = 'desafios') -> 'espigas') is not null,
  'pero sí trae espigas: empatar no es irse con las manos vacías');

do $$
declare
  v_def text := pg_get_functiondef('public._desafio_resolver(bigint,uuid)'::regprocedure);
  v_rama text;
  v_desde integer;
begin
  -- La rama del empate va desde «if cmp = 0 then» hasta su return.
  v_desde := position('if cmp = 0 then' in v_def);
  if v_desde = 0 then
    raise exception 'FALLA: no se encuentra la rama del empate en _desafio_resolver';
  end if;
  v_rama := substr(v_def, v_desde);
  v_rama := substr(v_rama, 1, position('end if;' in v_rama));
  if position('_desafio_perla' in v_rama) > 0 then
    raise exception 'FALLA: el empate reparte perlas, y las perlas no se duplican';
  end if;
  if position('empate = true' in v_rama) = 0 then
    raise exception 'FALLA: la rama del empate no marca el desafío como empatado';
  end if;
end $$;
