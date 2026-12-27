-- La lista de juegos de desafío vive en el servidor.
-- 6 desde que se sacó «Junta tu rebaño» (20261223170000), 7 con la sopa de
-- letras, 8 con el rompecabezas, 9 con ¡Salta! (20261224200000), 10 con el
-- crucigrama y 11 con la mímica (20261226200000). El rompecabezas sigue en
-- la lista aunque esté apagado: apagarlo no lo borra de acá, lo saca
-- _desafio_juegos() al filtrar por enabled.
select pg_temp.debe((select jsonb_array_length(value -> 'juegos') from public.app_config where key = 'desafios') = 11,
  'los 11 juegos de desafío están en la lista');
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

-- El rompecabezas está apagado hasta que tenga sus imágenes
-- (20261226180000), así que no se desafía: lo apagado no se desafía, igual
-- que lo bloqueado. Su configuración sigue en la lista, para que prenderlo
-- sea un solo cambio; de eso se ocupa prueba_rompecabezas_apagado.sql.
select pg_temp.debe(not public._desafio_juego_ok('rompecabezas'),
  'el rompecabezas está apagado: no se puede desafiar');
select pg_temp.debe((select value -> 'minijuegos' -> 'rompecabezas' ->> 'nivel' from public.app_config
                      where key = 'desafios') is not null,
  'pero conserva su nivel fijo, para cuando vuelva');

-- ¡Salta! también (20261224200000).
select pg_temp.debe(public._desafio_juego_ok('salta'),
  '¡Salta! se puede desafiar');
select pg_temp.debe((select value -> 'minijuegos' -> 'salta' ->> 'nivel' from public.app_config
                      where key = 'desafios') is not null,
  'y tiene su nivel fijo: los dos suben un monte de la misma altura');

-- TODO juego de la lista tiene que poder crearse de verdad en la tabla.
-- Antes había una lista de juegos escrita a mano en la tabla y se quedó
-- vieja: la sopa, el rompecabezas y ¡Salta! aparecían para elegir pero al
-- desafiar la base los rechazaba, y la app mostraba «Necesitas conexión».
-- Esta prueba recorre la lista entera, así no vuelve a pasar con ninguno.
do $$
declare j text;
begin
  for j in select e ->> 'id' from public.app_config, jsonb_array_elements(value -> 'juegos') e
            where key = 'desafios' loop
    begin
      insert into public.desafios (juego, retador, rival, preguntas, categorias)
      values (j, (select id from auth.users limit 1), (select id from auth.users offset 1 limit 1),
              '{}', '{}');
      delete from public.desafios where juego = j and retador_aciertos = 0 and creado > now() - interval '1 minute';
    exception when others then
      raise exception 'FALLA: no se puede desafiar a «%»: la tabla lo rechaza (%)', j, sqlerrm;
    end;
  end loop;
end $$;
select pg_temp.debe(true, 'todos los juegos de la lista se pueden desafiar de verdad');
