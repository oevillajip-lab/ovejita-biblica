-- El aviso de logros nuevos dice cuáles son («Primera respuesta, 100 pasos
-- · +7 talentos») en vez de «Entra a Logros para verlos», que mandaba a
-- buscarlos a una pantalla que abre en otro grupo.
create or replace function public._logros_revisar(p_user uuid, p_slot text)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  v jsonb := public._logros_valores(p_user, p_slot);
  nuevos text[] := '{}';
  l jsonb;
  pr jsonb;
  dado jsonb;
  total jsonb := '{}'::jsonb;
  k text;
  primero text;
  nombres text[] := '{}';
  que text;
  titulo text;
  cuerpo text;
begin
  for l in
    select x from jsonb_array_elements(coalesce(
      (select value -> 'logros' from public.app_config where key = 'logros'), '[]'::jsonb)) x
  loop
    continue when coalesce((l ->> 'apagado')::boolean, false);
    continue when coalesce((v ->> (l ->> 'cuenta'))::integer, 0) < greatest(coalesce((l ->> 'meta')::integer, 1), 1);
    pr := public._premio_normal(l -> 'premio');
    insert into public.logros_ganados (user_id, slot, logro, premio, regalo)
    values (p_user, p_slot, l ->> 'id', coalesce((pr ->> 'talentos')::integer, 0), pr)
    on conflict do nothing;
    if found then
      nuevos := nuevos || (l ->> 'id');
      primero := coalesce(primero, l ->> 'nombre');
      nombres := nombres || coalesce(l ->> 'nombre', l ->> 'id');
      dado := public._dar_premio(p_user, p_slot, pr);
      -- Suma de todo lo ganado, para un solo aviso.
      foreach k in array array['talentos', 'espigas', 'lamparas'] loop
        if dado ? k then
          total := total || jsonb_build_object(k,
            coalesce((total ->> k)::integer, 0) + (dado ->> k)::integer);
        end if;
      end loop;
      if dado ? 'accesorios' then
        total := total || jsonb_build_object('accesorios',
          coalesce(total -> 'accesorios', '[]'::jsonb) || (dado -> 'accesorios'));
      end if;
    end if;
  end loop;
  if cardinality(nuevos) = 0 then
    return nuevos;
  end if;
  titulo := case when cardinality(nuevos) = 1 then '¡Nuevo logro!'
                 else '¡' || cardinality(nuevos) || ' logros nuevos!' end;
  -- Cuáles son, por su nombre (hasta 3; los demás, «y N más»): así se
  -- sabe qué se ganó sin buscarlo.
  que := array_to_string(nombres[1:3], ', ')
         || case when cardinality(nombres) > 3 then ' y ' || (cardinality(nombres) - 3) || ' más' else '' end;
  cuerpo := que || coalesce(' · ' || public._premio_texto(total), '');
  perform public._aviso(p_user, 'logro', titulo, cuerpo,
    jsonb_build_object('ir', 'logros', 'premio', total));
  insert into public.notificaciones (user_id, titulo, cuerpo, datos)
  values (p_user, titulo,
    que,
    jsonb_build_object('type', 'logro', 'ir', 'logros'));
  return nuevos;
end;
$$;
revoke execute on function public._logros_revisar(uuid, text) from public, anon, authenticated;
