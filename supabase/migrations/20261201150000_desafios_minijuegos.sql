-- Desafíos con minijuegos: El laberinto y Memoria (gana el más rápido),
-- Bloques del templo (gana el que aguanta más; las líneas desempatan) y La
-- honda de David (puntos en un minuto; desempata quien gastó menos
-- piedras). Los dos juegan el mismo escenario (misma semilla y dificultad
-- del grupo de edad). El tiempo es el del juego y el servidor lo compara con
-- el reloj real para descartar marcas imposibles.

alter table public.desafios drop constraint desafios_juego_check;
alter table public.desafios add constraint desafios_juego_check
  check (juego in ('trivia', 'girar', 'laberinto', 'memoria', 'bloques', 'honda'));
alter table public.desafios add column semilla integer;
alter table public.desafios add column nivel_edad smallint;
comment on column public.desafios.retador_aciertos is
  'Trivia y Girar: aciertos. Minijuegos: valor para comparar (más es mejor).';

-- Marca de cada jugador en un desafío de minijuego.
create table public.desafio_marcas (
  desafio_id bigint not null references public.desafios (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  empezado timestamptz not null default now(),
  terminado timestamptz,
  ms integer,
  puntos integer,
  extra integer,
  completo boolean,
  valor integer,
  primary key (desafio_id, user_id)
);
alter table public.desafio_marcas enable row level security;
revoke all on public.desafio_marcas from anon, authenticated;

update public.app_config set value = value || '{
  "minijuegos": {
    "laberinto": {"nivel": 4, "min_seg": 8, "max_seg": 300},
    "memoria": {"parejas_ninos": 6, "parejas_mayores": 10, "min_seg": 5, "max_seg": 180},
    "bloques": {"nivel": 1, "min_seg": 5, "max_seg": 900},
    "honda": {"segundos": 60, "golpe": 10, "nivel": 50, "te_pega": 5, "max_puntos": 3000}
  }
}'::jsonb
where key = 'desafios';

create or replace function public._desafio_juegos()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['trivia', 'girar', 'laberinto', 'memoria', 'bloques', 'honda'];
$$;

