-- Panel de retos: solo el administrador los carga y los ve.
update public.app_config set value = '["ana@x"]'::jsonb where key = 'admins';

select pg_temp.como(:'beto');
select pg_temp.debe((public.panel_reto_guardar('{"titulo":"x","hasta":"2099-01-01"}') ->> 'reason') = 'no_admin',
  'un jugador no puede cargar retos');
select pg_temp.debe(public.panel_retos() = '[]'::jsonb, 'ni verlos en el panel');

select pg_temp.como(:'ana');
create temp table g as select public.panel_reto_guardar(
  '{"titulo":"Trivia perfecta","juego":"trivia","dato":"errores","maximo":0,"meta":3,
    "premio":{"espigas":5},"hasta":"2099-01-01T00:00:00Z"}') j;
select pg_temp.debe((select (j ->> 'ok')::boolean from g), 'la administradora carga un reto');
select pg_temp.debe(jsonb_array_length(public.panel_retos()) = 1, 'y lo ve en la lista');
select pg_temp.debe(
  (public.panel_reto_guardar(jsonb_build_object('id', (select j -> 'reto' ->> 'id' from g),
     'titulo', 'Trivia perfecta', 'meta', 5, 'hasta', '2099-01-01')) -> 'reto' ->> 'meta') = '5',
  'lo cambia');
select pg_temp.debe((public.panel_reto_activo((select (j -> 'reto' ->> 'id')::bigint from g), false) ->> 'ok')::boolean,
  'y lo apaga');
select pg_temp.debe((public.panel_reto_guardar('{"titulo":"x","hasta":"no-es-fecha"}') ->> 'reason') = 'datos_invalidos',
  'una fecha mal escrita no rompe nada');

-- La lista de juegos para elegir.
select pg_temp.como(:'ana');
select pg_temp.debe(jsonb_array_length(public.panel_juegos()) >= 3, 'la administradora ve los juegos');
select pg_temp.como(:'beto');
select pg_temp.debe(public.panel_juegos() = '[]'::jsonb, 'un jugador no');

-- Quién es administrador.
select pg_temp.como(:'ana');
select pg_temp.debe(public.panel_soy_admin(), 'Ana sí');
select pg_temp.como(:'beto');
select pg_temp.debe(not public.panel_soy_admin(), 'Beto no');
