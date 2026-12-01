-- Rebaños al estilo de los clanes: ficha pública de cualquier rebaño (con
-- sus miembros), pedir entrar (el pastor acepta o rechaza), el rebaño en el
-- perfil de cada jugador y mensajes predefinidos (saludos, ánimo,
-- bendiciones) dentro del rebaño y entre amigos. No se escribe texto
-- libre: se elige una frase de la lista (app_config 'mensajes', se cambia
-- sin compilar). Con límite por minuto y por día, y avisos que cada jugador
-- puede apagar.

-- ---------------------------------------------------------------------------
-- Pedidos para entrar
-- ---------------------------------------------------------------------------
create table public.rebano_solicitudes (
  rebano_id bigint not null references public.rebanos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  creada timestamptz not null default now(),
  primary key (rebano_id, user_id)
);
alter table public.rebano_solicitudes enable row level security;
revoke all on public.rebano_solicitudes from anon, authenticated;

-- Al entrar a un rebaño (por código, invitación o pedido aceptado) se
-- borran sus demás pedidos.
create or replace function public._rebano_limpiar_pedidos()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.rebano_solicitudes where user_id = new.user_id;
  return new;
end;
$$;
revoke execute on function public._rebano_limpiar_pedidos() from public, anon, authenticated;
create trigger rebano_miembros_limpiar after insert on public.rebano_miembros
  for each row execute function public._rebano_limpiar_pedidos();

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
          'rango', public._rebano_rango(x.perlas),
          'miembros', (select count(*) from public.rebano_miembros mm where mm.rebano_id = x.id),
          'de', public._desafio_nombre(i.de)) order by i.creada desc)
        from public.rebano_invitaciones i
        join public.rebanos x on x.id = i.rebano_id
        where i.user_id = me and x.grupo = public._grupo_edad(me)), '[]'::jsonb));
  end if;
  rango := public._rebano_rango(r.perlas);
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

-- Ficha pública de un rebaño de mi grupo de edad: lo que se ve al tocarlo
-- en el ranking o en el perfil de un jugador.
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
    'rango', public._rebano_rango(r.perlas),
    'puesto', (select count(*) + 1 from public.rebanos x where x.grupo = r.grupo and x.perlas > r.perlas),
    'max_miembros', cfg -> 'max_miembros',
    'rangos', cfg -> 'rangos',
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
  on conflict (rebano_id, user_id) do update set creada = now();
  return jsonb_build_object('ok', true);
end;
$$;

