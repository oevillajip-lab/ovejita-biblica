-- La ovejita come sin conexión (a la hora del teléfono) y, bien alimentada,
-- da un poco más de avance.
select pg_temp.como(:'ana');
select public.my_wallet();
reset role;
update public.wallets set espigas = 10 where user_id = :'ana';
update public.mascots set hunger = 0, last_fed_at = now() - interval '10 hours' where user_id = :'ana';

select pg_temp.como(:'ana');
select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'comida-0001', 'kind', 'comida',
  'started_at', now() - interval '1 hour', 'finished_at', now() - interval '1 hour')));
reset role;
select pg_temp.debe((select accepted from public.offline_events where client_id = 'comida-0001'),
  'la comida sin conexión se acepta');
select pg_temp.debe((select espigas from public.wallets where user_id = :'ana' and slot = 'adultos') = 7, 'descuenta la comida');
select pg_temp.debe((select last_fed_at < now() - interval '50 minutes' from public.mascots where user_id = :'ana'),
  'comió a la hora del teléfono');

-- Una comida de antes de la última no cuenta (ni descuenta).
select pg_temp.como(:'ana');
select public.sync_offline(jsonb_build_array(jsonb_build_object(
  'id', 'comida-0002', 'kind', 'comida',
  'started_at', now() - interval '3 hours', 'finished_at', now() - interval '3 hours')));
reset role;
select pg_temp.debe(not (select accepted from public.offline_events where client_id = 'comida-0002'),
  'una comida vieja no cuenta');
select pg_temp.debe((select espigas from public.wallets where user_id = :'ana' and slot = 'adultos') = 7, 'y no descuenta');

-- Bien alimentada: un poco más de avance; con hambre, lo normal.
select pg_temp.como(:'ana');
select pg_temp.debe((public.give_rewards(10, 0, 0) ->> 'pasos_ovejita')::int = 2, 'panza llena: 20% más');
reset role;
update public.mascots set last_fed_at = now() - interval '20 hours' where user_id = :'ana';
select pg_temp.como(:'ana');
select pg_temp.debe((public.give_rewards(10, 0, 0) ->> 'pasos_ovejita')::int = 0, 'con hambre: lo normal');
select pg_temp.debe((public.feed_mascot() ->> 'ok')::boolean, 'con conexión come igual que antes');
reset role;
