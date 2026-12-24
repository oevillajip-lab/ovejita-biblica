-- Ajustes del desafío de la sopa de letras (app_config desafios.minijuegos).
-- Son los que la app le pasa al juego como Ovi.desafio, iguales para los dos
-- jugadores.
--
-- Hacían falta: sin esta entrada el juego caía en nivel 1 por el respaldo
-- que tiene escrito. Funcionaba y era justo (los dos recibían lo mismo),
-- pero el nivel quedaba elegido de casualidad y no se podía tocar desde acá.
--
-- Solo podés desafiar a alguien de tu mismo grupo de edad, pero dentro del
-- grupo uno puede estar en nivel 1 y el otro en 14. Por eso el nivel del
-- desafío lo fija el servidor: así los dos juegan la MISMA sopa.
--
-- Con nivel 3, un adulto recibe una grilla de 9x9 con 6 palabras y unos 3
-- minutos; un chico de 3 a 6, una de 6x6 con 4 palabras. Para hacerla más
-- fácil o más difícil se cambia este número, sin compilar ni rearmar nada.
--
-- min_seg y max_seg son el control del servidor: una partida más corta que
-- min_seg con todas las palabras encontradas no se acepta (es imposible), y
-- una más larga que max_seg tampoco.

update public.app_config
   set value = jsonb_set(value, '{minijuegos,sopa}',
         '{"nivel": 3, "min_seg": 10, "max_seg": 360}'::jsonb, true)
 where key = 'desafios';
