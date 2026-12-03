-- Compartir, racha, planes de lectura, padres y reto del día del pastor
-- (etapa b169).
--  * Compartir un versículo: dos por día, el segundo 12 horas después del
--    primero; cada envío queda contado (solo totales para la web).
--  * Racha de días seguidos con premios con tope.
--  * Planes de lectura con su progreso y un premio al terminar.
--  * Para padres: resumen de la semana y límite de minutos por día (con PIN).
--  * El pastor puede elegir el pasaje del reto del día de su rebaño.

-- ---------------------------------------------------------------------------
-- Compartir versículos.
insert into public.app_config (key, value) values ('compartir', $${
  "_ayuda": "Compartir versículos. mensaje: {texto}, {cita} y {enlace} se reemplazan. horas_entre: espera entre el primero y el segundo del día. por_dia: cuántos por día.",
  "mensaje": "«{texto}» — {cita}\nLo leí en Ovi: aventura bíblica 🐑 Descárgalo: {enlace}",
  "enlace": "https://oevillajip-lab.github.io/ovejita-actualizaciones/",
  "por_dia": 2,
  "horas_entre": 12
}$$::jsonb)
on conflict (key) do nothing;

create table public.compartidos (
  id bigint generated always as identity primary key,
  user_id uuid references auth.users (id) on delete set null,
  ref text not null check (ref ~ '^[0-9A-Z]{3}:[0-9]+:[0-9]+(-[0-9]+)?$'),
  version text not null check (char_length(version) between 1 and 40),
  formato text not null check (formato in ('cuadrado', 'historia')),
  creado timestamptz not null default now()
);
create index compartidos_user on public.compartidos (user_id, creado desc);
create index compartidos_ref on public.compartidos (ref);
alter table public.compartidos enable row level security;
revoke all on public.compartidos from anon, authenticated;

-- ¿Puede compartir ahora? (null si sí; si no, cuándo).
create or replace function public._compartir_libre(p_user uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  with cfg as (select value from public.app_config where key = 'compartir'),
  hoy as (select count(*) as n, max(creado) as ultimo from public.compartidos
          where user_id = p_user and (creado at time zone 'America/Asuncion')::date = public.game_day()),
  ultimo as (select max(creado) as t from public.compartidos where user_id = p_user)
  select case
    when (select n from hoy) >= coalesce(((select value from cfg) ->> 'por_dia')::integer, 2)
      then ((public.game_day() + 1)::timestamp at time zone 'America/Asuncion')
    when (select t from ultimo) > now() - make_interval(hours => coalesce(((select value from cfg) ->> 'horas_entre')::integer, 12))
      then (select t from ultimo) + make_interval(hours => coalesce(((select value from cfg) ->> 'horas_entre')::integer, 12))
    end;
$$;
revoke execute on function public._compartir_libre(uuid) from public, anon, authenticated;

create or replace function public.compartir_estado()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'libre_desde', public._compartir_libre(auth.uid()),
    'mensaje', (select value ->> 'mensaje' from public.app_config where key = 'compartir'),
    'enlace', (select value ->> 'enlace' from public.app_config where key = 'compartir'))
  where auth.uid() is not null;
$$;
revoke execute on function public.compartir_estado() from public, anon;
grant execute on function public.compartir_estado() to authenticated;

