-- Rebaños: grupos de jugadores del mismo grupo de edad (hasta 20). Se crean
-- con un nombre, se entra con el código del rebaño o por invitación, y sus
-- miembros se pueden desafiar aunque no sean amigos. Cada perla que gana un
-- miembro en un desafío suma al rebaño; el total define su rango (5 rangos,
-- nombres y puntos en app_config 'rebanos', se cambian sin compilar) y el
-- ranking de rebaños de la liga. Si alguien se va, sus perlas dejan de
-- contar para ese rebaño.

insert into public.app_config (key, value) values ('rebanos', '{
  "max_miembros": 20,
  "rangos": [
    {"nombre": "Redil", "desde": 0, "emblema": "assets/rebanos/rango-1.png"},
    {"nombre": "Aprisco", "desde": 50, "emblema": "assets/rebanos/rango-2.png"},
    {"nombre": "Pradera", "desde": 150, "emblema": "assets/rebanos/rango-3.png"},
    {"nombre": "Valle", "desde": 400, "emblema": "assets/rebanos/rango-4.png"},
    {"nombre": "Monte Sion", "desde": 1000, "emblema": "assets/rebanos/rango-5.png"}
  ]
}'::jsonb)
on conflict (key) do update set value = excluded.value;

create table public.rebanos (
  id bigserial primary key,
  nombre text not null check (length(trim(nombre)) between 3 and 24),
  codigo text not null unique,
  grupo text not null check (grupo in ('ninos', 'mayores')),
  dueno uuid not null references auth.users (id) on delete cascade,
  perlas integer not null default 0 check (perlas >= 0),
  creado timestamptz not null default now()
);
alter table public.rebanos enable row level security;
revoke all on public.rebanos from anon, authenticated;
create unique index rebanos_nombre_grupo on public.rebanos (grupo, lower(trim(nombre)));

-- Un jugador está en un solo rebaño.
create table public.rebano_miembros (
  rebano_id bigint not null references public.rebanos (id) on delete cascade,
  user_id uuid not null unique references auth.users (id) on delete cascade,
  perlas integer not null default 0 check (perlas >= 0),
  unido timestamptz not null default now(),
  primary key (rebano_id, user_id)
);
alter table public.rebano_miembros enable row level security;
revoke all on public.rebano_miembros from anon, authenticated;

create table public.rebano_invitaciones (
  rebano_id bigint not null references public.rebanos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  de uuid not null references auth.users (id) on delete cascade,
  creada timestamptz not null default now(),
  primary key (rebano_id, user_id)
);
alter table public.rebano_invitaciones enable row level security;
revoke all on public.rebano_invitaciones from anon, authenticated;

create or replace function public._rebano_cfg()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value from public.app_config where key = 'rebanos'), '{}'::jsonb);
$$;

