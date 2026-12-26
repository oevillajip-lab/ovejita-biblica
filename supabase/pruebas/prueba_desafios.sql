select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
-- Desafíos: el desempate decide y un resultado imposible no vale.
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'accepted') on conflict do nothing;
select pg_temp.como(:'ana');
select pg_temp.debe((public.desafio_crear(:'caro', 'honda')->>'ok')::boolean, 'Ana desafía a Caro a la honda');
select pg_temp.debe(public.desafio_crear(:'caro', 'honda')->>'ok' = 'false', 'no se puede mandar dos veces el mismo desafío');

-- Mismos puntos: gana quien usó menos piedras.
select public.desafio_mini_empezar(1);
reset role;
update public.desafio_marcas set empezado = now() - interval '61 seconds' where desafio_id = 1;
select pg_temp.como(:'ana');
select pg_temp.debe((public.desafio_mini_terminar(1, 60000, 165, 82, true, '{"golpes":3,"pedradas":40}')->>'valida')::boolean,
  'la marca de Ana vale');
select pg_temp.como(:'caro');
select public.desafio_mini_empezar(1);
reset role;
update public.desafio_marcas set empezado = now() - interval '61 seconds' where desafio_id = 1 and user_id = :'caro';
select pg_temp.como(:'caro');
select public.desafio_mini_terminar(1, 60000, 165, 76, true, '{"golpes":5,"pedradas":40}');
reset role;
select pg_temp.debe((select ganador from public.desafios where id = 1) = :'caro'::uuid,
  'con los mismos puntos gana Caro, que usó menos piedras');

-- Terminar al instante no vale (otra pareja: entre los mismos dos, uno por día).
insert into auth.users (id, email) values ('00000000-0000-0000-0000-00000000000e', 'eva@x');
insert into public.profiles (user_id, display_name, age_group) values ('00000000-0000-0000-0000-00000000000e', 'Eva', 'adults');
select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
insert into public.friendships (requester, addressee, status) values (:'caro', '00000000-0000-0000-0000-00000000000e', 'accepted');
select pg_temp.como(:'caro');
select pg_temp.debe((public.desafio_crear('00000000-0000-0000-0000-00000000000e', 'honda')->>'ok')::boolean, 'Caro desafía a Eva a la honda');
select public.desafio_mini_empezar((select max(id) from public.desafios));
select pg_temp.debe((public.desafio_mini_terminar((select max(id) from public.desafios), 60000, 9, 0, true)->>'valida')::boolean is not true,
  'terminar en 0 segundos no puede valer');
