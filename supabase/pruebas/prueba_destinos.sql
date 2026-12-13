-- Todo aviso y toda notificación del teléfono lleva el destino exacto.
select pg_temp.debe(public._destino('amistad', '{"de":"x"}') = 'amistad:x', 'amistad: a quien la pidió');
select pg_temp.debe(public._destino('desafio', '{"desafio_id":"7"}') = 'desafio:7', 'desafío: a ese desafío');
select pg_temp.debe(public._destino('mensaje', '{"de":"x"}') = 'mensajes:x', 'mensaje de un amigo: a esa charla');
select pg_temp.debe(public._destino('mensaje', '{"canal":"rebano"}') = 'mensajes_rebano', 'mensaje del rebaño');
select pg_temp.debe(public._destino('rebano_solicitud', '{"rebano_id":3}') = 'rebano_solicitud:3', 'pedido de entrada');
select pg_temp.debe(public._destino('rebano_invitacion', '{"rebano_id":3}') = 'rebano_invitacion:3', 'invitación');
select pg_temp.debe(public._destino('logro', '{"destino":"logro:a,b"}') = 'logro:a,b', 'si el aviso trae destino, ese manda');
select pg_temp.debe(public._destino('servidor', '{}') = 'avisos', 'lo demás: a los avisos');

-- Un aviso nuevo sale con su destino.
insert into public.friendships (requester, addressee, status) values (:'caro', :'ana', 'pending');
select pg_temp.debe((select datos ->> 'destino' from public.avisos
                     where user_id = :'ana' and tipo = 'amistad' order by id desc limit 1) = 'amistad:' || :'caro',
  'la solicitud de amistad lleva a quien la pidió');

-- Una notificación del teléfono también.
insert into public.notificaciones (user_id, titulo, datos)
  values (:'ana', 'Prueba', '{"type":"desafio_vencido","desafio_id":"12"}');
select pg_temp.debe((select datos ->> 'destino' from public.notificaciones
                     where user_id = :'ana' and titulo = 'Prueba') = 'desafio:12',
  'la notificación de un desafío vencido lleva a ese desafío');

-- Logros: el aviso y la notificación llevan las medallas ganadas.
update public.app_config set value = '{
  "grupos": [{"id": "preguntas", "nombre": "Preguntas"}],
  "logros": [
    {"id": "d1", "grupo": "preguntas", "nombre": "Primera", "cuenta": "correctas", "meta": 1, "premio": 1},
    {"id": "d2", "grupo": "preguntas", "nombre": "Segunda", "cuenta": "correctas", "meta": 2, "premio": 1}
  ]}'::jsonb where key = 'logros';
select pg_temp.como(:'ana');
select public.my_wallet();
insert into public.trivia_stats (user_id, slot, answered, correct, best_streak)
values (:'ana', public.save_slot(), 2, 2, 2)
on conflict (user_id, slot) do update set correct = 2;
select public.logros_estado();
select pg_temp.debe((select datos ->> 'destino' from public.avisos
                     where user_id = :'ana' and tipo = 'logro' order by id desc limit 1) = 'logro:d1,d2',
  'el aviso de logros lleva los ids de las medallas');
select pg_temp.debe((select datos ->> 'destino' from public.notificaciones
                     where user_id = :'ana' and datos ->> 'type' = 'logro' order by id desc limit 1) = 'logro:d1,d2',
  'la notificación de logros lleva los mismos ids');

-- Un aviso de logros viejo (con el destino general) se vuelve a apuntar a sus
-- medallas por la hora en que se ganaron.
insert into public.avisos (user_id, tipo, titulo, cuerpo, datos, creado)
select :'ana', 'logro', '¡2 logros nuevos!', 'Primera, Segunda', '{"destino":"logros"}', min(ganado)
  from public.logros_ganados where user_id = :'ana';
select public._destinos_de_logros_viejos();
select pg_temp.debe((select datos ->> 'destino' from public.avisos
                     where user_id = :'ana' and tipo = 'logro' and cuerpo = 'Primera, Segunda') = 'logro:d1,d2',
  'un aviso de logros viejo recupera sus medallas');
