-- Rebaños más difíciles (todo se cambia en app_config, sin compilar):
--  * Rangos (perlas) y títulos (semillas) más altos, y cada uno pide un
--    mínimo de miembros activos (entraron al juego en los últimos
--    'activos_dias' días). Si dejan de jugar, el rebaño baja.
--  * Las semillas valen para el rebaño mientras el que las sembró siga en él
--    (y desde que entró): si se va, se le restan al rebaño y no se las lleva.
--  * Historial del rebaño: el rango y el título más altos que alcanzó y sus
--    récords de perlas, semillas y miembros. Queda como recuerdo.
-- Cuentas en scripts/economia_rebanos.py y docs/economia.md.

update public.app_config set value = value
  || '{"activos_dias": 14,
       "rangos": [
         {"desde": 0, "miembros": 0, "nombre": "Redil", "emblema": "assets/rebanos/rango-1.png"},
         {"desde": 1000, "miembros": 5, "nombre": "Aprisco", "emblema": "assets/rebanos/rango-2.png"},
         {"desde": 5000, "miembros": 10, "nombre": "Pradera", "emblema": "assets/rebanos/rango-3.png"},
         {"desde": 15000, "miembros": 15, "nombre": "Valle", "emblema": "assets/rebanos/rango-4.png"},
         {"desde": 35000, "miembros": 20, "nombre": "Monte Sion", "emblema": "assets/rebanos/rango-5.png"}]}'::jsonb
where key = 'rebanos';

update public.app_config set value = jsonb_set(value, '{titulos}', '[
  {"desde": 0, "miembros": 0, "color": "gris", "icono": "assets/rebanos/titulos/sembradores.png", "nombre": "Sembradores"},
  {"desde": 100000, "miembros": 5, "color": "verde", "icono": "assets/rebanos/titulos/cultivadores.png", "nombre": "Cultivadores"},
  {"desde": 500000, "miembros": 10, "color": "azul", "icono": "assets/rebanos/titulos/cosechadores.png", "nombre": "Cosechadores"},
  {"desde": 1500000, "miembros": 15, "color": "violeta", "icono": "assets/rebanos/titulos/sabios.png", "nombre": "Sabios"},
  {"desde": 3500000, "miembros": 20, "color": "dorado", "icono": "assets/rebanos/titulos/fieles.png", "nombre": "Fieles"}]'::jsonb)
where key = 'semillas';

-- Miembros que entraron al juego hace poco.
create or replace function public._rebano_activos(p_rebano bigint)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from public.rebano_miembros m
  join public.presence p on p.user_id = m.user_id
  where m.rebano_id = p_rebano
    and p.last_seen > now() - make_interval(days => coalesce((public._rebano_cfg() ->> 'activos_dias')::integer, 14));
$$;
revoke execute on function public._rebano_activos(bigint) from public, anon, authenticated;

-- Semillas de un rebaño: solo de los que siguen en él y desde que entraron
-- (del mes o de siempre). Las de quien se fue ya no cuentan para nadie.
create or replace function public._rebano_semillas(p_rebano bigint, p_mes boolean)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(s.cantidad), 0)
  from public.semillas_log s
  join public.rebano_miembros m on m.rebano_id = p_rebano and m.user_id = s.user_id
  where s.rebano_id = p_rebano
    and s.creado >= m.unido
    and (not p_mes or s.creado >= public._mes());
$$;

-- Número de rango: por perlas, pero sin pasar del que permiten los
-- miembros activos.
create or replace function public._rebano_rango_de(p_rebano bigint)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(1, coalesce((
    select max(x.n)::integer
    from jsonb_array_elements(public._rebano_cfg() -> 'rangos') with ordinality x(v, n)
    where r.perlas >= coalesce((x.v ->> 'desde')::integer, 0)
      and public._rebano_activos(r.id) >= coalesce((x.v ->> 'miembros')::integer, 0)), 1))
  from public.rebanos r where r.id = p_rebano;
$$;
revoke execute on function public._rebano_rango_de(bigint) from public, anon, authenticated;

-- Título: por semillas (de los que están), con el mismo límite.
create or replace function public._rebano_titulo_de(p_rebano bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select t from jsonb_array_elements(
      coalesce((select value -> 'titulos' from public.app_config where key = 'semillas'), '[]'::jsonb)) t
    where (t ->> 'desde')::bigint <= public._rebano_semillas(p_rebano, false)
      and public._rebano_activos(p_rebano) >= coalesce((t ->> 'miembros')::integer, 0)
    order by (t ->> 'desde')::bigint desc limit 1),
    '{"nombre": "Sembradores", "color": "gris"}'::jsonb);
