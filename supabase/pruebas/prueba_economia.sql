-- Economía segura: cada trampa del análisis se intenta y el servidor la frena.
reset role;
update public.wallets set lamps = 5;
select pg_temp.como(:'ana');
select public.my_wallet();

-- ---------------------------------------------------------------------------
-- Trivia: una pregunta servida se responde una sola vez.
select pg_temp.debe((public.start_play('trivia')->>'ok')::boolean, 'Ana empieza una trivia');
create temp table preg as select (public.get_trivia_round(1)->0->>'id')::bigint as id;
select pg_temp.debe((select id from preg) is not null, 'hay una pregunta para Ana');
select pg_temp.debe((public.answer_trivia((select id from preg), 0::smallint)->>'ok')::boolean,
  'la primera respuesta vale');
select pg_temp.debe(public.answer_trivia((select id from preg), 1::smallint)->>'reason' = 'ya_respondida',
  'la misma pregunta no se puede volver a responder');

-- Una partida tiene un tope de respuestas.
reset role;
update public.plays set respuestas = 15 where user_id = :'ana' and kind = 'trivia';
update public.trivia_seen set respondida = false, last_seen = now() where user_id = :'ana';
select pg_temp.como(:'ana');
select pg_temp.debe(public.answer_trivia((select id from preg), 1::smallint)->>'reason' = 'partida_llena',
  'una Lámpara no da respuestas sin fin');

-- ---------------------------------------------------------------------------
-- Minijuegos: el juego tiene que existir y no ser la trivia.
create temp table pl (id bigint);
insert into pl select (public.start_play('minijuego')->>'play_id')::bigint;
select pg_temp.debe(public.finish_minigame2((select max(id) from pl), 3, 'inventado', 1, 0, 0, 0)->>'reason' = 'juego_invalido',
  'un juego inventado no cobra');
insert into pl select (public.start_play('minijuego')->>'play_id')::bigint;
select pg_temp.debe(public.finish_minigame2((select max(id) from pl), 3, 'trivia', 1, 0, 0, 0)->>'reason' = 'juego_invalido',
  'un minijuego no se puede hacer pasar por la trivia (y su ×3)');

-- ×3 de verdad: con el evento, lo cobrado es el triple.
reset role;
insert into public.eventos (tipo, juego, multiplicador, titulo, desde, hasta)
  values ('multiplicador', 'memoria', 3, 'Memoria ×3', now() - interval '1 hour', now() + interval '1 hour');
insert into public.eventos (tipo, juego, titulo, desde, hasta)
  values ('maraton', 'memoria', 'Maratón memoria', now() - interval '1 hour', now() + interval '1 hour');
select pg_temp.como(:'ana');
insert into pl select (public.start_play('minijuego')->>'play_id')::bigint;
create temp table r1 as
  select public.finish_minigame2((select max(id) from pl), 1000000, 'memoria', 1, 2, 1, 1) as r;
select pg_temp.debe(((select r from r1)->>'steps_awarded')::int = (3 + 2 * 3) * 3,
  'con ×3 los pasos son el triple (y las estrellas valen 3 como máximo)');
select pg_temp.debe(((select r from r1)->>'espigas_awarded')::int = 6, 'con ×3 las espigas son el triple');
select pg_temp.debe(((select r from r1)->>'lamps_awarded')::int = 0, 'sin sorteo no hay Lámpara');
reset role;
select pg_temp.debe((select puntos from public.evento_puntos where user_id = :'ana') = 4,
  'la maratón suma 3 estrellas + 1, no un millón');

-- Al terminar el evento, ya no multiplica.
update public.eventos set hasta = now() - interval '1 second' where tipo = 'multiplicador';
select pg_temp.como(:'ana');
insert into pl select (public.start_play('minijuego')->>'play_id')::bigint;
select pg_temp.debe((public.finish_minigame2((select max(id) from pl), 3, 'memoria', 1, 0, 0, 0)->>'multiplicador')::numeric = 1,
  'terminado el evento, vuelve a ×1');

-- ---------------------------------------------------------------------------
-- Sin conexión: fecha del servidor, sin Lámparas y sin maratón.
reset role;
update public.wallets set lamps = 5 where user_id = :'ana';
select pg_temp.como(:'ana');
create temp table s1 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'offline-atrasada-1', 'kind', 'minijuego', 'game', 'memoria', 'stars', 3, 'level', 1,
  'espigas', 1, 'talentos', 1, 'lamps', 1,
  'started_at', now() - interval '3 days', 'finished_at', now() - interval '3 days' + interval '2 minutes'))) as r;
select pg_temp.debe(((select r from s1)->'results'->0->>'ok')::boolean, 'la partida sin conexión se acepta');
select pg_temp.debe(((select r from s1)->'results'->0->'result'->>'lamps_awarded')::int = 0,
  'sin conexión no da Lámparas');
reset role;
select pg_temp.debe((select premio_dia from public.plays p join public.offline_events o on o.user_id = p.user_id
                     where o.client_id = 'offline-atrasada-1' and p.started_at = o.started_at) = public.game_day(),
  'cuenta para los topes de hoy, no del día que dice el teléfono');
select pg_temp.debe((select puntos from public.evento_puntos where user_id = :'ana') = 8,
  'sin conexión no suma a la maratón (solo las dos partidas con conexión: 4 + 4)');

