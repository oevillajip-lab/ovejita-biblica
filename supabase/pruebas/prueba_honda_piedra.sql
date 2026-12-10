-- La piedra de la honda sube sin techo fijo, pero no más que el nivel al que
-- llegó el jugador; el precio sube con cada mejora.
reset role;
insert into public.minigame_progress (user_id, slot, game, level)
  values (:'ana', 'adultos', 'honda', 3)
on conflict (user_id, slot, game) do update set level = 3, upgrades = '{}';
select pg_temp.como(:'ana');
select public.my_wallet();
reset role;
update public.wallets set talentos = 1000 where user_id = :'ana';
select pg_temp.como(:'ana');

create temp table c1 as select public.buy_upgrade('honda', 'piedra') r;
select pg_temp.debe(((select r from c1) ->> 'tier')::int = 1, 'nivel 3: la piedra sube a nivel 2');
create temp table c2 as select public.buy_upgrade('honda', 'piedra') r;
select pg_temp.debe(((select r from c2) ->> 'tier')::int = 2, 'y a nivel 3');
create temp table c3 as select public.buy_upgrade('honda', 'piedra') r;
select pg_temp.debe((select r from c3) ->> 'reason' = 'nivel', 'no pasa del nivel al que llegó');
select pg_temp.debe(((select r from c3) ->> 'nivel_necesario')::int = 4, 'dice a qué nivel hay que llegar');
reset role;
select pg_temp.debe((select talentos from public.wallets where user_id = :'ana' and slot = 'adultos') = 1000 - 15 - 25,
  'cada mejora cuesta más que la anterior');

-- Al subir de nivel, se puede seguir mejorando (sin techo fijo).
update public.minigame_progress set level = 30 where user_id = :'ana' and game = 'honda';
select pg_temp.como(:'ana');
select public.buy_upgrade('honda', 'piedra') from generate_series(1, 6);
reset role;
select pg_temp.debe((select (upgrades ->> 'piedra')::int from public.minigame_progress
                     where user_id = :'ana' and game = 'honda') = 8,
  'más allá de las 4 mejoras de antes');
