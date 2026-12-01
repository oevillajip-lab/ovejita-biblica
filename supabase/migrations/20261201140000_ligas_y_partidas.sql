-- Primera tanda del modo desafío:
--  * Dos ligas: Corderitos (hasta 11 años) y Valientes (12 en adelante). Las
--    perlas cuentan dentro de cada liga: lo ganado entre niños no sirve
--    entre mayores (y al volver se recupera).
--  * Partidas al cambiar de rango: entre jóvenes y adultos se lleva todo;
--    entre niños y mayores se lleva solo la colección (los accesorios y la
--    ovejita ya son de la cuenta, y el álbum cuenta el mayor avance del mapa).
--  * Código de jugador fijo (OVI-XXXX) y búsqueda por código o nombre.
--  * Ranking de la liga y de los amigos (solo cuentan los desafíos).
--  * Desafío contra un rival al azar del mismo grupo y de liga parecida.

-- ---------------------------------------------------------------------------
-- Perlas por liga
-- ---------------------------------------------------------------------------
alter table public.perlas add column grupo text not null default 'mayores'
  check (grupo in ('ninos', 'mayores'));
update public.perlas set grupo = coalesce(public._grupo_edad(user_id), 'mayores');
alter table public.perlas drop constraint perlas_pkey;
alter table public.perlas add primary key (user_id, grupo);

