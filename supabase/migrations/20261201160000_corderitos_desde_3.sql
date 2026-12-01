-- Los de 3 a 6 años entran en la Liga de Corderitos con los desafíos de
-- minijuegos (El laberinto, Memoria, Bloques y La honda), que no piden leer.
-- Trivia y ¡A girar! siguen siendo desde 7 años.

create or replace function public.desafio_amigos(p_juego text)
returns table (
  pid uuid,
  name text,
  character_id text,
  avatar_color text,
  perlas integer,
  estado text,
  libre_desde timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  cfg jsonb := public._desafio_cfg();
begin
  if me is null then
    return;
  end if;
  perform public._desafio_barrer(me);
  return query
  with amigos as (
    select case when f.requester = me then f.addressee else f.requester end as uid
    from public.friendships f
    where f.status = 'accepted' and (f.requester = me or f.addressee = me)
  ),
  ultimo as (
    select a.uid,
      (select d.creado from public.desafios d
        where ((d.retador = me and d.rival = a.uid) or (d.retador = a.uid and d.rival = me))
          and d.estado <> 'rechazado' and d.estado <> 'anulado'
        order by d.creado desc limit 1) as jugado,
      (select d.terminado from public.desafios d
        where d.retador = me and d.rival = a.uid and d.estado = 'rechazado'
        order by d.terminado desc limit 1) as rechazo,
      exists (select 1 from public.desafios d
        where ((d.retador = me and d.rival = a.uid) or (d.retador = a.uid and d.rival = me))
          and d.estado in ('retador', 'esperando', 'rival')) as abierto
    from amigos a
  )
  select p.user_id,
    left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
    coalesce(m.character_id, 'ovejita'),
    p.avatar_color,
    coalesce(pe.ganadas, 0),
    case
      when p.age_group = 'kids_3_6' and not public._desafio_es_mini(p_juego) then 'no_juega'
      when u.abierto then 'pendiente'
      when u.rechazo is not null
        and u.rechazo + make_interval(hours => coalesce((cfg ->> 'rechazo_horas')::integer, 6)) > now()
        and (u.jugado is null or u.jugado < u.rechazo) then 'rechazo'
      when u.jugado is not null
        and u.jugado + make_interval(hours => coalesce((cfg ->> 'mismo_amigo_horas')::integer, 24)) > now() then 'jugaron'
      else 'libre'
    end,
    case
      when u.rechazo is not null
        and u.rechazo + make_interval(hours => coalesce((cfg ->> 'rechazo_horas')::integer, 6)) > now()
        and (u.jugado is null or u.jugado < u.rechazo)
        then u.rechazo + make_interval(hours => coalesce((cfg ->> 'rechazo_horas')::integer, 6))
      when u.jugado is not null
        and u.jugado + make_interval(hours => coalesce((cfg ->> 'mismo_amigo_horas')::integer, 24)) > now()
        then u.jugado + make_interval(hours => coalesce((cfg ->> 'mismo_amigo_horas')::integer, 24))
    end
  from ultimo u
  join public.profiles p on p.user_id = u.uid
  left join public.mascots m on m.user_id = u.uid
  left join public.perlas pe on pe.user_id = u.uid and pe.grupo = public._grupo_edad(u.uid)
  where public._mismo_grupo(me, u.uid)
  order by 2;
end;
$$;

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
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  -- De 3 a 6 años: solo minijuegos (las preguntas piden leer).
  if not public._desafio_es_mini(p_juego)
     and (select age_group from public.profiles where user_id = me) = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  if not public.are_friends(me, p_rival) or not public._mismo_grupo(me, p_rival) then
    return jsonb_build_object('ok', false, 'reason', 'not_friends');
  end if;
  select * into amigo from public.desafio_amigos(p_juego) x where x.pid = p_rival;
  if amigo.estado = 'no_juega' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  elsif amigo.estado = 'pendiente' then
    return jsonb_build_object('ok', false, 'reason', 'open');
  elsif amigo.estado in ('jugaron', 'rechazo') then
    return jsonb_build_object('ok', false, 'reason', amigo.estado, 'libre_desde', amigo.libre_desde);
  end if;
  if (select count(*) from public.desafios d
      where d.retador = me and d.estado in ('retador', 'esperando', 'rival'))
     >= coalesce((cfg ->> 'cola_max')::integer, 3) then
    return jsonb_build_object('ok', false, 'reason', 'queue_full');
  end if;

  return public._desafio_nuevo(me, p_rival, p_juego);
end;
$$;

create or replace function public.desafio_azar(p_juego text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  cfg jsonb := public._desafio_cfg();
  mias integer;
  elegido uuid;
  r jsonb;
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  perform public._desafio_barrer(me);
  if not public._desafio_es_mini(p_juego)
     and (select age_group from public.profiles where user_id = me) = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  select coalesce((select ganadas from public.perlas
                   where user_id = me and grupo = public._grupo_edad(me)), 0) into mias;
  select p.user_id into elegido
  from public.profiles p
  left join public.presence pr on pr.user_id = p.user_id
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id <> me
    and (p.age_group <> 'kids_3_6' or public._desafio_es_mini(p_juego))
    and public._mismo_grupo(me, p.user_id)
    and coalesce(pr.last_seen, p.updated_at) > now() - interval '30 days'
    and not exists (
      select 1 from public.desafios d
      where ((d.retador = me and d.rival = p.user_id) or (d.retador = p.user_id and d.rival = me))
        and (d.estado in ('retador', 'esperando', 'rival')
             or (d.estado not in ('rechazado', 'anulado')
                 and d.creado > now() - make_interval(hours => coalesce((cfg ->> 'mismo_amigo_horas')::integer, 24)))
             or (d.estado = 'rechazado' and d.retador = me
                 and d.terminado > now() - make_interval(hours => coalesce((cfg ->> 'rechazo_horas')::integer, 6)))))
  order by abs(coalesce(pe.ganadas, 0) - mias) + random() * 6
  limit 1;
  if elegido is null then
    return jsonb_build_object('ok', false, 'reason', 'no_rivals');
  end if;
  r := public._desafio_nuevo(me, elegido, p_juego);
  if r ->> 'ok' = 'true' then
    r := r || jsonb_build_object('rival_nombre', public._desafio_nombre(elegido));
  end if;
  return r;
end;
$$;
