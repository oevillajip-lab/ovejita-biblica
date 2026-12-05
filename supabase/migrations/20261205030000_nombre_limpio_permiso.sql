-- Arreglo: los disparadores de nombre de ovejita y de rebaño corrían con los
-- permisos del jugador, que no puede usar _nombre_limpio, así que crear la
-- ovejita (y un rebaño) fallaba con «permission denied». Ahora corren con
-- los del servidor (security definer), como el resto de las reglas.
create or replace function public._mascota_nombre_limpio()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public._nombre_limpio(new.name) then
    new.name := 'Ovi';
  end if;
  return new;
end;
$$;

create or replace function public._rebano_nombre_limpio()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public._nombre_limpio(new.nombre) then
    raise exception 'nombre_feo' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
revoke execute on function public._mascota_nombre_limpio() from public, anon, authenticated;
revoke execute on function public._rebano_nombre_limpio() from public, anon, authenticated;
