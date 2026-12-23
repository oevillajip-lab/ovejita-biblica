-- La sopa de letras sale para todos, y se sacan de la lista de minijuegos
-- «Junta tu rebaño», «¿Dónde está la ovejita?» y «Arma la figura».
--
-- Se ocultan con enabled = false, que es como se saca un juego de la lista
-- sin romper nada: la fila queda, así que la aventura los sigue abriendo por
-- su id (rebano es una parada de la aventura) y nadie pierde los puntajes,
-- récords ni logros que ya ganó en ellos.
--
-- También sale «Junta tu rebaño» de los desafíos, para que nadie pueda
-- desafiar a un juego que ya no está en la lista. Los desafíos de rebaño que
-- estén empezados se pueden terminar igual: _desafio_es_mini lo sigue
-- reconociendo por su lista de siempre.

update public.games
   set enabled = false
 where id in ('rebano', 'encuentra', 'figura');

update public.games
   set solo_probadores = false
 where id = 'sopa';

update public.app_config
   set value = jsonb_set(value, '{juegos}',
         (select coalesce(jsonb_agg(j), '[]'::jsonb)
            from jsonb_array_elements(value -> 'juegos') j
           where j ->> 'id' <> 'rebano'))
 where key = 'desafios' and value ? 'juegos';
