-- Lecturas cortas: versículos sin leer de ~30 s, Lámpara, capítulo que se
-- completa por partes, y lo que ve el pastor.
select pg_temp.debe((select count(*) from public.biblia_capitulos where versos is null) = 0, 'cada capítulo tiene sus versículos');

-- La primera sugerencia de Ana: Juan 1 desde el versículo 1, ~30 s.
select pg_temp.como(:'ana');
create temp table s1 as select public.lectura_sugerida() s;
select pg_temp.debe((select s ->> 'libro' from s1) = 'JOH' and (select (s ->> 'desde')::int from s1) = 1, 'empieza por Juan 1:1');
select pg_temp.debe((select (s ->> 'segundos')::int from s1) between 10 and 30, 'dura hasta 30 segundos');

-- Un pasaje demasiado largo no se acepta.
select pg_temp.debe(public.empezar_lectura('pasaje', 'PSA:119:1-176') ->> 'reason' = 'formato_invalido', 'pasaje largo no');
select pg_temp.debe(public.empezar_lectura('pasaje', 'JOH:1:5-2') ->> 'reason' = 'formato_invalido', 'rango al revés no');

-- La lee: da Lámpara y marca sus versículos.
create temp table l1 as select (public.empezar_lectura('pasaje', (select s ->> 'ref' from s1)) ->> 'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '1 minute' where id = (select id from l1);
select pg_temp.como(:'ana');
create temp table t1 as select public.terminar_lectura((select id from l1)) r;
select pg_temp.debe(((select r from t1) ->> 'lamps_awarded')::int = 1, 'el pasaje da Lámpara');
select pg_temp.debe((select count(*) from public.biblia_versos_leidos where user_id = :'ana' and libro = 'JOH' and capitulo = 1)
                    = (select (s ->> 'hasta')::int from s1), 'sus versículos quedan leídos');

-- La siguiente sugerencia sigue donde quedó.
select pg_temp.debe((public.lectura_sugerida() ->> 'desde')::int = (select (s ->> 'hasta')::int + 1 from s1), 'sigue donde quedó');

-- Repetir lo ya leído no da Lámpara.
create temp table l2 as select (public.empezar_lectura('pasaje', (select s ->> 'ref' from s1)) ->> 'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '1 minute' where id = (select id from l2);
select pg_temp.como(:'ana');
select pg_temp.debe((public.terminar_lectura((select id from l2)) ->> 'lamps_awarded')::int = 0, 'lo ya leído no da Lámpara');

-- Leer por partes completa el capítulo (2 Juan tiene un solo capítulo).
reset role;
insert into public.biblia_versos_leidos (user_id, slot, libro, capitulo, verso)
  select :'ana', 'adultos', '2JO', 1, g from generate_series(1, (select cardinality(versos) - 1 from public.biblia_capitulos where libro = '2JO')) g;
select pg_temp.como(:'ana');
create temp table l3 as select (public.empezar_lectura('pasaje',
  '2JO:1:' || (select cardinality(versos) from public.biblia_capitulos where libro = '2JO') || '-'
           || (select cardinality(versos) from public.biblia_capitulos where libro = '2JO')) ->> 'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '1 minute' where id = (select id from l3);
select pg_temp.como(:'ana');
create temp table t3 as select public.terminar_lectura((select id from l3)) r;
select pg_temp.debe(((select r from t3) ->> 'capitulo_completo')::boolean, 'el capítulo se completa');
select pg_temp.debe(exists (select 1 from public.bible_chapters_read where user_id = :'ana' and libro = '2JO' and capitulo = 1),
  'el capítulo cuenta como leído en la Biblia');

-- Un capítulo leído entero marca todos sus versículos.
reset role;
insert into public.bible_chapters_read (user_id, slot, libro, capitulo) values (:'caro', 'adultos', 'GEN', 1);
select pg_temp.debe((select count(*) from public.biblia_versos_leidos where user_id = :'caro' and libro = 'GEN' and capitulo = 1)
                    = (select cardinality(versos) from public.biblia_capitulos where libro = 'GEN' and capitulo = 1),
  'el capítulo entero marca sus versículos');

-- El pastor: lo que leyó el grupo y un pasaje que menos leyeron.
insert into public.rebanos (nombre, codigo, grupo, dueno) values ('Lectores', 'R-LEE', 'mayores', :'ana');
insert into public.rebano_miembros (rebano_id, user_id, unido)
  select id, u, now() from public.rebanos, unnest(array[:'ana'::uuid, :'caro'::uuid]) u where codigo = 'R-LEE';
select pg_temp.como(:'ana');
create temp table c1 as select public.rebano_lectura('2JO') c;
select pg_temp.debe((select (x ->> 'terminaron')::int from c1, jsonb_array_elements(c -> 'capitulos') x) = 1, 'uno terminó 2 Juan');
select pg_temp.debe((select (x ->> 'leido')::int from c1, jsonb_array_elements(c -> 'capitulos') x) = 50, 'el grupo leyó la mitad');
select pg_temp.debe(jsonb_array_length(public.rebano_lectura() -> 'libros') = 66, 'resumen de los 66 libros');
-- Juan 1:1 lo leyó Ana pero no Caro: para el grupo sigue sin leer.
select pg_temp.debe(public.rebano_pasaje_sugerido() ->> 'ref' like 'JOH:1:1-%', 'sugiere lo que no leyó todo el grupo');
select pg_temp.debe(public.reto_dia_fijar('JOH', 1, 1, (select (s ->> 'hasta')::int from s1)) ->> 'ok' = 'true', 'el pastor lo fija');
select pg_temp.debe(public.rebano_pasaje_sugerido() ->> 'ref' <> (select s ->> 'ref' from s1), 'lo propuesto no se repite');
select pg_temp.debe((select (x ->> 'propuesto')::boolean from jsonb_array_elements(public.rebano_lectura('JOH') -> 'capitulos') x
                     where (x ->> 'capitulo')::int = 1), 'Juan 1 figura como propuesto');
select pg_temp.como(:'caro');
select pg_temp.debe(public.rebano_pasaje_sugerido() is null, 'solo el pastor pide sugerencias');
