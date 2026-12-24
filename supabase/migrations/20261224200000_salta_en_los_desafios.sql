-- ¡Salta! entra en los desafíos.
--
-- El monte entero (nubes, piedras, resortes, dátiles y talentos) se arma al
-- empezar, de una vez, y ahora sale de Ovi.azar: en un desafío va con la
-- semilla del servidor, así que los dos suben EXACTAMENTE el mismo monte.
-- El nivel también lo pone el servidor, para que tengan la misma altura.
--
-- Las piedras que caen llevan su propio azar, contado por piedra: la número
-- N cae en el mismo lugar para los dos aunque uno tarde más en llegar.
--
-- Gana el que sube más alto; si empatan, el que perdió menos corazones. Lo
-- resuelve la regla general del servidor, sin reglas nuevas.

update public.app_config
   set value = jsonb_set(value, '{juegos}', (value -> 'juegos') || jsonb_build_array(
         jsonb_build_object(
           'id', 'salta', 'tipo', 'mini', 'marca', 'puntos',
           'unidad', jsonb_build_array('paso', 'pasos'),
           'nombre', '¡Salta!', 'corto', 'Salta',
           'reglas', 'Los dos suben el mismo monte. Gana el que llega más alto. Si empatan, gana el que perdió menos corazones.')))
 where key = 'desafios'
   and value ? 'juegos'
   and not exists (
     select 1 from jsonb_array_elements(value -> 'juegos') j where j ->> 'id' = 'salta');

update public.app_config
   set value = jsonb_set(value, '{minijuegos,salta}',
         '{"nivel": 3, "min_seg": 10, "max_seg": 300}'::jsonb, true)
 where key = 'desafios';
