-- Se quitan accesorios que no calzaban bien en la ovejita (se rehacen).
do $$
declare
  removed text[] := array['gorro-ovi', 'gorro-lana', 'gorra', 'panuelo-pastor',
                          'bufanda-rayas', 'chaqueta', 'cantimplora'];
begin
  update public.app_config c
  set value = jsonb_set(
    jsonb_set(c.value, '{free}', '["gafas-sol", "sombrero-paja", "flores"]'::jsonb),
    '{zones}',
    (
      select coalesce(jsonb_agg(
        (
          select coalesce(jsonb_agg(x order by xi), '[]'::jsonb)
          from jsonb_array_elements(z) with ordinality as t(x, xi)
          where not (x #>> '{}' = any(removed))
        ) order by zi
      ), '[]'::jsonb)
      from jsonb_array_elements(c.value -> 'zones') with ordinality as s(z, zi)
    )
  )
  where c.key = 'accessories';

  update public.mascots m
  set equipped_accessories = (
    select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb)
    from jsonb_each(coalesce(m.equipped_accessories, '{}'::jsonb)) e
    where not (e.value #>> '{}' = any(removed))
  )
  where exists (
    select 1 from jsonb_each(coalesce(m.equipped_accessories, '{}'::jsonb)) e
    where e.value #>> '{}' = any(removed)
  );

  delete from public.accessory_inventory where accessory_id = any(removed);
end $$;
