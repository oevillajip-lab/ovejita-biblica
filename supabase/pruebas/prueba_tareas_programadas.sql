-- Programar las tareas no rompe donde no están pg_cron ni pg_net (aquí):
-- devuelve false y no hace nada; en Supabase programa «difundir».
select pg_temp.debe(public._programar_tareas() = (
  exists (select 1 from pg_available_extensions where name = 'pg_cron')
  and exists (select 1 from pg_available_extensions where name = 'pg_net')),
  'programa solo si existen las extensiones');
