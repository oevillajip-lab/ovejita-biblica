-- Crucigrama bíblico: un minijuego nuevo, en HTML (juegos-html/crucigrama/ →
-- contenido/recursos/assets/juegos_web/crucigrama/). No va en el APK: el
-- teléfono lo baja la primera vez que se abre y después se juega sin
-- conexión, como los demás juegos web.
--
-- Es un crucigrama de verdad: palabras cruzadas numeradas, horizontales y
-- verticales, con una pista cada una. Sin teclado: abajo hay un banco de
-- letras grandes para tocar.
--
-- Las pistas y los versículos de ayuda salen de contenido (juegos.json →
-- crucigrama), así que cambiarlos no necesita compilar ni tocar esto.
--
-- Arranca en «solo_probadores»: lo ve únicamente quien esté en
-- app_config.testers. Para largarlo a todos:
--   update public.games set solo_probadores = false where id = 'crucigrama';
--
-- Protección igual que el resto: el juego solo CUENTA palabras completadas;
-- los puntos los calcula el servidor con app_config.puntaje.crucigrama y no
-- acepta más de las posibles en el tiempo que duró la partida (tope por
-- minuto), así no se puede inflar el récord ni desde el teléfono ni sin
-- conexión.

insert into public.games (id, name, enabled, solo_probadores, age_groups, sort_order, config)
values ('crucigrama', 'Crucigrama', true, true,
        '{kids_3_6,kids_7_11,teens_12_17,adults}', 36,
        jsonb_build_object(
          'nuevo_hasta', '2027-03-31',
          'web', jsonb_build_object(
            'nombre', 'Crucigrama',
            'descripcion', 'Cada pista lleva a un nombre de la Biblia. Completa una y se destapa una letra en las que la cruzan.',
            'portada', 'iconos/carta.png',
            'horizontal', false,
            'estrellas', jsonb_build_array('Todas las palabras', 'Dos de cada tres', 'Al menos una'))))
on conflict (id) do update
   set name = excluded.name,
       enabled = excluded.enabled,
       age_groups = excluded.age_groups,
       sort_order = excluded.sort_order,
       config = public.games.config || excluded.config;

-- Cuánto vale cada palabra y cuántas se aceptan por minuto. Una palabra de
-- crucigrama cuesta más que una de la sopa (hay que adivinarla, no buscarla),
-- así que vale más y se aceptan muchas menos por minuto: una partida tiene 10
-- como mucho y dura varios minutos, de modo que 8 por minuto sobra para el
-- que juega rápido y corta cualquier número inventado.
update public.app_config
   set value = value || '{"crucigrama": {"puntos": {"palabra": 50}, "tope_min": {"palabra": 8}}}'::jsonb
 where key = 'puntaje';
