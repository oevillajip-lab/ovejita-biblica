-- Aventura de Génesis a Apocalipsis: 17 zonas en el orden de la Biblia
-- (se suman Jueces y Rut, Elías y Eliseo, Profetas, la Iglesia primitiva y
-- las Cartas y el Apocalipsis; Pablo ya tiene sus paradas).
--  * app_config.map: cuántas paradas tiene cada zona (zone_stops) y el id de
--    cada una (zone_ids), en el mismo orden que mapa.json.
--  * El servidor anota qué zonas terminó cada jugador. Al reordenar, lo ya
--    jugado queda hecho; el jugador sigue desde la primera zona que le falta
--    y, cuando llega a una que ya había jugado, se salta sola (sin cobrar
--    premios de nuevo). Las estrellas pasan a su lugar nuevo.

create table public.map_zonas_jugadas (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  zona text not null,
  jugada timestamptz not null default now(),
  primary key (user_id, slot, zona)
);
alter table public.map_zonas_jugadas enable row level security;
revoke all on public.map_zonas_jugadas from anon, authenticated;
grant select on public.map_zonas_jugadas to authenticated;
create policy "zonas jugadas: ver las propias" on public.map_zonas_jugadas
  for select to authenticated using (user_id = auth.uid());

-- Id de la zona n (1, 2…) según app_config.map.zone_ids.
create or replace function public._zona_id(n integer)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select value -> 'zone_ids' ->> (n - 1) from public.app_config where key = 'map';
$$;
revoke execute on function public._zona_id(integer) from public, anon, authenticated;