create or replace function public._desafio_perla(p_user uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.perlas (user_id, grupo, ganadas, saldo)
  values (p_user, coalesce(public._grupo_edad(p_user), 'mayores'), 1, 1)
  on conflict (user_id, grupo) do update
    set ganadas = public.perlas.ganadas + 1, saldo = public.perlas.saldo + 1, updated_at = now();
$$;
revoke execute on function public._desafio_perla(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Código de jugador: OVI- y 4 letras o números sin los que se confunden
-- (sin 0, O, 1, I). No se puede cambiar.
-- ---------------------------------------------------------------------------
alter table public.profiles add column codigo text unique;

create or replace function public._codigo_nuevo()
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  letras constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  c text;
begin
  loop
    c := 'OVI-' || (select string_agg(substr(letras, 1 + floor(random() * length(letras))::integer, 1), '')
                    from generate_series(1, 4));
    exit when not exists (select 1 from public.profiles where codigo = c);
  end loop;
  return c;
end;
$$;
revoke execute on function public._codigo_nuevo() from public, anon, authenticated;

create or replace function public._codigo_fijo()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    new.codigo := old.codigo;
  end if;
  if new.codigo is null then
    new.codigo := public._codigo_nuevo();
  end if;
  return new;
end;
$$;
revoke execute on function public._codigo_fijo() from public, anon, authenticated;

do $$
declare r record;
begin
  for r in select user_id from public.profiles where codigo is null loop
    update public.profiles set codigo = public._codigo_nuevo() where user_id = r.user_id;
  end loop;
end $$;

create trigger profiles_codigo before insert or update on public.profiles
  for each row execute function public._codigo_fijo();

-- ---------------------------------------------------------------------------
-- Jugadores: la misma lista sirve para buscar por código o nombre
-- ---------------------------------------------------------------------------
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
  online boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select * from public._jugadores(null, 300);
$$;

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
  online boolean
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

-- ---------------------------------------------------------------------------
-- Desafíos: perlas por liga, creación compartida y rival al azar
-- ---------------------------------------------------------------------------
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
  left join public.perlas pe on pe.user_id = u.uid and pe.grupo = public._grupo_edad(u.uid)
  where public._mismo_grupo(me, u.uid)
  order by 2;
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
    'codigo', p.codigo,
    'liga', public._grupo_edad(p.user_id),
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
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id = p_user and auth.uid() is not null
    and public._mismo_grupo(p.user_id, auth.uid());
$$;

create or replace function public.desafio_ver(p_id bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id,
    'juego', d.juego,
    'soy_retador', d.retador = auth.uid(),
    'otro', o.uid,
    'otro_nombre', public._desafio_nombre(o.uid),
    'otro_personaje', coalesce(m.character_id, 'ovejita'),
    'otro_color', p.avatar_color,
    'estado', d.estado,
    'mis_aciertos', case when d.retador = auth.uid() then d.retador_aciertos else d.rival_aciertos end,
    'sus_aciertos', case when d.estado = 'terminado'
                         then case when d.retador = auth.uid() then d.rival_aciertos else d.retador_aciertos end end,
    'resultado', case when d.estado <> 'terminado' then null
                      when d.empate then 'empate'
                      when d.ganador = auth.uid() then 'gane' else 'perdi' end,
    'abandono', case when d.abandono is null then null
                     when d.abandono = auth.uid() then 'yo' else 'otro' end,
    'premio', case when d.retador = auth.uid() then d.premio_retador else d.premio_rival end,
    'cobrado', case when d.retador = auth.uid() then d.cobrado_retador else d.cobrado_rival end,
    'perlas', coalesce((select pe.ganadas from public.perlas pe
                        where pe.user_id = auth.uid() and pe.grupo = public._grupo_edad(auth.uid())), 0),
    'vence', d.vence,
    'creado', d.creado
  )
  from public.desafios d
  cross join lateral (select case when d.retador = auth.uid() then d.rival else d.retador end as uid) o
  left join public.profiles p on p.user_id = o.uid
  left join public.mascots m on m.user_id = o.uid
  where d.id = p_id and auth.uid() in (d.retador, d.rival);
$$;

-- Crea el desafío (sin revisar amistad): elige las preguntas para las dos
-- edades. La usan desafio_crear (amigos) y desafio_azar (rival al azar).
create or replace function public._desafio_nuevo(me uuid, p_rival uuid, p_juego text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._desafio_cfg();
  a1 public.age_group;
  a2 public.age_group;
  maximo integer := coalesce((cfg ->> 'preguntas_max')::integer, 30);
  ids bigint[];
  cats text[];
  nuevo bigint;
begin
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
  return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
end;
$$;
revoke execute on function public._desafio_nuevo(uuid, uuid, text) from public, anon, authenticated;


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

  return public._desafio_nuevo(me, p_rival, p_juego);
end;
$$;

-- Rival al azar: alguien del mismo grupo de edad, activo en el último mes,
-- con liga parecida, con quien no haya un desafío abierto ni jugado en las
-- últimas 24 h (ni que lo haya rechazado hace menos de 6 h).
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
  if me is null or p_juego not in ('trivia', 'girar') then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  perform public._desafio_barrer(me);
  if (select age_group from public.profiles where user_id = me) = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  select coalesce((select ganadas from public.perlas
                   where user_id = me and grupo = public._grupo_edad(me)), 0) into mias;
  select p.user_id into elegido
  from public.profiles p
  left join public.presence pr on pr.user_id = p.user_id
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id <> me
    and p.age_group <> 'kids_3_6'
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
revoke all on function public.desafio_azar(text) from public, anon;
grant execute on function public.desafio_azar(text) to authenticated;

-- Ranking de mi liga (o de mis amigos): solo quienes ya ganaron perlas en
-- desafíos, de más a menos. Devuelve los primeros 100 y mi puesto.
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
revoke all on function public.ranking_liga(boolean) from public, anon;
grant execute on function public.ranking_liga(boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- Partidas al cambiar de rango de edad
-- ---------------------------------------------------------------------------

-- Copia la partida de un jugador de una edad a otra (reemplaza la de
-- destino). Tablas con columna slot, menos los registros de seguridad.
create or replace function public._copiar_partida(p_user uuid, p_desde text, p_hacia text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t text;
  cols text;
begin
  foreach t in array array['wallets', 'player_progress', 'map_progress', 'minigame_progress',
                           'daily_missions', 'trivia_stats', 'trivia_seen', 'zone_claims',
                           'plays', 'lecturas'] loop
    select string_agg(quote_ident(column_name), ', ' order by ordinal_position) into cols
    from information_schema.columns
    where table_schema = 'public' and table_name = t and column_name not in ('id', 'slot');
    execute format('delete from public.%I where user_id = $1 and slot = $2', t) using p_user, p_hacia;
    execute format('insert into public.%I (%s, slot) select %s, $3 from public.%I where user_id = $1 and slot = $2',
                   t, cols, cols, t) using p_user, p_desde, p_hacia;
  end loop;
end;
$$;
revoke execute on function public._copiar_partida(uuid, text, text) from public, anon, authenticated;

-- Al cambiar de rango: entre jóvenes y adultos la partida se lleva entera.
-- Entre niños y mayores no se copia nada (cada grupo tiene su partida y su
-- liga; la colección ya es de la cuenta).
create or replace function public._partida_al_cambiar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  desde text := case old.age_group when 'teens_12_17' then 'jovenes' when 'adults' then 'adultos' else 'ninos' end;
  hacia text := case new.age_group when 'teens_12_17' then 'jovenes' when 'adults' then 'adultos' else 'ninos' end;
begin
  if desde <> hacia and desde in ('jovenes', 'adultos') and hacia in ('jovenes', 'adultos') then
    perform public._copiar_partida(new.user_id, desde, hacia);
  end if;
  return new;
end;
$$;
revoke execute on function public._partida_al_cambiar() from public, anon, authenticated;

create trigger profiles_partida after update of age_group on public.profiles
  for each row when (old.age_group is distinct from new.age_group)
  execute function public._partida_al_cambiar();

-- Álbum: cuenta el mayor avance del mapa en cualquiera de las partidas, así
-- los personajes descubiertos no se pierden al cambiar de grupo.
create or replace function public.album_paradas()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(max(stops_done), 0) from public.map_progress where user_id = auth.uid();
$$;
revoke all on function public.album_paradas() from public, anon;
grant execute on function public.album_paradas() to authenticated;
