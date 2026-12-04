-- Accesorios 100 % por datos: cada accesorio guarda lo suyo en `datos`
-- (texto, imagen suelta, de espaldas, piezas que reemplaza, agarre,
-- grilla del estante...). Las secciones (cabeza, túnicas, estante,
-- tesoros...) viven en contenido, así que sumar secciones o accesorios no
-- requiere compilar.
--
-- Los tesoros se ponen en el estante con la clave «tesoro:N» (N = lugar) en
-- los accesorios puestos; lo demás, con la clave de su sección. Así los ven
-- los demás jugadores con lo que ya devuelven los perfiles.

alter table public.accessory_catalog
  add column datos jsonb not null default '{}'::jsonb;

-- Solo se lleva puesto lo que se tiene, cada cosa en su sección y cada
-- tesoro una sola vez.
create or replace function public.check_equipped_accessories()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (
    select 1 from jsonb_each_text(coalesce(new.equipped_accessories, '{}'::jsonb)) e
    where not exists (
      select 1 from public.accessory_inventory i
      where i.user_id = new.user_id and i.accessory_id = e.value and i.qty > 0)
  ) then
    raise exception 'accesorio no disponible';
  end if;
  if exists (
    select 1 from jsonb_each_text(coalesce(new.equipped_accessories, '{}'::jsonb)) e
    join public.accessory_catalog c on c.id = e.value
    where case when c.lugar = 'tesoro' then e.key !~ '^tesoro:[0-9]{1,2}$'
               else e.key <> c.lugar end
  ) then
    raise exception 'accesorio fuera de su lugar';
  end if;
  if (select count(*) <> count(distinct e.value)
      from jsonb_each_text(coalesce(new.equipped_accessories, '{}'::jsonb)) e
      where e.key like 'tesoro:%') then
    raise exception 'tesoro repetido';
  end if;
  return new;
end;
$$;
revoke execute on function public.check_equipped_accessories() from public, anon, authenticated;

-- La tienda muestra la imagen suelta y la explicación de cada cosa.
create or replace function public.tienda_lista()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id, 'nombre', c.nombre, 'lugar', c.lugar,
    'imagen', coalesce(nullif(c.datos ->> 'sola', ''), c.imagen),
    'texto', coalesce(c.datos ->> 'texto', ''), 'precio', t.precio,
    'tengo', exists (select 1 from public.accessory_inventory i
                     where i.user_id = auth.uid() and i.accessory_id = c.id and i.qty > 0))
    order by t.orden, t.precio, c.nombre), '[]'::jsonb)
  from public.tienda t join public.accessory_catalog c on c.id = t.accesorio
  where t.activo and c.enabled and auth.uid() is not null;
$$;
revoke execute on function public.tienda_lista() from public, anon;
grant execute on function public.tienda_lista() to authenticated;
