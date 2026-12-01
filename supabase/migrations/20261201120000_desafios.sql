-- Modo desafío (Trivia y Girar) entre amigos, por turnos.
--
-- El que desafía juega primero: responde preguntas hasta el primer error
-- (o hasta el máximo), con reloj por pregunta. Después le llega al amigo,
-- que juega las mismas preguntas en el mismo orden. Gana quien acierta más.
-- Las preguntas se sirven de a una y el servidor mide el tiempo: la
-- respuesta correcta nunca llega al teléfono antes de responder.
--
-- Premios: el que pierde gana espigas y talentos según cuánto acertó
-- (comparado con el ganador); el ganador se lleva 1 perla y lo mismo que el
-- perdedor. En empate, los dos ganan espigas, talentos y una lámpara, sin
-- perla. Abandonar es perder. Las perlas ganadas nunca bajan (gastarlas no
-- resta del total): con ellas se sube de liga.
--
-- Límites: hasta 3 desafíos propios esperando, el mismo par una vez cada
-- 24 h, 6 h de espera si el amigo rechazó, y el desafío vence a las 24 h.
-- Todo está en app_config ('desafios'), para ajustarlo sin compilar.

insert into public.app_config (key, value) values ('desafios', '{
  "preguntas_max": 30,
  "segundos": 10,
  "segundos_ninos": 20,
  "gracia": 3,
  "vence_horas": 24,
  "cola_max": 3,
  "mismo_amigo_horas": 24,
  "rechazo_horas": 6,
  "premios": {
    "cero": {"espigas": 2, "talentos": 1},
    "poco": {"espigas": 5, "talentos": 2},
    "mitad": {"espigas": 10, "talentos": 5},
    "casi": {"espigas": 15, "talentos": 10},
    "empate": {"espigas": 10, "talentos": 5, "lamparas": 1}
  }
}')
on conflict (key) do nothing;

create table public.desafios (
  id bigserial primary key,
  juego text not null check (juego in ('trivia', 'girar')),
  retador uuid not null references auth.users (id) on delete cascade,
  rival uuid not null references auth.users (id) on delete cascade,
  preguntas bigint[] not null,
  categorias text[] not null,
  -- retador: juega el que desafió; esperando: le toca al amigo; rival: el
  -- amigo está jugando; y los finales.
  estado text not null default 'retador'
    check (estado in ('retador', 'esperando', 'rival', 'terminado', 'rechazado', 'vencido', 'anulado')),
  retador_aciertos integer not null default 0,
  rival_aciertos integer not null default 0,
  abandono uuid,
  ganador uuid,
  empate boolean not null default false,
  premio_retador jsonb,
  premio_rival jsonb,
  cobrado_retador boolean not null default false,
  cobrado_rival boolean not null default false,
  creado timestamptz not null default now(),
  enviado timestamptz,
  vence timestamptz,
  terminado timestamptz,
  check (retador <> rival)
);
create index desafios_retador on public.desafios (retador, creado desc);
create index desafios_rival on public.desafios (rival, creado desc);
alter table public.desafios enable row level security;
-- Sin políticas: solo se usa por las funciones de abajo.

-- Cada pregunta servida a cada jugador: cuándo se mostró y qué respondió.
create table public.desafio_turnos (
  desafio_id bigint not null references public.desafios (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  idx integer not null,
  pregunta_id bigint not null,
  servida timestamptz not null default now(),
  opcion smallint,
  correcta boolean,
  respondida timestamptz,
  primary key (desafio_id, user_id, idx)
);
alter table public.desafio_turnos enable row level security;

-- Perlas: 'ganadas' (total histórico, define la liga) y 'saldo' (para
-- gastar). Gastar nunca baja las ganadas.
create table public.perlas (
  user_id uuid primary key references auth.users (id) on delete cascade,
  ganadas integer not null default 0 check (ganadas >= 0),
  saldo integer not null default 0 check (saldo >= 0),
  updated_at timestamptz not null default now()
);
alter table public.perlas enable row level security;

-- ---------------------------------------------------------------------------
-- Ayudas internas
-- ---------------------------------------------------------------------------

create or replace function public._desafio_cfg()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value from public.app_config where key = 'desafios'), '{}'::jsonb);
$$;