-- El pastor acepta o rechaza un pedido.
create or replace function public.rebano_solicitud_responder(p_user uuid, p_aceptar boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb bigint := public._rebano_de(auth.uid());
begin
  if reb is null or (select dueno from public.rebanos where id = reb) <> auth.uid()
     or not exists (select 1 from public.rebano_solicitudes where rebano_id = reb and user_id = p_user) then
    return jsonb_build_object('ok', false, 'reason', 'no_puedes');
  end if;
  if not p_aceptar then
    delete from public.rebano_solicitudes where rebano_id = reb and user_id = p_user;
    return jsonb_build_object('ok', true);
  end if;
  return public._rebano_entrar(p_user, reb);
end;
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
    'rebano', (select jsonb_build_object('id', r.id, 'nombre', r.nombre,
                                         'rango', public._rebano_rango(r.perlas))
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
   and pp.slot = case p.age_group when 'teens_12_17' then 'jovenes' when 'adults' then 'adultos' else 'ninos' end
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id = p_user and auth.uid() is not null
    and public._mismo_grupo(p.user_id, auth.uid());
$$;

-- ---------------------------------------------------------------------------
-- Mensajes predefinidos
-- ---------------------------------------------------------------------------
insert into public.app_config (key, value) values ('mensajes', '{
  "por_minuto": 1,
  "por_dia": 20,
  "mayores": [
    {"clave": "hola", "texto": "¡Hola, rebaño!"},
    {"clave": "buen_dia", "texto": "¡Buen día!"},
    {"clave": "buenas_noches", "texto": "¡Buenas noches!"},
    {"clave": "vamos", "texto": "¡Vamos, que se puede!"},
    {"clave": "bien_jugado", "texto": "¡Bien jugado!"},
    {"clave": "buen_desafio", "texto": "¡Qué buen desafío!"},
    {"clave": "sumemos", "texto": "¡Sumemos perlas!"},
    {"clave": "bendiga", "texto": "¡Dios te bendiga!"},
    {"clave": "orando", "texto": "Estoy orando por ti"},
    {"clave": "pastor", "texto": "El Señor es mi pastor"},
    {"clave": "gracias", "texto": "¡Gracias!"},
    {"clave": "jugamos", "texto": "¿Jugamos un desafío?"},
    {"clave": "te_desafio", "texto": "¡Te desafío!"},
    {"clave": "subimos", "texto": "¡Subimos de rango!"}
  ],
  "ninos": [
    {"clave": "hola", "texto": "¡Hola!"},
    {"clave": "buen_dia", "texto": "¡Buen día!"},
    {"clave": "buenas_noches", "texto": "¡Buenas noches!"},
    {"clave": "vamos", "texto": "¡Vamos!"},
    {"clave": "bien_jugado", "texto": "¡Muy bien!"},
    {"clave": "sumemos", "texto": "¡Sumemos perlas!"},
    {"clave": "bendiga", "texto": "¡Dios te bendiga!"},
    {"clave": "te_quiero", "texto": "¡Dios te ama!"},
    {"clave": "gracias", "texto": "¡Gracias!"},
    {"clave": "jugamos", "texto": "¿Jugamos?"}
  ]
}'::jsonb)
on conflict (key) do update set value = excluded.value;

alter table public.profiles add column avisos_mensajes boolean not null default true;

create table public.mensajes (
  id bigserial primary key,
  de uuid not null references auth.users (id) on delete cascade,
  rebano_id bigint references public.rebanos (id) on delete cascade,
  para uuid references auth.users (id) on delete cascade,
  clave text not null,
  creado timestamptz not null default now(),
  check ((rebano_id is null) <> (para is null))
);
create index mensajes_rebano on public.mensajes (rebano_id, creado desc);
create index mensajes_para on public.mensajes (para, creado desc);
create index mensajes_de on public.mensajes (de, creado desc);
alter table public.mensajes enable row level security;
revoke all on public.mensajes from anon, authenticated;

-- Hasta cuándo leyó cada uno (rebaño y amigos), para contar los nuevos.
create table public.mensajes_vistos (
  user_id uuid not null references auth.users (id) on delete cascade,
  canal text not null check (canal in ('rebano', 'amigos')),
  visto timestamptz not null default now(),
  primary key (user_id, canal)
);
alter table public.mensajes_vistos enable row level security;
revoke all on public.mensajes_vistos from anon, authenticated;

create or replace function public._mensajes_cfg()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value from public.app_config where key = 'mensajes'), '{}'::jsonb);
$$;

-- Texto de una frase para un grupo de edad (si ya no está, la clave tal cual
-- no se muestra: se busca en el otro grupo y si no, «¡Hola!»).
create or replace function public._mensaje_texto(p_clave text, p_grupo text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select f ->> 'texto' from jsonb_array_elements(public._mensajes_cfg() -> p_grupo) f
     where f ->> 'clave' = p_clave limit 1),
    (select f ->> 'texto' from jsonb_array_elements(public._mensajes_cfg() -> 'mayores') f
     where f ->> 'clave' = p_clave limit 1),
    '¡Hola!');
$$;

revoke execute on function public._mensajes_cfg() from public, anon, authenticated;
revoke execute on function public._mensaje_texto(text, text) from public, anon, authenticated;

-- Frases que puedo mandar (las de mi grupo de edad).
create or replace function public.mensajes_frases()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(public._mensajes_cfg() -> coalesce(public._grupo_edad(auth.uid()), 'mayores'), '[]'::jsonb)
  where auth.uid() is not null;
$$;

