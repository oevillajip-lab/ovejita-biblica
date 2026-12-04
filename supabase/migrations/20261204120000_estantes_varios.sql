-- Estantes: ninguno viene regalado; se compran en la tienda y algunos se
-- abren desde cierto nivel (datos.nivel del catálogo). Se pueden tener
-- varios: cada estante es una hoja y los tesoros van en un lugar de uno de
-- ellos, con la clave tesoro:<estante>:<n>. La clave vieja tesoro:<n> se
-- sigue aceptando para la versión anterior de la app.

-- Nivel del jugador en su partida actual (niños o mayores).
create or replace function public._nivel_actual()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select public.level_for_steps(coalesce(
    (select p.steps from public.player_progress p
     where p.user_id = auth.uid() and p.slot = public.save_slot()), 0));
$$;

-- ¿La clave es un lugar válido para un tesoro de este jugador?
create or replace function public._lugar_tesoro_ok(p_user uuid, p_clave text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  partes text[];
  total integer;
begin
  if p_clave ~ '^tesoro:[0-9]{1,2}$' then
    return true;
  end if;
  if p_clave !~ '^tesoro:[a-z0-9-]+:[0-9]{1,2}$' then
    return false;
  end if;
  partes := string_to_array(p_clave, ':');
  select coalesce((c.datos -> 'lugares' ->> 'columnas')::integer, 0)
         * coalesce((c.datos -> 'lugares' ->> 'filas')::integer, 0)
    into total
  from public.accessory_catalog c
  join public.accessory_inventory i on i.accessory_id = c.id and i.user_id = p_user and i.qty > 0
  where c.id = partes[2] and c.lugar = 'estante';
  return coalesce(partes[3]::integer < total, false);
end;
$$;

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
    where case when c.lugar = 'tesoro' then not public._lugar_tesoro_ok(new.user_id, e.key)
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

-- La tienda dice desde qué nivel se abre cada cosa.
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
begin
  select * into t from public.tienda where accesorio = p_id and activo;
  if auth.uid() is null or not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  if exists (select 1 from public.accessory_inventory
             where user_id = auth.uid() and accessory_id = p_id and qty > 0) then
    return jsonb_build_object('ok', false, 'reason', 'ya_lo_tienes');
  end if;
  select coalesce((c.datos ->> 'nivel')::integer, 1) into nivel
  from public.accessory_catalog c where c.id = p_id;
  if coalesce(nivel, 1) > public._nivel_actual() then
    return jsonb_build_object('ok', false, 'reason', 'nivel', 'nivel', nivel);
  end if;
  w := public.my_wallet();
  if w.talentos < t.precio then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'precio', t.precio);
  end if;
  update public.wallets set talentos = talentos - t.precio where user_id = w.user_id and slot = w.slot;
  insert into public.accessory_inventory as inv (user_id, accessory_id) values (auth.uid(), p_id)
  on conflict (user_id, accessory_id) do update set qty = greatest(inv.qty, 1);
  return jsonb_build_object('ok', true) || public.give_rewards(0, 0, 0);
end;
$$;

revoke all on function public._nivel_actual() from public, anon;
revoke all on function public._lugar_tesoro_ok(uuid, text) from public, anon, authenticated;
grant execute on function public._nivel_actual() to authenticated;

insert into public.mensajes_servidor (motivo, texto) values
  ('nivel', 'Todavía no se abre: sigue sumando Pasos hasta llegar a su nivel.')
on conflict (motivo) do nothing;
