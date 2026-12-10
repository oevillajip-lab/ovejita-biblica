-- Lo que se junta en los juegos de la parada paga de verdad: las espigas y
-- los talentos que la ovejita agarra (carrera, gusanito...) se suman al
-- terminar la parada, con tope por parada que se cambia sin compilar
-- (economia.paradas.recoleccion: espigas_max, talentos_max). Talentos, pocos
-- y solo la primera vez que se hace la parada. Sin conexión vale igual (la
-- parada llega con sus pruebas a sync_offline).

update public.app_config
  set value = jsonb_set(value, '{paradas,recoleccion}', '{"espigas_max": 3, "talentos_max": 1}'::jsonb)
  where key = 'economia' and value ? 'paradas' and not (value -> 'paradas' ? 'recoleccion');

create or replace function public._complete_stop(p_play_id bigint, p_finished timestamptz, stop_index integer,
                                      earned_stars integer, p_en_linea boolean default true,
                                      p_pruebas jsonb default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  my_slot text := public.save_slot();
  nota integer := public._parada_nota(p_pruebas);
  stars_now integer;
  day date := public.game_day();
  first_time boolean;
  is_final boolean := false;
  zone_end integer;
  zona_n integer;
  r_steps integer := 0;
  r_food integer := 0;
  r_coins integer := 0;
  replays integer;
  -- Lo que se juntó en las pruebas (espigas y talentos), con tope.
  cuenta boolean := false;
  j_esp integer := 0;
  j_tal integer := 0;
  mult numeric := 1;
  totals jsonb;
begin
  -- Con detalle manda el servidor; sin detalle (app vieja) vale lo que mandó.
  stars_now := least(greatest(coalesce(nota, earned_stars, 0), 0), 3);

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

  -- Primera vez ya no es «cae justo en el contador», sino que esa parada
  -- (por nombre de mundo) no estaba hecha todavía.
  first_time := not public._parada_hecha(auth.uid(), my_slot, stop_index);

  -- Se anota solo si aprobó: jugando mal no se avanza en el mapa.
  if stars_now >= 1 then
    perform public._parada_anotar(auth.uid(), my_slot, stop_index, stars_now);
  end if;
  replays := case when mp.replays_day = day then mp.replays_today else 0 end;

  if first_time and stars_now >= 1 then
    cuenta := true;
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
    cuenta := stars_now >= 1;
  end if;

  update public.map_progress set
    replays_today = replays,
    replays_day = day
  where user_id = auth.uid() and slot = my_slot;

  -- stops_done y stars salen de las paradas hechas, no de un contador.
  mp := public._avance_recalcular(auth.uid(), my_slot);

  -- Zona terminada: queda anotada y, si las que siguen ya las había jugado
  -- (antes de que se reordenara el mapa), se saltan solas.
  if first_time and stars_now >= 1 and is_final then
    insert into public.map_zonas_jugadas (user_id, slot, zona)
      select auth.uid(), my_slot, public._zona_id(zona_n) where public._zona_id(zona_n) is not null
    on conflict do nothing;
    -- No hace falta saltar zonas a mano: el recálculo ya pone el avance en
    -- la primera parada que falta, salteando los mundos completos.
    mp := public._avance_recalcular(auth.uid(), my_slot);
  end if;

  -- Lo juntado en los juegos de la parada (las espigas y talentos que se
  -- agarran corriendo o atrapando): cuenta si la parada pagó (primera vez o
  -- repetición del día), con tope por parada (economia.paradas.recoleccion).
  -- Talentos, pocos y solo la primera vez.
  if cuenta and jsonb_typeof(p_pruebas) = 'array' then
    select coalesce(sum(least(greatest(coalesce((p ->> 'esp')::integer, 0), 0), 100)), 0),
           coalesce(sum(least(greatest(coalesce((p ->> 'tal')::integer, 0), 0), 100)), 0)
      into j_esp, j_tal
    from jsonb_array_elements(p_pruebas) p;
    j_esp := least(j_esp, public._eco('{paradas,recoleccion,espigas_max}', 3)::integer);
    j_tal := case when first_time
                  then least(j_tal, public._eco('{paradas,recoleccion,talentos_max}', 1)::integer)
                  else 0 end;
    r_food := r_food + j_esp;
    r_coins := r_coins + j_tal;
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
    perform public.bump_missions('zona_' || coalesce(public._zona_id(zona_n), '?'), 1);
  end if;
  perform public._logros_revisar(auth.uid(), my_slot);

  return jsonb_build_object(
    'ok', true,
    'stars', stars_now,
    'stops_done', mp.stops_done,
    'zones_unlocked', mp.zones_unlocked,
    'first_time', first_time,
    'is_final', is_final,
    'pasos_awarded', r_steps,
    'espigas_awarded', r_food,
    'juntado_espigas', j_esp,
    'juntado_talentos', j_tal,
    'talentos_awarded', r_coins,
    'multiplicador', mult
  ) || totals;
end;
$$;
