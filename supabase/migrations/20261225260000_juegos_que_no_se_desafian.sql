-- Un juego que no se puede desafiar lo tiene que DECIR.
--
-- A partir de ahora el servidor exige que todo juego web encendido o bien se
-- pueda desafiar, o bien lleve escrito por qué no (config.web.sin_desafio, con
-- su motivo). La prueba prueba_todo_juego_nuevo.sql lo controla en cada
-- subida, así que un juego nuevo no puede volver a quedar a medias sin que
-- alguien lo haya decidido a propósito.
--
-- Hoy hay tres juegos viejos fuera de los desafíos, y no por el mismo motivo:
--
--   arca_noe y pesca_milagrosa no pueden ser justos como están. Un desafío
--   exige que los dos jugadores vivan exactamente la misma partida, y estos
--   dos sortean con Math.random (5 y 20 veces) en vez de Ovi.azar, que es el
--   que va con la semilla del servidor. Peor todavía: en el arca las piezas
--   nuevas caen según cómo venís jugando, y la pesca sortea cuatro veces por
--   cuadro de animación, así que ni sembrando el azar saldría igual para los
--   dos: dependería de a qué velocidad juega cada uno. Para desafiarlos hay
--   que rehacerles el azar, no configurarlos.
--
--   viajera (La gran aventura) sí podría: no usa azar en ninguna parte. Queda
--   afuera porque todavía no se decidió, no porque no se pueda.

update public.games
   set config = jsonb_set(config, '{web,sin_desafio}', 'true'::jsonb, true)
 where id in ('arca_noe', 'pesca_milagrosa', 'viajera');

update public.games
   set config = jsonb_set(config, '{web,sin_desafio_por_que}',
         to_jsonb('Sortea con Math.random y las piezas dependen de cómo juega cada uno: no puede ser la misma partida para los dos sin rehacerle el azar.'::text), true)
 where id in ('arca_noe', 'pesca_milagrosa');

update public.games
   set config = jsonb_set(config, '{web,sin_desafio_por_que}',
         to_jsonb('No usa azar, así que se podría desafiar: falta decidirlo.'::text), true)
 where id = 'viajera';
