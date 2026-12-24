-- La tabla de desafíos tenía la lista de juegos permitidos escrita a mano:
--   check (juego in ('trivia', 'girar', 'laberinto', 'memoria', 'bloques',
--                    'honda', 'rebano'))
-- y había que acordarse de agregar cada juego nuevo ahí también.
--
-- No me acordé: al sumar la sopa de letras, el rompecabezas y ¡Salta! a
-- app_config.desafios.juegos, aparecían en la lista para elegir, pero al
-- crear el desafío la base lo rechazaba. La app no sabe por qué falló una
-- llamada al servidor y muestra «Necesitas conexión», así que desde afuera
-- parecía un problema de internet.
--
-- Esa lista estaba de más: quién puede desafiarse a qué ya lo decide
-- _desafio_juego_ok, que lee la configuración del servidor, y desafio_crear
-- la consulta ANTES de insertar. Dos listas que había que mantener iguales,
-- y una de ellas se quedaba vieja en silencio.
--
-- Queda la comprobación de forma (que el id sea un id y no cualquier cosa),
-- que es lo que una restricción de tabla sabe hacer bien; la de contenido
-- se queda donde se puede cambiar sin migrar.

alter table public.desafios drop constraint desafios_juego_check;
alter table public.desafios add constraint desafios_juego_check
  check (juego ~ '^[a-z][a-z0-9_]{1,30}$');

comment on column public.desafios.juego is
  'Id del juego. Qué juegos se pueden desafiar lo decide app_config '
  '(desafios.juegos), que lee _desafio_juego_ok: NO se repite acá, para que '
  'agregar un juego no necesite migrar la tabla.';
