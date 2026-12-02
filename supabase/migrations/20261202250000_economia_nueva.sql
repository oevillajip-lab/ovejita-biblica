-- Economía nueva (etapa 4).
--  * Juegos con candado: al empezar hay unos pocos abiertos; los demás se
--    desbloquean con talentos tras jugar unas partidas. Los jugadores de
--    antes conservan los que ya jugaron. Los nuevos reciben un regalo de
--    bienvenida para el primer desbloqueo.
--  * Tienda de accesorios con talentos (precios en la tabla tienda).
--  * Competencia entre rebaños: de 2 a 10 rebaños leen lo mismo unos días;
--    equipos del mismo tamaño (los que más semillas tienen); premios con
--    tope para no romper la economía.

-- ---------------------------------------------------------------------------
-- Juegos con candado.
insert into public.app_config (key, value) values ('desbloqueos', jsonb_build_object(
  '_ayuda', 'Juegos con candado. iniciales: abiertos desde el principio. precios: el primero, el segundo… (el último se repite). partidas_min: partidas jugadas antes de poder desbloquear. regalo_bienvenida: talentos para los jugadores nuevos.',
  'iniciales', '["memoria", "rompecabezas", "oveja_perdida", "encuentra"]'::jsonb,
  'precios', '[5, 8, 10, 12, 15, 18, 20]'::jsonb,
  'partidas_min', 3,
  'regalo_bienvenida', 10))
on conflict (key) do nothing;

create table public.juegos_desbloqueados (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  juego text not null,
  creado timestamptz not null default now(),
  primary key (user_id, slot, juego)
);
alter table public.juegos_desbloqueados enable row level security;
revoke all on public.juegos_desbloqueados from anon, authenticated;

-- Los jugadores de antes no pierden nada: los juegos que ya jugaron quedan
-- abiertos.
insert into public.juegos_desbloqueados (user_id, slot, juego)
  select user_id, slot, game from public.minigame_progress
  on conflict do nothing;

-- El regalo de bienvenida es para los jugadores nuevos (los de antes ya
-- figuran como que lo recibieron).
create table public.regalo_bienvenida (
  user_id uuid primary key references auth.users (id) on delete cascade,
  creado timestamptz not null default now()
);
alter table public.regalo_bienvenida enable row level security;
revoke all on public.regalo_bienvenida from anon, authenticated;
insert into public.regalo_bienvenida (user_id) select user_id from public.profiles on conflict do nothing;

create or replace function public._juego_libre(p_user uuid, p_slot text, p_juego text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value -> 'iniciales' ? p_juego from public.app_config where key = 'desbloqueos'), true)
      or exists (select 1 from public.juegos_desbloqueados d
                 where d.user_id = p_user and d.slot = p_slot and d.juego = p_juego);
$$;
revoke execute on function public._juego_libre(uuid, text, text) from public, anon, authenticated;