$$;
revoke execute on function public._rebano_titulo_de(bigint) from public, anon, authenticated;

-- ------------------------------------------------------------ Historial
create table if not exists public.rebano_historial (
  rebano_id bigint primary key references public.rebanos (id) on delete cascade,
  rango_max integer not null default 1,
  titulo_max text not null default 'Sembradores',
  titulo_max_desde bigint not null default 0,
  perlas_max integer not null default 0,
  semillas_max bigint not null default 0,
  miembros_max integer not null default 0,
  activos_max integer not null default 0,
  actualizado timestamptz not null default now()
);
alter table public.rebano_historial enable row level security;
revoke all on public.rebano_historial from anon, authenticated;

-- Sube los récords si hoy los supera (nunca baja nada).
create or replace function public._rebano_record(p_rebano bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t jsonb := public._rebano_titulo_de(p_rebano);
begin
  if not exists (select 1 from public.rebanos where id = p_rebano) then
    return;
  end if;
  insert into public.rebano_historial as h (rebano_id, rango_max, titulo_max, titulo_max_desde,
    perlas_max, semillas_max, miembros_max, activos_max)
  select r.id, public._rebano_rango_de(r.id), coalesce(t ->> 'nombre', 'Sembradores'),
         coalesce((t ->> 'desde')::bigint, 0), r.perlas, public._rebano_semillas(r.id, false),
         (select count(*) from public.rebano_miembros m where m.rebano_id = r.id),
         public._rebano_activos(r.id)
  from public.rebanos r where r.id = p_rebano
  on conflict (rebano_id) do update set
    rango_max = greatest(h.rango_max, excluded.rango_max),
    titulo_max = case when excluded.titulo_max_desde > h.titulo_max_desde then excluded.titulo_max else h.titulo_max end,
    titulo_max_desde = greatest(h.titulo_max_desde, excluded.titulo_max_desde),
    perlas_max = greatest(h.perlas_max, excluded.perlas_max),
    semillas_max = greatest(h.semillas_max, excluded.semillas_max),
    miembros_max = greatest(h.miembros_max, excluded.miembros_max),
    activos_max = greatest(h.activos_max, excluded.activos_max),
    actualizado = now();
end;
$$;
revoke execute on function public._rebano_record(bigint) from public, anon, authenticated;

create or replace function public._rebano_record_disparo()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'rebanos' then
    perform public._rebano_record(new.id);
  else
    perform public._rebano_record(new.rebano_id);
  end if;
  return new;
end;
$$;
drop trigger if exists rebano_record_perlas on public.rebanos;
create trigger rebano_record_perlas after update of perlas on public.rebanos
  for each row execute function public._rebano_record_disparo();
drop trigger if exists rebano_record_semillas on public.semillas_log;
create trigger rebano_record_semillas after insert on public.semillas_log
  for each row when (new.rebano_id is not null) execute function public._rebano_record_disparo();
drop trigger if exists rebano_record_miembros on public.rebano_miembros;
create trigger rebano_record_miembros after insert on public.rebano_miembros
  for each row execute function public._rebano_record_disparo();

-- Historial de un rebaño (para la ficha): récords y cómo está hoy.
create or replace function public.rebano_historial(p_rebano bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'rango_max', coalesce(h.rango_max, 1),
    'titulo_max', coalesce(h.titulo_max, 'Sembradores'),
    'perlas_max', coalesce(h.perlas_max, 0),
    'semillas_max', coalesce(h.semillas_max, 0),
    'miembros_max', coalesce(h.miembros_max, 0),
    'activos_max', coalesce(h.activos_max, 0),
    'activos', public._rebano_activos(r.id),
    'activos_dias', coalesce((public._rebano_cfg() ->> 'activos_dias')::integer, 14),
    'rango', public._rebano_rango_de(r.id),
    'titulo', public._rebano_titulo_de(r.id),
    'creado', r.creado)
  from public.rebanos r
  left join public.rebano_historial h on h.rebano_id = r.id
  where r.id = p_rebano and auth.uid() is not null
    and r.grupo = public._grupo_edad(auth.uid());
$$;
revoke execute on function public.rebano_historial(bigint) from public, anon;
grant execute on function public.rebano_historial(bigint) to authenticated;

-- Cada 10 minutos: los rangos dependen de quién juega, así que los récords
-- se revisan para todos (son pocos rebaños; se puede espaciar si crecen).
create or replace function public._rebanos_records()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r bigint;
begin
  for r in select id from public.rebanos loop
    perform public._rebano_record(r);
  end loop;
end;
$$;
revoke execute on function public._rebanos_records() from public, anon, authenticated;

create or replace function public.notificaciones_preparar()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._desafios_barrer_todos();
  perform public._logros_barrer_todos();
  perform public._rebanos_records();
  return public._notificaciones_preparar_misiones();
end;
$$;
revoke execute on function public.notificaciones_preparar() from public, anon, authenticated;
grant execute on function public.notificaciones_preparar() to service_role;

-- Lo que había hasta hoy queda en el historial.
select public._rebanos_records();

-- public.rebano_ranking (de 20261201170000_rebanos.sql), con el rango y el título que piden miembros activos.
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
        'rango', public._rebano_rango_de(l.id), 'miembros', l.miembros,
        'es_mio', l.id = public._rebano_de(auth.uid())) order by l.puesto, l.nombre)
      from (select * from lista order by puesto limit 100) l), '[]'::jsonb),
    'mio', (select jsonb_build_object('puesto', l.puesto, 'perlas', l.perlas)
            from lista l where l.id = public._rebano_de(auth.uid())))
  where auth.uid() is not null;
