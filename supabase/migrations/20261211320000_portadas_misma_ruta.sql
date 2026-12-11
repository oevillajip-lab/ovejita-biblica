-- La portada de un juego web va como las demás: relativa a assets/juegos/
-- (la app le suma ese comienzo). Tres venían con la ruta entera y el ranking
-- buscaba assets/juegos/assets/juegos/....
update public.games
   set config = jsonb_set(config, '{web,portada}',
                          to_jsonb(substr(config -> 'web' ->> 'portada', length('assets/juegos/') + 1)))
 where config -> 'web' ->> 'portada' like 'assets/juegos/%';
