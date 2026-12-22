-- Desafíos sin límite entre los mismos; la perla, solo en las primeras 3
-- victorias del día contra el mismo rival.
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'accepted') on conflict do nothing;
select pg_temp.debe((select (value ->> 'mismo_amigo_veces')::int from public.app_config where key = 'desafios') = 0,
  'sin límite de desafíos entre los mismos');

-- Diez desafíos jugados hoy: siguen libres para otro.
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, terminado, creado)
  select 'honda', :'ana', :'caro', '{}', '{}', 'terminado', now(), now() - make_interval(mins => i)
  from generate_series(1, 10) i;
select pg_temp.como(:'ana');
select pg_temp.debe(not exists (select 1 from public.desafio_estados() where pid = :'caro'), 'después de 10 sigue libre');
reset role;

-- Ana le ganó 2 con perla a Caro hoy: la tercera todavía da perla.
update public.desafios set estado = 'anulado' where retador = :'ana';
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, terminado, creado, ganador, premio_retador)
  select 'honda', :'ana', :'caro', '{}', '{}', 'terminado', now(), now(), :'ana', '{"perla": 1}'
  from generate_series(1, 2);
select pg_temp.debe(public._perla_justa(:'ana', :'caro'), 'la tercera victoria del día da perla');
-- Con 3, la cuarta ya no.
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, terminado, creado, ganador, premio_rival)
  values ('honda', :'caro', :'ana', '{}', '{}', 'terminado', now(), now(), :'ana', '{"perla": 1}');
select pg_temp.debe(not public._perla_justa(:'ana', :'caro'), 'la cuarta contra el mismo rival no da perla');
-- Contra otro rival, sí.
select pg_temp.debe(public._perla_justa(:'ana', :'beto'), 'contra otro rival vuelve a dar perla');
-- Las de ayer no cuentan.
update public.desafios set terminado = now() - interval '2 days' where ganador = :'ana';
select pg_temp.debe(public._perla_justa(:'ana', :'caro'), 'al otro día vuelve a dar perla');
