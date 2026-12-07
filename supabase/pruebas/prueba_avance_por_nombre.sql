-- Meter un mundo en el medio no puede romper el avance de nadie.
--
-- Antes el avance era un número y las estrellas se guardaban por posición:
-- insertar un mundo corría todo y el jugador recibía gratis las paradas del
-- mundo nuevo. Ahora se guarda por nombre y el número se calcula.

-- Un mapa chico y conocido: tres mundos de 3, 2 y 3 paradas.
update public.app_config
   set value = jsonb_build_object(
     'zone_ids', '["uno","dos","tres"]'::jsonb,
     'zone_stops', '[3,2,3]'::jsonb,
     'unlock_cost', 5)
 where key = 'map';

-- Ana hizo los tres mundos completos (8 paradas).
insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
select :'ana', 'adultos', z.zona, n.i, 3
  from (values ('uno',3), ('dos',2), ('tres',3)) as z(zona, cuantas)
  cross join lateral generate_series(0, z.cuantas - 1) as n(i);

select pg_temp.debe(
  (public._avance_recalcular(:'ana', 'adultos')).stops_done = 8,
  'sin huecos, el avance es todo lo que hay');

-- ---------------------------------------------------------------------------
-- Se inserta un mundo nuevo entre «uno» y «dos».
update public.app_config
   set value = jsonb_build_object(
     'zone_ids', '["uno","nuevo","dos","tres"]'::jsonb,
     'zone_stops', '[3,2,2,3]'::jsonb,
     'unlock_cost', 5)
 where key = 'map';

select pg_temp.debe(
  (public._avance_recalcular(:'ana', 'adultos')).stops_done = 3,
  'al insertar un mundo, el avance vuelve a su primera parada');

select pg_temp.debe(
  (public._avance_recalcular(:'ana', 'adultos')).zones_unlocked >= 2,
  'y el mundo nuevo le queda abierto para poder jugarlo');

-- Lo que ya había hecho sigue hecho, con su número de hoy: «dos» arranca en
-- la parada 5 ahora, no en la 3.
select pg_temp.debe(
  (select (public._avance_recalcular(:'ana', 'adultos')).stars ->> '5') = '3',
  'las estrellas viejas se corren con el mundo, no se pierden');

select pg_temp.debe(
  (select count(*) from jsonb_object_keys(
     (public._avance_recalcular(:'ana', 'adultos')).stars)) = 8,
  'siguen siendo las 8 que hizo, ni una más ni una menos');

select pg_temp.debe(
  (select (public._avance_recalcular(:'ana', 'adultos')).stars ? '3') = false,
  'y el mundo nuevo no viene regalado');

-- ---------------------------------------------------------------------------
-- Termina el mundo nuevo: el avance salta al final, salteando lo ya hecho.
insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
values (:'ana', 'adultos', 'nuevo', 0, 2), (:'ana', 'adultos', 'nuevo', 1, 2);

select pg_temp.debe(
  (public._avance_recalcular(:'ana', 'adultos')).stops_done = 10,
  'al terminarlo salta al final, sin volver a pedir lo que ya hizo');

-- ---------------------------------------------------------------------------
-- Un hueco en el medio manda ahí, no al final.
delete from public.map_paradas_hechas
 where user_id = :'ana' and slot = 'adultos' and zona = 'dos' and parada = 1;

select pg_temp.debe(
  (public._avance_recalcular(:'ana', 'adultos')).stops_done = 6,
  'con un hueco, el avance va al hueco');

select pg_temp.debe(
  (select (public._avance_recalcular(:'ana', 'adultos')).stars ? '7') = true,
  'y lo de después del hueco sigue estando');

-- ---------------------------------------------------------------------------
-- El avance nunca cierra un mundo al que ya llegó.
update public.map_progress set zones_unlocked = 4
 where user_id = :'ana' and slot = 'adultos';

select pg_temp.debe(
  (public._avance_recalcular(:'ana', 'adultos')).zones_unlocked = 4,
  'la marca de mundos abiertos no baja al recalcular');

-- ---------------------------------------------------------------------------
-- Las paradas por mundo se cuentan por nombre (para los logros y la medalla).
select pg_temp.debe(
  public._paradas_de_mundo(:'ana', 'adultos', 'uno') = 3,
  'cuenta las paradas del mundo que se le pide');
select pg_temp.debe(
  public._paradas_de_mundo(:'ana', 'adultos', 'dos') = 1,
  'y cuenta solo las hechas, no las que faltan');
select pg_temp.debe(
  public._paradas_de_mundo(:'ana', 'adultos', 'nuevo') = 2,
  'el mundo insertado cuenta las suyas, sin robarle a los de atrás');

-- Si un mundo se acorta en el servidor, lo que sobra no se cuenta.
update public.app_config
   set value = jsonb_set(value, '{zone_stops}', '[3,2,1,3]'::jsonb)
 where key = 'map';
select pg_temp.debe(
  public._paradas_de_mundo(:'ana', 'adultos', 'dos') = 1,
  'acortar un mundo no infla la cuenta de paradas');

-- Otro jugador no se mezcla.
select pg_temp.debe(
  public._paradas_de_mundo(:'caro', 'adultos', 'uno') = 0,
  'las paradas de uno no son las del otro');
