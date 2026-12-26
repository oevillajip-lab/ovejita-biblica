-- La oveja perdida entra a minijuegos, solo para chicos hasta 11 años.
--
-- Es el tercero y el que mejor estaba: no necesita que la parada le pase
-- nada (las ovejitas perdidas las pone él), no usa Math.random y ya se
-- graduaba por edad desde el servidor (metas, segundos, velocidad). Por eso
-- acá hay menos que arreglar que en Atrapar y Elegir.
--
-- Lo que le faltaba:
--
--   PORTADA, como a los otros dos. Sin dibujo, tarjeta en blanco.
--
--   PUNTAJE CON TOPE. No reportaba nada de lo que hacía. Ahora avisa cada
--   ovejita juntada y el servidor pone cuánto vale, con tope por minuto.
--
--   NIVELES. La meta era fija por edad: un chico de nivel 1 y otro de nivel
--   20 juntaban las mismas. Ahora sube de a una cada 5 niveles para los de 3
--   a 6 y cada 3 para los de 7 a 11, con techo.
--
-- La velocidad NO sube con el nivel a propósito: ya se acelera sola dentro de
-- la partida a medida que la fila crece, y encimarle el nivel la volvía
-- imposible para un chico.

update public.games
   set enabled = true,
       age_groups = '{kids_3_6,kids_7_11}',
       sort_order = 48,
       config = config || jsonb_build_object('web',
         coalesce(config -> 'web', '{}'::jsonb) || jsonb_build_object(
           'portada', 'animales/oveja.png',
           'sin_desafio', true,
           'sin_desafio_por_que', 'Es solo para chicos hasta 11 años, así que no entra en los desafíos.',
           'oveja', jsonb_build_object(
             -- Una lista por edad: 3-6, 7-11, 12-17 y adultos
             'metas', jsonb_build_array(6, 10, 14, 18),
             'segundos', jsonb_build_array(60, 70, 80, 80),
             'paso', jsonb_build_array(0.42, 0.34, 0.27, 0.22),
             'paso_min', jsonb_build_array(0.11, 0.11, 0.11, 0.11),
             -- Cuánto sube la meta con el nivel
             'meta_tope', 20,
             'niveles_por_paso_facil', 5,
             'niveles_por_paso', 3)))
 where id = 'oveja';

-- Cuánto vale cada ovejita juntada y cuántas se aceptan por minuto. Se juntan
-- entre 6 y 20 en 60 u 80 segundos, así que 25 por minuto sobra para el que
-- juega rápido y corta cualquier número inventado.
update public.app_config
   set value = value || '{"oveja": {"puntos": {"oveja": 6}, "tope_min": {"oveja": 25}}}'::jsonb
 where key = 'puntaje';
