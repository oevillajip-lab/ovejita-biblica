-- La piedra de la honda sube de nivel sin un techo fijo, pero no más allá
-- del nivel al que llegó el jugador en la honda (así no se gastan todos los
-- talentos de una y el nivel 1 no se vuelve un paseo). La piedra nivel N es
-- la pensada para el nivel N del juego: los bloques y Goliat se ponen más
-- duros con el nivel y la piedra más fuerte con el suyo.
--
-- minigames.shop.honda.piedra_niveles (sin compilar):
--   base  = precio de la primera mejora (piedra nivel 2)
--   suba  = cuánto sube el precio en cada mejora
--   sobre_nivel = cuántos niveles puede ir la piedra por delante del juego
-- La lista vieja (shop.honda.piedra) queda para las apps anteriores.

update public.app_config
  set value = jsonb_set(value, '{shop,honda,piedra_niveles}',
                        '{"base": 15, "suba": 10, "sobre_nivel": 0}'::jsonb)
  where key = 'minigames' and value #> '{shop,honda}' is not null
    and not (value #> '{shop,honda}' ? 'piedra_niveles');

create or replace function public.buy_upgrade(p_game text, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_slot text := public.save_slot();
  shop jsonb;
  prices jsonb;
  niveles jsonb;
  tier integer;
  nivel_juego integer;
  price integer;
  w public.wallets;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select value -> 'shop' -> p_game into shop from public.app_config where key = 'minigames';
  prices := shop -> p_kind;
  niveles := shop -> (p_kind || '_niveles');
  if prices is null and niveles is null then
    return jsonb_build_object('ok', false, 'reason', 'unknown');
  end if;
  insert into public.minigame_progress (user_id, slot, game) values (auth.uid(), my_slot, p_game)
  on conflict do nothing;
  select coalesce((upgrades ->> p_kind)::integer, 0), coalesce(level, 1)
    into tier, nivel_juego
  from public.minigame_progress where user_id = auth.uid() and slot = my_slot and game = p_game for update;

  if niveles is not null then
    -- Por niveles: sin techo fijo, hasta el nivel al que llegó en el juego.
    -- La mejora número tier+1 deja la piedra en nivel tier+2.
    if tier + 2 > nivel_juego + coalesce((niveles ->> 'sobre_nivel')::integer, 0) then
      return jsonb_build_object('ok', false, 'reason', 'nivel',
                                'nivel_necesario', tier + 2 - coalesce((niveles ->> 'sobre_nivel')::integer, 0));
    end if;
    price := coalesce((niveles ->> 'base')::integer, 15)
             + coalesce((niveles ->> 'suba')::integer, 10) * tier;
  else
    if tier >= jsonb_array_length(prices) then
      return jsonb_build_object('ok', false, 'reason', 'max');
    end if;
    price := (prices ->> tier)::integer;
  end if;

  w := public.my_wallet();
  if w.talentos < price then
    return jsonb_build_object('ok', false, 'reason', 'no_talentos', 'price', price);
  end if;
  update public.wallets set talentos = talentos - price where user_id = w.user_id and slot = w.slot;
  update public.minigame_progress
    set upgrades = upgrades || jsonb_build_object(p_kind, tier + 1), updated_at = now()
    where user_id = auth.uid() and slot = my_slot and game = p_game;
  return jsonb_build_object('ok', true, 'tier', tier + 1) || public.give_rewards(0, 0, 0);
end;
$$;

insert into public.mensajes_servidor (motivo, texto)
values ('nivel', 'Para mejorar más la piedra, primero llega a un nivel más alto en la honda.')
on conflict do nothing;
