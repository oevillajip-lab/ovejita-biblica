-- 1. Partidas de jóvenes y adultos: al cambiar de rango la partida se MUEVE
--    (antes se copiaba y la vieja quedaba como copia duplicada).
-- 2. Desafíos: cada marca guarda todos sus datos; el ganador se decide en
--    orden (dato principal y desempates) y el resultado muestra el marcador
--    completo con lo que decidió.
-- 3. Invitaciones, pedidos y solicitudes no se repiten: una vez enviados
--    quedan pendientes hasta que el otro responda.

-- ---------------------------------------------------------------------------
-- 1. Partidas
-- ---------------------------------------------------------------------------

create or replace function public._copiar_partida(p_user uuid, p_desde text, p_hacia text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t text;
  cols text;
begin
  foreach t in array array['wallets', 'player_progress', 'map_progress', 'minigame_progress',
                           'daily_missions', 'trivia_stats', 'trivia_seen', 'zone_claims',
                           'plays', 'lecturas'] loop
    select string_agg(quote_ident(column_name), ', ' order by ordinal_position) into cols
    from information_schema.columns
    where table_schema = 'public' and table_name = t and column_name not in ('id', 'slot');
    execute format('delete from public.%I where user_id = $1 and slot = $2', t) using p_user, p_hacia;
    execute format('insert into public.%I (%s, slot) select %s, $3 from public.%I where user_id = $1 and slot = $2',
                   t, cols, cols, t) using p_user, p_desde, p_hacia;
    -- Se mueve: la partida queda en un solo lugar.
    execute format('delete from public.%I where user_id = $1 and slot = $2', t) using p_user, p_desde;
  end loop;
end;
$$;
revoke execute on function public._copiar_partida(uuid, text, text) from public, anon, authenticated;

-- Limpieza de las copias viejas: si alguien tiene partida de jóvenes y de
-- adultos, vale la de su rango actual (si es niño, la que se usó último).
do $$
declare
  r record;
  t text;
begin
  for r in
    select p.user_id,
           case
             when p.age_group = 'teens_12_17' then 'adultos'
             when p.age_group = 'adults' then 'jovenes'
             when (select updated_at from public.wallets where user_id = p.user_id and slot = 'jovenes')
                  >= (select updated_at from public.wallets where user_id = p.user_id and slot = 'adultos')
               then 'adultos'
             else 'jovenes'
           end as sobra
    from public.profiles p
    where exists (select 1 from public.wallets w where w.user_id = p.user_id and w.slot = 'jovenes')
      and exists (select 1 from public.wallets w where w.user_id = p.user_id and w.slot = 'adultos')
  loop
    foreach t in array array['wallets', 'player_progress', 'map_progress', 'minigame_progress',
                             'daily_missions', 'trivia_stats', 'trivia_seen', 'zone_claims',
                             'plays', 'lecturas'] loop
      execute format('delete from public.%I where user_id = $1 and slot = $2', t) using r.user_id, r.sobra;
    end loop;
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. Desafíos: datos, desempate y marcador
-- ---------------------------------------------------------------------------

alter table public.desafio_marcas add column datos jsonb not null default '{}'::jsonb;

create or replace function public._desafio_marca_json(m public.desafio_marcas)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object('ms', m.ms, 'puntos', m.puntos, 'extra', m.extra,
                            'completo', m.completo, 'datos', m.datos);
$$;

-- Número entero de los datos de una marca (0 si no está).
create or replace function public._dato(p_datos jsonb, p_clave text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_datos -> p_clave) = 'number'
              then least(greatest((p_datos ->> p_clave)::numeric, 0), 2000000000)::integer
              else 0 end;
$$;

-- Filas del marcador de un jugador, en el orden en que deciden. Cada fila:
-- {id, valor, orden} con orden 'mas' (gana el mayor), 'menos' (gana el
-- menor) o 'info' (solo se muestra), y k = el número que se compara (más
-- es mejor). La primera fila ('valida') no se muestra: una marca que no
-- terminó o no es válida pierde contra una que sí.
create or replace function public._desafio_filas(p_id bigint, p_user uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  m public.desafio_marcas;
  tope numeric;
  aciertos integer;
  tiempo bigint;
  respondidas integer;
  ok boolean;
  v_ms bigint;
begin
  select * into d from public.desafios where id = p_id;
  if not found then
    return '[]'::jsonb;
  end if;

  if not public._desafio_es_mini(d.juego) then
    -- Preguntas: aciertos y, si empatan, el que respondió más rápido (el
    -- tiempo sale de cuándo se sirvió y se respondió cada pregunta).
    aciertos := case when p_user = d.retador then d.retador_aciertos else d.rival_aciertos end;
    tope := public._desafio_segundos(p_user) + coalesce((public._desafio_cfg() ->> 'gracia')::integer, 3);
    select count(*),
           coalesce(sum(least(extract(epoch from (coalesce(t.respondida, t.servida + make_interval(secs => tope)) - t.servida)),
                              tope) * 1000), 0)::bigint
      into respondidas, tiempo
    from public.desafio_turnos t
    where t.desafio_id = p_id and t.user_id = p_user;
    return jsonb_build_array(
      jsonb_build_object('id', 'valida', 'valor', case when respondidas > 0 then 1 else 0 end,
                         'orden', 'oculta', 'k', case when respondidas > 0 then 1 else 0 end),
      jsonb_build_object('id', 'aciertos', 'valor', aciertos, 'orden', 'mas', 'k', aciertos),
      jsonb_build_object('id', 'tiempo', 'valor', tiempo, 'orden', 'menos', 'k', -tiempo),
      jsonb_build_object('id', 'preguntas', 'valor', respondidas, 'orden', 'info'));
  end if;

  select * into m from public.desafio_marcas
    where desafio_id = p_id and user_id = p_user and terminado is not null;
  if not found then
    return jsonb_build_array(jsonb_build_object('id', 'valida', 'valor', 0, 'orden', 'oculta', 'k', 0));
  end if;
  ok := coalesce(m.completo, false) and coalesce(m.valor, 0) > 0
        or (d.juego in ('bloques', 'honda', 'rebano') and coalesce(m.completo, false));
  v_ms := coalesce(m.ms, 0);

  return jsonb_build_array(
    jsonb_build_object('id', 'valida', 'valor', case when ok then 1 else 0 end,
                       'orden', 'oculta', 'k', case when ok then 1 else 0 end))
  || case d.juego
    when 'laberinto' then jsonb_build_array(
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos', 'k', case when ok then -v_ms else 0 end),
      jsonb_build_object('id', 'corazones', 'valor', coalesce(m.extra, 0), 'orden', 'mas', 'k', coalesce(m.extra, 0)),
      jsonb_build_object('id', 'espigas', 'valor', public._dato(m.datos, 'espigas'), 'orden', 'mas',
                         'k', public._dato(m.datos, 'espigas')))
    when 'memoria' then jsonb_build_array(
      jsonb_build_object('id', 'tiempo', 'valor', v_ms, 'orden', 'menos', 'k', case when ok then -v_ms else 0 end),
      jsonb_build_object('id', 'intentos', 'valor', coalesce(m.extra, 0), 'orden', 'menos', 'k', -coalesce(m.extra, 0)),
      jsonb_build_object('id', 'parejas', 'valor', public._dato(m.datos, 'parejas'), 'orden', 'info'))
    when 'bloques' then jsonb_build_array(
      jsonb_build_object('id', 'aguanto', 'valor', v_ms, 'orden', 'mas', 'k', case when ok then v_ms / 100 else 0 end),
      jsonb_build_object('id', 'filas', 'valor', coalesce(m.extra, 0), 'orden', 'mas', 'k', coalesce(m.extra, 0)),
      jsonb_build_object('id', 'piezas', 'valor', public._dato(m.datos, 'piezas'), 'orden', 'mas',
                         'k', public._dato(m.datos, 'piezas')))
    when 'honda' then jsonb_build_array(
      jsonb_build_object('id', 'puntos', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'piedras', 'valor', coalesce(m.extra, 0), 'orden', 'menos', 'k', -coalesce(m.extra, 0)),
      jsonb_build_object('id', 'golpes', 'valor', public._dato(m.datos, 'golpes'), 'orden', 'menos',
                         'k', -public._dato(m.datos, 'golpes')),
      jsonb_build_object('id', 'pedradas', 'valor', public._dato(m.datos, 'pedradas'), 'orden', 'info'))
    when 'rebano' then jsonb_build_array(
      jsonb_build_object('id', 'ovejas', 'valor', coalesce(m.puntos, 0), 'orden', 'mas',
                         'k', case when ok then coalesce(m.puntos, 0) else 0 end),
      jsonb_build_object('id', 'ultima', 'valor', public._dato(m.datos, 'ultima_ms'), 'orden', 'menos',
                         'k', case when coalesce(m.puntos, 0) > 0 then -public._dato(m.datos, 'ultima_ms') else 0 end),
      jsonb_build_object('id', 'promedio', 'valor',
                         case when coalesce(m.puntos, 0) > 0
                              then public._dato(m.datos, 'ultima_ms') / m.puntos else 0 end,
                         'orden', 'info'))
    else '[]'::jsonb
  end;
end;
$$;
revoke all on function public._desafio_filas(bigint, uuid) from public, anon, authenticated;

-- Los números que se comparan, en orden.
create or replace function public._desafio_claves(p_filas jsonb)
returns numeric[]
language sql
immutable
set search_path = ''
as $$
  select coalesce(array_agg((f -> 'k')::text::numeric order by n), '{}')
  from jsonb_array_elements(p_filas) with ordinality as x(f, n)
  where f ? 'k';
$$;

-- 1 si gana el retador, -1 si gana el rival, 0 si empatan en todo.
create or replace function public._desafio_comparar(p_id bigint)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  a numeric[];
  b numeric[];
begin
  select * into d from public.desafios where id = p_id;
  a := public._desafio_claves(public._desafio_filas(p_id, d.retador));
  b := public._desafio_claves(public._desafio_filas(p_id, d.rival));
  return case when a > b then 1 when a < b then -1 else 0 end;
end;
$$;
revoke all on function public._desafio_comparar(bigint) from public, anon, authenticated;

-- Marcador para quien mira: cada fila con lo mío, lo del otro, quién fue
-- mejor y cuál decidió.
create or replace function public._desafio_marcador(p_id bigint, p_yo uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  otro uuid;
  mias jsonb;
  suyas jsonb;
  filas jsonb := '[]'::jsonb;
  decidio text;
  i integer;
  fm jsonb;
  fs jsonb;
  mejor text;
begin
  select * into d from public.desafios where id = p_id;
  if not found or d.estado <> 'terminado' or d.abandono is not null then
    return null;
  end if;
  otro := case when d.retador = p_yo then d.rival else d.retador end;
  mias := public._desafio_filas(p_id, p_yo);
  suyas := public._desafio_filas(p_id, otro);
  for i in 0 .. jsonb_array_length(mias) - 1 loop
    fm := mias -> i;
    fs := suyas -> i;
    mejor := null;
    -- Si una de las dos marcas no vale, eso decide y no se marcan las demás.
    if fm ? 'k' and fs is not null and fs ? 'k' and (fm ->> 'k')::numeric <> (fs ->> 'k')::numeric
       and coalesce(decidio, '') <> 'valida' then
      mejor := case when (fm ->> 'k')::numeric > (fs ->> 'k')::numeric then 'yo' else 'otro' end;
      if decidio is null then
        decidio := fm ->> 'id';
      end if;
    end if;
    if fm ->> 'orden' <> 'oculta' then
      filas := filas || jsonb_build_object(
        'id', fm ->> 'id',
        'orden', fm ->> 'orden',
        'yo', fm -> 'valor',
        'otro', coalesce(fs -> 'valor', '0'::jsonb),
        'mejor', mejor);
    end if;
  end loop;
  return jsonb_build_object('filas', filas, 'decidio', decidio);
end;
$$;
revoke all on function public._desafio_marcador(bigint, uuid) from public, anon, authenticated;
-- La usa la función que avisa al teléfono (para decir qué desempató).
grant execute on function public._desafio_marcador(bigint, uuid) to service_role;

-- El ganador sale de comparar en orden (antes: solo el número principal).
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
  cmp := public._desafio_comparar(p_id);
  if cmp = 0 then
    premio := public._desafio_cfg() -> 'premios' -> 'empate';
    update public.desafios set
      estado = 'terminado', terminado = now(), empate = true,
      premio_retador = premio, premio_rival = premio
    where id = p_id;
    return;
  end if;
  v_ganador := case when cmp > 0 then d.retador else d.rival end;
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
    'perlas', coalesce((select pe.ganadas from public.perlas pe
                        where pe.user_id = auth.uid() and pe.grupo = public._grupo_edad(auth.uid())), 0),
    'mi_marca', (select public._desafio_marca_json(dm) from public.desafio_marcas dm
                 where dm.desafio_id = d.id and dm.user_id = auth.uid() and dm.terminado is not null),
    'su_marca', case when d.estado = 'terminado' then
                  (select public._desafio_marca_json(dm) from public.desafio_marcas dm
                   where dm.desafio_id = d.id and dm.user_id = o.uid and dm.terminado is not null) end,
    'marcador', public._desafio_marcador(d.id, auth.uid()),
    'vence', d.vence,
    'creado', d.creado
  )
  from public.desafios d
  cross join lateral (select case when d.retador = auth.uid() then d.rival else d.retador end as uid) o
  left join public.profiles p on p.user_id = o.uid
  left join public.mascots m on m.user_id = o.uid
  where d.id = p_id and auth.uid() in (d.retador, d.rival);
$$;

-- Termina mi turno de minijuego con la marca y todos sus datos. Los datos
-- se revisan: si algo es imposible, la marca no vale.
drop function public.desafio_mini_terminar(bigint, integer, integer, integer, boolean);
create function public.desafio_mini_terminar(
  p_id bigint, p_ms integer, p_puntos integer, p_extra integer, p_completo boolean,
  p_datos jsonb default '{}'::jsonb)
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
  v_puntos integer := greatest(coalesce(p_puntos, 0), 0);
  v_extra integer := least(greatest(coalesce(p_extra, 0), 0), 999);
  v_datos jsonb := '{}'::jsonb;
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

  -- Solo los datos que usa cada juego, como números enteros.
  v_datos := case d.juego
    when 'laberinto' then jsonb_build_object('espigas', public._dato(p_datos, 'espigas'))
    when 'memoria' then jsonb_build_object('parejas', public._dato(p_datos, 'parejas'))
    when 'bloques' then jsonb_build_object('piezas', public._dato(p_datos, 'piezas'))
    when 'honda' then jsonb_build_object('golpes', public._dato(p_datos, 'golpes'),
                                         'pedradas', public._dato(p_datos, 'pedradas'))
    when 'rebano' then jsonb_build_object('ultima_ms', public._dato(p_datos, 'ultima_ms'))
    else '{}'::jsonb
  end;

  if d.juego in ('honda', 'rebano') then
    -- Un minuto de juego: no se puede terminar antes.
    ok := pared >= coalesce((c ->> 'segundos')::integer, 60) * 1000 - 3000
          and v_puntos <= coalesce((c ->> 'max_puntos')::integer, 3000);
  else
    ok := v_ms <= pared + 5000
          and pared <= (coalesce((c ->> 'max_seg')::integer, 600) + 60) * 1000
          and (d.juego = 'bloques' or not coalesce(p_completo, false)
               or v_ms >= coalesce((c ->> 'min_seg')::integer, 5) * 1000);
  end if;
  -- Datos imposibles.
  ok := ok and case d.juego
    when 'laberinto' then public._dato(v_datos, 'espigas') <= 200 and v_extra <= 3
    when 'memoria' then public._dato(v_datos, 'parejas') <= v_extra
    when 'bloques' then public._dato(v_datos, 'piezas') <= 5000
                        and public._dato(v_datos, 'piezas') * 4 >= v_extra * 8
    when 'honda' then public._dato(v_datos, 'pedradas') <= v_extra
                      and public._dato(v_datos, 'golpes') <= 999
    when 'rebano' then public._dato(v_datos, 'ultima_ms') <= coalesce((c ->> 'segundos')::integer, 60) * 1000
                       and (v_puntos = 0 or public._dato(v_datos, 'ultima_ms') >= v_puntos * 500)
    else true
  end;

  v := case
    when not ok then 0
    when d.juego in ('laberinto', 'memoria') then
      case when coalesce(p_completo, false) then (1000000000 / greatest(v_ms, 1))::integer else 0 end
    when d.juego = 'bloques' then
      (least(v_ms, coalesce((c ->> 'max_seg')::integer, 900) * 1000) / 100) * 1000 + v_extra
    when d.juego = 'rebano' then v_puntos * 1000
    else v_puntos * 1000 + 999 - v_extra
  end;
  update public.desafio_marcas set
    terminado = now(), ms = v_ms, puntos = v_puntos, extra = v_extra, datos = v_datos,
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
revoke all on function public.desafio_mini_terminar(bigint, integer, integer, integer, boolean, jsonb) from public, anon;
grant execute on function public.desafio_mini_terminar(bigint, integer, integer, integer, boolean, jsonb) to authenticated;

-- Amigos y compañeros de rebaño para desafiar (antes solo amigos: desde el
-- rebaño, Desafiar a alguien que no era amigo no hacía nada).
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
    union
    -- Los del mismo rebaño también se pueden desafiar (como en desafio_crear).
    select rm.user_id from public.rebano_miembros rm
    where rm.rebano_id = public._rebano_de(me) and rm.user_id <> me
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
      when p.age_group = 'kids_3_6' and not public._desafio_es_mini(p_juego) then 'no_juega'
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
  left join public.perlas pe on pe.user_id = u.uid and pe.grupo = public._grupo_edad(u.uid)
  where public._mismo_grupo(me, u.uid)
  order by 2;
end;
$$;

-- Estado de desafío con cada amigo y compañero de rebaño (para apagar el
-- botón Desafiar): pendiente (hay uno abierto), jugaron o rechazo (con la
-- hora en que se libera). Los libres no aparecen. Mismas reglas que
-- desafio_amigos y desafio_crear.
create or replace function public.desafio_estados()
returns table (pid uuid, estado text, libre_desde timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  h_rechazo interval := make_interval(hours => coalesce((public._desafio_cfg() ->> 'rechazo_horas')::integer, 6));
  h_jugado interval := make_interval(hours => coalesce((public._desafio_cfg() ->> 'mismo_amigo_horas')::integer, 24));
begin
  if me is null then
    return;
  end if;
  perform public._desafio_barrer(me);
  return query
  with otros as (
    select case when f.requester = me then f.addressee else f.requester end as uid
    from public.friendships f
    where f.status = 'accepted' and (f.requester = me or f.addressee = me)
    union
    select rm.user_id from public.rebano_miembros rm
    where rm.rebano_id = public._rebano_de(me) and rm.user_id <> me
  ),
  ultimo as (
    select o.uid,
      (select d.creado from public.desafios d
        where ((d.retador = me and d.rival = o.uid) or (d.retador = o.uid and d.rival = me))
          and d.estado <> 'rechazado' and d.estado <> 'anulado'
        order by d.creado desc limit 1) as jugado,
      (select d.terminado from public.desafios d
        where d.retador = me and d.rival = o.uid and d.estado = 'rechazado'
        order by d.terminado desc limit 1) as rechazo,
      exists (select 1 from public.desafios d
        where ((d.retador = me and d.rival = o.uid) or (d.retador = o.uid and d.rival = me))
          and d.estado in ('retador', 'esperando', 'rival')) as abierto
    from otros o
  ),
  estados as (
    select u.uid,
      case
        when u.abierto then 'pendiente'
        when u.rechazo is not null and u.rechazo + h_rechazo > now()
             and (u.jugado is null or u.jugado < u.rechazo) then 'rechazo'
        when u.jugado is not null and u.jugado + h_jugado > now() then 'jugaron'
        else 'libre'
      end as estado,
      case
        when u.abierto then null
        when u.rechazo is not null and u.rechazo + h_rechazo > now()
             and (u.jugado is null or u.jugado < u.rechazo) then u.rechazo + h_rechazo
        when u.jugado is not null and u.jugado + h_jugado > now() then u.jugado + h_jugado
      end as libre
    from ultimo u
  )
  select e.uid, e.estado, e.libre from estados e where e.estado <> 'libre';
end;
$$;
revoke all on function public.desafio_estados() from public, anon;
grant execute on function public.desafio_estados() to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Envíos que no se repiten
-- ---------------------------------------------------------------------------

-- Invitar al rebaño: si ya está invitado (y no respondió), no se vuelve a
-- invitar ni a avisar. Si rechazó, la invitación se borró y se puede otra vez.
create or replace function public.rebano_invitar(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb bigint := public._rebano_de(auth.uid());
begin
  if me is null or reb is null then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  if not public._mismo_grupo(me, p_user) then
    return jsonb_build_object('ok', false, 'reason', 'other_group');
  end if;
  if public._rebano_de(p_user) is not null then
    return jsonb_build_object('ok', false, 'reason', 'ya_tiene');
  end if;
  insert into public.rebano_invitaciones (rebano_id, user_id, de) values (reb, p_user, me)
  on conflict (rebano_id, user_id) do nothing;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'ya_invitado');
  end if;
  return jsonb_build_object('ok', true);
end;
$$;

-- A quiénes invitó ya mi rebaño (pendientes).
create or replace function public.rebano_invitados()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select i.user_id from public.rebano_invitaciones i
  where i.rebano_id = public._rebano_de(auth.uid());
$$;
revoke all on function public.rebano_invitados() from public, anon;
grant execute on function public.rebano_invitados() to authenticated;

-- Pedir entrar: una sola vez hasta que el pastor responda.
create or replace function public.rebano_pedir(p_rebano bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebanos;
begin
  select * into r from public.rebanos where id = p_rebano;
  if me is null or not found or r.grupo <> public._grupo_edad(me) then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  if public._rebano_de(me) is not null then
    return jsonb_build_object('ok', false, 'reason', 'ya_tienes');
  end if;
  if (select count(*) from public.rebano_miembros where rebano_id = r.id)
     >= coalesce((public._rebano_cfg() ->> 'max_miembros')::integer, 20) then
    return jsonb_build_object('ok', false, 'reason', 'lleno');
  end if;
  insert into public.rebano_solicitudes (rebano_id, user_id) values (r.id, me)
  on conflict (rebano_id, user_id) do nothing;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'ya_pedido');
  end if;
  return jsonb_build_object('ok', true);
end;
$$;

-- Solicitud de amistad: «nuevo» dice si recién se envió (solo entonces se
-- avisa al otro).
create or replace function public.send_friend_request(p_to uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null or p_to is null or p_to = me then
    return jsonb_build_object('ok', false);
  end if;
  if not exists (select 1 from public.profiles where user_id = p_to) then
    return jsonb_build_object('ok', false);
  end if;
  if not public._mismo_grupo(me, p_to) then
    return jsonb_build_object('ok', false, 'reason', 'other_group');
  end if;
  -- Si el otro ya me había pedido, se acepta directo.
  update public.friendships set status = 'accepted'
  where requester = p_to and addressee = me and status = 'pending';
  if found then
    return jsonb_build_object('ok', true, 'friend', 'friends', 'nuevo', true);
  end if;
  insert into public.friendships (requester, addressee) values (me, p_to)
  on conflict do nothing;
  return jsonb_build_object('ok', true, 'nuevo', found, 'friend',
    case when public.are_friends(me, p_to) then 'friends' else 'sent' end);
end;
$$;
