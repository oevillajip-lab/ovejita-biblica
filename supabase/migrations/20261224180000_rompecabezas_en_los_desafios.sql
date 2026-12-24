-- El rompecabezas entra en los desafíos.
--
-- Se puede porque su tablero se arma UNA vez al empezar y después no cambia:
-- los dos reciben la misma imagen y el mismo revuelto (ahora se baraja con
-- Ovi.azar, que en un desafío va con la semilla del servidor), y compiten
-- sobre exactamente el mismo rompecabezas.
--
-- Gana el que deja más piezas en su lugar; si empatan, el que usó menos
-- cambios. Eso ya lo hace la regla general del servidor, sin reglas nuevas.
--
-- Con nivel 3 son 5x5 piezas y 210 segundos para un adulto.

update public.app_config
   set value = jsonb_set(value, '{juegos}', (value -> 'juegos') || jsonb_build_array(
         jsonb_build_object(
           'id', 'rompecabezas', 'tipo', 'mini', 'marca', 'puntos',
           'unidad', jsonb_build_array('pieza', 'piezas'),
           'nombre', 'Rompecabezas', 'corto', 'El rompecabezas',
           'reglas', 'Los dos arman la misma imagen. Gana el que deja más piezas en su lugar. Si empatan, gana el que usó menos cambios.')))
 where key = 'desafios'
   and value ? 'juegos'
   and not exists (
     select 1 from jsonb_array_elements(value -> 'juegos') j where j ->> 'id' = 'rompecabezas');

update public.app_config
   set value = jsonb_set(value, '{minijuegos,rompecabezas}',
         '{"nivel": 3, "min_seg": 10, "max_seg": 300}'::jsonb, true)
 where key = 'desafios';
