-- Desbloquear dos veces seguidas: la segunda no choca ni cobra de nuevo.
reset role;
insert into public.games (id, name, enabled, age_groups, sort_order)
  values ('honda_doble', 'Honda', true, '{adults,teens_12_17,kids_7_11}', 99) on conflict do nothing;
insert into public.plays (user_id, slot, kind, started_at, finished_at)
  select :'caro', 'adultos', 'minijuego', now() - interval '1 hour', now() - interval '50 minutes' from generate_series(1, 3);
-- La billetera se crea al primer uso.
select pg_temp.como(:'caro');
select public.my_wallet();
reset role;
update public.wallets set talentos = 20 where user_id = :'caro';
select pg_temp.como(:'caro');
select pg_temp.debe((public.desbloquear_juego('honda_doble')->>'ok')::boolean, 'el primer toque desbloquea');
select pg_temp.debe((public.desbloquear_juego('honda_doble')->>'ya')::boolean, 'el segundo toque lo encuentra desbloqueado');
reset role;
-- El precio sale del servidor, no escrito acá: así esta prueba sigue valiendo
-- cuando se cambie el precio de los juegos.
select pg_temp.debe((select talentos from public.wallets where user_id = :'caro' and slot = 'adultos')
                    = 20 - (select (value -> 'precios' ->> 0)::int from public.app_config where key = 'desbloqueos'),
  'se cobró una sola vez');
select pg_temp.debe((select count(*) from public.juegos_desbloqueados where user_id = :'caro' and juego = 'honda_doble') = 1,
  'quedó anotado una sola vez');
