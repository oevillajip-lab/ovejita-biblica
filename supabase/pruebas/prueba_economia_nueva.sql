-- Economía nueva: juegos con candado, tienda y competencia entre rebaños.
reset role;
update public.wallets set lamps = 5;
-- Juegos: memoria viene abierta; un juego nuevo pide partidas y talentos.
insert into public.games (id, name, enabled, age_groups, sort_order)
  values ('honda_prueba', 'Honda', true, '{adults,teens_12_17,kids_7_11}', 99) on conflict do nothing;
select pg_temp.como(:'caro');
select pg_temp.debe((public.juegos_estado()->'iniciales') ? 'memoria', 'memoria viene abierta');
select pg_temp.debe(public.desbloquear_juego('honda_prueba')->>'reason' = 'pocas_partidas', 'antes hay que jugar unas partidas');
create temp table pl (id bigint);
insert into pl select (public.start_play('minijuego')->>'play_id')::bigint;
select pg_temp.debe(public.finish_minigame2((select max(id) from pl), 3, 'honda_prueba', 1, 0, 0, 0)->>'reason' = 'juego_bloqueado',
  'un juego con candado no cobra');
reset role;
insert into public.plays (user_id, slot, kind, started_at, finished_at)
  select :'caro', 'adultos', 'minijuego', now() - interval '1 hour', now() - interval '50 minutes' from generate_series(1, 3);
update public.wallets set talentos = 3 where user_id = :'caro';
select pg_temp.como(:'caro');
select pg_temp.debe(public.desbloquear_juego('honda_prueba')->>'reason' = 'no_talentos', 'sin talentos no se desbloquea');
reset role;
update public.wallets set talentos = 20 where user_id = :'caro';
select pg_temp.como(:'caro');
-- Los precios salen del servidor (app_config desbloqueos.precios: el primero,
-- el segundo… y el último se repite). La prueba los lee de ahí en vez de
-- escribirlos, para que cambiar el precio de los juegos no la rompa.
select pg_temp.debe((public.desbloquear_juego('honda_prueba')->>'precio')::int
                    = (select (value -> 'precios' ->> 0)::int from public.app_config where key = 'desbloqueos'),
  'el primero cuesta lo que dice el servidor');
select pg_temp.debe((public.juegos_estado()->>'precio')::int
                    = (select (value -> 'precios' ->> least(1, jsonb_array_length(value -> 'precios') - 1))::int
                         from public.app_config where key = 'desbloqueos'),
  'el siguiente cuesta lo que sigue en esa lista');
reset role;
select pg_temp.debe((select talentos from public.wallets where user_id = :'caro' and slot = 'adultos')
                    = 20 - (select (value -> 'precios' ->> 0)::int from public.app_config where key = 'desbloqueos'),
  'se cobró una sola vez, lo que dice el servidor');

-- Regalo de bienvenida: solo para los nuevos.
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000f1', 'nuevo@x');
insert into public.profiles (user_id, display_name, age_group) values ('00000000-0000-0000-0000-0000000000f1', 'Nuevo', 'adults');
select pg_temp.como('00000000-0000-0000-0000-0000000000f1');
select pg_temp.debe((public.juegos_estado()->>'regalo')::int = 10, 'el jugador nuevo recibe 10 talentos');
select pg_temp.debe((public.juegos_estado()->>'regalo')::int = 0, 'una sola vez');

-- Tienda. La billetera se deja en un monto fijo: lo que quedó arriba depende
-- del precio de los juegos, que se cambia desde el servidor, y esta parte no
-- es sobre eso.
reset role;
update public.wallets set talentos = 15 where user_id = :'caro' and slot = 'adultos';
insert into public.tienda (accesorio, precio) select id, 12 from public.accessory_catalog order by id limit 1;
select pg_temp.como(:'caro');
create temp table item as select public.tienda_lista()->0->>'id' id;
select pg_temp.debe((public.tienda_comprar((select id from item))->>'ok')::boolean, 'Caro compra un accesorio');
-- Se puede comprar otro igual (para intercambiar), pero no le alcanza.
select pg_temp.debe(public.tienda_comprar((select id from item))->>'reason' = 'no_talentos', 'sin talentos no compra otro');
reset role;
select pg_temp.debe((select talentos from public.wallets where user_id = :'caro' and slot = 'adultos') = 3, 'se cobraron 12 talentos');

-- Competencia entre rebaños.
insert into auth.users (id, email) select ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'c' || i || '@x'
  from generate_series(1, 6) i;
insert into public.profiles (user_id, display_name, age_group)
  select ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid, 'Comp' || i, 'adults' from generate_series(1, 6) i;
insert into public.rebanos (nombre, codigo, grupo, dueno) values
  ('Rebaño Uno', 'R-UNO', 'mayores', '00000000-0000-0000-0000-000000000101'),
  ('Rebaño Dos', 'R-DOS', 'mayores', '00000000-0000-0000-0000-000000000104');
insert into public.rebano_miembros (rebano_id, user_id)
  select (select id from public.rebanos where codigo = case when i <= 3 then 'R-UNO' else 'R-DOS' end),
         ('00000000-0000-0000-0000-0000000001' || lpad(i::text, 2, '0'))::uuid
  from generate_series(1, 6) i;
select pg_temp.como('00000000-0000-0000-0000-000000000101');
select pg_temp.debe(public.competencia_crear(array['JOH:1'], 3, 2, array[(select id from public.rebanos where codigo = 'R-DOS')])->>'reason'
  = 'tamano_invalido', 'equipo de 3 como mínimo');
select pg_temp.debe((public.competencia_crear(array['JOH:1', 'JOH:2'], 3, 3,
  array[(select id from public.rebanos where codigo = 'R-DOS')])->>'ok')::boolean, 'Uno desafía a Dos');
select pg_temp.como('00000000-0000-0000-0000-000000000104');
select pg_temp.debe((public.competencia_responder((select max(id) from public.rebano_competencias), true)->>'ok')::boolean, 'Dos acepta');
-- Empieza: se arman los equipos y una lectura suma puntos.
reset role;
update public.rebano_competencias set desde = now() - interval '1 minute';
select pg_temp.como('00000000-0000-0000-0000-000000000104');
select pg_temp.debe((public.competencia_ver()->'competencia'->>'en_equipo')::boolean, 'Comp4 está en el equipo');
create temp table lc as select (public.empezar_lectura('capitulo', 'JOH:1')->>'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '10 minutes' where id = (select id from lc);
select pg_temp.como('00000000-0000-0000-0000-000000000104');
select public.terminar_lectura((select id from lc));
reset role;
select pg_temp.debe((select puntos from public.competencia_rebanos where rebano_id = (select id from public.rebanos where codigo = 'R-DOS')) > 0,
  'la lectura sumó puntos al rebaño');
-- Termina: premios para el equipo ganador.
update public.rebano_competencias set hasta = now() - interval '1 second';
select pg_temp.como('00000000-0000-0000-0000-000000000101');
select public.competencia_ver();
reset role;
select pg_temp.debe((select talentos from public.wallets where user_id = '00000000-0000-0000-0000-000000000105' and slot = 'adultos') = 60,
  'cada uno del equipo ganador recibe 60 talentos');
select pg_temp.debe((select perlas from public.rebanos where codigo = 'R-DOS') = 1, 'y el rebaño, una perla');
select pg_temp.debe(coalesce((select talentos from public.wallets where user_id = '00000000-0000-0000-0000-000000000102' and slot = 'adultos'), 0) = 0,
  'sin puntos, sin premio');
