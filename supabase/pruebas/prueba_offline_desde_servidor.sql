-- Jugar sin conexión se maneja desde el servidor: qué juegos se permiten,
-- si pagan, y los ajustes del repaso viajan con el lote.
select pg_temp.como(:'ana');
select public.my_wallet();
reset role;
update public.wallets set lamps = 5 where user_id = :'ana';
select pg_temp.como(:'ana');

-- Los ajustes del repaso llegan con el lote.
create temp table lote as select public.trivia_lote() l;
select pg_temp.debe(((select l from lote) #>> '{ajustes,repaso}')::boolean, 'el repaso viene prendido');
select pg_temp.debe(((select l from lote) #>> '{ajustes,repaso_premios}')::boolean is false,
  'el repaso no paga de fábrica');
select pg_temp.debe(((select l from lote) #>> '{ajustes,renovar_horas}')::int = 24, 'el lote se renueva cada 24 horas');

-- Premios de minijuegos apagados: la partida vale, pero no paga.
reset role;
update public.app_config set value = jsonb_set(value, '{premios,minijuego}', 'false') where key = 'offline';
create temp view saldo as
  select w.espigas, w.talentos, coalesce(p.steps, 0) as steps
  from public.wallets w
  left join public.player_progress p on p.user_id = w.user_id and p.slot = w.slot
  where w.user_id = :'ana' and w.slot = 'adultos';
create temp table antes as select * from saldo;
select pg_temp.como(:'ana');
create temp table s1 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'sin-premios-0001', 'kind', 'minijuego', 'game', 'memoria', 'stars', 3, 'level', 1,
  'espigas', 3, 'talentos', 2,
  'started_at', now() - interval '5 minutes', 'finished_at', now() - interval '3 minutes'))) as r;
select pg_temp.debe(((select r from s1) #>> '{results,0,ok}')::boolean, 'la partida se acepta');
select pg_temp.debe(((select r from s1) #>> '{results,0,result,sin_premios}')::boolean, 'avisa que no pagó');
reset role;
select pg_temp.debe((select s = a from saldo s, antes a),
  'sin premios: ni pasos, ni espigas, ni talentos');
select pg_temp.debe(current_setting('ovi.sin_premios', true) is distinct from 'on',
  'el apagado de premios no queda pegado');

-- Con premios prendidos vuelve a pagar.
update public.app_config set value = jsonb_set(value, '{premios,minijuego}', 'true') where key = 'offline';
select pg_temp.como(:'ana');
create temp table s2 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'con-premios-0001', 'kind', 'minijuego', 'game', 'memoria', 'stars', 3, 'level', 1,
  'espigas', 3, 'talentos', 2,
  'started_at', now() - interval '2 minutes', 'finished_at', now() - interval '1 minute'))) as r;
select pg_temp.debe(((select r from s2) #>> '{results,0,ok}')::boolean, 'la partida se acepta');
select pg_temp.debe(((select r from s2) #>> '{results,0,result}') not like '%sin_premios%', 'y paga');

-- Un juego que no se permite sin conexión se rechaza sin gastar Lámpara.
reset role;
update public.app_config set value = jsonb_set(value, '{juegos}', '["parada", "trivia", "girar"]') where key = 'offline';
create temp table lamparas as select lamps from public.wallets where user_id = :'ana' and slot = 'adultos';
select pg_temp.como(:'ana');
create temp table s3 as select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'no-permitido-0001', 'kind', 'minijuego', 'game', 'memoria', 'stars', 3, 'level', 1,
  'started_at', now() - interval '30 minutes', 'finished_at', now() - interval '28 minutes'))) as r;
select pg_temp.debe((select r from s3) #>> '{results,0,reason}' = 'no_permitido_sin_conexion',
  'el minijuego no se permite sin conexión');
reset role;
select pg_temp.debe((select lamps from public.wallets where user_id = :'ana' and slot = 'adultos')
  = (select lamps from lamparas), 'no gasta Lámpara');
