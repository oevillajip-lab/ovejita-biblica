-- Al tocar el aviso de logros nuevos, la pantalla abría en otro grupo y sin
-- marcar nada: «nuevos» eran solo los que se ganaban en ese mismo momento,
-- y los del aviso ya se habían dado antes. Ahora «nuevos» son también los
-- ganados en las últimas horas (logros.json → nuevo_horas, 24 si falta).
create or replace function public.logros_estado()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  sl text := public.save_slot();
  nuevos text[];
  v jsonb;
  cfg jsonb := coalesce((select value from public.app_config where key = 'logros'), '{}'::jsonb);
begin
  if me is null then
    return jsonb_build_object('grupos', '[]'::jsonb, 'logros', '[]'::jsonb, 'nuevos', '[]'::jsonb);
  end if;
  -- «Nuevos»: los recién ganados acá y los ganados en las últimas
  -- nuevo_horas (por ejemplo, desde el aviso), del más nuevo al más viejo.
  -- La app abre en su grupo y les pone «¡Nuevo!».
  nuevos := public._logros_revisar(me, sl);
  nuevos := nuevos || array(
    select g.logro from public.logros_ganados g
     where g.user_id = me and g.slot = sl
       and g.ganado > now() - make_interval(hours => coalesce((cfg ->> 'nuevo_horas')::integer, 24))
       and not (g.logro = any (nuevos))
     order by g.ganado desc);
  v := public._logros_valores(me, sl);
  return jsonb_build_object(
    'grupos', coalesce(cfg -> 'grupos', '[]'::jsonb),
    'nuevos', to_jsonb(nuevos),
    'logros', coalesce((
      select jsonb_agg(l || jsonb_build_object(
               'valor', coalesce((v ->> (l ->> 'cuenta'))::integer, 0),
               'ganado', g.ganado is not null,
               'fecha', g.ganado)
             order by o)
      from jsonb_array_elements(coalesce(cfg -> 'logros', '[]'::jsonb)) with ordinality as t(l, o)
      left join public.logros_ganados g
        on g.user_id = me and g.slot = sl and g.logro = l ->> 'id'
      where not coalesce((l ->> 'apagado')::boolean, false)), '[]'::jsonb));
end;
$$;
revoke execute on function public.logros_estado() from public, anon;
grant execute on function public.logros_estado() to authenticated;
