-- Desafíos sin límite entre los mismos dos (mismo_amigo_veces = 0). Lo que
-- se limita es la perla: contra un mismo rival, solo las primeras
-- perlas_mismo_rival_dia victorias del día (3) la dan; después se gana igual,
-- con el premio de siempre pero sin perla. Así, desafiarse sin fin con una
-- segunda cuenta no da perlas infinitas; contra otros rivales se vuelve a
-- ganar. Las perlas en total no tienen tope.

update public.app_config
   set value = value || '{"mismo_amigo_veces": 0, "perlas_mismo_rival_dia": 3}'::jsonb
 where key = 'desafios';

create or replace function public._desafio_pareja(p_yo uuid, p_otro uuid)
returns table (estado text, libre_desde timestamptz, revancha_de bigint, revancha_juego text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._desafio_cfg();
  h_rechazo interval := make_interval(hours => coalesce((cfg ->> 'rechazo_horas')::integer, 6));
  h_jugado interval := make_interval(hours => coalesce((cfg ->> 'mismo_amigo_horas')::integer, 24));
  -- 0 (o sin dato): sin límite de desafíos entre los mismos.
  veces integer := coalesce((cfg ->> 'mismo_amigo_veces')::integer, 0);
  jugado timestamptz;
  rechazo timestamptz;
  abierto boolean;
  hechos integer;
  libre timestamptz;
  orig public.desafios;
begin
  -- Último desafío entre los dos (una revancha cuenta con la hora del suyo).
  select max(coalesce(o.creado, d.creado)) into jugado
  from public.desafios d
  left join public.desafios o on o.id = d.revancha_de
  where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
    and d.estado not in ('rechazado', 'anulado');
  -- Rechazos de desafíos normales (rechazar una revancha no acorta nada).
  select max(d.terminado) into rechazo
  from public.desafios d
  where d.retador = p_yo and d.rival = p_otro and d.estado = 'rechazado' and d.revancha_de is null;
  select exists (
    select 1 from public.desafios d
    where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
      and d.estado in ('retador', 'esperando', 'rival')) into abierto;

  if abierto then
    return query select 'pendiente'::text, null::timestamptz, null::bigint, null::text;
    return;
  end if;
  if rechazo is not null and rechazo + h_rechazo > now() and (jugado is null or jugado < rechazo) then
    return query select 'rechazo'::text, rechazo + h_rechazo, null::bigint, null::text;
    return;
  end if;

  -- ¿Me desafiaron, ya se jugó y todavía no hubo revancha? Solo la del
  -- último desafío jugado entre los dos.
  select d.* into orig
  from public.desafios d
  where d.retador = p_otro and d.rival = p_yo
    and d.estado = 'terminado' and d.revancha_de is null
    and d.creado + h_jugado > now()
    and not exists (select 1 from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado')
  order by d.creado desc limit 1;
  if orig.id is not null and orig.creado <> jugado then
    orig := null;
  end if;

  -- Desafíos (sin contar revanchas) de la ventana.
  select count(*) into hechos
  from public.desafios d
  where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
    and d.estado not in ('rechazado', 'anulado') and d.revancha_de is null
    and d.creado + h_jugado > now();
  if veces > 0 and hechos >= veces then
    -- Se libera un lugar cuando vence el que sobra de los más viejos.
    select d.creado + h_jugado into libre
    from public.desafios d
    where ((d.retador = p_yo and d.rival = p_otro) or (d.retador = p_otro and d.rival = p_yo))
      and d.estado not in ('rechazado', 'anulado') and d.revancha_de is null
      and d.creado + h_jugado > now()
    order by d.creado
    offset hechos - veces limit 1;
    return query select 'jugaron'::text, libre, orig.id, orig.juego;
    return;
  end if;
  return query select 'libre'::text, null::timestamptz, orig.id, orig.juego;
end;
$$;
revoke execute on function public._desafio_pareja(uuid, uuid) from public, anon, authenticated;

-- ¿Gana perla el que ganó a este perdedor? No si está muy por encima en la
-- liga, ni si ya le ganó perlas_mismo_rival_dia veces hoy (con perla).
create or replace function public._perla_justa(p_ganador uuid, p_perdedor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public._liga_paso(public._perlas_de(p_ganador)) - public._liga_paso(public._perlas_de(p_perdedor))
           <= coalesce((public._desafio_cfg() ->> 'perla_max_diferencia')::integer, 6)
     and (coalesce((public._desafio_cfg() ->> 'perlas_mismo_rival_dia')::integer, 0) <= 0
          or (select count(*) from public.desafios d
               where d.estado = 'terminado' and d.ganador = p_ganador
                 and p_perdedor in (d.retador, d.rival)
                 and (d.terminado at time zone 'America/Asuncion')::date = public.game_day()
                 and case when d.ganador = d.retador then d.premio_retador else d.premio_rival end ? 'perla')
             < (public._desafio_cfg() ->> 'perlas_mismo_rival_dia')::integer);
$$;
revoke execute on function public._perla_justa(uuid, uuid) from public, anon, authenticated;
