-- Lámparas que se ganan además de las que se recargan solas (5).
--
-- * Leyendo (jóvenes y adultos: un capítulo de la Biblia) o viendo una
--   historia (niños: contada por su ovejita): hasta 5 por día, cada vez una
--   distinta. El tiempo de lectura lo mide el servidor: se pide empezar y se
--   pide terminar; si no pasó el tiempo, no hay premio.
-- * Jugando: en cada partida el servidor sortea (5 %) si aparece una
--   lamparita, con un máximo de 2 por día entre todos los juegos.
-- * Las ganadas pueden pasar el tope de 5 (hasta "tope", 12 = 5 + 7).
-- Todo se ajusta en app_config 'lamparas' sin compilar.

insert into public.app_config (key, value) values ('lamparas', '{
  "lectura_por_dia": 5,
  "segundos_capitulo": 25,
  "segundos_historia": 20,
  "juegos_por_dia": 2,
  "prob_juego": 0.05,
  "tope": 12
}'::jsonb)
on conflict (key) do nothing;

-- La lectura de la versión anterior (sin conexión y teléfonos sin
-- actualizar) cuenta para el mismo tope del día.
update public.app_config
  set value = jsonb_set(value, '{lamps_per_day}', '5'::jsonb)
  where key = 'bible';

alter table public.wallets drop constraint if exists wallets_lamps_check;
alter table public.wallets add constraint wallets_lamps_check check (lamps >= 0 and lamps <= 20);

create or replace function public.lamparas_cfg()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value from public.app_config where key = 'lamparas'), '{}'::jsonb);
$$;
revoke execute on function public.lamparas_cfg() from public, anon, authenticated;

-- Premios con el tope nuevo de Lámparas.
create or replace function public.give_rewards(p_steps integer, p_espigas integer, p_talentos integer, p_lamps integer default 0)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  total_steps integer;
  w public.wallets;
  tope integer := coalesce((public.lamparas_cfg() ->> 'tope')::integer, 12);
begin
  if auth.uid() is null then
    return null;
  end if;

  insert into public.player_progress (user_id, slot, steps) values (auth.uid(), public.save_slot(), greatest(p_steps, 0))
  on conflict (user_id, slot) do update
    set steps = public.player_progress.steps + greatest(p_steps, 0), updated_at = now()
  returning steps into total_steps;

  w := public.my_wallet();
  update public.wallets
    set espigas = espigas + greatest(p_espigas, 0),
        talentos = talentos + greatest(p_talentos, 0),
        lamps = least(greatest(tope, lamps), lamps + greatest(p_lamps, 0)),
        lamps_at = case when lamps + greatest(p_lamps, 0) >= 5 then now() else lamps_at end
    where user_id = w.user_id and slot = w.slot
    returning * into w;

  return jsonb_build_object(
    'steps', total_steps,
    'level', public.level_for_steps(total_steps),
    'espigas', w.espigas,
    'talentos', w.talentos
  ) || public.lamp_info(w);
end;
$$;
revoke execute on function public.give_rewards(integer, integer, integer, integer) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Lectura y historias por Lámpara
-- ---------------------------------------------------------------------------
create table public.bible_chapters_read (
  user_id uuid not null references auth.users (id) on delete cascade,
  libro text not null check (char_length(libro) between 1 and 40),
  capitulo integer not null check (capitulo between 1 and 200),
  read_at timestamptz not null default now(),
  primary key (user_id, libro, capitulo)
);
alter table public.bible_chapters_read enable row level security;
create policy "capitulos leídos: ver los propios" on public.bible_chapters_read
  for select to authenticated using ((select auth.uid()) = user_id);

create table public.lecturas (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null,
  tipo text not null check (tipo in ('capitulo', 'historia')),
  ref text not null check (char_length(ref) between 1 and 120),
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  lampara boolean not null default false
);
create index lecturas_user_dia on public.lecturas (user_id, slot, started_at desc);
alter table public.lecturas enable row level security;

-- "Génesis:12" -> ('Génesis', 12).
create or replace function public._capitulo(p_ref text, out libro text, out capitulo integer)
language plpgsql
immutable
set search_path = ''
as $$
begin
  libro := split_part(p_ref, ':', 1);
  capitulo := nullif(split_part(p_ref, ':', 2), '')::integer;
exception when others then
  libro := null;
  capitulo := null;
end;
$$;
revoke execute on function public._capitulo(text) from public, anon, authenticated;