-- Precio del próximo desbloqueo.
create or replace function public._precio_desbloqueo(p_user uuid, p_slot text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  with cfg as (select value -> 'precios' as p from public.app_config where key = 'desbloqueos'),
  n as (select count(*)::integer as n from public.juegos_desbloqueados d
        where d.user_id = p_user and d.slot = p_slot
          and not coalesce((select value -> 'iniciales' ? d.juego from public.app_config where key = 'desbloqueos'), false))
  select coalesce((select (p ->> least((select n from n), jsonb_array_length(p) - 1))::integer from cfg), 10);
$$;
revoke execute on function public._precio_desbloqueo(uuid, text) from public, anon, authenticated;

create or replace function public.juegos_estado()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  my_slot text := public.save_slot();
  cfg jsonb;
  w public.wallets;
  regalo integer := 0;
begin
  if me is null then
    return null;
  end if;
  select value into cfg from public.app_config where key = 'desbloqueos';
  insert into public.regalo_bienvenida (user_id) values (me) on conflict do nothing;
  if found then
    regalo := coalesce((cfg ->> 'regalo_bienvenida')::integer, 0);
    perform public.give_rewards(0, 0, regalo);
  end if;
  w := public.my_wallet();
  return jsonb_build_object(
    'iniciales', coalesce(cfg -> 'iniciales', '[]'::jsonb),
    'desbloqueados', coalesce((select jsonb_agg(d.juego) from public.juegos_desbloqueados d
                               where d.user_id = me and d.slot = my_slot), '[]'::jsonb),
    'precio', public._precio_desbloqueo(me, my_slot),
    'partidas', (select count(*) from public.plays p
                 where p.user_id = me and p.slot = my_slot and p.finished_at is not null),
    'partidas_min', coalesce((cfg ->> 'partidas_min')::integer, 3),
    'talentos', w.talentos,
    'regalo', regalo);
end;
$$;
revoke execute on function public.juegos_estado() from public, anon;
grant execute on function public.juegos_estado() to authenticated;

create or replace function public.desbloquear_juego(p_juego text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  my_slot text := public.save_slot();
  precio integer;
  w public.wallets;
  minimo integer := coalesce((select (value ->> 'partidas_min')::integer
                              from public.app_config where key = 'desbloqueos'), 3);
begin
  if me is null or not exists (select 1 from public.games g where g.id = p_juego and g.id <> 'trivia') then
    return jsonb_build_object('ok', false, 'reason', 'juego_invalido');
  end if;
  if public._juego_libre(me, my_slot, p_juego) then
    return jsonb_build_object('ok', true, 'ya', true);
  end if;
  if (select count(*) from public.plays p
      where p.user_id = me and p.slot = my_slot and p.finished_at is not null) < minimo then
    return jsonb_build_object('ok', false, 'reason', 'pocas_partidas', 'minimo', minimo);
  end if;
  precio := public._precio_desbloqueo(me, my_slot);
  w := public.my_wallet();
  if w.talentos < precio then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'precio', precio);
  end if;
  update public.wallets set talentos = talentos - precio where user_id = w.user_id and slot = w.slot;
  insert into public.juegos_desbloqueados (user_id, slot, juego) values (me, my_slot, p_juego);
  return jsonb_build_object('ok', true, 'precio', precio) || public.give_rewards(0, 0, 0);
end;
$$;
revoke execute on function public.desbloquear_juego(text) from public, anon;
grant execute on function public.desbloquear_juego(text) to authenticated;

-- El minijuego no cobra si el juego sigue con candado.
create or replace function public._finish_minigame(p_play_id bigint, p_finished timestamptz, earned_stars integer,
                                        p_game text, p_level integer, p_espigas integer,
                                        p_talentos integer, p_lamps integer,
                                        p_en_linea boolean default true)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  day date := public.game_day();
  caps jsonb;
  done_today integer;
  tal_today integer;
  esp_today integer;
  sorteo boolean;
  stars integer := least(greatest(coalesce(earned_stars, 0), 0), 3);
  pts integer := 0;
  esp integer;
  tal integer;
  lmp integer := 0;
  cur integer;
  new_level integer;
  mult numeric := 1;
  v_game text := left(coalesce(p_game, ''), 40);
begin
  -- El juego tiene que existir, ser un minijuego y estar disponible.
  if v_game = 'trivia' or not exists (select 1 from public.games g where g.id = v_game) then
    update public.plays set finished_at = p_finished, game = v_game, premio_dia = day where id = p_play_id;
    return jsonb_build_object('ok', false, 'reason', 'juego_invalido');
  end if;
  -- Juego con candado: hay que desbloquearlo con talentos.
  if not public._juego_libre(auth.uid(), my_slot, v_game) then
    update public.plays set finished_at = p_finished, game = v_game, premio_dia = day where id = p_play_id;
    return jsonb_build_object('ok', false, 'reason', 'juego_bloqueado');
  end if;
  if exists (select 1 from public.games g where g.id = v_game and g.estado <> 'disponible') then
    update public.plays set finished_at = p_finished, game = v_game, premio_dia = day where id = p_play_id;
    return jsonb_build_object('ok', false, 'reason', 'juego_no_disponible');
  end if;
  select value -> 'caps' into caps from public.app_config where key = 'minigames';

  -- Topes del día: cuenta lo cobrado hoy (día del servidor), sin importar
  -- la fecha que diga el teléfono.
  select count(*), coalesce(sum(got_talentos), 0), coalesce(sum(got_espigas), 0)
    into done_today, tal_today, esp_today
  from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and coalesce(p.premio_dia, (p.finished_at at time zone 'America/Asuncion')::date) = day;
  select lamp_drop into sorteo from public.plays where id = p_play_id;

  if done_today < public._eco('{minijuegos,partidas_con_pasos}', 5) then
    pts := public._eco('{minijuegos,pasos}', 3)::integer
           + public._eco('{minijuegos,pasos_estrella}', 2)::integer * stars;
  end if;
  esp := least(greatest(coalesce(p_espigas, 0), 0), (caps ->> 'espigas_play')::integer,
               greatest(0, coalesce((caps ->> 'espigas_day')::integer, 25) - esp_today));
  tal := least(greatest(coalesce(p_talentos, 0), 0), (caps ->> 'talentos_play')::integer,
               greatest(0, (caps ->> 'talentos_day')::integer - tal_today));
  -- La Lámpara solo si el sorteo del servidor la dio (y con conexión).
  if p_en_linea and sorteo is true then
    lmp := least(greatest(coalesce(p_lamps, 0), 0), 1,
                 greatest(0, coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2)
                             - public._lamparas_juego_hoy(p_play_id)));
  end if;

  update public.plays
    set finished_at = p_finished, game = v_game, premio_dia = day,
        got_espigas = esp, got_talentos = tal, got_lamps = lmp
    where id = p_play_id;

  insert into public.minigame_progress (user_id, slot, game) values (auth.uid(), my_slot, v_game)
  on conflict do nothing;
  select level into cur from public.minigame_progress
  where user_id = auth.uid() and slot = my_slot and game = v_game for update;
  -- No se puede saltar más de unos pocos niveles por partida.
  new_level := greatest(cur, least(greatest(coalesce(p_level, 1), 1), cur + (caps ->> 'level_jump')::integer));
  update public.minigame_progress
    set level = new_level, best = greatest(best, new_level), updated_at = now()
    where user_id = auth.uid() and slot = my_slot and game = v_game;

  -- Maratón y multiplicador: solo con conexión (la hora es la del servidor).
  if p_en_linea then
    perform public._evento_sumar(v_game, stars + 1);
    mult := public._evento_mult(v_game);
  end if;
  pts := round(pts * mult);
  esp := round(esp * mult);
  tal := round(tal * mult);

  return jsonb_build_object('ok', true, 'steps_awarded', pts, 'espigas_awarded', esp,
                            'talentos_awarded', tal, 'lamps_awarded', lmp, 'level', new_level,
                            'multiplicador', mult)
         || public.give_rewards(pts, esp, tal, lmp);
