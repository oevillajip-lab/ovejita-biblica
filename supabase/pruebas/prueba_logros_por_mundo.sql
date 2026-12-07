-- Un contador por cada mundo terminado, para poder dar su medalla.

select pg_temp.como(:'caro');

-- Hay un contador por cada mundo de la lista, y arrancan todos en cero.
select pg_temp.debe(
  (select count(*) from jsonb_object_keys(public._logros_valores(:'caro', 'adultos')) k
    where k like 'zona\_%')
  = (select jsonb_array_length(value -> 'zone_ids') from public.app_config where key = 'map'),
  'hay un contador por cada mundo del mapa');

select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos') ->> 'zona_eden')::integer = 0,
  'un mundo sin terminar vale 0');

-- Al terminarlo, su contador pasa a 1 y el de los demás no se mueve.
insert into public.map_zonas_jugadas (user_id, slot, zona)
  values (:'caro', 'adultos', 'eden')
on conflict do nothing;

select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos') ->> 'zona_eden')::integer = 1,
  'terminado el mundo, su contador vale 1');
select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos') ->> 'zona_diluvio')::integer = 0,
  'y el de los otros mundos sigue en 0');

-- Cada partida lleva la suya.
select pg_temp.debe(
  (public._logros_valores(:'caro', 'ninos') ->> 'zona_eden')::integer = 0,
  'la partida de ninos no hereda lo de la de adultos');

-- Los contadores de siempre siguen estando.
select pg_temp.debe(
  public._logros_valores(:'caro', 'adultos') ? 'correctas'
  and public._logros_valores(:'caro', 'adultos') ? 'amigos',
  'los contadores de siempre no se perdieron');

-- Un mundo nuevo trae su contador solo, sin tocar el servidor.
update public.app_config
   set value = jsonb_insert(value, '{zone_ids,-1}', '"mundo_de_prueba"', true)
 where key = 'map';
select pg_temp.debe(
  public._logros_valores(:'caro', 'adultos') ? 'zona_mundo_de_prueba',
  'agregar un mundo en app_config alcanza para que tenga su contador');
update public.app_config
   set value = jsonb_set(value, '{zone_ids}',
         (select jsonb_agg(x) from jsonb_array_elements(value -> 'zone_ids') x
           where x <> '"mundo_de_prueba"'))
 where key = 'map';
