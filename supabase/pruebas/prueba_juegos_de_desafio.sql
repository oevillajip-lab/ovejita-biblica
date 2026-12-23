-- La lista de juegos de desafío vive en el servidor.
-- Son 6 desde que se sacó «Junta tu rebaño» de la lista (20261223170000).
select pg_temp.debe((select jsonb_array_length(value -> 'juegos') from public.app_config where key = 'desafios') = 6,
  'los 6 juegos de desafío están en la lista');
select pg_temp.debe(not public._desafio_juego_ok('rebano'),
  'a Junta tu rebaño ya no se puede desafiar');
select pg_temp.debe(public._desafio_es_mini('memoria') and not public._desafio_es_mini('trivia'),
  'memoria es minijuego y trivia no');
select pg_temp.debe(public._desafio_juego_ok('honda') and not public._desafio_juego_ok('pesca_milagrosa'),
  'solo se desafía a los juegos de la lista');

-- Sumar uno a la lista lo vuelve desafiable sin tocar la app.
update public.app_config
   set value = jsonb_set(value, '{juegos}', (value -> 'juegos') || '[{"id": "pesca_milagrosa", "tipo": "mini", "marca": "tiempo"}]')
 where key = 'desafios';
select pg_temp.debe(public._desafio_juego_ok('pesca_milagrosa') and public._desafio_es_mini('pesca_milagrosa'),
  'un juego nuevo en la lista se puede desafiar');
