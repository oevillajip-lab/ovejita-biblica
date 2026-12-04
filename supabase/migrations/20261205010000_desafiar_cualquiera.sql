-- Desafiar a cualquiera de tu mismo grupo de edad (no solo a amigos y
-- compañeros de rebaño). Niños con niños y mayores con mayores, siempre.
-- Se apaga con desafios.desafiar_cualquiera = false. Los límites de siempre
-- siguen: uno por día con la misma persona, espera si te rechaza, cola.

update public.app_config set value = value || '{"desafiar_cualquiera": true}'::jsonb
where key = 'desafios' and not (value ? 'desafiar_cualquiera');

-- Un jugador para desafiar en un juego (amigo o no), con el estado de la
-- pareja. Vacío si no se puede desafiar (otra edad, o desconocido con la
-- opción apagada y sin revancha pendiente).
create or replace function public.desafio_jugador(p_juego text, p_pid uuid)
returns table (pid uuid, name text, character_id text, avatar_color text, perlas integer,
               estado text, libre_desde timestamptz, revancha_de bigint, revancha_juego text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null or p_pid is null or p_pid = me or not public._mismo_grupo(me, p_pid) then
    return;
  end if;
  perform public._desafio_barrer(me);
  return query
  select pr.user_id,
    left(coalesce(nullif(trim(pr.display_name), ''), m.name, 'Jugador'), 24),
    coalesce(m.character_id, 'ovejita'),
    pr.avatar_color,
    coalesce(pe.ganadas, 0),
    case when pr.age_group = 'kids_3_6' and not public._desafio_es_mini(p_juego) then 'no_juega'
         else x.estado end,
    x.libre_desde,
    x.revancha_de,
    x.revancha_juego
  from public.profiles pr
  cross join lateral public._desafio_pareja(me, pr.user_id) x
  left join public.mascots m on m.user_id = pr.user_id
  left join public.perlas pe on pe.user_id = pr.user_id and pe.grupo = public._grupo_edad(pr.user_id)
  where pr.user_id = p_pid
    and (public.are_friends(me, p_pid) or public._mismo_rebano(me, p_pid)
         or coalesce((public._desafio_cfg() ->> 'desafiar_cualquiera')::boolean, false)
         or coalesce(x.estado = 'jugaron' and x.revancha_juego = p_juego, false));
end;
$$;
revoke execute on function public.desafio_jugador(text, uuid) from public, anon;
grant execute on function public.desafio_jugador(text, uuid) to authenticated;

create or replace function public.desafio_crear(p_rival uuid, p_juego text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  cfg jsonb := public._desafio_cfg();
  amigo record;
  revancha bigint;
  r jsonb;
  sancion timestamptz := public._sancion_hasta(auth.uid());
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  if sancion is not null then
    return jsonb_build_object('ok', false, 'reason', 'sancionado', 'libre_desde', sancion);
  end if;
  -- De 3 a 6 años: solo minijuegos (las preguntas piden leer).
  if not public._desafio_es_mini(p_juego)
     and (select age_group from public.profiles where user_id = me) = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  -- Otra edad, o desconocido sin permiso: no se puede.
  select * into amigo from public.desafio_jugador(p_juego, p_rival);
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_friends');
  end if;
  if amigo.estado = 'no_juega' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  elsif amigo.estado = 'pendiente' then
    return jsonb_build_object('ok', false, 'reason', 'open');
  elsif amigo.estado = 'jugaron' and amigo.revancha_juego = p_juego then
    revancha := amigo.revancha_de;
  elsif amigo.estado in ('jugaron', 'rechazo') then
    return jsonb_build_object('ok', false, 'reason', amigo.estado, 'libre_desde', amigo.libre_desde,
                              'revancha_juego', amigo.revancha_juego);
  end if;
  if (select count(*) from public.desafios d
      where d.retador = me and d.estado in ('retador', 'esperando', 'rival'))
     >= coalesce((cfg ->> 'cola_max')::integer, 3) then
    return jsonb_build_object('ok', false, 'reason', 'queue_full');
  end if;

  r := public._desafio_nuevo(me, p_rival, p_juego);
  if revancha is not null and (r ->> 'ok')::boolean then
    update public.desafios set revancha_de = revancha where id = (r ->> 'id')::bigint;
    r := r || jsonb_build_object('revancha', true);
  end if;
  return r;
end;
$$;
