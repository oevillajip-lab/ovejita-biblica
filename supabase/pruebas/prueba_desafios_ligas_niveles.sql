-- Desafíos vencidos (solos, con aviso y fuera de la lista), niveles por
-- Pasos desde la lista del servidor y salida del rebaño al cambiar de edad.
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'accepted');

-- Un desafío esperando, ya vencido.
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, enviado, vence)
values ('honda', :'ana', :'caro', '{}', '{}', 'esperando', now() - interval '25 hours', now() - interval '1 hour');

-- La tarea periódica lo vence y le avisa a Ana.
select pg_temp.debe(public.notificaciones_preparar() is not null, 'la tarea corre');
select pg_temp.debe((select estado from public.desafios where retador = :'ana') = 'vencido', 'se vence solo');
select pg_temp.debe(exists (select 1 from public.notificaciones
                            where user_id = :'ana' and datos ->> 'type' = 'desafio_vencido'
                              and titulo like '%no jugó'), 'avisa que no jugó');

-- No aparece en la lista de ninguno de los dos.
select pg_temp.como(:'ana');
select pg_temp.debe(jsonb_array_length(public.desafio_lista()) = 0, 'el vencido desaparece');
select pg_temp.como(:'caro');
select pg_temp.debe(jsonb_array_length(public.desafio_lista()) = 0, 'tampoco para el otro');

-- Si se vence al abrir la lista, también avisa (una sola vez).
reset role;
insert into public.desafios (juego, retador, rival, preguntas, categorias, estado, enviado, vence)
values ('memoria', :'caro', :'ana', '{}', '{}', 'esperando', now() - interval '25 hours', now() - interval '1 minute');
select pg_temp.como(:'ana');
select public.desafio_lista();
select public.desafio_lista();
select pg_temp.debe((select count(*) from public.notificaciones
                     where user_id = :'caro' and datos ->> 'type' = 'desafio_vencido') = 1, 'un solo aviso');

-- Ligas: la escala está en el servidor.
reset role;
select pg_temp.debe((select jsonb_array_length(value -> 'umbrales') from public.app_config where key = 'ligas') = 21,
                    'escala de 21 pasos');

-- Niveles: sin «pasos» en la lista manda la fórmula; con pasos, la lista.
select pg_temp.debe(public.level_for_steps(4200) = 7, 'fórmula de siempre');
update public.app_config set value = jsonb_set(value, '{niveles}',
  '[{"nombre": "A", "pasos": 0}, {"nombre": "B", "pasos": 100}, {"nombre": "C", "pasos": 300}]')
where key = 'economy';
select pg_temp.debe(public.level_for_steps(99) = 1 and public.level_for_steps(100) = 2
                    and public.level_for_steps(300) = 3, 'los Pasos de cada nivel salen de la lista');
-- Pasado el último, cada nivel pide el último salto (200).
select pg_temp.debe(public.level_for_steps(499) = 3 and public.level_for_steps(500) = 4
                    and public.level_for_steps(700) = 5, 'después del último, niveles extra');

-- Cambiar de edad: sale del rebaño de la otra edad y se le avisa.
insert into public.rebanos (nombre, codigo, grupo, dueno) values ('Los Grandes', 'R-EDAD', 'mayores', :'ana');
insert into public.rebano_miembros (rebano_id, user_id, unido)
  select id, u, now() from public.rebanos, unnest(array[:'ana'::uuid, :'caro'::uuid]) u where codigo = 'R-EDAD';
update public.profiles set age_group = 'kids_7_11' where user_id = :'caro';
select pg_temp.debe(not exists (select 1 from public.rebano_miembros where user_id = :'caro'),
                    'sale del rebaño de mayores');
select pg_temp.debe(exists (select 1 from public.notificaciones where user_id = :'caro' and titulo like 'Saliste del rebaño%'),
                    'se le avisa');
select pg_temp.debe(exists (select 1 from public.rebano_miembros where user_id = :'ana'), 'los demás siguen');
-- Cambiar dentro del mismo grupo no lo saca.
update public.profiles set age_group = 'teens_12_17' where user_id = :'ana';
select pg_temp.debe(exists (select 1 from public.rebano_miembros where user_id = :'ana'), 'misma edad, se queda');
