-- Lámparas por mirar historias (modo niños): arreglo del «infinito».
--
-- Pasaba: con pocas historias abiertas, la historia que tocaba se repetía;
-- una repetida no daba Lámpara pero tampoco gastaba el día, así que la app
-- seguía ofreciendo «¡Mira una historia y gana una!» sin dar nada.
--
-- Ahora: cada historia mirada da Lámpara hasta el tope del día
-- (app_config lamparas.lectura_por_dia). Llegado el tope, el servidor dice
-- quedan = 0 y la app pasa a decir cuántos minutos faltan para la próxima.
--
-- Además bible_reads_left usaba otro número (app_config bible.lamps_per_day)
-- y al volver a abrir el juego decía que quedaban aunque no: ahora usa el
-- mismo tope que terminar_lectura.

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
    -- Una historia ya vista también da Lámpara: el tope del día es el
    -- límite. Si no, con pocas historias abiertas se repetían y la app
    -- ofrecía «mira una historia» sin fin, sin dar nada.
    repetida := false;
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
  return jsonb_build_object('ok', true, 'lamps_awarded', 1, 'semillas', semillas,
                            'quedan', por_dia - usadas - 1,
                            'capitulo_completo', completo,
                            'capitulo', cap_ref)
         || public.give_rewards(0, 0, 0, 1);
end;
$$;


create or replace function public.bible_reads_left()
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
