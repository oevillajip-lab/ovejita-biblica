-- Rebaños: sin mínimo de miembros activos para subir. Al rebaño ya le cuentan
-- solo las perlas y semillas ganadas estando en él (al entrar se empieza de
-- cero y al salir se restan), así que reclutar gente que no juega no sirve.
-- Un rebaño chico que juega mucho puede llegar arriba; tarda más por ser
-- menos. Si un día se quiere volver a pedir activos, se pone "miembros" > 0.
update public.app_config
  set value = jsonb_set(value, '{rangos}', (
    select jsonb_agg(x || '{"miembros": 0}'::jsonb order by n)
    from jsonb_array_elements(value -> 'rangos') with ordinality t(x, n)))
  where key = 'rebanos';
update public.app_config
  set value = jsonb_set(value, '{titulos}', (
    select jsonb_agg(x || '{"miembros": 0}'::jsonb order by n)
    from jsonb_array_elements(value -> 'titulos') with ordinality t(x, n)))
  where key = 'semillas';

-- Si algún día se vuelve a pedir un mínimo, el rango se corta en el primero
-- que no se cumple (no se salta a uno más alto).
create or replace function public._rebano_rango_de(p_rebano bigint)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(1, coalesce((
    select min(x.n)::integer - 1
    from jsonb_array_elements(public._rebano_cfg() -> 'rangos') with ordinality x(v, n)
    where r.perlas < coalesce((x.v ->> 'desde')::integer, 0)
       or public._rebano_activos(r.id) < coalesce((x.v ->> 'miembros')::integer, 0)),
    jsonb_array_length(public._rebano_cfg() -> 'rangos')))
  from public.rebanos r where r.id = p_rebano;
$$;

create or replace function public._rebano_titulo_de(p_rebano bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with t as (
    select x.v, x.n
    from jsonb_array_elements(
      coalesce((select value -> 'titulos' from public.app_config where key = 'semillas'), '[]'::jsonb))
      with ordinality x(v, n)
  ), corte as (
    select coalesce(min(n) - 1, (select max(n) from t)) as hasta from t
    where (v ->> 'desde')::bigint > public._rebano_semillas(p_rebano, false)
       or public._rebano_activos(p_rebano) < coalesce((v ->> 'miembros')::integer, 0)
  )
  select coalesce((select v from t, corte where t.n = greatest(corte.hasta, 1)),
                  '{"nombre": "Sembradores", "color": "gris"}'::jsonb);
$$;
