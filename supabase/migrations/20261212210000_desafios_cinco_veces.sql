-- Los mismos dos jugadores pueden desafiarse varias veces en el día:
-- app_config.desafios.mismo_amigo_veces (5) desafíos por cada ventana de
-- mismo_amigo_horas (24 h), y cada uno con su revancha, que no cuenta.
-- Con lugar libre, desafiar de vuelta en el mismo juego en que te desafiaron
-- queda como la revancha de ese desafío. Con las veces gastadas, solo queda
-- la revancha (como antes).

update public.app_config
   set value = value || '{"mismo_amigo_veces": 5}'::jsonb
 where key = 'desafios' and not value ? 'mismo_amigo_veces';

create or replace function public._desafio_pareja(p_yo uuid, p_otro uuid)
returns table (estado text, libre_desde timestamptz, revancha_de bigint, revancha_juego text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._desafio_cfg();
  h_rechazo interval := make_interval(hours => coalesce((cfg ->> 'rechazo_horas')::integer, 6));
  h_jugado interval := make_interval(hours => coalesce((cfg ->> 'mismo_amigo_horas')::integer, 24));
  veces integer := greatest(coalesce((cfg ->> 'mismo_amigo_veces')::integer, 5), 1);
  jugado timestamptz;
  rechazo timestamptz;
  abierto boolean;
  hechos integer;
  libre timestamptz;
  orig public.desafios;
begin
  -- Último desafío entre los dos (una revancha cuenta con la hora del suyo).
  select max(coalesce(o.creado, d.creado)) into jugado
  from public.desafios d
  left join public.desafios o on o.id = d.revancha_de
  where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
    and d.estado not in ('rechazado', 'anulado');
  -- Rechazos de desafíos normales (rechazar una revancha no acorta nada).
  select max(d.terminado) into rechazo
  from public.desafios d
  where d.retador = p_yo and d.rival = p_otro and d.estado = 'rechazado' and d.revancha_de is null;
  select exists (
    select 1 from public.desafios d
    where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
      and d.estado in ('retador', 'esperando', 'rival')) into abierto;

  if abierto then
    return query select 'pendiente'::text, null::timestamptz, null::bigint, null::text;
    return;
  end if;
  if rechazo is not null and rechazo + h_rechazo > now() and (jugado is null or jugado < rechazo) then
    return query select 'rechazo'::text, rechazo + h_rechazo, null::bigint, null::text;
    return;
  end if;

  -- ¿Me desafiaron, ya se jugó y todavía no hubo revancha? Solo la del
  -- último desafío jugado entre los dos.
  select d.* into orig
  from public.desafios d
  where d.retador = p_otro and d.rival = p_yo
    and d.estado = 'terminado' and d.revancha_de is null
    and d.creado + h_jugado > now()
    and not exists (select 1 from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado')
  order by d.creado desc limit 1;
  if orig.id is not null and orig.creado <> jugado then
    orig := null;
  end if;

  -- Desafíos (sin contar revanchas) de la ventana.
  select count(*) into hechos
  from public.desafios d
  where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
    and d.estado not in ('rechazado', 'anulado') and d.revancha_de is null
    and d.creado + h_jugado > now();
  if hechos >= veces then
    -- Se libera un lugar cuando vence el que sobra de los más viejos.
    select d.creado + h_jugado into libre
    from public.desafios d
    where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
      and d.estado not in ('rechazado', 'anulado') and d.revancha_de is null
      and d.creado + h_jugado > now()
    order by d.creado
    offset hechos - veces limit 1;
    return query select 'jugaron'::text, libre, orig.id, orig.juego;
    return;
  end if;
  return query select 'libre'::text, null::timestamptz, orig.id, orig.juego;
end;
$$;
revoke execute on function public._desafio_pareja(uuid, uuid) from public, anon, authenticated;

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
         or coalesce(x.revancha_juego = p_juego, false));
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
  elsif amigo.revancha_juego = p_juego and amigo.revancha_de is not null then
    -- Desafiar de vuelta en el mismo juego es la revancha (no cuenta).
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
