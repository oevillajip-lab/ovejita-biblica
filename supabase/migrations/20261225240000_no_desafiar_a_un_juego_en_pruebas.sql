-- Un juego que está en pruebas (games.solo_probadores) no se puede desafiar.
--
-- La lista de juegos para desafiar salía tal cual de app_config.desafios, sin
-- mirar si el juego está encendido ni si lo ven todos. Con el crucigrama eso
-- se volvía un problema de verdad: está en pruebas, lo ve un solo jugador, y
-- sin embargo cualquiera podía recibir un desafío de crucigrama y abrir una
-- tarjeta vacía que no carga nada. Es exactamente lo que pasó con los tres
-- juegos que entraron a los desafíos antes de tener su portada.
--
-- Ahora la lista cruza con public.games: un juego solo se puede desafiar si
-- está encendido y ya no es solo para probadores. Los que no tienen fila
-- propia (trivia, girar) pasan igual: no son juegos de la tabla.
--
-- Esto se arregla solo cuando el juego se larga a todos:
--   update public.games set solo_probadores = false where id = 'crucigrama';
-- y aparece en los desafíos sin tocar nada más.
--
-- Ojo: esto vale para EMPEZAR un desafío. Uno ya empezado se termina igual,
-- porque eso lo decide _desafio_es_mini, no esta lista (lo mismo que pasó al
-- sacar a Junta tu rebaño).

create or replace function public._desafio_juegos()
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select array_agg(j ->> 'id')
       from jsonb_array_elements(public._desafio_cfg() -> 'juegos') j
      where not exists (
        select 1 from public.games g
         where g.id = j ->> 'id'
           and (not g.enabled or g.solo_probadores))),
    array['trivia', 'girar', 'laberinto', 'memoria', 'bloques', 'honda', 'rebano']);
$$;
revoke execute on function public._desafio_juegos() from public, anon, authenticated;
