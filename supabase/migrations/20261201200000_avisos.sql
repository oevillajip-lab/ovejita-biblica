-- Avisos dentro del juego (la campanita): invitaciones y pedidos de rebaño,
-- mensajes, amistad y desafíos. Se guardan al ocurrir (con disparadores), se
-- marcan como leídos (sin vuelta atrás) y se pueden borrar. Los de más de
-- 30 días se borran solos.

create table public.avisos (
  id bigserial primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  tipo text not null,
  titulo text not null,
  cuerpo text not null default '',
  datos jsonb not null default '{}'::jsonb,
  leido boolean not null default false,
  creado timestamptz not null default now()
);
create index avisos_usuario on public.avisos (user_id, creado desc);
alter table public.avisos enable row level security;
revoke all on public.avisos from anon, authenticated;

create or replace function public._aviso(p_user uuid, p_tipo text, p_titulo text, p_cuerpo text, p_datos jsonb default '{}')
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.avisos (user_id, tipo, titulo, cuerpo, datos)
  values (p_user, p_tipo, left(p_titulo, 80), left(coalesce(p_cuerpo, ''), 160), coalesce(p_datos, '{}'::jsonb));
$$;
revoke execute on function public._aviso(uuid, text, text, text, jsonb) from public, anon, authenticated;

-- Invitación a un rebaño.
create or replace function public._aviso_invitacion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._aviso(new.user_id, 'rebano_invitacion', 'Te invitaron a un rebaño',
    public._desafio_nombre(new.de) || ' te invita a «' ||
      (select nombre from public.rebanos where id = new.rebano_id) || '»',
    jsonb_build_object('rebano_id', new.rebano_id));
  return new;
end;
$$;
create trigger avisos_invitacion after insert on public.rebano_invitaciones
  for each row execute function public._aviso_invitacion();

-- Pedido para entrar: al pastor.
create or replace function public._aviso_solicitud()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rebanos;
begin
  select * into r from public.rebanos where id = new.rebano_id;
  perform public._aviso(r.dueno, 'rebano_solicitud', 'Quieren entrar a tu rebaño',
    public._desafio_nombre(new.user_id) || ' pidió entrar a «' || r.nombre || '»',
    jsonb_build_object('rebano_id', r.id));
  return new;
end;
$$;
create trigger avisos_solicitud after insert on public.rebano_solicitudes
  for each row execute function public._aviso_solicitud();

-- Mensajes: al amigo, o a todo el rebaño menos quien lo manda.
create or replace function public._aviso_mensaje()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  quien text := public._desafio_nombre(new.de);
  r record;
begin
  if new.para is not null then
    perform public._aviso(new.para, 'mensaje', quien || ' te escribió',
      public._mensaje_texto(new.clave, coalesce(public._grupo_edad(new.para), 'mayores')),
      jsonb_build_object('de', new.de));
  else
    for r in select rm.user_id from public.rebano_miembros rm
             where rm.rebano_id = new.rebano_id and rm.user_id <> new.de loop
      perform public._aviso(r.user_id, 'mensaje_rebano',
        quien || ' en «' || (select nombre from public.rebanos where id = new.rebano_id) || '»',
        public._mensaje_texto(new.clave, coalesce(public._grupo_edad(r.user_id), 'mayores')),
        jsonb_build_object('rebano_id', new.rebano_id));
    end loop;
  end if;
  return new;
end;
$$;
create trigger avisos_mensaje after insert on public.mensajes
  for each row execute function public._aviso_mensaje();

-- Amistad: pedido nuevo (al que lo recibe) y aceptado (al que lo pidió).
create or replace function public._aviso_amistad()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' and new.status = 'pending' then
    perform public._aviso(new.addressee, 'amistad', 'Solicitud de amistad',
      public._desafio_nombre(new.requester) || ' quiere ser tu amigo',
      jsonb_build_object('de', new.requester));
  elsif new.status = 'accepted' and (tg_op = 'INSERT' or old.status is distinct from 'accepted') then
    perform public._aviso(new.requester, 'amistad_aceptada', '¡Nuevo amigo!',
      public._desafio_nombre(new.addressee) || ' aceptó tu amistad',
      jsonb_build_object('de', new.addressee));
  end if;
  return new;
