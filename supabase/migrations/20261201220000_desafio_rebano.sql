-- Desafío de Junta tu rebaño: un minuto, ovejas sin límite, las mismas
-- ovejas (misma semilla) para los dos. Gana el que junta más ovejas.

alter table public.desafios drop constraint desafios_juego_check;
alter table public.desafios add constraint desafios_juego_check
  check (juego in ('trivia', 'girar', 'laberinto', 'memoria', 'bloques', 'honda', 'rebano'));

update public.app_config
set value = jsonb_set(value, '{minijuegos,rebano}',
                      '{"segundos": 60, "max_puntos": 300}'::jsonb, true)
where key = 'desafios';

create or replace function public._desafio_juegos()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['trivia', 'girar', 'laberinto', 'memoria', 'bloques', 'honda', 'rebano'];
$$;

create or replace function public._desafio_es_mini(p_juego text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_juego in ('laberinto', 'memoria', 'bloques', 'honda', 'rebano');
$$;

-- Igual que antes; Junta tu rebaño se valida como la honda (un minuto
-- completo y un tope de puntos) y su valor son las ovejas juntadas.
create or replace function public.desafio_mini_terminar(
  p_id bigint, p_ms integer, p_puntos integer, p_extra integer, p_completo boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
  m public.desafio_marcas;
  c jsonb;
  pared numeric;
  ok boolean := true;
  v integer;
  v_ms integer := greatest(coalesce(p_ms, 0), 0);
  v_extra integer := least(greatest(coalesce(p_extra, 0), 0), 999);
begin
  select * into d from public.desafios where id = p_id for update;
  if not found or not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn');
  end if;
  select * into m from public.desafio_marcas where desafio_id = p_id and user_id = me for update;
  if not found or m.terminado is not null then
    return jsonb_build_object('ok', false, 'reason', 'not_started');
  end if;
  c := coalesce(public._desafio_cfg() -> 'minijuegos' -> d.juego, '{}'::jsonb);
  pared := extract(epoch from (now() - m.empezado)) * 1000;
  if d.juego in ('honda', 'rebano') then
    -- Un minuto de juego: no se puede terminar antes.
    ok := pared >= coalesce((c ->> 'segundos')::integer, 60) * 1000 - 3000
          and coalesce(p_puntos, 0) between 0 and coalesce((c ->> 'max_puntos')::integer, 3000);
  else
    ok := v_ms <= pared + 5000
          and pared <= (coalesce((c ->> 'max_seg')::integer, 600) + 60) * 1000
          and (d.juego = 'bloques' or not coalesce(p_completo, false)
               or v_ms >= coalesce((c ->> 'min_seg')::integer, 5) * 1000);
  end if;
  v := case
    when not ok then 0
    when d.juego in ('laberinto', 'memoria') then
      case when coalesce(p_completo, false) then (1000000000 / greatest(v_ms, 1))::integer else 0 end
    when d.juego = 'bloques' then
      (least(v_ms, coalesce((c ->> 'max_seg')::integer, 900) * 1000) / 100) * 1000 + v_extra
    when d.juego = 'rebano' then greatest(coalesce(p_puntos, 0), 0) * 1000
    else greatest(coalesce(p_puntos, 0), 0) * 1000 + 999 - v_extra
  end;
  update public.desafio_marcas set
    terminado = now(), ms = v_ms, puntos = p_puntos, extra = v_extra,
    completo = ok and coalesce(p_completo, d.juego in ('bloques', 'honda', 'rebano')), valor = v
  where desafio_id = p_id and user_id = me;
  if me = d.retador then
    update public.desafios set retador_aciertos = v where id = p_id;
  else
    update public.desafios set rival_aciertos = v where id = p_id;
  end if;
  perform public._desafio_fin_turno(p_id, me);
  return jsonb_build_object('ok', true, 'valida', ok) || public.desafio_ver(p_id);
end;
$$;
revoke all on function public.desafio_mini_terminar(bigint, integer, integer, integer, boolean) from public, anon;
grant execute on function public.desafio_mini_terminar(bigint, integer, integer, integer, boolean) to authenticated;
