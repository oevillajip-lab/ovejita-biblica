-- La sopa de letras entra en la lista de juegos que se pueden desafiar, la
-- que sale al tocar «Desafiar a un amigo» o «Al azar» en Mi liga. La lista
-- vive acá: la app no la tiene escrita, así que esto no necesita compilar.
--
-- Se puede desafiar porque la sopa SÍ manda su resultado al terminar
-- (palabras encontradas y tiempo), y porque los dos jugadores reciben la
-- misma sopa: el juego saca todo de Ovi.azar(), que en un desafío va con la
-- semilla del servidor, y el nivel también lo pone el servidor.
--
-- El servidor ya sabe puntuarla sin reglas nuevas: no está entre los juegos
-- con cuenta propia (honda, laberinto, memoria, bloques), así que cae en la
-- regla general «gana el que hizo más puntos, y si empatan el que tardó
-- menos».
--
-- Los otros juegos de la lista de minijuegos (la pesca, el arca, el
-- rompecabezas, ¡Salta! y la gran aventura) todavía NO se pueden desafiar:
-- no mandan ningún resultado al terminar, así que no hay nada que comparar.
-- Se les agrega uno por uno, y tampoco hará falta compilar.

update public.app_config
   set value = jsonb_set(value, '{juegos}', (value -> 'juegos') || jsonb_build_array(
         jsonb_build_object(
           'id', 'sopa', 'tipo', 'mini', 'marca', 'puntos',
           'unidad', jsonb_build_array('palabra', 'palabras'),
           'nombre', 'Sopa de letras', 'corto', 'La sopa',
           'reglas', 'Los dos buscan las mismas palabras en la misma sopa. Gana el que encuentra más. Si empatan, gana el que tardó menos.')))
 where key = 'desafios'
   and value ? 'juegos'
   and not exists (
     select 1 from jsonb_array_elements(value -> 'juegos') j where j ->> 'id' = 'sopa');
