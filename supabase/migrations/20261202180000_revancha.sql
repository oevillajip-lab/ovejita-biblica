-- Revancha: después de un desafío jugado (gane quien gane), el que fue
-- desafiado puede pedir la revancha UNA vez, del MISMO juego, mientras duren
-- las 24 horas en que esa pareja no puede desafiarse. Quien desafió sigue
-- bloqueado como siempre. La revancha no reinicia el reloj: a las 24 horas
-- del desafío original los dos vuelven a estar libres.
-- En el historial, el desafío y su revancha se muestran juntos (serie).
--
-- Compatibilidad: las versiones viejas de la app siguen viendo «jugaron»
-- (botón apagado); la nueva lee revancha_juego y muestra «Revancha».

alter table public.desafios
  add column revancha_de bigint references public.desafios (id) on delete set null;
create unique index desafios_revancha_de_key on public.desafios (revancha_de)
  where revancha_de is not null;

-- Estado de una pareja para desafiar (lo usan desafio_estados,
-- desafio_amigos y desafio_crear, así las tres dicen lo mismo).
--   estado: libre | pendiente | jugaron | rechazo
--   libre_desde: cuándo vuelve a estar libre
--   revancha_de / revancha_juego: si [p_yo] puede pedir revancha, de qué.
create or replace function public._desafio_pareja(p_yo uuid, p_otro uuid)
returns table (estado text, libre_desde timestamptz, revancha_de bigint, revancha_juego text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  h_rechazo interval := make_interval(hours => coalesce((public._desafio_cfg() ->> 'rechazo_horas')::integer, 6));
  h_jugado interval := make_interval(hours => coalesce((public._desafio_cfg() ->> 'mismo_amigo_horas')::integer, 24));
  jugado timestamptz;
  rechazo timestamptz;
  abierto boolean;
  orig public.desafios;
begin
  -- Una revancha cuenta con la hora del desafío original (no reinicia).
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
  if jugado is not null and jugado + h_jugado > now() then
    -- ¿Me desafiaron, ya se jugó y todavía no hubo revancha?
    select d.* into orig
    from public.desafios d
    where d.retador = p_otro and d.rival = p_yo
      and d.estado = 'terminado' and d.revancha_de is null
      and d.creado + h_jugado > now()
      and not exists (select 1 from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado')
    order by d.creado desc limit 1;
    -- Solo si ese es el último desafío jugado entre los dos.
    if orig.id is not null and orig.creado = jugado then
      return query select 'jugaron'::text, jugado + h_jugado, orig.id, orig.juego;
    else
      return query select 'jugaron'::text, jugado + h_jugado, null::bigint, null::text;
    end if;
    return;
  end if;
  return query select 'libre'::text, null::timestamptz, null::bigint, null::text;
end;
$$;
revoke execute on function public._desafio_pareja(uuid, uuid) from public, anon, authenticated;

-- Con quién no se puede desafiar libremente ahora (y con quién hay revancha).
drop function public.desafio_estados();
create function public.desafio_estados()
returns table (pid uuid, estado text, libre_desde timestamptz, revancha_juego text)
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
  with otros as (
    select case when f.requester = me then f.addressee else f.requester end as uid
    from public.friendships f
    where f.status = 'accepted' and (f.requester = me or f.addressee = me)
    union
    select rm.user_id from public.rebano_miembros rm
    where rm.rebano_id = public._rebano_de(me) and rm.user_id <> me
  )
  select o.uid, p.estado, p.libre_desde, p.revancha_juego
  from otros o
  cross join lateral public._desafio_pareja(me, o.uid) p
  where p.estado <> 'libre';
end;
$$;
revoke execute on function public.desafio_estados() from public, anon;
grant execute on function public.desafio_estados() to authenticated;

-- Amigos para desafiar en un juego.
drop function public.desafio_amigos(text);
create function public.desafio_amigos(p_juego text)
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
revoke execute on function public.desafio_amigos(text) from public, anon;
grant execute on function public.desafio_amigos(text) to authenticated;

-- Crear: si están bloqueados por un desafío reciente y me toca revancha de
-- ese mismo juego, se crea como revancha.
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
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  -- De 3 a 6 años: solo minijuegos (las preguntas piden leer).
  if not public._desafio_es_mini(p_juego)
     and (select age_group from public.profiles where user_id = me) = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  if not (public.are_friends(me, p_rival) or public._mismo_rebano(me, p_rival))
     or not public._mismo_grupo(me, p_rival) then
    return jsonb_build_object('ok', false, 'reason', 'not_friends');
  end if;
  select * into amigo from public.desafio_amigos(p_juego) x where x.pid = p_rival;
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

-- Historial: cada desafío dice si es revancha de otro o si tuvo revancha.
create or replace function public.desafio_lista()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    return '[]'::jsonb;
  end if;
  perform public._desafio_barrer(me);
  return coalesce((
    select jsonb_agg(
      public.desafio_ver(d.id) || jsonb_build_object(
        'revancha_de', d.revancha_de,
        'revancha_id', (select r.id from public.desafios r
                        where r.revancha_de = d.id and r.estado <> 'anulado'
                          and (r.retador = me or r.estado <> 'retador')))
      order by d.creado desc)
    from public.desafios d
    where (d.retador = me or (d.rival = me and d.estado <> 'retador'))
      and (d.estado in ('retador', 'esperando', 'rival')
           or coalesce(d.terminado, d.creado) > now() - interval '7 days')
  ), '[]'::jsonb);
end;
$$;
