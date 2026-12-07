-- Aventura reordenada: lo jugado queda hecho, sigue desde la primera zona
-- que falta, las estrellas pasan a su lugar y las zonas ya jugadas se saltan
-- solas.
--
-- La prueba arma su propio mapa de 17 zonas. Antes leía el de producción y
-- se rompía cada vez que se agregaba un mundo, que es justo lo que tiene que
-- poder hacerse sin romper nada.
update public.app_config
   set value = jsonb_build_object(
     'zone_ids', '["eden","diluvio","abraham","egipto","sinai","desierto",
                   "jerico","jueces","david","elias","profetas","belen",
                   "galilea","pascua","iglesia","pablo","apocalipsis"]'::jsonb,
     'zone_stops', '[6,6,6,6,7,6,5,6,5,6,6,5,6,5,6,6,6]'::jsonb,
     'unlock_cost', 5)
 where key = 'map';

select pg_temp.debe(jsonb_array_length((select value -> 'zone_ids' from public.app_config where key = 'map')) = 17,
  'el mapa de la prueba tiene 17 zonas');
select pg_temp.debe((select value -> 'zone_ids' ->> 7 from public.app_config where key = 'map') = 'jueces',
  'Jueces va entre Jericó y David');

-- Caro había llegado hasta el final de David en el mapa viejo (47 paradas).
insert into public.map_progress (user_id, slot, stops_done, zones_unlocked, stars)
  values (:'caro', 'adultos', 47, 9, '{"0": 3, "46": 2}');
select public._aventura_reordenar(
  array['eden', 'diluvio', 'abraham', 'egipto', 'sinai', 'desierto', 'jerico', 'david', 'belen', 'galilea', 'pascua'],
  array[6, 6, 6, 6, 7, 6, 5, 5, 5, 6, 5]);
select pg_temp.debe((select stops_done from public.map_progress where user_id = :'caro') = 42,
  'sigue desde Jueces, la primera zona que le falta');
select pg_temp.debe(exists (select 1 from public.map_zonas_jugadas where user_id = :'caro' and zona = 'david'),
  'David queda anotada como jugada');
select pg_temp.debe((select stars ->> '52' from public.map_progress where user_id = :'caro') = '2'
                    and (select stars ->> '0' from public.map_progress where user_id = :'caro') = '3',
  'las estrellas pasan a su lugar nuevo');
select pg_temp.debe((select zones_unlocked from public.map_progress where user_id = :'caro') = 8,
  'Jueces queda abierta');

-- Termina Jueces: David (ya jugada) se salta sola y queda en Elías.
update public.map_progress set stops_done = 47 where user_id = :'caro';
insert into public.plays (user_id, slot, kind, started_at) values (:'caro', 'adultos', 'parada', now() - interval '1 minute');
select pg_temp.como(:'caro');
create temp table r as select public.complete_stop((select max(id) from public.plays where user_id = :'caro'), 47, 3) r;
select pg_temp.debe(((select r from r) ->> 'ok')::boolean, 'la última parada de Jueces se completa');
reset role;
select pg_temp.debe((select stops_done from public.map_progress where user_id = :'caro') = 53,
  'David se salta sola (ya la había jugado)');
select pg_temp.debe((select zones_unlocked from public.map_progress where user_id = :'caro') = 9,
  'queda lista para abrir Elías');
select pg_temp.debe(exists (select 1 from public.map_zonas_jugadas where user_id = :'caro' and zona = 'jueces'),
  'Jueces queda anotada');