create or replace function public.compartir_versiculo(p_ref text, p_version text, p_formato text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  libre timestamptz := public._compartir_libre(auth.uid());
  c record;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if libre is not null then
    return jsonb_build_object('ok', false, 'reason', 'espera_compartir', 'libre_desde', libre);
  end if;
  c := public._capitulo(split_part(p_ref, ':', 1) || ':' || split_part(p_ref, ':', 2));
  if public._segundos_capitulo(c.libro, c.capitulo) is null then
    return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
  end if;
  insert into public.compartidos (user_id, ref, version, formato) values (auth.uid(), p_ref, left(p_version, 40), p_formato);
  return jsonb_build_object('ok', true, 'libre_desde', public._compartir_libre(auth.uid()));
exception when check_violation then
  return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
end;
$$;
revoke execute on function public.compartir_versiculo(text, text, text) from public, anon;
grant execute on function public.compartir_versiculo(text, text, text) to authenticated;

-- Los más compartidos (solo totales; la puede consultar la página web).
create or replace function public.versiculos_mas_compartidos(p_periodo text default 'mes', p_limite integer default 20)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('ref', x.ref, 'veces', x.veces) order by x.veces desc, x.ref), '[]'::jsonb)
  from (
    select c.ref, count(*) as veces from public.compartidos c
    where c.creado >= case p_periodo when 'semana' then now() - interval '7 days'
                                     when 'mes' then now() - interval '30 days'
                                     else '-infinity'::timestamptz end
    group by c.ref order by count(*) desc, c.ref limit least(greatest(coalesce(p_limite, 20), 1), 100)) x;
$$;
revoke execute on function public.versiculos_mas_compartidos(text, integer) from public;
grant execute on function public.versiculos_mas_compartidos(text, integer) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Racha de días seguidos (un día cuenta si se jugó o leyó algo).
insert into public.app_config (key, value) values ('racha', $${
  "_ayuda": "Premios por días seguidos. Cada premio se da al llegar a ese día de racha (una vez por racha).",
  "premios": [{"dia": 3, "lamparas": 1}, {"dia": 7, "talentos": 5}, {"dia": 14, "talentos": 10},
              {"dia": 30, "talentos": 20}]
}$$::jsonb)
on conflict (key) do nothing;

create table public.rachas (
  user_id uuid primary key references auth.users (id) on delete cascade,
  actual integer not null default 0,
  mejor integer not null default 0,
  ultimo_dia date
);
alter table public.rachas enable row level security;
revoke all on public.rachas from anon, authenticated;

create or replace function public.racha_hoy()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rachas;
  hoy date := public.game_day();
  jugo boolean;
  premio jsonb;
begin
  if me is null then
    return null;
  end if;
  insert into public.rachas (user_id) values (me) on conflict do nothing;
  select * into r from public.rachas where user_id = me for update;
  -- Si ayer no jugó, la racha se cortó.
  if r.ultimo_dia is not null and r.ultimo_dia < hoy - 1 then
    update public.rachas set actual = 0 where user_id = me returning * into r;
  end if;
  jugo := exists (select 1 from public.plays p where p.user_id = me and p.finished_at is not null
                    and coalesce(p.premio_dia, (p.finished_at at time zone 'America/Asuncion')::date) = hoy)
       or exists (select 1 from public.lecturas l where l.user_id = me and l.finished_at is not null
                    and (l.finished_at at time zone 'America/Asuncion')::date = hoy);
  if jugo and r.ultimo_dia is distinct from hoy then
    update public.rachas set actual = actual + 1, mejor = greatest(mejor, actual + 1), ultimo_dia = hoy
      where user_id = me returning * into r;
    select p into premio from jsonb_array_elements(
      coalesce((select value -> 'premios' from public.app_config where key = 'racha'), '[]'::jsonb)) p
      where (p ->> 'dia')::integer = r.actual limit 1;
    if premio is not null then
      perform public.give_rewards(0, coalesce((premio ->> 'espigas')::integer, 0),
                                  coalesce((premio ->> 'talentos')::integer, 0),
                                  coalesce((premio ->> 'lamparas')::integer, 0));
    end if;
  end if;
  return jsonb_build_object('actual', r.actual, 'mejor', r.mejor, 'hoy', r.ultimo_dia = hoy, 'premio', premio,
    'premios', coalesce((select value -> 'premios' from public.app_config where key = 'racha'), '[]'::jsonb));
end;
$$;
revoke execute on function public.racha_hoy() from public, anon;
grant execute on function public.racha_hoy() to authenticated;