-- Manda una frase: a mi rebaño (p_para null) o a un amigo.
create or replace function public.mensaje_enviar(p_clave text, p_para uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  cfg jsonb := public._mensajes_cfg();
  grupo text := public._grupo_edad(auth.uid());
  reb bigint;
  nuevo bigint;
begin
  if me is null or not exists (
    select 1 from jsonb_array_elements(cfg -> coalesce(grupo, 'mayores')) f where f ->> 'clave' = p_clave) then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  if (select count(*) from public.mensajes where de = me and creado > now() - interval '1 minute')
     >= coalesce((cfg ->> 'por_minuto')::integer, 1) then
    return jsonb_build_object('ok', false, 'reason', 'espera');
  end if;
  if (select count(*) from public.mensajes where de = me and creado > now() - interval '1 day')
     >= coalesce((cfg ->> 'por_dia')::integer, 20) then
    return jsonb_build_object('ok', false, 'reason', 'por_hoy');
  end if;
  if p_para is null then
    reb := public._rebano_de(me);
    if reb is null then
      return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
    end if;
    insert into public.mensajes (de, rebano_id, clave) values (me, reb, p_clave) returning id into nuevo;
  else
    if not public.are_friends(me, p_para) or not public._mismo_grupo(me, p_para) then
      return jsonb_build_object('ok', false, 'reason', 'not_friends');
    end if;
    insert into public.mensajes (de, para, clave) values (me, p_para, p_clave) returning id into nuevo;
  end if;
  return jsonb_build_object('ok', true, 'id', nuevo);
end;
$$;

-- Los mensajes de un canal, vistos por mí; los marca como leídos.
create or replace function public._mensajes_lista(p_canal text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  grupo text := coalesce(public._grupo_edad(auth.uid()), 'mayores');
  reb bigint := public._rebano_de(auth.uid());
  lista jsonb;
begin
  select coalesce(jsonb_agg(x order by (x ->> 'creado') desc), '[]'::jsonb) into lista
  from (
    select jsonb_build_object(
      'id', m.id,
      'de', m.de,
      'de_nombre', public._desafio_nombre(m.de),
      'de_personaje', coalesce(ma.character_id, 'ovejita'),
      'de_color', p.avatar_color,
      'para', m.para,
      'para_nombre', case when m.para is not null then public._desafio_nombre(m.para) end,
      'texto', public._mensaje_texto(m.clave, grupo),
      'es_yo', m.de = me,
      'creado', m.creado) as x
    from public.mensajes m
    join public.profiles p on p.user_id = m.de
    left join public.mascots ma on ma.user_id = m.de
    where (p_canal = 'rebano' and reb is not null and m.rebano_id = reb)
       or (p_canal = 'amigos' and (m.para = me or (m.de = me and m.para is not null)))
    order by m.creado desc
    limit 60
  ) t;
  insert into public.mensajes_vistos (user_id, canal, visto) values (me, p_canal, now())
  on conflict (user_id, canal) do update set visto = now();
  return lista;
end;
$$;
revoke execute on function public._mensajes_lista(text) from public, anon, authenticated;

create or replace function public.mensajes_rebano()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public._mensajes_lista('rebano') where auth.uid() is not null;
$$;

create or replace function public.mensajes_amigos()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public._mensajes_lista('amigos') where auth.uid() is not null;
$$;

-- Cuántos mensajes nuevos tengo (los míos no cuentan).
create or replace function public.mensajes_sin_leer()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'rebano', (select count(*) from public.mensajes m
               where m.rebano_id = public._rebano_de(auth.uid()) and m.de <> auth.uid()
                 and m.creado > coalesce((select visto from public.mensajes_vistos
                                          where user_id = auth.uid() and canal = 'rebano'), '-infinity')),
    'amigos', (select count(*) from public.mensajes m
               where m.para = auth.uid()
                 and m.creado > coalesce((select visto from public.mensajes_vistos
                                          where user_id = auth.uid() and canal = 'amigos'), '-infinity')))
  where auth.uid() is not null;
$$;

create or replace function public.avisos_mensajes(p_activo boolean)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  update public.profiles set avisos_mensajes = p_activo where user_id = auth.uid()
  returning jsonb_build_object('ok', true, 'activo', avisos_mensajes);
$$;

-- Para la función de avisos (solo el servidor): a quién avisar de un
-- mensaje recién mandado por p_de y con qué texto.
create or replace function public._mensaje_aviso(p_id bigint, p_de uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'canal', case when m.rebano_id is null then 'amigos' else 'rebano' end,
    'rebano', r.nombre,
    'texto', public._mensaje_texto(m.clave, coalesce(public._grupo_edad(m.de), 'mayores')),
    'destinos', coalesce((
      select jsonb_agg(p.user_id)
      from public.profiles p
      where p.avisos_mensajes and p.user_id <> m.de
        and ((m.rebano_id is not null and exists (
               select 1 from public.rebano_miembros rm where rm.rebano_id = m.rebano_id and rm.user_id = p.user_id))
             or p.user_id = m.para)), '[]'::jsonb))
  from public.mensajes m
  left join public.rebanos r on r.id = m.rebano_id
  where m.id = p_id and m.de = p_de and m.creado > now() - interval '10 minutes';
$$;
revoke execute on function public._mensaje_aviso(bigint, uuid) from public, anon, authenticated;
grant execute on function public._mensaje_aviso(bigint, uuid) to service_role;

do $$
declare f text;
begin
  foreach f in array array['rebano_ver(bigint)', 'rebano_pedir(bigint)',
                           'rebano_solicitud_responder(uuid, boolean)', 'mensajes_frases()',
                           'mensaje_enviar(text, uuid)', 'mensajes_rebano()', 'mensajes_amigos()',
                           'mensajes_sin_leer()', 'avisos_mensajes(boolean)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