create or replace function public._rebano_de(p_user uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select rebano_id from public.rebano_miembros where user_id = p_user;
$$;

create or replace function public._mismo_rebano(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public._rebano_de(a) = public._rebano_de(b), false);
$$;

-- Rango (1 a 5) según las perlas del rebaño.
create or replace function public._rebano_rango(p_perlas integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(1, coalesce((
    select max(r.n)::integer
    from jsonb_array_elements(public._rebano_cfg() -> 'rangos') with ordinality r(v, n)
    where p_perlas >= coalesce((r.v ->> 'desde')::integer, 0)), 1));
$$;

create or replace function public._rebano_codigo()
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
    c := 'REB-' || (select string_agg(substr(letras, 1 + floor(random() * length(letras))::integer, 1), '')
                    from generate_series(1, 4));
    exit when not exists (select 1 from public.rebanos where codigo = c);
  end loop;
  return c;
end;
$$;

-- Saca a un jugador de su rebaño: sus perlas dejan de contar. Si era el
-- dueño, el mando pasa al más antiguo; si no queda nadie, el rebaño se borra.
create or replace function public._rebano_quitar(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.rebano_miembros;
  r public.rebanos;
  heredero uuid;
begin
  select * into m from public.rebano_miembros where user_id = p_user;
  if not found then
    return;
  end if;
  delete from public.rebano_miembros where user_id = p_user;
  select * into r from public.rebanos where id = m.rebano_id for update;
  if not exists (select 1 from public.rebano_miembros where rebano_id = r.id) then
    delete from public.rebanos where id = r.id;
    return;
  end if;
  update public.rebanos set perlas = greatest(0, perlas - m.perlas) where id = r.id;
  if r.dueno = p_user then
    select user_id into heredero from public.rebano_miembros
      where rebano_id = r.id order by unido, user_id limit 1;
    update public.rebanos set dueno = heredero where id = r.id;
  end if;
end;
$$;

revoke execute on function public._rebano_cfg() from public, anon, authenticated;
revoke execute on function public._rebano_de(uuid) from public, anon, authenticated;
revoke execute on function public._mismo_rebano(uuid, uuid) from public, anon, authenticated;
revoke execute on function public._rebano_rango(integer) from public, anon, authenticated;
revoke execute on function public._rebano_codigo() from public, anon, authenticated;
revoke execute on function public._rebano_quitar(uuid) from public, anon, authenticated;

-- La perla de un desafío también suma al rebaño (si es del mismo grupo).
create or replace function public._desafio_perla(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_grupo text := coalesce(public._grupo_edad(p_user), 'mayores');
  reb bigint := public._rebano_de(p_user);
begin
  insert into public.perlas (user_id, grupo, ganadas, saldo)
  values (p_user, v_grupo, 1, 1)
  on conflict (user_id, grupo) do update
    set ganadas = public.perlas.ganadas + 1, saldo = public.perlas.saldo + 1, updated_at = now();
  if reb is not null and (select r.grupo from public.rebanos r where r.id = reb) = v_grupo then
    update public.rebano_miembros set perlas = perlas + 1 where user_id = p_user;
    update public.rebanos set perlas = perlas + 1 where id = reb;
  end if;
end;
$$;
revoke execute on function public._desafio_perla(uuid) from public, anon, authenticated;

-- Al pasar de niños a mayores (o al revés) se sale del rebaño: los rebaños
-- no mezclan edades.
create or replace function public._rebano_al_cambiar_edad()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (old.age_group in ('kids_3_6', 'kids_7_11')) <> (new.age_group in ('kids_3_6', 'kids_7_11')) then
    perform public._rebano_quitar(new.user_id);
    delete from public.rebano_invitaciones where user_id = new.user_id;
  end if;
  return new;
end;
$$;
revoke execute on function public._rebano_al_cambiar_edad() from public, anon, authenticated;

create trigger profiles_rebano after update of age_group on public.profiles
  for each row when (old.age_group is distinct from new.age_group)
  execute function public._rebano_al_cambiar_edad();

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
    union
    -- Los de mi rebaño se pueden desafiar aunque no sean amigos.
    select o.user_id from public.rebano_miembros yo
    join public.rebano_miembros o on o.rebano_id = yo.rebano_id and o.user_id <> me
    where yo.user_id = me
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
      when p.age_group = 'kids_3_6' and not public._desafio_es_mini(p_juego) then 'no_juega'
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

-- ---------------------------------------------------------------------------
-- Para la app
-- ---------------------------------------------------------------------------

-- Mi rebaño (con sus miembros y el rango) o, si no tengo, las invitaciones.
create or replace function public.rebano_mio()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebanos;
  cfg jsonb := public._rebano_cfg();
  rango integer;
begin
  if me is null then
    return null;
  end if;
  select * into r from public.rebanos where id = public._rebano_de(me);
  if not found then
    return jsonb_build_object(
      'rebano', null,
      'rangos', cfg -> 'rangos',
      'max_miembros', cfg -> 'max_miembros',
      'invitaciones', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', x.id, 'nombre', x.nombre, 'perlas', x.perlas,
          'rango', public._rebano_rango(x.perlas),
          'miembros', (select count(*) from public.rebano_miembros mm where mm.rebano_id = x.id),
          'de', public._desafio_nombre(i.de)) order by i.creada desc)
        from public.rebano_invitaciones i
        join public.rebanos x on x.id = i.rebano_id
        where i.user_id = me and x.grupo = public._grupo_edad(me)), '[]'::jsonb));
  end if;
  rango := public._rebano_rango(r.perlas);
  return jsonb_build_object(
    'rebano', jsonb_build_object(
      'id', r.id,
      'nombre', r.nombre,
      'codigo', r.codigo,
      'perlas', r.perlas,
      'rango', rango,
      'soy_dueno', r.dueno = me,
      'puesto', (select count(*) + 1 from public.rebanos x where x.grupo = r.grupo and x.perlas > r.perlas),
      'miembros', (
        select jsonb_agg(jsonb_build_object(
          'pid', m.user_id,
          'nombre', left(coalesce(nullif(trim(p.display_name), ''), ma.name, 'Jugador'), 24),
          'personaje', coalesce(ma.character_id, 'ovejita'),
          'color', p.avatar_color,
          'perlas', m.perlas,
          'es_dueno', m.user_id = r.dueno,
          'es_yo', m.user_id = me,
          'online', coalesce(pr.last_seen > now() - interval '3 minutes', false))
          order by m.perlas desc, m.unido)
        from public.rebano_miembros m
        join public.profiles p on p.user_id = m.user_id
        left join public.mascots ma on ma.user_id = m.user_id
        left join public.presence pr on pr.user_id = m.user_id
        where m.rebano_id = r.id)),
    'rangos', cfg -> 'rangos',
    'max_miembros', cfg -> 'max_miembros',
    'invitaciones', '[]'::jsonb);