end;
$$;

-- ---------------------------------------------------------------------------
-- Tienda de accesorios.
create table public.tienda (
  accesorio text primary key references public.accessory_catalog (id) on delete cascade,
  precio integer not null check (precio > 0),
  activo boolean not null default true,
  orden integer not null default 0
);
alter table public.tienda enable row level security;
revoke all on public.tienda from anon, authenticated;

create or replace function public.tienda_lista()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id, 'nombre', c.nombre, 'imagen', c.imagen, 'precio', t.precio,
    'tengo', exists (select 1 from public.accessory_inventory i
                     where i.user_id = auth.uid() and i.accessory_id = c.id and i.qty > 0))
    order by t.orden, t.precio, c.nombre), '[]'::jsonb)
  from public.tienda t join public.accessory_catalog c on c.id = t.accesorio
  where t.activo and c.enabled and auth.uid() is not null;
$$;
revoke execute on function public.tienda_lista() from public, anon;
grant execute on function public.tienda_lista() to authenticated;

create or replace function public.tienda_comprar(p_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.tienda;
  w public.wallets;
begin
  select * into t from public.tienda where accesorio = p_id and activo;
  if auth.uid() is null or not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  if exists (select 1 from public.accessory_inventory
             where user_id = auth.uid() and accessory_id = p_id and qty > 0) then
    return jsonb_build_object('ok', false, 'reason', 'ya_lo_tienes');
  end if;
  w := public.my_wallet();
  if w.talentos < t.precio then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'precio', t.precio);
  end if;
  update public.wallets set talentos = talentos - t.precio where user_id = w.user_id and slot = w.slot;
  insert into public.accessory_inventory as inv (user_id, accessory_id) values (auth.uid(), p_id)
  on conflict (user_id, accessory_id) do update set qty = greatest(inv.qty, 1);
  return jsonb_build_object('ok', true) || public.give_rewards(0, 0, 0);
