-- La función que llaman las tareas programadas existe, es solo del
-- servidor (ni anónimos ni jugadores la pueden llamar).
select pg_temp.debe(to_regprocedure('public._llamar_funcion(text, boolean)') is not null, 'existe la función que llama');
select pg_temp.debe(not has_function_privilege('anon', 'public._llamar_funcion(text, boolean)', 'execute'), 'anon no la puede llamar');
select pg_temp.debe(not has_function_privilege('authenticated', 'public._llamar_funcion(text, boolean)', 'execute'), 'los jugadores no la pueden llamar');
