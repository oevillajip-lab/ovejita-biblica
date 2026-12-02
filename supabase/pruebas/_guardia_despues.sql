-- Guardia de datos (parte 2): si alguna tabla pública perdió filas o
-- desapareció, la migración entera se deshace. Una migración que de verdad
-- tiene que borrar lo declara en una línea:  -- permite-borrar: tabla1, tabla2
-- (el valor llega en la variable psql "permitidas").
select set_config('ovi.permitidas', :'permitidas', true);
do $$
declare r record; n bigint; malas text := '';
  ok text[] := string_to_array(replace(current_setting('ovi.permitidas', true), ' ', ''), ',');
begin
  for r in select * from pg_temp._filas_antes loop
    if r.tabla = any(ok) then continue; end if;
    if to_regclass(format('public.%I', r.tabla)) is null then
      malas := malas || format(' %s (desapareció con %s filas)', r.tabla, r.filas);
      continue;
    end if;
    execute format('select count(*) from public.%I', r.tabla) into n;
    if n < r.filas then
      malas := malas || format(' %s (%s -> %s filas)', r.tabla, r.filas, n);
    end if;
  end loop;
  if malas <> '' then
    raise exception 'La migración borraba datos:%. No se aplicó nada.', malas;
  end if;
end $$;
