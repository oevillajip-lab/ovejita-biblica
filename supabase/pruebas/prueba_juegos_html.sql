-- Todos los juegos (menos trivia, ¡A girar! y la aventura) están en HTML:
-- cada uno tiene su fila con config.web; los de la aventura no salen en la
-- lista de minijuegos.
select pg_temp.debe(
  (select count(*) from public.games
    where id in ('rebano', 'figura', 'encuentra', 'toca', 'elegir', 'oveja', 'atrapar', 'escena', 'ordenar')
      and config -> 'web' ->> 'nombre' is not null) = 9,
  'los 9 juegos tienen su HTML (config.web con nombre)');
-- Atrapar pasó a minijuegos, solo para chicos (20261226150000). Los demás
-- siguen abriéndose únicamente desde una parada, con su HTML intacto.
select pg_temp.debe(
  (select bool_and(not enabled) from public.games
    where id in ('toca', 'escena', 'ordenar')),
  'los juegos que todavía son solo de la aventura no salen en minijuegos');
select pg_temp.debe(
  (select bool_and(enabled and not ('adults' = any (age_groups))) from public.games
    where id in ('atrapar', 'elegir', 'oveja')),
  'Atrapar, Elegir y La oveja perdida están en minijuegos, y solo para chicos');
select pg_temp.debe(
  (select bool_and(enabled) from public.games where id in ('honda', 'laberinto', 'memoria', 'bloques')),
  'los minijuegos con HTML siguen encendidos');
-- Junta tu rebaño salió de la lista a propósito: lo reemplazó la sopa de
-- letras (20261223170000). Su fila y su HTML quedan, que la aventura lo sigue
-- abriendo y nadie pierde lo ganado.
select pg_temp.debe(
  (select not enabled and config ? 'web' from public.games where id = 'rebano'),
  'Junta tu rebaño conserva su HTML para la aventura, aunque no esté en la lista');
-- ¿Dónde está la ovejita? y Arma la figura volvieron, pero solo para chicos
-- hasta 11 años (20261225330000).
select pg_temp.debe(
  (select bool_and(enabled and config ? 'web') from public.games
    where id in ('figura', 'encuentra')),
  'los dos juegos de chicos están encendidos y con su HTML');
select pg_temp.debe(
  (select config -> 'web' ->> 'horizontal' from public.games where id = 'viajera') = 'true',
  'la aventura horizontal (viajera) sigue en HTML y sirve también para las paradas de carrera');
select pg_temp.debe(
  (select count(*) from public.games where id in ('atrapar', 'oveja', 'viajera')
      and config -> 'web' ->> 'juntables_en_parada' = 'true') = 3,
  'atrapar, la oveja perdida y la aventura cobran espigas y talentos en la parada');
