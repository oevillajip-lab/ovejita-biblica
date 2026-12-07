-- _tiene_de manda el accesorio completo, como lo espera la app.
--
-- La app arma los accesorios con Accessory.fromJson, que pide lugar, x, y y
-- w además del resto. La primera versión no los mandaba y eso reventaba al
-- abrir el perfil de alguien con medallas.

create or replace function public._tiene_de(p_user uuid, p_lugar text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id,
           'nombre', c.nombre,
           'lugar', c.lugar,
           'imagen', c.imagen,
           'ancho', c.ancho,
           'alto', c.alto,
           'x', c.x,
           'y', c.y,
           'w', c.w,
           'zona', c.zona,
           'datos', coalesce(c.datos, '{}'::jsonb)
         ) order by c.sort), '[]'::jsonb)
  from public.accessory_inventory ai
  join public.accessory_catalog c on c.id = ai.accessory_id
  where ai.user_id = p_user and ai.qty > 0 and c.enabled and c.lugar = p_lugar;
$$;
