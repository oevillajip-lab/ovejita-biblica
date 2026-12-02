-- permite-borrar: mensajes_servidor
-- Rebaños y semillas (etapa 2).
--  * Retos de lectura del rebaño (3 a 7 días, uno por semana): cada
--    capítulo leído con el reloj del servidor da semillas según su largo; al
--    final, un examen con preguntas de esos libros; el ganador, una perla.
--  * Reto del día: un pasaje corto con su reloj, semillas extra.
--  * Semillas con topes por mes; títulos del rebaño; Liga de Sabiduría del
--    mes y general; ranking de semillas dentro del rebaño.
--  * Toques de ánimo entre compañeros.
--  * Progreso de la Biblia público o privado.
--  * Las perlas, desde el nivel 3; quien pierde a propósito una y otra vez
--    recibe avisos y después no puede desafiar por un tiempo.

-- ---------------------------------------------------------------------------
-- Configuración (se cambia sin compilar).
insert into public.app_config (key, value) values ('semillas', $${
  "_ayuda": "Semillas y retos del rebaño. Se cambian aquí, sin compilar.",
  "tope_mes": 10000,
  "palabras_por_semilla": 10,
  "reto": {"dias_min": 3, "dias_max": 7, "cada_dias": 7, "capitulos_max": 60,
           "examen_preguntas": 10, "examen_horas": 48, "semillas_por_acierto": 20,
           "min_participantes_perla": 3, "solo_mayores": true},
  "reto_dia": {"semillas": 100, "tope_mes": 2000, "segundos": 30},
  "toques": ["¡Fuerza!", "¡Ánimo, vos podés!", "¡Ayudá al rebaño!", "¡Te esperamos en el reto!"],
  "titulos": [
    {"nombre": "Sembradores", "desde": 0, "color": "gris"},
    {"nombre": "Cultivadores", "desde": 5000, "color": "verde"},
    {"nombre": "Cosechadores", "desde": 25000, "color": "azul"},
    {"nombre": "Sabios", "desde": 100000, "color": "violeta"},
    {"nombre": "Fieles", "desde": 300000, "color": "dorado"}
  ],
  "nivel_perlas": 3,
  "sanciones": {"dias_ventana": 30, "aviso": 2, "horas_24": 4, "dias_7": 6, "siempre": 9,
                "mismo_rival_dias": 7}
}$$::jsonb)
on conflict (key) do nothing;

create or replace function public._sem(p_ruta text[], p_defecto numeric)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select (c.value #>> p_ruta)::numeric
                   from public.app_config c where c.key = 'semillas'), p_defecto);
$$;
revoke execute on function public._sem(text[], numeric) from public, anon, authenticated;

create or replace function public._sem_si(p_ruta text[], p_defecto boolean)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select (c.value #>> p_ruta)::boolean
                   from public.app_config c where c.key = 'semillas'), p_defecto);
$$;
revoke execute on function public._sem_si(text[], boolean) from public, anon, authenticated;

-- Primer día del mes (hora de Paraguay).
create or replace function public._mes()
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select (date_trunc('month', now() at time zone 'America/Asuncion')) at time zone 'America/Asuncion';
$$;

-- ---------------------------------------------------------------------------
-- Semillas: cada una que se gana queda anotada (de quién, de qué rebaño).
create table public.semillas_log (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  rebano_id bigint references public.rebanos (id) on delete set null,
  origen text not null check (origen in ('reto', 'examen', 'dia')),
  cantidad integer not null check (cantidad > 0),
  creado timestamptz not null default now()
);
create index semillas_log_user on public.semillas_log (user_id, creado);
create index semillas_log_rebano on public.semillas_log (rebano_id, creado);
alter table public.semillas_log enable row level security;
revoke all on public.semillas_log from anon, authenticated;

-- Da semillas respetando los topes del mes. Devuelve las que dio.
create or replace function public._semillas_dar(p_user uuid, p_origen text, p_cantidad integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(p_user);
  usado integer;
  tope integer;
  dar integer;
begin
  if reb is null or p_cantidad <= 0 then
    return 0;
  end if;
  if p_origen = 'dia' then
    tope := public._sem('{reto_dia,tope_mes}', 2000)::integer;
    select coalesce(sum(cantidad), 0) into usado from public.semillas_log
      where user_id = p_user and origen = 'dia' and creado >= public._mes();
  else
    tope := public._sem('{tope_mes}', 10000)::integer;
    select coalesce(sum(cantidad), 0) into usado from public.semillas_log
      where user_id = p_user and origen <> 'dia' and creado >= public._mes();
  end if;
  dar := least(p_cantidad, greatest(0, tope - usado));
  if dar > 0 then
    insert into public.semillas_log (user_id, rebano_id, origen, cantidad)
      values (p_user, reb, p_origen, dar);
  end if;
  return dar;
end;
$$;
revoke execute on function public._semillas_dar(uuid, text, integer) from public, anon, authenticated;

-- Título de un rebaño según sus semillas de siempre.
create or replace function public._rebano_titulo(p_total bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select t from jsonb_array_elements(
      coalesce((select value -> 'titulos' from public.app_config where key = 'semillas'), '[]'::jsonb)) t
    where (t ->> 'desde')::bigint <= p_total
    order by (t ->> 'desde')::bigint desc limit 1),
    '{"nombre": "Sembradores", "color": "gris"}'::jsonb);
$$;
revoke execute on function public._rebano_titulo(bigint) from public, anon, authenticated;

-- Semillas de un rebaño: del mes (de los que siguen en él) y de siempre.
create or replace function public._rebano_semillas(p_rebano bigint, p_mes boolean)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(s.cantidad), 0)
  from public.semillas_log s
  where s.rebano_id = p_rebano
    and (not p_mes or (s.creado >= public._mes()
                       and exists (select 1 from public.rebano_miembros m
                                   where m.rebano_id = p_rebano and m.user_id = s.user_id)));
