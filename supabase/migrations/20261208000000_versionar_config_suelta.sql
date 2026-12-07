-- Versionar la configuración que estaba solo en producción.
--
-- Estas dos claves se habían creado a mano con SQL directo, así que una base
-- rearmada desde las migraciones quedaba sin ellas. Van con los valores que
-- tienen hoy en producción.
--
-- Se usa «do nothing»: si ya existen, no se pisa lo que haya configurado.
--
-- Queda afuera a propósito app_release_aviso: no es configuración sino
-- estado (la última versión avisada), y la escribe sola la tarea de publicar.

insert into public.app_config (key, value, description) values
  ('features', jsonb_build_object(
     'duels', false,
     'videos', false,
     'story_map', true,
     'daily_challenge', true),
   'Encender o apagar secciones completas de la app.'),
  ('main_character', '"ovejita"'::jsonb,
   'Id del personaje principal. Debe existir en la tabla characters y en assets/characters/<id>.')
on conflict (key) do nothing;
