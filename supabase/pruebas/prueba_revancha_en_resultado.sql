-- El resultado dice si hay revancha: solo al desafiado y una sola vez.
insert into public.desafios (id, juego, retador, rival, preguntas, categorias, estado, ganador, creado, terminado)
overriding system value
values (9001, 'honda', :'ana', :'caro', '{}', '{}', 'terminado', :'ana', now() - interval '1 hour', now());
select pg_temp.como(:'caro');
select pg_temp.debe((public.desafio_ver(9001) ->> 'revancha_hasta') is not null, 'el desafiado ve la revancha');
select pg_temp.como(:'ana');
select pg_temp.debe((public.desafio_ver(9001) ->> 'revancha_hasta') is null, 'quien desafió no');
reset role;
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, revancha_de)
values ('honda', :'caro', :'ana', '{}', '{}', 'esperando', 9001);
select pg_temp.como(:'caro');
select pg_temp.debe((public.desafio_ver(9001) ->> 'revancha_hasta') is null, 'usada, ya no aparece');
select pg_temp.debe((public.desafio_ver(9001) ->> 'revancha_id') is not null, 'y dice cuál fue');
