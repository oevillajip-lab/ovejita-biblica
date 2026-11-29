-- Actualizaciones de la app.
--
-- La versión publicada vive en app_config.app_release. La escribe solo la
-- tarea "Publicar versión" de GitHub (con la conexión del secreto
-- SUPABASE_DB_URL); la app la lee con get_app_release().
--   version   Versión visible (1.0.0, 1.0.1...)
--   build     Número interno de compilación (el de GitHub)
--   url       Enlace público del APK en oevillajip-lab/ovejita-actualizaciones
--   sha256    Huella del archivo: la app no instala si no coincide
--   notes     Novedades que se muestran en el cartel
--   required  Si es obligatoria, no deja jugar sin actualizar

insert into public.app_config (key, value, description) values
  ('app_release',
   '{"version": "1.0.0", "build": 0, "url": null, "sha256": null, "notes": "", "required": false, "published_at": null}',
   'Versión publicada de la app (la escribe la tarea Publicar versión de GitHub).')
on conflict (key) do nothing;

create or replace function public.get_app_release()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select value from public.app_config where key = 'app_release';
$$;

revoke execute on function public.get_app_release() from public;
grant execute on function public.get_app_release() to anon, authenticated;
