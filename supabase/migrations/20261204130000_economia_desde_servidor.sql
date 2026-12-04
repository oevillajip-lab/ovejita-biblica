-- Toda la economía se ajusta desde el servidor (app_config), sin compilar:
-- - economia.niveles.base: el nivel L empieza en base * L * (L - 1) Pasos.
-- - economia.lamparas.max / recarga_min: tope que se recarga solo y cada
--   cuánto (la app los lee de aquí y de cada respuesta: lamps_max,
--   lamps_recarga).
-- - lamparas.por_lectura: lámparas por cada lectura que da lámpara.
-- - Un jugador nuevo arranca con las lámparas llenas (economia.lamparas.max).

update public.app_config set value = jsonb_set(value, '{niveles}',
  coalesce(value -> 'niveles', '{"base": 100}'::jsonb))
where key = 'economia';
update public.app_config set value = jsonb_set(value, '{por_lectura}',
  coalesce(value -> 'por_lectura', '1'::jsonb))
where key = 'lamparas';

create or replace function public.level_for_steps(s integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(1, floor((1 + sqrt(1 + 4.0 * greatest(s, 0)
    / greatest(public._eco('{niveles,base}', 100), 1))) / 2)::integer);
$$;

create or replace function public.lamp_info(w public.wallets)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'lamps', w.lamps,
    'lamps_max', public._eco('{lamparas,max}', 5)::integer,
    'lamps_recarga', public._eco('{lamparas,recarga_min}', 30)::integer * 60,
    'next_lamp_in', case when w.lamps >= public._eco('{lamparas,max}', 5)::integer then null
                         else greatest(0, public._eco('{lamparas,recarga_min}', 30)::integer * 60
                                          - floor(extract(epoch from (now() - w.lamps_at)))::integer) end
  );
$$;

create or replace function public.my_wallet()
returns public.wallets
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  gained integer;
  refill interval := make_interval(mins => public._eco('{lamparas,recarga_min}', 30)::integer);
  lamps_max integer := public._eco('{lamparas,max}', 5)::integer;
begin
  insert into public.wallets (user_id, slot, lamps)
    values (auth.uid(), public.save_slot(), least(greatest(lamps_max, 0), 20))
    on conflict do nothing;
  select * into w from public.wallets where user_id = auth.uid() and slot = public.save_slot() for update;
  if w.lamps < lamps_max then
    gained := floor(extract(epoch from (now() - w.lamps_at)) / extract(epoch from refill))::integer;
    if gained > 0 then
      update public.wallets set
        lamps = least(lamps_max, lamps + gained),
        lamps_at = case when lamps + gained >= lamps_max then now() else lamps_at + gained * refill end
      where user_id = w.user_id and slot = w.slot
      returning * into w;
    end if;
  end if;
  return w;
end;
$$;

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
  p record;
  v record;
  segs integer;
  por_dia integer := coalesce((cfg ->> 'lectura_por_dia')::integer, 5);
  por_lectura integer := greatest(0, coalesce((cfg ->> 'por_lectura')::integer, 1));
  usadas integer;
  repetida boolean := false;
  semillas integer := 0;
  completo boolean := false;
  cap_ref text;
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

  -- Reto del día: semillas una vez por día (sin Lámpara); sus versículos
  -- quedan leídos.
  if l.tipo = 'dia' then
    update public.lecturas set finished_at = now() where id = l.id;
    p := public._pasaje(l.ref);
    if p.libro is not null then
      v := public._versos_leer(auth.uid(), l.slot, p.libro, p.capitulo, p.desde, p.hasta);
      semillas := semillas + v.semillas;
      completo := v.completo;
      if completo then
        cap_ref := p.libro || ':' || p.capitulo;
      end if;
    end if;
    if not exists (select 1 from public.lecturas x
                   where x.user_id = auth.uid() and x.tipo = 'dia' and x.lampara and x.id <> l.id
                     and (x.finished_at at time zone 'America/Asuncion')::date = public.game_day()) then
      semillas := semillas + public._semillas_dar(auth.uid(), 'dia', public._sem('{reto_dia,semillas}', 100)::integer);
      update public.lecturas set lampara = true where id = l.id;
    end if;
    return jsonb_build_object('ok', true, 'lamps_awarded', 0, 'semillas', semillas,
                              'capitulo_completo', completo, 'capitulo', cap_ref);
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
  elsif l.tipo = 'pasaje' then
    -- Solo da Lámpara si tenía algo sin leer.
    p := public._pasaje(l.ref);
    v := public._versos_leer(auth.uid(), l.slot, p.libro, p.capitulo, p.desde, p.hasta);
    semillas := v.semillas;
    completo := v.completo;
    repetida := v.nuevos = 0;
    if completo then
      cap_ref := p.libro || ':' || p.capitulo;
    end if;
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
                              'capitulo_completo', completo,
                              'capitulo', cap_ref,
                              'reason', case when repetida then 'repetida' else 'tope' end)
           || public.lamp_info(w);
  end if;
  update public.wallets set bible_day = public.game_day(), bible_count = usadas + 1
    where user_id = w.user_id and slot = w.slot;
  update public.lecturas set lampara = true where id = l.id;
  return jsonb_build_object('ok', true, 'lamps_awarded', por_lectura, 'semillas', semillas,
                            'quedan', por_dia - usadas - 1,
                            'capitulo_completo', completo,
                            'capitulo', cap_ref)
         || public.give_rewards(0, 0, 0, por_lectura);
end;
$$;
