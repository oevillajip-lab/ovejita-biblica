-- Ganar un desafío antes del nivel de las perlas: aviso con los pasos que faltan.
reset role;
delete from public.avisos;
delete from public.notificaciones;
update public.player_progress set steps = 0 where user_id = :'ana';
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado)
  values ('trivia', :'ana', :'caro', '{}', '{}', 'rival');
update public.desafios set estado = 'terminado', terminado = now(), ganador = :'ana'
  where retador = :'ana' and rival = :'caro' and estado = 'rival';
select pg_temp.debe((select count(*) from public.avisos where user_id = :'ana' and tipo = 'sin_perla') = 1,
  'Ana ganó sin el nivel: le queda el aviso en la campanita');
select pg_temp.debe((select count(*) from public.notificaciones where user_id = :'ana' and datos ->> 'type' = 'sin_perla') = 1,
  'y le sale la notificación');
select pg_temp.debe((select cuerpo from public.avisos where user_id = :'ana' and tipo = 'sin_perla')
                    like '%' || public._pasos_para_nivel(public._sem('{nivel_perlas}', 3)::integer) || ' pasos%',
  'con los pasos que le faltan');
select pg_temp.debe((select datos ->> 'destino' from public.notificaciones where user_id = :'ana') = 'jugar',
  'y lleva a jugar');
select pg_temp.debe(public.level_for_steps(public._pasos_para_nivel(3)) = 3
                    and public.level_for_steps(public._pasos_para_nivel(3) - 1) = 2,
  'los pasos para el nivel son exactos');

-- Con el nivel ya no hay aviso (gana perlas).
insert into public.player_progress (user_id, slot, steps) values (:'ana', 'adultos', 100000)
  on conflict (user_id, slot) do update set steps = excluded.steps;
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado)
  values ('trivia', :'ana', :'caro', '{}', '{}', 'rival');
update public.desafios set estado = 'terminado', terminado = now(), ganador = :'ana'
  where retador = :'ana' and rival = :'caro' and estado = 'rival';
select pg_temp.debe((select count(*) from public.avisos where user_id = :'ana' and tipo = 'sin_perla') = 1,
  'ya con nivel no le llega otro');
-- Un empate (sin ganador) tampoco avisa.
update public.player_progress set steps = 0 where user_id = :'caro';
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado)
  values ('trivia', :'caro', :'ana', '{}', '{}', 'rival');
update public.desafios set estado = 'terminado', terminado = now(), empate = true
  where retador = :'caro' and estado = 'rival';
select pg_temp.debe(not exists (select 1 from public.avisos where user_id = :'caro' and tipo = 'sin_perla'),
  'el empate no avisa');
