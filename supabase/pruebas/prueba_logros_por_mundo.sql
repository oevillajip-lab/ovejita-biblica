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
-- Un mundo son sus dos datos: su nombre y cuántas paradas tiene.
update public.app_config
   set value = jsonb_insert(
                 jsonb_insert(value, '{zone_ids,-1}', '"mundo_de_prueba"', true),
                 '{zone_stops,-1}', '4', true)
 where key = 'map';
select pg_temp.debe(
  public._logros_valores(:'caro', 'adultos') ? 'zona_mundo_de_prueba',
  'agregar un mundo en app_config alcanza para que tenga su contador');
select pg_temp.debe(
  public._logros_valores(:'caro', 'adultos') ? 'paradas_mundo_de_prueba',
  'y tambien su contador de paradas');
update public.app_config
   set value = jsonb_set(
         jsonb_set(value, '{zone_ids}',
           (select jsonb_agg(x order by n)
              from jsonb_array_elements(value -> 'zone_ids') with ordinality t(x, n)
             where x <> '"mundo_de_prueba"')),
         '{zone_stops}',
         (select jsonb_agg(x order by n)
            from jsonb_array_elements(value -> 'zone_stops') with ordinality t(x, n)
           where n <= jsonb_array_length(value -> 'zone_stops') - 1))
 where key = 'map';

-- ---------------------------------------------------------------------------
-- Cuántas paradas lleva de cada mundo, para los logros del camino.
insert into public.map_progress (user_id, slot, stops_done, zones_unlocked)
  values (:'caro', 'adultos', 0, 1)
on conflict (user_id, slot) do update set stops_done = 0;
select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos') ->> 'paradas_eden')::integer = 0,
  'sin jugar no hay paradas hechas');

-- Los dos primeros mundos, sean los que sean: la prueba no depende de sus
-- nombres, que cambian cada vez que se agrega un mundo al mapa.
create temp table dos as
  select t.value as id, t.ordinality as nro
    from public.app_config c,
         jsonb_array_elements_text(c.value -> 'zone_ids')
           with ordinality as t(value, ordinality)
   where c.key = 'map' and t.ordinality <= 2;

-- Tres paradas: todas caen en el primer mundo. El avance se guarda por
-- nombre, así que se anotan las paradas, no un contador.
insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
select :'caro', 'adultos', (select id from dos where nro = 1), n.i, 3
  from generate_series(0, 2) as n(i);
select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos')
     ->> ('paradas_' || (select id from dos where nro = 1)))::integer = 3,
  'tres paradas son tres del primer mundo');
select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos')
     ->> ('paradas_' || (select id from dos where nro = 2)))::integer = 0,
  'y cero de los que vienen despues');

-- Pasado el primer mundo, el suyo queda lleno y el siguiente empieza:
-- se completa el primero y se anotan dos del segundo.
insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
select :'caro', 'adultos', (select id from dos where nro = 1), n.i, 3
  from generate_series(0, (select (t.value)::integer - 1 from public.app_config c,
         jsonb_array_elements_text(c.value -> 'zone_stops')
           with ordinality as t(value, ordinality)
        where c.key = 'map' and t.ordinality = 1)) as n(i)
on conflict do nothing;
insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
select :'caro', 'adultos', (select id from dos where nro = 2), n.i, 3
  from generate_series(0, 1) as n(i)
on conflict do nothing;
select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos')
     ->> ('paradas_' || (select id from dos where nro = 1)))::integer
  = (select (t.value)::integer from public.app_config c,
            jsonb_array_elements_text(c.value -> 'zone_stops')
              with ordinality as t(value, ordinality)
      where c.key = 'map' and t.ordinality = 1),
  'un mundo terminado no pasa de sus paradas');
select pg_temp.debe(
  (public._logros_valores(:'caro', 'adultos')
     ->> ('paradas_' || (select id from dos where nro = 2)))::integer = 2,
  'y el que sigue cuenta las que sobran');

-- Hay un contador de paradas por cada mundo.
select pg_temp.debe(
  (select count(*) from jsonb_object_keys(public._logros_valores(:'caro', 'adultos')) k
    where k like 'paradas\_%')
  = (select jsonb_array_length(value -> 'zone_ids') from public.app_config where key = 'map'),
  'hay un contador de paradas por cada mundo');