-- Empieza una lectura (capítulo "Libro:N") o una historia ("zona|título").
-- Devuelve el id y los segundos que tiene que durar.
create or replace function public.empezar_lectura(p_tipo text, p_ref text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public.lamparas_cfg();
  c record;
  nuevo bigint;
  segs integer;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_tipo not in ('capitulo', 'historia') or p_ref is null
     or char_length(p_ref) not between 1 and 120 then
    return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
  end if;
  if p_tipo = 'capitulo' then
    c := public._capitulo(p_ref);
    if c.libro is null or c.capitulo is null or c.capitulo < 1 then
      return jsonb_build_object('ok', false, 'reason', 'formato_invalido');
    end if;
  end if;
  segs := case when p_tipo = 'capitulo'
               then coalesce((cfg ->> 'segundos_capitulo')::integer, 25)
               else coalesce((cfg ->> 'segundos_historia')::integer, 20) end;
  insert into public.lecturas (user_id, slot, tipo, ref)
    values (auth.uid(), public.save_slot(), p_tipo, p_ref)
    returning id into nuevo;
  return jsonb_build_object('ok', true, 'id', nuevo, 'segundos', segs);
end;
$$;

-- Termina la lectura: si pasó el tiempo, queda leída y, si todavía hay
-- Lámparas del día y no se repite, da una.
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
  segs := case when l.tipo = 'capitulo'
               then coalesce((cfg ->> 'segundos_capitulo')::integer, 25)
               else coalesce((cfg ->> 'segundos_historia')::integer, 20) end;
  -- Un par de segundos de margen por la demora de la red.
  if now() - l.started_at < make_interval(secs => greatest(segs - 2, 1)) then
    return jsonb_build_object('ok', false, 'reason', 'muy_rapido');
  end if;

  if l.tipo = 'capitulo' then
    c := public._capitulo(l.ref);
    insert into public.bible_chapters_read (user_id, libro, capitulo)
      values (auth.uid(), c.libro, c.capitulo)
      on conflict do nothing;
    -- Un capítulo ya leído antes (con premio) no vuelve a dar Lámpara.
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.tipo = 'capitulo' and x.ref = l.ref
        and x.lampara and x.id <> l.id
    ) into repetida;
  else
    -- La misma historia no da dos Lámparas el mismo día.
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
    return jsonb_build_object('ok', true, 'lamps_awarded', 0,
                              'quedan', greatest(0, por_dia - usadas),
                              'reason', case when repetida then 'repetida' else 'tope' end)
           || public.lamp_info(w);
  end if;
  update public.wallets set bible_day = public.game_day(), bible_count = usadas + 1
    where user_id = w.user_id and slot = w.slot;
  update public.lecturas set lampara = true where id = l.id;
  return jsonb_build_object('ok', true, 'lamps_awarded', 1, 'quedan', por_dia - usadas - 1)
         || public.give_rewards(0, 0, 0, 1);
end;
$$;