$$;

-- public.rebano_mio (de 20261201190000_clanes_y_mensajes.sql), con el rango y el título que piden miembros activos.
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
          'rango', public._rebano_rango_de(x.id),
          'miembros', (select count(*) from public.rebano_miembros mm where mm.rebano_id = x.id),
          'de', public._desafio_nombre(i.de)) order by i.creada desc)
        from public.rebano_invitaciones i
        join public.rebanos x on x.id = i.rebano_id
        where i.user_id = me and x.grupo = public._grupo_edad(me)), '[]'::jsonb));
  end if;
  rango := public._rebano_rango_de(r.id);
  return jsonb_build_object(
    'rebano', jsonb_build_object(
      'id', r.id,
      'nombre', r.nombre,
      'codigo', r.codigo,
      'perlas', r.perlas,
      'rango', rango,
      'soy_dueno', r.dueno = me,
      'puesto', (select count(*) + 1 from public.rebanos x where x.grupo = r.grupo and x.perlas > r.perlas),
      -- Pedidos para entrar (solo los ve el pastor).
      'solicitudes', case when r.dueno = me then coalesce((
        select jsonb_agg(jsonb_build_object(
          'pid', s.user_id,
          'nombre', left(coalesce(nullif(trim(p.display_name), ''), ma.name, 'Jugador'), 24),
          'personaje', coalesce(ma.character_id, 'ovejita'),
          'color', p.avatar_color,
          'perlas', coalesce(pe.ganadas, 0)) order by s.creada)
        from public.rebano_solicitudes s
        join public.profiles p on p.user_id = s.user_id
        left join public.mascots ma on ma.user_id = s.user_id
        left join public.perlas pe on pe.user_id = s.user_id and pe.grupo = r.grupo
        where s.rebano_id = r.id), '[]'::jsonb) else '[]'::jsonb end,
      'miembros', (
        select jsonb_agg(jsonb_build_object(
          'pid', m.user_id,
          'nombre', left(coalesce(nullif(trim(p.display_name), ''), ma.name, 'Jugador'), 24),
          'personaje', coalesce(ma.character_id, 'ovejita'),
          'color', p.avatar_color,
          'perlas', m.perlas,
          'perlas_liga', coalesce(pl.ganadas, 0),
          'es_dueno', m.user_id = r.dueno,
          'es_yo', m.user_id = me,
          'online', coalesce(pr.last_seen > now() - interval '3 minutes', false))
          order by m.perlas desc, m.unido)
        from public.rebano_miembros m
        join public.profiles p on p.user_id = m.user_id
        left join public.mascots ma on ma.user_id = m.user_id
        left join public.presence pr on pr.user_id = m.user_id
        left join public.perlas pl on pl.user_id = m.user_id and pl.grupo = r.grupo
        where m.rebano_id = r.id)),
    'rangos', cfg -> 'rangos',
    'max_miembros', cfg -> 'max_miembros',
    'invitaciones', '[]'::jsonb);
end;
$$;

-- public.rebano_ver (de 20261203100000_rebano_aporte.sql), con el rango y el título que piden miembros activos.
create or replace function public.rebano_ver(p_id bigint)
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
  cuantos integer;
