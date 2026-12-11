-- Puntaje y ranking de los minijuegos: el servidor recalcula los puntos con
-- topes por minuto, guarda récord y total, y el ranking separa niños de
-- mayores.
reset role;
create temp table jugadas (quien text, id bigint);
grant all on jugadas to public;
-- Partidas ya terminadas (2 minutos) de Ana y Caro (mayores) y Beto (niño).
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'ana', 'adultos', 'minijuego', 'bloques', now() - interval '2 minutes', now());
insert into jugadas select 'ana1', max(id) from public.plays where user_id = :'ana';
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'ana', 'adultos', 'minijuego', 'bloques', now() - interval '2 minutes', now());
insert into jugadas select 'ana2', max(id) from public.plays where user_id = :'ana';
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'caro', 'adultos', 'minijuego', 'bloques', now() - interval '2 minutes', now());
insert into jugadas select 'caro', max(id) from public.plays where user_id = :'caro';
insert into public.plays (user_id, slot, kind, game, started_at, finished_at)
values (:'beto', 'ninos', 'minijuego', 'bloques', now() - interval '2 minutes', now());
insert into jugadas select 'beto', max(id) from public.plays where user_id = :'beto';
insert into public.plays (user_id, slot, kind, started_at)
values (:'ana', 'adultos', 'minijuego', now());
insert into jugadas select 'abierta', max(id) from public.plays where user_id = :'ana';

-- Ana: 500 piezas en 2 minutos es imposible; el tope (90 por minuto) deja 180.
select pg_temp.como(:'ana');
create temp table r1 as select public.puntaje_anotar(
  (select id from jugadas where quien = 'ana1'), '{"pieza": 500, "fila": 3, "inventado": 99}') r;
select pg_temp.debe(((select r from r1) ->> 'puntos')::int = 180 * 10 + 3 * 100,
  'los puntos los calcula el servidor, con tope por minuto');
select pg_temp.debe(((select r from r1) ->> 'nuevo_record')::boolean, 'primer puntaje: récord nuevo');
select pg_temp.debe(public.puntaje_anotar((select id from jugadas where quien = 'ana1'), '{"pieza": 1}') ->> 'reason'
  = 'ya_anotada', 'una partida se anota una sola vez');
select pg_temp.debe(public.puntaje_anotar((select id from jugadas where quien = 'abierta'), '{"pieza": 1}') ->> 'reason'
  = 'sin_terminar', 'una partida sin terminar no suma');
select pg_temp.debe(public.puntaje_anotar((select id from jugadas where quien = 'caro'), '{"pieza": 1}') ->> 'reason'
  = 'no_es_tuya', 'no se anota en la partida de otro');

-- Segunda partida más baja: el récord queda, el total suma.
create temp table r2 as select public.puntaje_anotar(
  (select id from jugadas where quien = 'ana2'), '{"pieza": 10}') r;
select pg_temp.debe(((select r from r2) ->> 'record')::int = 2100, 'el récord es lo más alto en una partida');
select pg_temp.debe(((select r from r2) ->> 'total')::int = 2200, 'el total acumula');
select pg_temp.debe(((select r from r2) ->> 'nuevo_record')::boolean is false, 'más bajo: no es récord');

select pg_temp.como(:'caro');
select public.puntaje_anotar((select id from jugadas where quien = 'caro'), '{"pieza": 150}');
select pg_temp.como(:'beto');
select public.puntaje_anotar((select id from jugadas where quien = 'beto'), '{"pieza": 180, "fila": 40}');

-- Ranking de Ana (mayores): Ana primera en récord, Beto (niño) no aparece.
select pg_temp.como(:'ana');
create temp table rk as select public.ranking_juego('bloques', 'record') r;
select pg_temp.debe(((select r from rk) ->> 'cuantos')::int = 2, 'el ranking de mayores no mezcla niños');
select pg_temp.debe(((select r from rk) #>> '{lista,0,nombre}') = 'Ana', 'primera la del récord más alto');
select pg_temp.debe(((select r from rk) #>> '{yo,puesto}')::int = 1, 'mi puesto');
create temp table rt as select public.ranking_juego('bloques', 'total') r;
select pg_temp.debe(((select r from rt) #>> '{yo,valor}')::int = 2200, 'la pestaña total muestra lo acumulado');
select pg_temp.debe(jsonb_array_length((select public.ranking_juego('bloques', 'record', 1, 50)) -> 'lista') = 1,
  'por páginas');

-- Beto ve el de niños.
select pg_temp.como(:'beto');
select pg_temp.debe((public.ranking_juego('bloques') ->> 'cuantos')::int = 1, 'los niños tienen su propio ranking');

-- Sin conexión: la cuenta llega con la partida (sync_offline) y suma.
select pg_temp.como(:'caro');
reset role;
update public.wallets set lamps = 5 where user_id = :'caro';
insert into public.juegos_desbloqueados (user_id, slot, juego) values (:'caro', 'adultos', 'bloques')
  on conflict do nothing;
select pg_temp.como(:'caro');
create temp table s1 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'puntaje-sin-red-1', 'kind', 'minijuego', 'game', 'bloques', 'stars', 2, 'level', 1,
  'conteo', jsonb_build_object('pieza', 20),
  'started_at', now() - interval '20 minutes', 'finished_at', now() - interval '18 minutes'))) r;
select pg_temp.debe(((select r from s1) #>> '{results,0,result,puntaje,puntos}')::int = 200,
  'el puntaje de una partida sin conexión se anota al volver');

-- Bloques: varias filas de una vez valen más.
reset role;
select pg_temp.debe((select (value #>> '{bloques,puntos,tetris}')::int from public.app_config where key = 'puntaje') > 0,
  'un tetris (4 filas de una vez) suma extra');

-- La aventura: la bandera, el maná y la estrella también suman.
select pg_temp.debe((select (value #>> '{viajera,puntos,bandera}')::int from public.app_config where key = 'puntaje') > 0,
  'pasar la bandera de la aventura suma');