-- ---------------------------------------------------------------------------
-- Planes de lectura.
create table public.planes_lectura (
  id text primary key check (id ~ '^[a-z0-9_-]{1,40}$'),
  nombre text not null,
  descripcion text not null default '',
  capitulos text[] not null,
  dias integer not null check (dias > 0),
  premio_talentos integer not null default 0 check (premio_talentos between 0 and 100),
  orden integer not null default 0,
  activo boolean not null default true
);
alter table public.planes_lectura enable row level security;
revoke all on public.planes_lectura from anon, authenticated;
insert into public.planes_lectura (id, nombre, descripcion, capitulos, dias, premio_talentos, orden)
  select 'juan', 'Juan en 21 días', 'La vida de Jesús contada por Juan.', array_agg('JOH:' || c order by c), 21, 15, 1
  from generate_series(1, 21) c
  union all
  select 'proverbios', 'Proverbios en un mes', 'Un capítulo de sabiduría por día.', array_agg('PRO:' || c order by c), 31, 15, 2
  from generate_series(1, 31) c
  union all
  select 'marcos', 'Marcos en 16 días', 'El evangelio más corto, paso a paso.', array_agg('MAR:' || c order by c), 16, 10, 3
  from generate_series(1, 16) c
  union all
  select 'genesis', 'Génesis en 50 días', 'Desde la creación hasta José.', array_agg('GEN:' || c order by c), 50, 25, 4
  from generate_series(1, 50) c;

create table public.plan_usuario (
  user_id uuid not null references auth.users (id) on delete cascade,
  plan_id text not null references public.planes_lectura (id) on delete cascade,
  empezado timestamptz not null default now(),
  terminado timestamptz,
  primary key (user_id, plan_id)
);
alter table public.plan_usuario enable row level security;
revoke all on public.plan_usuario from anon, authenticated;

create or replace function public.planes_lista()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id, 'nombre', p.nombre, 'descripcion', p.descripcion, 'dias', p.dias,
    'capitulos', to_jsonb(p.capitulos), 'premio', p.premio_talentos,
    'empezado', u.empezado, 'terminado', u.terminado,
    'leidos', (select count(*) from public.bible_chapters_read b
               where b.user_id = auth.uid() and b.slot = public.save_slot()
                 and (b.libro || ':' || b.capitulo) = any (p.capitulos)))
    order by p.orden), '[]'::jsonb)
  from public.planes_lectura p
  left join public.plan_usuario u on u.plan_id = p.id and u.user_id = auth.uid()
  where p.activo and auth.uid() is not null;
$$;
revoke execute on function public.planes_lista() from public, anon;
grant execute on function public.planes_lista() to authenticated;

create or replace function public.plan_empezar(p_id text)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  insert into public.plan_usuario (user_id, plan_id)
  select auth.uid(), p.id from public.planes_lectura p where p.id = p_id and p.activo and auth.uid() is not null
  on conflict do nothing
  returning jsonb_build_object('ok', true);
$$;
revoke execute on function public.plan_empezar(text) from public, anon;
grant execute on function public.plan_empezar(text) to authenticated;

