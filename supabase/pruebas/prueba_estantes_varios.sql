-- Varios estantes (una hoja cada uno), tesoros con tesoro:<estante>:<n> y
-- estantes que se abren desde cierto nivel.
insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort, datos) values
  ('prueba-chico', 'Chico', 'estante', 'x', 1, 1, 0, 0, 1, 99, true, 0,
   '{"lugares": {"columnas": 2, "filas": 1}}'),
  ('prueba-grande', 'Grande', 'estante', 'x', 1, 1, 0, 0, 1, 99, true, 0,
   '{"lugares": {"columnas": 3, "filas": 2}, "nivel": 7}'),
  ('prueba-lampara', 'Lámpara', 'tesoro', 'x', 1, 1, 0, 0, 1, 0, true, 0, '{}'),
  ('prueba-olivo', 'Olivo', 'tesoro', 'x', 1, 1, 0, 0, 1, 0, true, 0, '{}');
insert into public.accessory_inventory (user_id, accessory_id) values
  (:'ana', 'prueba-chico'), (:'ana', 'prueba-lampara'), (:'ana', 'prueba-olivo');
insert into public.tienda (accesorio, precio) values ('prueba-chico', 35), ('prueba-grande', 180);

select pg_temp.como(:'ana');

-- Tesoros en lugares del estante que tiene.
update public.mascots set equipped_accessories =
  '{"tesoro:prueba-chico:0": "prueba-lampara", "tesoro:prueba-chico:1": "prueba-olivo"}'
  where user_id = :'ana';
select pg_temp.debe((select equipped_accessories ->> 'tesoro:prueba-chico:1' from public.mascots
                     where user_id = :'ana') = 'prueba-olivo', 'los tesoros van en su estante');

-- La clave vieja (versión anterior de la app) se sigue aceptando.
update public.mascots set equipped_accessories = '{"tesoro:0": "prueba-lampara"}' where user_id = :'ana';

-- Un lugar que el estante no tiene: no.
do $$
begin
  update public.mascots set equipped_accessories = '{"tesoro:prueba-chico:2": "prueba-lampara"}'
    where user_id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FALLA: se usó un lugar que el estante no tiene';
exception when raise_exception then
  if sqlerrm like 'FALLA%' then raise; end if;
end $$;

-- Un estante que no tiene: no.
do $$
begin
  update public.mascots set equipped_accessories = '{"tesoro:prueba-grande:0": "prueba-lampara"}'
    where user_id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FALLA: se usó un estante que no se tiene';
exception when raise_exception then
  if sqlerrm like 'FALLA%' then raise; end if;
end $$;

-- El mismo tesoro en dos estantes: no.
do $$
begin
  update public.mascots set equipped_accessories =
    '{"tesoro:prueba-chico:0": "prueba-lampara", "tesoro:0": "prueba-lampara"}'
    where user_id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FALLA: se repitió un tesoro';
exception when raise_exception then
  if sqlerrm like 'FALLA%' then raise; end if;
end $$;

-- El estante grande se abre en el nivel 7: antes no se puede comprar.
select public.my_wallet();
reset role;
update public.wallets set talentos = 500 where user_id = :'ana';
select pg_temp.como(:'ana');
select pg_temp.debe(not (select (x ->> 'abierto')::boolean from jsonb_array_elements(public.tienda_lista()) x
                         where x ->> 'id' = 'prueba-grande'), 'la tienda lo muestra cerrado');
select pg_temp.debe((public.tienda_comprar('prueba-grande') ->> 'reason') = 'nivel',
                    'no se compra antes de su nivel');

-- Con el nivel (7 empieza en 4200 pasos), sí.
reset role;
select pg_temp.como(:'ana');
insert into public.player_progress (user_id, slot, steps)
  values (:'ana', public.save_slot(), 4200)
  on conflict (user_id, slot) do update set steps = excluded.steps;
select pg_temp.como(:'ana');
select pg_temp.debe(public._nivel_actual() >= 7, 'el nivel sale de los pasos de su partida');
select pg_temp.debe((public.tienda_comprar('prueba-grande') ->> 'ok')::boolean, 'con el nivel se compra');
update public.mascots set equipped_accessories =
  '{"tesoro:prueba-chico:0": "prueba-lampara", "tesoro:prueba-grande:5": "prueba-olivo"}'
  where user_id = :'ana';
select pg_temp.debe((select equipped_accessories ->> 'tesoro:prueba-grande:5' from public.mascots
                     where user_id = :'ana') = 'prueba-olivo', 'cada estante es una hoja con sus lugares');
