-- El avance adentro de una parada: se guarda actividad por actividad, se
-- retoma donde quedó y se borra al cerrar la parada.

select pg_temp.como(:'caro');

-- Arranca vacío.
select pg_temp.debe((public.parada_retomar(0) -> 'hechas') = '[]'::jsonb,
  'una parada sin empezar no tiene nada hecho');

-- Cada actividad terminada se guarda y devuelve cuántas van.
create temp table a1 as select public.parada_avance(0, '{"j":"trivia","e":2}') r;
select pg_temp.debe(((select r from a1) ->> 'ok')::boolean, 'se guarda la primera');
select pg_temp.debe(((select r from a1) ->> 'hechas')::integer = 1, 'va una');

select public.parada_avance(0, '{"j":"trivia","e":3}');
create temp table a3 as select public.parada_avance(0, '{"j":"memoria","e":1}') r;
select pg_temp.debe(((select r from a3) ->> 'hechas')::integer = 3, 'van tres');

-- Se retoma con todo lo hecho, en orden.
select pg_temp.debe(
  jsonb_array_length(public.parada_retomar(0) -> 'hechas') = 3,
  'al volver están las tres');
select pg_temp.debe(
  (public.parada_retomar(0) -> 'hechas' -> 2 ->> 'j') = 'memoria',
  'y en el orden en que se hicieron');

-- Cada parada lleva su propia cuenta.
select public.parada_avance(1, '{"j":"trivia","e":1}');
select pg_temp.debe(jsonb_array_length(public.parada_retomar(0) -> 'hechas') = 3
                and jsonb_array_length(public.parada_retomar(1) -> 'hechas') = 1,
  'la parada 1 no toca la cuenta de la 0');

-- Las estrellas vienen recortadas a 0..3.
select public.parada_avance(2, '{"j":"trivia","e":99}');
select pg_temp.debe((public.parada_retomar(2) -> 'hechas' -> 0 ->> 'e')::integer = 3,
  'nadie guarda mas de 3 estrellas');

-- Lo que no es una actividad se rechaza.
select pg_temp.debe(not ((public.parada_avance(3, '"basura"')) ->> 'ok')::boolean,
  'una prueba con mala forma no se guarda');
select pg_temp.debe(not ((public.parada_avance(3, '{"e":2}')) ->> 'ok')::boolean,
  'una prueba sin tipo no se guarda');
select pg_temp.debe(not ((public.parada_avance(-5, '{"j":"trivia"}')) ->> 'ok')::boolean,
  'una parada que no existe no se guarda');

-- No se puede llenar sin fin.
update public.app_config
   set value = jsonb_set(value, '{parada,maximo}', '2') where key = 'aventura';
select public.parada_avance(9, '{"j":"trivia","e":1}');
select public.parada_avance(9, '{"j":"trivia","e":1}');
select pg_temp.debe(not ((public.parada_avance(9, '{"j":"trivia","e":1}')) ->> 'ok')::boolean,
  'pasado el tope no se guarda mas');
update public.app_config
   set value = jsonb_set(value, '{parada,maximo}', '40') where key = 'aventura';

-- ---------------------------------------------------------------------------
-- Al cerrar la parada, su avance se borra.
insert into public.map_progress (user_id, slot, stops_done, zones_unlocked)
  values (:'caro', 'adultos', 0, 1)
on conflict (user_id, slot) do update set stops_done = 0, zones_unlocked = 1, stars = '{}';
insert into public.plays (user_id, slot, kind, started_at)
  values (:'caro', 'adultos', 'parada', now() - interval '1 minute');
select public.complete_stop((select max(id) from public.plays where user_id = :'caro'),
                            0, 2, '[{"j":"trivia","e":2},{"j":"memoria","e":2}]');
select pg_temp.debe((public.parada_retomar(0) -> 'hechas') = '[]'::jsonb,
  'cerrada la parada, su avance se borra');
select pg_temp.debe(jsonb_array_length(public.parada_retomar(1) -> 'hechas') = 1,
  'y el de las otras paradas queda');

-- La secuencia de la parada vive en app_config y se puede cambiar sola.
select pg_temp.debe(
  jsonb_array_length(public._avn('{parada,secuencia,adultos}', '[]')) > 3,
  'la parada de adultos tiene su secuencia de actividades');
select pg_temp.debe(
  public._avn('{parada,secuencia,adultos}', '[]') ? 'juego',
  'y mezcla juegos con preguntas');

-- La ayuda de limpiar es interna.
select pg_temp.debe(
  not has_function_privilege('authenticated', 'public._parada_avance_limpiar(integer)', 'execute'),
  'nadie borra el avance desde el telefono');
