-- Control desde el servidor (sin compilar):
--   1. Estado de cada juego: disponible / próximamente / no disponible, con
--      mensaje, nombre y portada (sirve para juegos que todavía no están).
--   2. Eventos: premio extra (×2, ×3…) y maratones con ranking y premios.
--   3. Avisos en el inicio y notificaciones al teléfono para todos, niños,
--      mayores, un jugador o un rebaño (cola que manda la función difundir).
--   4. Textos de «no se puede» escritos en el servidor.
--   5. Nombre de jugador único (sin espacios; letras, números, - y _).
--   6. Cumpleaños (solo día y mes): saludo, notificación y regalo.
-- Las funciones avisar(...) y la carga de eventos se usan desde el panel de
-- Supabase (ver docs/servidor-control.md).

-- 1. Juegos -----------------------------------------------------------------
alter table public.games
  add column estado text not null default 'disponible'
    check (estado in ('disponible', 'proximamente', 'no_disponible')),
  add column aviso text check (char_length(aviso) <= 80),
  add column nombre text check (char_length(nombre) <= 40),
  add column portada text check (char_length(portada) <= 200);

-- 2. Eventos ----------------------------------------------------------------
create table public.eventos (
  id bigint generated always as identity primary key,
  tipo text not null check (tipo in ('multiplicador', 'maraton')),
  -- id del juego (trivia, girar, honda…), 'aventura' o 'todos'.
  juego text not null check (char_length(juego) between 1 and 40),
  multiplicador numeric(3, 1) not null default 2 check (multiplicador between 1 and 5),
  titulo text not null check (char_length(titulo) between 1 and 60),
  mensaje text not null default '' check (char_length(mensaje) <= 200),
  imagen text check (char_length(imagen) <= 200),
  desde timestamptz not null,
  hasta timestamptz not null,
  edades public.age_group[],
  notificar boolean not null default true,
  -- Maratón: premios por puesto, por ejemplo
  -- [{"puesto":1,"talentos":30,"lamparas":3},{"puesto":2,"talentos":20}]
  premios jsonb not null default '[]'::jsonb,
  notificado timestamptz,
  cerrado timestamptz,
  creado timestamptz not null default now(),
  check (hasta > desde)
);
create index eventos_hasta_idx on public.eventos (hasta);
alter table public.eventos enable row level security;

create table public.evento_puntos (
  evento_id bigint not null references public.eventos (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  puntos integer not null default 0 check (puntos >= 0),
  actualizado timestamptz not null default now(),
  primary key (evento_id, user_id)
);
create index evento_puntos_user_id_idx on public.evento_puntos (user_id);
alter table public.evento_puntos enable row level security;

-- ¿El evento es para mí (por edad)?
create or replace function public._evento_para(e public.eventos, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select e.edades is null or cardinality(e.edades) = 0
      or (select p.age_group from public.profiles p where p.user_id = p_user) = any (e.edades);
$$;
revoke execute on function public._evento_para(public.eventos, uuid) from public, anon, authenticated;

-- Multiplicador de premio activo para un juego (1 si no hay).
create or replace function public._evento_mult(p_juego text)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(max(e.multiplicador), 1)
  from public.eventos e
  where e.tipo = 'multiplicador' and now() between e.desde and e.hasta
    and (e.juego = p_juego or e.juego = 'todos')
    and public._evento_para(e, auth.uid());
$$;
revoke execute on function public._evento_mult(text) from public, anon, authenticated;

-- Suma puntos a las maratones activas de un juego.
create or replace function public._evento_sumar(p_juego text, p_puntos integer)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.evento_puntos (evento_id, user_id, slot, puntos)
  select e.id, auth.uid(), public.save_slot(), greatest(p_puntos, 0)
  from public.eventos e
  where e.tipo = 'maraton' and now() between e.desde and e.hasta
    and (e.juego = p_juego or e.juego = 'todos')
    and public._evento_para(e, auth.uid())
    and p_puntos > 0 and auth.uid() is not null
  on conflict (evento_id, user_id) do update
    set puntos = public.evento_puntos.puntos + excluded.puntos, actualizado = now();
$$;
revoke execute on function public._evento_sumar(text, integer) from public, anon, authenticated;

-- Eventos activos para mí (para mostrar el «×3» y las maratones).
create or replace function public.eventos_activos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', e.id, 'tipo', e.tipo, 'juego', e.juego, 'multiplicador', e.multiplicador,
    'titulo', e.titulo, 'mensaje', e.mensaje, 'imagen', e.imagen,
    'desde', e.desde, 'hasta', e.hasta,
    'mis_puntos', (select ep.puntos from public.evento_puntos ep
                   where ep.evento_id = e.id and ep.user_id = auth.uid()))
    order by e.hasta), '[]'::jsonb)
  from public.eventos e
  where now() between e.desde and e.hasta and public._evento_para(e, auth.uid());
