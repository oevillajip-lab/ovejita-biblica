-- Buscar jugadores desde el panel, y sancionar a mano.
--
-- buscar_jugadores es la búsqueda que usan los jugadores entre ellos: está
-- limitada a su mismo grupo de edad y no trae el código ni las sanciones.
-- El panel necesita ver a todos, así que va una función propia.
--
-- Las sanciones ya existían y se aplican solas por perder a propósito en los
-- desafíos (niveles 1 aviso, 2 un día, 3 una semana, 4 para siempre). Acá se
-- agrega poder ponerlas y sacarlas a mano.

create or replace function public.panel_jugadores(
  p_texto text default null,
  p_limite integer default 40
)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else
    coalesce((select jsonb_agg(f order by f ->> 'nombre') from (
      select jsonb_build_object(
        'pid', p.user_id,
        'nombre', coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'),
        'codigo', p.codigo,
        'liga', public._grupo_edad(p.user_id),
        'ovejita', m.name,
        'creado', p.created_at,
        'paradas', coalesce((select max(mp.stops_done) from public.map_progress mp
                              where mp.user_id = p.user_id), 0),
        'pasos', coalesce((select max(pp.steps) from public.player_progress pp
                            where pp.user_id = p.user_id), 0),
        'reportes', (select count(*) from public.reportes r
                      where r.user_id = p.user_id),
        'sancion', (select jsonb_build_object('nivel', s.nivel, 'hasta', s.hasta,
                                              'motivo', s.motivo)
                      from public.sanciones s where s.user_id = p.user_id)
      ) as f
      from public.profiles p
      left join public.mascots m on m.user_id = p.user_id
      where p_texto is null or btrim(p_texto) = ''
         or upper(p.codigo) = upper(btrim(p_texto))
         or coalesce(nullif(trim(p.display_name), ''), m.name, '')
              ilike '%' || btrim(p_texto) || '%'
      order by p.created_at desc
      limit least(greatest(p_limite, 1), 200)
    ) x), '[]'::jsonb)
  end;
$$;

grant execute on function public.panel_jugadores(text, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- Poner o sacar una sanción a mano. Nivel 0 = levantarla.
create or replace function public.panel_sancionar(
  p_user uuid,
  p_nivel integer,
  p_motivo text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_hasta timestamptz;
  motivo text := left(btrim(regexp_replace(coalesce(p_motivo, ''),
                      '[\x01-\x09\x0B-\x1F\x7F]', ' ', 'g')), 200);
begin
  if not public._es_admin() then
    return jsonb_build_object('ok', false, 'reason', 'no_autorizado');
  end if;
  if p_nivel is null or p_nivel < 0 or p_nivel > 4 then
    return jsonb_build_object('ok', false, 'reason', 'nivel_raro');
  end if;
  if not exists (select 1 from public.profiles where user_id = p_user) then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  -- No sancionarse a uno mismo por accidente.
  if p_user = auth.uid() then
    return jsonb_build_object('ok', false, 'reason', 'es_uno_mismo');
  end if;

  if p_nivel = 0 then
    delete from public.sanciones where user_id = p_user;
    perform public._aviso(p_user, 'sancion', 'Ya puedes volver a desafiar',
      'Revisamos tu caso y se levantó la restricción.',
      jsonb_build_object('nivel', 0));
    return jsonb_build_object('ok', true, 'nivel', 0);
  end if;

  v_hasta := case p_nivel
    when 2 then now() + interval '24 hours'
    when 3 then now() + interval '7 days'
    when 4 then 'infinity'::timestamptz
  end;

  insert into public.sanciones (user_id, nivel, hasta, motivo)
  values (p_user, p_nivel, v_hasta, nullif(motivo, ''))
  on conflict (user_id) do update
    set nivel = excluded.nivel, hasta = excluded.hasta,
        motivo = excluded.motivo, actualizado = now();

  perform public._aviso(p_user, 'sancion',
    case when p_nivel = 1 then 'Aviso sobre tu perfil'
         else 'No puedes desafiar por un tiempo' end,
    case when p_nivel = 1
           then 'Revisá cómo estás jugando para no perder los desafíos.'
         when p_nivel = 4 then 'Ya no puedes desafiar a otros jugadores.'
         else 'No puedes desafiar hasta el '
              || to_char(v_hasta at time zone 'America/Asuncion',
                         'DD/MM HH24:MI') || '.' end,
    jsonb_build_object('nivel', p_nivel));

  return jsonb_build_object('ok', true, 'nivel', p_nivel, 'hasta', v_hasta);
end;
$$;

grant execute on function public.panel_sancionar(uuid, integer, text)
  to authenticated;
