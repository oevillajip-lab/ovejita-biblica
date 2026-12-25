-- La portada del crucigrama apuntaba a un archivo que no existe.
--
-- La app arma la ruta así (core/ui/game_image.dart, rutaDeJuego): si empieza
-- con «assets/» la usa tal cual, y si no le pega «assets/juegos/» adelante.
-- Quedó puesta «iconos/carta.png», así que buscaba
-- assets/juegos/iconos/carta.png, que no está ni en el teléfono ni en el
-- servidor: el dibujo vive en assets/iconos/carta.png. De ahí los correos
-- «Unable to load asset» de la versión 1.0.18.
--
-- Se pone la ruta entera y listo: no hay que agregar ningún archivo ni
-- compilar. (La sopa usa «objetos/tablas.png», que sí existe bajo
-- assets/juegos/, por eso a ella no le pasó.)

update public.games
   set config = jsonb_set(config, '{web,portada}', '"assets/iconos/carta.png"'::jsonb)
 where id = 'crucigrama';