$$;
revoke execute on function public.eventos_activos() from public, anon;
grant execute on function public.eventos_activos() to authenticated;

-- Ranking de una maratón: los 10 primeros y mi puesto.
create or replace function public.evento_ranking(p_id bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with r as (
    select ep.user_id, ep.puntos,
           rank() over (order by ep.puntos desc, ep.actualizado) as puesto
    from public.evento_puntos ep
    where ep.evento_id = p_id
  )
  select jsonb_build_object(
    'primeros', coalesce((select jsonb_agg(jsonb_build_object(
        'puesto', r.puesto, 'puntos', r.puntos, 'es_yo', r.user_id = auth.uid(),
        'nombre', left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
        'personaje', coalesce(m.character_id, 'ovejita'), 'color', p.avatar_color)
        order by r.puesto)
      from r join public.profiles p on p.user_id = r.user_id
      left join public.mascots m on m.user_id = r.user_id
      where r.puesto <= 10), '[]'::jsonb),
    'yo', (select jsonb_build_object('puesto', r.puesto, 'puntos', r.puntos)
           from r where r.user_id = auth.uid()),
    'premios', (select e.premios from public.eventos e where e.id = p_id)
  )
  where auth.uid() is not null;
$$;
revoke execute on function public.evento_ranking(bigint) from public, anon;
grant execute on function public.evento_ranking(bigint) to authenticated;

-- Premio y puntos de maratón en las trivias (trivia, ¡A girar! y paradas).
create or replace function public.answer_trivia(question_id bigint, choice smallint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.trivia_questions;
  st public.trivia_stats;
  seen public.trivia_seen;
  my_slot text := public.save_slot();
  is_correct boolean;
  first_correct boolean := false;
  new_streak integer;
  pts integer := 0;
  food integer := 0;
  food_today integer;
  totals jsonb;
  food_daily_cap constant integer := 10;
  v_play bigint;
  v_juego text;
  mult numeric;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;

  select * into q from public.trivia_questions where id = question_id and enabled;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select * into seen from public.trivia_seen s
  where s.user_id = auth.uid() and s.slot = my_slot and s.question_id = q.id
  for update;
  if not found or seen.last_seen < now() - interval '20 minutes' then
    return jsonb_build_object('ok', false, 'reason', 'not_served');
  end if;
  v_play := public.open_play(array['trivia', 'girar', 'parada']);
  if v_play is null then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;
  select case p.kind when 'parada' then 'aventura' else p.kind end into v_juego
  from public.plays p where p.id = v_play;

  is_correct := choice = q.correct_index;
  first_correct := is_correct and not seen.correct_once;

  insert into public.trivia_stats (user_id, slot) values (auth.uid(), my_slot) on conflict do nothing;
  select * into st from public.trivia_stats where user_id = auth.uid() and slot = my_slot for update;

  new_streak := case when is_correct then st.current_streak + 1 else 0 end;
  if first_correct then
    pts := 10 + 2 * least(new_streak - 1, 5);
  elsif is_correct then
    pts := 1;
  end if;

  food_today := case when st.espigas_day = public.game_day() then st.espigas_today else 0 end;
  if first_correct and food_today < food_daily_cap then
    food := 1;
  end if;

  update public.trivia_seen set correct_once = correct_once or is_correct
  where user_id = auth.uid() and slot = my_slot and trivia_seen.question_id = q.id;

  update public.trivia_stats set
    espigas_today = food_today + food,
    espigas_day = public.game_day(),
    answered = answered + 1,
    correct = correct + case when is_correct then 1 else 0 end,
    current_streak = new_streak,
    best_streak = greatest(best_streak, new_streak),
    steps_earned_total = steps_earned_total + pts,
    updated_at = now()
  where user_id = auth.uid() and slot = my_slot;

  -- Maratón: cuenta lo ganado sin el multiplicador; el premio sí lo lleva.
  perform public._evento_sumar(v_juego, pts);
  mult := public._evento_mult(v_juego);
  pts := round(pts * mult);
  food := round(food * mult);

  totals := public.give_rewards(pts, food, 0);

  perform public.bump_missions('trivia_answer', 1);
  if is_correct then
    perform public.bump_missions('trivia_correct', 1);
    perform public.bump_missions('trivia_streak', new_streak, true);
  end if;

  return jsonb_build_object(
    'ok', true,
    'correct', is_correct,
    'first_time', first_correct,
    'correct_index', q.correct_index,
    'explanation', q.explanation,
    'reference', q.reference,
    'streak', new_streak,
    'steps_awarded', pts,
    'espigas_awarded', food,
    'multiplicador', mult
  ) || totals;
end;
$$;

-- Premio y puntos de maratón en los minijuegos; un juego que no está
-- disponible no da premio.
create or replace function public._finish_minigame(
  p_play_id bigint, p_finished timestamptz, earned_stars integer, p_game text,
  p_level integer, p_espigas integer, p_talentos integer, p_lamps integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  day date := (p_finished at time zone 'America/Asuncion')::date;
  caps jsonb;
  done_today integer;
  tal_today integer;
  esp_today integer;
  sorteo boolean;
  pts integer := 0;
  esp integer;
  tal integer;
  lmp integer;
  cur integer;
  new_level integer;
  mult numeric;
begin
  if exists (select 1 from public.games g where g.id = p_game and g.estado <> 'disponible') then
    update public.plays set finished_at = p_finished, game = p_game where id = p_play_id;
    return jsonb_build_object('ok', false, 'reason', 'juego_no_disponible');
  end if;
  select value -> 'caps' into caps from public.app_config where key = 'minigames';

  select count(*), coalesce(sum(got_talentos), 0), coalesce(sum(got_espigas), 0)
    into done_today, tal_today, esp_today
  from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and (p.finished_at at time zone 'America/Asuncion')::date = day;
  select lamp_drop into sorteo from public.plays where id = p_play_id;

  if done_today < 5 then
    pts := 3 + 2 * least(greatest(earned_stars, 0), 3);
  end if;
  -- Tope diario de espigas: hay que volver a jugar cada día para comer.
  esp := least(greatest(p_espigas, 0), (caps ->> 'espigas_play')::integer,
               greatest(0, coalesce((caps ->> 'espigas_day')::integer, 25) - esp_today));
  tal := least(greatest(p_talentos, 0), (caps ->> 'talentos_play')::integer,
               greatest(0, (caps ->> 'talentos_day')::integer - tal_today));
  lmp := case when sorteo is false then 0
              else least(greatest(p_lamps, 0), 1,
                         greatest(0, coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2)
                                     - public._lamparas_juego_hoy(p_play_id))) end;

  update public.plays
    set finished_at = p_finished, game = p_game, got_espigas = esp, got_talentos = tal, got_lamps = lmp
    where id = p_play_id;

  insert into public.minigame_progress (user_id, slot, game) values (auth.uid(), my_slot, p_game)
  on conflict do nothing;
  select level into cur from public.minigame_progress
  where user_id = auth.uid() and slot = my_slot and game = p_game for update;
  -- No se puede saltar más de unos pocos niveles por partida.
  new_level := greatest(cur, least(greatest(p_level, 1), cur + (caps ->> 'level_jump')::integer));
  update public.minigame_progress
    set level = new_level, best = greatest(best, new_level), updated_at = now()
    where user_id = auth.uid() and slot = my_slot and game = p_game;

  -- Maratón: una partida suma sus estrellas + 1 (cuenta jugar, no solo ganar).
  perform public._evento_sumar(p_game, greatest(earned_stars, 0) + 1);
  mult := public._evento_mult(p_game);
  pts := round(pts * mult);
  esp := round(esp * mult);
  tal := round(tal * mult);

  return jsonb_build_object('ok', true, 'steps_awarded', pts, 'espigas_awarded', esp,
                            'talentos_awarded', tal, 'lamps_awarded', lmp, 'level', new_level,
                            'multiplicador', mult)
         || public.give_rewards(pts, esp, tal, lmp);
end;
$$;

-- 3. Avisos y notificaciones --------------------------------------------------
create table public.anuncios (
  id bigint generated always as identity primary key,
  titulo text not null check (char_length(titulo) between 1 and 60),
  texto text not null default '' check (char_length(texto) <= 400),
  imagen text check (char_length(imagen) <= 200),
  desde timestamptz not null default now(),
  hasta timestamptz not null default now() + interval '3 days',
  edades public.age_group[],
  notificar boolean not null default false,
  notificado timestamptz,
  creado timestamptz not null default now(),
  check (hasta > desde)
);
alter table public.anuncios enable row level security;

create table public.anuncios_cerrados (
  user_id uuid not null references auth.users (id) on delete cascade,
  anuncio_id bigint not null references public.anuncios (id) on delete cascade,
  primary key (user_id, anuncio_id)
);
create index anuncios_cerrados_anuncio_id_idx on public.anuncios_cerrados (anuncio_id);
alter table public.anuncios_cerrados enable row level security;

create or replace function public.anuncios_activos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id, 'titulo', a.titulo, 'texto', a.texto, 'imagen', a.imagen, 'hasta', a.hasta)
    order by a.desde desc), '[]'::jsonb)
  from public.anuncios a
  where now() between a.desde and a.hasta
    and (a.edades is null or cardinality(a.edades) = 0
         or (select p.age_group from public.profiles p where p.user_id = auth.uid()) = any (a.edades))
    and not exists (select 1 from public.anuncios_cerrados c
                    where c.anuncio_id = a.id and c.user_id = auth.uid());
