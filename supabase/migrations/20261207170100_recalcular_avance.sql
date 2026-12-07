-- map_progress pasa a ser una copia calculada de map_paradas_hechas.
--
-- Con el avance guardado por nombre, el número de parada deja de ser la
-- verdad y se vuelve algo que se calcula del orden de mundos de hoy:
--
--   stops_done     = la primera parada que falta. Si se inserta un mundo en
--                    el medio, el jugador vuelve ahí; al terminarlo, salta
--                    sola a la siguiente que falte, salteando las hechas.
--   zones_unlocked = la marca más alta: nunca baja, así no se le cierra un
--                    mundo al que ya llegó.
--   stars          = todas las paradas hechas, con el número de hoy, para
--                    que el mapa siga mostrando su historia completa.
--
-- Así todo lo que ya lee map_progress sigue funcionando sin cambios, y la
-- app no necesita compilarse.

-- El orden de mundos de hoy, con dónde arranca cada uno.
create or replace function public._orden_mundos()
returns table (nro integer, zona text, paradas integer, desde integer)
language sql
stable
security definer
set search_path = ''
as $$
  with ids as (
    select t.value as zona, t.ordinality::integer as nro
      from public.app_config c,
           jsonb_array_elements_text(c.value -> 'zone_ids') with ordinality as t(value, ordinality)
     where c.key = 'map'
  ), cuantas as (
    select t.value::integer as paradas, t.ordinality::integer as nro
      from public.app_config c,
           jsonb_array_elements_text(c.value -> 'zone_stops') with ordinality as t(value, ordinality)
     where c.key = 'map'
  ), junto as (
    select i.nro, i.zona, c.paradas from ids i join cuantas c on c.nro = i.nro
  )
  select nro, zona, paradas,
         coalesce(sum(paradas) over (order by nro
           rows between unbounded preceding and 1 preceding), 0)::integer
  from junto;
$$;

comment on function public._orden_mundos() is
  'Orden de mundos de hoy: número, nombre, cuántas paradas y desde dónde.';

revoke execute on function public._orden_mundos()
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
create or replace function public._avance_recalcular(p_user uuid, p_slot text)
returns public.map_progress
language plpgsql
security definer
set search_path = ''
as $$
declare
  mp public.map_progress;
  falta integer;
  mundo_falta integer;
  mundo_hecho integer;
  total integer;
begin
  select coalesce(sum(paradas), 0)::integer into total from public._orden_mundos();

  -- La primera parada que no está hecha, en el orden de hoy.
  select o.desde + n.i, o.nro into falta, mundo_falta
    from public._orden_mundos() o
    cross join lateral generate_series(0, o.paradas - 1) as n(i)
   where not exists (
     select 1 from public.map_paradas_hechas h
      where h.user_id = p_user and h.slot = p_slot
        and h.zona = o.zona and h.parada = n.i)
     -- Un mundo marcado como jugado cuenta completo aunque no tenga sus
     -- paradas anotadas una por una: así sigue valiendo lo que se jugó
     -- fuera de orden (los mundos abiertos con Talentos).
     and not exists (
       select 1 from public.map_zonas_jugadas j
        where j.user_id = p_user and j.slot = p_slot and j.zona = o.zona)
   order by o.desde + n.i
   limit 1;

  -- Sin huecos: terminó todo lo que hay.
  if falta is null then
    falta := total;
    select max(nro) into mundo_falta from public._orden_mundos();
  end if;

  insert into public.map_progress (user_id, slot) values (p_user, p_slot)
  on conflict do nothing;

  -- El último mundo que tiene completo. No se sube más allá: abrir el
  -- siguiente se paga con Talentos, y subirlo acá sería regalarlo.
  select coalesce(max(o.nro), 0) into mundo_hecho
    from public._orden_mundos() o
   where not exists (
     select 1 from generate_series(0, o.paradas - 1) as n(i)
      where not exists (
        select 1 from public.map_paradas_hechas h
         where h.user_id = p_user and h.slot = p_slot
           and h.zona = o.zona and h.parada = n.i)
        and not exists (
          select 1 from public.map_zonas_jugadas j
           where j.user_id = p_user and j.slot = p_slot and j.zona = o.zona));

  update public.map_progress set
    stops_done = falta,
    -- Nunca baja: al que ya llegó a un mundo no se le cierra.
    zones_unlocked = greatest(coalesce(zones_unlocked, 1), mundo_hecho, 1),
    -- Las estrellas, con el número que le toca a cada parada hoy. Lo
    -- reconstruido de antes no sabe cuántas fueron: cuenta como 1, la
    -- mínima para aprobar, para no regalar nada.
    stars = coalesce((
      select jsonb_object_agg((o.desde + h.parada)::text,
                              coalesce(h.estrellas, 1))
        from public.map_paradas_hechas h
        join public._orden_mundos() o on o.zona = h.zona
       where h.user_id = p_user and h.slot = p_slot
         and h.parada < o.paradas), '{}'::jsonb),
    updated_at = now()
  where user_id = p_user and slot = p_slot
  returning * into mp;

  return mp;
end;
$$;

comment on function public._avance_recalcular(uuid, text) is
  'Rearma map_progress desde map_paradas_hechas con el orden de mundos de hoy.';

revoke execute on function public._avance_recalcular(uuid, text)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- ¿Ya tenía hecha esa parada? Por nombre, así insertar un mundo no cambia
-- la respuesta.
create or replace function public._parada_hecha(
  p_user uuid, p_slot text, p_indice integer
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public._orden_mundos() o
      join public.map_paradas_hechas h
        on h.zona = o.zona and h.parada = p_indice - o.desde
     where h.user_id = p_user and h.slot = p_slot
       and p_indice >= o.desde and p_indice < o.desde + o.paradas);
