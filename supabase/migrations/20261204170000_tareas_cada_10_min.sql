-- Las tareas programadas de GitHub (cron) corren con mucho atraso o se
-- saltean, así que la cola de notificaciones (y vencer desafíos) quedaba
-- horas sin moverse. Ahora la base misma llama a «difundir» cada 10 minutos
-- con pg_cron y pg_net (la función no pide clave: solo manda lo que ya está
-- en la cola). La tarea de GitHub queda de respaldo.
-- Donde no existen esas extensiones (la base de pruebas), no hace nada.
create or replace function public._programar_tareas()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from pg_available_extensions where name = 'pg_cron')
     or not exists (select 1 from pg_available_extensions where name = 'pg_net') then
    return false;
  end if;
  execute 'create extension if not exists pg_cron with schema pg_catalog';
  execute 'create extension if not exists pg_net with schema extensions';
  -- Reemplaza la tarea si ya estaba (mismo nombre).
  execute $c$
    select cron.schedule('difundir-cada-10-min', '*/10 * * * *',
      $q$select net.http_post(
           url := 'https://vpsalqovbrxzeubajsid.supabase.co/functions/v1/difundir',
           headers := '{"Content-Type": "application/json"}'::jsonb,
           body := '{}'::jsonb)$q$)
  $c$;
  return true;
end;
$$;
revoke execute on function public._programar_tareas() from public, anon, authenticated;

select public._programar_tareas();
