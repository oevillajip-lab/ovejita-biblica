-- Accesorios ganados: unos pocos libres al empezar y el resto se gana al
-- completar cada zona del mapa (más uno al azar, que puede repetirse).
-- El inventario es del jugador (la mascota es compartida entre partidas).

insert into public.app_config (key, value) values ('accessories', '{
  "free": ["gorro-ovi", "gafas-sol", "bufanda-rayas"],
  "zones": [
    ["gorro-higuera", "flores", "flores-2"],
    ["rama-olivo", "sombrero-paja", "gafas-corazon"],
    ["turbante-abraham", "cayado", "panuelo-pastor"],
    ["tunica-jose", "bufanda-verde", "lentes-lectura"],
    ["pechera-aaron", "pergamino", "lampara"],
    ["tunica-pastor", "cantimplora", "mapa", "mapa-enrollado"],
    ["shofar", "banderita", "sombrero-explorador", "chaleco"],
    ["arpa-david", "honda-david", "corona", "manto-rey"],
    ["farol-belen", "alitas-angel", "gafas-estrella", "gorro-lana"],
    ["canasta-panes-peces", "chaleco-pescador", "red-pesca", "canasta-espalda", "gorra"],
    ["llave-pedro", "capa", "chaqueta", "mochila", "gafas-aviador", "antiparras", "panuelo-explorador"]
  ]
}'::jsonb)
on conflict (key) do update set value = excluded.value;

create table public.accessory_inventory (
  user_id uuid not null references auth.users (id) on delete cascade,
  accessory_id text not null,
  qty integer not null default 1 check (qty >= 0),
  got_at timestamptz not null default now(),
  primary key (user_id, accessory_id)
);
alter table public.accessory_inventory enable row level security;
revoke insert, update, delete on public.accessory_inventory from anon, authenticated;
create policy "accessory_inventory: ver el propio"
  on public.accessory_inventory for select to authenticated
  using (user_id = (select auth.uid()));

create table public.zone_claims (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  zone integer not null,
  claimed_at timestamptz not null default now(),
  primary key (user_id, slot, zone)
);
alter table public.zone_claims enable row level security;
revoke all on public.zone_claims from anon, authenticated;

-- Lo que ya tenían puesto los jugadores actuales queda como suyo.
insert into public.accessory_inventory (user_id, accessory_id)
select m.user_id, e.value
from public.mascots m, jsonb_each_text(coalesce(m.equipped_accessories, '{}'::jsonb)) e
on conflict do nothing;

-- Entrega lo libre y los premios de las zonas completadas que falten.
-- Devuelve {"new": [ids nuevos de esta vez], "items": {id: cantidad}}.
create or replace function public.claim_accessories()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb;
  my_slot text := public.save_slot();
  done integer;
  zone_count integer;
  z integer;
  item text;
  pool text[];
  extra text;
  got text[] := '{}';
begin
  if auth.uid() is null then
    return null;
  end if;
  select value into cfg from public.app_config where key = 'accessories';

  for item in select jsonb_array_elements_text(cfg -> 'free') loop
    insert into public.accessory_inventory (user_id, accessory_id)
    values (auth.uid(), item) on conflict do nothing;
    if found then got := got || item; end if;
  end loop;

  select coalesce(stops_done, 0) into done
  from public.map_progress where user_id = auth.uid() and slot = my_slot;
  done := coalesce(done, 0);
  zone_count := jsonb_array_length(cfg -> 'zones');
  select array_agg(x) into pool
  from (select jsonb_array_elements_text(zz) x from jsonb_array_elements(cfg -> 'zones') zz) s;

  for z in 1 .. zone_count loop
    exit when done < public.stops_through_zone(z);
    insert into public.zone_claims (user_id, slot, zone) values (auth.uid(), my_slot, z)
    on conflict do nothing;
    continue when not found;
    for item in select jsonb_array_elements_text(cfg -> 'zones' -> (z - 1)) loop
      insert into public.accessory_inventory as inv (user_id, accessory_id)
      values (auth.uid(), item)
      on conflict (user_id, accessory_id) do update set qty = inv.qty + 1;
      got := got || item;
    end loop;
    extra := pool[1 + floor(random() * array_length(pool, 1))::integer];
    insert into public.accessory_inventory as inv (user_id, accessory_id)
    values (auth.uid(), extra)
    on conflict (user_id, accessory_id) do update set qty = inv.qty + 1;
    got := got || extra;
  end loop;

  return jsonb_build_object(
    'new', to_jsonb(got),
    'items', coalesce((select jsonb_object_agg(accessory_id, qty)
                       from public.accessory_inventory
                       where user_id = auth.uid() and qty > 0), '{}'::jsonb)
  );
end;
$$;

revoke execute on function public.claim_accessories() from public, anon;
grant execute on function public.claim_accessories() to authenticated;

-- Solo se puede llevar puesto lo que se tiene.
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
  return new;
end;
$$;

revoke execute on function public.check_equipped_accessories() from public, anon, authenticated;

create trigger mascots_check_equipped
  before insert or update of equipped_accessories on public.mascots
  for each row execute function public.check_equipped_accessories();
