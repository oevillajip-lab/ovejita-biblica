select pg_temp.debe((select bool_and(true) from (select public.rebano_historial(1)) x), 'historial con íconos compila');
