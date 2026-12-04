-- Accesorios por datos: cada cosa en su sección y los tesoros en el estante.
insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort, datos) values
  ('prueba-tunica', 'Túnica', 'cuerpo', 'x', 1, 1, 0, 0, 1, 0, true, 0, '{"texto": "Una túnica"}'),
  ('prueba-estante', 'Estante', 'estante', 'x', 1, 1, 0, 0, 1, 0, true, 0,
   '{"lugares": {"columnas": 2, "filas": 1}, "sola": "y"}'),
  ('prueba-lampara', 'Lámpara', 'tesoro', 'x', 1, 1, 0, 0, 1, 0, true, 0, '{}'),
  ('prueba-olivo', 'Olivo', 'tesoro', 'x', 1, 1, 0, 0, 1, 0, true, 0, '{}');
insert into public.accessory_inventory (user_id, accessory_id)
  select :'ana', id from public.accessory_catalog where id like 'prueba-%';

select pg_temp.como(:'ana');
-- Puesta normal: la túnica en su sección, el estante y dos tesoros.
update public.mascots set equipped_accessories =
  '{"cuerpo": "prueba-tunica", "estante": "prueba-estante", "tesoro:0": "prueba-lampara", "tesoro:1": "prueba-olivo"}'
  where user_id = :'ana';
select pg_temp.debe((select equipped_accessories ->> 'tesoro:1' from public.mascots where user_id = :'ana') = 'prueba-olivo',
                    'los tesoros quedan en el estante');

-- Fuera de su lugar: no.
do $$
begin
  update public.mascots set equipped_accessories = '{"cabeza": "prueba-tunica"}'
    where user_id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FALLA: se puso una túnica en la cabeza';
exception when raise_exception then
  if sqlerrm like 'FALLA%' then raise; end if;
end $$;

-- Un tesoro con una clave que no es de lugar del estante: no.
do $$
begin
  update public.mascots set equipped_accessories = '{"tesoro": "prueba-lampara"}'
    where user_id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FALLA: se aceptó un tesoro sin lugar';
exception when raise_exception then
  if sqlerrm like 'FALLA%' then raise; end if;
end $$;

-- El mismo tesoro dos veces: no.
do $$
begin
  update public.mascots set equipped_accessories =
    '{"tesoro:0": "prueba-lampara", "tesoro:1": "prueba-lampara"}'
    where user_id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FALLA: se repitió un tesoro';
exception when raise_exception then
  if sqlerrm like 'FALLA%' then raise; end if;
end $$;

-- Lo que no se tiene: no.
reset role;
insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort)
  values ('prueba-reloj', 'Reloj', 'tesoro', 'x', 1, 1, 0, 0, 1, 5, true, 0);
select pg_temp.como(:'ana');
do $$
begin
  update public.mascots set equipped_accessories = '{"tesoro:0": "prueba-reloj"}'
    where user_id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FALLA: se puso un tesoro que no se tiene';
exception when raise_exception then
  if sqlerrm like 'FALLA%' then raise; end if;
end $$;

-- La tienda muestra la imagen suelta y la explicación.
reset role;
insert into public.tienda (accesorio, precio) values ('prueba-estante', 30);
select pg_temp.como(:'beto');
select pg_temp.debe((select x ->> 'imagen' from jsonb_array_elements(public.tienda_lista()) x
                     where x ->> 'id' = 'prueba-estante') = 'y', 'la tienda usa la imagen suelta');
