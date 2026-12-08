-- Panel: saber si quien entró es administrador, para no mostrarle nada si no
-- lo es (ni siquiera las pestañas). Y el segundo correo del dueño como admin.

create or replace function public.panel_soy_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public._es_admin();
$$;
grant execute on function public.panel_soy_admin() to authenticated;

update public.app_config
   set value = value || '["oevilla.jip@gmail.com"]'::jsonb
 where key = 'admins' and not value ? 'oevilla.jip@gmail.com';
