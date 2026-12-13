-- Cada aviso y cada notificación del teléfono lleva su DESTINO: el lugar
-- exacto adonde tiene que llevar al tocarlo (campanita, push con el juego
-- abierto o cerrado, carteles). La app solo obedece; no decide sola.
--
-- Forma del destino: «tipo:id[,id…]». Por ejemplo:
--   logro:mundo_caida_5,mundo_caida_completo   la medalla, en su grupo
--   accesorio:bufanda_roja                     el armario, en ese accesorio
--   amistad:<user_id>                          aceptar o rechazar a esa persona
--   desafio:123 · rebano_invitacion:<id> · rebano_solicitud:<id>
--   mensajes:<user_id> · mensajes_rebano · retos · zona:egipto · avisos

-- A dónde lleva un aviso según su tipo y sus datos (si el aviso ya trae
-- «destino», ese manda).
create or replace function public._destino(p_tipo text, p_datos jsonb)
returns text
language sql
immutable
set search_path = ''
as $$
  select coalesce(
    nullif(p_datos ->> 'destino', ''),
    case p_tipo
      when 'logro' then 'logros'
      when 'amistad' then 'amistad:' || coalesce(p_datos ->> 'de', '')
      when 'amistad_aceptada' then 'amistad:' || coalesce(p_datos ->> 'de', '')
      when 'friend_request' then 'amistad:' || coalesce(p_datos ->> 'de', '')
      when 'friend_accepted' then 'amistad:' || coalesce(p_datos ->> 'de', '')
      when 'desafio' then 'desafio:' || coalesce(p_datos ->> 'desafio_id', '')
      when 'desafio_resultado' then 'desafio:' || coalesce(p_datos ->> 'desafio_id', '')
      when 'desafio_vencido' then 'desafio:' || coalesce(p_datos ->> 'desafio_id', '')
      when 'mensaje' then
        case when p_datos ->> 'canal' = 'rebano' then 'mensajes_rebano'
             else 'mensajes:' || coalesce(p_datos ->> 'de', '') end
      when 'mensaje_rebano' then 'mensajes_rebano'
      when 'rebano_invitacion' then 'rebano_invitacion:' || coalesce(p_datos ->> 'rebano_id', '')
      when 'rebano_solicitud' then 'rebano_solicitud:' || coalesce(p_datos ->> 'rebano_id', '')
      when 'intercambio' then 'intercambios'
      when 'mision' then 'zona:' || coalesce(p_datos ->> 'zona', '')
      when 'reto' then coalesce(nullif(p_datos ->> 'ir', ''), 'rebano')
      when 'rebano' then 'rebano'
      when 'competencia' then 'rebano'
      else coalesce(nullif(p_datos ->> 'ir', ''), 'avisos')
    end);
$$;
revoke execute on function public._destino(text, jsonb) from public, anon, authenticated;

-- Todo aviso nuevo sale con su destino.
create or replace function public._aviso(p_user uuid, p_tipo text, p_titulo text, p_cuerpo text, p_datos jsonb default '{}')
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.avisos (user_id, tipo, titulo, cuerpo, datos)
  values (p_user, p_tipo, left(p_titulo, 80), left(coalesce(p_cuerpo, ''), 160),
          coalesce(p_datos, '{}'::jsonb)
          || jsonb_build_object('destino', public._destino(p_tipo, coalesce(p_datos, '{}'::jsonb))));
$$;
revoke execute on function public._aviso(uuid, text, text, text, jsonb) from public, anon, authenticated;

-- Toda notificación del teléfono sale con el mismo destino que su aviso.
create or replace function public._notificacion_destino()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.datos := coalesce(new.datos, '{}'::jsonb)
    || jsonb_build_object('destino',
         public._destino(coalesce(new.datos ->> 'type', ''), coalesce(new.datos, '{}'::jsonb)));
  return new;
end;
$$;
revoke execute on function public._notificacion_destino() from public, anon, authenticated;
drop trigger if exists notificaciones_destino on public.notificaciones;
create trigger notificaciones_destino before insert on public.notificaciones
  for each row execute function public._notificacion_destino();

-- Los avisos que ya estaban guardados reciben el suyo.
update public.avisos
   set datos = datos || jsonb_build_object('destino', public._destino(tipo, datos))
 where not (datos ? 'destino');

-- Logros nuevos: el aviso y la notificación llevan los ids de las medallas
-- ganadas, así al tocarlos se abre ESA medalla en su grupo, marcada nueva.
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
  nombres text[] := '{}';
  que text;
  titulo text;
  cuerpo text;
  destino text;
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
      nombres := nombres || coalesce(l ->> 'nombre', l ->> 'id');
      dado := public._dar_premio(p_user, p_slot, pr);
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
  que := array_to_string(nombres[1:3], ', ')
         || case when cardinality(nombres) > 3 then ' y ' || (cardinality(nombres) - 3) || ' más' else '' end;
  cuerpo := que || coalesce(' · ' || public._premio_texto(total), '');
  destino := 'logro:' || array_to_string(nuevos, ',');
  perform public._aviso(p_user, 'logro', titulo, cuerpo,
    jsonb_build_object('ir', 'logros', 'premio', total, 'destino', destino));
  insert into public.notificaciones (user_id, titulo, cuerpo, datos)
  values (p_user, titulo, que,
    jsonb_build_object('type', 'logro', 'ir', 'logros', 'destino', destino));
  return nuevos;
end;
$$;
revoke execute on function public._logros_revisar(uuid, text) from public, anon, authenticated;
