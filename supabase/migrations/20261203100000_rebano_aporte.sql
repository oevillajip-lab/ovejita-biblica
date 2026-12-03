-- Rebaño: las semillas son un aporte que queda en el rebaño, también las del
-- mes, aunque el que las sembró se haya ido (sus perlas sí se las lleva: eso
-- ya lo hace el disparador rebano_miembros_salida).
-- Cada título de semillas lleva su ícono (imagen de contenido, se sube sin
-- compilar) y la ficha de cualquier rebaño muestra sus semillas y su título.

create or replace function public._rebano_semillas(p_rebano bigint, p_mes boolean)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(s.cantidad), 0)
  from public.semillas_log s
  where s.rebano_id = p_rebano
    and (not p_mes or s.creado >= public._mes());
$$;
revoke execute on function public._rebano_semillas(bigint, boolean) from public, anon, authenticated;

-- Ícono de cada título: assets/rebanos/titulos/<nombre>.png (solo si no tiene).
update public.app_config
set value = jsonb_set(value, '{titulos}', (
  select coalesce(jsonb_agg(
           case when t ? 'icono' then t
                else t || jsonb_build_object('icono',
                       'assets/rebanos/titulos/' || lower(t ->> 'nombre') || '.png') end
           order by (t ->> 'desde')::bigint), '[]'::jsonb)
  from jsonb_array_elements(value -> 'titulos') t))
where key = 'semillas' and jsonb_typeof(value -> 'titulos') = 'array';

create or replace function public.rebano_ver(p_id bigint)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rebanos;
  cfg jsonb := public._rebano_cfg();
  cuantos integer;
begin
  select * into r from public.rebanos where id = p_id;
  if me is null or not found or r.grupo <> public._grupo_edad(me) then
    return null;
  end if;
  select count(*) into cuantos from public.rebano_miembros where rebano_id = r.id;
  return jsonb_build_object(
    'id', r.id,
    'nombre', r.nombre,
    'codigo', r.codigo,
    'perlas', r.perlas,
    'rango', public._rebano_rango(r.perlas),
    'puesto', (select count(*) + 1 from public.rebanos x where x.grupo = r.grupo and x.perlas > r.perlas),
    'max_miembros', cfg -> 'max_miembros',
    'rangos', cfg -> 'rangos',
    'semillas_mes', public._rebano_semillas(r.id, true),
    'semillas', public._rebano_semillas(r.id, false),
    'titulo', public._rebano_titulo(public._rebano_semillas(r.id, false)),
    'es_mio', public._rebano_de(me) = r.id,
    'ya_pedi', exists (select 1 from public.rebano_solicitudes s where s.rebano_id = r.id and s.user_id = me),
    'puedo_pedir', public._rebano_de(me) is null
                   and cuantos < coalesce((cfg ->> 'max_miembros')::integer, 20),
    'miembros', (
      select jsonb_agg(jsonb_build_object(
        'pid', m.user_id,
        'nombre', left(coalesce(nullif(trim(p.display_name), ''), ma.name, 'Jugador'), 24),
        'personaje', coalesce(ma.character_id, 'ovejita'),
        'color', p.avatar_color,
        'perlas', m.perlas,
        'perlas_liga', coalesce(pl.ganadas, 0),
        'semillas_mes', (select coalesce(sum(s.cantidad), 0) from public.semillas_log s
                         where s.user_id = m.user_id and s.rebano_id = r.id and s.creado >= public._mes()),
        'semillas', (select coalesce(sum(s.cantidad), 0) from public.semillas_log s
                     where s.user_id = m.user_id and s.rebano_id = r.id),
        'es_dueno', m.user_id = r.dueno,
        'es_yo', m.user_id = me,
        'online', coalesce(pr.last_seen > now() - interval '3 minutes', false))
        order by m.perlas desc, m.unido)
      from public.rebano_miembros m
      join public.profiles p on p.user_id = m.user_id
      left join public.mascots ma on ma.user_id = m.user_id
      left join public.presence pr on pr.user_id = m.user_id
      left join public.perlas pl on pl.user_id = m.user_id and pl.grupo = r.grupo
      where m.rebano_id = r.id));
end;
$$;
