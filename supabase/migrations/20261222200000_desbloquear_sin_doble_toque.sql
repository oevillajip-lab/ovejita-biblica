-- Desbloquear un juego con dos toques seguidos daba error de clave repetida
-- (juegos_desbloqueados_pkey). Se espera al pedido anterior del mismo jugador.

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
  -- Dos toques seguidos llegaban juntos: los dos veían el juego con candado
  -- y el segundo chocaba al anotarlo. Ahora el segundo espera al primero y
  -- encuentra el juego ya desbloqueado (sin cobrar de nuevo).
  perform pg_advisory_xact_lock(hashtext('desbloquear_juego'), hashtext(me::text || ':' || my_slot));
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
  insert into public.juegos_desbloqueados (user_id, slot, juego) values (me, my_slot, p_juego)
  on conflict do nothing;
  return jsonb_build_object('ok', true, 'precio', precio) || public.give_rewards(0, 0, 0);
end;
$$;
revoke execute on function public.desbloquear_juego(text) from public, anon;
grant execute on function public.desbloquear_juego(text) to authenticated;
