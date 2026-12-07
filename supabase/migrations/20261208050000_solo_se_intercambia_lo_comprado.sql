-- Solo se intercambia lo que se compró en la tienda o lo que era para todos
-- desde el principio. Lo que se gana (logros, retos, zonas, eventos) no, y
-- tampoco los estantes, los tesoros ni las medallas, aunque se compren.
--
-- Carpetas (sync_contenido.py): <lugar>/ libre = zona 0; tienda, especiales
-- y eventos = zona 99; bloqueados = zona N. Lo de la tienda es lo que está en
-- la tabla tienda.

create or replace function public._intercambiable(p_obj text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.accessory_catalog c
     where c.id = p_obj and c.enabled
       and c.lugar not in ('estante', 'tesoro', 'medalla')
       and (c.zona = 0
            or exists (select 1 from public.tienda t
                        where t.accesorio = c.id and t.activo)));
$$;
revoke all on function public._intercambiable(text) from public, anon, authenticated;

-- Ofrecer: además de la regla de secciones de siempre, que sea intercambiable.
create or replace function public._intercambio_seccion_ok(p_obj text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public._intercambiable(p_obj) and exists (
    select 1 from public.accessory_catalog c
    where c.id = p_obj
      and (jsonb_array_length(coalesce(public._intercambio_cfg() -> 'secciones', '[]')) = 0
           or public._intercambio_cfg() -> 'secciones' ? c.lugar));
$$;
revoke all on function public._intercambio_seccion_ok(text) from public, anon, authenticated;

-- Lo que puede dar a cambio el que recibe: también solo lo intercambiable.
create or replace function public.intercambio_opciones(p_id bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id, 'nombre', c.nombre,
    'imagen', coalesce(nullif(c.datos ->> 'sola', ''), c.imagen),
    'lo_tiene', public._cuantos(t.de, c.id) > 0) order by c.sort, c.nombre), '[]'::jsonb)
  from public.intercambios t
  join public.accessory_catalog o on o.id = t.ofrece
  join public.accessory_inventory i on i.user_id = t.para and i.qty >= public._intercambio_minimo()
  join public.accessory_catalog c on c.id = i.accessory_id and c.lugar = o.lugar and c.enabled
  where t.id = p_id and t.para = auth.uid() and t.estado = 'ofrecido' and c.id <> t.ofrece
    and public._intercambiable(c.id);
$$;

-- Al cruzar: si alguno de los dos objetos no es intercambiable (por ejemplo,
-- una contraoferta con algo ganado), no se hace y nadie pierde nada.
create or replace function public._intercambio_hacer(t public.intercambios)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  minimo integer := public._intercambio_minimo();
begin
  if not public._intercambiable(t.ofrece)
     or (t.pide is not null and not public._intercambiable(t.pide)) then
    update public.intercambios set estado = 'fallido', actualizado = now() where id = t.id;
    return jsonb_build_object('ok', false, 'reason', 'intercambio_seccion');
  end if;
  -- Orden fijo de bloqueo: así dos intercambios al mismo tiempo no se trancan.
  perform 1 from public.accessory_inventory
  where user_id in (t.de, t.para) and accessory_id in (t.ofrece, coalesce(t.pide, t.ofrece))
  order by user_id, accessory_id for update;
  if public._cuantos(t.de, t.ofrece) < minimo
     or (t.pide is not null and public._cuantos(t.para, t.pide) < minimo) then
    update public.intercambios set estado = 'fallido', actualizado = now() where id = t.id;
    return jsonb_build_object('ok', false, 'reason', 'intercambio_ya_no_esta');
  end if;
  perform public._pasar_objeto(t.de, t.para, t.ofrece);
  if t.pide is not null then
    perform public._pasar_objeto(t.para, t.de, t.pide);
  end if;
  update public.intercambios set estado = 'hecho', actualizado = now() where id = t.id;
  perform public._intercambio_avisar(t.de, '¡Intercambio hecho!', 'Entra para ver lo que recibiste.', t.id);
  perform public._intercambio_avisar(t.para, '¡Intercambio hecho!', 'Entra para ver lo que recibiste.', t.id);
  return jsonb_build_object('ok', true, 'estado', 'hecho');
end;
$$;
