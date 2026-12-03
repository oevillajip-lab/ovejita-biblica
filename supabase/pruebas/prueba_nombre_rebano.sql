-- Nombre de jugador: un solo cambio; no se escribe directo en la tabla.
-- Rebaño: solo el pastor lo elimina, y solo cuando quedó solo.
update public.profiles set display_name = null where user_id = :'caro';
select pg_temp.como(:'caro');
select pg_temp.debe((public.cambiar_nombre('CaroPrimera') ->> 'ok')::boolean, 'el primer nombre se pone');
select pg_temp.debe((select nombre_cambios from public.profiles where user_id = :'caro') = 0, 'el primer nombre no gasta el cambio');
select pg_temp.debe((public.cambiar_nombre('CaroSegunda') ->> 'ok')::boolean, 'el único cambio se puede');
select pg_temp.debe(public.cambiar_nombre('CaroTercera') ->> 'reason' = 'nombre_fijo', 'después ya no se cambia');
select pg_temp.debe((select display_name from public.profiles where user_id = :'caro') = 'CaroSegunda', 'queda el segundo');
select pg_temp.debe((public.cambiar_nombre('CaroSegunda') ->> 'ok')::boolean, 'guardar el mismo nombre no falla');
reset role;
select pg_temp.debe(not has_column_privilege('authenticated', 'public.profiles', 'display_name', 'UPDATE'),
  'el nombre no se escribe directo en la tabla');

-- Rebaño de Ana con Caro.
insert into public.rebanos (nombre, codigo, grupo, dueno) values ('Los Fijos', 'R-FIJO', 'mayores', :'ana');
insert into public.rebano_miembros (rebano_id, user_id, unido)
  select id, u, now() from public.rebanos, unnest(array[:'ana'::uuid, :'caro'::uuid]) u where codigo = 'R-FIJO';
select pg_temp.como(:'caro');
select pg_temp.debe(public.rebano_eliminar() ->> 'reason' = 'solo_pastor', 'solo el pastor elimina');
select pg_temp.como(:'ana');
select pg_temp.debe(public.rebano_eliminar() ->> 'reason' = 'rebano_con_miembros', 'con miembros no se elimina');
select pg_temp.como(:'caro');
select public.rebano_salir();
select pg_temp.como(:'ana');
select pg_temp.debe((public.rebano_eliminar() ->> 'ok')::boolean, 'sola, Ana lo elimina');
reset role;
select pg_temp.debe(not exists (select 1 from public.rebanos where codigo = 'R-FIJO'), 'el rebaño ya no existe');
select pg_temp.debe(not exists (select 1 from pg_proc where proname like 'rebano_renombr%'), 'no hay forma de renombrar un rebaño');
