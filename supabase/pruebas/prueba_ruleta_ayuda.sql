-- La rueda de ¡A girar! tiene que favorecer las categorías que faltan, pero
-- sin volverse obvia al principio. Se tira muchas veces y se miran los
-- porcentajes de verdad, no la intención.
reset role;

-- Sin ninguna ganada: pareja, como siempre. Cada una cerca del 20 %.
create temp table t0 as
  select public._desafio_ruleta_elegir('{}'::text[]) c from generate_series(1, 4000);
select pg_temp.debe(
  (select min(n) from (select count(*) n from t0 group by c) x) > 4000 * 0.15
  and (select max(n) from (select count(*) n from t0 group by c) x) < 4000 * 0.26,
  'sin ninguna ganada la rueda es pareja (cerca del 20 % cada una)');
select pg_temp.debe((select count(distinct c) from t0) = 5,
  'salen las cinco categorías');

-- Con una ganada casi no se nota: la ganada no puede caer por debajo del 10 %
-- (sería descarado) y sigue saliendo seguido.
create temp table t1 as
  select public._desafio_ruleta_elegir(array['antiguo']) c from generate_series(1, 4000);
select pg_temp.debe((select count(*) from t1 where c = 'antiguo')::numeric / 4000 between 0.09 and 0.18,
  'con una ganada el cambio es disimulado: esa sigue cayendo bastante');

-- Con cuatro ganadas, la que falta tiene que caer la mayoría de las veces.
create temp table t4 as
  select public._desafio_ruleta_elegir(array['antiguo', 'nuevo', 'personajes', 'milagros']) c
  from generate_series(1, 4000);
-- Con empuje 1,3: la última cae cerca del 42 %. Tiene que ayudar de verdad
-- (más del doble que el 20 % de una rueda pareja) pero sin pasarse: probando
-- con 1,7 daba 67 % y se sentía dirigida.
select pg_temp.debe((select count(*) from t4 where c = 'libros')::numeric / 4000 between 0.35 and 0.50,
  'con cuatro ganadas la última ayuda, pero no se siente dirigida');
select pg_temp.debe((select count(*) from t4 where c <> 'libros') > 0,
  'pero no siempre: no es obvia');

-- Y que se pueda apagar desde la configuración (empuje 1 = pareja).
update public.app_config set value = jsonb_set(value, '{ruleta,empuje}', '1'::jsonb) where key = 'desafios';
create temp table tp as
  select public._desafio_ruleta_elegir(array['antiguo', 'nuevo', 'personajes', 'milagros']) c
  from generate_series(1, 4000);
select pg_temp.debe((select count(*) from tp where c = 'libros')::numeric / 4000 between 0.15 and 0.26,
  'con empuje 1 vuelve a ser pareja, sin compilar nada');
update public.app_config set value = jsonb_set(value, '{ruleta,empuje}', '1.3'::jsonb) where key = 'desafios';
