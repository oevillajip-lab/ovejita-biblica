-- Modo prueba: los correos de app_config.testers juegan sin gastar Lámparas
-- (se siguen mostrando igual). Para quitar a alguien, sacarlo de la lista.

insert into public.app_config (key, value) values ('testers', '["ozkrv1@gmail.com"]'::jsonb)
on conflict (key) do update set value = excluded.value;

create or replace function public.is_tester()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.app_config c, auth.users u
    where c.key = 'testers' and u.id = auth.uid()
      and c.value ? lower(u.email)
  );
$$;

revoke execute on function public.is_tester() from public, anon, authenticated;

create or replace function public.start_play(p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.wallets;
  play_id bigint;
  tester boolean := public.is_tester();
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_kind not in ('parada', 'trivia', 'girar', 'minijuego') then
    return jsonb_build_object('ok', false, 'reason', 'bad_kind');
  end if;

  w := public.my_wallet();
  if w.lamps < 1 and not tester then
    return jsonb_build_object('ok', false, 'reason', 'no_lamps') || public.lamp_info(w);
  end if;

  if not tester then
    update public.wallets set
      lamps = lamps - 1,
      lamps_at = case when lamps >= 5 then now() else lamps_at end
    where user_id = w.user_id and slot = w.slot
    returning * into w;
  end if;

  insert into public.plays (user_id, slot, kind) values (auth.uid(), w.slot, p_kind)
  returning id into play_id;

  perform public.bump_missions('play', 1);

  return jsonb_build_object('ok', true, 'play_id', play_id, 'tester', tester) || public.lamp_info(w);
end;
$$;
