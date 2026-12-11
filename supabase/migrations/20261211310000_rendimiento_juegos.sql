-- Rendimiento de los juegos en cada teléfono.
--
-- La app anota su teléfono (marca, modelo, sistema, memoria) una vez por
-- apertura (anotar_equipo) y cada partida de un juego HTML guarda cuántos
-- cuadros por segundo logró (plays.datos: fps promedio, fps_bajo = el peor
-- segundo, memoria_gb, nucleos, resolucion, webgl).
--
-- Cuando una partida anduvo lenta (por debajo de lo que dice app_config
-- 'rendimiento'), la tarea avisar-rendimiento (Supabase, cada hora) manda un
-- correo al administrador con el jugador, el juego y el teléfono. El
-- informe completo por teléfono y juego: select * from rendimiento_informe(30).

create table if not exists public.equipos (
  user_id uuid not null references auth.users (id) on delete cascade,
  modelo text not null,
  marca text not null,
  sistema text not null,
  memoria_mb integer,
  poca_memoria boolean not null default false,
  version_app text,
  visto timestamptz not null default now(),
  primary key (user_id, modelo)
);
alter table public.equipos enable row level security;
-- Sin políticas: nadie lo lee ni escribe directo; solo anotar_equipo.

create or replace function public.anotar_equipo(
  p_marca text, p_modelo text, p_sistema text,
  p_memoria_mb integer default null, p_poca_memoria boolean default false,
  p_version text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or coalesce(trim(p_modelo), '') = '' then
    return;
  end if;
  insert into public.equipos (user_id, modelo, marca, sistema, memoria_mb, poca_memoria, version_app, visto)
  values (auth.uid(), left(trim(p_modelo), 80), left(coalesce(trim(p_marca), ''), 60),
          left(coalesce(trim(p_sistema), ''), 80),
          case when p_memoria_mb between 1 and 1048576 then p_memoria_mb end,
          coalesce(p_poca_memoria, false), left(p_version, 20), now())
  on conflict (user_id, modelo) do update
    set marca = excluded.marca, sistema = excluded.sistema,
        memoria_mb = excluded.memoria_mb, poca_memoria = excluded.poca_memoria,
        version_app = excluded.version_app, visto = now();
end;
$$;
revoke execute on function public.anotar_equipo(text, text, text, integer, boolean, text) from public, anon;
grant execute on function public.anotar_equipo(text, text, text, integer, boolean, text) to authenticated;

-- Cuándo una partida anduvo lenta: promedio de cuadros por segundo por
-- debajo de fps_minimo, o un momento peor que fps_bajo_minimo. Una pantalla
-- fluida da 60; a menos de 45 se nota, a menos de 25 se traba.
insert into public.app_config (key, value)
values ('rendimiento', jsonb_build_object('fps_minimo', 45, 'fps_bajo_minimo', 25))
on conflict (key) do nothing;

-- Partidas lentas ya avisadas (para no repetir el correo).
create table if not exists public.rendimiento_avisado (
  play_id bigint primary key references public.plays (id) on delete cascade,
  avisado timestamptz not null default now()
);
alter table public.rendimiento_avisado enable row level security;

-- El teléfono con el que jugó (el último visto antes de terminar la partida).
create or replace function public._equipo_de(p_user uuid, p_cuando timestamptz)
returns public.equipos
language sql
stable
security definer
set search_path = ''
as $$
  select e.* from public.equipos e
  where e.user_id = p_user
  order by (e.visto <= p_cuando + interval '1 day') desc, e.visto desc
  limit 1;
$$;
revoke execute on function public._equipo_de(uuid, timestamptz) from public, anon, authenticated;

-- Partidas lentas de los últimos 7 días que todavía no se avisaron.
create or replace function public.rendimiento_por_avisar()
returns table (play_id bigint, jugador text, juego text, terminada timestamptz,
               fps integer, fps_bajo integer, memoria_gb integer, nucleos integer,
               resolucion numeric, webgl boolean, marca text, modelo text, sistema text,
               memoria_mb integer, poca_memoria boolean, version_app text)
language sql
stable
security definer
set search_path = ''
as $$
  with u as (select value from public.app_config where key = 'rendimiento')
  select p.id, coalesce(nullif(trim(pr.display_name), ''), 'sin nombre'), p.game, p.finished_at,
         (p.datos ->> 'fps')::int, (p.datos ->> 'fps_bajo')::int,
         (p.datos ->> 'memoria_gb')::int, (p.datos ->> 'nucleos')::int,
         round((p.datos ->> 'resolucion')::numeric / 10, 1), (p.datos ->> 'webgl')::int = 1,
         e.marca, e.modelo, e.sistema, e.memoria_mb, e.poca_memoria, e.version_app
  from public.plays p
  cross join u
  left join public.profiles pr on pr.user_id = p.user_id
  left join lateral public._equipo_de(p.user_id, p.finished_at) e on true
  where p.finished_at > now() - interval '7 days'
    and p.datos ? 'fps'
    and ((p.datos ->> 'fps')::int < (u.value ->> 'fps_minimo')::int
         or (p.datos ->> 'fps_bajo')::int < (u.value ->> 'fps_bajo_minimo')::int)
    and not exists (select 1 from public.rendimiento_avisado a where a.play_id = p.id)
  order by p.finished_at;
$$;
revoke execute on function public.rendimiento_por_avisar() from public, anon, authenticated;

create or replace function public.rendimiento_avisados(p_ids bigint[])
returns integer
language sql
security definer
set search_path = ''
as $$
  with m as (
    insert into public.rendimiento_avisado (play_id)
    select unnest(p_ids)
    on conflict do nothing
    returning 1
  )
  select count(*)::integer from m;
$$;
revoke execute on function public.rendimiento_avisados(bigint[]) from public, anon, authenticated;

-- Informe: cómo anda cada juego en cada teléfono en los últimos p_dias.
create or replace function public.rendimiento_informe(p_dias integer default 30)
returns table (marca text, modelo text, sistema text, memoria_mb integer, juego text,
               partidas bigint, jugadores bigint, fps_promedio numeric, fps_peor integer,
               lentas bigint)
language sql
stable
security definer
set search_path = ''
as $$
  with u as (select value from public.app_config where key = 'rendimiento'),
  p as (
    select pl.*, e.marca, e.modelo, e.sistema, e.memoria_mb
    from public.plays pl
    left join lateral public._equipo_de(pl.user_id, pl.finished_at) e on true
    where pl.finished_at > now() - make_interval(days => greatest(1, least(p_dias, 365)))
      and pl.datos ? 'fps'
  )
  select coalesce(p.marca, '?'), coalesce(p.modelo, 'sin dato'), max(p.sistema), max(p.memoria_mb), p.game,
         count(*), count(distinct p.user_id),
         round(avg((p.datos ->> 'fps')::int), 1), min((p.datos ->> 'fps_bajo')::int),
         count(*) filter (where (p.datos ->> 'fps')::int < (u.value ->> 'fps_minimo')::int
                             or (p.datos ->> 'fps_bajo')::int < (u.value ->> 'fps_bajo_minimo')::int)
  from p cross join u
  group by 1, 2, p.game
  order by 8 asc nulls last;
$$;
revoke execute on function public.rendimiento_informe(integer) from public, anon, authenticated;

-- Cada hora (minuto 27), si hay partidas lentas nuevas, el correo.
do $$
begin
  if to_regclass('cron.job') is null or to_regnamespace('net') is null then
    return;
  end if;
  if exists (select 1 from cron.job where jobname = 'avisar-rendimiento') then
    perform cron.unschedule('avisar-rendimiento');
  end if;
  perform cron.schedule('avisar-rendimiento', '27 * * * *',
    $c$select public._llamar_funcion('avisar-rendimiento', true)$c$);
end;
$$;