$$;
revoke execute on function public.anuncios_activos() from public, anon;
grant execute on function public.anuncios_activos() to authenticated;

create or replace function public.anuncio_cerrar(p_id bigint)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.anuncios_cerrados (user_id, anuncio_id)
  select auth.uid(), p_id where auth.uid() is not null
    and exists (select 1 from public.anuncios a where a.id = p_id)
  on conflict do nothing;
$$;
revoke execute on function public.anuncio_cerrar(bigint) from public, anon;
grant execute on function public.anuncio_cerrar(bigint) to authenticated;

-- Cola de notificaciones al teléfono (una fila por jugador).
create table public.notificaciones (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  titulo text not null,
  cuerpo text not null default '',
  datos jsonb not null default '{}'::jsonb,
  enviar_desde timestamptz not null default now(),
  enviada timestamptz,
  creada timestamptz not null default now()
);
create index notificaciones_pendientes_idx on public.notificaciones (enviar_desde) where enviada is null;
create index notificaciones_user_id_idx on public.notificaciones (user_id);
alter table public.notificaciones enable row level security;

-- Jugadores de un destino: todos | ninos | mayores | usuario | rebano.
-- [p_a]: para usuario, su código (#ABC123) o su id; para rebano, su nombre,
-- código o id.
create or replace function public._destinatarios(p_destino text, p_a text)
returns setof uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  case p_destino
    when 'todos' then
      return query select p.user_id from public.profiles p;
    when 'ninos' then
      return query select p.user_id from public.profiles p where p.age_group in ('kids_3_6', 'kids_7_11');
    when 'mayores' then
      return query select p.user_id from public.profiles p where p.age_group in ('teens_12_17', 'adults');
    when 'usuario' then
      return query select p.user_id from public.profiles p
        where p.codigo = ltrim(upper(p_a), '#') or p.user_id::text = p_a;
    when 'rebano' then
      return query select rm.user_id from public.rebano_miembros rm
        join public.rebanos r on r.id = rm.rebano_id
        where lower(r.nombre) = lower(p_a) or r.codigo = ltrim(upper(p_a), '#') or r.id::text = p_a;
    else
      raise exception 'destino desconocido: % (todos, ninos, mayores, usuario o rebano)', p_destino;
  end case;
end;
$$;
revoke execute on function public._destinatarios(text, text) from public, anon, authenticated;

-- Para usar desde el panel de Supabase: deja el aviso en la campanita de
-- cada jugador y lo manda al teléfono. Devuelve a cuántos les llega.
--   select public.avisar('todos', '¡Hoy Trivia da el triple!', 'Juega y gana ×3');
--   select public.avisar('usuario', 'Hola', 'Gracias por jugar', '#ABC123');
--   select public.avisar('rebano', 'Rebaño', 'Junten perlas hoy', 'La Pieba');
create or replace function public.avisar(
  p_destino text, p_titulo text, p_texto text, p_a text default null,
  p_cuando timestamptz default now()
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer := 0;
  u uuid;
begin
  for u in select distinct d from public._destinatarios(p_destino, p_a) d loop
    perform public._aviso(u, 'servidor', p_titulo, p_texto, '{}'::jsonb);
    insert into public.notificaciones (user_id, titulo, cuerpo, datos, enviar_desde)
      values (u, left(p_titulo, 80), left(coalesce(p_texto, ''), 200), '{"type":"servidor"}', p_cuando);
    n := n + 1;
  end loop;
  return n;
end;
$$;
revoke execute on function public.avisar(text, text, text, text, timestamptz) from public, anon, authenticated;

-- 4. Textos de «no se puede» -------------------------------------------------
create table public.mensajes_servidor (
  motivo text primary key check (char_length(motivo) between 1 and 40),
  texto text not null check (char_length(texto) between 1 and 200)
);
alter table public.mensajes_servidor enable row level security;
insert into public.mensajes_servidor (motivo, texto) values
  ('nombre_usado', 'Ese nombre ya lo usa otro jugador. Prueba con otro o con una de las sugerencias.'),
  ('nombre_invalido', 'Usa de 3 a 20 letras o números, sin espacios. Puedes usar - y _.'),
  ('juego_no_disponible', 'Este juego no está disponible por ahora. ¡Vuelve pronto!'),
  ('cumple_invalido', 'Esa fecha no existe. Revisa el día y el mes.'),
  ('cumple_fijo', 'Tu cumpleaños ya está guardado. Si hay un error, escríbenos desde Información.');

create or replace function public.mensajes_motivos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_object_agg(m.motivo, m.texto), '{}'::jsonb) from public.mensajes_servidor m;
$$;
revoke execute on function public.mensajes_motivos() from public;
grant execute on function public.mensajes_motivos() to anon, authenticated;

-- 5. Nombre de jugador único ---------------------------------------------------
create or replace function public._nombre_valido(p text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p ~ '^[A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ_-]{3,20}$';
$$;

create unique index profiles_display_name_unico on public.profiles (lower(display_name))
  where display_name is not null;

-- Quien cambia el nombre (por cualquier camino) tiene que cumplir la regla;
-- los nombres viejos se respetan mientras no se cambien.
create or replace function public._perfil_nombre()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.display_name is not null
     and (tg_op = 'INSERT' or new.display_name is distinct from old.display_name)
     and not public._nombre_valido(new.display_name) then
    raise exception 'nombre_invalido' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
create trigger profiles_nombre before insert or update of display_name on public.profiles
  for each row execute function public._perfil_nombre();

create or replace function public._nombre_libre(p text, p_yo uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (select 1 from public.profiles x
                     where lower(x.display_name) = lower(p) and x.user_id <> p_yo);
$$;
revoke execute on function public._nombre_libre(text, uuid) from public, anon, authenticated;

-- ¿Está libre? Si no, hasta 3 sugerencias que sí lo están.
create or replace function public.nombre_disponible(p_nombre text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  n text := trim(coalesce(p_nombre, ''));
  base text;
  cand text;
  sug text[] := '{}';
  i integer := 0;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  base := left(regexp_replace(n, '[^A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ_-]', '', 'g'), 15);
  if char_length(base) < 3 then
    base := 'Oveja';
  end if;
  if public._nombre_valido(n) and public._nombre_libre(n, me) then
    return jsonb_build_object('ok', true, 'libre', true);
  end if;
  while cardinality(sug) < 3 and i < 40 loop
    i := i + 1;
    cand := case (i % 3)
      when 1 then base || '_' || (10 + floor(random() * 90))::int
      when 2 then base || (100 + floor(random() * 900))::int
      else base || '-' || (2 + floor(random() * 98))::int
    end;
    if public._nombre_valido(cand) and public._nombre_libre(cand, me) and not cand = any (sug) then
      sug := sug || cand;
    end if;
  end loop;
  return jsonb_build_object(
    'ok', true, 'libre', false,
    'reason', case when public._nombre_valido(n) then 'nombre_usado' else 'nombre_invalido' end,
    'sugerencias', to_jsonb(sug));
end;
$$;
revoke execute on function public.nombre_disponible(text) from public, anon;
grant execute on function public.nombre_disponible(text) to authenticated;

create or replace function public.cambiar_nombre(p_nombre text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  n text := trim(coalesce(p_nombre, ''));
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if not public._nombre_valido(n) then
    return jsonb_build_object('ok', false, 'reason', 'nombre_invalido');
  end if;
  if not public._nombre_libre(n, me) then
    return public.nombre_disponible(n) || jsonb_build_object('ok', false);
  end if;
  update public.profiles set display_name = n, updated_at = now() where user_id = me;
  return jsonb_build_object('ok', true, 'nombre', n);
end;
$$;
revoke execute on function public.cambiar_nombre(text) from public, anon;
grant execute on function public.cambiar_nombre(text) to authenticated;

-- 6. Cumpleaños -----------------------------------------------------------------
alter table public.profiles
  add column cumple_dia smallint check (cumple_dia between 1 and 31),
  add column cumple_mes smallint check (cumple_mes between 1 and 12),
  add column cumple_guardado timestamptz,
  add column cumple_cambios smallint not null default 0,
  add column cumple_avisado smallint,
  add column cumple_regalo smallint;

insert into public.app_config (key, value) values
  ('cumple', '{"talentos": 10, "espigas": 5, "lamparas": 2, "hora_aviso": 9}'::jsonb)
on conflict (key) do nothing;

-- Guarda el cumpleaños (día y mes). Se puede corregir una sola vez.
create or replace function public.guardar_cumple(p_dia integer, p_mes integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  p public.profiles;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_mes not between 1 and 12 or p_dia not between 1 and
     extract(day from (make_date(2024, p_mes, 1) + interval '1 month - 1 day'))::int then
    return jsonb_build_object('ok', false, 'reason', 'cumple_invalido');
  end if;
  select * into p from public.profiles where user_id = me for update;
  if p.cumple_dia = p_dia and p.cumple_mes = p_mes then
    return jsonb_build_object('ok', true);
  end if;
  if p.cumple_dia is not null and p.cumple_cambios >= 1 then
    return jsonb_build_object('ok', false, 'reason', 'cumple_fijo');
  end if;
  update public.profiles
    set cumple_dia = p_dia, cumple_mes = p_mes, cumple_guardado = now(),
        cumple_cambios = cumple_cambios + case when p.cumple_dia is null then 0 else 1 end,
        updated_at = now()
    where user_id = me;
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.guardar_cumple(integer, integer) from public, anon;
grant execute on function public.guardar_cumple(integer, integer) to authenticated;

-- ¿Hoy es mi cumpleaños? (hora de Paraguay). El regalo se da una vez por año
-- y solo si el cumpleaños se guardó antes de hoy (no se puede fijar para hoy
-- y cobrar).
create or replace function public.cumple_hoy()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  p public.profiles;
  hoy date := (now() at time zone 'America/Asuncion')::date;
  cfg jsonb;
  regalo jsonb;
begin
  if me is null then
    return jsonb_build_object('es_hoy', false);
  end if;
  select * into p from public.profiles where user_id = me for update;
  if p.cumple_dia is null or p.cumple_dia <> extract(day from hoy)
     or p.cumple_mes <> extract(month from hoy) then
    return jsonb_build_object('es_hoy', false);
  end if;
  if coalesce(p.cumple_regalo, 0) <> extract(year from hoy)
     and p.cumple_guardado is not null
     and (p.cumple_guardado at time zone 'America/Asuncion')::date < hoy then
    select value into cfg from public.app_config where key = 'cumple';
    update public.profiles set cumple_regalo = extract(year from hoy) where user_id = me;
    regalo := jsonb_build_object(
      'talentos', coalesce((cfg ->> 'talentos')::int, 0),
      'espigas', coalesce((cfg ->> 'espigas')::int, 0),
      'lamparas', coalesce((cfg ->> 'lamparas')::int, 0));
    return jsonb_build_object('es_hoy', true, 'regalo', regalo)
      || public.give_rewards(0, (regalo ->> 'espigas')::int, (regalo ->> 'talentos')::int,
                             (regalo ->> 'lamparas')::int);
  end if;
  return jsonb_build_object('es_hoy', true);
end;
$$;
revoke execute on function public.cumple_hoy() from public, anon;
grant execute on function public.cumple_hoy() to authenticated;

-- Preparar la cola (lo llama la función difundir cada pocos minutos):
-- avisos de eventos y anuncios que empiezan, saludos de cumpleaños (a la
-- hora configurada) y cierre de maratones con sus premios.
create or replace function public.notificaciones_preparar()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.eventos;
  a public.anuncios;
  r record;
  pr jsonb;
  hoy date := (now() at time zone 'America/Asuncion')::date;
  hora integer := extract(hour from now() at time zone 'America/Asuncion');
  cfg jsonb;
begin
  -- Eventos que empiezan.
  for e in select * from public.eventos
           where notificar and notificado is null and desde <= now() and hasta > now() loop
    insert into public.notificaciones (user_id, titulo, cuerpo, datos)
    select p.user_id, e.titulo, e.mensaje, jsonb_build_object('type', 'evento', 'evento_id', e.id::text)
    from public.profiles p
    where public._evento_para(e, p.user_id);
    update public.eventos set notificado = now() where id = e.id;
  end loop;

  -- Anuncios con notificación.
  for a in select * from public.anuncios
           where notificar and notificado is null and desde <= now() and hasta > now() loop
    insert into public.notificaciones (user_id, titulo, cuerpo, datos)
    select p.user_id, a.titulo, a.texto, '{"type":"anuncio"}'::jsonb
    from public.profiles p
    where a.edades is null or cardinality(a.edades) = 0 or p.age_group = any (a.edades);
    update public.anuncios set notificado = now() where id = a.id;
  end loop;

  -- Cumpleaños: solo a quien cumple, una vez por año, desde la hora fijada.
  select value into cfg from public.app_config where key = 'cumple';
  if hora >= coalesce((cfg ->> 'hora_aviso')::int, 9) then
    for r in select p.user_id, coalesce(nullif(trim(p.display_name), ''), m.name, 'amigo') as nombre
             from public.profiles p left join public.mascots m on m.user_id = p.user_id
             where p.cumple_dia = extract(day from hoy) and p.cumple_mes = extract(month from hoy)
               and coalesce(p.cumple_avisado, 0) <> extract(year from hoy) loop
      insert into public.notificaciones (user_id, titulo, cuerpo, datos)
        values (r.user_id, '¡Feliz cumpleaños, ' || r.nombre || '!',
                'Abre Ovi: tu ovejita te preparó una sorpresa.', '{"type":"cumple"}');
      perform public._aviso(r.user_id, 'cumple', '¡Feliz cumpleaños, ' || r.nombre || '!',
                            'Que Dios te bendiga mucho hoy y siempre.', '{}'::jsonb);
      update public.profiles set cumple_avisado = extract(year from hoy) where user_id = r.user_id;
    end loop;
  end if;

  -- Maratones terminadas: premios por puesto en la partida donde se jugó.
  for e in select * from public.eventos
           where tipo = 'maraton' and cerrado is null and hasta <= now() loop
    for r in select ep.user_id, ep.slot, ep.puntos,
                    rank() over (order by ep.puntos desc, ep.actualizado) as puesto
             from public.evento_puntos ep where ep.evento_id = e.id loop
      pr := null;
      select x.value into pr from jsonb_array_elements(e.premios) as x(value)
        where (x.value ->> 'puesto')::int = r.puesto limit 1;
      if pr is not null then
        insert into public.wallets (user_id, slot) values (r.user_id, r.slot) on conflict do nothing;
        update public.wallets
          set talentos = talentos + coalesce((pr ->> 'talentos')::int, 0),
              espigas = espigas + coalesce((pr ->> 'espigas')::int, 0),
              lamps = least(20, lamps + coalesce((pr ->> 'lamparas')::int, 0)),
              updated_at = now()
          where user_id = r.user_id and slot = r.slot;
        perform public._aviso(r.user_id, 'servidor', e.titulo || ': ¡puesto ' || r.puesto || '!',
                              'Ganaste tu premio de la maratón. ¡Felicidades!', '{}'::jsonb);
        insert into public.notificaciones (user_id, titulo, cuerpo, datos)
          values (r.user_id, e.titulo || ': ¡puesto ' || r.puesto || '!',
                  'Ganaste tu premio de la maratón.', '{"type":"evento"}');
      end if;
    end loop;
    update public.eventos set cerrado = now() where id = e.id;
  end loop;

  return (select count(*) from public.notificaciones where enviada is null and enviar_desde <= now());
end;
$$;
revoke execute on function public.notificaciones_preparar() from public, anon, authenticated;
grant execute on function public.notificaciones_preparar() to service_role;

-- Lo que la función difundir tiene que mandar ahora (con los teléfonos).
create or replace function public.notificaciones_para_enviar(p_limite integer default 300)
returns table (id bigint, user_id uuid, titulo text, cuerpo text, datos jsonb, tokens text[])
language sql
stable
security definer
set search_path = ''
as $$
  select n.id, n.user_id, n.titulo, n.cuerpo, n.datos,
         coalesce((select array_agg(t.token) from public.push_tokens t where t.user_id = n.user_id), '{}')
  from public.notificaciones n
  where n.enviada is null and n.enviar_desde <= now()
  order by n.enviar_desde
  limit p_limite;
$$;
revoke execute on function public.notificaciones_para_enviar(integer) from public, anon, authenticated;
grant execute on function public.notificaciones_para_enviar(integer) to service_role;

create or replace function public.notificaciones_enviadas(p_ids bigint[])
returns void
language sql
security definer
set search_path = ''
as $$
  update public.notificaciones set enviada = now() where id = any (p_ids);
  delete from public.notificaciones where enviada < now() - interval '30 days';
$$;
revoke execute on function public.notificaciones_enviadas(bigint[]) from public, anon, authenticated;
grant execute on function public.notificaciones_enviadas(bigint[]) to service_role;
