-- Lo pendiente: el reto del día queda marcado hasta hacerlo, los pedidos solo
-- los ve el pastor y las invitaciones, desafíos y amistades se cuentan.
insert into public.rebanos (nombre, codigo, grupo, dueno) values ('Pendientes', 'R-PEND', 'mayores', :'ana');
insert into public.rebano_miembros (rebano_id, user_id, unido)
  select id, :'ana', now() from public.rebanos where codigo = 'R-PEND';
insert into public.rebano_solicitudes (rebano_id, user_id) select id, :'caro' from public.rebanos where codigo = 'R-PEND';
insert into public.friendships (requester, addressee) values (:'caro', :'ana');

select pg_temp.como(:'ana');
create temp table p1 as select public.pendientes() p;
select pg_temp.debe(((select p from p1) #>> '{rebano,reto_dia}')::boolean, 'el reto del día queda pendiente');
select pg_temp.debe(((select p from p1) #>> '{rebano,solicitudes}')::int = 1, 'el pastor ve el pedido de entrada');
select pg_temp.debe(((select p from p1) ->> 'amistad')::int = 1, 'una solicitud de amistad');

-- Hace el reto del día: deja de estar pendiente.
reset role;
insert into public.lecturas (user_id, slot, tipo, ref, started_at, finished_at, lampara)
  values (:'ana', 'adultos', 'dia', 'PSA:23:1-6', now(), now(), true);
select pg_temp.como(:'ana');
select pg_temp.debe(not (public.pendientes() #>> '{rebano,reto_dia}')::boolean, 'hecho, ya no está pendiente');

-- Caro no tiene rebaño: ve su invitación.
reset role;
insert into public.rebano_invitaciones (rebano_id, user_id, de) select id, :'caro', :'ana' from public.rebanos where codigo = 'R-PEND';
select pg_temp.como(:'caro');
select pg_temp.debe(public.pendientes() -> 'rebano' = 'null'::jsonb, 'sin rebaño no hay pendientes de rebaño');
select pg_temp.debe((public.pendientes() ->> 'invitaciones_rebano')::int = 1, 've la invitación al rebaño');