-- Salta las zonas que el jugador ya había terminado.
create or replace function public._zonas_saltar(p_user uuid, p_slot text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  total integer := (select jsonb_array_length(value -> 'zone_stops') from public.app_config where key = 'map');
  k integer;
begin
  select * into mp from public.map_progress where user_id = p_user and slot = p_slot for update;
  if not found then
    return;
  end if;
  loop
    -- La zona donde está la próxima parada.
    k := null;
    for z in 1..total loop
      if mp.stops_done < public.stops_through_zone(z) then
        k := z;
        exit;
      end if;
    end loop;
    exit when k is null
      or not exists (select 1 from public.map_zonas_jugadas j
                     where j.user_id = p_user and j.slot = p_slot and j.zona = public._zona_id(k));
    mp.stops_done := public.stops_through_zone(k);
    mp.zones_unlocked := greatest(mp.zones_unlocked, k);
  end loop;
  update public.map_progress set stops_done = mp.stops_done, zones_unlocked = mp.zones_unlocked,
    updated_at = now()
  where user_id = p_user and slot = p_slot;
end;
$$;
revoke execute on function public._zonas_saltar(uuid, text) from public, anon, authenticated;

-- Pasa el avance de todos al orden nuevo. p_ids/p_paradas: el orden viejo.
create or replace function public._aventura_reordenar(p_ids text[], p_paradas integer[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp record;
  nuevos text[] := (select array(select jsonb_array_elements_text(value -> 'zone_ids'))
                    from public.app_config where key = 'map');
  pnuevas integer[] := (select array(select (jsonb_array_elements_text(value -> 'zone_stops'))::integer)
                        from public.app_config where key = 'map');
  acum integer;
  completas integer;
  parcial_zona text;
  parcial integer;
  nuevo_hecho integer;
  prefijo integer;
  estrellas jsonb;
  inicio_viejo jsonb := '{}';
  inicio_nuevo jsonb := '{}';
  i integer;
  e record;
  zv text;
  lv integer;
begin
  acum := 0;
  for i in 1..cardinality(p_ids) loop
    inicio_viejo := inicio_viejo || jsonb_build_object(p_ids[i], acum);
    acum := acum + p_paradas[i];
  end loop;
  acum := 0;
  for i in 1..cardinality(nuevos) loop
    inicio_nuevo := inicio_nuevo || jsonb_build_object(nuevos[i], acum);
    acum := acum + pnuevas[i];
  end loop;

  for mp in select * from public.map_progress loop
    -- Zonas viejas terminadas y la que quedó a medias.
    acum := 0;
    completas := 0;
    parcial_zona := null;
    parcial := 0;
    for i in 1..cardinality(p_ids) loop
      if mp.stops_done >= acum + p_paradas[i] and p_paradas[i] > 0 then
        insert into public.map_zonas_jugadas (user_id, slot, zona) values (mp.user_id, mp.slot, p_ids[i])
        on conflict do nothing;
        completas := completas + 1;
      elsif parcial_zona is null and mp.stops_done > acum then
        parcial_zona := p_ids[i];
        parcial := mp.stops_done - acum;
      end if;
      acum := acum + p_paradas[i];
    end loop;
    -- Avance nuevo: las zonas seguidas que ya tiene, y lo de la parcial.
    nuevo_hecho := 0;
    prefijo := 0;
    for i in 1..cardinality(nuevos) loop
      if exists (select 1 from public.map_zonas_jugadas j
                 where j.user_id = mp.user_id and j.slot = mp.slot and j.zona = nuevos[i]) then
        nuevo_hecho := nuevo_hecho + pnuevas[i];
        prefijo := prefijo + 1;
      else
        if nuevos[i] = parcial_zona then
          nuevo_hecho := nuevo_hecho + parcial;
        end if;
        exit;
      end if;
    end loop;
    -- Estrellas: de su índice viejo al nuevo.
    estrellas := '{}';
    for e in select key, value from jsonb_each(mp.stars) loop
      zv := null;
      for i in 1..cardinality(p_ids) loop
        if e.key::integer >= (inicio_viejo ->> p_ids[i])::integer
           and e.key::integer < (inicio_viejo ->> p_ids[i])::integer + p_paradas[i] then
          zv := p_ids[i];
          lv := e.key::integer - (inicio_viejo ->> p_ids[i])::integer;
        end if;
      end loop;
      if zv is not null and inicio_nuevo ? zv then
        estrellas := estrellas || jsonb_build_object(((inicio_nuevo ->> zv)::integer + lv)::text, e.value);
      end if;
    end loop;
    update public.map_progress set
      stops_done = nuevo_hecho,
      stars = estrellas,
      -- La zona donde sigue queda abierta si ya había abierto la siguiente.
      zones_unlocked = least(cardinality(nuevos),
                             greatest(1, prefijo + case when mp.zones_unlocked > completas then 1 else 0 end)),
      updated_at = now()
    where user_id = mp.user_id and slot = mp.slot;
  end loop;
end;
$$;
revoke execute on function public._aventura_reordenar(text[], integer[]) from public, anon, authenticated;

update public.app_config
set value = value || jsonb_build_object(
  'zone_stops', '[6, 6, 6, 6, 7, 6, 5, 6, 5, 6, 6, 5, 6, 5, 6, 6, 6]'::jsonb,
  'zone_ids', '["eden", "diluvio", "abraham", "egipto", "sinai", "desierto", "jerico", "jueces", "david", "elias", "profetas", "belen", "galilea", "pascua", "iglesia", "pablo", "apocalipsis"]'::jsonb)
where key = 'map';

select public._aventura_reordenar(
  array['eden', 'diluvio', 'abraham', 'egipto', 'sinai', 'desierto', 'jerico', 'david', 'belen', 'galilea', 'pascua'],
  array[6, 6, 6, 6, 7, 6, 5, 5, 5, 6, 5]);

-- ---------------------------------------------------------------------------
-- Al terminar una zona se anota y se saltan las ya jugadas.
create or replace function public._complete_stop(p_play_id bigint, p_finished timestamptz, stop_index integer,
                                      earned_stars integer, p_en_linea boolean default true)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  my_slot text := public.save_slot();
  stars_now integer := least(greatest(coalesce(earned_stars, 0), 0), 3);
  day date := public.game_day();
  first_time boolean;
  is_final boolean := false;
  zone_end integer;
  zona_n integer;
  r_steps integer := 0;
  r_food integer := 0;
  r_coins integer := 0;
  replays integer;
  mult numeric := 1;
  totals jsonb;
begin
  insert into public.map_progress (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot for update;

  if stop_index is null or stop_index < 0 or stop_index > mp.stops_done
     or stop_index >= public.stops_through_zone(mp.zones_unlocked) then
    return jsonb_build_object('ok', false, 'reason', 'locked', 'stops_done', mp.stops_done);
  end if;

  update public.plays set finished_at = p_finished, premio_dia = day where id = p_play_id;

  -- ¿Es la última parada de su zona?
  for z in 1..30 loop
    zone_end := public.stops_through_zone(z);
    if stop_index < zone_end then
      is_final := stop_index = zone_end - 1;
      zona_n := z;
      exit;
    end if;
  end loop;

  first_time := stop_index = mp.stops_done;
  replays := case when mp.replays_day = day then mp.replays_today else 0 end;

  if first_time and stars_now >= 1 then
    if is_final then
      r_steps := public._eco('{paradas,final_pasos}', 40)::integer
                 + public._eco('{paradas,final_pasos_estrella}', 10)::integer * stars_now;
      r_food := public._eco('{paradas,final_espigas}', 3)::integer;
      r_coins := public._eco('{paradas,final_talentos}', 3)::integer
                 + case when stars_now >= 3 then public._eco('{paradas,final_talentos_3}', 2)::integer else 0 end;
    else
      r_steps := public._eco('{paradas,pasos}', 20)::integer
                 + public._eco('{paradas,pasos_estrella}', 5)::integer * stars_now;
      r_food := public._eco('{paradas,espigas}', 1)::integer;
      r_coins := public._eco('{paradas,talentos}', 1)::integer
                 + case when stars_now >= 3 then public._eco('{paradas,talentos_3}', 1)::integer else 0 end;
    end if;
  elsif not first_time and replays < public._eco('{paradas,repeticiones_dia}', 10) then
    r_steps := public._eco('{paradas,pasos_repeticion}', 2)::integer;
    replays := replays + 1;
  end if;

  update public.map_progress set
    stops_done = case when first_time and stars_now >= 1 then stops_done + 1 else stops_done end,
    stars = jsonb_set(stars, array[stop_index::text],
                      to_jsonb(greatest(coalesce((stars ->> stop_index::text)::integer, 0), stars_now))),
    replays_today = replays,
    replays_day = day,
    updated_at = now()
  where user_id = auth.uid() and slot = my_slot
  returning * into mp;

  -- Zona terminada: queda anotada y, si las que siguen ya las había jugado
  -- (antes de que se reordenara el mapa), se saltan solas.
  if first_time and stars_now >= 1 and is_final then
    insert into public.map_zonas_jugadas (user_id, slot, zona)
      select auth.uid(), my_slot, public._zona_id(zona_n) where public._zona_id(zona_n) is not null
    on conflict do nothing;
    perform public._zonas_saltar(auth.uid(), my_slot);
    select * into mp from public.map_progress where user_id = auth.uid() and slot = my_slot;
  end if;

  -- El multiplicador de la aventura vale con conexión.
  if p_en_linea then
    mult := public._evento_mult('aventura');
  end if;
  r_steps := round(r_steps * mult);
  r_food := round(r_food * mult);
  r_coins := round(r_coins * mult);

  totals := public.give_rewards(r_steps, r_food, r_coins);
  if first_time and stars_now >= 1 then
    perform public.bump_missions('stop', 1);
  end if;

  return jsonb_build_object(
    'ok', true,
    'first_time', first_time and stars_now >= 1,
    'final', is_final,
    'stops_done', mp.stops_done,
    'zones_unlocked', mp.zones_unlocked,
    'stars', mp.stars,
    'steps_awarded', r_steps,
    'espigas_awarded', r_food,
    'talentos_awarded', r_coins,
    'multiplicador', mult
  ) || totals;
end;
$$;
revoke execute on function public._complete_stop(bigint, timestamptz, integer, integer, boolean)
  from public, anon, authenticated;
