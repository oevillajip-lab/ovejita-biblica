-- Se corta la conexión a mitad de una parada (la partida queda abierta) y se
-- sigue jugando sin conexión: esas partidas se aceptan y no son «trampa».
reset role;
update public.wallets set lamps = 5 where user_id = :'ana';
select pg_temp.como(:'ana');
select public.start_play('parada');
create temp table s as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'despues-del-corte-1', 'kind', 'minijuego', 'game', 'memoria', 'stars', 3, 'level', 1,
  'espigas', 1, 'talentos', 1, 'lamps', 1,
  'started_at', now() + interval '10 seconds', 'finished_at', now() + interval '70 seconds'))) as r;
select pg_temp.debe(((select r from s)->'results'->0->>'ok')::boolean,
  'la partida sin conexión después de una parada abierta se acepta');
reset role;
select pg_temp.debe(not exists (select 1 from public.cheat_alerts where user_id = :'ana'), 'y no levanta alerta');

-- Dos partidas terminadas al mismo tiempo siguen siendo sospechosas.
select pg_temp.como(:'ana');
create temp table s2 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'encimada-1', 'kind', 'minijuego', 'game', 'memoria', 'stars', 3, 'level', 1,
  'espigas', 1, 'talentos', 1, 'lamps', 1,
  'started_at', now() + interval '20 seconds', 'finished_at', now() + interval '80 seconds'))) as r;
select pg_temp.debe((select r from s2)->'results'->0->>'reason' = 'superpuesto', 'encimada con otra terminada: superpuesta');
