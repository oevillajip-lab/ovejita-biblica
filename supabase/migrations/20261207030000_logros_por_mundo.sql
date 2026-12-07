-- Un logro por mundo, con su medalla.
--
-- Los logros de hasta ahora son contadores globales: cuántas zonas, cuántas
-- preguntas, cuántos amigos. Ninguno mira un mundo en particular, así que no
-- había forma de dar «la medalla del Edén».
--
-- Se agrega un contador por cada mundo terminado: `zona_eden`, `zona_caida`
-- y así. Vale 1 cuando esa zona está dada por terminada y 0 mientras no.
-- Con eso, un logro de contenido puede pedir `zona_eden` y entregar su
-- medalla, sin tocar más el servidor cuando se agreguen mundos nuevos: el
-- contador sale solo de la lista de zonas de app_config.

create or replace function public._logros_valores(p_user uuid, p_slot text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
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
  -- Un contador por mundo: 1 si ya lo terminó, 0 si todavía no.
  || coalesce(
       (select jsonb_object_agg(
                 'zona_' || z.id,
                 case when exists (select 1 from public.map_zonas_jugadas j
                                    where j.user_id = p_user and j.slot = p_slot
                                      and j.zona = z.id) then 1 else 0 end)
          from (select jsonb_array_elements_text(value -> 'zone_ids') as id
                  from public.app_config where key = 'map') z),
       '{}'::jsonb);
$$;
revoke execute on function public._logros_valores(uuid, text) from public, anon, authenticated;
