-- Las notificaciones de la cola salen al instante: cuando se agrega algo
-- para mandar ya (un anuncio del panel, un aviso), la base llama a
-- «difundir» en ese momento, una sola vez por cada tanda que se agrega (no
-- una por jugador). La tarea cada 10 minutos queda para lo programado
-- (eventos, cumpleaños, desafíos vencidos) y de respaldo.
--
-- Como ahora puede haber dos «difundir» a la vez, cada una toma sus
-- notificaciones (tomada) y la otra no las ve: nadie recibe dos veces lo
-- mismo. Si una se corta sin terminar, a los 5 minutos se vuelven a tomar.

alter table public.notificaciones add column if not exists tomada timestamptz;

create or replace function public.notificaciones_para_enviar(p_limite integer default 300)
returns table (id bigint, user_id uuid, titulo text, cuerpo text, datos jsonb, tokens text[])
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  return query
  with elegidas as (
    select n.id from public.notificaciones n
    where n.enviada is null and n.enviar_desde <= now()
      and (n.tomada is null or n.tomada < now() - interval '5 minutes')
    order by n.enviar_desde
    limit p_limite
    for update skip locked
  ), tomadas as (
    update public.notificaciones n set tomada = now()
    from elegidas e where n.id = e.id
    returning n.id, n.user_id, n.titulo, n.cuerpo, n.datos, n.enviar_desde
  )
  select t.id, t.user_id, t.titulo, t.cuerpo, t.datos,
         coalesce((select array_agg(p.token) from public.push_tokens p where p.user_id = t.user_id), '{}')
  from tomadas t
  order by t.enviar_desde;
end;
$$;
revoke execute on function public.notificaciones_para_enviar(integer) from public, anon, authenticated;
grant execute on function public.notificaciones_para_enviar(integer) to service_role;

create or replace function public._difundir_ya()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Sin pg_net (la base de pruebas) no se llama a nada.
  if to_regnamespace('net') is not null
     and exists (select 1 from nuevas where enviar_desde <= now()) then
    perform public._llamar_funcion('difundir');
  end if;
  return null;
end;
$$;
revoke execute on function public._difundir_ya() from public, anon, authenticated;

drop trigger if exists notificaciones_difundir_ya on public.notificaciones;
create trigger notificaciones_difundir_ya
  after insert on public.notificaciones
  referencing new table as nuevas
  for each statement execute function public._difundir_ya();
