-- Todos los juegos, menos la trivia, ¡A girar! y la aventura, pasan a HTML:
-- se editan, apagan, suman y configuran desde acá (y desde contenido/) sin
-- compilar la app. Cada juego está escrito una sola vez (juegos-html/<id>/) y
-- lo abren igual la lista, los desafíos y la aventura (CatalogoJuegos.abrir).
--
-- · Minijuegos que ya tenían fila (rebano, figura, encuentra): se les suma
--   config.web; siguen encendidos y con su orden, niveles y ranking.
-- · Juegos que solo se juegan en la aventura (toca, elegir, oveja, atrapar,
--   escena, ordenar): fila apagada (enabled = false). No salen en la lista de
--   minijuegos, pero la aventura los abre igual por su id.
-- · «usa» (los dibujos) lo copia Contenido desde el usa.json de cada juego.
-- · Los números de cada juego (metas, segundos, velocidades) se cambian en
--   games.config.web.<id> (ver docs/juegos-web.md, «Ajustes»).

update public.games
   set config = config || jsonb_build_object('web', jsonb_build_object(
         'nombre', 'Junta tu rebaño',
         'descripcion', 'Ayuda a tu ovejita a juntar todas las ovejas perdidas y llevarlas al corral.',
         'portada', null, 'horizontal', false,
         'estrellas', jsonb_build_array('Los 3 niveles', '2 niveles', '1 nivel')))
 where id = 'rebano';

update public.games
   set config = config || jsonb_build_object('web', jsonb_build_object(
         'nombre', 'Arma la figura',
         'descripcion', 'Las piezas pasan por la cinta: toca cuando la correcta esté en el marco amarillo.',
         'portada', null, 'horizontal', false,
         'estrellas', jsonb_build_array('Sin perder corazones', 'Arma las 3 figuras', 'Arma una')))
 where id = 'figura';

update public.games
   set config = config || jsonb_build_object('web', jsonb_build_object(
         'nombre', '¿Dónde está la ovejita?',
         'descripcion', 'Tu ovejita se escondió: búscala entre la gente, los animales y las cosas.',
         'portada', null, 'horizontal', false,
         'estrellas', jsonb_build_array('Encuentra las 3', 'Encuentra 2', 'Encuentra 1')))
 where id = 'encuentra';

insert into public.games (id, name, enabled, sort_order, config)
values
  ('toca', 'Toca a los zorros', false, 210,
   '{"web": {"nombre": "Toca a los zorros", "descripcion": "Toca a los zorros que asoman, pero no a las ovejas.", "portada": null, "horizontal": false, "estrellas": ["Toda la meta", "El 60 %", "El 30 %"]}}'),
  ('elegir', 'Elegir', false, 211,
   '{"web": {"nombre": "Elegir", "descripcion": "Toca los dibujos que pide el mensaje.", "portada": null, "horizontal": false, "estrellas": ["Sin errores", "Hasta 2 errores", "Con más errores"]}}'),
  ('oveja', 'La oveja perdida', false, 212,
   '{"web": {"nombre": "La oveja perdida", "descripcion": "Guía a tu ovejita para encontrar a las ovejas perdidas.", "portada": null, "horizontal": false, "estrellas": ["Todas las ovejas", "El 60 %", "El 30 %"]}}'),
  ('atrapar', 'Atrapar', false, 213,
   '{"web": {"nombre": "Atrapar", "descripcion": "Atrapa lo que cae y esquiva lo que te resta.", "portada": null, "horizontal": false, "estrellas": ["Toda la meta, pocos golpes", "El 60 %", "Un cuarto"]}}'),
  ('escena', 'Arma la escena', false, 214,
   '{"web": {"nombre": "Arma la escena", "descripcion": "Arrastra cada personaje hasta su sombra.", "portada": null, "horizontal": false, "estrellas": ["Rápido y completa", "Escena completa", "Algunos personajes"]}}'),
  ('ordenar', 'Ordena los hechos', false, 215,
   '{"web": {"nombre": "Ordena los hechos", "descripcion": "Pon los hechos en el orden en que pasaron.", "portada": null, "horizontal": false, "estrellas": ["Al primer intento", "Al segundo", "Después"]}}')
on conflict (id) do update
  set name = excluded.name,
      config = public.games.config || excluded.config;

-- Los que dan espigas y talentos en la aventura (como lo hacían Atrapar, la
-- oveja perdida y la carrera): sus premios se cobran al terminar la parada.
update public.games
   set config = jsonb_set(config, '{web,juntables_en_parada}', 'true')
 where id in ('atrapar', 'oveja', 'viajera');
