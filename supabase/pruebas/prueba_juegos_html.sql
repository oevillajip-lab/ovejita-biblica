-- Todos los juegos (menos trivia, ¡A girar! y la aventura) están en HTML:
-- cada uno tiene su fila con config.web; los de la aventura no salen en la
-- lista de minijuegos.
select pg_temp.debe(
  (select count(*) from public.games
    where id in ('rebano', 'figura', 'encuentra', 'toca', 'elegir', 'oveja', 'atrapar', 'escena', 'ordenar')
      and config -> 'web' ->> 'nombre' is not null) = 9,
  'los 9 juegos tienen su HTML (config.web con nombre)');
select pg_temp.debe(
  (select bool_and(not enabled) from public.games
    where id in ('toca', 'elegir', 'oveja', 'atrapar', 'escena', 'ordenar')),
  'los juegos solo de la aventura no salen en la lista de minijuegos');
select pg_temp.debe(
  (select bool_and(enabled) from public.games where id in ('rebano', 'figura', 'encuentra')),
  'los minijuegos con HTML siguen encendidos');
select pg_temp.debe(
  (select config -> 'web' ->> 'horizontal' from public.games where id = 'viajera') = 'true',
  'la aventura horizontal (viajera) sigue en HTML y sirve también para las paradas de carrera');
select pg_temp.debe(
  (select count(*) from public.games where id in ('atrapar', 'oveja', 'viajera')
      and config -> 'web' ->> 'juntables_en_parada' = 'true') = 3,
  'atrapar, la oveja perdida y la aventura cobran espigas y talentos en la parada');