end;
$$;
revoke execute on function public.tienda_comprar(text) from public, anon;
grant execute on function public.tienda_comprar(text) to authenticated;

-- ---------------------------------------------------------------------------
-- Competencia entre rebaños.
insert into public.app_config (key, value) values ('competencias', $${
  "_ayuda": "Competencia entre rebaños. Premios por puesto para cada jugador del equipo (el primero suma además una perla al rebaño). mismo_nivel: solo rebaños de título parecido.",
  "rebanos_min": 2, "rebanos_max": 10, "dias_min": 3, "dias_max": 5,
  "horas_para_aceptar": 12, "por_mes": 4, "equipo_min": 3, "equipo_min_lleno": 5,
  "capitulos_max": 40,
  "premios": [{"talentos": 60, "perla": 1}, {"talentos": 40}, {"talentos": 25}],
  "consuelo": 10, "mismo_nivel": false
}$$::jsonb)
on conflict (key) do nothing;

create or replace function public._comp(p_ruta text[], p_defecto numeric)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select (c.value #>> p_ruta)::numeric
                   from public.app_config c where c.key = 'competencias'), p_defecto);
$$;
revoke execute on function public._comp(text[], numeric) from public, anon, authenticated;

create table public.rebano_competencias (
  id bigint generated always as identity primary key,
  creador_rebano bigint not null references public.rebanos (id) on delete cascade,
  capitulos text[] not null,
  tamano integer not null check (tamano between 3 and 20),
  creado timestamptz not null default now(),
  desde timestamptz not null,
  hasta timestamptz not null,
  cancelado boolean not null default false,
  cerrado timestamptz
);
alter table public.rebano_competencias enable row level security;
revoke all on public.rebano_competencias from anon, authenticated;

create table public.competencia_rebanos (
  comp_id bigint not null references public.rebano_competencias (id) on delete cascade,
  rebano_id bigint not null references public.rebanos (id) on delete cascade,
  estado text not null default 'invitado' check (estado in ('invitado', 'aceptado', 'rechazado')),
  equipo uuid[],
  puntos integer not null default 0,
  puesto integer,
  primary key (comp_id, rebano_id)
);
alter table public.competencia_rebanos enable row level security;
revoke all on public.competencia_rebanos from anon, authenticated;

