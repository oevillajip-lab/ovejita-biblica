-- Amigos y duelos de preguntas por turnos.
-- Un jugador pide amistad; el otro acepta o rechaza. Entre amigos se puede
-- desafiar: los dos responden las mismas 5 preguntas (cada uno en su turno)
-- y gana el que acierta más. Todo se valida en el servidor.

create table public.friendships (
  requester uuid not null references auth.users (id) on delete cascade,
  addressee uuid not null references auth.users (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);
alter table public.friendships enable row level security;
-- Sin políticas: solo se usa por las funciones de abajo.

create table public.duels (
  id bigserial primary key,
  challenger uuid not null references auth.users (id) on delete cascade,
  opponent uuid not null references auth.users (id) on delete cascade,
  question_ids bigint[] not null,
  challenger_answers smallint[],
  opponent_answers smallint[],
  challenger_score integer,
  opponent_score integer,
  status text not null default 'playing'
    check (status in ('playing', 'waiting', 'done', 'declined')),
  created_at timestamptz not null default now(),
  finished_at timestamptz
);
alter table public.duels enable row level security;

create or replace function public.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester = a and f.addressee = b) or (f.requester = b and f.addressee = a))
  );
$$;
revoke execute on function public.are_friends(uuid, uuid) from public, anon, authenticated;

-- La lista de jugadores ahora trae un id para pedir amistad y el estado.
drop function public.list_players();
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
  friend text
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
    greatest(st.t, w.t, mp.t, m.updated_at, p.updated_at),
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
    end
  from public.profiles p
  left join public.mascots m using (user_id)
  left join st using (user_id)
  left join w using (user_id)
  left join mp using (user_id)
  order by 7 desc nulls last
  limit 300;
$$;
revoke all on function public.list_players() from public, anon;
grant execute on function public.list_players() to authenticated;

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

create or replace function public.remove_friend(p_other uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.friendships
  where (requester = auth.uid() and addressee = p_other)
     or (requester = p_other and addressee = auth.uid());
  return jsonb_build_object('ok', found);
end;
$$;

-- Preguntas del duelo, sin la respuesta correcta.
create or replace function public.duel_questions(p_ids bigint[])
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', tq.id, 'question', tq.question, 'options', tq.options,
    'reference', tq.reference) order by array_position(p_ids, tq.id)), '[]'::jsonb)
  from public.trivia_questions tq where tq.id = any (p_ids);
$$;
revoke execute on function public.duel_questions(bigint[]) from public, anon, authenticated;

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
  if me is null or not public.are_friends(me, p_opponent) then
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

-- Preguntas para jugar mi turno (si todavía no lo jugué).
create or replace function public.get_duel(p_duel bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.duels;
  me uuid := auth.uid();
begin
  select * into d from public.duels where id = p_duel;
  if not found or me not in (d.challenger, d.opponent) then
    return jsonb_build_object('ok', false);
  end if;
  if (me = d.challenger and d.challenger_answers is not null)
     or (me = d.opponent and d.opponent_answers is not null) then
    return jsonb_build_object('ok', false, 'reason', 'played');
  end if;
  return jsonb_build_object('ok', true, 'id', d.id, 'questions', public.duel_questions(d.question_ids));
end;
$$;

create or replace function public.submit_duel(p_duel bigint, p_answers smallint[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.duels;
  me uuid := auth.uid();
  score integer := 0;
  correct smallint[];
  i integer;
begin
  select * into d from public.duels where id = p_duel for update;
  if not found or me not in (d.challenger, d.opponent) or d.status in ('done', 'declined') then
    return jsonb_build_object('ok', false);
  end if;
  select array_agg(tq.correct_index order by array_position(d.question_ids, tq.id))
    into correct from public.trivia_questions tq where tq.id = any (d.question_ids);
  for i in 1 .. coalesce(array_length(correct, 1), 0) loop
    if p_answers[i] is not null and p_answers[i] = correct[i] then
      score := score + 1;
    end if;
  end loop;
  if me = d.challenger and d.challenger_answers is null then
    update public.duels set challenger_answers = p_answers, challenger_score = score,
      status = case when opponent_answers is null then 'waiting' else 'done' end,
      finished_at = case when opponent_answers is null then null else now() end
    where id = p_duel;
  elsif me = d.opponent and d.opponent_answers is null then
    update public.duels set opponent_answers = p_answers, opponent_score = score,
      status = case when challenger_answers is null then 'playing' else 'done' end,
      finished_at = case when challenger_answers is null then null else now() end
    where id = p_duel;
  else
    return jsonb_build_object('ok', false, 'reason', 'played');
  end if;
  select * into d from public.duels where id = p_duel;
  return jsonb_build_object('ok', true, 'score', score, 'correct', correct,
    'status', d.status,
    'rival_score', case when d.status = 'done' then
      case when me = d.challenger then d.opponent_score else d.challenger_score end end);
end;
$$;

create or replace function public.decline_duel(p_duel bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.duels set status = 'declined', finished_at = now()
  where id = p_duel and opponent = auth.uid() and opponent_answers is null
    and status in ('playing', 'waiting');
  return jsonb_build_object('ok', found);
end;
$$;

-- Mis duelos recientes: con quién, de quién es el turno y el resultado.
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
    and (d.status in ('playing', 'waiting') or d.created_at > now() - interval '14 days')
  order by d.created_at desc
  limit 40;
$$;

revoke all on function public.send_friend_request(uuid) from public, anon;
revoke all on function public.respond_friend_request(uuid, boolean) from public, anon;
revoke all on function public.remove_friend(uuid) from public, anon;
revoke all on function public.create_duel(uuid) from public, anon;
revoke all on function public.get_duel(bigint) from public, anon;
revoke all on function public.submit_duel(bigint, smallint[]) from public, anon;
revoke all on function public.decline_duel(bigint) from public, anon;
revoke all on function public.list_duels() from public, anon;
grant execute on function public.send_friend_request(uuid) to authenticated;
grant execute on function public.respond_friend_request(uuid, boolean) to authenticated;
grant execute on function public.remove_friend(uuid) to authenticated;
grant execute on function public.create_duel(uuid) to authenticated;
grant execute on function public.get_duel(bigint) to authenticated;
grant execute on function public.submit_duel(bigint, smallint[]) to authenticated;
grant execute on function public.decline_duel(bigint) to authenticated;
grant execute on function public.list_duels() to authenticated;