-- Si leyó todo el plan, lo cierra y da el premio (una vez).
create or replace function public.plan_revisar(p_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.planes_lectura;
  faltan integer;
begin
  select * into p from public.planes_lectura where id = p_id;
  if not found or not exists (select 1 from public.plan_usuario
                              where user_id = auth.uid() and plan_id = p_id and terminado is null) then
    return jsonb_build_object('ok', false);
  end if;
  select count(*) into faltan from unnest(p.capitulos) c
  where not exists (select 1 from public.bible_chapters_read b
                    where b.user_id = auth.uid() and b.slot = public.save_slot()
                      and (b.libro || ':' || b.capitulo) = c);
  if faltan > 0 then
    return jsonb_build_object('ok', true, 'terminado', false, 'faltan', faltan);
  end if;
  update public.plan_usuario set terminado = now() where user_id = auth.uid() and plan_id = p_id;
  return jsonb_build_object('ok', true, 'terminado', true, 'premio', p.premio_talentos)
    || public.give_rewards(0, 0, p.premio_talentos);
end;
$$;
revoke execute on function public.plan_revisar(text) from public, anon;
grant execute on function public.plan_revisar(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Para padres: resumen de la semana y límite de minutos (con el PIN).
alter table public.profiles add column limite_minutos integer check (limite_minutos between 10 and 600);

create or replace function public._pin_ok(p_pin text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  ctl public.parental_controls;
begin
  select * into ctl from public.parental_controls where user_id = auth.uid() for update;
  if not found then
    return true;
  end if;
  if ctl.locked_until is not null and ctl.locked_until > now() then
    return false;
  end if;
  if p_pin is null or extensions.crypt(p_pin, ctl.pin_hash) <> ctl.pin_hash then
    update public.parental_controls
      set failed_attempts = failed_attempts + 1,
          locked_until = case when failed_attempts + 1 >= 5 then now() + interval '10 minutes' end
      where user_id = auth.uid();
    return false;
  end if;
  update public.parental_controls set failed_attempts = 0, locked_until = null where user_id = auth.uid();
  return true;
end;
$$;
revoke execute on function public._pin_ok(text) from public, anon, authenticated;

-- Minutos jugados hoy (partidas con conexión).
create or replace function public._minutos_hoy(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(extract(epoch from (least(coalesce(p.finished_at, now()), p.started_at + interval '40 minutes')
                                           - p.started_at)) / 60), 0)::integer
  from public.plays p
  where p.user_id = p_user and (p.started_at at time zone 'America/Asuncion')::date = public.game_day();
$$;
revoke execute on function public._minutos_hoy(uuid) from public, anon, authenticated;

create or replace function public.padres_resumen(p_pin text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null or not public._pin_ok(p_pin) then
    return jsonb_build_object('ok', false, 'reason', 'wrong_pin');
  end if;
  return jsonb_build_object(
    'ok', true,
    'limite_minutos', (select limite_minutos from public.profiles where user_id = me),
    'minutos_hoy', public._minutos_hoy(me),
    'dias', coalesce((
      select jsonb_agg(jsonb_build_object('dia', d.dia, 'partidas', d.partidas, 'minutos', d.minutos) order by d.dia)
      from (
        select (p.started_at at time zone 'America/Asuncion')::date as dia, count(*) as partidas,
               sum(extract(epoch from (least(coalesce(p.finished_at, p.started_at), p.started_at + interval '40 minutes')
                                        - p.started_at)) / 60)::integer as minutos
        from public.plays p
        where p.user_id = me and p.started_at > now() - interval '7 days'
        group by 1) d), '[]'::jsonb),
    'capitulos', (select count(*) from public.lecturas l where l.user_id = me and l.tipo = 'capitulo'
                    and l.finished_at > now() - interval '7 days'),
    'capitulos_lista', coalesce((select jsonb_agg(distinct l.ref) from public.lecturas l
                                 where l.user_id = me and l.tipo = 'capitulo'
                                   and l.finished_at > now() - interval '7 days'), '[]'::jsonb),
    'historias', (select count(*) from public.lecturas l where l.user_id = me and l.tipo = 'historia'
                    and l.finished_at > now() - interval '7 days'),
    'preguntas', (select coalesce(sum(correct), 0) from public.trivia_stats where user_id = me),
    'desafios', (select count(*) from public.desafios d where me in (d.retador, d.rival)
                   and d.terminado > now() - interval '7 days'));
end;
$$;
revoke execute on function public.padres_resumen(text) from public, anon;
grant execute on function public.padres_resumen(text) to authenticated;

create or replace function public.padres_limite(p_pin text, p_minutos integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public._pin_ok(p_pin) then
    return jsonb_build_object('ok', false, 'reason', 'wrong_pin');
  end if;
  if p_minutos is not null and (p_minutos < 10 or p_minutos > 600) then
    return jsonb_build_object('ok', false, 'reason', 'limite_invalido');
  end if;
  update public.profiles set limite_minutos = p_minutos, updated_at = now() where user_id = auth.uid();
  return jsonb_build_object('ok', true, 'limite_minutos', p_minutos);
end;
$$;
revoke execute on function public.padres_limite(text, integer) from public, anon;
grant execute on function public.padres_limite(text, integer) to authenticated;

-- Empezar a jugar respeta el límite de minutos.
create or replace function public.start_play(p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  play_id bigint;
  tester boolean := public.is_tester();
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_kind not in ('parada', 'trivia', 'girar', 'minijuego') then
    return jsonb_build_object('ok', false, 'reason', 'bad_kind');
  end if;

  -- Límite de tiempo por día que pusieron los padres.
  if not tester and public._minutos_hoy(auth.uid())
       >= coalesce((select p.limite_minutos from public.profiles p where p.user_id = auth.uid()), 100000) then
    return jsonb_build_object('ok', false, 'reason', 'limite_tiempo');
  end if;

  w := public.my_wallet();
  if w.lamps < 1 and not tester then
    return jsonb_build_object('ok', false, 'reason', 'no_lamps') || public.lamp_info(w);
  end if;

  if not tester then
    update public.wallets set
      lamps = lamps - 1,
      lamps_at = case when lamps >= public._eco('{lamparas,max}', 5)::integer then now() else lamps_at end
    where user_id = w.user_id and slot = w.slot
    returning * into w;
  end if;

  insert into public.plays (user_id, slot, kind) values (auth.uid(), w.slot, p_kind)
  returning id into play_id;

  perform public.bump_missions('play', 1);

  return jsonb_build_object('ok', true, 'play_id', play_id, 'tester', tester) || public.lamp_info(w);
end;
$$;


-- ---------------------------------------------------------------------------
-- Reto del día: el pastor puede elegir el pasaje de su rebaño.
create table public.rebano_reto_dia (
  rebano_id bigint not null references public.rebanos (id) on delete cascade,
  dia date not null,
  ref text not null check (ref ~ '^[0-9A-Z]{3}:[0-9]+:[0-9]+-[0-9]+$'),
  primary key (rebano_id, dia)
);
alter table public.rebano_reto_dia enable row level security;
revoke all on public.rebano_reto_dia from anon, authenticated;

create or replace function public._reto_dia_ref()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select r.ref from public.rebano_reto_dia r
     where r.rebano_id = public._rebano_de(auth.uid()) and r.dia = public.game_day()),
    (select ref from public.reto_dia_pasajes
     order by orden
     offset (select (public.game_day() - date '2026-01-01') % greatest(count(*), 1) from public.reto_dia_pasajes)
     limit 1));
$$;

create or replace function public.reto_dia_fijar(p_libro text, p_capitulo integer, p_desde integer, p_hasta integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb public.rebanos;
begin
  select * into reb from public.rebanos where id = public._rebano_de(auth.uid());
  if not found or reb.dueno <> auth.uid() then
    return jsonb_build_object('ok', false, 'reason', 'solo_pastor');
  end if;
  if public._segundos_capitulo(p_libro, p_capitulo) is null or p_desde < 1 or p_hasta < p_desde
     or p_hasta - p_desde > 20 then
    return jsonb_build_object('ok', false, 'reason', 'capitulos_invalidos');
  end if;
  insert into public.rebano_reto_dia (rebano_id, dia, ref)
    values (reb.id, public.game_day(), p_libro || ':' || p_capitulo || ':' || p_desde || '-' || p_hasta)
  on conflict (rebano_id, dia) do update set ref = excluded.ref;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.reto_dia_fijar(text, integer, integer, integer) from public, anon;
grant execute on function public.reto_dia_fijar(text, integer, integer, integer) to authenticated;

-- ---------------------------------------------------------------------------
insert into public.mensajes_servidor (motivo, texto) values
  ('espera_compartir', 'Ya compartiste un versículo hace poco. ¡Podrás compartir otro más tarde!'),
  ('limite_tiempo', 'Por hoy ya jugaste el tiempo que eligieron tus padres. ¡Mañana más!'),
  ('limite_invalido', 'El límite va de 10 a 600 minutos.')
on conflict (motivo) do nothing;
