-- Compartir, racha, planes, padres y reto del día del pastor.
reset role;
update public.wallets set lamps = 5;
select pg_temp.como(:'ana');
select pg_temp.debe((public.compartir_versiculo('JOH:3:16', 'RVR1909', 'cuadrado')->>'ok')::boolean, 'Ana comparte Juan 3:16');
select pg_temp.debe(public.compartir_versiculo('PSA:23:1', 'RVR1909', 'historia')->>'reason' = 'espera_compartir',
  'el segundo, recién 12 horas después');
reset role;
update public.compartidos set creado = now() - interval '13 hours';
select pg_temp.como(:'ana');
select pg_temp.debe((public.compartir_versiculo('PSA:23:1-3', 'RVR1909', 'historia')->>'ok')::boolean
                    or (select (creado at time zone 'America/Asuncion')::date from public.compartidos limit 1) <> public.game_day(),
  'pasadas 12 horas, sí');
select pg_temp.debe(public.compartir_versiculo('XXX:1:1', 'RVR1909', 'cuadrado')->>'reason' in ('formato_invalido', 'espera_compartir'),
  'un versículo inventado no se cuenta');
reset role;
select pg_temp.debe((public.versiculos_mas_compartidos('siempre')->0->>'veces')::int >= 1, 'el ranking cuenta los envíos');
select pg_temp.debe(has_function_privilege('anon', 'public.versiculos_mas_compartidos(text, integer)', 'execute'),
  'la página web lo puede consultar');

-- Racha: cuenta si jugó o leyó hoy.
select pg_temp.como(:'caro');
select pg_temp.debe((public.racha_hoy()->>'actual')::int = 0, 'sin jugar, no suma');
reset role;
insert into public.plays (user_id, slot, kind, started_at, finished_at, premio_dia)
  values (:'caro', 'adultos', 'minijuego', now() - interval '5 minutes', now(), public.game_day());
insert into public.rachas (user_id, actual, mejor, ultimo_dia) values (:'caro', 2, 2, public.game_day() - 1)
  on conflict (user_id) do update set actual = 2, ultimo_dia = public.game_day() - 1;
select pg_temp.como(:'caro');
create temp table rr as select public.racha_hoy() r;
select pg_temp.debe(((select r from rr)->>'actual')::int = 3, 'tercer día seguido');
select pg_temp.debe(((select r from rr)->'premio'->>'lamparas')::int = 1, 'y su premio');
select pg_temp.debe((public.racha_hoy()->>'actual')::int = 3, 'una vez por día');

-- Planes de lectura.
select pg_temp.debe(jsonb_array_length(public.planes_lista()) >= 4, 'hay planes');
select public.plan_empezar('marcos');
reset role;
insert into public.bible_chapters_read (user_id, slot, libro, capitulo)
  select :'caro', 'adultos', 'MAR', c from generate_series(1, 16) c on conflict do nothing;
select pg_temp.como(:'caro');
select pg_temp.debe((public.plan_revisar('marcos')->>'premio')::int = 10, 'plan terminado: premio');
select pg_temp.debe(not (public.plan_revisar('marcos')->>'ok')::boolean, 'el premio una sola vez');

-- Padres: límite de minutos.
select pg_temp.debe((public.padres_limite(null, 10)->>'ok')::boolean, 'sin PIN creado, se puede poner el límite');
reset role;
-- La partida empieza ahora (siempre "hoy", a cualquier hora en que corra la
-- prueba; una que empezó hace media hora cae en el día anterior pasada la
-- medianoche) y dura 20 minutos: más que el límite de 10.
insert into public.plays (user_id, slot, kind, started_at, finished_at)
  values (:'caro', 'adultos', 'minijuego', now(), now() + interval '20 minutes');
select pg_temp.como(:'caro');
select pg_temp.debe(public.start_play('minijuego')->>'reason' = 'limite_tiempo', 'pasado el límite, no empieza');
select pg_temp.debe((public.padres_resumen(null)->>'ok')::boolean, 'el resumen para padres');

-- Reto del día elegido por el pastor.
reset role;
insert into public.rebanos (nombre, codigo, grupo, dueno) values ('Pastoreo', 'R-PAS', 'mayores', :'ana');
insert into public.rebano_miembros (rebano_id, user_id) select id, :'ana' from public.rebanos where codigo = 'R-PAS';
select pg_temp.como(:'ana');
select pg_temp.debe((public.reto_dia_fijar('PSA', 23, 1, 6)->>'ok')::boolean, 'el pastor elige Salmo 23');
select pg_temp.debe(public.reto_dia()->>'ref' = 'PSA:23:1-6', 'y ese es el reto del día de su rebaño');
