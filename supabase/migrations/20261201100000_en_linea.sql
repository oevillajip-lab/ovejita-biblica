-- "En línea": la app avisa cada 90 segundos mientras está abierta.
-- Va en una tabla aparte para no tocar el perfil (ni su updated_at) a cada
-- rato. Un jugador está en línea si su último aviso tiene menos de 3
-- minutos; lo decide el servidor con su propio reloj.

create table public.presence (
  user_id uuid primary key references auth.users (id) on delete cascade,
  last_seen timestamptz not null default now()
);
alter table public.presence enable row level security;
-- Sin políticas: solo se usa por las funciones de abajo.

create or replace function public.ping_presence()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return;
  end if;
  insert into public.presence (user_id, last_seen)
  values (auth.uid(), now())
  on conflict (user_id) do update set last_seen = excluded.last_seen;
end;
$$;

revoke all on function public.ping_presence() from public, anon;
grant execute on function public.ping_presence() to authenticated;

-- La lista de jugadores dice también si cada uno está en línea.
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
  order by 7 desc nulls last
  limit 300;
$$;
revoke all on function public.list_players() from public, anon;
grant execute on function public.list_players() to authenticated;
