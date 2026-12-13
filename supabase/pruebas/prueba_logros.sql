-- Logros: se ganan solos al llegar a la meta (también lo hecho antes), el
-- premio se paga una sola vez, avisan, y la lista sale del servidor.
update public.app_config set value = '{
  "grupos": [{"id": "preguntas", "nombre": "Preguntas"}],
  "logros": [
    {"id": "c1", "grupo": "preguntas", "nombre": "Primera", "cuenta": "correctas", "meta": 1, "premio": 4},
    {"id": "c5", "grupo": "preguntas", "nombre": "Cinco", "cuenta": "correctas", "meta": 5, "premio": 6},
    {"id": "a1", "grupo": "preguntas", "nombre": "Amigo", "cuenta": "amigos", "meta": 1, "premio": 0},
    {"id": "off", "grupo": "preguntas", "nombre": "Apagado", "cuenta": "correctas", "meta": 1, "premio": 99, "apagado": true}
  ]}'::jsonb where key = 'logros';

select pg_temp.como(:'ana');
select public.my_wallet();
select talentos as antes from public.wallets where user_id = :'ana' and slot = public.save_slot() \gset
insert into public.trivia_stats (user_id, slot, answered, correct, best_streak)
values (:'ana', public.save_slot(), 3, 3, 3)
on conflict (user_id, slot) do update set correct = 3;

-- Ya había respondido: al abrir gana el de 1 y no el de 5 ni el apagado.
select public.logros_estado() as e \gset
select pg_temp.debe((:'e'::jsonb -> 'nuevos') = '["c1"]'::jsonb, 'gana solo lo que alcanzó');
select pg_temp.debe((select count(*) from jsonb_array_elements(:'e'::jsonb -> 'logros')) = 3, 'el apagado no se muestra');
select pg_temp.debe((select (x ->> 'valor')::int from jsonb_array_elements(:'e'::jsonb -> 'logros') x where x ->> 'id' = 'c5') = 3,
                    'muestra lo que lleva');
select pg_temp.debe((select talentos from public.wallets where user_id = :'ana' and slot = public.save_slot()) = :antes + 4,
                    'paga el premio');
select pg_temp.debe(exists (select 1 from public.avisos where user_id = :'ana' and tipo = 'logro'), 'avisa en la campanita');
select pg_temp.debe((select cuerpo like 'Primera%' from public.avisos where user_id = :'ana' and tipo = 'logro' order by creado desc limit 1),
                    'el aviso dice qué logro se ganó');
select pg_temp.debe(exists (select 1 from public.notificaciones where user_id = :'ana' and datos ->> 'ir' = 'logros'), 'avisa al teléfono');

-- Volver a abrir no paga dos veces, pero lo sigue marcando como nuevo
-- (ganado hace poco) para verlo al entrar desde el aviso.
select pg_temp.debe((public.logros_estado() -> 'nuevos') = '["c1"]'::jsonb, 'sigue marcado como nuevo');
update public.logros_ganados set ganado = now() - interval '2 days' where user_id = :'ana' and logro = 'c1';
select pg_temp.debe((public.logros_estado() -> 'nuevos') = '[]'::jsonb, 'pasadas las horas, ya no es nuevo');
select pg_temp.debe((select talentos from public.wallets where user_id = :'ana' and slot = public.save_slot()) = :antes + 4,
                    'sin premio doble');

-- El barrido de cada 10 minutos: apagado no hace nada; prendido lo da solo.
update public.trivia_stats set correct = 5, updated_at = now() where user_id = :'ana';
select public.notificaciones_preparar();
select pg_temp.debe(not exists (select 1 from public.logros_ganados where user_id = :'ana' and logro = 'c5'), 'barrido apagado');
update public.app_config set value = value || '{"barrer": true}' where key = 'logros';
select public.notificaciones_preparar();
select pg_temp.debe(exists (select 1 from public.logros_ganados where user_id = :'ana' and logro = 'c5'), 'el barrido lo da solo');
select pg_temp.debe((select talentos from public.wallets where user_id = :'ana' and slot = public.save_slot()) = :antes + 10,
                    'el barrido paga');

-- Nadie puede darse logros a mano.
select pg_temp.como(:'beto');
set role authenticated;
do $$ begin
  insert into public.logros_ganados (user_id, slot, logro) values (auth.uid(), 'ninos', 'c5');
  raise exception 'FALLA: dejó darse un logro';
exception when insufficient_privilege then null;
end $$;
reset role;
