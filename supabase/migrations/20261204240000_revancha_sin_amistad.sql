-- Revancha también con quien te desafió al azar (no son amigos ni del mismo
-- rebaño): mientras dure la revancha de ese juego, el que te desafió aparece
-- en la lista de ese juego y se le puede pedir. Antes el botón no hacía nada
-- porque solo se buscaba entre amigos y compañeros de rebaño.

create or replace function public.desafio_amigos(p_juego text)
returns table (pid uuid, name text, character_id text, avatar_color text, perlas integer,
               estado text, libre_desde timestamptz, revancha_de bigint, revancha_juego text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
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
    union
    -- Los del mismo rebaño también se pueden desafiar.
    select rm.user_id from public.rebano_miembros rm
    where rm.rebano_id = public._rebano_de(me) and rm.user_id <> me
    union
    -- Quien me desafió a este juego y todavía me debe la revancha.
    select d.retador from public.desafios d
    where d.rival = me and d.juego = p_juego and d.estado = 'terminado' and d.revancha_de is null
      and d.creado > now() - make_interval(hours => coalesce((public._desafio_cfg() ->> 'mismo_amigo_horas')::integer, 24))
      and not exists (select 1 from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado')
  )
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
  from amigos a
  cross join lateral public._desafio_pareja(me, a.uid) x
  join public.profiles pr on pr.user_id = a.uid
  left join public.mascots m on m.user_id = a.uid
  left join public.perlas pe on pe.user_id = a.uid and pe.grupo = public._grupo_edad(a.uid)
  where public._mismo_grupo(me, a.uid)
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
  select * into amigo from public.desafio_amigos(p_juego) x where x.pid = p_rival;
  -- Amigos, compañeros de rebaño o la revancha de quien me desafió.
  if not (public.are_friends(me, p_rival) or public._mismo_rebano(me, p_rival)
          or coalesce(amigo.estado = 'jugaron' and amigo.revancha_juego = p_juego, false))
     or not public._mismo_grupo(me, p_rival) then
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
