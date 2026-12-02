-- Control desde el servidor (etapa 1).
--  * Avisos con ventanas de varias páginas (la ovejita, dibujos, botones que
--    llevan a un lugar del juego) y un regalo que se cobra una sola vez.
--  * La hora del servidor, para que la app avise si el teléfono está mal.
--  * Solicitudes de amistad e invitaciones al rebaño: se pueden cancelar, un
--    rechazo espera unas horas antes de poder repetir, un tope por día, y al
--    cancelar se borra el aviso del otro.

-- ---------------------------------------------------------------------------
-- Avisos con páginas y regalo.
alter table public.anuncios
  add column pasos jsonb check (pasos is null or jsonb_typeof(pasos) = 'array'),
  add column regalo jsonb check (regalo is null or jsonb_typeof(regalo) = 'object');

create table public.anuncio_regalos (
  anuncio_id bigint not null references public.anuncios (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  cobrado timestamptz not null default now(),
  primary key (anuncio_id, user_id)
);
alter table public.anuncio_regalos enable row level security;
revoke all on public.anuncio_regalos from anon, authenticated;

create or replace function public.anuncios_activos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id, 'titulo', a.titulo, 'texto', a.texto, 'imagen', a.imagen, 'hasta', a.hasta,
    'guia', a.guia, 'abrir', a.abrir, 'pasos', a.pasos, 'regalo', a.regalo,
    'cobrado', exists (select 1 from public.anuncio_regalos r
                       where r.anuncio_id = a.id and r.user_id = auth.uid()))
    order by a.desde desc), '[]'::jsonb)
  from public.anuncios a
  where now() between a.desde and a.hasta
    and (a.edades is null or cardinality(a.edades) = 0
         or (select p.age_group from public.profiles p where p.user_id = auth.uid()) = any (a.edades))
    and not exists (select 1 from public.anuncios_cerrados c
                    where c.anuncio_id = a.id and c.user_id = auth.uid());
$$;

-- Cobrar el regalo de un aviso (una vez por jugador, mientras está activo).
create or replace function public.anuncio_regalo(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.anuncios;
  g jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into a from public.anuncios
  where id = p_id and now() between desde and hasta and regalo is not null
    and (edades is null or cardinality(edades) = 0
         or (select p.age_group from public.profiles p where p.user_id = auth.uid()) = any (edades));
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  insert into public.anuncio_regalos (anuncio_id, user_id) values (p_id, auth.uid())
  on conflict do nothing;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'ya_cobrado');
  end if;
  g := jsonb_build_object(
    'espigas', greatest(0, coalesce((a.regalo ->> 'espigas')::integer, 0)),
    'talentos', greatest(0, coalesce((a.regalo ->> 'talentos')::integer, 0)),
    'lamparas', greatest(0, coalesce((a.regalo ->> 'lamparas')::integer, 0)));
  return jsonb_build_object('ok', true, 'regalo', g)
    || public.give_rewards(0, (g ->> 'espigas')::integer, (g ->> 'talentos')::integer,
                           (g ->> 'lamparas')::integer);
end;
$$;
revoke execute on function public.anuncio_regalo(bigint) from public, anon;
grant execute on function public.anuncio_regalo(bigint) to authenticated;

-- ---------------------------------------------------------------------------
-- Hora del servidor (la app compara con la del teléfono).
insert into public.app_config (key, value)
  values ('reloj', '{"tolerancia_min": 5}'::jsonb)
  on conflict (key) do nothing;

create or replace function public.hora_servidor()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'ahora', now(),
    'tolerancia_min', coalesce((select (value ->> 'tolerancia_min')::integer
                                from public.app_config where key = 'reloj'), 5));
$$;
revoke execute on function public.hora_servidor() from public;
grant execute on function public.hora_servidor() to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Envíos: solicitudes de amistad e invitaciones al rebaño.
insert into public.app_config (key, value)
  values ('envios', '{"rechazo_horas": 24, "por_dia": 20}'::jsonb)
  on conflict (key) do nothing;

-- Quién rechazó a quién (hasta cuándo no se puede repetir).
create table public.envio_rechazos (
  de uuid not null references auth.users (id) on delete cascade,
  para uuid not null references auth.users (id) on delete cascade,
  tipo text not null check (tipo in ('amistad', 'rebano')),
  hasta timestamptz not null,
  primary key (de, para, tipo)
);
alter table public.envio_rechazos enable row level security;
revoke all on public.envio_rechazos from anon, authenticated;

