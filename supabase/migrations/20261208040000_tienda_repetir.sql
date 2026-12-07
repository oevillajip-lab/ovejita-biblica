-- Tienda: se puede comprar otra vez lo que ya se tiene (para intercambiarlo
-- con un amigo), menos los estantes, que son uno de cada uno. La lista dice
-- cuántos tiene de cada cosa.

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
    'nivel', coalesce((c.datos ->> 'nivel')::integer, 1),
    'abierto', coalesce((c.datos ->> 'nivel')::integer, 1) <= public._nivel_actual(),
    'cuantos', coalesce((select i.qty from public.accessory_inventory i
                          where i.user_id = auth.uid() and i.accessory_id = c.id), 0),
    'tengo', exists (select 1 from public.accessory_inventory i
                     where i.user_id = auth.uid() and i.accessory_id = c.id and i.qty > 0))
    order by t.orden, t.precio, c.nombre), '[]'::jsonb)
  from public.tienda t join public.accessory_catalog c on c.id = t.accesorio
  where t.activo and c.enabled and auth.uid() is not null;
$$;

create or replace function public.tienda_comprar(p_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.tienda;
  w public.wallets;
  nivel integer;
  lugar text;
begin
  select * into t from public.tienda where accesorio = p_id and activo;
  if auth.uid() is null or not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  select coalesce((c.datos ->> 'nivel')::integer, 1), c.lugar into nivel, lugar
  from public.accessory_catalog c where c.id = p_id;
  -- Un estante de cada uno; lo demás se puede repetir.
  if lugar = 'estante' and exists (select 1 from public.accessory_inventory
             where user_id = auth.uid() and accessory_id = p_id and qty > 0) then
    return jsonb_build_object('ok', false, 'reason', 'ya_lo_tienes');
  end if;
  if coalesce(nivel, 1) > public._nivel_actual() then
    return jsonb_build_object('ok', false, 'reason', 'nivel', 'nivel', nivel);
  end if;
  w := public.my_wallet();
  if w.talentos < t.precio then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'precio', t.precio);
  end if;
  update public.wallets set talentos = talentos - t.precio where user_id = w.user_id and slot = w.slot;
  insert into public.accessory_inventory as inv (user_id, accessory_id) values (auth.uid(), p_id)
  on conflict (user_id, accessory_id) do update set qty = inv.qty + 1;
  return jsonb_build_object('ok', true) || public.give_rewards(0, 0, 0);
end;
$$;
