-- Panel: ver, cargar, cambiar y apagar retos (misiones especiales) sin SQL.
-- Como lo demás del panel, cada función comprueba quién llama (_es_admin).

create or replace function public.panel_retos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else
    coalesce((select jsonb_agg(to_jsonb(r) || jsonb_build_object(
               'cumplidos', (select count(*) from public.retos_cumplidos c where c.reto_id = r.id),
               'vigente', r.activo and now() >= r.desde and now() < r.hasta)
             order by r.hasta desc, r.id desc)
       from public.retos r), '[]'::jsonb)
  end;
$$;
grant execute on function public.panel_retos() to authenticated;

-- Para elegir el premio: los accesorios que existen (con si se venden).
create or replace function public.panel_accesorios()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else
    coalesce((select jsonb_agg(jsonb_build_object(
               'id', c.id, 'nombre', c.nombre, 'lugar', c.lugar,
               'se_vende', exists (select 1 from public.tienda t where t.accesorio = c.id and t.activo))
             order by c.lugar, c.nombre)
       from public.accessory_catalog c where c.enabled), '[]'::jsonb)
  end;
$$;
grant execute on function public.panel_accesorios() to authenticated;

-- Crear (sin id) o cambiar (con id) un reto. Devuelve el reto guardado.
create or replace function public.panel_reto_guardar(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.retos;
  n numeric;
begin
  if not public._es_admin() then
    return jsonb_build_object('ok', false, 'reason', 'no_admin');
  end if;
  if coalesce(btrim(p ->> 'titulo'), '') = '' or (p ->> 'hasta') is null then
    return jsonb_build_object('ok', false, 'reason', 'faltan_datos');
  end if;
  if (p ->> 'id') is null then
    insert into public.retos (titulo, texto, imagen, juego, cuenta, dato, minimo, maximo,
                              meta, premio, desde, hasta, edades, ir, orden, activo)
    values (btrim(p ->> 'titulo'), coalesce(p ->> 'texto', ''), nullif(p ->> 'imagen', ''),
            coalesce(nullif(p ->> 'juego', ''), 'todos'), coalesce(nullif(p ->> 'cuenta', ''), 'partidas'),
            nullif(p ->> 'dato', ''), (p ->> 'minimo')::numeric, (p ->> 'maximo')::numeric,
            greatest(coalesce((p ->> 'meta')::integer, 1), 1), public._premio_normal(p -> 'premio'),
            coalesce((p ->> 'desde')::timestamptz, now()), (p ->> 'hasta')::timestamptz,
            coalesce((select array_agg(x) from jsonb_array_elements_text(coalesce(p -> 'edades', '[]')) x), '{}'),
            nullif(p ->> 'ir', ''), coalesce((p ->> 'orden')::integer, 0),
            coalesce((p ->> 'activo')::boolean, true))
    returning * into r;
  else
    update public.retos set
      titulo = btrim(p ->> 'titulo'), texto = coalesce(p ->> 'texto', ''),
      imagen = nullif(p ->> 'imagen', ''), juego = coalesce(nullif(p ->> 'juego', ''), 'todos'),
      cuenta = coalesce(nullif(p ->> 'cuenta', ''), 'partidas'), dato = nullif(p ->> 'dato', ''),
      minimo = (p ->> 'minimo')::numeric, maximo = (p ->> 'maximo')::numeric,
      meta = greatest(coalesce((p ->> 'meta')::integer, 1), 1),
      premio = public._premio_normal(p -> 'premio'),
      desde = coalesce((p ->> 'desde')::timestamptz, desde), hasta = (p ->> 'hasta')::timestamptz,
      edades = coalesce((select array_agg(x) from jsonb_array_elements_text(coalesce(p -> 'edades', '[]')) x), '{}'),
      ir = nullif(p ->> 'ir', ''), orden = coalesce((p ->> 'orden')::integer, 0),
      activo = coalesce((p ->> 'activo')::boolean, activo)
    where id = (p ->> 'id')::bigint
    returning * into r;
    if not found then
      return jsonb_build_object('ok', false, 'reason', 'no_existe');
    end if;
  end if;
  return jsonb_build_object('ok', true, 'reto', to_jsonb(r));
exception when check_violation or invalid_text_representation or datetime_field_overflow
          or invalid_datetime_format then
  return jsonb_build_object('ok', false, 'reason', 'datos_invalidos', 'detalle', sqlerrm);
end;
$$;
grant execute on function public.panel_reto_guardar(jsonb) to authenticated;

-- Prender o apagar un reto (no se borra: quedan los que ya lo cumplieron).
create or replace function public.panel_reto_activo(p_id bigint, p_activo boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public._es_admin() then
    return jsonb_build_object('ok', false, 'reason', 'no_admin');
  end if;
  update public.retos set activo = p_activo where id = p_id;
  return jsonb_build_object('ok', found);
end;
$$;
grant execute on function public.panel_reto_activo(bigint, boolean) to authenticated;