$$;

revoke execute on function public._parada_hecha(uuid, text, integer)
  from public, anon, authenticated;

-- Anotar una parada hecha, por nombre. Devuelve true si es la primera vez.
create or replace function public._parada_anotar(
  p_user uuid, p_slot text, p_indice integer, p_estrellas integer
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  z record;
  nueva boolean;
begin
  select o.zona, p_indice - o.desde as parada into z
    from public._orden_mundos() o
   where p_indice >= o.desde and p_indice < o.desde + o.paradas;
  if not found then
    return false;
  end if;

  nueva := not exists (
    select 1 from public.map_paradas_hechas h
     where h.user_id = p_user and h.slot = p_slot
       and h.zona = z.zona and h.parada = z.parada);

  insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas)
  values (p_user, p_slot, z.zona, z.parada,
          least(greatest(p_estrellas, 1), 3))
  on conflict (user_id, slot, zona, parada) do update
    -- Repetir una parada no baja lo que ya había logrado.
    set estrellas = greatest(
      coalesce(public.map_paradas_hechas.estrellas, 1), excluded.estrellas);

  return nueva;
end;
$$;

-- ---------------------------------------------------------------------------
-- _complete_stop deja de llevar un contador: anota la parada por nombre y
-- recalcula. Lo demás (premios, misiones, logros) queda igual.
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
    'talentos_awarded', r_coins,
    'multiplicador', mult
  ) || totals;
end;
$$;
-- ---------------------------------------------------------------------------
-- Las paradas por mundo se cuentan por nombre, no por posición.
--
-- Antes salía de restar el contador global al arranque del mundo, así que
-- insertar un mundo movía la cuenta de todos los de atrás. Ahora se cuentan
-- las filas de ese mundo, que es lo que son.
create or replace function public._paradas_de_mundo(
  p_user uuid, p_slot text, p_zona text
)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from public.map_paradas_hechas h
  join public._orden_mundos() o on o.zona = h.zona
  where h.user_id = p_user and h.slot = p_slot
    and h.zona = p_zona and h.parada < o.paradas;
$$;

revoke execute on function public._paradas_de_mundo(uuid, text, text)
  from public, anon, authenticated;

create or replace function public._logros_valores(p_user uuid, p_slot text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with hechas as (
    select coalesce((select stops_done from public.map_progress
                      where user_id = p_user and slot = p_slot), 0) as n
  ),
  -- Las dos listas de app_config, emparejadas por su posición.
  lista as (
    select zi.id, zi.nro, zs.paradas
      from (select t.value as id, t.ordinality as nro
              from public.app_config c,
                   jsonb_array_elements_text(c.value -> 'zone_ids')
                     with ordinality as t(value, ordinality)
             where c.key = 'map') zi
      join (select t.value::integer as paradas, t.ordinality as nro
              from public.app_config c,
                   jsonb_array_elements_text(c.value -> 'zone_stops')
                     with ordinality as t(value, ordinality)
             where c.key = 'map') zs on zs.nro = zi.nro
  ),
  zonas as (
    -- `desde` es cuántas paradas hay antes de esta zona en todo el mapa.
    select id, nro, paradas as cuantas,
           coalesce(sum(paradas) over (order by nro
             rows between unbounded preceding and 1 preceding), 0) as desde
      from lista
  )
  select jsonb_build_object(
    'zonas', (select count(*) from public.zone_claims where user_id = p_user and slot = p_slot),
    'historias', (select count(*) from public.historias_vistas where user_id = p_user and slot = p_slot),
    'capitulos', (select count(*) from public.bible_chapters_read where user_id = p_user and slot = p_slot),
    'correctas', coalesce((select correct from public.trivia_stats where user_id = p_user and slot = p_slot), 0),
    'racha', coalesce((select best_streak from public.trivia_stats where user_id = p_user and slot = p_slot), 0),
    'pasos', coalesce((select steps from public.player_progress where user_id = p_user and slot = p_slot), 0),
    'desafios_ganados', (select count(*) from public.desafios where ganador = p_user),
    'revanchas_ganadas', (select count(*) from public.desafios where ganador = p_user and revancha_de is not null),
    'accesorios', (select count(*) from public.accessory_inventory i
                   join public.accessory_catalog c on c.id = i.accessory_id
                   where i.user_id = p_user and i.qty > 0 and c.lugar <> 'estante'),
    'estantes', (select count(*) from public.accessory_inventory i
                 join public.accessory_catalog c on c.id = i.accessory_id
                 where i.user_id = p_user and i.qty > 0 and c.lugar = 'estante'),
    'amigos', (select count(*) from public.friendships
               where status = 'accepted' and p_user in (requester, addressee)),
    'intercambios', (select count(*) from public.intercambios
                     where estado = 'hecho' and p_user in (de, para)),
    'rebano', (select count(*) from public.rebano_miembros where user_id = p_user)
  )
  -- Terminado o no, para la medalla del mundo.
  || coalesce((select jsonb_object_agg(
         'zona_' || z.id,
         case when exists (select 1 from public.map_zonas_jugadas j
                            where j.user_id = p_user and j.slot = p_slot
                              and j.zona = z.id) then 1 else 0 end)
       from zonas z), '{}'::jsonb)
  -- Y cuántas paradas de ese mundo lleva hechas, para los logros del camino.
  || coalesce((select jsonb_object_agg(
         'paradas_' || z.id,
         public._paradas_de_mundo(p_user, p_slot, z.id))
       from zonas z), '{}'::jsonb);
$$;
revoke execute on function public._logros_valores(uuid, text)
  from public, anon, authenticated;

revoke execute on function public._parada_anotar(uuid, text, integer, integer)
  from public, anon, authenticated;