create table public.competencia_lecturas (
  comp_id bigint not null references public.rebano_competencias (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  ref text not null,
  creado timestamptz not null default now(),
  primary key (comp_id, user_id, ref)
);
alter table public.competencia_lecturas enable row level security;
revoke all on public.competencia_lecturas from anon, authenticated;

-- Talentos para otro jugador (premios de la competencia).
create or replace function public._dar_talentos(p_user uuid, p_slot text, p_talentos integer)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.wallets (user_id, slot, talentos) values (p_user, p_slot, greatest(p_talentos, 0))
  on conflict (user_id, slot) do update set talentos = public.wallets.talentos + greatest(p_talentos, 0);
$$;
revoke execute on function public._dar_talentos(uuid, text, integer) from public, anon, authenticated;

-- Al empezar: se van los que no aceptaron, se arman los equipos (los que
-- más semillas tienen este mes) y, si quedan menos de 2 rebaños, se cancela.
create or replace function public._competencia_preparar(p_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.rebano_competencias;
  quedan integer;
begin
  select * into c from public.rebano_competencias where id = p_id for update;
  if c.cancelado or c.cerrado is not null or now() < c.desde then
    return;
  end if;
  if exists (select 1 from public.competencia_rebanos where comp_id = p_id and estado = 'aceptado' and equipo is null) then
    update public.competencia_rebanos cr set equipo = (
      select array_agg(m.user_id order by m.mes desc, m.unido) from (
        select rm.user_id, rm.unido,
               (select coalesce(sum(s.cantidad), 0) from public.semillas_log s
                where s.user_id = rm.user_id and s.rebano_id = rm.rebano_id and s.creado >= public._mes()) as mes
        from public.rebano_miembros rm where rm.rebano_id = cr.rebano_id
        order by 3 desc, rm.unido limit c.tamano) m)
    where cr.comp_id = p_id and cr.estado = 'aceptado' and cr.equipo is null;
    update public.competencia_rebanos set estado = 'rechazado' where comp_id = p_id and estado = 'invitado';
    select count(*) into quedan from public.competencia_rebanos where comp_id = p_id and estado = 'aceptado';
    if quedan < public._comp('{rebanos_min}', 2) then
      update public.rebano_competencias set cancelado = true where id = p_id;
    end if;
  end if;
end;
$$;
revoke execute on function public._competencia_preparar(bigint) from public, anon, authenticated;

-- Cierra las competencias terminadas y reparte los premios.
create or replace function public._competencias_cerrar()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.rebano_competencias;
  cr record;
  premios jsonb := coalesce((select value -> 'premios' from public.app_config where key = 'competencias'), '[]'::jsonb);
  consuelo integer := public._comp('{consuelo}', 10)::integer;
  p jsonb;
  t integer;
  slot text;
  u uuid;
begin
  for c in select * from public.rebano_competencias
           where cerrado is null and not cancelado and hasta < now() for update
  loop
    perform public._competencia_preparar(c.id);
    for cr in
      select x.*, rank() over (order by x.puntos desc) as pos, r.grupo
      from public.competencia_rebanos x join public.rebanos r on r.id = x.rebano_id
      where x.comp_id = c.id and x.estado = 'aceptado'
    loop
      update public.competencia_rebanos set puesto = cr.pos where comp_id = c.id and rebano_id = cr.rebano_id;
      p := premios -> (cr.pos::integer - 1);
      t := case when cr.puntos <= 0 then 0
                when p is not null then coalesce((p ->> 'talentos')::integer, 0)
                else consuelo end;
      slot := case when cr.grupo = 'mayores' then 'adultos' else 'ninos' end;
      if t > 0 then
        foreach u in array coalesce(cr.equipo, '{}'::uuid[]) loop
          perform public._dar_talentos(u, slot, t);
        end loop;
      end if;
      if p ? 'perla' and cr.puntos > 0 then
        update public.rebanos set perlas = perlas + (p ->> 'perla')::integer where id = cr.rebano_id;
      end if;
      perform public._aviso(m.user_id, 'competencia', 'Terminó la competencia de rebaños',
        'Tu rebaño quedó en el puesto ' || cr.pos || case when t > 0 then '. ¡Ganaste ' || t || ' talentos!' else '.' end,
        jsonb_build_object('comp_id', c.id))
      from public.rebano_miembros m where m.rebano_id = cr.rebano_id and m.user_id = any (coalesce(cr.equipo, '{}'::uuid[]));
    end loop;
    update public.rebano_competencias set cerrado = now() where id = c.id;
  end loop;
end;
$$;
revoke execute on function public._competencias_cerrar() from public, anon, authenticated;

-- Crear (solo el pastor): capítulos, días, tamaño del equipo e invitados.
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
           where (t ->> 'nombre') = public._rebano_titulo(public._rebano_semillas(r.id, false)) ->> 'nombre'), 0)
          - coalesce((select (t ->> 'desde')::bigint from jsonb_array_elements(
             (select value -> 'titulos' from public.app_config where key = 'semillas')) t
           where (t ->> 'nombre') = public._rebano_titulo(public._rebano_semillas(reb.id, false)) ->> 'nombre'), 0))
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
revoke execute on function public.competencia_crear(text[], integer, integer, bigint[]) from public, anon;
grant execute on function public.competencia_crear(text[], integer, integer, bigint[]) to authenticated;

