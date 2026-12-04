-- Rebaños y semillas: retos de lectura, reto del día, topes, ligas, toques,
-- perlas desde el nivel 3, sanciones y progreso de la Biblia.
insert into auth.users (id, email) values ('00000000-0000-0000-0000-00000000000e', 'eva@x');
insert into public.profiles (user_id, display_name, age_group) values ('00000000-0000-0000-0000-00000000000e', 'Eva', 'adults');
\set eva '00000000-0000-0000-0000-00000000000e'
insert into public.rebanos (nombre, codigo, grupo, dueno) values ('Los Valientes', 'R-PRUEBA', 'mayores', :'ana');
insert into public.rebano_miembros (rebano_id, user_id, unido)
  select id, u, now() - interval '2 days' from public.rebanos, unnest(array[:'ana'::uuid, :'caro'::uuid, :'eva'::uuid]) u;

-- Crear el reto: solo el pastor, de 3 a 7 días, uno por semana.
select pg_temp.como(:'caro');
select pg_temp.debe(public.reto_crear(array['JOH:1'], 3)->>'reason' = 'solo_pastor', 'solo el pastor crea retos');
select pg_temp.como(:'ana');
select pg_temp.debe(public.reto_crear(array['JOH:1', 'JOH:2'], 2)->>'reason' = 'dias_invalidos', 'menos de 3 días no');
select pg_temp.debe(public.reto_crear(array['FALSO:1'], 3)->>'reason' = 'capitulos_invalidos', 'capítulos que no existen no');
select pg_temp.debe((public.reto_crear(array['JOH:1', 'JOH:2', 'JOH:3'], 3)->>'ok')::boolean, 'Ana crea un reto de 3 días');
select pg_temp.debe(public.reto_crear(array['JOH:4'], 3)->>'reason' = 'espera_reto', 'uno por semana');
create temp table reto as select max(id) id from public.rebano_retos;

