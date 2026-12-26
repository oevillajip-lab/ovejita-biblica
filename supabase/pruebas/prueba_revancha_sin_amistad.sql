select pg_temp.abrir_todos();  -- los juegos abiertos: el candado se prueba aparte
-- Revancha con quien te desafió al azar (no son amigos ni del mismo rebaño).
select pg_temp.debe(not public.are_friends(:'ana', :'caro'), 'no son amigos');
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, ganador, creado, terminado)
values ('honda', :'ana', :'caro', '{}', '{}', 'terminado', :'caro', now() - interval '1 hour', now());

select pg_temp.como(:'caro');
select pg_temp.debe((select revancha_juego from public.desafio_amigos('honda') where pid = :'ana') = 'honda',
                    'quien me desafió aparece para la revancha de ese juego');
select pg_temp.debe(not exists (select 1 from public.desafio_amigos('bloques') where pid = :'ana'),
                    'en otros juegos no aparece');
select pg_temp.debe((public.desafio_crear(:'ana', 'honda') ->> 'revancha')::boolean, 'la revancha se puede pedir');

-- Con «desafiar a cualquiera» apagado, quien desafió al azar no gana un
-- amigo para desafiar cuando quiera.
update public.app_config set value = value || '{"desafiar_cualquiera": false}' where key = 'desafios';
select pg_temp.como(:'ana');
select public.desafio_crear(:'caro', 'bloques') as r \gset
select pg_temp.debe(:'r'::jsonb ->> 'reason' = 'not_friends', 'sin amistad, solo la revancha: ' || :'r');
