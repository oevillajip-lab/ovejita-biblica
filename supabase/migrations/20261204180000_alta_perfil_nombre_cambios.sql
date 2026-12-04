-- Alta de perfil rota: la app manda «nombre_cambios» al crear el perfil y esa
-- columna no estaba permitida al insertar («permission denied for table
-- profiles»), así que nadie nuevo podía crear su perfil. Se permite la
-- columna, pero el servidor siempre la arranca en 0 (el teléfono no decide
-- cuántos cambios de nombre le quedan).
grant insert (nombre_cambios) on public.profiles to authenticated;

create or replace function public._perfil_alta_nombre()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.nombre_cambios := 0;
  return new;
end;
$$;
revoke execute on function public._perfil_alta_nombre() from public, anon, authenticated;

create trigger profiles_alta_nombre before insert on public.profiles
  for each row execute function public._perfil_alta_nombre();