-- Caro se une y lee: el capítulo da semillas según su largo, una vez.
select pg_temp.como(:'caro');
select pg_temp.debe((public.reto_unirse((select id from reto))->>'ok')::boolean, 'Caro se une');
create temp table l1 as select (public.empezar_lectura('capitulo', 'JOH:1')->>'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '10 minutes' where id = (select id from l1);
select pg_temp.como(:'caro');
create temp table t1 as select public.terminar_lectura((select id from l1)) r;
select pg_temp.debe(((select r from t1)->>'semillas')::int
                    = ceil((select palabras from public.biblia_capitulos where libro = 'JOH' and capitulo = 1) / 10.0),
  'Juan 1 da semillas según su largo');
create temp table l2 as select (public.empezar_lectura('capitulo', 'JOH:1')->>'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '10 minutes' where id = (select id from l2);
select pg_temp.como(:'caro');
select pg_temp.debe((public.terminar_lectura((select id from l2))->>'semillas')::int = 0, 'el mismo capítulo no da dos veces');

-- Reto del día.
select pg_temp.debe(public.empezar_lectura('dia', 'GEN:1:1-2')->>'reason' = 'formato_invalido'
                    or public.reto_dia()->>'ref' = 'GEN:1:1-2', 'solo el pasaje de hoy');
create temp table ld as select (public.empezar_lectura('dia', public.reto_dia()->>'ref')->>'id')::bigint id;
select pg_temp.debe((public.terminar_lectura((select id from ld))->>'reason') = 'muy_rapido', 'el reto del día tiene su reloj');
reset role;
update public.lecturas set started_at = now() - interval '5 minutes' where id = (select id from ld);
select pg_temp.como(:'caro');
select pg_temp.debe((public.terminar_lectura((select id from ld))->>'semillas')::int = 100, 'el reto del día da 100 semillas');
select pg_temp.debe((public.reto_dia()->>'hecho')::boolean, 'y queda hecho por hoy');
create temp table ld2 as select (public.empezar_lectura('dia', public.reto_dia()->>'ref')->>'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '5 minutes' where id = (select id from ld2);
select pg_temp.como(:'caro');
select pg_temp.debe((public.terminar_lectura((select id from ld2))->>'semillas')::int = 0, 'una vez por día');

-- Tope del mes.
reset role;
insert into public.semillas_log (user_id, rebano_id, origen, cantidad)
  select :'caro', id, 'reto', 9995 - (select coalesce(sum(cantidad), 0) from public.semillas_log
                                       where user_id = :'caro' and origen <> 'dia')
  from public.rebanos;
select pg_temp.como(:'caro');
create temp table l3 as select (public.empezar_lectura('capitulo', 'JOH:2')->>'id')::bigint id;
reset role;
update public.lecturas set started_at = now() - interval '10 minutes' where id = (select id from l3);
select pg_temp.como(:'caro');
select pg_temp.debe((public.terminar_lectura((select id from l3))->>'semillas')::int = 5, 'el tope de 10.000 al mes se respeta');

-- Liga de Sabiduría y semillas del rebaño.
select pg_temp.debe((public.liga_sabiduria(false)->'lista'->0->>'nombre') = 'Los Valientes', 'el rebaño está en la liga del mes');
-- Cultivadores pide 100.000 semillas y 5 miembros activos: con 10.000 y dos, todavía no.
select pg_temp.debe((public.rebano_semillas()->'titulo'->>'nombre') = 'Sembradores', 'sin las semillas ni los activos, Sembradores');

-- Toques de ánimo.
select pg_temp.como(:'ana');
select pg_temp.debe((public.reto_toque(:'caro', 0)->>'ok')::boolean, 'Ana le manda ánimo a Caro');
select pg_temp.debe(public.reto_toque(:'caro', 1)->>'reason' = 'toque_hoy', 'uno por día');

-- Examen y cierre: con un solo lector no hay perla.
reset role;
update public.rebano_retos set hasta = now() - interval '1 minute' where id = (select id from reto);
select pg_temp.como(:'caro');
select pg_temp.debe(coalesce((public.reto_examen_pregunta((select id from reto))->>'ok')::boolean, false)
                    or public.reto_examen_pregunta((select id from reto))->>'reason' = 'done',
  'el examen se abre al terminar la lectura');
reset role;
update public.rebano_retos set examen_hasta = now() - interval '1 minute' where id = (select id from reto);
select pg_temp.como(:'ana');
select pg_temp.debe((public.reto_ver()->'reto'->>'estado') = 'cerrado' and (public.reto_ver()->'reto'->>'ganador') = 'Caro',
  'el reto se cierra con Caro de ganadora');
reset role;
select pg_temp.debe((select coalesce(sum(ganadas), 0) from public.perlas where user_id = :'caro') = 0,
  'con menos de 3 lectores no hay perla');

-- Perlas desde el nivel 3.
select pg_temp.debe(not public._perla_ok(:'eva'), 'Eva, recién llegada, todavía no gana perlas');
insert into public.player_progress (user_id, slot, steps) values (:'eva', 'adultos', 600)
  on conflict (user_id, slot) do update set steps = 600;
select pg_temp.debe(public._perla_ok(:'eva'), 'con 600 pasos (nivel 3), sí');

-- Sanciones: perder a propósito varias veces.
insert into public.desafio_sospechas (user_id, motivo) select :'eva', 'prueba' from generate_series(1, 3);
select public._sospecha(:'eva', null, 'prueba');
select pg_temp.como(:'eva');
select pg_temp.debe(public.desafio_crear(:'caro', 'trivia')->>'reason' = 'sancionado', 'sancionada, no puede desafiar');
reset role;
select pg_temp.debe((select count(*) from public.avisos where user_id = :'eva' and tipo = 'sancion') = 1, 'y le llega el aviso');

-- Progreso de la Biblia: privado por defecto, público si lo elige.
select pg_temp.como(:'ana');
select pg_temp.debe(not (public.biblia_progreso(:'eva')->>'ok')::boolean, 'el progreso de Eva es privado');
select pg_temp.como(:'eva');
select public.biblia_publica_cambiar(true);
select pg_temp.como(:'ana');
select pg_temp.debe((public.biblia_progreso(:'eva')->>'ok')::boolean, 'Eva lo hizo público');
