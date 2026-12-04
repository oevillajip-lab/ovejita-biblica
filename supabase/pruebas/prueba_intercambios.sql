-- Intercambios entre amigos: ofrecer (avisando si ya lo tiene), contraofrecer,
-- aceptar, regalar, y que nadie pierda nada si algo cambió en el medio.
insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort) values
  ('prueba-gafa-a', 'Gafa A', 'ojos', 'x', 1, 1, 0, 0, 1, 0, true, 0),
  ('prueba-gafa-b', 'Gafa B', 'ojos', 'x', 1, 1, 0, 0, 1, 0, true, 0),
  ('prueba-gorro', 'Gorro', 'cabeza', 'x', 1, 1, 0, 0, 1, 0, true, 0);
-- Ana y Caro (adultas) son amigas; Beto (niño) también es amigo de Ana.
insert into public.friendships (requester, addressee, status) values
  (:'ana', :'caro', 'accepted'), (:'ana', :'beto', 'accepted');
insert into public.accessory_inventory (user_id, accessory_id, qty) values
  (:'ana', 'prueba-gafa-a', 2), (:'ana', 'prueba-gorro', 1),
  (:'caro', 'prueba-gafa-b', 3), (:'caro', 'prueba-gafa-a', 1);

select pg_temp.como(:'ana');
-- La lista de amigos dice si ya lo tiene (Caro sí) y no muestra a Beto (otra edad).
select pg_temp.debe((select (x ->> 'lo_tiene')::boolean from jsonb_array_elements(public.intercambio_amigos('prueba-gafa-a')) x
                     where x ->> 'user_id' = :'caro'), 'avisa que ya lo tiene');
select pg_temp.debe(not exists (select 1 from jsonb_array_elements(public.intercambio_amigos('prueba-gafa-a')) x
                                where x ->> 'user_id' = :'beto'), 'niños con niños y mayores con mayores');
-- Sin repetido no se ofrece; con repetido sí, aunque ya lo tenga.
select pg_temp.debe((public.intercambio_ofrecer(:'caro', 'prueba-gorro') ->> 'reason') = 'intercambio_sin_repetido',
                    'solo repetidos');
select pg_temp.debe((public.intercambio_ofrecer(:'beto', 'prueba-gafa-a') ->> 'reason') = 'intercambio_edad',
                    'no con otra edad');
select (public.intercambio_ofrecer(:'caro', 'prueba-gafa-a') ->> 'id')::bigint as id \gset
select pg_temp.debe(:id > 0, 'se ofrece aunque el amigo ya lo tenga');
select pg_temp.debe((public.intercambio_ofrecer(:'caro', 'prueba-gafa-a') ->> 'reason') = 'intercambio_ya_ofrecido',
                    'no dos veces lo mismo');

-- Caro ve lo que puede dar: sus repetidos de la misma sección (gafa B).
select pg_temp.como(:'caro');
select pg_temp.debe((select count(*) from jsonb_array_elements(public.intercambio_opciones(:id)) x
                     where x ->> 'id' = 'prueba-gafa-b') = 1, 'opciones de la misma sección');
select pg_temp.debe((public.intercambio_responder(:id, 'contraofrecer', 'prueba-gorro') ->> 'reason') = 'intercambio_seccion',
                    'a cambio, solo de la misma sección');
select pg_temp.debe((public.intercambio_responder(:id, 'contraofrecer', 'prueba-gafa-b') ->> 'ok')::boolean,
                    'contraofrece');
-- Le llegó el aviso a Ana.
select pg_temp.debe(exists (select 1 from public.notificaciones where user_id = :'ana' and datos ->> 'ir' = 'intercambios'),
                    'avisa con notificación');

-- Ana acepta: se cruzan.
select pg_temp.como(:'ana');
select pg_temp.debe((public.intercambio_decidir(:id, true) ->> 'estado') = 'hecho', 'se cruzan');
select pg_temp.debe(public._cuantos(:'ana', 'prueba-gafa-a') = 1 and public._cuantos(:'ana', 'prueba-gafa-b') = 1
                    and public._cuantos(:'caro', 'prueba-gafa-a') = 2 and public._cuantos(:'caro', 'prueba-gafa-b') = 2,
                    'cada uno da una copia y recibe la otra');

-- Regalo: Caro le regala una gafa B a Ana y Ana acepta.
select pg_temp.como(:'caro');
select (public.intercambio_ofrecer(:'ana', 'prueba-gafa-b', true) ->> 'id')::bigint as reg \gset
select pg_temp.como(:'ana');
select pg_temp.debe((public.intercambio_responder(:reg, 'aceptar') ->> 'estado') = 'hecho', 'el regalo se recibe');
select pg_temp.debe(public._cuantos(:'ana', 'prueba-gafa-b') = 2, 'llegó el regalo');

-- Si el que ofreció ya no tiene repetido al aceptar, se cancela y nadie pierde.
select (public.intercambio_ofrecer(:'caro', 'prueba-gafa-b') ->> 'id')::bigint as otro \gset
select pg_temp.como(:'caro');
select pg_temp.debe((public.intercambio_responder(:otro, 'contraofrecer', 'prueba-gafa-a') ->> 'ok')::boolean,
                    'contraofrece de nuevo');
reset role;
update public.accessory_inventory set qty = 1 where user_id = :'ana' and accessory_id = 'prueba-gafa-b';
select pg_temp.como(:'ana');
select pg_temp.debe((public.intercambio_decidir(:otro, true) ->> 'reason') = 'intercambio_ya_no_esta',
                    'si ya no lo tiene, se cancela');
select pg_temp.debe(public._cuantos(:'ana', 'prueba-gafa-b') = 1 and public._cuantos(:'caro', 'prueba-gafa-a') = 2,
                    'nadie perdió nada');

-- Apagado desde el servidor: no se ofrece.
reset role;
update public.app_config set value = jsonb_set(value, '{activo}', 'false') where key = 'intercambios';
select pg_temp.como(:'caro');
select pg_temp.debe((public.intercambio_ofrecer(:'ana', 'prueba-gafa-b') ->> 'reason') = 'intercambio_apagado',
                    'se apaga desde el servidor');
-- Cada uno ve sus intercambios.
select pg_temp.debe(jsonb_array_length(public.intercambio_lista()) >= 3, 'la lista muestra los intercambios');

-- Sin «solo repetidos», si da su única copia se le saca de lo puesto y lo
-- libre no vuelve a aparecer solo.
reset role;
update public.app_config set value = jsonb_set(jsonb_set(value, '{activo}', 'true'), '{solo_repetidos}', 'false')
where key = 'intercambios';
update public.mascots set equipped_accessories = '{"cabeza": "prueba-gorro"}' where user_id = :'ana';
select pg_temp.como(:'ana');
select (public.intercambio_ofrecer(:'caro', 'prueba-gorro', true) ->> 'id')::bigint as gorro \gset
select pg_temp.como(:'caro');
select pg_temp.debe((public.intercambio_responder(:gorro, 'aceptar') ->> 'estado') = 'hecho', 'regaló su única copia');
select pg_temp.debe(not ((select equipped_accessories from public.mascots where user_id = :'ana') ? 'cabeza'),
                    'lo que ya no tiene sale de lo puesto');
select pg_temp.debe(public._cuantos(:'ana', 'prueba-gorro') = 0
                    and exists (select 1 from public.accessory_inventory where user_id = :'ana' and accessory_id = 'prueba-gorro'),
                    'la fila queda en 0');
