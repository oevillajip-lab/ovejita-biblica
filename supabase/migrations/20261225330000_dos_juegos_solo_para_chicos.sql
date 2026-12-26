-- ¿Dónde está la ovejita? y Arma la figura vuelven, pero solo para chicos
-- hasta 11 años. De 12 en adelante no les aparecen en minijuegos.
--
-- Estaban apagados, y los números del panel mostraron que no era por falta de
-- interés: 25 partidas con 6 jugadores y 12 con 5. Son de los que más gente
-- distinta tocó. Lo que no encajan es con los grandes.
--
-- age_groups es lo que filtra la lista de minijuegos en la app, así que con
-- esto alcanza: no hay que compilar nada.
--
-- Además se les pone PORTADA, que es lo que les faltaba. Los dos estaban sin
-- dibujo, y por eso cuando se encendieron salieron las tarjetas en blanco. El
-- icono ya existe en la app (igual que bloques, honda, salta y el laberinto),
-- solo que nadie lo había puesto en la fila.
--
-- No se pueden desafiar, y queda escrito por qué: son para una franja de edad
-- y no están en la lista de juegos de desafío. Si algún día se quieren
-- desafiar, se los agrega a app_config desafios.juegos y se les saca esta
-- marca.
--
-- Junta tu rebaño sigue apagado a propósito: se reemplazó por la sopa de
-- letras (20261223170000), no es que se haya olvidado.

update public.games
   set enabled = true,
       age_groups = '{kids_3_6,kids_7_11}',
       config = jsonb_set(
                  jsonb_set(config, '{web,portada}', to_jsonb('iconos/' || id || '.png')),
                  '{web,sin_desafio}', 'true'::jsonb, true)
 where id in ('encuentra', 'figura');

update public.games
   set config = jsonb_set(config, '{web,sin_desafio_por_que}',
         to_jsonb('Es solo para chicos hasta 11 años, así que no entra en los desafíos.'::text), true)
 where id in ('encuentra', 'figura');
