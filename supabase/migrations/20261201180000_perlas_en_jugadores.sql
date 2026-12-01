-- Amigos y Jugadores muestran las perlas de cada jugador (las de su liga:
-- niños y mayores no se mezclan), para ver su división. Cambia lo que
-- devuelven estas funciones: se borran y se vuelven a crear.

drop function public.buscar_jugadores(text);
drop function public.list_players();
drop function public._jugadores(text, integer);

create or replace function public._jugadores(p_buscar text, p_limite integer)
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
  online boolean,
  perlas integer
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
    coalesce(pr.last_seen > now() - interval '3 minutes', false),
    coalesce(pe.ganadas, 0)::int
  from public.profiles p
  left join public.mascots m using (user_id)
  left join st using (user_id)
  left join w using (user_id)
  left join mp using (user_id)
  left join public.presence pr using (user_id)
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where public._mismo_grupo(p.user_id, (select auth.uid()))
    and (p_buscar is null
         or replace(p.codigo, 'OVI-', '') = regexp_replace(
              upper(regexp_replace(p_buscar, '[^A-Za-z0-9]', '', 'g')), '^OVI', '')
         or coalesce(nullif(trim(p.display_name), ''), m.name, '') ilike '%' || trim(p_buscar) || '%')
  order by 7 desc nulls last
  limit p_limite;
$$;
revoke execute on function public._jugadores(text, integer) from public, anon, authenticated;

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
  online boolean,
  perlas integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select * from public._jugadores(null, 300);
$$;
revoke all on function public.list_players() from public, anon;
grant execute on function public.list_players() to authenticated;

create or replace function public.buscar_jugadores(p_texto text)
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
  online boolean,
  perlas integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select * from public._jugadores(p_texto, 30)
  where length(trim(coalesce(p_texto, ''))) >= 2;
$$;
revoke all on function public.buscar_jugadores(text) from public, anon;
grant execute on function public.buscar_jugadores(text) to authenticated;
