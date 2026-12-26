-- La lista de juegos gratis de entrada tenía dos que ya no van:
--
--   «oveja_perdida» NO ES EL ID DE NINGÚN JUEGO. El de La oveja perdida es
--   «oveja». Así que esa línea nunca hizo nada: nadie recibió ese juego gratis
--   y nadie lo notó, porque un id que no existe no rompe nada, solo no hace
--   nada. Es el peor tipo de error: silencioso.
--
--   «encuentra» (¿Dónde está la ovejita?) se sacó del juego (20261223170000,
--   enabled = false), así que no tiene sentido regalarlo.
--
-- Quedan los que corresponden: memoria y rompecabezas, más trivia y girar, que
-- son libres desde la instalación.
--
-- Y para que no vuelva a pasar, prueba_todo_juego_nuevo.sql ahora exige que
-- todo id de esta lista exista de verdad en games (salvo girar y parada, que
-- son modos sin fila propia y por eso no tienen candado).

update public.app_config
   set value = jsonb_set(value, '{iniciales}',
         coalesce((select jsonb_agg(i) from jsonb_array_elements_text(value -> 'iniciales') i
                    where i not in ('oveja_perdida', 'encuentra')), '[]'::jsonb))
 where key = 'desbloqueos';
