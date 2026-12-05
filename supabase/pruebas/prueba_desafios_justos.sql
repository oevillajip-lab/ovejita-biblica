-- Perla justa, rival parecido e historial.
reset role;
update public.app_config set value = value || '{"perla_max_diferencia": 6}' where key = 'desafios';
insert into public.perlas (user_id, grupo, ganadas, saldo) values (:'ana', public._grupo_edad(:'ana'), 3000, 0)
on conflict (user_id, grupo) do update set ganadas = 3000;
select pg_temp.debe(public._liga_paso(3000) >= 17, 'ana está muy arriba');
select pg_temp.debe(not public._perla_justa(:'ana', :'caro'), 'la de arriba no gana perla contra una que empieza');
select pg_temp.debe(public._perla_justa(:'caro', :'ana'), 'la de abajo sí gana perla si le gana a la de arriba');
select pg_temp.como(:'ana');
select pg_temp.debe(jsonb_typeof(public.desafio_historial(30)) = 'array', 'historial de 30 días');
select pg_temp.debe(jsonb_typeof(public.desafio_historial(null)) = 'array', 'historial de siempre');