-- Una partida que se cerró con conexión no se cobra de nuevo ni es sospechosa.
select pg_temp.como(:'ana');
insert into pl select (public.start_play('minijuego')->>'play_id')::bigint;
select public.finish_minigame2((select max(id) from pl), 3, 'memoria', 1, 0, 0, 0);
reset role;
create temp table pl_ini as select started_at from public.plays where id = (select max(id) from pl);
delete from public.cheat_alerts;
select pg_temp.como(:'ana');
create temp table s2 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'reintento-red-1', 'kind', 'minijuego', 'game', 'memoria', 'stars', 3, 'level', 1,
  'play_id', (select max(id) from pl),
  'started_at', (select started_at from pl_ini), 'finished_at', now()))) as r;
select pg_temp.debe((select r from s2)->'results'->0->>'reason' = 'ya_recibida', 'el reintento se reconoce');
reset role;
select pg_temp.debe((select count(*) from public.cheat_alerts) = 0, 'y no levanta una alerta falsa');

-- ---------------------------------------------------------------------------
-- Desafíos: abandonar sin jugar no regala la perla; empatar en cero no paga.
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'accepted') on conflict do nothing;
select pg_temp.como(:'ana');
create temp table d1 as select (public.desafio_crear(:'caro', 'trivia')->>'id')::bigint as id;
select public.desafio_abandonar((select id from d1));
reset role;
select pg_temp.debe((select premio_rival from public.desafios where id = (select id from d1)) = '{"espigas": 3}'::jsonb,
  'Ana abandonó sin jugar: Caro recibe un premio chico');
select pg_temp.debe((select coalesce(sum(ganadas), 0) from public.perlas where user_id = :'caro') = 0,
  'y no hay perla');

-- Empate en cero: los dos dejan vencer la primera pregunta.
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado)
  select 'trivia', :'ana', :'caro', array[(select id from preg)], '{x}', 'rival';
insert into public.desafio_turnos (desafio_id, user_id, idx, pregunta_id, servida, respondida, correcta)
  select max(id), u, 0, (select id from preg), now() - interval '1 minute', now() - interval '1 minute' + interval '13 seconds', false
  from public.desafios, unnest(array[:'ana'::uuid, :'caro'::uuid]) u group by u;
select public._desafio_resolver((select max(id) from public.desafios));
select pg_temp.debe((select empate and premio_retador is null and premio_rival is null
                     from public.desafios where id = (select max(id) from public.desafios)),
  'empate en cero: sin premio para ninguno');

-- ---------------------------------------------------------------------------
-- Cambiar de edad: sin PIN, solo el primer día.
update public.profiles set created_at = now() - interval '3 days' where user_id = :'caro';
select pg_temp.como(:'caro');
select pg_temp.debe(public.change_age_group(null, 'kids_7_11')->>'reason' = 'pin_requerido',
  'pasado el primer día, sin PIN no se cambia de edad');
reset role;
insert into public.parental_controls (user_id, pin_hash) values (:'caro', extensions.crypt('1234', extensions.gen_salt('bf')));
select pg_temp.como(:'caro');
select pg_temp.debe((public.change_age_group('1234', 'kids_7_11')->>'ok')::boolean, 'con PIN sí');
select pg_temp.debe(public.change_age_group('1234', 'adults')->>'reason' = 'espera',
  'y no de nuevo enseguida (no se juntan dos billeteras)');

-- ---------------------------------------------------------------------------
-- Biblia: el capítulo tiene que existir y el tiempo depende de su largo.
select pg_temp.como(:'ana');
select pg_temp.debe(public.empezar_lectura('capitulo', 'FALSO:1')->>'reason' = 'formato_invalido',
  'un libro inventado no se lee');
select pg_temp.debe(public.empezar_lectura('capitulo', 'GEN:51')->>'reason' = 'formato_invalido',
  'Génesis no tiene capítulo 51');
select pg_temp.debe((public.empezar_lectura('capitulo', 'PSA:119')->>'segundos')::int
                    > (public.empezar_lectura('capitulo', 'PSA:117')->>'segundos')::int,
  'un capítulo largo pide más tiempo que uno corto');
reset role;
select pg_temp.debe(not has_function_privilege('authenticated', 'public.read_bible_chapter()', 'execute'),
  'la lectura vieja sin reloj está cerrada');

-- ---------------------------------------------------------------------------
-- Mapa: una parada no se cierra al instante.
reset role;
update public.wallets set lamps = 5 where user_id = :'ana';
select pg_temp.como(:'ana');
create temp table pp as select (public.start_play('parada')->>'play_id')::bigint as id;
select pg_temp.debe(public.complete_stop((select id from pp), 0, 3)->>'reason' = 'muy_rapido',
  'cerrar una parada al instante no vale');
reset role;
update public.plays set started_at = now() - interval '1 minute' where id = (select id from pp);
select pg_temp.como(:'ana');
select pg_temp.debe((public.complete_stop((select id from pp), 0, 3)->>'ok')::boolean, 'jugándola, sí');

-- ---------------------------------------------------------------------------
-- Alta: el teléfono no elige el hambre ni los datos del cumpleaños.
reset role;
select pg_temp.debe(not has_column_privilege('authenticated', 'public.mascots', 'last_fed_at', 'insert'),
  'la ovejita no nace "comida hasta el 2100"');
select pg_temp.debe(not has_column_privilege('authenticated', 'public.profiles', 'cumple_guardado', 'insert'),
  'el cumpleaños no se marca como guardado hace años');
select pg_temp.debe(has_column_privilege('authenticated', 'public.profiles', 'cumple_dia', 'insert'),
  'el día del cumpleaños sí se elige al crear el perfil');
