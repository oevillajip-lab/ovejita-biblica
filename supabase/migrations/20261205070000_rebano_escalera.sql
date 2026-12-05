-- La escalera del rebaño para explicarla en la app: los rangos (perlas) y
-- los títulos (semillas), con sus números del servidor.
create or replace function public.rebano_escalera()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'rangos', coalesce(public._rebano_cfg() -> 'rangos', '[]'::jsonb),
    'titulos', coalesce((select value -> 'titulos' from public.app_config where key = 'semillas'), '[]'::jsonb))
  where auth.uid() is not null;
$$;
revoke execute on function public.rebano_escalera() from public, anon;
grant execute on function public.rebano_escalera() to authenticated;
