-- Apagar el rompecabezas hasta que tenga sus imágenes.
--
-- Las 37 escenas de hoy están dibujadas con el estilo del mapa: un camino,
-- pasto, un muro. No se entiende qué escena es aunque el título lo diga, y
-- las zonas grandes de un solo color hacen que media partida sea adivinar.
-- Se apaga entero hasta tener dibujos hechos para armarlos.
--
-- Con enabled = false desaparece solo de todos lados:
--   · de la lista de minijuegos (la app pide los juegos encendidos);
--   · de los desafíos, porque _desafio_juegos() filtra por enabled, y
--     _desafio_juego_ok() sale de esa misma lista: tampoco se puede crear uno;
--   · de las paradas, porque se lo saca de la rueda en juegos.json (va por
--     contenido, aparte de esta migración).
--
-- PARA VOLVER A PRENDERLO, cuando estén las imágenes, son dos cosas:
--   1. update public.games set enabled = true where id = 'rompecabezas';
--   2. volver a poner 'rompecabezas' en paradas.rueda (chicos, ninos y
--      grandes) en contenido/recursos/assets/juegos/juegos.json.
-- Lo que ya tenía desbloqueado la gente sigue guardado: no se borra nada, así
-- que al prenderlo vuelve a aparecer sin cobrarle de nuevo a nadie.

update public.games set enabled = false, updated_at = now()
where id = 'rompecabezas';
