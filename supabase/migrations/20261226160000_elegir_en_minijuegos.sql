-- Elegir entra a minijuegos, solo para chicos hasta 11 años.
--
-- Como Atrapar, existía nada más adentro de las paradas, y es el MISMO juego:
-- la parada lo llama y le pasa su pedido según el mundo donde esté. La
-- diferencia es que este depende más de ella: sin parada no tenía ni pedido ni
-- dibujos, así que suelto no mostraba nada.
--
-- Ahora, cuando no hay parada, el pedido y los dibujos salen de una lista de
-- rondas del servidor (contenido, juegos.json → elegir.rondas) y se elige una
-- por partida. Son ocho, bíblicas y claras para chicos: subir los leones al
-- arca, tocar las frutas, las cosas del templo, los peces. Agregar o cambiar
-- rondas es tocar ese archivo, sin compilar ni tocar esto.
--
-- Y se arregló algo que estaba mal de antes: se mostraban TODOS los correctos.
-- Con cuatro correctos en cuatro lugares no quedaba ni un equivocado, así que
-- no había nada que elegir: se acertaba tocando todo. Ahora siempre quedan al
-- menos dos equivocados en pantalla.
--
-- Niveles suaves: un dibujo más cada 5 niveles para los de 3 a 6 y cada 3 para
-- los de 7 a 11, con techo. Más dibujos es más difícil de buscar, pero los
-- correctos no crecen igual, así que no se vuelve imposible.

update public.games
   set enabled = true,
       age_groups = '{kids_3_6,kids_7_11}',
       sort_order = 47,
       config = config || jsonb_build_object('web',
         coalesce(config -> 'web', '{}'::jsonb) || jsonb_build_object(
           'portada', 'arca/completa.png',
           'sin_desafio', true,
           'sin_desafio_por_que', 'Es solo para chicos hasta 11 años, así que no entra en los desafíos.',
           'elegir', jsonb_build_object(
             'cantidad_facil', 4,            -- dibujos en pantalla, de 3 a 6 años
             'cantidad', 6,                  -- de 7 a 11
             'cantidad_tope', 9,
             'niveles_por_paso_facil', 5,    -- un dibujo más cada 5 niveles
             'niveles_por_paso', 3,
             'equivocados_minimos', 2,       -- nunca menos de dos para descartar
             'columnas_facil', 2,
             'columnas', 3,
             'segundos_facil', 60,
             'segundos', 45)))
 where id = 'elegir';

-- Cuánto vale cada acierto y cuántos se aceptan por minuto. Una ronda tiene
-- entre 2 y 7 correctos y dura 45 o 60 segundos, así que 20 por minuto sobra
-- para el que juega rápido y corta cualquier número inventado.
update public.app_config
   set value = value || '{"elegir": {"puntos": {"acierto": 5}, "tope_min": {"acierto": 20}}}'::jsonb
 where key = 'puntaje';