-- Lo que mandó cada uno (para el tope por día).
create table public.envio_log (
  id bigint generated always as identity primary key,
  de uuid not null references auth.users (id) on delete cascade,
  tipo text not null,
  creado timestamptz not null default now()
);
create index envio_log_de on public.envio_log (de, creado);
alter table public.envio_log enable row level security;
revoke all on public.envio_log from anon, authenticated;

create or replace function public._envios_cfg(p_clave text, p_defecto integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select (value ->> p_clave)::integer from public.app_config where key = 'envios'), p_defecto);
$$;
revoke execute on function public._envios_cfg(text, integer) from public, anon, authenticated;

-- ¿Puede mandar uno más? (null si sí; si no, el motivo con su hora)
create or replace function public._envio_puede(p_de uuid, p_para uuid, p_tipo text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  h timestamptz;
begin
  select hasta into h from public.envio_rechazos
  where de = p_de and para = p_para and tipo = p_tipo and hasta > now();
  if found then
    return jsonb_build_object('ok', false, 'reason', 'rechazo', 'libre_desde', h);
  end if;
  if (select count(*) from public.envio_log
      where de = p_de and creado > now() - interval '1 day') >= public._envios_cfg('por_dia', 20) then
    return jsonb_build_object('ok', false, 'reason', 'limite_dia');
  end if;
  return null;
end;
$$;
revoke execute on function public._envio_puede(uuid, uuid, text) from public, anon, authenticated;

create or replace function public.send_friend_request(p_to uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  no jsonb;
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
    return jsonb_build_object('ok', true, 'friend', 'friends', 'nuevo', true);
  end if;
  if exists (select 1 from public.friendships
             where (requester = me and addressee = p_to) or (requester = p_to and addressee = me)) then
    return jsonb_build_object('ok', true, 'nuevo', false, 'friend',
      case when public.are_friends(me, p_to) then 'friends' else 'sent' end);
  end if;
  no := public._envio_puede(me, p_to, 'amistad');
  if no is not null then
    return no;
  end if;
  insert into public.friendships (requester, addressee) values (me, p_to)
  on conflict do nothing;
  insert into public.envio_log (de, tipo) values (me, 'amistad');
  return jsonb_build_object('ok', true, 'nuevo', true, 'friend', 'sent');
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
    if found then
      insert into public.envio_rechazos (de, para, tipo, hasta)
      values (p_from, me, 'amistad', now() + make_interval(hours => public._envios_cfg('rechazo_horas', 24)))
      on conflict (de, para, tipo) do update set hasta = excluded.hasta;
      return jsonb_build_object('ok', true);
    end if;
  end if;
  return jsonb_build_object('ok', found);
end;
$$;

-- Cancelar una solicitud que mandé (y borrar el aviso del otro).
create or replace function public.cancelar_solicitud(p_to uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  delete from public.friendships where requester = me and addressee = p_to and status = 'pending';
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  delete from public.avisos where user_id = p_to and tipo = 'amistad' and datos ->> 'de' = me::text;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.cancelar_solicitud(uuid) from public, anon;
grant execute on function public.cancelar_solicitud(uuid) to authenticated;

create or replace function public.rebano_invitar(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb bigint := public._rebano_de(auth.uid());
  no jsonb;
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
  if exists (select 1 from public.rebano_invitaciones where rebano_id = reb and user_id = p_user) then
    return jsonb_build_object('ok', false, 'reason', 'ya_invitado');
  end if;
  no := public._envio_puede(me, p_user, 'rebano');
  if no is not null then
    return no;
  end if;
  insert into public.rebano_invitaciones (rebano_id, user_id, de) values (reb, p_user, me)
  on conflict (rebano_id, user_id) do nothing;
  insert into public.envio_log (de, tipo) values (me, 'rebano');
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
  inv record;
begin
  select * into inv from public.rebano_invitaciones where rebano_id = p_rebano and user_id = me;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'sin_invitacion');
  end if;
  if not p_aceptar then
    delete from public.rebano_invitaciones where rebano_id = p_rebano and user_id = me;
    insert into public.envio_rechazos (de, para, tipo, hasta)
    values (inv.de, me, 'rebano', now() + make_interval(hours => public._envios_cfg('rechazo_horas', 24)))
    on conflict (de, para, tipo) do update set hasta = excluded.hasta;
    return jsonb_build_object('ok', true);
  end if;
  return public._rebano_entrar(me, p_rebano);
end;
$$;

-- Cancelar una invitación de mi rebaño (y borrar el aviso del otro).
create or replace function public.rebano_cancelar_invitacion(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(auth.uid());
begin
  delete from public.rebano_invitaciones where rebano_id = reb and user_id = p_user;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  delete from public.avisos
  where user_id = p_user and tipo = 'rebano_invitacion' and (datos ->> 'rebano_id')::bigint = reb;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.rebano_cancelar_invitacion(uuid) from public, anon;
grant execute on function public.rebano_cancelar_invitacion(uuid) to authenticated;

-- Lo que mandé y sigue pendiente, y los rechazos con su espera.
create or replace function public.mis_envios()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'amistad', coalesce((
      select jsonb_agg(jsonb_build_object('pid', f.addressee, 'nombre', public._desafio_nombre(f.addressee))
                       order by f.addressee)
      from public.friendships f
      where f.requester = auth.uid() and f.status = 'pending'), '[]'::jsonb),
    'rebano', coalesce((
      select jsonb_agg(jsonb_build_object('pid', i.user_id, 'nombre', public._desafio_nombre(i.user_id))
                       order by i.user_id)
      from public.rebano_invitaciones i
      where i.rebano_id = public._rebano_de(auth.uid())), '[]'::jsonb),
    'rechazos', coalesce((
      select jsonb_agg(jsonb_build_object('pid', r.para, 'tipo', r.tipo, 'hasta', r.hasta))
      from public.envio_rechazos r
      where r.de = auth.uid() and r.hasta > now()), '[]'::jsonb))
  where auth.uid() is not null;
$$;
revoke execute on function public.mis_envios() from public, anon;
grant execute on function public.mis_envios() to authenticated;

-- ¿Lo que dice un aviso sigue en pie? (una invitación cancelada, no)
create or replace function public.aviso_vigente(p_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case a.tipo
    when 'amistad' then exists (
      select 1 from public.friendships f
      where f.requester = (a.datos ->> 'de')::uuid and f.addressee = a.user_id and f.status = 'pending')
    when 'rebano_invitacion' then exists (
      select 1 from public.rebano_invitaciones i
      where i.rebano_id = (a.datos ->> 'rebano_id')::bigint and i.user_id = a.user_id)
    else true end
  from public.avisos a
  where a.id = p_id and a.user_id = auth.uid();
$$;
revoke execute on function public.aviso_vigente(bigint) from public, anon;
grant execute on function public.aviso_vigente(bigint) to authenticated;

-- ---------------------------------------------------------------------------
-- Textos de «no se puede» (se cambian en mensajes_servidor, sin compilar).
insert into public.mensajes_servidor (motivo, texto) values
  ('rechazo', 'No aceptó tu pedido. Podrás volver a intentarlo más tarde.'),
  ('limite_dia', 'Ya mandaste muchas solicitudes hoy. Vuelve a intentar mañana.'),
  ('ya_invitado', 'Ya tiene una invitación tuya pendiente. Espera a que responda.'),
  ('no_existe', 'Esto ya no está disponible.'),
  ('aviso_vencido', 'Esta invitación ya no está disponible.'),
  ('ya_respondida', 'Esa pregunta ya la respondiste.'),
  ('partida_llena', 'Ya respondiste todas las preguntas de esta partida.'),
  ('muy_rapido', 'Terminaste demasiado rápido. Juega la partida completa.'),
  ('juego_invalido', 'Este juego no existe.'),
  ('pin_requerido', 'Para cambiar la edad, primero un adulto tiene que crear un PIN en Ajustes.'),
  ('espera', 'La edad se cambió hace poco. Podrás cambiarla de nuevo en unos días.'),
  ('sin_conexion_desafio', 'Necesitas conexión a internet para desafiar.'),
  ('hora_titulo', 'La hora de tu teléfono no es correcta'),
  ('hora_texto', 'Para jugar, pon la fecha y la hora automáticas en los ajustes de tu teléfono.')
on conflict (motivo) do nothing;
