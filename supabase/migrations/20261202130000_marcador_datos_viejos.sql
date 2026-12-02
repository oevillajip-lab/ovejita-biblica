-- Marcador de desafíos jugados antes de guardar todos los datos: los
-- datos que no existían (golpes, pedradas, piezas…) no se muestran en 0.
create or replace function public._desafio_marcador(p_id bigint, p_yo uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  otro uuid;
  mias jsonb;
  suyas jsonb;
  filas jsonb := '[]'::jsonb;
  decidio text;
  i integer;
  fm jsonb;
  fs jsonb;
  mejor text;
  -- Desafíos jugados antes de guardar todos los datos: esos datos no
  -- existen (no se muestran en 0).
  sin_datos boolean;
begin
  select * into d from public.desafios where id = p_id;
  if not found or d.estado <> 'terminado' or d.abandono is not null then
    return null;
  end if;
  otro := case when d.retador = p_yo then d.rival else d.retador end;
  sin_datos := not exists (select 1 from public.desafio_marcas dm
                          where dm.desafio_id = p_id and dm.datos <> '{}'::jsonb);
  mias := public._desafio_filas(p_id, p_yo);
  suyas := public._desafio_filas(p_id, otro);
  for i in 0 .. jsonb_array_length(mias) - 1 loop
    fm := mias -> i;
    fs := suyas -> i;
    mejor := null;
    -- Si una de las dos marcas no vale, eso decide y no se marcan las demás.
    if fm ? 'k' and fs is not null and fs ? 'k' and (fm ->> 'k')::numeric <> (fs ->> 'k')::numeric
       and coalesce(decidio, '') <> 'valida' then
      mejor := case when (fm ->> 'k')::numeric > (fs ->> 'k')::numeric then 'yo' else 'otro' end;
      if decidio is null then
        decidio := fm ->> 'id';
      end if;
    end if;
    if fm ->> 'orden' <> 'oculta'
       and not (sin_datos and fm ->> 'id' in ('espigas', 'parejas', 'piezas', 'golpes',
                                               'pedradas', 'ultima', 'promedio')) then
      filas := filas || jsonb_build_object(
        'id', fm ->> 'id',
        'orden', fm ->> 'orden',
        'yo', fm -> 'valor',
        'otro', coalesce(fs -> 'valor', '0'::jsonb),
        'mejor', mejor);
    end if;
  end loop;
  return jsonb_build_object('filas', filas, 'decidio', decidio);
end;
$$;
