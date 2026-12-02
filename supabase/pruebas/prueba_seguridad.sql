-- Seguridad: toda tabla pública protegida y toda función privilegiada con
-- search_path fijo; nadie anónimo puede llamar funciones que escriben.
select pg_temp.debe(not exists (
  select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity),
  'hay tablas públicas sin RLS: ' || coalesce((select string_agg(c.relname, ', ')
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity), ''));

select pg_temp.debe(not exists (
  select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prosecdef
    and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')),
  'funciones SECURITY DEFINER sin search_path: ' || coalesce((select string_agg(p.proname, ', ')
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prosecdef
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')), ''));

select pg_temp.debe(not has_function_privilege('anon', 'public.desafio_mini_terminar(bigint,integer,integer,integer,boolean,jsonb)', 'execute'),
  'un anónimo puede terminar desafíos');
select pg_temp.debe(not has_function_privilege('authenticated', 'public.save_slot()', 'execute'),
  'save_slot debe ser interna');
