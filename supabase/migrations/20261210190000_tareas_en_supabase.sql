-- Todas las tareas automáticas viven en Supabase (pg_cron + funciones), no
-- en GitHub: GitHub queda solo para compilar el APK.
--
--   difundir-cada-10-min      funciones/difundir: avisos y notificaciones
--   hambre-0805/1235/1935     funciones/hambre: «tu ovejita tiene hambre»
--   alertas-trampas-cada-6h   funciones/alertas: trampas al administrador
--   avisar-errores-diario     funciones/avisar-errores: errores de la app por correo
--   copia-diaria              funciones/copia: copia de seguridad en el bucket «copias»
--
-- Las horas son UTC (Asunción = UTC-3). Las funciones con verify_jwt llevan
-- la clave pública (anon): solo sirve para llamarlas, no da permisos.

-- Donde no existen pg_cron, pg_net ni storage (la base de pruebas), solo se
-- crea la función que llama.

create or replace function public._llamar_funcion(p_nombre text, p_con_clave boolean default false)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
begin
  return net.http_post(
    url := 'https://vpsalqovbrxzeubajsid.supabase.co/functions/v1/' || p_nombre,
    headers := jsonb_build_object('Content-Type', 'application/json')
      || case when p_con_clave then jsonb_build_object('Authorization',
           'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZwc2FscW92YnJ4emV1YmFqc2lkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTU5MDI2MDAsImV4cCI6MjExMTQ3ODYwMH0.fGJwiyhYSdlNWxg-tv5t9QfymdLz--Xm8RhGJPzRCtI')
         else '{}'::jsonb end,
    body := '{}'::jsonb,
    timeout_milliseconds := 120000);
end;
$$;

revoke execute on function public._llamar_funcion(text, boolean) from public, anon, authenticated;

do $$
declare
  j text;
begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public)
    values ('copias', 'copias', false)
    on conflict (id) do nothing;
  end if;

  if to_regclass('cron.job') is null or to_regnamespace('net') is null then
    return;
  end if;

  for j in select jobname from cron.job where jobname in (
    'difundir-cada-10-min', 'hambre-0805', 'hambre-1235', 'hambre-1935',
    'alertas-trampas-cada-6h', 'avisar-errores-diario', 'copia-diaria')
  loop
    perform cron.unschedule(j);
  end loop;

  perform cron.schedule('difundir-cada-10-min', '*/10 * * * *', $c$select public._llamar_funcion('difundir')$c$);
  perform cron.schedule('hambre-0805', '5 11 * * *', $c$select public._llamar_funcion('hambre')$c$);
  perform cron.schedule('hambre-1235', '35 15 * * *', $c$select public._llamar_funcion('hambre')$c$);
  perform cron.schedule('hambre-1935', '35 22 * * *', $c$select public._llamar_funcion('hambre')$c$);
  perform cron.schedule('alertas-trampas-cada-6h', '15 */6 * * *', $c$select public._llamar_funcion('alertas')$c$);
  perform cron.schedule('avisar-errores-diario', '13 23 * * *', $c$select public._llamar_funcion('avisar-errores', true)$c$);
  perform cron.schedule('copia-diaria', '41 6 * * *', $c$select public._llamar_funcion('copia', true)$c$);
end;
$$;
