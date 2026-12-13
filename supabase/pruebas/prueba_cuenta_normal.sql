-- Volver normal una cuenta de prueba: sale de los probadores y el armario
-- queda solo con lo comprobable, con copia de lo que había.
update auth.users set email = 'prueba@ejemplo.com' where id = :'ana';
update public.app_config set value = '["prueba@ejemplo.com", "otro@ejemplo.com"]'::jsonb where key = 'testers';
update public.app_config set value = '{"free": ["libre"], "zones": [["z1a", "z1b"], ["z2a"]]}'::jsonb where key = 'accessories';

-- (El catálogo primero: al agregar accesorios, los probadores reciben todo.)
insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona)
values ('z1a', 'Z1A', 'cabeza', 'a.png', 1, 1, 0, 0, 1, 1),
       ('z1b', 'Z1B', 'tesoro', 'b.png', 1, 1, 0, 0, 1, 1),
       ('regalado', 'Regalado', 'cuello', 'c.png', 1, 1, 0, 0, 1, 1)
on conflict (id) do nothing;

-- El modo prueba le regaló de todo; de verdad reclamó la zona 1.
delete from public.accessory_inventory where user_id = :'ana';
insert into public.accessory_inventory (user_id, accessory_id, qty)
values (:'ana', 'libre', 1), (:'ana', 'z1a', 1), (:'ana', 'z2a', 3), (:'ana', 'regalado', 1);
insert into public.zone_claims (user_id, slot, zone) values (:'ana', 'ninos', 1);
insert into public.mascots (user_id, character_id, name) values (:'ana', 'ovejita', 'Ovi')
on conflict (user_id) do nothing;

-- Con puesto: algo en su lugar, algo que se quita y un tesoro en un estante
-- que ya no va a tener.
alter table public.mascots disable trigger mascots_check_equipped;
update public.mascots set equipped_accessories =
  '{"cabeza": "z1a", "cuello": "regalado", "tesoro:estante-x:0": "z1b"}'::jsonb where user_id = :'ana';
alter table public.mascots enable trigger mascots_check_equipped;

select public._volver_cuenta_normal('prueba@ejemplo.com');
select pg_temp.debe((select equipped_accessories from public.mascots where user_id = :'ana') = '{"cabeza": "z1a"}'::jsonb,
  'queda puesto solo lo que tiene y en su lugar');

select pg_temp.debe((select array_agg(accessory_id order by accessory_id) from public.accessory_inventory where user_id = :'ana')
                    = array['libre', 'z1a', 'z1b'], 'solo queda lo libre y lo de la zona reclamada');
select pg_temp.debe((select count(*) from public.respaldo_cuentas where user_id = :'ana' and tabla = 'accessory_inventory') = 4,
  'lo que había queda copiado');
select pg_temp.debe((select value from public.app_config where key = 'testers') = '["otro@ejemplo.com"]'::jsonb,
  'sale de los probadores y los demás siguen');
select pg_temp.debe(public._fuera_de_competencia(:'ana') is false, 'vuelve a las listas y rankings');
select pg_temp.debe((public._volver_cuenta_normal('nadie@ejemplo.com') ->> 'ok')::boolean is false, 'un correo que no existe no rompe');
