-- Cada notificación la toma una sola «difundir»: la segunda no la ve (nadie
-- recibe dos veces lo mismo). Agregar a la cola no falla aunque no haya
-- pg_net (acá no lo hay).
insert into public.notificaciones (user_id, titulo, cuerpo)
values (:'ana', 'Prueba instante', 'uno'), (:'beto', 'Prueba instante', 'dos');

create temp table primera as
  select * from public.notificaciones_para_enviar(300) where titulo = 'Prueba instante';
create temp table segunda as
  select * from public.notificaciones_para_enviar(300) where titulo = 'Prueba instante';
select pg_temp.debe((select count(*) from primera) = 2, 'la primera toma las dos');
select pg_temp.debe((select count(*) from segunda) = 0, 'la segunda no repite');

-- Si la que las tomó se cortó, a los 5 minutos se vuelven a mandar.
update public.notificaciones set tomada = now() - interval '6 minutes' where titulo = 'Prueba instante';
select pg_temp.debe((select count(*) from public.notificaciones_para_enviar(300) where titulo = 'Prueba instante') = 2,
  'lo que quedó colgado se vuelve a tomar');
select pg_temp.debe(not has_function_privilege('authenticated', 'public.notificaciones_para_enviar(integer)', 'execute'),
  'los jugadores no pueden leer la cola');
