-- Sopa de letras bíblica: un minijuego nuevo, en HTML (juegos-html/sopa/ →
-- contenido/recursos/assets/juegos_web/sopa/). No va en el APK: el teléfono
-- lo baja la primera vez que se abre y después se juega sin conexión, como
-- los demás juegos web.
--
-- Arranca en «solo_probadores»: lo ve únicamente quien esté en
-- app_config.testers. Para largarlo a todos:
--   update public.games set solo_probadores = false where id = 'sopa';
--
-- Protección igual que el resto: el juego solo CUENTA palabras encontradas;
-- los puntos los calcula el servidor con app_config.puntaje.sopa y no acepta
-- más de las posibles en el tiempo que duró la partida (tope por minuto), así
-- no se puede inflar el récord ni desde el teléfono ni sin conexión.

insert into public.games (id, name, enabled, solo_probadores, age_groups, sort_order, config)
values ('sopa', 'Sopa de letras', true, true,
        '{kids_3_6,kids_7_11,teens_12_17,adults}', 35,
        jsonb_build_object(
          'nuevo_hasta', '2027-02-28',
          'web', jsonb_build_object(
            'nombre', 'Sopa de letras',
            'descripcion', 'Busca escondidos los nombres de la Biblia: arrastra el dedo por las letras.',
            'portada', null,
            'horizontal', false,
            'estrellas', jsonb_build_array('Todas las palabras', 'Dos de cada tres', 'Una de cada tres'))))
on conflict (id) do update
   set name = excluded.name,
       enabled = excluded.enabled,
       age_groups = excluded.age_groups,
       sort_order = excluded.sort_order,
       config = public.games.config || excluded.config;

-- Cuánto vale cada palabra y cuántas se aceptan por minuto. Una partida tiene
-- 10 palabras como mucho, así que 20 por minuto sobra de lejos para el que
-- juega rápido y corta cualquier número inventado.
update public.app_config
   set value = value || '{"sopa": {"puntos": {"palabra": 30}, "tope_min": {"palabra": 20}}}'::jsonb
 where key = 'puntaje';
