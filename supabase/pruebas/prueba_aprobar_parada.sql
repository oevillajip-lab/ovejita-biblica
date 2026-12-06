-- Aprobar una parada lo decide el servidor con el detalle de las pruebas:
-- fallar una prueba voltea la parada, la historia no puntúa, el promedio va
-- hacia abajo y las exigencias salen de app_config.

-- La nota sale del detalle, no del promedio redondeado de la app.
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":3},{"j":"ordenar","e":3}]') = 3,
  'todo perfecto son 3 estrellas');
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":3},{"j":"ordenar","e":2}]') = 2,
  'el promedio va hacia abajo: 3 y 2 son 2, no «casi 3»');
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":3},{"j":"ordenar","e":0},{"j":"memoria","e":0}]') = 0,
  'una prueba fallada voltea la parada aunque otra salga perfecta');
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":1},{"j":"ordenar","e":1}]') = 1,
  'justo en el mínimo aprueba');

-- La historia se mira, no se juega: no suma ni tapa un fracaso.
select pg_temp.debe(public._parada_nota('[{"j":"historia","e":3},{"j":"trivia","e":0}]') = 0,
  'mirar la historia no tapa una trivia fallada');
select pg_temp.debe(public._parada_nota('[{"j":"historia","e":3}]') = 1,
  'una parada que es solo historia se aprueba');

-- Sin detalle (app vieja) no hay nota: manda lo que mandó la app.
select pg_temp.debe(public._parada_nota(null) is null, 'sin detalle no hay nota del servidor');
select pg_temp.debe(public._parada_nota('"no es una lista"') is null, 'detalle con mala forma no vale');

-- Las estrellas vienen recortadas a 0..3 por si la app manda cualquier cosa.
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":99}]') = 3, 'nadie pasa de 3 estrellas');
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":-5}]') = 0, 'nadie baja de 0 estrellas');

-- ---------------------------------------------------------------------------
-- En el mapa: con el detatalle fallado no se avanza; con el detalle bien, sí.
insert into public.map_progress (user_id, slot, stops_done, zones_unlocked)
  values (:'caro', 'adultos', 0, 1)
on conflict (user_id, slot) do update set stops_done = 0, zones_unlocked = 1, stars = '{}';
select pg_temp.como(:'caro');

insert into public.plays (user_id, slot, kind, started_at)
  values (:'caro', 'adultos', 'parada', now() - interval '1 minute');
create temp table mal as select public.complete_stop(
  (select max(id) from public.plays where user_id = :'caro'), 0, 3,
  '[{"j":"historia","e":3},{"j":"trivia","e":0},{"j":"ordenar","e":0}]') r;
select pg_temp.debe(((select r from mal) ->> 'stars')::integer = 0,
  'la app pide 3 estrellas pero el servidor da 0');
select pg_temp.debe((select stops_done from public.map_progress where user_id = :'caro' and slot = 'adultos') = 0,
  'jugando mal la parada no avanza en el mapa');

insert into public.plays (user_id, slot, kind, started_at)
  values (:'caro', 'adultos', 'parada', now() - interval '1 minute');
create temp table bien as select public.complete_stop(
  (select max(id) from public.plays where user_id = :'caro'), 0, 1,
  '[{"j":"historia","e":3},{"j":"trivia","e":2},{"j":"ordenar","e":2}]') r;
select pg_temp.debe(((select r from bien) ->> 'stars')::integer = 2,
  'jugando bien el servidor da 2 estrellas, no la 1 que mandó la app');
select pg_temp.debe((select stops_done from public.map_progress where user_id = :'caro' and slot = 'adultos') = 1,
  'jugando bien la parada avanza');

-- ---------------------------------------------------------------------------
-- La dificultad se aprieta desde app_config, sin compilar la app.
update public.app_config
  set value = jsonb_set(value, '{aprobar,minimo_prueba}', '2')
  where key = 'aventura';
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":1},{"j":"ordenar","e":3}]') = 0,
  'con el mínimo en 2, una prueba de 1 estrella ya voltea la parada');
update public.app_config
  set value = jsonb_set(value, '{aprobar,minimo_prueba}', '1')
  where key = 'aventura';

update public.app_config
  set value = jsonb_set(value, '{aprobar,minimo_estrellas}', '2')
  where key = 'aventura';
select pg_temp.debe(public._parada_nota('[{"j":"trivia","e":1},{"j":"ordenar","e":1}]') = 0,
  'con la parada exigiendo 2, un 1 raspando no alcanza');
update public.app_config
  set value = jsonb_set(value, '{aprobar,minimo_estrellas}', '1')
  where key = 'aventura';

-- La historia puede pasar a puntuar desde el servidor.
update public.app_config
  set value = jsonb_set(value, '{aprobar,no_puntua}', '[]')
  where key = 'aventura';
select pg_temp.debe(public._parada_nota('[{"j":"historia","e":3},{"j":"trivia","e":0}]') = 0,
  'si la historia puntúa, la trivia fallada sigue volteando la parada');
update public.app_config
  set value = jsonb_set(value, '{aprobar,no_puntua}', '["historia"]')
  where key = 'aventura';

-- Las dos ayudas son internas: el jugador no las puede llamar.
select pg_temp.debe(not has_function_privilege('authenticated', 'public._parada_nota(jsonb)', 'execute'),
  'nadie llama _parada_nota desde el teléfono');
select pg_temp.debe(not has_function_privilege('authenticated', 'public._avn(text[], jsonb)', 'execute'),
  'nadie llama _avn desde el teléfono');
