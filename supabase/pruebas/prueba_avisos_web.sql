-- Avisos en la web: el destino guarda su equipo; la APK sigue igual.
select pg_temp.como(:'ana');
select public.register_push_token('fid-telefono-ana');
select public.register_push_token('fid-web-ana', 'web');
select public.register_push_token('fid-raro-ana', 'tostadora');
reset role;
select pg_temp.debe((select plataforma from public.push_tokens where token = 'fid-telefono-ana') = 'android',
  'la APK (sin plataforma) queda como android');
select pg_temp.debe((select plataforma from public.push_tokens where token = 'fid-web-ana') = 'web',
  'la web queda como web');
select pg_temp.debe(not exists (select 1 from public.push_tokens where token = 'fid-raro-ana'),
  'una plataforma desconocida no se guarda');
-- Sin sesión no registra nada.
set role anon;
do $$ begin
  perform public.register_push_token('fid-anonimo', 'web');
  raise exception 'FALLA: anon pudo llamar register_push_token';
exception when insufficient_privilege then null;
end $$;
reset role;
