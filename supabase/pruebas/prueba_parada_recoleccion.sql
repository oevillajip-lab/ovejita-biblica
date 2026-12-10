-- Lo que se junta en los juegos de la parada paga, con tope por parada, y
-- los talentos solo la primera vez.
insert into public.map_progress (user_id, slot, stops_done, zones_unlocked)
  values (:'caro', 'adultos', 0, 1)
on conflict (user_id, slot) do update set stops_done = 0, zones_unlocked = 1, stars = '{}';
select pg_temp.como(:'caro');
select public.my_wallet();
insert into public.plays (user_id, slot, kind, started_at)
  values (:'caro', 'adultos', 'parada', now() - interval '2 minutes');

-- Juntó 9 espigas y 4 talentos: el tope deja 3 y 1.
create temp table r1 as select public.complete_stop(
  (select max(id) from public.plays where user_id = :'caro'), 0, 3,
  '[{"j":"carrera","e":3,"esp":5,"tal":3},{"j":"oveja","e":3,"esp":4,"tal":1}]') r;
select pg_temp.debe(((select r from r1) ->> 'ok')::boolean, 'la parada se completa');
select pg_temp.debe(((select r from r1) ->> 'juntado_espigas')::int = 3, 'espigas con tope de 3');
select pg_temp.debe(((select r from r1) ->> 'juntado_talentos')::int = 1, 'talentos con tope de 1');
select pg_temp.debe(((select r from r1) ->> 'espigas_awarded')::int
                    = public._eco('{paradas,espigas}', 1)::int + 3,
  'lo juntado se suma a lo de la parada');

-- Repetida: las espigas juntadas cuentan, los talentos no.
insert into public.plays (user_id, slot, kind, started_at)
  values (:'caro', 'adultos', 'parada', now() - interval '1 minute');
create temp table r2 as select public.complete_stop(
  (select max(id) from public.plays where user_id = :'caro'), 0, 3,
  '[{"j":"carrera","e":3,"esp":2,"tal":2}]') r;
select pg_temp.debe(((select r from r2) ->> 'juntado_espigas')::int = 2, 'repetida: las espigas cuentan');
select pg_temp.debe(((select r from r2) ->> 'juntado_talentos')::int = 0, 'repetida: talentos no');

-- Jugando mal no se cobra lo juntado.
insert into public.plays (user_id, slot, kind, started_at)
  values (:'caro', 'adultos', 'parada', now());
create temp table r3 as select public.complete_stop(
  (select max(id) from public.plays where user_id = :'caro'), 1, 0,
  '[{"j":"carrera","e":0,"esp":5,"tal":1}]') r;
select pg_temp.debe(coalesce(((select r from r3) ->> 'juntado_espigas')::int, 0) = 0,
  'sin aprobar no se cobra lo juntado');

-- El tope se cambia sin compilar.
reset role;
update public.app_config set value = jsonb_set(value, '{paradas,recoleccion,talentos_max}', '0') where key = 'economia';
select pg_temp.debe(public._eco('{paradas,recoleccion,talentos_max}', 1) = 0, 'el tope de talentos sale de app_config');
