select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
-- Desafiar a cualquiera del mismo grupo de edad, nunca de otro.
select pg_temp.debe(not public.are_friends(:'ana', :'caro'), 'no son amigos');
select pg_temp.como(:'ana');
select pg_temp.debe(exists (select 1 from public.desafio_jugador('honda', :'caro')), 'aparece aunque no sea amigo');
select pg_temp.debe((public.desafio_crear(:'caro', 'honda') ->> 'ok')::boolean, 'se lo puede desafiar');
select pg_temp.debe(public.desafio_crear(:'caro', 'honda') ->> 'reason' = 'open', 'los límites de siempre siguen');
-- Otra edad: nunca.
select pg_temp.debe(not exists (select 1 from public.desafio_jugador('honda', :'beto')), 'de otra edad no aparece');
select pg_temp.debe(public.desafio_crear(:'beto', 'honda') ->> 'reason' = 'not_friends', 'de otra edad no se puede');
-- Apagado: solo amigos y rebaño.
reset role;
update public.app_config set value = value || '{"desafiar_cualquiera": false}' where key = 'desafios';
select pg_temp.como(:'ana');
select pg_temp.debe(not exists (select 1 from public.desafio_jugador('bloques', :'caro')), 'apagado, no aparece');
