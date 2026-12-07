-- Tiempo de juego y versión: se suma solo el rato seguido, y solo el
-- administrador lo ve.

update public.app_config set value = '["ana@x"]'::jsonb where key = 'admins';

select pg_temp.como(:'beto');

-- Primera vez: entra, todavía no jugó nada.
select public.ping_presence('1.0.14');
select pg_temp.debe(
  (select version from public.presence where user_id = :'beto') = '1.0.14',
  'se guarda la versión con la que entró');
select pg_temp.debe(
  (select minutos = 0 and entradas = 1 from public.conexiones_dia
    where user_id = :'beto'),
  'la primera vez cuenta una entrada y cero minutos');

-- Dos minutos después, sigue jugando: se suman esos dos minutos.
update public.presence set last_seen = now() - interval '2 minutes'
 where user_id = :'beto';
select public.ping_presence('1.0.14');
select pg_temp.debe(
  (select round(minutos) = 2 and entradas = 1 from public.conexiones_dia
    where user_id = :'beto'),
  'el rato seguido se suma al día');

-- Una hora sin avisar: guardó el teléfono. Vuelve: no se suma esa hora.
update public.presence set last_seen = now() - interval '1 hour'
 where user_id = :'beto';
select public.ping_presence(null);
select pg_temp.debe(
  (select round(minutos) = 2 and entradas = 2 from public.conexiones_dia
    where user_id = :'beto'),
  'el tiempo afuera no cuenta, y es otra entrada');
select pg_temp.debe(
  (select version from public.presence where user_id = :'beto') = '1.0.14',
  'una app vieja que no manda versión no borra la que había');

-- Beto no puede ver el panel.
select pg_temp.debe(
  public.panel_conexiones(:'beto') = '{}'::jsonb,
  'un jugador no ve los tiempos de nadie');

-- Ana sí.
select pg_temp.como(:'ana');
select pg_temp.debe(
  jsonb_array_length(public.panel_conexiones(:'beto') -> 'dias') = 1,
  'la administradora ve el día de Beto');
select pg_temp.debe(
  (public.panel_conexiones() -> 'versiones' ->> '1.0.14')::integer = 1,
  'y cuántos tienen cada versión');
select pg_temp.debe(
  (select (j ->> 'version') = '1.0.14' and (j ->> 'minutos_hoy')::integer = 2
     from jsonb_array_elements(public.panel_jugadores()) j
    where (j ->> 'pid')::uuid = :'beto'),
  'la lista de jugadores trae versión y minutos');
