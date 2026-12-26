select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
-- Revancha: solo el desafiado, una vez, del mismo juego, dentro de las 24 h
-- del desafío original (que la revancha no reinicia). Acá con un solo
-- desafío por día entre los dos, para ver cómo queda al gastar las veces.
update public.app_config set value = value || '{"mismo_amigo_veces": 1}' where key = 'desafios';
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'accepted') on conflict do nothing;

-- Ana desafía a Caro a la honda y juegan los dos.
select pg_temp.como(:'ana');
select pg_temp.debe((public.desafio_crear(:'caro', 'honda')->>'ok')::boolean, 'Ana desafía a Caro');
select public.desafio_mini_empezar(1);
reset role;
update public.desafio_marcas set empezado = now() - interval '61 seconds' where desafio_id = 1;
select pg_temp.como(:'ana');
select public.desafio_mini_terminar(1, 60000, 150, 80, true, '{"golpes":3,"pedradas":40}');
select pg_temp.como(:'caro');
select public.desafio_mini_empezar(1);
reset role;
update public.desafio_marcas set empezado = now() - interval '61 seconds' where desafio_id = 1 and user_id = :'caro';
select pg_temp.como(:'caro');
select public.desafio_mini_terminar(1, 60000, 100, 80, true, '{"golpes":5,"pedradas":40}');
reset role;
select pg_temp.debe((select estado from public.desafios where id = 1) = 'terminado', 'el desafío terminó');
-- El original fue hace 10 horas: la revancha tiene que vencer a las 24 h de ESE.
update public.desafios set creado = now() - interval '10 hours' where id = 1;

-- Ana (la que desafió) sigue bloqueada y sin revancha.
select pg_temp.como(:'ana');
select pg_temp.debe((select estado = 'jugaron' and revancha_juego is null from public.desafio_estados() where pid = :'caro'),
  'quien desafió no tiene revancha');
select pg_temp.debe(public.desafio_crear(:'caro', 'honda')->>'reason' = 'jugaron', 'Ana no puede volver a desafiar');

-- Caro (la desafiada) ve la revancha de la honda, con lo que falta de las 24 h.
select pg_temp.como(:'caro');
select pg_temp.debe((select revancha_juego = 'honda' from public.desafio_estados() where pid = :'ana'),
  'Caro tiene revancha de la honda');
select pg_temp.debe((select libre_desde between now() + interval '13 hours 59 minutes' and now() + interval '14 hours 1 minute'
                     from public.desafio_estados() where pid = :'ana'),
  'la revancha dura hasta las 24 h del desafío original');
select pg_temp.debe(public.desafio_crear(:'ana', 'bloques')->>'reason' = 'jugaron', 'la revancha es del mismo juego');
select pg_temp.debe((public.desafio_crear(:'ana', 'honda')->>'revancha')::boolean, 'Caro pide la revancha');
reset role;
select pg_temp.debe((select revancha_de from public.desafios where id = 2) = 1, 'queda unida al desafío original');

-- Se juega la revancha y nadie puede pedir otra; el reloj sigue siendo el original.
select pg_temp.como(:'caro');
select public.desafio_mini_empezar(2);
reset role;
update public.desafio_marcas set empezado = now() - interval '61 seconds' where desafio_id = 2;
select pg_temp.como(:'caro');
select public.desafio_mini_terminar(2, 60000, 170, 80, true, '{"golpes":1,"pedradas":40}');
select pg_temp.como(:'ana');
select public.desafio_mini_empezar(2);
reset role;
update public.desafio_marcas set empezado = now() - interval '61 seconds' where desafio_id = 2 and user_id = :'ana';
select pg_temp.como(:'ana');
select public.desafio_mini_terminar(2, 60000, 120, 80, true, '{"golpes":4,"pedradas":40}');
select pg_temp.debe((select estado = 'jugaron' and revancha_juego is null
                       and libre_desde < now() + interval '14 hours 1 minute'
                     from public.desafio_estados() where pid = :'caro'),
  'después de la revancha no hay otra y el reloj no se reinició');
select pg_temp.como(:'caro');
select pg_temp.debe(public.desafio_crear(:'ana', 'honda')->>'reason' = 'jugaron', 'una sola revancha');

-- En el historial se ven unidos.
select pg_temp.como(:'ana');
select pg_temp.debe((select count(*) from jsonb_array_elements(public.desafio_lista()) x
                     where (x->>'id')::int = 1 and (x->>'revancha_id')::int = 2) = 1, 'el original sabe su revancha');
select pg_temp.debe((select count(*) from jsonb_array_elements(public.desafio_lista()) x
                     where (x->>'id')::int = 2 and (x->>'revancha_de')::int = 1) = 1, 'la revancha sabe su original');

-- Pasadas las 24 h del original, los dos libres otra vez.
reset role;
update public.desafios set creado = now() - interval '25 hours' where id = 1;
update public.desafios set creado = now() - interval '20 hours' where id = 2;
select pg_temp.como(:'caro');
select pg_temp.debe(not exists (select 1 from public.desafio_estados() where pid = :'ana'), 'a las 24 h del original, libres');

-- Si rechazan la revancha, se gastó y el bloqueo sigue siendo el de 24 h
-- (no pasa a ser el de rechazo, que es más corto).
reset role;
insert into auth.users (id, email) values ('00000000-0000-0000-0000-00000000000e', 'eva@x');
insert into public.profiles (user_id, display_name, age_group) values ('00000000-0000-0000-0000-00000000000e', 'Eva', 'adults');
select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
insert into public.friendships (requester, addressee, status) values (:'ana', '00000000-0000-0000-0000-00000000000e', 'accepted');
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, terminado, creado)
  values ('honda', :'ana', '00000000-0000-0000-0000-00000000000e', '{}', '{}', 'terminado', now(), now() - interval '2 hours');
select pg_temp.como('00000000-0000-0000-0000-00000000000e');
select pg_temp.debe((public.desafio_crear(:'ana', 'honda')->>'revancha')::boolean, 'Eva pide revancha');
reset role;
-- (Eva ya jugó su turno: ahora Ana la puede rechazar.)
update public.desafios set estado = 'esperando', enviado = now(), vence = now() + interval '24 hours'
  where id = (select max(id) from public.desafios);
select pg_temp.como(:'ana');
select pg_temp.debe((public.desafio_rechazar((select max(id) from public.desafios))->>'ok')::boolean, 'Ana rechaza la revancha');
select pg_temp.como('00000000-0000-0000-0000-00000000000e');
select pg_temp.debe((select estado = 'jugaron' and revancha_juego is null and libre_desde > now() + interval '21 hours'
                     from public.desafio_estados() where pid = :'ana'),
  'revancha rechazada: gastada y sigue el bloqueo de 24 h');