end;
$$;

create or replace function public.rebano_crear(p_nombre text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_nombre text := left(regexp_replace(trim(coalesce(p_nombre, '')), '\s+', ' ', 'g'), 24);
  v_grupo text := public._grupo_edad(auth.uid());
  nuevo bigint;
begin
  if me is null or v_grupo is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  if public._rebano_de(me) is not null then
    return jsonb_build_object('ok', false, 'reason', 'ya_tienes');
  end if;
  if length(v_nombre) < 3 then
    return jsonb_build_object('ok', false, 'reason', 'nombre_corto');
  end if;
  if exists (select 1 from public.rebanos x where x.grupo = v_grupo and lower(x.nombre) = lower(v_nombre)) then
    return jsonb_build_object('ok', false, 'reason', 'nombre_usado');
  end if;
  insert into public.rebanos (nombre, codigo, grupo, dueno)
  values (v_nombre, public._rebano_codigo(), v_grupo, me) returning id into nuevo;
  insert into public.rebano_miembros (rebano_id, user_id) values (nuevo, me);
  delete from public.rebano_invitaciones where user_id = me;
  return jsonb_build_object('ok', true, 'id', nuevo);
end;
$$;

-- Entrar a un rebaño: con su código o aceptando una invitación.
create or replace function public._rebano_entrar(me uuid, p_rebano bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rebanos;
begin
  select * into r from public.rebanos where id = p_rebano for update;
  if not found or r.grupo <> public._grupo_edad(me) then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  if public._rebano_de(me) is not null then
    return jsonb_build_object('ok', false, 'reason', 'ya_tienes');
  end if;
  if (select count(*) from public.rebano_miembros where rebano_id = r.id)
     >= coalesce((public._rebano_cfg() ->> 'max_miembros')::integer, 20) then
    return jsonb_build_object('ok', false, 'reason', 'lleno');
  end if;
  insert into public.rebano_miembros (rebano_id, user_id) values (r.id, me);
  delete from public.rebano_invitaciones where user_id = me;
  return jsonb_build_object('ok', true, 'id', r.id, 'nombre', r.nombre);
end;
$$;
revoke execute on function public._rebano_entrar(uuid, bigint) from public, anon, authenticated;

create or replace function public.rebano_unirse(p_codigo text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  limpio text := regexp_replace(upper(regexp_replace(coalesce(p_codigo, ''), '[^A-Za-z0-9]', '', 'g')), '^REB', '');
  id_rebano bigint;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  select id into id_rebano from public.rebanos where codigo = 'REB-' || limpio;
  if id_rebano is null then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  return public._rebano_entrar(auth.uid(), id_rebano);
end;
$$;

-- Invitar a un jugador (cualquiera del rebaño puede invitar).
create or replace function public.rebano_invitar(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb bigint := public._rebano_de(auth.uid());
begin
  if me is null or reb is null then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  if not public._mismo_grupo(me, p_user) then
    return jsonb_build_object('ok', false, 'reason', 'other_group');
  end if;
  if public._rebano_de(p_user) is not null then
    return jsonb_build_object('ok', false, 'reason', 'ya_tiene');
  end if;
  insert into public.rebano_invitaciones (rebano_id, user_id, de) values (reb, p_user, me)
  on conflict (rebano_id, user_id) do update set de = excluded.de, creada = now();
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.rebano_responder(p_rebano bigint, p_aceptar boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if not exists (select 1 from public.rebano_invitaciones where rebano_id = p_rebano and user_id = me) then
    return jsonb_build_object('ok', false, 'reason', 'sin_invitacion');
  end if;
  if not p_aceptar then
    delete from public.rebano_invitaciones where rebano_id = p_rebano and user_id = me;
    return jsonb_build_object('ok', true);
  end if;
  return public._rebano_entrar(me, p_rebano);
end;
$$;

create or replace function public.rebano_salir()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public._rebano_de(auth.uid()) is null then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  perform public._rebano_quitar(auth.uid());
  return jsonb_build_object('ok', true);
end;
$$;

-- El pastor (dueño) saca a un miembro o le pasa el mando.
create or replace function public.rebano_sacar(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(auth.uid());
begin
  if reb is null or p_user = auth.uid()
     or (select dueno from public.rebanos where id = reb) <> auth.uid()
     or public._rebano_de(p_user) is distinct from reb then
    return jsonb_build_object('ok', false, 'reason', 'no_puedes');
  end if;
  perform public._rebano_quitar(p_user);
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.rebano_pasar_mando(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(auth.uid());
begin
  if reb is null or (select dueno from public.rebanos where id = reb) <> auth.uid()
     or public._rebano_de(p_user) is distinct from reb then
    return jsonb_build_object('ok', false, 'reason', 'no_puedes');
  end if;
  update public.rebanos set dueno = p_user where id = reb;
  return jsonb_build_object('ok', true);
end;
$$;

-- Ranking de rebaños de mi liga: los primeros 100 y el puesto del mío.
create or replace function public.rebano_ranking()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with lista as (
    select r.*, rank() over (order by r.perlas desc) as puesto,
      (select count(*) from public.rebano_miembros m where m.rebano_id = r.id) as miembros
    from public.rebanos r
    where r.grupo = public._grupo_edad(auth.uid())
  )
  select jsonb_build_object(
    'rangos', public._rebano_cfg() -> 'rangos',
    'lista', coalesce((
      select jsonb_agg(jsonb_build_object(
        'puesto', l.puesto, 'id', l.id, 'nombre', l.nombre, 'perlas', l.perlas,
        'rango', public._rebano_rango(l.perlas), 'miembros', l.miembros,
        'es_mio', l.id = public._rebano_de(auth.uid())) order by l.puesto, l.nombre)
      from (select * from lista order by puesto limit 100) l), '[]'::jsonb),
    'mio', (select jsonb_build_object('puesto', l.puesto, 'perlas', l.perlas)
            from lista l where l.id = public._rebano_de(auth.uid())))
  where auth.uid() is not null;
$$;

do $$
declare f text;
begin
  foreach f in array array['rebano_mio()', 'rebano_crear(text)', 'rebano_unirse(text)',
                           'rebano_invitar(uuid)', 'rebano_responder(bigint, boolean)',
                           'rebano_salir()', 'rebano_sacar(uuid)', 'rebano_pasar_mando(uuid)',
                           'rebano_ranking()'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
