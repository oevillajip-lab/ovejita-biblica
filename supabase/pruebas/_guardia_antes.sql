-- Guardia de datos (parte 1): cuenta las filas de cada tabla pública antes
-- de aplicar una migración, dentro de la misma transacción.
-- Foto fija: lo que borre otra tarea al mismo tiempo no cuenta como pérdida.
set transaction isolation level repeatable read;
create temp table _filas_antes (tabla text primary key, filas bigint) on commit drop;
do $$
declare t text; n bigint;
begin
  for t in select c.relname from pg_class c join pg_namespace s on s.oid = c.relnamespace
           where s.nspname = 'public' and c.relkind = 'r' loop
    execute format('select count(*) from public.%I', t) into n;
    insert into pg_temp._filas_antes values (t, n);
  end loop;
end $$;
