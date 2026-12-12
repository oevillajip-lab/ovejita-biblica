-- El mundo siguiente cuesta según las estrellas del mundo terminado.
select pg_temp.como(:'caro');
select public.my_wallet();
update public.wallets set talentos = 20 where user_id = :'caro';
create temp table n as
  select (value -> 'zone_stops' ->> 0)::int as paradas from public.app_config where key = 'map';

-- Mundo 1 terminado con todas las estrellas: el 2 es gratis.
insert into public.map_progress (user_id, slot, stops_done, zones_unlocked, stars)
  select :'caro', 'adultos', paradas, 1,
         (select jsonb_object_agg(i::text, 3) from generate_series(0, paradas - 1) i) from n
on conflict (user_id, slot) do update set stops_done = excluded.stops_done,
  zones_unlocked = 1, stars = excluded.stars;
select pg_temp.debe((public.precio_mundo() ->> 'cost')::int = 0, 'con todas las estrellas es gratis');
select pg_temp.debe((public.precio_mundo() -> 'tabla' ->> 'gratis_pct')::int = 90, 'manda la tabla de precios');
select pg_temp.debe((public.precio_mundo() ->> 'posibles')::int = (select paradas * 3 from n), 'cuenta las estrellas posibles del mundo');

-- Con 2 de 3 en cada parada (67 %): precio medio.
update public.map_progress set stars = (select jsonb_object_agg(i::text, 2) from n, generate_series(0, paradas - 1) i)
 where user_id = :'caro';
select pg_temp.debe((public.precio_mundo() ->> 'cost')::int =
  (select (value -> 'precio_estrellas' ->> 'precio_medio')::int from public.app_config where key = 'map'),
  'más de la mitad cuesta el precio medio');

-- Con 1 de 3 (33 %): precio alto, y abrir lo cobra.
update public.map_progress set stars = (select jsonb_object_agg(i::text, 1) from n, generate_series(0, paradas - 1) i)
 where user_id = :'caro';
create temp table r as select public.unlock_zone() as j;
select pg_temp.debe((select (j ->> 'ok')::boolean from r), 'abre el mundo');
select pg_temp.debe((select talentos from public.wallets where user_id = :'caro' and slot = 'adultos') =
  20 - (select (value -> 'precio_estrellas' ->> 'precio_alto')::int from public.app_config where key = 'map'),
  'cobra el precio alto con pocas estrellas');

-- Sin talentos suficientes no abre.
update public.wallets set talentos = 0 where user_id = :'caro';
update public.map_progress set stops_done = public.stops_through_zone(2), zones_unlocked = 2, stars = '{}'
 where user_id = :'caro';
select pg_temp.debe((public.unlock_zone() ->> 'reason') = 'no_talentos', 'sin talentos no abre');

-- Memoria mezcla las cartas a la vista.
select pg_temp.debe((select (config -> 'web' ->> 'mezclas_max')::int from public.games where id = 'memoria') = 2,
  'memoria mezcla hasta 2 veces');
