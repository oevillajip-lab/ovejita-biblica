-- Niños y mayores no se mezclan: los de hasta 11 años solo ven y tratan
-- con los de hasta 11 (lista de jugadores, amistades, duelos, desafíos y
-- perfiles), y los de 12 en adelante solo con los de 12 en adelante. Si
-- alguien cambia su rango de edad, pasa a ver al otro grupo. Las amistades
-- que ya existían entre grupos quedan ocultas (no se borran).

create or replace function public._grupo_edad(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case when p.age_group in ('kids_3_6', 'kids_7_11') then 'ninos' else 'mayores' end
  from public.profiles p where p.user_id = p_user;
$$;

create or replace function public._mismo_grupo(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public._grupo_edad(a) = public._grupo_edad(b), false);
$$;

revoke execute on function public._grupo_edad(uuid) from public, anon, authenticated;
revoke execute on function public._mismo_grupo(uuid, uuid) from public, anon, authenticated;

create or replace function public.list_players()
returns table (
  pid uuid,
  name text,
  character_id text,
  avatar_color text,
  level integer,
  stops_done integer,
  last_active timestamptz,
  is_me boolean,
  friend text,
  online boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  with st as (
    select user_id, max(steps_earned_total) as steps, max(updated_at) as t
    from public.trivia_stats group by user_id
  ),
  w as (
    select user_id, max(updated_at) as t from public.wallets group by user_id
  ),
  mp as (
    select user_id, max(stops_done) as stops_done, max(updated_at) as t
    from public.map_progress group by user_id
  )
  select
    p.user_id,
    left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
    coalesce(m.character_id, 'ovejita'),
    p.avatar_color,
    greatest(1, floor((1 + sqrt(1 + greatest(coalesce(st.steps, 0), 0) / 25.0)) / 2))::int,
    coalesce(mp.stops_done, 0)::int,
    greatest(st.t, w.t, mp.t, m.updated_at, p.updated_at, pr.last_seen),
    p.user_id = (select auth.uid()),
    case
      when p.user_id = (select auth.uid()) then 'me'
      when exists (select 1 from public.friendships f where f.status = 'accepted'
        and ((f.requester = p.user_id and f.addressee = (select auth.uid()))
          or (f.addressee = p.user_id and f.requester = (select auth.uid())))) then 'friends'
      when exists (select 1 from public.friendships f where f.status = 'pending'
        and f.requester = (select auth.uid()) and f.addressee = p.user_id) then 'sent'
      when exists (select 1 from public.friendships f where f.status = 'pending'
        and f.addressee = (select auth.uid()) and f.requester = p.user_id) then 'received'
      else 'none'
    end,
    coalesce(pr.last_seen > now() - interval '3 minutes', false)
  from public.profiles p
  left join public.mascots m using (user_id)
  left join st using (user_id)
  left join w using (user_id)
  left join mp using (user_id)
  left join public.presence pr using (user_id)
  where public._mismo_grupo(p.user_id, (select auth.uid()))
  order by 7 desc nulls last
  limit 300;
$$;

create or replace function public.send_friend_request(p_to uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null or p_to is null or p_to = me then
    return jsonb_build_object('ok', false);
  end if;
  if not exists (select 1 from public.profiles where user_id = p_to) then
    return jsonb_build_object('ok', false);
  end if;
  if not public._mismo_grupo(me, p_to) then
    return jsonb_build_object('ok', false, 'reason', 'other_group');
  end if;
  -- Si el otro ya me había pedido, se acepta directo.
  update public.friendships set status = 'accepted'
  where requester = p_to and addressee = me and status = 'pending';
  if found then
    return jsonb_build_object('ok', true, 'friend', 'friends');
  end if;
  insert into public.friendships (requester, addressee) values (me, p_to)
  on conflict do nothing;
  return jsonb_build_object('ok', true, 'friend',
    case when public.are_friends(me, p_to) then 'friends' else 'sent' end);
end;
$$;

create or replace function public.respond_friend_request(p_from uuid, p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    return jsonb_build_object('ok', false);
  end if;
  if p_accept and not public._mismo_grupo(me, p_from) then
    return jsonb_build_object('ok', false, 'reason', 'other_group');
  end if;
  if p_accept then
    update public.friendships set status = 'accepted'
    where requester = p_from and addressee = me and status = 'pending';
  else
    delete from public.friendships
    where requester = p_from and addressee = me and status = 'pending';
  end if;
  return jsonb_build_object('ok', found);
end;
$$;

create or replace function public.create_duel(p_opponent uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  a1 public.age_group;
  a2 public.age_group;
  qids bigint[];
  new_id bigint;
begin
  if me is null or not public.are_friends(me, p_opponent)
     or not public._mismo_grupo(me, p_opponent) then
    return jsonb_build_object('ok', false, 'reason', 'not_friends');
  end if;
  if exists (select 1 from public.duels where status in ('playing', 'waiting')
      and ((challenger = me and opponent = p_opponent) or (challenger = p_opponent and opponent = me))) then
    return jsonb_build_object('ok', false, 'reason', 'open_duel');
  end if;
  -- Preguntas que sirvan para las dos edades (los de 3 a 6 usan las de 7 a 11).
  select case when age_group = 'kids_3_6' then 'kids_7_11'::public.age_group else age_group end
    into a1 from public.profiles where user_id = me;
  select case when age_group = 'kids_3_6' then 'kids_7_11'::public.age_group else age_group end
    into a2 from public.profiles where user_id = p_opponent;
  select array_agg(id) into qids from (
    select id from public.trivia_questions
    where enabled and format in ('opciones', 'verdadero_falso')
      and a1 = any (age_groups) and a2 = any (age_groups)
    order by random() limit 5
  ) x;
  if coalesce(array_length(qids, 1), 0) < 5 then
    select array_agg(id) into qids from (
      select id from public.trivia_questions
      where enabled and format in ('opciones', 'verdadero_falso')
        and (a1 = any (age_groups) or a2 = any (age_groups))
      order by random() limit 5
    ) x;
  end if;
  insert into public.duels (challenger, opponent, question_ids)
  values (me, p_opponent, qids) returning id into new_id;
  return jsonb_build_object('ok', true, 'id', new_id, 'questions', public.duel_questions(qids));
end;
$$;

create or replace function public.list_duels()
returns table (
  id bigint,
  rival uuid,
  rival_name text,
  rival_character text,
  rival_color text,
  my_turn boolean,
  my_score integer,
  rival_score integer,
  status text,
  i_challenged boolean,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select d.id,
    r.user_id,
    left(coalesce(nullif(trim(r.display_name), ''), m.name, 'Jugador'), 24),
    coalesce(m.character_id, 'ovejita'),
    r.avatar_color,
    case when d.challenger = (select auth.uid()) then d.challenger_answers is null
         else d.opponent_answers is null end and d.status in ('playing', 'waiting'),
    case when d.challenger = (select auth.uid()) then d.challenger_score else d.opponent_score end,
    case when d.status = 'done' then
      case when d.challenger = (select auth.uid()) then d.opponent_score else d.challenger_score end end,
    d.status,
    d.challenger = (select auth.uid()),
    d.created_at
  from public.duels d
  join public.profiles r on r.user_id = case when d.challenger = (select auth.uid()) then d.opponent else d.challenger end
  left join public.mascots m on m.user_id = r.user_id
  where (select auth.uid()) in (d.challenger, d.opponent)
    and public._mismo_grupo(r.user_id, (select auth.uid()))
    and (d.status in ('playing', 'waiting') or d.created_at > now() - interval '14 days')
  order by d.created_at desc
  limit 40;
$$;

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
      when p.age_group = 'kids_3_6' then 'no_juega'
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
  left join public.perlas pe on pe.user_id = u.uid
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
  a1 public.age_group;
  a2 public.age_group;
  maximo integer := coalesce((cfg ->> 'preguntas_max')::integer, 30);
  ids bigint[];
  cats text[];
  nuevo bigint;
begin
  if me is null or p_juego not in ('trivia', 'girar') then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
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

  select age_group into a1 from public.profiles where user_id = me;
  select age_group into a2 from public.profiles where user_id = p_rival;
  if a1 = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  -- Preguntas que sirvan para las dos edades; si no alcanzan, para alguna.
  select array_agg(id), array_agg(category) into ids, cats from (
    select tq.id, tq.category from public.trivia_questions tq
    where tq.enabled and tq.format in ('opciones', 'verdadero_falso')
      and a1 = any (tq.age_groups) and a2 = any (tq.age_groups)
    order by random() limit maximo
  ) x;
  if coalesce(array_length(ids, 1), 0) < maximo then
    select array_agg(id), array_agg(category) into ids, cats from (
      select tq.id, tq.category from public.trivia_questions tq
      where tq.enabled and tq.format in ('opciones', 'verdadero_falso')
        and (a1 = any (tq.age_groups) or a2 = any (tq.age_groups))
      order by random() limit maximo
    ) x;
  end if;
  if coalesce(array_length(ids, 1), 0) = 0 then
    return jsonb_build_object('ok', false, 'reason', 'no_questions');
  end if;

  insert into public.desafios (juego, retador, rival, preguntas, categorias)
  values (p_juego, me, p_rival, ids, cats) returning id into nuevo;
  return jsonb_build_object('ok', true, 'id', nuevo);
end;
$$;

create or replace function public.perfil_jugador(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'pid', p.user_id,
    'nombre', left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
    'avatar_color', p.avatar_color,
    'personaje', coalesce(m.character_id, 'ovejita'),
    'ovejita', m.name,
    'accesorios', coalesce(m.equipped_accessories, '{}'::jsonb),
    'pasos', coalesce(pp.steps, 0),
    'nivel', public.level_for_steps(coalesce(pp.steps, 0)),
    'perlas', coalesce(pe.ganadas, 0),
    'es_yo', p.user_id = auth.uid(),
    'victorias', jsonb_build_object(
      'trivia', (select count(*) from public.desafios d where d.ganador = p.user_id and d.juego = 'trivia'),
      'girar', (select count(*) from public.desafios d where d.ganador = p.user_id and d.juego = 'girar')),
    'derrotas', case when p.user_id = auth.uid() then jsonb_build_object(
      'trivia', (select count(*) from public.desafios d
                 where d.estado = 'terminado' and not d.empate and d.juego = 'trivia'
                   and p.user_id in (d.retador, d.rival) and d.ganador <> p.user_id),
      'girar', (select count(*) from public.desafios d
                where d.estado = 'terminado' and not d.empate and d.juego = 'girar'
                  and p.user_id in (d.retador, d.rival) and d.ganador <> p.user_id)) end
  )
  from public.profiles p
  left join public.mascots m on m.user_id = p.user_id
  left join public.player_progress pp
    on pp.user_id = p.user_id
   and pp.slot = case p.age_group when 'teens_12_17' then 'jovenes' when 'adults' then 'adultos' else 'ninos' end
  left join public.perlas pe on pe.user_id = p.user_id
  where p.user_id = p_user and auth.uid() is not null
    and public._mismo_grupo(p.user_id, auth.uid());
$$;
