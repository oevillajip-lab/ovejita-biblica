-- Datos de partida: la app los manda, el servidor filtra lo que acepta y con
-- eso se arman logros de hazaña («sin que la piedra te toque») sin compilar.
select pg_temp.como(:'ana');

insert into public.plays (user_id, slot, kind, game, started_at)
  values (:'ana', 'adultos', 'minijuego', 'honda', now());
create temp table partida as select max(id) id from public.plays;

select pg_temp.debe(
  (public.partida_datos((select id from partida), '{"golpes": 0, "pedradas": 7}'::jsonb)
    ->> 'ok')::boolean,
  'los datos de la partida se guardan');
select pg_temp.debe(
  (select (datos ->> 'golpes')::int from public.plays where id = (select id from partida)) = 0
  and (select (datos ->> 'pedradas')::int from public.plays where id = (select id from partida)) = 7,
  'golpes y pedradas quedaron guardados');

-- Lo que no está en la lista se descarta: el teléfono no decide qué se guarda.
select public.partida_datos((select id from partida),
  '{"talentos_regalados": 9999, "golpes": 2}'::jsonb);
select pg_temp.debe(
  not ((select datos from public.plays where id = (select id from partida)) ? 'talentos_regalados'),
  'una clave que no está en la lista no se guarda');
select pg_temp.debe(
  (select (datos ->> 'golpes')::int from public.plays where id = (select id from partida)) = 2,
  'una clave de la lista sí se actualiza');

-- Nada de texto ni de negativos.
select pg_temp.debe(
  public.partida_datos((select id from partida), '{"golpes": "muchos"}'::jsonb)
    ->> 'reason' = 'sin_datos',
  'un dato que no es número se descarta');
select pg_temp.debe(
  public.partida_datos((select id from partida), '{"golpes": -5}'::jsonb)
    ->> 'reason' = 'sin_datos',
  'un dato negativo se descarta');

-- La partida de otro jugador no se toca.
insert into public.plays (user_id, slot, kind, game, started_at)
  values (:'beto', 'adultos', 'minijuego', 'honda', now());
select pg_temp.debe(
  public.partida_datos((select max(id) from public.plays), '{"golpes": 0}'::jsonb)
    ->> 'reason' = 'no_play',
  'no se pueden guardar datos en la partida de otro');

-- Contar hazañas: la base de los logros desde el servidor.
update public.plays set finished_at = now() where id = (select id from partida);
select pg_temp.debe(
  public._partidas_con(:'ana', 'adultos', 'honda', 'golpes', null, 0) = 0,
  'con 2 golpes no cuenta como partida sin golpes');

update public.plays set datos = datos || '{"golpes": 0}'::jsonb
  where id = (select id from partida);
select pg_temp.debe(
  public._partidas_con(:'ana', 'adultos', 'honda', 'golpes', null, 0) = 1,
  'una partida con golpes 0 cuenta para el logro');
select pg_temp.debe(
  public._partidas_con(:'ana', 'adultos', 'otro', 'golpes', null, 0) = 0,
  'la hazaña se cuenta por juego');
