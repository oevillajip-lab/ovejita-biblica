-- Premios de cualquier tipo y retos: se cuentan, se pagan una sola vez.
select pg_temp.como(:'beto');

select pg_temp.debe(public._premio_normal('7'::jsonb) = '{"talentos": 7}'::jsonb,
  'un número suelto es talentos');
select pg_temp.debe(public._premio_normal('{"espigas": 3, "accesorio": "x", "raro": 1}'::jsonb)
  = '{"espigas": 3, "accesorios": ["x"]}'::jsonb, 'se descarta lo que no es premio');

-- Un accesorio que no existe no se entrega.
select pg_temp.debe(
  public._dar_premio(:'beto', public.save_slot(), '{"talentos": 2, "accesorio": "no-existe"}')
    = '{"talentos": 2}'::jsonb,
  'lo inexistente no se regala');

insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w)
values ('turbante-prueba', 'Turbante dorado', 'cabeza', 'x.png', 1, 1, 0, 0, 1)
on conflict (id) do nothing;

-- Reto: 2 partidas de trivia sin errores.
insert into public.retos (titulo, juego, dato, maximo, meta, premio, hasta)
values ('Trivia perfecta', 'trivia', 'errores', 0, 2,
        '{"espigas": 5, "accesorio": "turbante-prueba"}', now() + interval '1 day');

insert into public.plays (user_id, slot, kind, finished_at, datos)
values (:'beto', public.save_slot(), 'trivia', now(), '{"errores": 0}'),
       (:'beto', public.save_slot(), 'trivia', now(), '{"errores": 2}');

select pg_temp.debe(jsonb_array_length(public.retos_revisar()) = 0,
  'con una sola partida perfecta todavía no');
select pg_temp.debe(
  ((public.retos_estado() -> 'retos' -> 0 ->> 'avance')::int) = 1,
  'la que tuvo errores no cuenta');

insert into public.plays (user_id, slot, kind, finished_at, datos)
values (:'beto', public.save_slot(), 'trivia', now(), '{"errores": 0}');

select pg_temp.debe(jsonb_array_length(public.retos_revisar()) = 1, 'cumplido');
select pg_temp.debe(
  (select qty from public.accessory_inventory
    where user_id = :'beto' and accessory_id = 'turbante-prueba') = 1,
  'y le llegó el accesorio');
select pg_temp.debe(jsonb_array_length(public.retos_revisar()) = 0,
  'se paga una sola vez');

-- Vencido: ya no aparece.
update public.retos set desde = now() - interval '2 days', hasta = now() - interval '1 day';
select pg_temp.debe(jsonb_array_length(public.retos_estado() -> 'retos') = 0,
  'un reto vencido ya no se ve');
