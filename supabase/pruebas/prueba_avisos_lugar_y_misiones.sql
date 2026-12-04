-- Avisos de un lugar y misiones secretas.

-- Aviso de un lugar: llega con su lugar y si sale cada vez.
insert into public.anuncios (titulo, texto, lugar, cada_vez, desde, hasta)
  values ('¡Historias nuevas!', 'Mirá las de Pablo', 'historias', true,
          now() - interval '1 minute', now() + interval '1 day');
select pg_temp.como(:'ana');
select pg_temp.debe((select a->>'lugar' from jsonb_array_elements(public.anuncios_activos()) a
                     where a->>'titulo' = '¡Historias nuevas!') = 'historias', 'el aviso dice su lugar');
select pg_temp.debe((select (a->>'cada_vez')::boolean from jsonb_array_elements(public.anuncios_activos()) a
                     where a->>'titulo' = '¡Historias nuevas!'), 'el aviso dice que sale cada vez');

-- Misión secreta.
reset role;
insert into public.misiones_secretas (zona, titulo, texto, talentos, espigas, lamparas, pasos)
  values ('egipto', 'El sueño perdido', 'Ayuda a José', 7, 15, 1, 20);
select pg_temp.como(:'ana');
select public.my_wallet();
select pg_temp.debe(jsonb_array_length(public.misiones_secretas_activas()) = 1, 'Ana ve la misión');
select pg_temp.debe(public.misiones_secretas_activas()->0->>'zona' = 'egipto', 'la misión dice su zona');
select pg_temp.debe(public.mision_secreta_completar((select max(id) from public.misiones_secretas), 0)->>'reason'
                    = 'sin_estrellas', 'sin estrellas no se cobra');
select pg_temp.debe((public.mision_secreta_completar((select max(id) from public.misiones_secretas), 2)
                     ->>'talentos_awarded')::int = 7, 'Ana cobra el premio');
select pg_temp.debe(public.mision_secreta_completar((select max(id) from public.misiones_secretas), 3)->>'reason'
                    = 'ya_hecha', 'el premio no se cobra dos veces');
select pg_temp.debe(jsonb_array_length(public.misiones_secretas_activas()) = 0, 'hecha, ya no aparece');

-- Nadie la agrega ni la ve directo en la tabla.
select pg_temp.debe(not has_table_privilege('authenticated', 'public.misiones_secretas', 'insert'),
                    'un jugador no crea misiones');
select pg_temp.debe(not has_table_privilege('authenticated', 'public.misiones_secretas_hechas', 'insert'),
                    'un jugador no se marca misiones hechas');
select pg_temp.debe(not has_function_privilege('authenticated', 'public._notificaciones_preparar_base()', 'execute'),
                    'la cola de notificaciones es interna');

-- La notificación sale una vez para todos.
reset role;
select public.notificaciones_preparar();
select pg_temp.debe((select count(*) from public.notificaciones where datos->>'type' = 'mision') >= 2,
                    'llega la notificación de la misión');
select public.notificaciones_preparar();
select pg_temp.debe((select count(*) from public.notificaciones where datos->>'type' = 'mision')
                    = (select count(*) from public.profiles), 'no se repite');

-- Terminada, no se cobra.
update public.misiones_secretas set hasta = now() - interval '1 second', desde = now() - interval '1 day';
select pg_temp.como(:'caro');
select pg_temp.debe(public.mision_secreta_completar((select max(id) from public.misiones_secretas), 3)->>'reason'
                    = 'no_existe', 'terminada la misión, no hay premio');
