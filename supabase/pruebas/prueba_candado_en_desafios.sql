-- El candado vale también para desafiar.
reset role;

-- Trivia y la ruleta son libres desde la instalación.
select pg_temp.debe((select value -> 'iniciales' ? 'trivia' from public.app_config where key = 'desbloqueos'),
  'trivia es libre desde la instalación');
select pg_temp.debe((select value -> 'iniciales' ? 'girar' from public.app_config where key = 'desbloqueos'),
  '¡A girar! es libre desde la instalación');
select pg_temp.debe(public._juego_libre_cuenta(:'ana'::uuid, 'trivia'),
  'cualquiera puede desafiar a trivia sin comprar nada');

-- La sopa no es gratis: hay que tenerla.
select pg_temp.debe(not public._juego_libre_cuenta(:'ana'::uuid, 'sopa'),
  'sin desbloquearla, la sopa está cerrada para Ana');

-- Con el juego cerrado no se crea el desafío.
select pg_temp.como(:'ana');
create temp table c1 as select public.desafio_crear(
  (select user_id from public.profiles where user_id = :'caro'), 'sopa') v;
select pg_temp.debe(((select v from c1) ->> 'ok')::boolean is not true
                    and ((select v from c1) ->> 'reason') = 'juego_bloqueado',
  'con la sopa cerrada, no se puede desafiar: avisa juego_bloqueado');
reset role;

-- Ana la desbloquea: ahora sí, pero el rival tampoco la tiene.
insert into public.juegos_desbloqueados (user_id, slot, juego)
values (:'ana', 'adultos', 'sopa') on conflict do nothing;
select pg_temp.debe(public._juego_libre_cuenta(:'ana'::uuid, 'sopa'),
  'desbloqueada en un perfil, le vale para desafiar');

select pg_temp.como(:'ana');
create temp table c2 as select public.desafio_crear(
  (select user_id from public.profiles where user_id = :'caro'), 'sopa') v;
select pg_temp.debe(((select v from c2) ->> 'reason') = 'rival_sin_juego',
  'si el amigo no la tiene, tampoco se crea: quedaría trabado esperando su turno');
reset role;

-- Los dos la tienen: ahora sí.
insert into public.juegos_desbloqueados (user_id, slot, juego)
values (:'caro', 'adultos', 'sopa') on conflict do nothing;
select pg_temp.como(:'ana');
create temp table c3 as select public.desafio_crear(
  (select user_id from public.profiles where user_id = :'caro'), 'sopa') v;
select pg_temp.debe(((select v from c3) ->> 'ok')::boolean,
  'con los dos desbloqueados, el desafío se crea');
reset role;

-- Y un desafío ya creado tampoco se juega si el juego quedó cerrado: esto
-- cubre los que ya estaban en la cola antes de este cambio.
delete from public.juegos_desbloqueados where user_id = :'ana' and juego = 'sopa';
select pg_temp.como(:'ana');
select pg_temp.debe((public.desafio_mini_empezar(
    (select max(id) from public.desafios where juego = 'sopa')) ->> 'reason') = 'juego_bloqueado',
  'con el juego cerrado no se puede jugar el turno, ni en un desafío viejo');
reset role;

-- El aviso existe en castellano, no sale un código pelado.
select pg_temp.debe((select texto from public.mensajes_servidor where motivo = 'rival_sin_juego') is not null,
  'el aviso de «tu amigo no tiene el juego» está escrito');
