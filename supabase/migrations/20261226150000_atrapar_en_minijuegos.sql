-- Atrapar entra a minijuegos, solo para chicos hasta 11 años.
--
-- Hasta ahora existía nada más adentro de las paradas de la Aventura. Es el
-- mismo juego, no una copia: la parada lo llama y le pasa su temática (qué
-- cae, el pedido, el fondo) según el mundo donde esté. Suelto en minijuegos
-- no hay parada, así que eso lo pone el servidor, acá abajo.
--
-- Lo que le faltaba para estar suelto:
--
--   PORTADA. No tenía, y sin dibujo la app pinta una tarjeta en blanco (ya
--   pasó con otros tres).
--
--   PUNTAJE CON TOPE. No reportaba nada de lo que hacía: entregaba espigas
--   directo al terminar. En una parada está bien, porque el premio lo pone la
--   parada; suelto no habría con qué frenar un número inventado. Ahora avisa
--   cada cosa atrapada y el servidor decide cuánto vale, con tope por minuto.
--
--   NIVELES. Como actividad de parada no los tenía. Ahora la meta sube de a
--   uno cada 4 niveles para los más chicos y cada 2 para el resto, con techo;
--   las cosas caen un poquito más rápido y un poco más seguido, con piso y
--   techo para que un chico de nivel 15 no reciba una lluvia imposible.
--
-- Todo eso se gradúa desde acá, sin compilar ni rearmar el HTML.
--
-- No se puede desafiar: es de una franja de edad. El juego igual está
-- preparado (usa el azar con semilla del servidor, no Math.random), así que
-- el día que se quiera, se agrega a la lista de desafíos y listo.

update public.games
   set enabled = true,
       age_groups = '{kids_3_6,kids_7_11}',
       sort_order = 46,
       config = config || jsonb_build_object('web',
         coalesce(config -> 'web', '{}'::jsonb) || jsonb_build_object(
           'portada', 'premios/estrella.png',
           'sin_desafio', true,
           'sin_desafio_por_que', 'Es solo para chicos hasta 11 años, así que no entra en los desafíos.',
           'atrapar', jsonb_build_object(
             -- Qué cae cuando se juega suelto (en una parada lo dice la parada)
             'buenos', jsonb_build_array('premios/estrella', 'comida/mana', 'comida/datiles',
                                         'comida/higo', 'comida/granada'),
             'malos', jsonb_build_array('obstaculos/piedra'),
             -- A los de 3 a 6 no les cae nada malo: lista vacía a propósito.
             'malos_facil', jsonb_build_array(),
             -- Cuánto hay que juntar
             'meta_facil', 12,            -- de 3 a 6 años
             'meta', 15,                  -- de 7 a 11
             'meta_tope', 24,             -- nunca más que esto
             'niveles_por_paso_facil', 4, -- la meta sube de a 1 cada 4 niveles
             'niveles_por_paso', 2,
             'segundos', 35,
             -- Cómo caen
             'caida_facil', 0.28,
             'caida', 0.34,
             'caida_por_paso', 0.01,
             'caida_tope', 1.1,
             'hueco_facil', 0.85,         -- segundos entre una cosa y otra
             'hueco', 0.7,
             'hueco_por_paso', 0.02,
             'hueco_minimo', 0.25,
             'velocidad_ovejita', 1.1,
             'golpes_3_estrellas', 3)))
 where id = 'atrapar';

-- Cuánto vale cada cosa atrapada y cuántas se aceptan por minuto. Una partida
-- dura 35 segundos y se juntan entre 12 y 24, así que 45 por minuto sobra para
-- el que juega rápido y corta cualquier número inventado.
update public.app_config
   set value = value || '{"atrapar": {"puntos": {"atrapado": 3}, "tope_min": {"atrapado": 45}}}'::jsonb
 where key = 'puntaje';
