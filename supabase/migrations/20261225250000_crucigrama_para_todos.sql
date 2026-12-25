-- El crucigrama, para todos.
--
-- Arrancó en pruebas (solo_probadores) y eso lo dejaba invisible: la app baja
-- la lista de juegos una sola vez al arrancar, y si esa consulta sale antes de
-- que la sesión esté lista el servidor no sabe quién pregunta, así que un
-- juego en pruebas no se lo muestra a nadie, ni al probador. La lista de
-- desafíos sale de app_config, que se lee sin filtro, y por eso el juego
-- aparecía ahí y no en minijuegos.
--
-- Ya pasó igual con la sopa de letras (20261223170000) y entonces lo achaqué
-- a la lista de archivos: era esto.
--
-- Con esto aparece en minijuegos, y en los desafíos entra solo, porque la
-- lista de juegos desafiables ya cruza con games (20261225240000).
--
-- Que la app vuelva a preguntar una vez identificada es un arreglo aparte, en
-- el código de la app.

update public.games set solo_probadores = false where id = 'crucigrama';
