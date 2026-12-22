-- ¡A girar! por turnos: cada uno gira y recibe su pregunta, acertar da la
-- tarjeta de la categoría, fallar pasa el turno, gana quien junta todas.
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'accepted') on conflict do nothing;
update public.profiles set age_group = 'adults' where user_id in (:'ana', :'caro');
select pg_temp.debe(public._desafio_es_ruleta('girar') and not public._desafio_es_ruleta('trivia'), 'girar es de ruleta');

-- Responde la pregunta abierta de alguien: bien o mal.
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

select pg_temp.como(:'ana');
create temp table d as select (public.desafio_crear(:'caro', 'girar') ->> 'id')::bigint as id;
select pg_temp.debe((select id from d) is not null, 'se crea el desafío de girar');
select pg_temp.debe((select cardinality(preguntas) from public.desafios where id = (select id from d)) = 0,
  'sin lista armada: cada uno gira');

-- Ana gira: pregunta de la ruleta, con su categoría.
select pg_temp.debe((public.desafio_pregunta((select id from d)) ->> 'ruleta')::boolean, 'la pregunta viene de la ruleta');
select pg_temp.debe((public.desafio_pregunta((select id from d)) ->> 'categoria')
  = any (public._desafio_ruleta_categorias()), 'cae en una categoría de la ruleta');
-- Acierta: gana esa tarjeta y sigue.
select pg_temp.debe(not (pg_temp.responder((select id from d), :'ana', true) ->> 'fin')::boolean, 'acertar sigue el turno');
select pg_temp.debe(cardinality(public._desafio_tarjetas((select id from d), :'ana')) = 1, 'ganó una tarjeta');
-- Falla: le toca a Caro (la primera vez, como desafío nuevo).
select pg_temp.debe((pg_temp.responder((select id from d), :'ana', false) ->> 'fin')::boolean, 'fallar termina el turno');
select pg_temp.debe((select estado from public.desafios where id = (select id from d)) = 'esperando', 'le llega a Caro');
-- Caro juega y falla: vuelve a Ana, con aviso.
select pg_temp.debe((pg_temp.responder((select id from d), :'caro', false) ->> 'fin')::boolean, 'Caro falla');
select pg_temp.debe((select estado from public.desafios where id = (select id from d)) = 'retador', 'vuelve el turno a Ana');
select pg_temp.debe(exists (select 1 from public.avisos where user_id = :'ana' and titulo = '¡Te toca!'), 'avisa a Ana que le toca');
select pg_temp.debe((select vence > now() + interval '23 hours' from public.desafios where id = (select id from d)), 'tiene 24 horas');

-- Ana acierta hasta juntar todas las tarjetas: gana.
do $$
declare i integer := 0; r jsonb; idd bigint := (select id from d);
begin
  loop
    r := pg_temp.responder(idd, '00000000-0000-0000-0000-00000000000a', true);
    i := i + 1;
    exit when (r ->> 'fin')::boolean or i > 200;
  end loop;
end $$;
select pg_temp.debe((select estado from public.desafios where id = (select id from d)) = 'terminado', 'termina al juntar todas');
select pg_temp.debe((select ganador from public.desafios where id = (select id from d)) = :'ana', 'gana quien juntó todas');
select pg_temp.debe(cardinality(public._desafio_tarjetas((select id from d), :'ana'))
  = cardinality(public._desafio_ruleta_categorias()), 'con todas las tarjetas');
select pg_temp.como(:'ana');
select pg_temp.debe(jsonb_array_length(public.desafio_ver((select id from d)) -> 'mis_tarjetas') = 5, 'desafio_ver muestra las tarjetas');
-- Nadie recibió una pregunta repetida.
select pg_temp.debe((select count(*) = count(distinct pregunta_id) from public.desafio_turnos where desafio_id = (select id from d)),
  'sin preguntas repetidas');

-- Turno vencido: pierde el que no jugó.
select pg_temp.como(:'ana');
create temp table d2 as select (public.desafio_crear(:'caro', 'girar') ->> 'id')::bigint as id;
select pg_temp.responder((select id from d2), :'ana', false);
select pg_temp.responder((select id from d2), :'caro', false);
update public.desafios set vence = now() - interval '1 minute' where id = (select id from d2);
select public._desafio_barrer(:'ana');
select pg_temp.debe((select estado = 'terminado' and ganador = :'caro' from public.desafios where id = (select id from d2)),
  'si no juega su turno a tiempo, pierde');
