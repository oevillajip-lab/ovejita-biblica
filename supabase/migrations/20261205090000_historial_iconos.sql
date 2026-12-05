-- Historial del rebaño con sus dibujos: el emblema del rango más alto y el
-- ícono del título más alto (de la configuración del servidor).
create or replace function public.rebano_historial(p_rebano bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'rango_max', coalesce(h.rango_max, 1),
    'titulo_max', coalesce(h.titulo_max, 'Sembradores'),
    'titulo_max_icono', (
      select t ->> 'icono'
      from jsonb_array_elements(coalesce((select value -> 'titulos' from public.app_config where key = 'semillas'), '[]'::jsonb)) t
      where t ->> 'nombre' = coalesce(h.titulo_max, 'Sembradores')
      limit 1),
    'perlas_max', coalesce(h.perlas_max, 0),
    'semillas_max', coalesce(h.semillas_max, 0),
    'miembros_max', coalesce(h.miembros_max, 0),
    'activos_max', coalesce(h.activos_max, 0),
    'activos', public._rebano_activos(r.id),
    'activos_dias', coalesce((public._rebano_cfg() ->> 'activos_dias')::integer, 14),
    'rango', public._rebano_rango_de(r.id),
    'titulo', public._rebano_titulo_de(r.id),
    'creado', r.creado)
  from public.rebanos r
  left join public.rebano_historial h on h.rebano_id = r.id
  where r.id = p_rebano and auth.uid() is not null
    and r.grupo = public._grupo_edad(auth.uid());
$$;
