-- Solo se intercambia lo comprado en la tienda o lo libre desde el principio.
insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona) values
  ('comprada', 'Comprada', 'ojos', 'x.png', 1, 1, 0, 0, 1, 99),
  ('ganada', 'Ganada', 'ojos', 'x.png', 1, 1, 0, 0, 1, 99),
  ('de-zona', 'De zona', 'ojos', 'x.png', 1, 1, 0, 0, 1, 3),
  ('libre', 'Libre', 'ojos', 'x.png', 1, 1, 0, 0, 1, 0),
  ('estante-x', 'Estante', 'estante', 'x.png', 1, 1, 0, 0, 1, 99),
  ('tesoro-x', 'Tesoro', 'tesoro', 'x.png', 1, 1, 0, 0, 1, 99)
on conflict (id) do update set zona = excluded.zona, lugar = excluded.lugar;
insert into public.tienda (accesorio, precio) values ('comprada', 10), ('estante-x', 10), ('tesoro-x', 10)
on conflict (accesorio) do nothing;

select pg_temp.debe(public._intercambiable('comprada'), 'lo de la tienda, sí');
select pg_temp.debe(public._intercambiable('libre'), 'lo que era para todos, sí');
select pg_temp.debe(not public._intercambiable('ganada'), 'un premio de logro o reto, no');
select pg_temp.debe(not public._intercambiable('de-zona'), 'lo ganado en una zona, no');
select pg_temp.debe(not public._intercambiable('estante-x'), 'un estante, aunque se compre, no');
select pg_temp.debe(not public._intercambiable('tesoro-x'), 'un tesoro, aunque se compre, no');
