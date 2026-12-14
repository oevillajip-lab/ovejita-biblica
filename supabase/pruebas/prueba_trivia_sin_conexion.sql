-- Trivia sin conexión: el lote trae respuestas para el teléfono, y al
-- volver internet el servidor vuelve a corregir y paga con tope diario,
-- sin pagar dos veces y rechazando lo imposible de rápido.
select pg_temp.como(:'ana');

create temp table lote as select public.trivia_lote() l;
select pg_temp.debe(((select l from lote) ->> 'ok')::boolean, 'el lote se entrega');
select pg_temp.debe(jsonb_array_length((select l from lote) -> 'preguntas') > 0, 'el lote trae preguntas');
select pg_temp.debe(((select l from lote) -> 'preguntas' -> 0) ? 'c', 'cada pregunta trae su respuesta');
select pg_temp.debe(((select l from lote) #>> '{ajustes,mundos_adelante}')::int = 2, 'el lote trae cuántos mundos adelante guardar (los 2 que siguen al actual)');
select pg_temp.debe(((select l from lote) #>> '{ajustes,aviso_pocas}')::numeric = 0.8, 'el lote trae cuándo avisar que quedan pocas');

-- Con libros pedidos (mundos de la Aventura) vienen preguntas de esos libros.
reset role;
create temp table libro as
  select book from public.trivia_questions
  where enabled and book is not null group by book order by count(*) desc limit 1;
grant select on libro to public;
select pg_temp.como(:'ana');
create temp table lote_libro as select public.trivia_lote(array[(select book from libro)]) l;
select pg_temp.debe(
  (select count(*) from jsonb_array_elements((select l from lote_libro) -> 'preguntas') q
     join public.trivia_questions t on t.id::text = q ->> 'id'
    where t.book = (select book from libro)) > 0,
  'el lote trae preguntas de los libros de los mundos pedidos');

-- Dos preguntas de mayores: una bien, una mal.
reset role;
create temp table qs as
  select id, correct_index from public.trivia_questions
  where enabled and 'adults' = any (age_groups) order by id limit 6;
grant select on qs to public;
select pg_temp.como(:'ana');

create temp table r1 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'trivia-offline-0001', 'kind', 'trivia',
  'started_at', now() - interval '60 seconds', 'finished_at', now(),
  'respuestas', jsonb_build_array(
    jsonb_build_object('q', (select id from qs order by id limit 1),
                       'o', (select correct_index from qs order by id limit 1)),
    jsonb_build_object('q', (select id from qs order by id offset 1 limit 1),
                       'o', ((select correct_index from qs order by id offset 1 limit 1) + 1) % 4)))))
  as r;
select pg_temp.debe(((select r from r1) #>> '{results,0,ok}')::boolean, 'la partida sin conexión se acepta');
select pg_temp.debe(((select r from r1) #>> '{results,0,result,correctas}')::int = 1, 'el servidor corrige: una bien');
select pg_temp.debe(((select r from r1) #>> '{results,0,result,steps_awarded}')::int = 10, 'paga el primer acierto');

-- Reenvío: mismo resultado, sin pagar dos veces.
reset role;
create temp table pasos_antes as select steps from public.player_progress where user_id = :'ana' and slot = 'adultos';
select pg_temp.como(:'ana');
select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'trivia-offline-0001', 'kind', 'trivia',
  'started_at', (select payload ->> 'started_at' from public.offline_events where client_id = 'trivia-offline-0001'),
  'finished_at', (select payload ->> 'finished_at' from public.offline_events where client_id = 'trivia-offline-0001'),
  'respuestas', (select payload -> 'respuestas' from public.offline_events where client_id = 'trivia-offline-0001'))));
reset role;
select pg_temp.debe((select steps from public.player_progress where user_id = :'ana' and slot = 'adultos')
  = (select steps from pasos_antes), 'el reenvío no paga de nuevo');

-- Tope diario sin conexión: con 15 de tope solo quedan 5 pasos.
update public.app_config set value = jsonb_set(value, '{trivia,offline_pasos_dia}', '15') where key = 'economia';
select pg_temp.como(:'ana');
create temp table r2 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'trivia-offline-0002', 'kind', 'trivia',
  'started_at', now() - interval '10 minutes', 'finished_at', now() - interval '9 minutes',
  'respuestas', jsonb_build_array(
    jsonb_build_object('q', (select id from qs order by id offset 2 limit 1),
                       'o', (select correct_index from qs order by id offset 2 limit 1)),
    jsonb_build_object('q', (select id from qs order by id offset 3 limit 1),
                       'o', (select correct_index from qs order by id offset 3 limit 1))))))
  as r;
select pg_temp.debe(((select r from r2) #>> '{results,0,result,correctas}')::int = 2, 'dos bien');
select pg_temp.debe(((select r from r2) #>> '{results,0,result,steps_awarded}')::int = 5, 'el tope diario corta en 5');

-- Imposible de rápido: 3 respuestas en 4 segundos.
create temp table r3 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'trivia-offline-0003', 'kind', 'girar',
  'started_at', now() - interval '20 minutes', 'finished_at', now() - interval '20 minutes' + interval '4 seconds',
  'respuestas', jsonb_build_array(
    jsonb_build_object('q', (select id from qs order by id offset 4 limit 1), 'o', 0),
    jsonb_build_object('q', (select id from qs order by id offset 5 limit 1), 'o', 0),
    jsonb_build_object('q', (select id from qs order by id limit 1), 'o', 0)))))
  as r;
select pg_temp.debe(not ((select r from r3) #>> '{results,0,ok}')::boolean, 'demasiado rápido se rechaza');
select pg_temp.debe(((select r from r3) #>> '{results,0,reason}') = 'demasiado_rapido', 'con el motivo');

-- Apagado desde el servidor: el lote viene vacío.
reset role;
update public.app_config set value = value || '{"activo": false}' where key = 'trivia_offline';
select pg_temp.como(:'ana');
select pg_temp.debe(jsonb_array_length(public.trivia_lote() -> 'preguntas') = 0, 'apagado, sin lote');

-- Sin repetir: lo que el teléfono ya tiene no se manda otra vez, y pide solo
-- las que le faltan.
reset role;
update public.app_config set value = value || '{"activo": true}' where key = 'trivia_offline';
select pg_temp.como(:'ana');
create temp table lote_a as select public.trivia_lote(null, null, 2) l;
select pg_temp.debe(jsonb_array_length((select l from lote_a) -> 'preguntas') = 2, 'pide 2 y llegan 2');
select pg_temp.debe(((select l from lote_a) #>> '{ajustes,maximo}')::int > 0, 'el lote avisa su tamaño');
create temp table lote_b as
  select public.trivia_lote(null,
    (select array_agg((q ->> 'id')::bigint) from jsonb_array_elements((select l from lote_a) -> 'preguntas') q), 2) l;
select pg_temp.debe(jsonb_array_length((select l from lote_b) -> 'preguntas') > 0, 'el segundo lote trae preguntas');
select pg_temp.debe(
  not exists (
    select 1 from jsonb_array_elements((select l from lote_b) -> 'preguntas') b
    join jsonb_array_elements((select l from lote_a) -> 'preguntas') a on a ->> 'id' = b ->> 'id'),
  'el segundo lote no repite ninguna ya entregada');
select pg_temp.debe(jsonb_array_length((select public.trivia_lote(null, null, 0)) -> 'preguntas') = 0, 'pide 0 y no llega nada');
