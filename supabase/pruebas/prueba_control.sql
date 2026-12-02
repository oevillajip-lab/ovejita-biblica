-- Control desde el servidor: eventos ×3, maratón, nombres, cumpleaños, avisos.
select pg_temp.como(:'ana');

-- Nombre único.
select pg_temp.debe((public.cambiar_nombre('Ozz')->>'ok')::boolean, 'Ana se llama Ozz');
select pg_temp.como(:'caro');
select pg_temp.debe(public.cambiar_nombre('ozz')->>'reason' = 'nombre_usado', 'ozz ya está (sin importar mayúsculas)');
select pg_temp.debe(jsonb_array_length(public.nombre_disponible('ozz')->'sugerencias') = 3, 'propone 3 libres');
select pg_temp.debe(public.cambiar_nombre('Ozz Pastor')->>'reason' = 'nombre_invalido', 'sin espacios');
select pg_temp.debe(public.cambiar_nombre('Oz*')->>'reason' = 'nombre_invalido', 'sin asteriscos');
select pg_temp.debe((public.nombre_disponible('Caro_la-1')->>'libre')::boolean, 'guiones y números valen');
select pg_temp.debe((public.cambiar_nombre('Ñandú')->>'ok')::boolean, 'tildes y ñ valen');
reset role;
do $$ begin
  update public.profiles set display_name = 'mal nombre' where user_id = '00000000-0000-0000-0000-00000000000c';
  raise exception 'FALLA: un nombre inválido entró por la tabla';
exception when check_violation then null;
end $$;

-- Evento ×3 en la trivia y en un minijuego.
insert into public.eventos (tipo, juego, multiplicador, titulo, desde, hasta)
  values ('multiplicador', 'honda', 3, 'Honda ×3', now() - interval '1 hour', now() + interval '1 hour');
select pg_temp.como(:'ana');
select pg_temp.debe((public.eventos_activos()->0->>'multiplicador')::numeric = 3, 'Ana ve el ×3');
select pg_temp.debe(public._evento_mult('honda') = 3 and public._evento_mult('trivia') = 1, 'solo para la honda');
reset role;
-- Solo para niños: Ana (adulta) no lo ve.
update public.eventos set edades = '{kids_7_11}';
select pg_temp.como(:'ana');
select pg_temp.debe(jsonb_array_length(public.eventos_activos()) = 0, 'un evento de niños no lo ve un adulto');
reset role;

-- Maratón con premios.
insert into public.eventos (tipo, juego, titulo, desde, hasta, premios)
  values ('maraton', 'trivia', 'Maratón', now() - interval '1 hour', now() + interval '1 hour',
          '[{"puesto":1,"talentos":30}]');
select pg_temp.como(:'ana');
select public.my_wallet();
select public._evento_sumar('trivia', 50);
select pg_temp.como(:'caro');
select public.my_wallet();
select public._evento_sumar('trivia', 20);
select pg_temp.debe((public.evento_ranking((select max(id) from public.eventos))->'yo'->>'puesto')::int = 2, 'Caro va segunda');
reset role;
update public.eventos set desde = now() - interval '2 hours', hasta = now() - interval '1 minute' where tipo = 'maraton';
select public.notificaciones_preparar();
select pg_temp.debe((select talentos from public.wallets where user_id = :'ana' and slot = 'adultos') >= 30, 'la primera cobró su premio');
select pg_temp.debe((select cerrado is not null from public.eventos where tipo = 'maraton'), 'la maratón quedó cerrada');

-- Cumpleaños.
select pg_temp.como(:'ana');
select pg_temp.debe(public.guardar_cumple(31, 2)->>'reason' = 'cumple_invalido', 'no existe el 31 de febrero');
select pg_temp.debe((public.guardar_cumple(
  extract(day from (now() at time zone 'America/Asuncion'))::int,
  extract(month from (now() at time zone 'America/Asuncion'))::int)->>'ok')::boolean, 'guarda el cumpleaños');
select pg_temp.debe((public.cumple_hoy()->>'es_hoy')::boolean and public.cumple_hoy()->'regalo' is null,
  'guardado hoy: saluda pero no regala (no se puede fijar para cobrar)');
reset role;
update public.profiles set cumple_guardado = now() - interval '10 days' where user_id = :'ana';
select pg_temp.como(:'ana');
select pg_temp.debe(public.cumple_hoy()->'regalo' is not null, 'el día del cumpleaños llega el regalo');
select pg_temp.debe(public.cumple_hoy()->'regalo' is null, 'una sola vez por año');
select pg_temp.debe((public.guardar_cumple(1, 1)->>'ok')::boolean, 'se puede corregir una vez');
select pg_temp.debe(public.guardar_cumple(2, 1)->>'reason' = 'cumple_fijo', 'y nada más');

-- Avisos a un jugador, a un rebaño y a todos.
reset role;
select pg_temp.debe(public.avisar('usuario', 'Hola', 'Solo para vos', (select codigo from public.profiles where user_id = :'caro')) = 1, 'a un solo jugador');
select pg_temp.debe((select count(*) from public.avisos where user_id = :'caro' and tipo = 'servidor') = 1, 'le llega a la campanita');
select pg_temp.debe(public.avisar('todos', 'Novedad', 'Para todos') = (select count(*) from public.profiles), 'a todos');
select pg_temp.debe(public.avisar('ninos', 'Niños', 'Solo niños') = (select count(*) from public.profiles where age_group in ('kids_3_6','kids_7_11')), 'solo niños');
select pg_temp.debe((select count(*) from public.notificaciones_para_enviar()) > 0, 'quedan en la cola para el teléfono');

-- Juego no disponible: no da premio.
update public.games set estado = 'no_disponible' where id = 'honda';
select pg_temp.debe(public.mensajes_motivos() ? 'juego_no_disponible', 'el texto sale del servidor');

-- Aviso que abre una guía.
insert into public.anuncios (titulo, texto, guia, abrir) values ('Novedades', 'Mira lo nuevo', 'novedades', true);
select pg_temp.como(:'ana');
select pg_temp.debe((select count(*) from jsonb_array_elements(public.anuncios_activos()) x
                     where x->>'guia' = 'novedades' and (x->>'abrir')::boolean) = 1, 'el aviso trae su guía');
select public.anuncio_cerrar((select max(id) from public.anuncios));
select pg_temp.debe(jsonb_array_length(public.anuncios_activos()) = 0, 'cerrado no vuelve');
