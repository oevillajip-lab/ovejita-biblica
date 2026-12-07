-- Tiempo de juego y versión instalada de cada jugador, para el panel.
--
-- El juego ya avisa «estoy acá» cada 90 segundos mientras está abierto
-- (ping_presence). Con eso alcanza para medir: si el aviso anterior fue hace
-- menos de 3 minutos, ese rato estuvo jugando y se suma a su día. Si fue
-- hace más, recién vuelve: no se suma nada (el teléfono pudo estar guardado).
--
-- Además el aviso trae la versión instalada. Las versiones viejas de la app
-- llaman sin datos y siguen andando igual: solo no se sabe su versión.

alter table public.presence
  add column if not exists version text,
  add column if not exists primera_vez timestamptz not null default now();

comment on column public.presence.version is
  'Versión de la app con la que se conectó la última vez.';

-- Minutos de juego por día (día del juego, hora de Paraguay).
create table if not exists public.conexiones_dia (
  user_id uuid not null references auth.users (id) on delete cascade,
  dia date not null,
  minutos numeric(7, 2) not null default 0,
  entradas integer not null default 0,
  primera timestamptz not null default now(),
  ultima timestamptz not null default now(),
  primary key (user_id, dia)
);

comment on table public.conexiones_dia is
  'Cuánto jugó cada uno por día (sale de los avisos de ping_presence).';

alter table public.conexiones_dia enable row level security;
-- Sin políticas: solo la escriben y la leen las funciones de abajo.
revoke all on public.conexiones_dia from anon, authenticated;

-- La de antes no tenía datos: se reemplaza por una con la versión opcional,
-- así la app vieja (que llama sin nada) sigue cayendo acá.
drop function if exists public.ping_presence();

create or replace function public.ping_presence(p_version text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  antes timestamptz;
  hoy date := (now() at time zone 'America/Asuncion')::date;
  rato numeric := 0;
  vuelve boolean;
begin
  if me is null then
    return;
  end if;

  select last_seen into antes from public.presence where user_id = me;
  vuelve := antes is null or antes < now() - interval '3 minutes';
  if not vuelve then
    rato := extract(epoch from (now() - antes)) / 60.0;
  end if;

  insert into public.presence (user_id, last_seen, version)
  values (me, now(), nullif(left(btrim(p_version), 40), ''))
  on conflict (user_id) do update
    set last_seen = excluded.last_seen,
        version = coalesce(excluded.version, public.presence.version);

  insert into public.conexiones_dia (user_id, dia, minutos, entradas)
  values (me, hoy, rato, case when vuelve then 1 else 0 end)
  on conflict (user_id, dia) do update
    set minutos = public.conexiones_dia.minutos + excluded.minutos,
        entradas = public.conexiones_dia.entradas + excluded.entradas,
        ultima = now();
end;
$$;

revoke all on function public.ping_presence(text) from public, anon;
grant execute on function public.ping_presence(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Para el panel: cuánto juega cada uno, desde cuándo y con qué versión.
-- Lo de siempre: comprueba quién llama (_es_admin).
create or replace function public.panel_conexiones(p_pid uuid default null)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '{}'::jsonb else
    jsonb_build_object(
      -- Un jugador: su último mes, día por día.
      'dias', case when p_pid is null then '[]'::jsonb else
        coalesce((select jsonb_agg(jsonb_build_object(
                    'dia', c.dia, 'minutos', round(c.minutos),
                    'entradas', c.entradas, 'primera', c.primera,
                    'ultima', c.ultima) order by c.dia desc)
                    from public.conexiones_dia c
                   where c.user_id = p_pid
                     and c.dia > current_date - 31), '[]'::jsonb) end,
      -- Todos: cuántos con cada versión, y cuántos jugaron hoy y en la semana.
      'versiones', coalesce((select jsonb_object_agg(v, n) from (
                    select coalesce(version, 'sin dato') v, count(*) n
                      from public.presence
                     where last_seen > now() - interval '30 days'
                     group by 1) x), '{}'::jsonb),
      'hoy', (select count(*) from public.conexiones_dia
               where dia = (now() at time zone 'America/Asuncion')::date),
      'semana', (select count(distinct user_id) from public.conexiones_dia
                  where dia > (now() at time zone 'America/Asuncion')::date - 7),
      'en_linea', (select count(*) from public.presence
                    where last_seen > now() - interval '3 minutes'))
  end;
$$;

grant execute on function public.panel_conexiones(uuid) to authenticated;

-- La lista de jugadores del panel suma: última conexión, versión y minutos.
create or replace function public.panel_jugadores(
  p_texto text default null,
  p_limite integer default 40
)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else
    coalesce((select jsonb_agg(f order by f ->> 'nombre') from (
      select jsonb_build_object(
        'pid', p.user_id,
        'nombre', coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'),
        'codigo', p.codigo,
        'liga', public._grupo_edad(p.user_id),
        'ovejita', m.name,
        'creado', p.created_at,
        'paradas', coalesce((select max(mp.stops_done) from public.map_progress mp
                              where mp.user_id = p.user_id), 0),
        'pasos', coalesce((select max(pp.steps) from public.player_progress pp
                            where pp.user_id = p.user_id), 0),
        'reportes', (select count(*) from public.reportes r
                      where r.user_id = p.user_id),
        'sancion', (select jsonb_build_object('nivel', s.nivel, 'hasta', s.hasta,
                                              'motivo', s.motivo)
                      from public.sanciones s where s.user_id = p.user_id),
        'ultima_conexion', pr.last_seen,
        'en_linea', coalesce(pr.last_seen > now() - interval '3 minutes', false),
        'version', pr.version,
        'minutos_hoy', coalesce((select round(c.minutos) from public.conexiones_dia c
                                  where c.user_id = p.user_id
                                    and c.dia = (now() at time zone 'America/Asuncion')::date), 0),
        'minutos_semana', coalesce((select round(sum(c.minutos)) from public.conexiones_dia c
                                     where c.user_id = p.user_id
                                       and c.dia > (now() at time zone 'America/Asuncion')::date - 7), 0),
        'minutos_total', coalesce((select round(sum(c.minutos)) from public.conexiones_dia c
                                    where c.user_id = p.user_id), 0),
        'dias_jugados', (select count(*) from public.conexiones_dia c
                          where c.user_id = p.user_id)
      ) as f
      from public.profiles p
      left join public.mascots m on m.user_id = p.user_id
      left join public.presence pr on pr.user_id = p.user_id
      where p_texto is null or btrim(p_texto) = ''
         or upper(p.codigo) = upper(btrim(p_texto))
         or coalesce(nullif(trim(p.display_name), ''), m.name, '')
              ilike '%' || btrim(p_texto) || '%'
      order by p.created_at desc
      limit least(greatest(p_limite, 1), 200)
    ) x), '[]'::jsonb)
  end;
$$;