begin
  select * into r from public.rebanos where id = p_id;
  if me is null or not found or r.grupo <> public._grupo_edad(me) then
    return null;
  end if;
  select count(*) into cuantos from public.rebano_miembros where rebano_id = r.id;
  return jsonb_build_object(
    'id', r.id,
    'nombre', r.nombre,
    'codigo', r.codigo,
    'perlas', r.perlas,
    'rango', public._rebano_rango_de(r.id),
    'puesto', (select count(*) + 1 from public.rebanos x where x.grupo = r.grupo and x.perlas > r.perlas),
    'max_miembros', cfg -> 'max_miembros',
    'rangos', cfg -> 'rangos',
    'semillas_mes', public._rebano_semillas(r.id, true),
    'semillas', public._rebano_semillas(r.id, false),
    'titulo', public._rebano_titulo_de(r.id),
    'es_mio', public._rebano_de(me) = r.id,
    'ya_pedi', exists (select 1 from public.rebano_solicitudes s where s.rebano_id = r.id and s.user_id = me),
    'puedo_pedir', public._rebano_de(me) is null
                   and cuantos < coalesce((cfg ->> 'max_miembros')::integer, 20),
    'miembros', (
      select jsonb_agg(jsonb_build_object(
        'pid', m.user_id,
        'nombre', left(coalesce(nullif(trim(p.display_name), ''), ma.name, 'Jugador'), 24),
        'personaje', coalesce(ma.character_id, 'ovejita'),
        'color', p.avatar_color,
        'perlas', m.perlas,
        'perlas_liga', coalesce(pl.ganadas, 0),
        'semillas_mes', (select coalesce(sum(s.cantidad), 0) from public.semillas_log s
                         where s.user_id = m.user_id and s.rebano_id = r.id and s.creado >= public._mes()),
        'semillas', (select coalesce(sum(s.cantidad), 0) from public.semillas_log s
                     where s.user_id = m.user_id and s.rebano_id = r.id),
        'es_dueno', m.user_id = r.dueno,
        'es_yo', m.user_id = me,
        'online', coalesce(pr.last_seen > now() - interval '3 minutes', false))
        order by m.perlas desc, m.unido)
      from public.rebano_miembros m
      join public.profiles p on p.user_id = m.user_id
      left join public.mascots ma on ma.user_id = m.user_id
      left join public.presence pr on pr.user_id = m.user_id
      left join public.perlas pl on pl.user_id = m.user_id and pl.grupo = r.grupo
      where m.rebano_id = r.id));
end;
$$;

-- public.perfil_jugador (de 20261202140000_partida_mayores.sql), con el rango y el título que piden miembros activos.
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
    and public._mismo_grupo(p.user_id, auth.uid());
$$;

-- public.rebano_semillas (de 20261202240000_rebanos_semillas.sql), con el rango y el título que piden miembros activos.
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
    'titulo', public._rebano_titulo_de((select id from reb)),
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

-- public.liga_sabiduria (de 20261202240000_rebanos_semillas.sql), con el rango y el título que piden miembros activos.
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
        'titulo', public._rebano_titulo_de(p.id), 'es_mio', p.id = public._rebano_de(auth.uid()))
        order by p.puesto, p.nombre)
      from (select * from puestos order by puesto limit 100) p), '[]'::jsonb),
    'mio', (select jsonb_build_object('puesto', p.puesto, 'semillas', p.semillas)
            from puestos p where p.id = public._rebano_de(auth.uid())))
  where auth.uid() is not null;
$$;

