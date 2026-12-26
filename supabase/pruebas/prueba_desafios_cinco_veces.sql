select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
-- Con un límite puesto (mismo_amigo_veces), los mismos dos se desafían hasta
-- esas veces por día, y cada desafío trae su revancha, que no cuenta. (Por
-- defecto no hay límite: ver prueba_perlas_por_rival.)
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'accepted') on conflict do nothing;
update public.app_config set value = value || '{"mismo_amigo_veces": 5}' where key = 'desafios';

-- Un desafío ya jugado de Ana a Caro (hace 1 h).
create temp table hechos (n int);
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, terminado, creado)
  values ('honda', :'ana', :'caro', '{}', '{}', 'terminado', now(), now() - interval '1 hour');

-- Ana puede volver a desafiar enseguida.
select pg_temp.como(:'ana');
select pg_temp.debe(not exists (select 1 from public.desafio_estados() where pid = :'caro'), 'Ana sigue libre');
-- Caro también, y si la desafía de vuelta en la honda es la revancha.
select pg_temp.como(:'caro');
select pg_temp.debe((select revancha_juego = 'honda' from public.desafio_jugador('honda', :'ana')),
  'Caro tiene la revancha de la honda');
select pg_temp.debe((public.desafio_crear(:'ana', 'honda') ->> 'revancha')::boolean, 'desafiar de vuelta es la revancha');
reset role;
select pg_temp.debe((select revancha_de is not null from public.desafios order by id desc limit 1), 'queda unida a su desafío');

-- La revancha no cuenta: con 4 desafíos más (5 en total) se gastan las veces.
update public.desafios set estado = 'terminado', terminado = now() where estado <> 'terminado';
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, terminado, creado)
  select 'bloques', :'ana', :'caro', '{}', '{}', 'terminado', now(), now() - make_interval(mins => 50 - i)
  from generate_series(1, 3) i;
select pg_temp.como(:'ana');
select pg_temp.debe(not exists (select 1 from public.desafio_estados() where pid = :'caro'), 'con 4 desafíos sigue libre');
reset role;
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, terminado, creado)
  values ('bloques', :'ana', :'caro', '{}', '{}', 'terminado', now(), now() - interval '10 minutes');
select pg_temp.como(:'ana');
select pg_temp.debe((select estado = 'jugaron' from public.desafio_estados() where pid = :'caro'), 'al quinto, hasta mañana');
select pg_temp.debe(public.desafio_crear(:'caro', 'honda') ->> 'reason' = 'jugaron', 'el sexto no se puede');
-- Se libera cuando vence el más viejo (el de hace 1 h): en 23 h.
select pg_temp.debe((select libre_desde between now() + interval '22 hours 59 minutes' and now() + interval '23 hours 1 minute'
                     from public.desafio_estados() where pid = :'caro'), 'se libera al vencer el más viejo');

-- Con las veces gastadas, a Caro le queda la revancha del último.
select pg_temp.como(:'caro');
select pg_temp.debe((select estado = 'jugaron' and revancha_juego = 'bloques' from public.desafio_estados() where pid = :'ana'),
  'gastadas las veces queda la revancha del último');
select pg_temp.debe((public.desafio_crear(:'ana', 'bloques') ->> 'revancha')::boolean, 'y la puede pedir');
