-- El registro de todo: cada cambio queda anotado, con su origen, y no se edita.
select pg_temp.como(:'ana');
select public.my_wallet();

-- Billetera: lo que sube y lo que baja.
update public.wallets set talentos = talentos + 5 where user_id = :'ana';
select pg_temp.debe((select cambio from public.registro where user_id = :'ana' and tipo = 'talentos' order by id desc limit 1) = 5,
  'sumar talentos queda anotado');
update public.wallets set talentos = talentos - 2 where user_id = :'ana';
select pg_temp.debe((select cambio from public.registro where user_id = :'ana' and tipo = 'talentos' order by id desc limit 1) = -2
                    and (select saldo from public.registro where user_id = :'ana' and tipo = 'talentos' order by id desc limit 1)
                        = (select talentos from public.wallets where user_id = :'ana' limit 1),
  'restar talentos queda anotado con su saldo');

-- Con origen declarado por la función.
select set_config('ovi.origen', 'tienda_comprar', false);
insert into public.accessory_inventory (user_id, accessory_id, qty) values (:'ana', 'gorra-prueba', 1);
select pg_temp.debe((select origen from public.registro where user_id = :'ana' and tipo = 'accesorio' and detalle = 'gorra-prueba') = 'tienda_comprar',
  'un accesorio anota de dónde salió');
select set_config('ovi.origen', '', false);

-- Sin origen declarado, se lee de la función que llamó la app.
select pg_temp.debe((select origen from public.registro where user_id = :'ana' and tipo = 'talentos' order by id limit 1 offset 1) = 'servidor',
  'un cambio que no pasó por una función de la app anota «servidor»');
select pg_temp.debe((select origen from public.registro where user_id = :'ana' and tipo = 'talentos' order by id limit 1) <> '',
  'todo cambio anota su origen');

-- Accesorio repetido y quitado.
update public.accessory_inventory set qty = qty + 1 where user_id = :'ana' and accessory_id = 'gorra-prueba';
delete from public.accessory_inventory where user_id = :'ana' and accessory_id = 'gorra-prueba';
select pg_temp.debe((select count(*) from public.registro where user_id = :'ana' and tipo = 'accesorio' and detalle = 'gorra-prueba') = 3
                    and (select sum(cambio) from public.registro where user_id = :'ana' and tipo = 'accesorio' and detalle = 'gorra-prueba') = 0,
  'entra, se repite y sale: el registro suma cero');

-- Logros y paradas.
insert into public.logros_ganados (user_id, slot, logro, premio) values (:'ana', 'ninos', 'logro-prueba', 3);
select pg_temp.debe((select cambio from public.registro where user_id = :'ana' and tipo = 'logro' and detalle = 'logro-prueba') = 3,
  'un logro queda anotado con su premio');
insert into public.map_paradas_hechas (user_id, slot, zona, parada, estrellas) values (:'ana', 'ninos', 'egipto', 2, 2);
update public.map_paradas_hechas set estrellas = 3 where user_id = :'ana' and zona = 'egipto' and parada = 2;
select pg_temp.debe((select sum(cambio) from public.registro where user_id = :'ana' and tipo = 'parada' and detalle = 'egipto:2') = 3,
  'las estrellas de una parada suman lo que tiene');

-- Una partida: empieza y termina.
insert into public.plays (user_id, slot, kind, game) values (:'ana', 'ninos', 'minijuego', 'toca');
update public.plays set finished_at = now(), puntos = 40, got_espigas = 2 where user_id = :'ana' and game = 'toca';
select pg_temp.debe((select count(*) from public.registro where user_id = :'ana' and tipo = 'jugada' and detalle = 'minijuego:toca') = 2,
  'una partida anota su inicio y su fin');
select pg_temp.debe((select (datos ->> 'espigas')::integer from public.registro where user_id = :'ana' and tipo = 'jugada' and datos ->> 'fase' = 'fin' limit 1) = 2,
  'el fin de la partida anota lo que dio');

-- Lo anotado no se edita ni se borra.
do $$ begin
  begin
    update public.registro set cambio = 0;
    raise exception 'FALLA: se pudo editar el registro';
  exception when others then
    if sqlerrm like 'FALLA%' then raise; end if;
  end;
  begin
    delete from public.registro;
    raise exception 'FALLA: se pudo borrar el registro';
  exception when others then
    if sqlerrm like 'FALLA%' then raise; end if;
  end;
end $$;

-- Solo el administrador lo lee.
select pg_temp.debe(public.registro_de('x@ejemplo.com') = '[]'::jsonb, 'quien no es administrador no ve nada');
