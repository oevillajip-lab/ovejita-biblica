-- Desafíos justos (todo se ajusta en app_config.desafios, sin compilar):
--  * perla_max_diferencia: si el ganador está más de N escalones de liga por
--    encima del perdedor, no gana perla (el de abajo que le gana a uno de
--    arriba sí la gana). 6 escalones = 2 rangos.
--  * azar_max_diferencia: «Rival al azar» busca primero a alguien a N
--    escalones o menos; si no hay, cualquiera de su edad.
-- Y el historial de desafíos por período (30 días, año, todo).

update public.app_config
  set value = value || '{"perla_max_diferencia": 6, "azar_max_diferencia": 3}'::jsonb
  where key = 'desafios' and not (value ? 'perla_max_diferencia');

-- Escalón de liga (0 = sin rango) para unas perlas, con los umbrales del
-- servidor (ligas.umbrales).
create or replace function public._liga_paso(p_perlas integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from jsonb_array_elements_text(
    coalesce((select value -> 'umbrales' from public.app_config where key = 'ligas'), '[]'::jsonb)) u
  where coalesce(p_perlas, 0) >= u::integer;
$$;
revoke execute on function public._liga_paso(integer) from public, anon, authenticated;

create or replace function public._perlas_de(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select ganadas from public.perlas
                   where user_id = p_user and grupo = public._grupo_edad(p_user)), 0);
$$;
revoke execute on function public._perlas_de(uuid) from public, anon, authenticated;

-- ¿Gana perla el que ganó a este perdedor? No si está muy por encima.
create or replace function public._perla_justa(p_ganador uuid, p_perdedor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public._liga_paso(public._perlas_de(p_ganador)) - public._liga_paso(public._perlas_de(p_perdedor))
         <= coalesce((public._desafio_cfg() ->> 'perla_max_diferencia')::integer, 6);
$$;
revoke execute on function public._perla_justa(uuid, uuid) from public, anon, authenticated;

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
  v_perdedor uuid;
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
        || case when public._perla_ok(v_ganador) and public._perla_justa(v_ganador, p_abandono)
                then '{"perla": 1}'::jsonb else '{}'::jsonb end;
    else
      premio := coalesce(public._desafio_cfg() -> 'premios' -> 'abandono', '{}'::jsonb);
    end if;
    update public.desafios set estado = 'terminado', terminado = now(), abandono = p_abandono,
      ganador = v_ganador,
      premio_retador = case when v_ganador = d.retador then premio else null end,
      premio_rival = case when v_ganador = d.rival then premio else null end,
      cobrado_retador = v_ganador <> d.retador, cobrado_rival = v_ganador <> d.rival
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
    update public.desafios set estado = 'terminado', terminado = now(), empate = true,
      premio_retador = premio, premio_rival = premio
    where id = p_id;
    return;
  end if;
  v_ganador := case when cmp > 0 then d.retador else d.rival end;
  v_perdedor := case when cmp > 0 then d.rival else d.retador end;
  premio := public._desafio_premio(least(d.retador_aciertos, d.rival_aciertos),
                                   greatest(d.retador_aciertos, d.rival_aciertos));
  perla := case when public._perla_ok(v_ganador) and public._perla_justa(v_ganador, v_perdedor)
                then '{"perla": 1}'::jsonb else '{}'::jsonb end;
  update public.desafios set estado = 'terminado', terminado = now(), ganador = v_ganador,
    premio_retador = premio || case when v_ganador = d.retador then perla else '{}'::jsonb end,
    premio_rival = premio || case when v_ganador = d.rival then perla else '{}'::jsonb end
  where id = p_id;
  if perla ? 'perla' then
    perform public._desafio_perla(v_ganador);
  end if;
  perform public._desafio_revisar(p_id);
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
  mi_paso integer;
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
  mias := public._perlas_de(me);
  mi_paso := public._liga_paso(mias);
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
  -- Primero los de un rango parecido; si no hay, cualquiera.
  order by abs(public._liga_paso(coalesce(pe.ganadas, 0)) - mi_paso)
             > coalesce((cfg ->> 'azar_max_diferencia')::integer, 3),
           abs(coalesce(pe.ganadas, 0) - mias) + random() * 6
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

-- Historial: mis desafíos terminados de los últimos p_dias días (null =
-- todos), los más nuevos primero (hasta 300).
create or replace function public.desafio_historial(p_dias integer default 30)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(public.desafio_ver(x.id) || jsonb_build_object('revancha_de', x.revancha_de)
                            order by x.terminado desc), '[]'::jsonb)
  from (
    select d.id, d.revancha_de, d.terminado
    from public.desafios d
    where auth.uid() in (d.retador, d.rival)
      and d.estado = 'terminado'
      and (p_dias is null or d.terminado > now() - make_interval(days => p_dias))
    order by d.terminado desc
    limit 300
  ) x;
$$;
revoke execute on function public.desafio_historial(integer) from public, anon;
grant execute on function public.desafio_historial(integer) to authenticated;
