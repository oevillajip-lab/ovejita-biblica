-- Dos partidas por cuenta, y nunca se borra ninguna:
--   niños  (3 a 6 y 7 a 11)       -> partida 'ninos'
--   mayores (12 a 17 y adultos)   -> partida 'adultos'
-- Cambiar dentro del mismo grupo no toca nada; cambiar entre niños y
-- mayores solo cambia qué partida se juega. Ya no se copia ni se mueve
-- nada (eso era lo que podía pisar una partida con otra vacía).
-- También: la Biblia y las historias vistas se guardan por partida.

-- 1. Sin copias entre partidas.
drop trigger if exists profiles_partida on public.profiles;
drop function if exists public._partida_al_cambiar();
drop function if exists public._copiar_partida(uuid, text, text);

create or replace function public.save_slot()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select case when p.age_group in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end
    from public.profiles p where p.user_id = auth.uid()
  ), 'ninos');
$$;
revoke execute on function public.save_slot() from public, anon, authenticated;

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
   and pp.slot = case when p.age_group in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id = p_user and auth.uid() is not null
    and public._mismo_grupo(p.user_id, auth.uid());
$$;

-- 2. Biblia por partida (lo leído antes queda en la partida donde se leyó;
--    si no se sabe, en la del grupo actual).
alter table public.bible_chapters_read add column slot text;
update public.bible_chapters_read b set slot = coalesce(
  (select case when l.slot = 'jovenes' then 'adultos' else l.slot end
   from public.lecturas l
   where l.user_id = b.user_id and l.tipo = 'capitulo' and l.ref = b.libro || ':' || b.capitulo
   order by l.id desc limit 1),
  (select case when p.age_group in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end
   from public.profiles p where p.user_id = b.user_id),
  'adultos');
alter table public.bible_chapters_read alter column slot set not null;
alter table public.bible_chapters_read add constraint bible_chapters_read_slot_check
  check (slot in ('ninos', 'adultos'));
alter table public.bible_chapters_read drop constraint bible_chapters_read_pkey;
alter table public.bible_chapters_read add primary key (user_id, slot, libro, capitulo);

-- Leer por cuenta propia: queda marcado en la partida actual.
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
  insert into public.bible_chapters_read (user_id, slot, libro, capitulo)
    values (auth.uid(), public.save_slot(), p_libro, p_capitulo)
    on conflict do nothing;
end;
$$;

-- 3. Historias vistas por partida (el álbum y qué historia sale después).
create table public.historias_vistas (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null check (slot in ('ninos', 'adultos')),
  ref text not null check (char_length(ref) between 1 and 120),
  vista timestamptz not null default now(),
  primary key (user_id, slot, ref)
);
alter table public.historias_vistas enable row level security;
create policy "historias vistas: ver las propias" on public.historias_vistas
  for select to authenticated using (user_id = auth.uid());
grant select on public.historias_vistas to authenticated;

-- Las que ya se miraron hasta el final.
insert into public.historias_vistas (user_id, slot, ref, vista)
select l.user_id, case when l.slot = 'jovenes' then 'adultos' else l.slot end, l.ref, max(l.finished_at)
from public.lecturas l
where l.tipo = 'historia' and l.finished_at is not null
group by 1, 2, 3
on conflict do nothing;

-- Marca historias vistas en la partida actual (al mostrarse, y las que el
-- teléfono tenía guardadas de antes).
create or replace function public.historias_marcar(p_refs text[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or p_refs is null or coalesce(array_length(p_refs, 1), 0) > 300 then
    return;
  end if;
  insert into public.historias_vistas (user_id, slot, ref)
  select auth.uid(), public.save_slot(), r
  from unnest(p_refs) r
  where r is not null and char_length(r) between 1 and 120
  on conflict do nothing;
end;
$$;
revoke all on function public.historias_marcar(text[]) from public, anon;
grant execute on function public.historias_marcar(text[]) to authenticated;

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
    -- Queda marcado en la Biblia de esta partida (también si se leyó al
    -- quedarse sin Lámparas).
    insert into public.bible_chapters_read (user_id, slot, libro, capitulo)
      values (auth.uid(), l.slot, c.libro, c.capitulo)
      on conflict do nothing;
    -- Un capítulo ya leído antes (con premio) no vuelve a dar Lámpara.
    select exists (
      select 1 from public.lecturas x
      where x.user_id = auth.uid() and x.slot = l.slot and x.tipo = 'capitulo'
        and x.ref = l.ref and x.lampara and x.id <> l.id
    ) into repetida;
  else
    -- Vista: queda en el álbum de esta partida.
    insert into public.historias_vistas (user_id, slot, ref)
      values (auth.uid(), l.slot, l.ref)
      on conflict do nothing;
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

-- 4. Las partidas de adolescente pasan a la de mayores, sin perder nada:
--    lo que no choca se pasa tal cual; si ya hay lo mismo en la de mayores
--    (una fila por partida), queda la que se usó más recientemente.
do $$
declare
  u uuid;
  t text;
  cols text;
  jovenes_mas_nueva boolean;
  tablas text[];
begin
  select array_agg(c.table_name::text order by c.table_name) into tablas
  from information_schema.columns c
  join information_schema.tables tb on tb.table_schema = c.table_schema and tb.table_name = c.table_name
  where c.table_schema = 'public' and c.column_name = 'slot' and tb.table_type = 'BASE TABLE'
    and c.table_name not in ('bible_chapters_read', 'historias_vistas');
  for u in select distinct user_id from public.wallets where slot = 'jovenes'
           union select distinct user_id from public.player_progress where slot = 'jovenes'
  loop
    select coalesce((select updated_at from public.wallets where user_id = u and slot = 'jovenes')
                    > (select updated_at from public.wallets where user_id = u and slot = 'adultos'), true)
      into jovenes_mas_nueva;
    foreach t in array tablas loop
      select string_agg(quote_ident(column_name), ', ' order by ordinal_position) into cols
      from information_schema.columns
      where table_schema = 'public' and table_name = t and column_name not in ('id', 'slot')
        and is_generated = 'NEVER' and identity_generation is null;
      -- Una fila por partida (billetera, avance, mapa, trivia): la más nueva.
      if jovenes_mas_nueva and t in ('wallets', 'player_progress', 'map_progress', 'trivia_stats') then
        execute format('delete from public.%I where user_id = $1 and slot = ''adultos''', t) using u;
      end if;
      execute format('insert into public.%I (%s, slot) select %s, ''adultos'' from public.%I '
                     'where user_id = $1 and slot = ''jovenes'' on conflict do nothing',
                     t, cols, cols, t) using u;
      execute format('delete from public.%I where user_id = $1 and slot = ''jovenes''', t) using u;
    end loop;
  end loop;
end;
$$;