create or replace function public.competencia_responder(p_id bigint, p_aceptar boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb public.rebanos;
  c public.rebano_competencias;
begin
  select * into reb from public.rebanos where id = public._rebano_de(me);
  select * into c from public.rebano_competencias where id = p_id;
  if reb.id is null or reb.dueno <> me or c.id is null then
    return jsonb_build_object('ok', false, 'reason', 'solo_pastor');
  end if;
  if now() >= c.desde or c.cancelado then
    return jsonb_build_object('ok', false, 'reason', 'reto_terminado');
  end if;
  if p_aceptar and exists (
       select 1 from public.competencia_rebanos cr join public.rebano_competencias x on x.id = cr.comp_id
       where cr.rebano_id = reb.id and cr.comp_id <> p_id and cr.estado = 'aceptado'
         and not x.cancelado and x.cerrado is null) then
    return jsonb_build_object('ok', false, 'reason', 'ya_compite');
  end if;
  update public.competencia_rebanos set estado = case when p_aceptar then 'aceptado' else 'rechazado' end
  where comp_id = p_id and rebano_id = reb.id and estado = 'invitado';
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.competencia_responder(bigint, boolean) from public, anon;
grant execute on function public.competencia_responder(bigint, boolean) to authenticated;

-- Un capítulo leído cuenta para la competencia si estoy en el equipo.
create or replace function public._competencia_leido(p_user uuid, p_libro text, p_capitulo integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cr record;
  v_ref text := p_libro || ':' || p_capitulo;
  palabras integer;
begin
  for cr in
    select x.comp_id, x.rebano_id from public.competencia_rebanos x
    join public.rebano_competencias c on c.id = x.comp_id
    where x.rebano_id = public._rebano_de(p_user) and x.estado = 'aceptado'
      and not c.cancelado and c.cerrado is null and now() between c.desde and c.hasta
      and v_ref = any (c.capitulos)
  loop
    perform public._competencia_preparar(cr.comp_id);
    if exists (select 1 from public.competencia_rebanos y
               where y.comp_id = cr.comp_id and y.rebano_id = cr.rebano_id and p_user = any (y.equipo)) then
      insert into public.competencia_lecturas (comp_id, user_id, ref) values (cr.comp_id, p_user, v_ref)
      on conflict do nothing;
      if found then
        select c.palabras into palabras from public.biblia_capitulos c
          where c.libro = p_libro and c.capitulo = p_capitulo;
        update public.competencia_rebanos set puntos = puntos
          + ceil(coalesce(palabras, 0) / greatest(public._sem('{palabras_por_semilla}', 10), 1))::integer
          where comp_id = cr.comp_id and rebano_id = cr.rebano_id;
      end if;
    end if;
  end loop;
end;
$$;
revoke execute on function public._competencia_leido(uuid, text, integer) from public, anon, authenticated;

-- La competencia de mi rebaño (y las invitaciones pendientes).
create or replace function public.competencia_ver()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb public.rebanos;
  c public.rebano_competencias;
begin
  select * into reb from public.rebanos where id = public._rebano_de(me);
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'sin_rebano');
  end if;
  perform public._competencias_cerrar();
  select x.* into c from public.rebano_competencias x
  join public.competencia_rebanos cr on cr.comp_id = x.id and cr.rebano_id = reb.id
  where not x.cancelado and cr.estado <> 'rechazado' and coalesce(x.cerrado, now()) > now() - interval '3 days'
  order by x.creado desc limit 1;
  if c.id is not null then
    perform public._competencia_preparar(c.id);
    select * into c from public.rebano_competencias where id = c.id;
  end if;
  return jsonb_build_object(
    'ok', true,
    'soy_pastor', reb.dueno = me,
    'mi_rebano', reb.id,
    'competencia', case when c.id is null or c.cancelado then null else jsonb_build_object(
      'id', c.id, 'capitulos', to_jsonb(c.capitulos), 'tamano', c.tamano,
      'desde', c.desde, 'hasta', c.hasta,
      'estado', case when c.cerrado is not null then 'cerrada' when now() < c.desde then 'invitando'
                     else 'en_curso' end,
      'mi_estado', (select cr.estado from public.competencia_rebanos cr where cr.comp_id = c.id and cr.rebano_id = reb.id),
      'en_equipo', exists (select 1 from public.competencia_rebanos cr
                           where cr.comp_id = c.id and cr.rebano_id = reb.id and me = any (cr.equipo)),
      'mis_leidos', coalesce((select jsonb_agg(l.ref) from public.competencia_lecturas l
                              where l.comp_id = c.id and l.user_id = me), '[]'::jsonb),
      'rebanos', coalesce((select jsonb_agg(jsonb_build_object(
          'id', r.id, 'nombre', r.nombre, 'estado', cr.estado, 'puntos', cr.puntos, 'puesto', cr.puesto,
          'es_mio', r.id = reb.id) order by cr.puntos desc, r.nombre)
        from public.competencia_rebanos cr join public.rebanos r on r.id = cr.rebano_id
        where cr.comp_id = c.id and cr.estado <> 'rechazado'), '[]'::jsonb)) end,
    'opciones', jsonb_build_object(
      'dias_min', public._comp('{dias_min}', 3)::integer, 'dias_max', public._comp('{dias_max}', 5)::integer,
      'rebanos_max', public._comp('{rebanos_max}', 10)::integer,
      'equipo_min', case when (select count(*) from public.rebano_miembros where rebano_id = reb.id)
                              >= coalesce((public._rebano_cfg() ->> 'max_miembros')::integer, 20)
                         then public._comp('{equipo_min_lleno}', 5) else public._comp('{equipo_min}', 3) end::integer,
      'miembros', (select count(*) from public.rebano_miembros where rebano_id = reb.id)));
end;
$$;
revoke execute on function public.competencia_ver() from public, anon;
grant execute on function public.competencia_ver() to authenticated;

-- Rebaños que se pueden invitar (mismo grupo, sin el mío).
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
    'titulo', public._rebano_titulo(public._rebano_semillas(r.id, false)))
    order by r.perlas desc, r.nombre), '[]'::jsonb)
  from public.rebanos r
  where r.grupo = public._grupo_edad(auth.uid()) and r.id <> coalesce(public._rebano_de(auth.uid()), 0)
    and auth.uid() is not null;