$$;
revoke execute on function public._rebano_semillas(bigint, boolean) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Perlas: desde el nivel 3.
create or replace function public._perla_ok(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.level_for_steps(coalesce((
    select pp.steps from public.player_progress pp
    where pp.user_id = p_user
      and pp.slot = case when (select p.age_group from public.profiles p where p.user_id = p_user)
                              in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end), 0))
         >= public._sem('{nivel_perlas}', 3);
$$;
revoke execute on function public._perla_ok(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Sospechas y sanciones de desafíos.
create table public.desafio_sospechas (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  desafio_id bigint references public.desafios (id) on delete set null,
  motivo text not null,
  creado timestamptz not null default now()
);
create index desafio_sospechas_user on public.desafio_sospechas (user_id, creado);
alter table public.desafio_sospechas enable row level security;
revoke all on public.desafio_sospechas from anon, authenticated;

create table public.sanciones (
  user_id uuid primary key references auth.users (id) on delete cascade,
  nivel integer not null default 0,
  hasta timestamptz,
  motivo text,
  actualizado timestamptz not null default now()
);
alter table public.sanciones enable row level security;
revoke all on public.sanciones from anon, authenticated;

-- Hasta cuándo no puede desafiar (null si puede).
create or replace function public._sancion_hasta(p_user uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select s.hasta from public.sanciones s where s.user_id = p_user and s.hasta > now();
$$;
revoke execute on function public._sancion_hasta(uuid) from public, anon, authenticated;

-- Anota una sospecha y, si se repite, avisa o sanciona.
create or replace function public._sospecha(p_user uuid, p_desafio bigint, p_motivo text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
  ventana interval := make_interval(days => public._sem('{sanciones,dias_ventana}', 30)::integer);
  nuevo integer := 0;
  v_hasta timestamptz;
  anterior integer;
begin
  insert into public.desafio_sospechas (user_id, desafio_id, motivo) values (p_user, p_desafio, p_motivo);
  select count(*) into n from public.desafio_sospechas where user_id = p_user and creado > now() - ventana;
  if n >= public._sem('{sanciones,siempre}', 9) then
    nuevo := 4; v_hasta := 'infinity';
  elsif n >= public._sem('{sanciones,dias_7}', 6) then
    nuevo := 3; v_hasta := now() + interval '7 days';
  elsif n >= public._sem('{sanciones,horas_24}', 4) then
    nuevo := 2; v_hasta := now() + interval '24 hours';
  elsif n >= public._sem('{sanciones,aviso}', 2) then
    nuevo := 1; v_hasta := null;
  end if;
  select nivel into anterior from public.sanciones where user_id = p_user;
  if nuevo > coalesce(anterior, 0) then
    insert into public.sanciones (user_id, nivel, hasta, motivo) values (p_user, nuevo, v_hasta, p_motivo)
    on conflict (user_id) do update set nivel = excluded.nivel, hasta = excluded.hasta,
      motivo = excluded.motivo, actualizado = now();
    perform public._aviso(p_user, 'sancion',
      case when nuevo = 1 then 'Actividad sospechosa en tu perfil'
           else 'No puedes desafiar por un tiempo' end,
      case when nuevo = 1
           then 'Vemos partidas que parecen perdidas a propósito. Concéntrate al jugar o no podrás seguir desafiando.'
           when nuevo = 4 then 'Por perder a propósito muchas veces, ya no puedes desafiar.'
           else 'Por perder a propósito varias veces, no puedes desafiar hasta el '
                || to_char(v_hasta at time zone 'America/Asuncion', 'DD/MM HH24:MI') || '.' end,
      jsonb_build_object('nivel', nuevo));
  end if;
end;
$$;
revoke execute on function public._sospecha(uuid, bigint, text) from public, anon, authenticated;

-- ¿El perdedor de este desafío perdió a propósito? Cero aciertos contra el
-- mismo ganador varias veces seguidas en pocos días.
create or replace function public._desafio_revisar(p_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  perdedor uuid;
  ceros integer;
begin
  select * into d from public.desafios where id = p_id;
  if d.ganador is null then
    return;
  end if;
  perdedor := case when d.ganador = d.retador then d.rival else d.retador end;
  if (case when perdedor = d.retador then d.retador_aciertos else d.rival_aciertos end) > 0 then
    return;
  end if;
  select count(*) into ceros from public.desafios x
  where x.estado = 'terminado' and x.ganador = d.ganador
    and perdedor in (x.retador, x.rival)
    and (case when perdedor = x.retador then x.retador_aciertos else x.rival_aciertos end) <= 0
    and x.terminado > now() - make_interval(days => public._sem('{sanciones,mismo_rival_dias}', 7)::integer);
  if ceros >= 2 then
    perform public._sospecha(perdedor, p_id, 'pierde_con_el_mismo');
  end if;
end;
$$;
revoke execute on function public._desafio_revisar(bigint) from public, anon, authenticated;

-- El desafío se resuelve como antes; la perla, solo desde el nivel 3; y se
-- revisa si alguien perdió a propósito.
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
  cmp integer;
  perla jsonb;
begin
  select * into d from public.desafios where id = p_id for update;
  if d.estado in ('terminado', 'rechazado', 'vencido', 'anulado') then
    return;
  end if;
  if p_abandono is not null then
    v_ganador := case when p_abandono = d.retador then d.rival else d.retador end;
    if public._desafio_jugo(p_id, p_abandono) then
      premio := public._desafio_premio(0, 1)
        || case when public._perla_ok(v_ganador) then '{"perla": 1}'::jsonb else '{}'::jsonb end;
    else
      premio := coalesce(public._desafio_cfg() -> 'premios' -> 'abandono', '{}'::jsonb);
    end if;
    update public.desafios set
      estado = 'terminado', terminado = now(), abandono = p_abandono, ganador = v_ganador,
      premio_retador = case when v_ganador = d.retador then premio else null end,
      premio_rival = case when v_ganador = d.rival then premio else null end,
      cobrado_retador = v_ganador <> d.retador,
      cobrado_rival = v_ganador <> d.rival
    where id = p_id;
    if premio ? 'perla' then
      perform public._desafio_perla(v_ganador);
    end if;
    return;
  end if;
  cmp := public._desafio_comparar(p_id);
  if cmp = 0 then
    premio := case when greatest(d.retador_aciertos, d.rival_aciertos) > 0
                   then public._desafio_cfg() -> 'premios' -> 'empate' end;
    update public.desafios set
      estado = 'terminado', terminado = now(), empate = true,
      premio_retador = premio, premio_rival = premio
    where id = p_id;
    return;
  end if;
  v_ganador := case when cmp > 0 then d.retador else d.rival end;
  premio := public._desafio_premio(least(d.retador_aciertos, d.rival_aciertos),
                                   greatest(d.retador_aciertos, d.rival_aciertos));
  perla := case when public._perla_ok(v_ganador) then '{"perla": 1}'::jsonb else '{}'::jsonb end;
  update public.desafios set
    estado = 'terminado', terminado = now(), ganador = v_ganador,
    premio_retador = premio || case when v_ganador = d.retador then perla else '{}'::jsonb end,
    premio_rival = premio || case when v_ganador = d.rival then perla else '{}'::jsonb end
  where id = p_id;
  if perla ? 'perla' then
    perform public._desafio_perla(v_ganador);
  end if;
  perform public._desafio_revisar(p_id);
end;
$$;

-- Desafiar: no si está sancionado.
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
  revancha bigint;
  r jsonb;
  sancion timestamptz := public._sancion_hasta(auth.uid());
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  if sancion is not null then
    return jsonb_build_object('ok', false, 'reason', 'sancionado', 'libre_desde', sancion);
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
  elsif amigo.estado = 'jugaron' and amigo.revancha_juego = p_juego then
    revancha := amigo.revancha_de;
  elsif amigo.estado in ('jugaron', 'rechazo') then
    return jsonb_build_object('ok', false, 'reason', amigo.estado, 'libre_desde', amigo.libre_desde,
                              'revancha_juego', amigo.revancha_juego);
  end if;
  if (select count(*) from public.desafios d
      where d.retador = me and d.estado in ('retador', 'esperando', 'rival'))
     >= coalesce((cfg ->> 'cola_max')::integer, 3) then
    return jsonb_build_object('ok', false, 'reason', 'queue_full');
  end if;

  r := public._desafio_nuevo(me, p_rival, p_juego);
  if revancha is not null and (r ->> 'ok')::boolean then
    update public.desafios set revancha_de = revancha where id = (r ->> 'id')::bigint;
    r := r || jsonb_build_object('revancha', true);
  end if;
  return r;
end;
$$;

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
  sancion timestamptz := public._sancion_hasta(auth.uid());
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  if sancion is not null then
    return jsonb_build_object('ok', false, 'reason', 'sancionado', 'libre_desde', sancion);
  end if;
  perform public._desafio_barrer(me);
  if not public._desafio_es_mini(p_juego)
     and (select age_group from public.profiles where user_id = me) = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  select coalesce((select ganadas from public.perlas
                   where user_id = me and grupo = public._grupo_edad(me)), 0) into mias;
  select p.user_id into elegido
  from public.profiles p
  left join public.presence pr on pr.user_id = p.user_id
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id <> me
    and (p.age_group <> 'kids_3_6' or public._desafio_es_mini(p_juego))
    and public._mismo_grupo(me, p.user_id)
    and public._sancion_hasta(p.user_id) is null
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

-- Mi estado (para la app): nivel para perlas y sanción.
create or replace function public.mi_estado_desafios()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'perlas_ok', public._perla_ok(auth.uid()),
    'nivel_perlas', public._sem('{nivel_perlas}', 3)::integer,
    'sancion_hasta', public._sancion_hasta(auth.uid()),
    'sancion_nivel', coalesce((select s.nivel from public.sanciones s where s.user_id = auth.uid()), 0))
  where auth.uid() is not null;
$$;
revoke execute on function public.mi_estado_desafios() from public, anon;
grant execute on function public.mi_estado_desafios() to authenticated;

-- ---------------------------------------------------------------------------
-- Retos de lectura del rebaño.
create table public.rebano_retos (
  id bigint generated always as identity primary key,
  rebano_id bigint not null references public.rebanos (id) on delete cascade,
  creador uuid not null references auth.users (id) on delete cascade,
  capitulos text[] not null,
  desde timestamptz not null default now(),
  hasta timestamptz not null,
  examen_hasta timestamptz not null,
  preguntas bigint[] not null default '{}',
  cancelado boolean not null default false,
  cerrado timestamptz,
  ganador uuid references auth.users (id) on delete set null
);
create index rebano_retos_rebano on public.rebano_retos (rebano_id, desde desc);
alter table public.rebano_retos enable row level security;
revoke all on public.rebano_retos from anon, authenticated;

create table public.reto_participantes (
  reto_id bigint not null references public.rebano_retos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  unido timestamptz not null default now(),
  leidos integer not null default 0,
  ultimo timestamptz,
  examen_aciertos integer not null default 0,
  examen_fin timestamptz,
  primary key (reto_id, user_id)
);
alter table public.reto_participantes enable row level security;
revoke all on public.reto_participantes from anon, authenticated;

create table public.reto_lecturas (
  reto_id bigint not null references public.rebano_retos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  ref text not null,
  creado timestamptz not null default now(),
  primary key (reto_id, user_id, ref)
);
alter table public.reto_lecturas enable row level security;
revoke all on public.reto_lecturas from anon, authenticated;

create table public.reto_examen (
  reto_id bigint not null references public.rebano_retos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  idx integer not null,
  pregunta_id bigint not null,
  servida timestamptz not null default now(),
  respondida timestamptz,
  correcta boolean,
  primary key (reto_id, user_id, idx)
);
alter table public.reto_examen enable row level security;
revoke all on public.reto_examen from anon, authenticated;

-- Los códigos de libro del banco de preguntas que valen para un libro.
create or replace function public._libros_alias(p_libro text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case p_libro
    when 'JOH' then array['JOH', 'JHN']
    when 'MAR' then array['MAR', 'MRK']
    when 'SOL' then array['SOL', 'SNG']
    else array[p_libro] end;
$$;

-- Cierra los retos de un rebaño cuyo examen ya terminó: elige al ganador y
-- le da la perla si se cumplen las condiciones.
create or replace function public._retos_cerrar(p_rebano bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rebano_retos;
  g record;
  n integer;
begin
  for r in
    select * from public.rebano_retos
    where rebano_id = p_rebano and cerrado is null and not cancelado and examen_hasta < now()
    for update
  loop
    select count(*) into n from public.reto_participantes where reto_id = r.id and leidos > 0;
    select p.user_id, m.unido into g
    from public.reto_participantes p
    left join public.rebano_miembros m on m.user_id = p.user_id and m.rebano_id = r.rebano_id
    where p.reto_id = r.id and p.leidos > 0
    order by p.leidos desc, p.examen_aciertos desc, p.ultimo asc nulls last
    limit 1;
    update public.rebano_retos set cerrado = now(), ganador = g.user_id where id = r.id;
    if g.user_id is not null then
      if n >= public._sem('{reto,min_participantes_perla}', 3)
         and g.unido is not null and g.unido < r.desde
         and public._perla_ok(g.user_id) then
        perform public._desafio_perla(g.user_id);
      end if;
      perform public._aviso(p.user_id, 'reto', 'Terminó el reto de lectura',
        '¡Ganó ' || public._desafio_nombre(g.user_id) || '! Mira el resultado en tu rebaño.',
        jsonb_build_object('reto_id', r.id))
      from public.reto_participantes p where p.reto_id = r.id;
    end if;
  end loop;
end;
$$;
revoke execute on function public._retos_cerrar(bigint) from public, anon, authenticated;

-- Crear un reto (solo el pastor, uno cada 7 días).
create or replace function public.reto_crear(p_capitulos text[], p_dias integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb public.rebanos;
  ultimo timestamptz;
  libros text[];
  ids bigint[];
  nuevo bigint;
  v_hasta timestamptz;
  cada interval := make_interval(days => public._sem('{reto,cada_dias}', 7)::integer);
begin
  select * into reb from public.rebanos where id = public._rebano_de(me);
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  if reb.dueno <> me then
    return jsonb_build_object('ok', false, 'reason', 'solo_pastor');
  end if;
  if public._sem_si('{reto,solo_mayores}', true) and reb.grupo <> 'mayores' then
    return jsonb_build_object('ok', false, 'reason', 'solo_mayores');
  end if;
  if p_dias is null or p_dias < public._sem('{reto,dias_min}', 3)
     or p_dias > public._sem('{reto,dias_max}', 7) then
    return jsonb_build_object('ok', false, 'reason', 'dias_invalidos');
  end if;
  if coalesce(cardinality(p_capitulos), 0) = 0
     or cardinality(p_capitulos) > public._sem('{reto,capitulos_max}', 60)
     or exists (select 1 from unnest(p_capitulos) c
                where public._segundos_capitulo(split_part(c, ':', 1),
                                                nullif(split_part(c, ':', 2), '')::integer) is null) then
    return jsonb_build_object('ok', false, 'reason', 'capitulos_invalidos');
  end if;
  select max(desde) into ultimo from public.rebano_retos where rebano_id = reb.id;
  if ultimo is not null and ultimo > now() - cada then
    return jsonb_build_object('ok', false, 'reason', 'espera_reto', 'libre_desde', ultimo + cada);
  end if;
  select array_agg(distinct a) into libros
    from unnest(p_capitulos) c, unnest(public._libros_alias(split_part(c, ':', 1))) a;
  select array_agg(id) into ids from (
    select q.id from public.trivia_questions q
    where q.enabled and q.book = any (libros)
      and q.format in ('opciones', 'verdadero_falso')
      and ('adults' = any (q.age_groups) or 'teens_12_17' = any (q.age_groups))
    order by random()
    limit public._sem('{reto,examen_preguntas}', 10)::integer) x;
  v_hasta := now() + make_interval(days => p_dias);
  insert into public.rebano_retos (rebano_id, creador, capitulos, hasta, examen_hasta, preguntas)
    values (reb.id, me,
            (select array_agg(distinct c) from unnest(p_capitulos) c),
            v_hasta, v_hasta + make_interval(hours => public._sem('{reto,examen_horas}', 48)::integer),
            coalesce(ids, '{}'))
    returning id into nuevo;
  insert into public.reto_participantes (reto_id, user_id) values (nuevo, me);
  perform public._aviso(m.user_id, 'reto', 'Nuevo reto de lectura',
    public._desafio_nombre(me) || ' creó un reto: ' || cardinality(p_capitulos) || ' capítulos en '
      || p_dias || ' días. ¡Únete!',
    jsonb_build_object('reto_id', nuevo))
  from public.rebano_miembros m where m.rebano_id = reb.id and m.user_id <> me;
  return jsonb_build_object('ok', true, 'id', nuevo);
end;
$$;
revoke execute on function public.reto_crear(text[], integer) from public, anon;
grant execute on function public.reto_crear(text[], integer) to authenticated;

-- Cambiar la duración (o los capítulos, si nadie leyó todavía).
create or replace function public.reto_editar(p_id bigint, p_dias integer, p_capitulos text[] default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebano_retos;
  v_hasta timestamptz;
begin
  select * into r from public.rebano_retos where id = p_id for update;
  if not found or (select dueno from public.rebanos where id = r.rebano_id) <> me then
    return jsonb_build_object('ok', false, 'reason', 'solo_pastor');
  end if;
  if r.cancelado or now() > r.hasta then
    return jsonb_build_object('ok', false, 'reason', 'reto_terminado');
  end if;
  if p_dias is null or p_dias < public._sem('{reto,dias_min}', 3)
     or p_dias > public._sem('{reto,dias_max}', 7)
     or r.desde + make_interval(days => p_dias) < now() then
    return jsonb_build_object('ok', false, 'reason', 'dias_invalidos');
  end if;
  if p_capitulos is not null then
    if exists (select 1 from public.reto_lecturas where reto_id = p_id) then
      return jsonb_build_object('ok', false, 'reason', 'ya_empezaron');
    end if;
    if coalesce(cardinality(p_capitulos), 0) = 0
       or cardinality(p_capitulos) > public._sem('{reto,capitulos_max}', 60)
       or exists (select 1 from unnest(p_capitulos) c
                  where public._segundos_capitulo(split_part(c, ':', 1),
                                                  nullif(split_part(c, ':', 2), '')::integer) is null) then
      return jsonb_build_object('ok', false, 'reason', 'capitulos_invalidos');
    end if;
  end if;
  v_hasta := r.desde + make_interval(days => p_dias);
  update public.rebano_retos set
    hasta = v_hasta,
    examen_hasta = v_hasta + make_interval(hours => public._sem('{reto,examen_horas}', 48)::integer),
    capitulos = coalesce((select array_agg(distinct c) from unnest(p_capitulos) c), capitulos)
  where id = p_id;
  perform public._aviso(p.user_id, 'reto', 'El reto de lectura cambió',
    'El pastor actualizó el reto. Míralo en tu rebaño.', jsonb_build_object('reto_id', p_id))
  from public.reto_participantes p where p.reto_id = p_id and p.user_id <> me;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.reto_editar(bigint, integer, text[]) from public, anon;
grant execute on function public.reto_editar(bigint, integer, text[]) to authenticated;

-- Cancelar (la espera de 7 días para el siguiente sigue corriendo).
create or replace function public.reto_cancelar(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebano_retos;
begin
  select * into r from public.rebano_retos where id = p_id for update;
  if not found or (select dueno from public.rebanos where id = r.rebano_id) <> me then
    return jsonb_build_object('ok', false, 'reason', 'solo_pastor');
  end if;
  if r.cancelado or r.cerrado is not null then
    return jsonb_build_object('ok', false, 'reason', 'reto_terminado');
  end if;
  update public.rebano_retos set cancelado = true where id = p_id;
  perform public._aviso(p.user_id, 'reto', 'Se canceló el reto de lectura',
    'El pastor canceló el reto.', jsonb_build_object('reto_id', p_id))
  from public.reto_participantes p where p.reto_id = p_id and p.user_id <> me;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.reto_cancelar(bigint) from public, anon;
grant execute on function public.reto_cancelar(bigint) to authenticated;

-- Unirse al reto del rebaño.
create or replace function public.reto_unirse(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rebano_retos;
begin
  select * into r from public.rebano_retos where id = p_id;
  if not found or r.rebano_id is distinct from public._rebano_de(auth.uid()) then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  if r.cancelado or now() > r.hasta then
    return jsonb_build_object('ok', false, 'reason', 'reto_terminado');
  end if;
  insert into public.reto_participantes (reto_id, user_id) values (p_id, auth.uid())
  on conflict do nothing;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.reto_unirse(bigint) from public, anon;
grant execute on function public.reto_unirse(bigint) to authenticated;

-- Un capítulo leído (con el reloj del servidor): si está en un reto activo
-- del jugador, cuenta y da semillas según su largo. Devuelve las semillas.
create or replace function public._reto_leido(p_user uuid, p_libro text, p_capitulo integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rebano_retos;
  v_ref text := p_libro || ':' || p_capitulo;
  palabras integer;
  total integer := 0;
begin
  for r in
    select x.* from public.rebano_retos x
    join public.reto_participantes p on p.reto_id = x.id and p.user_id = p_user
    where x.rebano_id = public._rebano_de(p_user) and not x.cancelado
      and now() between x.desde and x.hasta and v_ref = any (x.capitulos)
  loop
    insert into public.reto_lecturas (reto_id, user_id, ref) values (r.id, p_user, v_ref)
    on conflict do nothing;
    if found then
      update public.reto_participantes set leidos = leidos + 1, ultimo = now()
        where reto_id = r.id and user_id = p_user;
      select c.palabras into palabras from public.biblia_capitulos c
        where c.libro = p_libro and c.capitulo = p_capitulo;
      total := total + public._semillas_dar(p_user, 'reto',
        ceil(coalesce(palabras, 0) / greatest(public._sem('{palabras_por_semilla}', 10), 1))::integer);
    end if;
  end loop;
  return total;
end;
$$;
revoke execute on function public._reto_leido(uuid, text, integer) from public, anon, authenticated;

-- El reto de mi rebaño (activo, en examen o recién terminado).
create or replace function public.reto_ver()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb public.rebanos;
  r public.rebano_retos;
  ultimo timestamptz;
  cada interval := make_interval(days => public._sem('{reto,cada_dias}', 7)::integer);
begin
  select * into reb from public.rebanos where id = public._rebano_de(me);
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  perform public._retos_cerrar(reb.id);
  select * into r from public.rebano_retos
  where rebano_id = reb.id and not cancelado
    and coalesce(cerrado, now()) > now() - interval '3 days'
  order by desde desc limit 1;
  select max(desde) into ultimo from public.rebano_retos where rebano_id = reb.id;
  return jsonb_build_object(
    'ok', true,
    'soy_pastor', reb.dueno = me,
    'grupo', reb.grupo,
    'puede_crear', reb.dueno = me and (ultimo is null or ultimo <= now() - cada)
                   and (not public._sem_si('{reto,solo_mayores}', true) or reb.grupo = 'mayores'),
    'proximo_desde', case when ultimo is not null and ultimo > now() - cada then ultimo + cada end,
    'dias_min', public._sem('{reto,dias_min}', 3)::integer,
    'dias_max', public._sem('{reto,dias_max}', 7)::integer,
    'toques', coalesce((select value -> 'toques' from public.app_config where key = 'semillas'), '[]'::jsonb),
    'reto', case when r.id is null then null else jsonb_build_object(
      'id', r.id,
      'capitulos', to_jsonb(r.capitulos),
      'desde', r.desde, 'hasta', r.hasta, 'examen_hasta', r.examen_hasta,
      'cerrado', r.cerrado,
      'estado', case when r.cerrado is not null then 'cerrado'
                     when now() < r.hasta then 'lectura'
                     else 'examen' end,
      'ganador', public._desafio_nombre(r.ganador),
      'preguntas', coalesce(cardinality(r.preguntas), 0),
      'unido', exists (select 1 from public.reto_participantes p where p.reto_id = r.id and p.user_id = me),
      'mis_leidos', coalesce((select jsonb_agg(l.ref) from public.reto_lecturas l
                              where l.reto_id = r.id and l.user_id = me), '[]'::jsonb),
      'examen_hecho', (select p.examen_fin is not null from public.reto_participantes p
                       where p.reto_id = r.id and p.user_id = me),
      'participantes', coalesce((
        select jsonb_agg(jsonb_build_object(
          'pid', p.user_id, 'nombre', public._desafio_nombre(p.user_id),
          'leidos', p.leidos, 'aciertos', p.examen_aciertos, 'es_yo', p.user_id = me,
          'toque_hoy', exists (select 1 from public.toques t
                               where t.de = me and t.para = p.user_id and t.dia = public.game_day()))
          order by p.leidos desc, p.examen_aciertos desc, p.ultimo asc nulls last)
        from public.reto_participantes p where p.reto_id = r.id), '[]'::jsonb)) end);
end;
$$;
revoke execute on function public.reto_ver() from public, anon;
grant execute on function public.reto_ver() to authenticated;

-- Examen final: una pregunta por vez, con su tiempo, un solo intento.
create or replace function public.reto_examen_pregunta(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebano_retos;
  t public.reto_examen;
  q public.trivia_questions;
  hechas integer;
  seg integer := public._desafio_segundos(auth.uid());
begin
  select * into r from public.rebano_retos where id = p_id;
  if not found or not exists (select 1 from public.reto_participantes where reto_id = p_id and user_id = me) then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  if r.cancelado or now() < r.hasta or now() > r.examen_hasta then
    return jsonb_build_object('ok', false, 'reason', 'fuera_de_tiempo');
  end if;
  -- Una pregunta sin responder a tiempo cuenta como mal.
  update public.reto_examen set respondida = now(), correcta = false
    where reto_id = p_id and user_id = me and respondida is null
      and servida + make_interval(secs => seg + 3) < now();
  select * into t from public.reto_examen
    where reto_id = p_id and user_id = me and respondida is null order by idx desc limit 1;
  if not found then
    select count(*) into hechas from public.reto_examen where reto_id = p_id and user_id = me;
    if hechas >= coalesce(cardinality(r.preguntas), 0) then
      update public.reto_participantes set examen_fin = coalesce(examen_fin, now())
        where reto_id = p_id and user_id = me;
      return jsonb_build_object('ok', false, 'reason', 'done');
    end if;
    insert into public.reto_examen (reto_id, user_id, idx, pregunta_id)
      values (p_id, me, hechas, r.preguntas[hechas + 1]) returning * into t;
  end if;
  select * into q from public.trivia_questions where id = t.pregunta_id;
  return jsonb_build_object('ok', true, 'idx', t.idx, 'numero', t.idx + 1,
    'maximo', cardinality(r.preguntas), 'pregunta', q.question, 'opciones', to_jsonb(q.options),
    'segundos', seg,
    'restante', greatest(0, seg - extract(epoch from (now() - t.servida)))::numeric(6, 1));
end;
$$;
revoke execute on function public.reto_examen_pregunta(bigint) from public, anon;
grant execute on function public.reto_examen_pregunta(bigint) to authenticated;

create or replace function public.reto_examen_responder(p_id bigint, p_idx integer, p_opcion integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebano_retos;
  t public.reto_examen;
  q public.trivia_questions;
  bien boolean;
  semillas integer := 0;
  fin boolean;
begin
  select * into r from public.rebano_retos where id = p_id;
  select * into t from public.reto_examen where reto_id = p_id and user_id = me and idx = p_idx for update;
  if not found or t.respondida is not null or now() > r.examen_hasta then
    return jsonb_build_object('ok', false, 'reason', 'not_served');
  end if;
  select * into q from public.trivia_questions where id = t.pregunta_id;
  bien := t.servida + make_interval(secs => public._desafio_segundos(me) + 3) >= now()
          and p_opcion = q.correct_index;
  update public.reto_examen set respondida = now(), correcta = bien
    where reto_id = p_id and user_id = me and idx = p_idx;
  if bien then
    update public.reto_participantes set examen_aciertos = examen_aciertos + 1
      where reto_id = p_id and user_id = me;
    semillas := public._semillas_dar(me, 'examen', public._sem('{reto,semillas_por_acierto}', 20)::integer);
  end if;
  fin := p_idx + 1 >= coalesce(cardinality(r.preguntas), 0);
  if fin then
    update public.reto_participantes set examen_fin = now() where reto_id = p_id and user_id = me;
  end if;
  return jsonb_build_object('ok', true, 'correcta', bien, 'correct_index', q.correct_index,
    'referencia', q.reference, 'semillas', semillas, 'fin', fin);
end;
$$;
revoke execute on function public.reto_examen_responder(bigint, integer, integer) from public, anon;
grant execute on function public.reto_examen_responder(bigint, integer, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- Toques de ánimo (uno por día a cada compañero).
create table public.toques (
  de uuid not null references auth.users (id) on delete cascade,
  para uuid not null references auth.users (id) on delete cascade,
  dia date not null,
  primary key (de, para, dia)
);
alter table public.toques enable row level security;
revoke all on public.toques from anon, authenticated;

create or replace function public.reto_toque(p_user uuid, p_mensaje integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  texto text;
begin
  if me is null or p_user = me or not public._mismo_rebano(me, p_user) then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  select value -> 'toques' ->> p_mensaje into texto from public.app_config where key = 'semillas';
  if texto is null then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  insert into public.toques (de, para, dia) values (me, p_user, public.game_day()) on conflict do nothing;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'toque_hoy');
  end if;
  perform public._aviso(p_user, 'toque', public._desafio_nombre(me) || ' te manda ánimo', texto,
    jsonb_build_object('de', me));
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.reto_toque(uuid, integer) from public, anon;
grant execute on function public.reto_toque(uuid, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- Reto del día: un pasaje corto (de la lista, uno por día).
create table public.reto_dia_pasajes (
  orden integer primary key,
  ref text not null check (ref ~ '^[0-9A-Z]{3}:[0-9]+:[0-9]+-[0-9]+$')
);
alter table public.reto_dia_pasajes enable row level security;
revoke all on public.reto_dia_pasajes from anon, authenticated;
insert into public.reto_dia_pasajes (orden, ref) values
  (1, 'PSA:23:1-6'), (2, 'JOH:3:16-17'), (3, 'MAT:5:3-12'), (4, 'PRO:3:5-6'), (5, 'PHI:4:6-7'),
  (6, 'ROM:8:28-31'), (7, 'ISA:40:28-31'), (8, '1CO:13:4-7'), (9, 'MAT:6:9-13'), (10, 'PSA:121:1-8'),
  (11, 'JOS:1:8-9'), (12, 'LAM:3:22-24'), (13, 'MAT:11:28-30'), (14, 'JOH:14:1-6'), (15, 'ROM:12:1-2'),
  (16, 'GAL:5:22-23'), (17, 'EPH:6:10-18'), (18, 'HEB:11:1-6'), (19, 'JAM:1:2-5'), (20, '1JO:4:7-12'),
  (21, 'PSA:1:1-6'), (22, 'PSA:46:1-3'), (23, 'PSA:91:1-4'), (24, 'ISA:41:10-13'), (25, 'JER:29:11-13'),
  (26, 'MIC:6:6-8'), (27, 'MAT:28:18-20'), (28, 'MAR:12:29-31'), (29, 'LUK:15:3-7'), (30, 'JOH:15:1-5'),
  (31, 'ACT:2:42-47'), (32, 'ROM:5:1-5'), (33, '2CO:5:17-19'), (34, 'EPH:2:8-10'), (35, 'PHI:4:11-13'),
  (36, 'COL:3:12-17'), (37, '1TH:5:16-18'), (38, '2TI:3:16-17'), (39, 'HEB:12:1-2'), (40, '1PE:5:6-7'),
  (41, 'REV:21:3-5'), (42, 'GEN:1:1-5'), (43, 'DEU:6:4-9'), (44, 'ECC:3:1-8'), (45, 'MAT:7:7-12'),
  (46, 'LUK:2:8-14'), (47, 'JOH:1:1-5'), (48, 'PSA:139:13-16'), (49, 'ISA:53:4-6'), (50, 'ROM:10:9-13');

create or replace function public._reto_dia_ref()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select ref from public.reto_dia_pasajes
  order by orden
  offset (select (public.game_day() - date '2026-01-01') % greatest(count(*), 1) from public.reto_dia_pasajes)
  limit 1;
$$;
revoke execute on function public._reto_dia_ref() from public, anon, authenticated;

create or replace function public.reto_dia()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'ref', public._reto_dia_ref(),
    'segundos', public._sem('{reto_dia,segundos}', 30)::integer,
    'semillas', public._sem('{reto_dia,semillas}', 100)::integer,
    'en_rebano', public._rebano_de(auth.uid()) is not null,
    'hecho', exists (select 1 from public.lecturas l
                     where l.user_id = auth.uid() and l.tipo = 'dia' and l.lampara
                       and (l.finished_at at time zone 'America/Asuncion')::date = public.game_day()))
  where auth.uid() is not null;
$$;
revoke execute on function public.reto_dia() from public, anon;
grant execute on function public.reto_dia() to authenticated;

-- ---------------------------------------------------------------------------
-- Lecturas: capítulo (Lámpara + reto), historia y reto del día (semillas).
alter table public.lecturas drop constraint if exists lecturas_tipo_check;
alter table public.lecturas add constraint lecturas_tipo_check check (tipo in ('capitulo', 'historia', 'dia'));

create or replace function public.empezar_lectura(p_tipo text, p_ref text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  c record;
  nuevo bigint;
  segs integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_tipo not in ('capitulo', 'historia', 'dia') or p_ref is null
     or char_length(p_ref) not between 1 and 120 then
    return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
  end if;
  if p_tipo = 'capitulo' then
    c := public._capitulo(p_ref);
    segs := public._segundos_capitulo(c.libro, c.capitulo);
    if segs is null then
      return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
    end if;
  elsif p_tipo = 'dia' then
    if p_ref is distinct from public._reto_dia_ref() then
      return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
    end if;
    segs := public._sem('{reto_dia,segundos}', 30)::integer;
  else
    segs := public._eco('{lectura,segundos_historia}', 20)::integer;
  end if;
  insert into public.lecturas (user_id, slot, tipo, ref, segundos)
    values (auth.uid(), public.save_slot(), p_tipo, p_ref, segs)
    returning id into nuevo;
  return jsonb_build_object('ok', true, 'id', nuevo, 'segundos', segs);
end;
$$;

create or replace function public.terminar_lectura(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public.lamparas_cfg();
  l public.lecturas;
  w public.wallets;
  c record;
  segs integer;
  por_dia integer := coalesce((cfg ->> 'lectura_por_dia')::integer, 5);
  usadas integer;
  repetida boolean := false;
  semillas integer := 0;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into l from public.lecturas
  where id = p_id and user_id = auth.uid() and slot = public.save_slot()
    and finished_at is null and started_at > now() - interval '2 hours'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_lectura');
  end if;
  segs := coalesce(l.segundos,
                   case when l.tipo = 'capitulo'
                        then coalesce((cfg ->> 'segundos_capitulo')::integer, 25)
                        else coalesce((cfg ->> 'segundos_historia')::integer, 20) end);
  -- Un par de segundos de margen por la demora de la red.
  if now() - l.started_at < make_interval(secs => greatest(segs - 2, 1)) then
    return jsonb_build_object('ok', false, 'reason', 'muy_rapido');
  end if;

  -- Reto del día: semillas una vez por día (sin Lámpara).
  if l.tipo = 'dia' then
    update public.lecturas set finished_at = now() where id = l.id;
    if not exists (select 1 from public.lecturas x
                   where x.user_id = auth.uid() and x.tipo = 'dia' and x.lampara and x.id <> l.id
                     and (x.finished_at at time zone 'America/Asuncion')::date = public.game_day()) then
      semillas := public._semillas_dar(auth.uid(), 'dia', public._sem('{reto_dia,semillas}', 100)::integer);
      update public.lecturas set lampara = true where id = l.id;
    end if;
    return jsonb_build_object('ok', true, 'lamps_awarded', 0, 'semillas', semillas);
  end if;

  if l.tipo = 'capitulo' then
    c := public._capitulo(l.ref);
    insert into public.bible_chapters_read (user_id, slot, libro, capitulo)
      values (auth.uid(), l.slot, c.libro, c.capitulo)
      on conflict do nothing;
    -- El capítulo cuenta para el reto del rebaño (con sus semillas).
    semillas := public._reto_leido(auth.uid(), c.libro, c.capitulo);
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.slot = l.slot and x.tipo = 'capitulo'
        and x.ref = l.ref and x.lampara and x.id <> l.id
    ) into repetida;
  else
    insert into public.historias_vistas (user_id, slot, ref)
      values (auth.uid(), l.slot, l.ref)
      on conflict do nothing;
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.slot = l.slot and x.tipo = 'historia'
        and x.ref = l.ref and x.lampara and x.id <> l.id
        and (x.finished_at at time zone 'America/Asuncion')::date = public.game_day()
    ) into repetida;
  end if;

  update public.lecturas set finished_at = now() where id = l.id;
  perform public.bump_missions('bible', 1);

  w := public.my_wallet();
  usadas := case when w.bible_day = public.game_day() then w.bible_count else 0 end;
  if repetida or usadas >= por_dia then
    return jsonb_build_object('ok', true, 'lamps_awarded', 0, 'semillas', semillas,
                              'quedan', greatest(0, por_dia - usadas),
                              'reason', case when repetida then 'repetida' else 'tope' end)
           || public.lamp_info(w);
  end if;
  update public.wallets set bible_day = public.game_day(), bible_count = usadas + 1
    where user_id = w.user_id and slot = w.slot;
  update public.lecturas set lampara = true where id = l.id;
  return jsonb_build_object('ok', true, 'lamps_awarded', 1, 'semillas', semillas,
                            'quedan', por_dia - usadas - 1)
         || public.give_rewards(0, 0, 0, 1);
end;
$$;

-- ---------------------------------------------------------------------------
-- Semillas: ranking dentro del rebaño y Liga de Sabiduría.
create or replace function public.rebano_semillas()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with reb as (select public._rebano_de(auth.uid()) as id)
  select jsonb_build_object(
    'mes', public._rebano_semillas((select id from reb), true),
    'total', public._rebano_semillas((select id from reb), false),
    'titulo', public._rebano_titulo(public._rebano_semillas((select id from reb), false)),
    'titulos', coalesce((select value -> 'titulos' from public.app_config where key = 'semillas'), '[]'::jsonb),
    'miembros', coalesce((
      select jsonb_agg(jsonb_build_object(
        'pid', m.user_id, 'nombre', public._desafio_nombre(m.user_id), 'es_yo', m.user_id = auth.uid(),
        'mes', (select coalesce(sum(s.cantidad), 0) from public.semillas_log s
                where s.user_id = m.user_id and s.rebano_id = m.rebano_id and s.creado >= public._mes()),
        'total', (select coalesce(sum(s.cantidad), 0) from public.semillas_log s
                  where s.user_id = m.user_id and s.rebano_id = m.rebano_id))
        order by m.unido)
      from public.rebano_miembros m where m.rebano_id = (select id from reb)), '[]'::jsonb))
  where auth.uid() is not null and (select id from reb) is not null;
$$;
revoke execute on function public.rebano_semillas() from public, anon;
grant execute on function public.rebano_semillas() to authenticated;

create or replace function public.liga_sabiduria(p_general boolean default false)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with lista as (
    select r.id, r.nombre,
           public._rebano_semillas(r.id, not p_general) as semillas,
           public._rebano_semillas(r.id, false) as total
    from public.rebanos r
    where r.grupo = public._grupo_edad(auth.uid())
  ), puestos as (
    select l.*, rank() over (order by l.semillas desc) as puesto from lista l where l.semillas > 0
  )
  select jsonb_build_object(
    'general', p_general,
    'lista', coalesce((
      select jsonb_agg(jsonb_build_object(
        'puesto', p.puesto, 'id', p.id, 'nombre', p.nombre, 'semillas', p.semillas,
        'titulo', public._rebano_titulo(p.total), 'es_mio', p.id = public._rebano_de(auth.uid()))
        order by p.puesto, p.nombre)
      from (select * from puestos order by puesto limit 100) p), '[]'::jsonb),
    'mio', (select jsonb_build_object('puesto', p.puesto, 'semillas', p.semillas)
            from puestos p where p.id = public._rebano_de(auth.uid())))
  where auth.uid() is not null;
$$;
revoke execute on function public.liga_sabiduria(boolean) from public, anon;
grant execute on function public.liga_sabiduria(boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- Progreso de la Biblia: público o privado.
alter table public.profiles add column biblia_publica boolean not null default false;

create or replace function public.biblia_publica_cambiar(p_publica boolean)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  update public.profiles set biblia_publica = coalesce(p_publica, false), updated_at = now()
  where user_id = auth.uid()
  returning jsonb_build_object('ok', true, 'publica', biblia_publica);
$$;
revoke execute on function public.biblia_publica_cambiar(boolean) from public, anon;
grant execute on function public.biblia_publica_cambiar(boolean) to authenticated;

-- El progreso de un jugador: si es el mío, si lo hizo público, o si
-- estamos en el mismo rebaño y está en un reto de lectura en curso.
create or replace function public.biblia_progreso(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with permiso as (
    select p_user = auth.uid()
        or coalesce((select biblia_publica from public.profiles where user_id = p_user), false)
        or (public._mismo_rebano(auth.uid(), p_user) and exists (
              select 1 from public.reto_participantes rp
              join public.rebano_retos r on r.id = rp.reto_id
              where rp.user_id = p_user and not r.cancelado and r.cerrado is null
                and r.rebano_id = public._rebano_de(p_user))) as ok
  ), slot as (
    select case when (select age_group from public.profiles where user_id = p_user)
                     in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end as s
  )
  select case when not (select ok from permiso)
    then jsonb_build_object('ok', false, 'publica', false)
    else jsonb_build_object(
      'ok', true,
      'publica', coalesce((select biblia_publica from public.profiles where user_id = p_user), false),
      'leidos', (select count(*) from public.bible_chapters_read b
                 where b.user_id = p_user and b.slot = (select s from slot)),
      'total', (select count(*) from public.biblia_capitulos),
      'ultimo', (select l.ref from public.lecturas l
                 where l.user_id = p_user and l.tipo = 'capitulo' and l.finished_at is not null
                 order by l.finished_at desc limit 1),
      'libros', coalesce((
        select jsonb_object_agg(x.libro, x.caps) from (
          select b.libro, jsonb_agg(b.capitulo order by b.capitulo) as caps
          from public.bible_chapters_read b
          where b.user_id = p_user and b.slot = (select s from slot)
          group by b.libro) x), '{}'::jsonb)) end
  where auth.uid() is not null;
$$;
revoke execute on function public.biblia_progreso(uuid) from public, anon;
grant execute on function public.biblia_progreso(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Textos de «no se puede». «rechazo», «no_existe» y «espera» ya tenían
-- textos propios en la app según el lugar (desafío, rebaño, mensajes): un
-- texto único del servidor los pisaba, así que se quitan.
delete from public.mensajes_servidor where motivo in ('rechazo', 'no_existe', 'espera');
insert into public.mensajes_servidor (motivo, texto) values
  ('sancionado', 'Por perder a propósito varias veces, por ahora no puedes desafiar.'),
  ('solo_pastor', 'Solo el pastor del rebaño puede hacer esto.'),
  ('solo_mayores', 'Los retos de lectura son para rebaños de mayores.'),
  ('espera_reto', 'Ya hubo un reto esta semana. Podrás crear el próximo pronto.'),
  ('dias_invalidos', 'El reto dura entre 3 y 7 días.'),
  ('capitulos_invalidos', 'Revisa los capítulos elegidos.'),
  ('ya_empezaron', 'Ya empezaron a leer: los capítulos no se pueden cambiar.'),
  ('reto_terminado', 'Este reto ya terminó.'),
  ('fuera_de_tiempo', 'El examen se abre al terminar la lectura y dura 48 horas.'),
  ('toque_hoy', 'Ya le mandaste ánimo hoy. ¡Mañana otra vez!'),
  ('sin_rebano', 'Primero únete a un rebaño.')
on conflict (motivo) do nothing;