-- Leer por cuenta propia en la Biblia: queda marcado (sin premio).
create or replace function public.marcar_capitulo_leido(p_libro text, p_capitulo integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or p_libro is null or char_length(p_libro) not between 1 and 40
     or p_capitulo not between 1 and 200 then
    return;
  end if;
  insert into public.bible_chapters_read (user_id, libro, capitulo)
    values (auth.uid(), p_libro, p_capitulo)
    on conflict do nothing;
end;
$$;

-- Cuántas Lámparas por lectura quedan hoy.
create or replace function public.lecturas_quedan()
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  por_dia integer := coalesce((public.lamparas_cfg() ->> 'lectura_por_dia')::integer, 5);
begin
  if auth.uid() is null then return 0; end if;
  select * into w from public.wallets where user_id = auth.uid() and slot = public.save_slot();
  return greatest(0, por_dia - case when w.bible_day = public.game_day() then w.bible_count else 0 end);
end;
$$;

-- ---------------------------------------------------------------------------
-- Lamparitas en los juegos
-- ---------------------------------------------------------------------------
alter table public.plays add column if not exists lamp_drop boolean;

-- Lámparas de juegos ya dadas hoy (o por dar en partidas abiertas).
create or replace function public._lamparas_juego_hoy(p_excepto bigint)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select (coalesce(sum(p.got_lamps), 0)
          + count(*) filter (where p.lamp_drop and p.finished_at is null))::integer
  from public.plays p
  where p.user_id = auth.uid() and p.slot = public.save_slot() and p.id <> p_excepto
    and (p.started_at at time zone 'America/Asuncion')::date = public.game_day();
$$;
revoke execute on function public._lamparas_juego_hoy(bigint) from public, anon, authenticated;

-- Al empezar una partida: ¿aparece una lamparita? Lo decide el servidor una
-- sola vez por partida.
create or replace function public.sortear_lampara(p_play_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public.lamparas_cfg();
  pl public.plays;
  sale boolean;
begin
  if auth.uid() is null then
    return jsonb_build_object('lampara', false);
  end if;
  select * into pl from public.plays p
  where p.id = p_play_id and p.user_id = auth.uid() and p.slot = public.save_slot()
    and p.finished_at is null and p.started_at > now() - interval '40 minutes'
  for update;
  if not found then
    return jsonb_build_object('lampara', false);
  end if;
  if pl.lamp_drop is not null then
    return jsonb_build_object('lampara', pl.lamp_drop);
  end if;
  sale := public._lamparas_juego_hoy(pl.id) < coalesce((cfg ->> 'juegos_por_dia')::integer, 2)
          and random() < coalesce((cfg ->> 'prob_juego')::numeric, 0.05);
  update public.plays set lamp_drop = sale where id = pl.id;
  return jsonb_build_object('lampara', sale);
end;
$$;

-- Minijuegos: la lamparita solo vale si el servidor la sorteó en esa
-- partida (las versiones anteriores, que no sortean, siguen con el tope
-- del día).
create or replace function public._finish_minigame(
  p_play_id bigint, p_finished timestamptz, earned_stars integer, p_game text,
  p_level integer, p_espigas integer, p_talentos integer, p_lamps integer)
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
  sorteo boolean;
  pts integer := 0;
  esp integer;
  tal integer;
  lmp integer;
  cur integer;
  new_level integer;
begin
  select value -> 'caps' into caps from public.app_config where key = 'minigames';

  select count(*), coalesce(sum(got_talentos), 0)
    into done_today, tal_today
  from public.plays p
  where p.user_id = auth.uid() and p.slot = my_slot and p.kind = 'minijuego'
    and p.finished_at is not null
    and (p.finished_at at time zone 'America/Asuncion')::date = day;
  select lamp_drop into sorteo from public.plays where id = p_play_id;

  if done_today < 5 then
    pts := 3 + 2 * least(greatest(earned_stars, 0), 3);
  end if;
  esp := least(greatest(p_espigas, 0), (caps ->> 'espigas_play')::integer);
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

  return jsonb_build_object('ok', true, 'steps_awarded', pts, 'espigas_awarded', esp,
                            'talentos_awarded', tal, 'lamps_awarded', lmp, 'level', new_level)
         || public.give_rewards(pts, esp, tal, lmp);
end;
$$;
revoke execute on function public._finish_minigame(bigint, timestamptz, integer, text, integer, integer, integer, integer) from public, anon, authenticated;

-- Paradas: si salió la lamparita en esa partida, se entrega al terminarla.
create or replace function public.complete_stop(play_id bigint, stop_index integer, earned_stars integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  pl public.plays;
  res jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into pl from public.plays p
  where p.id = play_id and p.user_id = auth.uid() and p.slot = public.save_slot()
    and p.kind = 'parada' and p.finished_at is null
    and p.started_at > now() - interval '40 minutes'
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_play');
  end if;
  res := public._complete_stop(pl.id, now(), stop_index, earned_stars);
  if coalesce((res ->> 'ok')::boolean, false) and pl.lamp_drop
     and public._lamparas_juego_hoy(pl.id)
         < coalesce((public.lamparas_cfg() ->> 'juegos_por_dia')::integer, 2) then
    update public.plays set got_lamps = 1 where id = pl.id;
    res := res || jsonb_build_object('lamps_awarded', 1) || public.give_rewards(0, 0, 0, 1);
  end if;
  return res;
end;
$$;

revoke execute on function public.empezar_lectura(text, text) from public, anon;
revoke execute on function public.terminar_lectura(bigint) from public, anon;
revoke execute on function public.marcar_capitulo_leido(text, integer) from public, anon;
revoke execute on function public.lecturas_quedan() from public, anon;
revoke execute on function public.sortear_lampara(bigint) from public, anon;
grant execute on function public.empezar_lectura(text, text) to authenticated;
grant execute on function public.terminar_lectura(bigint) to authenticated;
grant execute on function public.marcar_capitulo_leido(text, integer) to authenticated;
grant execute on function public.lecturas_quedan() to authenticated;
grant execute on function public.sortear_lampara(bigint) to authenticated;
grant select on public.bible_chapters_read to authenticated;
