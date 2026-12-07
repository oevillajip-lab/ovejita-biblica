-- El creador no compite con los jugadores.
--
-- La cuenta del creador tiene todo desbloqueado para poder probar, así que
-- aparecer en la lista de jugadores y en el ranking no es justo ni es
-- cierto: no jugó eso, lo probó.
--
-- No se agrega una marca nueva: ya existe app_config.testers, la lista de
-- correos que reciben todo para probar. Es la misma gente, así que se usa
-- esa. Sacar o agregar a alguien es cambiar esa lista, sin compilar.

-- ¿Esta cuenta queda fuera de las listas y los rankings?
create or replace function public._fuera_de_competencia(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from auth.users u
      join public.app_config t
        on t.key = 'testers' and t.value ? lower(u.email)
     where u.id = p_user);
$$;

comment on function public._fuera_de_competencia(uuid) is
  'La cuenta prueba el juego (app_config.testers): no se lista ni se rankea.';

revoke execute on function public._fuera_de_competencia(uuid)
  from public, anon, authenticated;


-- ---------------------------------------------------------------------------
-- La lista y la búsqueda de jugadores (list_players y buscar_jugadores
-- pasan las dos por acá).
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
    -- El creador no sale en la lista, pero sigue viéndose a sí mismo.
    and (p.user_id = (select auth.uid())
         or not public._fuera_de_competencia(p.user_id))
    and (p_buscar is null
         or replace(p.codigo, 'OVI-', '') = regexp_replace(
              upper(regexp_replace(p_buscar, '[^A-Za-z0-9]', '', 'g')), '^OVI', '')
         or coalesce(nullif(trim(p.display_name), ''), m.name, '') ilike '%' || trim(p_buscar) || '%')
  order by 7 desc nulls last
  limit p_limite;
$$;

-- ---------------------------------------------------------------------------
-- El ranking de la liga.
create or replace function public.ranking_liga(p_amigos boolean default false)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with base as (
    select pe.user_id, pe.ganadas
    from public.perlas pe
    where pe.grupo = public._grupo_edad(auth.uid())
      and pe.ganadas > 0
      and public._mismo_grupo(pe.user_id, auth.uid())
      -- El creador no entra: su cuenta tiene todo para probar.
      and not public._fuera_de_competencia(pe.user_id)
      and (not p_amigos or pe.user_id = auth.uid() or public.are_friends(auth.uid(), pe.user_id))
  ),
  puestos as (
    select b.*, rank() over (order by b.ganadas desc) as puesto from base b
  )
  select jsonb_build_object(
    'liga', public._grupo_edad(auth.uid()),
    'lista', coalesce((
      select jsonb_agg(fila order by (fila ->> 'puesto')::integer, fila ->> 'nombre')
      from (
        select jsonb_build_object(
          'puesto', x.puesto,
          'pid', x.user_id,
          'nombre', left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
          'personaje', coalesce(m.character_id, 'ovejita'),
          'color', p.avatar_color,
          'perlas', x.ganadas,
          'es_yo', x.user_id = auth.uid()) as fila
        from puestos x
        join public.profiles p on p.user_id = x.user_id
        left join public.mascots m on m.user_id = x.user_id
        order by x.puesto
        limit 100
      ) t), '[]'::jsonb),
    'yo', (select jsonb_build_object('puesto', x.puesto, 'perlas', x.ganadas)
           from puestos x where x.user_id = auth.uid())
  )
  where auth.uid() is not null;
$$;

-- ---------------------------------------------------------------------------
-- El perfil de un jugador.
create or replace function public.perfil_jugador(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'pid', p.user_id,
    'codigo', p.codigo,
    'liga', public._grupo_edad(p.user_id),
    'nombre', left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
    'avatar_color', p.avatar_color,
    'personaje', coalesce(m.character_id, 'ovejita'),
    'ovejita', m.name,
    'accesorios', coalesce(m.equipped_accessories, '{}'::jsonb),
    -- Las medallas no se visten: salen del inventario, no de lo puesto.
    'medallas', public._tiene_de(p.user_id, 'medalla'),
    'pasos', coalesce(pp.steps, 0),
    'nivel', public.level_for_steps(coalesce(pp.steps, 0)),
    'perlas', coalesce(pe.ganadas, 0),
    'es_yo', p.user_id = auth.uid(),
    'amistad', (select case
                  when f.status = 'accepted' then 'amigos'
                  when f.status = 'pending' and f.requester = auth.uid() then 'enviada'
                  when f.status = 'pending' then 'recibida'
                end
                from public.friendships f
                where (f.requester = auth.uid() and f.addressee = p.user_id)
                   or (f.requester = p.user_id and f.addressee = auth.uid())
                limit 1),
    'rebano', (select jsonb_build_object('id', r.id, 'nombre', r.nombre,
                                         'rango', public._rebano_rango_de(r.id))
               from public.rebano_miembros rm join public.rebanos r on r.id = rm.rebano_id
               where rm.user_id = p.user_id),
    'victorias', (select jsonb_object_agg(j.juego, (select count(*) from public.desafios d
                                                   where d.ganador = p.user_id and d.juego = j.juego))
                  from unnest(public._desafio_juegos()) j(juego)),
    'derrotas', case when p.user_id = auth.uid() then
      (select jsonb_object_agg(j.juego, (select count(*) from public.desafios d
                                         where d.estado = 'terminado' and not d.empate and d.juego = j.juego
                                           and p.user_id in (d.retador, d.rival) and d.ganador <> p.user_id))
       from unnest(public._desafio_juegos()) j(juego)) end
  )
  from public.profiles p
  left join public.mascots m on m.user_id = p.user_id
  left join public.player_progress pp
    on pp.user_id = p.user_id
   and pp.slot = case when p.age_group in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id = p_user and auth.uid() is not null
    and public._mismo_grupo(p.user_id, auth.uid())
    -- Al perfil del creador no se entra, pero él sí ve el suyo.
    and (p.user_id = auth.uid()
         or not public._fuera_de_competencia(p.user_id));
$$;