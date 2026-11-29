-- "Ver jugadores": lista pública y mínima de quiénes juegan.
-- Solo nombre, personaje, color, nivel, paradas del mapa y si está activo.
-- No expone correo, id ni lo que hace cada uno.
create or replace function public.list_players()
returns table (
  name text,
  character_id text,
  avatar_color text,
  level integer,
  stops_done integer,
  last_active timestamptz,
  is_me boolean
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
    left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
    coalesce(m.character_id, 'ovejita'),
    p.avatar_color,
    greatest(1, floor((1 + sqrt(1 + greatest(coalesce(st.steps, 0), 0) / 25.0)) / 2))::int,
    coalesce(mp.stops_done, 0)::int,
    greatest(st.t, w.t, mp.t, m.updated_at, p.updated_at),
    p.user_id = (select auth.uid())
  from public.profiles p
  left join public.mascots m using (user_id)
  left join st using (user_id)
  left join w using (user_id)
  left join mp using (user_id)
  order by 6 desc nulls last
  limit 300;
$$;

revoke all on function public.list_players() from public, anon;
grant execute on function public.list_players() to authenticated;
