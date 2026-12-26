-- Los minijuegos cuestan 10 talentos, siempre, y lo ya comprado no se recobra.
reset role;

select pg_temp.debe((select value -> 'precios' from public.app_config where key = 'desbloqueos') = '[10]'::jsonb,
  'hay un solo precio para todos los juegos');

-- Sin nada desbloqueado: 10. Y con varios desbloqueados: también 10.
select pg_temp.debe(public._precio_desbloqueo(:'ana'::uuid, 'adultos') = 10,
  'el primer juego cuesta 10');
insert into public.juegos_desbloqueados (user_id, slot, juego)
values (:'ana', 'adultos', 'honda'), (:'ana', 'adultos', 'laberinto'),
       (:'ana', 'adultos', 'bloques'), (:'ana', 'adultos', 'salta')
on conflict do nothing;
select pg_temp.debe(public._precio_desbloqueo(:'ana'::uuid, 'adultos') = 10,
  'y el quinto también cuesta 10: ya no sube');

-- Trivia y la ruleta no se cobran ni cuentan para el precio.
select pg_temp.debe(public._juego_libre(:'ana'::uuid, 'adultos', 'trivia'),
  'trivia es libre, sin candado');
select pg_temp.debe(public._juego_libre(:'ana'::uuid, 'adultos', 'girar'),
  '¡A girar! también');

-- Al que ya lo tiene no se le cobra de nuevo.
select pg_temp.como(:'ana');
create temp table yat as select public.desbloquear_juego('honda') v;
select pg_temp.debe(((select v from yat) ->> 'ok')::boolean
                    and ((select v from yat) ->> 'ya')::boolean,
  'desbloquear algo que ya tenés contesta «ya lo tenés»');
select pg_temp.debe(((select v from yat) ->> 'precio') is null,
  'y no cobra nada: no aparece ningún precio');
reset role;