end;
$$;
create trigger avisos_amistad after insert or update of status on public.friendships
  for each row execute function public._aviso_amistad();

-- Desafíos: te desafiaron, te rechazaron y el resultado (a los dos).
create or replace function public._aviso_desafio()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  juego text := case new.juego
    when 'trivia' then 'Trivia' when 'girar' then '¡A girar!' when 'laberinto' then 'El laberinto'
    when 'memoria' then 'Memoria' when 'bloques' then 'Bloques del templo' else 'La honda de David' end;
  datos jsonb := jsonb_build_object('desafio_id', new.id);
  u uuid;
  otro uuid;
begin
  if new.estado = old.estado then
    return new;
  end if;
  if new.estado = 'esperando' then
    perform public._aviso(new.rival, 'desafio', '¡Te desafiaron!',
      public._desafio_nombre(new.retador) || ' te desafió a ' || juego, datos);
  elsif new.estado = 'rechazado' then
    perform public._aviso(new.retador, 'desafio_resultado', 'Desafío rechazado',
      public._desafio_nombre(new.rival) || ' no aceptó tu desafío de ' || juego, datos);
  elsif new.estado = 'terminado' then
    foreach u in array array[new.retador, new.rival] loop
      otro := case when u = new.retador then new.rival else new.retador end;
      perform public._aviso(u, 'desafio_resultado',
        case when new.empate then '¡Empate!' when new.ganador = u then '¡Ganaste una perla!'
             else 'Desafío terminado' end,
        case when new.empate then 'Empataron con ' || public._desafio_nombre(otro) || ' en ' || juego
             when new.ganador = u then 'Le ganaste a ' || public._desafio_nombre(otro) || ' en ' || juego
             else 'Ganó ' || public._desafio_nombre(otro) || ' en ' || juego end,
        datos);
    end loop;
  end if;
  return new;
end;
$$;
create trigger avisos_desafio after update of estado on public.desafios
  for each row execute function public._aviso_desafio();

revoke execute on function public._aviso_invitacion() from public, anon, authenticated;
revoke execute on function public._aviso_solicitud() from public, anon, authenticated;
revoke execute on function public._aviso_mensaje() from public, anon, authenticated;
revoke execute on function public._aviso_amistad() from public, anon, authenticated;
revoke execute on function public._aviso_desafio() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Para la app
-- ---------------------------------------------------------------------------
create or replace function public.avisos_lista()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;
  delete from public.avisos where user_id = auth.uid() and creado < now() - interval '30 days';
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', a.id, 'tipo', a.tipo, 'titulo', a.titulo, 'cuerpo', a.cuerpo,
      'datos', a.datos, 'leido', a.leido, 'creado', a.creado) order by a.creado desc)
    from (select * from public.avisos where user_id = auth.uid() order by creado desc limit 100) a
  ), '[]'::jsonb);
end;
$$;

create or replace function public.avisos_sin_leer()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer from public.avisos where user_id = auth.uid() and not leido;
$$;

-- Marca como leído uno (o todos si p_id es null). No se puede desmarcar.
create or replace function public.avisos_leer(p_id bigint default null)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  with h as (
    update public.avisos set leido = true
    where user_id = auth.uid() and not leido and (p_id is null or id = p_id)
    returning 1)
  select jsonb_build_object('ok', true, 'leidos', (select count(*) from h));
$$;

-- Borra uno (o, con p_id null, todos los ya leídos).
create or replace function public.avisos_borrar(p_id bigint default null)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  with h as (
    delete from public.avisos
    where user_id = auth.uid() and ((p_id is null and leido) or id = p_id)
    returning 1)
  select jsonb_build_object('ok', true, 'borrados', (select count(*) from h));
$$;

do $$
declare f text;
begin
  foreach f in array array['avisos_lista()', 'avisos_sin_leer()', 'avisos_leer(bigint)', 'avisos_borrar(bigint)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