create or replace function public._desafio_juego_ok(p_juego text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_juego = any (public._desafio_juegos());
$$;

create or replace function public._desafio_es_mini(p_juego text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_juego in ('laberinto', 'memoria', 'bloques', 'honda');
$$;

create or replace function public._desafio_marca_json(m public.desafio_marcas)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object('ms', m.ms, 'puntos', m.puntos, 'extra', m.extra, 'completo', m.completo);
$$;

revoke execute on function public._desafio_juegos() from public, anon, authenticated;
revoke execute on function public._desafio_juego_ok(text) from public, anon, authenticated;
revoke execute on function public._desafio_es_mini(text) from public, anon, authenticated;
revoke execute on function public._desafio_marca_json(public.desafio_marcas) from public, anon, authenticated;

create or replace function public._desafio_nuevo(me uuid, p_rival uuid, p_juego text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._desafio_cfg();
  a1 public.age_group;
  a2 public.age_group;
  maximo integer := coalesce((cfg ->> 'preguntas_max')::integer, 30);
  ids bigint[];
  cats text[];
  nuevo bigint;
begin
  if (select count(*) from public.desafios d
      where d.retador = me and d.estado in ('retador', 'esperando', 'rival'))
     >= coalesce((cfg ->> 'cola_max')::integer, 3) then
    return jsonb_build_object('ok', false, 'reason', 'queue_full');
  end if;
  -- Minijuego: sin preguntas; los dos juegan el mismo escenario (semilla)
  -- con la dificultad del grupo de edad (niños o mayores).
  if public._desafio_es_mini(p_juego) then
    insert into public.desafios (juego, retador, rival, preguntas, categorias, semilla, nivel_edad)
    values (p_juego, me, p_rival, '{}', '{}', floor(random() * 2147483647)::integer,
            case public._grupo_edad(me) when 'ninos' then 1 else 2 end)
    returning id into nuevo;
    return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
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
  return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
end;
$$;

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
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  if not public.are_friends(me, p_rival) or not public._mismo_grupo(me, p_rival) then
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

  return public._desafio_nuevo(me, p_rival, p_juego);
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
begin
  if me is null or not public._desafio_juego_ok(p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  perform public._desafio_barrer(me);
  if (select age_group from public.profiles where user_id = me) = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  select coalesce((select ganadas from public.perlas
                   where user_id = me and grupo = public._grupo_edad(me)), 0) into mias;
  select p.user_id into elegido
  from public.profiles p
  left join public.presence pr on pr.user_id = p.user_id
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id <> me
    and p.age_group <> 'kids_3_6'
    and public._mismo_grupo(me, p.user_id)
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

create or replace function public._desafio_barrer(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t record;
  mini jsonb := public._desafio_cfg() -> 'minijuegos';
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

  -- Minijuego empezado y nunca terminado (se cerró la app sin avisar):
  -- pasado su tiempo máximo cuenta como no terminado.
  for t in
    select dm.desafio_id, dm.user_id
    from public.desafio_marcas dm
    join public.desafios d on d.id = dm.desafio_id
    where (d.retador = p_user or d.rival = p_user)
      and d.estado in ('retador', 'rival')
      and dm.terminado is null
      and dm.empezado + make_interval(secs => coalesce((mini -> d.juego ->> 'max_seg')::integer, 600) + 60) < now()
  loop
    update public.desafio_marcas set terminado = now(), completo = false, valor = 0
      where desafio_id = t.desafio_id and user_id = t.user_id;
    perform public._desafio_fin_turno(t.desafio_id, t.user_id);
  end loop;

  update public.desafios set estado = 'vencido', terminado = now()
    where (retador = p_user or rival = p_user) and estado = 'esperando' and vence < now();

  -- El retador empezó pero nunca respondió nada en 2 horas: se anula.
  update public.desafios d set estado = 'anulado', terminado = now()
    where (d.retador = p_user or d.rival = p_user) and d.estado = 'retador'
      and d.creado < now() - interval '2 hours'
      and not exists (select 1 from public.desafio_turnos dt where dt.desafio_id = d.id)
      and not exists (select 1 from public.desafio_marcas dm where dm.desafio_id = d.id);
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
    'vence', d.vence,
    'creado', d.creado
  )
  from public.desafios d
  cross join lateral (select case when d.retador = auth.uid() then d.rival else d.retador end as uid) o
  left join public.profiles p on p.user_id = o.uid
  left join public.mascots m on m.user_id = o.uid
  where d.id = p_id and auth.uid() in (d.retador, d.rival);
$$;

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
   and pp.slot = case p.age_group when 'teens_12_17' then 'jovenes' when 'adults' then 'adultos' else 'ninos' end
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id = p_user and auth.uid() is not null
    and public._mismo_grupo(p.user_id, auth.uid());
$$;

-- Empieza mi turno de minijuego: devuelve la semilla, la dificultad y los
-- datos del juego. Se juega una sola vez: si se vuelve a pedir (se cerró
-- el juego a la mitad), cuenta como abandono.
create or replace function public.desafio_mini_empezar(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  d public.desafios;
begin
  perform public._desafio_barrer(me);
  select * into d from public.desafios where id = p_id for update;
  if not found or me not in (d.retador, d.rival) or not public._desafio_es_mini(d.juego) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if d.estado = 'esperando' and me = d.rival then
    update public.desafios set estado = 'rival' where id = p_id returning * into d;
  end if;
  if not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn', 'estado', d.estado);
  end if;
  if exists (select 1 from public.desafio_marcas where desafio_id = p_id and user_id = me) then
    perform public._desafio_resolver(p_id, me);
    return jsonb_build_object('ok', false, 'reason', 'abandonado') || public.desafio_ver(p_id);
  end if;
  insert into public.desafio_marcas (desafio_id, user_id) values (p_id, me);
  return jsonb_build_object(
    'ok', true,
    'id', d.id,
    'juego', d.juego,
    'semilla', d.semilla,
    'nivel_edad', d.nivel_edad,
    'datos', coalesce(public._desafio_cfg() -> 'minijuegos' -> d.juego, '{}'::jsonb));
end;
$$;
revoke all on function public.desafio_mini_empezar(bigint) from public, anon;
grant execute on function public.desafio_mini_empezar(bigint) to authenticated;

-- Termina mi turno de minijuego con la marca. p_ms es el tiempo de juego
-- (no puede ser mayor que el tiempo real desde que empezó), p_puntos los
-- puntos (honda), p_extra las líneas (bloques) o las piedras (honda) y
-- p_completo si llegó al final (laberinto y memoria). Una marca imposible
-- cuenta como no terminada.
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
  if d.juego = 'honda' then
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
    else greatest(coalesce(p_puntos, 0), 0) * 1000 + 999 - v_extra
  end;
  update public.desafio_marcas set
    terminado = now(), ms = v_ms, puntos = p_puntos, extra = v_extra,
    completo = ok and coalesce(p_completo, d.juego in ('bloques', 'honda')), valor = v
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