-- public.competencia_crear (de 20261202250000_economia_nueva.sql), con el rango y el título que piden miembros activos.
create or replace function public.competencia_crear(p_capitulos text[], p_dias integer, p_tamano integer,
                                                    p_rebanos bigint[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb public.rebanos;
  miembros integer;
  maximo integer := coalesce((public._rebano_cfg() ->> 'max_miembros')::integer, 20);
  minimo integer;
  invitados bigint[];
  nuevo bigint;
  v_desde timestamptz;
begin
  select * into reb from public.rebanos where id = public._rebano_de(me);
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  if reb.dueno <> me then
    return jsonb_build_object('ok', false, 'reason', 'solo_pastor');
  end if;
  select count(*) into miembros from public.rebano_miembros where rebano_id = reb.id;
  minimo := case when miembros >= maximo then public._comp('{equipo_min_lleno}', 5)
                 else public._comp('{equipo_min}', 3) end;
  if p_tamano is null or p_tamano < minimo or p_tamano > least(maximo, miembros) then
    return jsonb_build_object('ok', false, 'reason', 'tamano_invalido', 'minimo', minimo);
  end if;
  if p_dias is null or p_dias < public._comp('{dias_min}', 3) or p_dias > public._comp('{dias_max}', 5) then
    return jsonb_build_object('ok', false, 'reason', 'dias_invalidos');
  end if;
  if coalesce(cardinality(p_capitulos), 0) = 0
     or cardinality(p_capitulos) > public._comp('{capitulos_max}', 40)
     or exists (select 1 from unnest(p_capitulos) x
                where public._segundos_capitulo(split_part(x, ':', 1),
                                                nullif(split_part(x, ':', 2), '')::integer) is null) then
    return jsonb_build_object('ok', false, 'reason', 'capitulos_invalidos');
  end if;
  -- Invitados: otros rebaños del mismo grupo con suficientes miembros (y,
  -- si está activo, de título parecido).
  select array_agg(distinct r.id) into invitados
  from public.rebanos r
  where r.id = any (p_rebanos) and r.id <> reb.id and r.grupo = reb.grupo
    and (select count(*) from public.rebano_miembros m where m.rebano_id = r.id) >= p_tamano
    and (not coalesce((select (value ->> 'mismo_nivel')::boolean from public.app_config
                         where key = 'competencias'), false) or abs(
          coalesce((select (t ->> 'desde')::bigint from jsonb_array_elements(
             (select value -> 'titulos' from public.app_config where key = 'semillas')) t
           where (t ->> 'nombre') = public._rebano_titulo_de(r.id) ->> 'nombre'), 0)
          - coalesce((select (t ->> 'desde')::bigint from jsonb_array_elements(
             (select value -> 'titulos' from public.app_config where key = 'semillas')) t
           where (t ->> 'nombre') = public._rebano_titulo_de(reb.id) ->> 'nombre'), 0))
          <= 25000);
  if coalesce(cardinality(invitados), 0) + 1 < public._comp('{rebanos_min}', 2)
     or coalesce(cardinality(invitados), 0) + 1 > public._comp('{rebanos_max}', 10) then
    return jsonb_build_object('ok', false, 'reason', 'rebanos_invalidos');
  end if;
  if exists (select 1 from public.competencia_rebanos cr join public.rebano_competencias c on c.id = cr.comp_id
             where cr.rebano_id = reb.id and cr.estado <> 'rechazado' and not c.cancelado and c.cerrado is null) then
    return jsonb_build_object('ok', false, 'reason', 'ya_compite');
  end if;
  if (select count(*) from public.rebano_competencias
      where creador_rebano = reb.id and creado >= public._mes()) >= public._comp('{por_mes}', 4) then
    return jsonb_build_object('ok', false, 'reason', 'limite_mes');
  end if;
  v_desde := now() + make_interval(hours => public._comp('{horas_para_aceptar}', 12)::integer);
  insert into public.rebano_competencias (creador_rebano, capitulos, tamano, desde, hasta)
    values (reb.id, (select array_agg(distinct x) from unnest(p_capitulos) x), p_tamano,
            v_desde, v_desde + make_interval(days => p_dias))
    returning id into nuevo;
  insert into public.competencia_rebanos (comp_id, rebano_id, estado) values (nuevo, reb.id, 'aceptado');
  insert into public.competencia_rebanos (comp_id, rebano_id) select nuevo, unnest(invitados);
  perform public._aviso(r.dueno, 'competencia', '¡Desafío entre rebaños!',
    '«' || reb.nombre || '» invita a tu rebaño a una competencia de lectura. Acepta en tu rebaño.',
    jsonb_build_object('comp_id', nuevo))
  from public.rebanos r where r.id = any (invitados);
  return jsonb_build_object('ok', true, 'id', nuevo, 'invitados', cardinality(invitados));
end;
$$;

-- public.competencia_candidatos (de 20261202250000_economia_nueva.sql), con el rango y el título que piden miembros activos.
create or replace function public.competencia_candidatos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', r.id, 'nombre', r.nombre,
    'miembros', (select count(*) from public.rebano_miembros m where m.rebano_id = r.id),
    'titulo', public._rebano_titulo_de(r.id))
    order by r.perlas desc, r.nombre), '[]'::jsonb)
  from public.rebanos r
  where r.grupo = public._grupo_edad(auth.uid()) and r.id <> coalesce(public._rebano_de(auth.uid()), 0)
    and auth.uid() is not null;
$$;
