-- Cuántas paradas lleva hechas de cada mundo.
--
-- Con `zona_<id>` (terminado o no) cada mundo tenía un solo logro, y un solo
-- punto no dibuja ningún camino: los logros quedaban apilados uno debajo del
-- otro en vez de serpentear.
--
-- Con `paradas_<id>` cada mundo puede tener varios logros a lo largo de su
-- camino (la primera parada, la mitad, las que falten) y su medalla al
-- final. Sale de la cuenta global de paradas y de dónde empieza cada zona,
-- así que un mundo nuevo trae su contador solo.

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
         least(greatest((select n from hechas) - z.desde, 0), z.cuantas))
       from zonas z), '{}'::jsonb);
$$;
revoke execute on function public._logros_valores(uuid, text) from public, anon, authenticated;