-- Segundos por pregunta para un jugador (los niños leen más despacio).
create or replace function public._desafio_segundos(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select case when p.age_group in ('kids_3_6', 'kids_7_11')
              then coalesce((public._desafio_cfg() ->> 'segundos_ninos')::integer, 20)
              else coalesce((public._desafio_cfg() ->> 'segundos')::integer, 10) end
  from public.profiles p where p.user_id = p_user;
$$;

create or replace function public._desafio_nombre(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24)
  from public.profiles p left join public.mascots m using (user_id)
  where p.user_id = p_user;
$$;

-- Premio del que pierde según sus aciertos comparados con los del ganador.
create or replace function public._desafio_premio(p_perdedor integer, p_ganador integer)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select public._desafio_cfg() -> 'premios' -> case
    when p_perdedor <= 0 then 'cero'
    when p_perdedor::numeric < p_ganador * 0.5 then 'poco'
    when p_perdedor::numeric < p_ganador * 0.8 then 'mitad'
    else 'casi' end;
$$;

create or replace function public._desafio_perla(p_user uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.perlas (user_id, ganadas, saldo) values (p_user, 1, 1)
  on conflict (user_id) do update
    set ganadas = public.perlas.ganadas + 1, saldo = public.perlas.saldo + 1, updated_at = now();
$$;

-- Cierra el desafío: decide ganador, guarda premios y da la perla.
create or replace function public._desafio_resolver(p_id bigint, p_abandono uuid default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  premio jsonb;
  v_ganador uuid;
begin
  select * into d from public.desafios where id = p_id for update;
  if d.estado in ('terminado', 'rechazado', 'vencido', 'anulado') then
    return;
  end if;
  if p_abandono is not null then
    v_ganador := case when p_abandono = d.retador then d.rival else d.retador end;
    premio := public._desafio_premio(0, 1) || '{"perla": 1}';
    update public.desafios set
      estado = 'terminado', terminado = now(), abandono = p_abandono, ganador = v_ganador,
      premio_retador = case when v_ganador = d.retador then premio else null end,
      premio_rival = case when v_ganador = d.rival then premio else null end,
      cobrado_retador = v_ganador <> d.retador,
      cobrado_rival = v_ganador <> d.rival
    where id = p_id;
    perform public._desafio_perla(v_ganador);
    return;
  end if;
  if d.retador_aciertos = d.rival_aciertos then
    premio := public._desafio_cfg() -> 'premios' -> 'empate';
    update public.desafios set
      estado = 'terminado', terminado = now(), empate = true,
      premio_retador = premio, premio_rival = premio
    where id = p_id;
    return;
  end if;
  v_ganador := case when d.retador_aciertos > d.rival_aciertos then d.retador else d.rival end;
  premio := public._desafio_premio(least(d.retador_aciertos, d.rival_aciertos),
                                   greatest(d.retador_aciertos, d.rival_aciertos));
  update public.desafios set
    estado = 'terminado', terminado = now(), ganador = v_ganador,
    premio_retador = premio || case when v_ganador = d.retador then '{"perla": 1}'::jsonb else '{}'::jsonb end,
    premio_rival = premio || case when v_ganador = d.rival then '{"perla": 1}'::jsonb else '{}'::jsonb end
  where id = p_id;
  perform public._desafio_perla(v_ganador);
end;
$$;

-- Termina el turno de un jugador (por error, tiempo o máximo).
create or replace function public._desafio_fin_turno(p_id bigint, p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.desafios;
begin
  select * into d from public.desafios where id = p_id for update;
  if d.estado = 'retador' and p_user = d.retador then
    update public.desafios set
      estado = 'esperando', enviado = now(),
      vence = now() + make_interval(hours => coalesce((public._desafio_cfg() ->> 'vence_horas')::integer, 24))
    where id = p_id;
  elsif d.estado = 'rival' and p_user = d.rival then
    perform public._desafio_resolver(p_id);
  end if;
end;
$$;

-- Ordena lo atrasado de los desafíos de un jugador: preguntas que se
-- quedaron sin responder (el reloj ya pasó: cuentan como error), desafíos
-- vencidos y turnos que nunca se terminaron.
create or replace function public._desafio_barrer(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t record;
  gracia integer := coalesce((public._desafio_cfg() ->> 'gracia')::integer, 3);
begin
  for t in
    select dt.desafio_id, dt.user_id, dt.idx
    from public.desafio_turnos dt
    join public.desafios d on d.id = dt.desafio_id
    where (d.retador = p_user or d.rival = p_user)
      and d.estado in ('retador', 'rival')
      and dt.respondida is null
      and dt.servida + make_interval(secs => public._desafio_segundos(dt.user_id) + gracia) < now()
  loop
    update public.desafio_turnos set correcta = false, respondida = now()
      where desafio_id = t.desafio_id and user_id = t.user_id and idx = t.idx;
    perform public._desafio_fin_turno(t.desafio_id, t.user_id);
  end loop;

  update public.desafios set estado = 'vencido', terminado = now()
    where (retador = p_user or rival = p_user) and estado = 'esperando' and vence < now();

  -- El retador empezó pero nunca respondió nada en 2 horas: se anula.
  update public.desafios d set estado = 'anulado', terminado = now()
    where (d.retador = p_user or d.rival = p_user) and d.estado = 'retador'
      and d.creado < now() - interval '2 hours'
      and not exists (select 1 from public.desafio_turnos dt where dt.desafio_id = d.id);
end;
$$;

revoke execute on function public._desafio_cfg() from public, anon, authenticated;
revoke execute on function public._desafio_segundos(uuid) from public, anon, authenticated;
revoke execute on function public._desafio_nombre(uuid) from public, anon, authenticated;
revoke execute on function public._desafio_premio(integer, integer) from public, anon, authenticated;
revoke execute on function public._desafio_perla(uuid) from public, anon, authenticated;
revoke execute on function public._desafio_resolver(bigint, uuid) from public, anon, authenticated;
revoke execute on function public._desafio_fin_turno(bigint, uuid) from public, anon, authenticated;
revoke execute on function public._desafio_barrer(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Para la app
-- ---------------------------------------------------------------------------

-- Amigos para desafiar en un juego: perlas (para la liga) y si se puede
-- desafiar ahora o desde cuándo.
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
  order by 2;
end;
$$;

-- Crea un desafío. El que desafía juega primero (su turno empieza ya).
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
  if not public.are_friends(me, p_rival) then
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

-- Pregunta actual de mi turno. Si ya había una servida, devuelve la misma
-- con el tiempo que le queda (pedirla de nuevo no reinicia el reloj).
create or replace function public.desafio_pregunta(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
  t public.desafio_turnos;
  q public.trivia_questions;
  seg integer := public._desafio_segundos(auth.uid());
  maximo integer;
  hechas integer;
  aciertos integer;
begin
  perform public._desafio_barrer(me);
  select * into d from public.desafios where id = p_id for update;
  if not found or me not in (d.retador, d.rival) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if d.estado = 'esperando' and me = d.rival then
    update public.desafios set estado = 'rival' where id = p_id returning * into d;
  end if;
  if not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn', 'estado', d.estado);
  end if;
  maximo := coalesce(array_length(d.preguntas, 1), 0);
  aciertos := case when me = d.retador then d.retador_aciertos else d.rival_aciertos end;

  select * into t from public.desafio_turnos
    where desafio_id = p_id and user_id = me and respondida is null
    order by idx desc limit 1;
  if not found then
    select count(*) into hechas from public.desafio_turnos where desafio_id = p_id and user_id = me;
    if hechas >= maximo then
      perform public._desafio_fin_turno(p_id, me);
      return jsonb_build_object('ok', false, 'reason', 'done');
    end if;
    insert into public.desafio_turnos (desafio_id, user_id, idx, pregunta_id)
    values (p_id, me, hechas, d.preguntas[hechas + 1])
    returning * into t;
  end if;

  select * into q from public.trivia_questions where id = t.pregunta_id;
  return jsonb_build_object(
    'ok', true,
    'idx', t.idx,
    'numero', t.idx + 1,
    'maximo', maximo,
    'aciertos', aciertos,
    'pregunta', q.question,
    'opciones', to_jsonb(q.options),
    'categoria', d.categorias[t.idx + 1],
    'segundos', seg,
    'restante', greatest(0, seg - extract(epoch from (now() - t.servida)))::numeric(6, 1)
  );
end;
$$;

-- Responde la pregunta servida. Acierto a tiempo: sigue. Error o tiempo
-- vencido: termina el turno.
create or replace function public.desafio_responder(p_id bigint, p_idx integer, p_opcion integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
  t public.desafio_turnos;
  q public.trivia_questions;
  a_tiempo boolean;
  bien boolean;
  aciertos integer;
  fin boolean;
begin
  select * into d from public.desafios where id = p_id for update;
  if not found or not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn');
  end if;
  select * into t from public.desafio_turnos
    where desafio_id = p_id and user_id = me and idx = p_idx for update;
  if not found or t.respondida is not null then
    return jsonb_build_object('ok', false, 'reason', 'not_served');
  end if;
  select * into q from public.trivia_questions where id = t.pregunta_id;
  a_tiempo := t.servida + make_interval(secs => public._desafio_segundos(me)
                + coalesce((public._desafio_cfg() ->> 'gracia')::integer, 3)) >= now();
  bien := a_tiempo and p_opcion = q.correct_index;
  update public.desafio_turnos set opcion = p_opcion, correcta = bien, respondida = now()
    where desafio_id = p_id and user_id = me and idx = p_idx;

  if bien then
    if me = d.retador then
      update public.desafios set retador_aciertos = retador_aciertos + 1 where id = p_id
        returning retador_aciertos into aciertos;
    else
      update public.desafios set rival_aciertos = rival_aciertos + 1 where id = p_id
        returning rival_aciertos into aciertos;
    end if;
  else
    aciertos := case when me = d.retador then d.retador_aciertos else d.rival_aciertos end;
  end if;
  fin := not bien or p_idx + 1 >= coalesce(array_length(d.preguntas, 1), 0);
  if fin then
    perform public._desafio_fin_turno(p_id, me);
  end if;
  return jsonb_build_object(
    'ok', true,
    'correcta', bien,
    'a_tiempo', a_tiempo,
    'correct_index', q.correct_index,
    'explicacion', q.explanation,
    'referencia', q.reference,
    'aciertos', aciertos,
    'fin', fin
  ) || case when fin then public.desafio_ver(p_id) else '{}'::jsonb end;
end;
$$;

-- Salir en medio del turno: se pierde la partida y gana el otro.
create or replace function public.desafio_abandonar(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
begin
  select * into d from public.desafios where id = p_id for update;
  if not found or not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn');
  end if;
  perform public._desafio_resolver(p_id, me);
  return jsonb_build_object('ok', true) || public.desafio_ver(p_id);
end;
$$;

-- El amigo no quiere jugar: el desafío se cierra sin premios.
create or replace function public.desafio_rechazar(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.desafios set estado = 'rechazado', terminado = now()
    where id = p_id and rival = auth.uid() and estado = 'esperando';
  return jsonb_build_object('ok', found);
end;
$$;

-- Cobra mi premio de un desafío terminado (en mi partida actual).
create or replace function public.desafio_cobrar(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
  premio jsonb;
begin
  select * into d from public.desafios where id = p_id for update;
  if not found or d.estado <> 'terminado' or me not in (d.retador, d.rival) then
    return jsonb_build_object('ok', false, 'reason', 'not_finished');
  end if;
  if (me = d.retador and d.cobrado_retador) or (me = d.rival and d.cobrado_rival) then
    return jsonb_build_object('ok', false, 'reason', 'claimed');
  end if;
  premio := case when me = d.retador then d.premio_retador else d.premio_rival end;
  if me = d.retador then
    update public.desafios set cobrado_retador = true where id = p_id;
  else
    update public.desafios set cobrado_rival = true where id = p_id;
  end if;
  if premio is null then
    return jsonb_build_object('ok', true, 'premio', null);
  end if;
  return jsonb_build_object('ok', true, 'premio', premio)
    || public.give_rewards(0,
         coalesce((premio ->> 'espigas')::integer, 0),
         coalesce((premio ->> 'talentos')::integer, 0),
         coalesce((premio ->> 'lamparas')::integer, 0));
end;
$$;

-- Un desafío visto por mí. Los aciertos del otro se ven recién al terminar.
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
    'perlas', coalesce((select pe.ganadas from public.perlas pe where pe.user_id = auth.uid()), 0),
    'vence', d.vence,
    'creado', d.creado
  )
  from public.desafios d
  cross join lateral (select case when d.retador = auth.uid() then d.rival else d.retador end as uid) o
  left join public.profiles p on p.user_id = o.uid
  left join public.mascots m on m.user_id = o.uid
  where d.id = p_id and auth.uid() in (d.retador, d.rival);
$$;

-- Mis desafíos: los abiertos y los terminados de los últimos 7 días. Los
-- que todavía juega el que desafió no le aparecen al amigo.
create or replace function public.desafio_lista()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    return '[]'::jsonb;
  end if;
  perform public._desafio_barrer(me);
  return coalesce((
    select jsonb_agg(public.desafio_ver(d.id) order by d.creado desc)
    from public.desafios d
    where (d.retador = me or (d.rival = me and d.estado <> 'retador'))
      and (d.estado in ('retador', 'esperando', 'rival')
           or coalesce(d.terminado, d.creado) > now() - interval '7 days')
  ), '[]'::jsonb);
end;
$$;

-- Perfil de un jugador (de cualquiera, sea o no amigo): su ovejita con
-- accesorios, pasos, liga y victorias por juego. Las derrotas solo las ve
-- el mismo jugador.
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
  where p.user_id = p_user and auth.uid() is not null;
$$;

revoke all on function public.desafio_amigos(text) from public, anon;
revoke all on function public.desafio_crear(uuid, text) from public, anon;
revoke all on function public.desafio_pregunta(bigint) from public, anon;
revoke all on function public.desafio_responder(bigint, integer, integer) from public, anon;
revoke all on function public.desafio_abandonar(bigint) from public, anon;
revoke all on function public.desafio_rechazar(bigint) from public, anon;
revoke all on function public.desafio_cobrar(bigint) from public, anon;
revoke all on function public.desafio_ver(bigint) from public, anon;
revoke all on function public.desafio_lista() from public, anon;
revoke all on function public.perfil_jugador(uuid) from public, anon;
grant execute on function public.desafio_amigos(text) to authenticated;
grant execute on function public.desafio_crear(uuid, text) to authenticated;
grant execute on function public.desafio_pregunta(bigint) to authenticated;
grant execute on function public.desafio_responder(bigint, integer, integer) to authenticated;
grant execute on function public.desafio_abandonar(bigint) to authenticated;
grant execute on function public.desafio_rechazar(bigint) to authenticated;
grant execute on function public.desafio_cobrar(bigint) to authenticated;
grant execute on function public.desafio_ver(bigint) to authenticated;
grant execute on function public.desafio_lista() to authenticated;
grant execute on function public.perfil_jugador(uuid) to authenticated;
