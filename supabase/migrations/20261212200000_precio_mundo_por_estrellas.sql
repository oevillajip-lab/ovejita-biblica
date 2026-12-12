-- El mundo siguiente cuesta según las estrellas del mundo terminado:
--   gratis_pct o más de las estrellas posibles → gratis;
--   más de medio_pct                           → precio_medio talentos;
--   si no                                       → precio_alto talentos.
-- Los números viven en app_config.map.precio_estrellas; la app solo muestra
-- lo que devuelve precio_mundo().

update public.app_config
   set value = value || jsonb_build_object('precio_estrellas', jsonb_build_object(
         'gratis_pct', 90, 'medio_pct', 50, 'precio_medio', 5, 'precio_alto', 10))
 where key = 'map' and not value ? 'precio_estrellas';

-- Precio del mundo siguiente para un avance: el mundo terminado es el último
-- abierto (zones_unlocked).
create or replace function public._precio_mundo(mp public.map_progress)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cfg jsonb;
  desde integer := public.stops_through_zone(mp.zones_unlocked - 1);
  hasta integer := public.stops_through_zone(mp.zones_unlocked);
  ganadas integer;
  posibles integer;
  pct numeric;
  costo integer;
begin
  select value -> 'precio_estrellas' into cfg from public.app_config where key = 'map';
  posibles := greatest(hasta - desde, 0) * 3;
  select coalesce(sum(least(greatest((mp.stars ->> i::text)::integer, 0), 3)), 0)::integer
    into ganadas
    from generate_series(desde, hasta - 1) as i;
  pct := case when posibles > 0 then ganadas * 100.0 / posibles else 0 end;
  costo := case
    when pct >= (cfg ->> 'gratis_pct')::numeric then 0
    when pct > (cfg ->> 'medio_pct')::numeric then (cfg ->> 'precio_medio')::integer
    else (cfg ->> 'precio_alto')::integer
  end;
  return jsonb_build_object('cost', costo, 'estrellas', ganadas, 'posibles', posibles);
end;
$$;
revoke execute on function public._precio_mundo(public.map_progress) from public, anon, authenticated;

-- Para el cartel de la app: cuánto cuesta abrir el mundo siguiente.
create or replace function public.precio_mundo()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = public.save_slot();
  if mp is null then
    mp.zones_unlocked := 1;
    mp.stars := '{}'::jsonb;
  end if;
  -- La tabla va junto, para que el cartel la dibuje sin números escritos
  -- en la app.
  return jsonb_build_object('ok', true,
           'tabla', (select value -> 'precio_estrellas' from public.app_config where key = 'map'))
         || public._precio_mundo(mp);
end;
$$;
revoke execute on function public.precio_mundo() from public, anon;
grant execute on function public.precio_mundo() to authenticated;

create or replace function public.unlock_zone()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  w public.wallets;
  my_slot text := public.save_slot();
  precio jsonb;
  cost integer;
  zones integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select jsonb_array_length(value -> 'zone_stops') into zones
  from public.app_config where key = 'map';

  insert into public.map_progress (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot for update;

  if mp.zones_unlocked >= zones then
    return jsonb_build_object('ok', false, 'reason', 'all_open');
  end if;
  if mp.stops_done < public.stops_through_zone(mp.zones_unlocked) then
    return jsonb_build_object('ok', false, 'reason', 'zone_not_done');
  end if;

  precio := public._precio_mundo(mp);
  cost := (precio ->> 'cost')::integer;
  w := public.my_wallet();
  if w.talentos < cost then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'talentos', w.talentos) || precio;
  end if;

  update public.wallets set talentos = talentos - cost where user_id = w.user_id and slot = w.slot returning * into w;
  update public.map_progress set zones_unlocked = zones_unlocked + 1, updated_at = now()
  where user_id = auth.uid() and slot = my_slot
  returning * into mp;

  return jsonb_build_object('ok', true, 'zones_unlocked', mp.zones_unlocked, 'talentos', w.talentos) || precio;
end;
$$;
revoke execute on function public.unlock_zone() from public, anon;
grant execute on function public.unlock_zone() to authenticated;

-- Memoria: 1,5 s de vistazo, 1 o 2 mezclas a la vista y 1,3 s la posición final.
update public.games
   set config = jsonb_set(jsonb_set(jsonb_set(config, '{web,vistazo_seg}', '1.5'),
                 '{web,mezclas_max}', '2'), '{web,final_seg}', '1.3')
 where id = 'memoria' and config ? 'web';