$$;
revoke execute on function public.competencia_candidatos() from public, anon;
grant execute on function public.competencia_candidatos() to authenticated;

-- ---------------------------------------------------------------------------
-- La lectura de un capítulo también cuenta para la competencia.
create or replace function public.terminar_lectura(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public.lamparas_cfg();
  l public.lecturas;
  w public.wallets;
  c record;
  segs integer;
  por_dia integer := coalesce((cfg ->> 'lectura_por_dia')::integer, 5);
  usadas integer;
  repetida boolean := false;
  semillas integer := 0;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into l from public.lecturas
  where id = p_id and user_id = auth.uid() and slot = public.save_slot()
    and finished_at is null and started_at > now() - interval '2 hours'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_lectura');
  end if;
  segs := coalesce(l.segundos,
                   case when l.tipo = 'capitulo'
                        then coalesce((cfg ->> 'segundos_capitulo')::integer, 25)
                        else coalesce((cfg ->> 'segundos_historia')::integer, 20) end);
  -- Un par de segundos de margen por la demora de la red.
  if now() - l.started_at < make_interval(secs => greatest(segs - 2, 1)) then
    return jsonb_build_object('ok', false, 'reason', 'muy_rapido');
  end if;

  -- Reto del día: semillas una vez por día (sin Lámpara).
  if l.tipo = 'dia' then
    update public.lecturas set finished_at = now() where id = l.id;
    if not exists (select 1 from public.lecturas x
                   where x.user_id = auth.uid() and x.tipo = 'dia' and x.lampara and x.id <> l.id
                     and (x.finished_at at time zone 'America/Asuncion')::date = public.game_day()) then
      semillas := public._semillas_dar(auth.uid(), 'dia', public._sem('{reto_dia,semillas}', 100)::integer);
      update public.lecturas set lampara = true where id = l.id;
    end if;
    return jsonb_build_object('ok', true, 'lamps_awarded', 0, 'semillas', semillas);
  end if;

  if l.tipo = 'capitulo' then
    c := public._capitulo(l.ref);
    insert into public.bible_chapters_read (user_id, slot, libro, capitulo)
      values (auth.uid(), l.slot, c.libro, c.capitulo)
      on conflict do nothing;
    -- El capítulo cuenta para el reto del rebaño (con sus semillas).
    semillas := public._reto_leido(auth.uid(), c.libro, c.capitulo);
    perform public._competencia_leido(auth.uid(), c.libro, c.capitulo);
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.slot = l.slot and x.tipo = 'capitulo'
        and x.ref = l.ref and x.lampara and x.id <> l.id
    ) into repetida;
  else
    insert into public.historias_vistas (user_id, slot, ref)
      values (auth.uid(), l.slot, l.ref)
      on conflict do nothing;
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.slot = l.slot and x.tipo = 'historia'
        and x.ref = l.ref and x.lampara and x.id <> l.id
        and (x.finished_at at time zone 'America/Asuncion')::date = public.game_day()
    ) into repetida;
  end if;

  update public.lecturas set finished_at = now() where id = l.id;
  perform public.bump_missions('bible', 1);

  w := public.my_wallet();
  usadas := case when w.bible_day = public.game_day() then w.bible_count else 0 end;
  if repetida or usadas >= por_dia then
    return jsonb_build_object('ok', true, 'lamps_awarded', 0, 'semillas', semillas,
                              'quedan', greatest(0, por_dia - usadas),
                              'reason', case when repetida then 'repetida' else 'tope' end)
           || public.lamp_info(w);
  end if;
  update public.wallets set bible_day = public.game_day(), bible_count = usadas + 1
    where user_id = w.user_id and slot = w.slot;
  update public.lecturas set lampara = true where id = l.id;
  return jsonb_build_object('ok', true, 'lamps_awarded', 1, 'semillas', semillas,
                            'quedan', por_dia - usadas - 1)
         || public.give_rewards(0, 0, 0, 1);
end;
$$;


-- ---------------------------------------------------------------------------
insert into public.mensajes_servidor (motivo, texto) values
  ('juego_bloqueado', 'Este juego tiene candado: desbloquéalo con talentos.'),
  ('pocas_partidas', 'Juega unas partidas más antes de desbloquear juegos nuevos.'),
  ('no_talentos', 'Te faltan talentos. Gánalos en paradas, misiones y minijuegos.'),
  ('ya_lo_tienes', 'Ya tienes este accesorio.'),
  ('tamano_invalido', 'Revisa el tamaño del equipo.'),
  ('rebanos_invalidos', 'Invita de 1 a 9 rebaños de tu grupo con suficientes miembros.'),
  ('ya_compite', 'Tu rebaño ya está en una competencia.'),
  ('limite_mes', 'Tu rebaño ya creó todas las competencias de este mes.')
on conflict (motivo) do nothing;
