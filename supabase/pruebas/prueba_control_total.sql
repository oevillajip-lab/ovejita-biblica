-- Control desde el servidor: ventanas con regalo, hora y envíos.

-- Aviso con páginas y regalo: se cobra una sola vez.
insert into public.anuncios (titulo, texto, pasos, regalo, abrir, desde, hasta)
  values ('¡Feliz Navidad!', 'Un regalo para vos', '[{"titulo":"¡Feliz Navidad!","gesto":"celebrating"}]',
          '{"talentos": 10, "lamparas": 1}', true, now() - interval '1 minute', now() + interval '1 day');
select pg_temp.como(:'ana');
select public.my_wallet();
select pg_temp.debe((public.anuncios_activos()->0->'pasos'->0->>'titulo') = '¡Feliz Navidad!', 'el aviso trae sus páginas');
select pg_temp.debe((public.anuncio_regalo((select max(id) from public.anuncios))->'regalo'->>'talentos')::int = 10,
  'Ana cobra el regalo');
select pg_temp.debe(public.anuncio_regalo((select max(id) from public.anuncios))->>'reason' = 'ya_cobrado',
  'el regalo no se cobra dos veces');
select pg_temp.debe((public.anuncios_activos()->0->>'cobrado')::boolean, 'el aviso sabe que ya lo cobró');
reset role;
update public.anuncios set hasta = now() - interval '1 second';
select pg_temp.como(:'caro');
select pg_temp.debe(public.anuncio_regalo((select max(id) from public.anuncios))->>'reason' = 'no_existe',
  'terminado el aviso, no hay regalo');

-- Hora del servidor.
select pg_temp.debe((public.hora_servidor()->>'tolerancia_min')::int = 5, 'la tolerancia de la hora viene del servidor');

-- Solicitudes: rechazo con espera, cancelar borra el aviso.
select pg_temp.como(:'ana');
select pg_temp.debe(public.send_friend_request(:'caro')->>'friend' = 'sent', 'Ana le pide amistad a Caro');
select pg_temp.debe((public.send_friend_request(:'caro')->>'nuevo')::boolean is false, 'dos veces no es una nueva');
select pg_temp.como(:'caro');
select public.respond_friend_request(:'ana', false);
select pg_temp.como(:'ana');
select pg_temp.debe(public.send_friend_request(:'caro')->>'reason' = 'rechazo', 'tras el rechazo, espera');
select pg_temp.debe(jsonb_array_length(public.mis_envios()->'rechazos') = 1, 'Ana ve su espera');
reset role;
delete from public.envio_rechazos;
select pg_temp.como(:'ana');
select public.send_friend_request(:'caro');
reset role;
select pg_temp.debe((select count(*) from public.avisos where user_id = :'caro' and tipo = 'amistad') >= 1, 'a Caro le llegó el aviso');
select pg_temp.como(:'ana');
select pg_temp.debe((public.cancelar_solicitud(:'caro')->>'ok')::boolean, 'Ana cancela la solicitud');
reset role;
select pg_temp.debe((select count(*) from public.avisos where user_id = :'caro' and tipo = 'amistad') = 0,
  'y el aviso de Caro se borra');

-- Tope por día.
reset role;
insert into public.envio_log (de, tipo) select :'ana', 'amistad' from generate_series(1, 20);
select pg_temp.como(:'ana');
select pg_temp.debe(public.send_friend_request(:'caro')->>'reason' = 'limite_dia', 'con 20 en el día, no manda más');
