-- Registro de errores: agrupa por firma, respeta el límite diario y nadie
-- puede leerlo desde la app.
select pg_temp.como(:'ana');
select pg_temp.debe(public.registrar_errores('[{"donde":"inicio","mensaje":"falló X","version":"1.0.5"}]') = 1, 'registra un error');
select public.registrar_errores('[{"donde":"inicio","mensaje":"falló X","veces":3}]');
reset role;
select pg_temp.debe((select veces from public.errores_app where user_id = :'ana' and donde = 'inicio') = 4, 'el mismo error suma veces');
select pg_temp.debe((select count(*) from public.errores_app) = 1, 'un solo registro por firma y jugador');

select pg_temp.como(:'ana');
select public.registrar_errores((select jsonb_agg(jsonb_build_object('donde', 'd' || i, 'mensaje', 'm')) from generate_series(1, 20) i));
select public.registrar_errores((select jsonb_agg(jsonb_build_object('donde', 'e' || i, 'mensaje', 'm')) from generate_series(1, 20) i));
select public.registrar_errores((select jsonb_agg(jsonb_build_object('donde', 'f' || i, 'mensaje', 'm')) from generate_series(1, 20) i));
reset role;
select pg_temp.debe((select count(*) from public.errores_app where user_id = :'ana') <= 40, 'máximo 40 errores distintos por día');
select pg_temp.debe((select relrowsecurity from pg_class where oid = 'public.errores_app'::regclass)
  and not exists (select 1 from pg_policies where tablename = 'errores_app'), 'la app no puede leer los errores');
select pg_temp.debe(not has_function_privilege('authenticated', 'public.errores_por_avisar()', 'execute'), 'el aviso es solo del servidor');
select pg_temp.debe((select count(*) from public.errores_por_avisar()) > 0, 'hay errores por avisar');
select public.errores_avisados((select max(hasta_id) from public.errores_por_avisar()));
select pg_temp.debe((select count(*) from public.errores_por_avisar()) = 0, 'una vez avisados no se repiten');
