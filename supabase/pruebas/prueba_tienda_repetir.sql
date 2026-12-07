-- Tienda: lo común se puede comprar otra vez; un estante, no.
insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w)
values ('gafas-prueba', 'Gafas', 'ojos', 'x.png', 1, 1, 0, 0, 1),
       ('estante-prueba', 'Estante', 'estante', 'x.png', 1, 1, 0, 0, 1)
on conflict (id) do nothing;
insert into public.tienda (accesorio, precio) values ('gafas-prueba', 10), ('estante-prueba', 10)
on conflict (accesorio) do update set precio = excluded.precio, activo = true;

select pg_temp.como(:'beto');
update public.wallets set talentos = 100 where user_id = :'beto';

select pg_temp.debe((public.tienda_comprar('gafas-prueba') ->> 'ok')::boolean, 'compra unas gafas');
select pg_temp.debe((public.tienda_comprar('gafas-prueba') ->> 'ok')::boolean, 'y otras iguales');
select pg_temp.debe(
  (select qty from public.accessory_inventory where user_id = :'beto' and accessory_id = 'gafas-prueba') = 2,
  'tiene dos, para intercambiar una');
select pg_temp.debe(
  (select (x ->> 'cuantos')::int from jsonb_array_elements(public.tienda_lista()) x
    where x ->> 'id' = 'gafas-prueba') = 2,
  'la tienda dice cuántas tiene');

select pg_temp.debe((public.tienda_comprar('estante-prueba') ->> 'ok')::boolean, 'compra un estante');
select pg_temp.debe((public.tienda_comprar('estante-prueba') ->> 'reason') = 'ya_lo_tienes',
  'el mismo estante, una sola vez');
