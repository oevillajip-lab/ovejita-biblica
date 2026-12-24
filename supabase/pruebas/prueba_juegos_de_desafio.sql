-- La lista de juegos de desafío vive en el servidor.
-- 6 desde que se sacó «Junta tu rebaño» (20261223170000), 7 con la sopa de
-- letras (20261224150000) y 8 con el rompecabezas (20261224180000).
select pg_temp.debe((select jsonb_array_length(value -> 'juegos') from public.app_config where key = 'desafios') = 8,
  'los 8 juegos de desafío están en la lista');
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

-- El rompecabezas también se desafía (20261224180000): son 8.
select pg_temp.debe(public._desafio_juego_ok('rompecabezas'),
  'el rompecabezas se puede desafiar');
select pg_temp.debe((select value -> 'minijuegos' -> 'rompecabezas' ->> 'nivel' from public.app_config
                      where key = 'desafios') is not null,
  'y tiene su nivel fijo, el mismo para los dos jugadores');
