-- Rendimiento de los juegos: el teléfono se anota, las partidas lentas se
-- avisan una sola vez y el informe junta por teléfono y juego.
select pg_temp.como(:'ana');
select public.anotar_equipo('Samsung', 'SM-A105M', 'Android 11 (API 30)', 2048, true, '1.0.17');
select public.anotar_equipo('Samsung', 'SM-A105M', 'Android 11 (API 30)', 2048, true, '1.0.18');
reset role;
select pg_temp.debe((select count(*) from public.equipos where user_id = :'ana') = 1, 'el mismo teléfono se anota una vez');
select pg_temp.debe((select version_app from public.equipos where user_id = :'ana') = '1.0.18', 'se actualiza la versión');
select pg_temp.debe((select relrowsecurity from pg_class where oid = 'public.equipos'::regclass)
  and not exists (select 1 from pg_policies where tablename = 'equipos'), 'la app no lee los teléfonos de nadie');
select pg_temp.debe(not has_function_privilege('authenticated', 'public.rendimiento_por_avisar()', 'execute')
  and not has_function_privilege('authenticated', 'public.rendimiento_informe(integer)', 'execute'),
  'el aviso y el informe son solo del servidor');

insert into public.plays (user_id, slot, kind, game, started_at, finished_at, datos) values
 (:'ana', 'adultos', 'minijuego', 'honda', now() - interval '10 min', now() - interval '9 min',
  '{"fps": 31, "fps_bajo": 18, "memoria_gb": 2, "nucleos": 4, "resolucion": 20, "webgl": 1}'),
 (:'ana', 'adultos', 'minijuego', 'bloques', now() - interval '8 min', now() - interval '7 min',
  '{"fps": 59, "fps_bajo": 55, "memoria_gb": 2, "nucleos": 4, "resolucion": 20, "webgl": 1}');
select pg_temp.debe((select count(*) from public.rendimiento_por_avisar()) = 1, 'solo la partida lenta se avisa');
select pg_temp.debe((select modelo from public.rendimiento_por_avisar()) = 'SM-A105M', 'el aviso dice el teléfono');
select pg_temp.debe((select jugador from public.rendimiento_por_avisar()) = 'Ana', 'el aviso dice el jugador');
select public.rendimiento_avisados(array(select play_id from public.rendimiento_por_avisar()));
select pg_temp.debe((select count(*) from public.rendimiento_por_avisar()) = 0, 'una vez avisada no se repite');
select pg_temp.debe((select lentas from public.rendimiento_informe(30) where juego = 'honda') = 1
  and (select lentas from public.rendimiento_informe(30) where juego = 'bloques') = 0,
  'el informe cuenta las partidas lentas por juego y teléfono');
