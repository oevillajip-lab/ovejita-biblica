-- Lo pendiente de cada jugador, para que el juego lo marque (y no se apague
-- solo al entrar): en el rebaño (mensajes, reto del día, reto del pastor,
-- examen, competencia, pedidos de entrada si es el pastor), invitaciones a
-- rebaños, desafíos en su turno, solicitudes de amistad y mensajes de amigos.
create or replace function public.pendientes()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  reb bigint;
  pastor boolean := false;
begin
  if me is null then
    return null;
  end if;
  reb := public._rebano_de(me);
  if reb is not null then
    select r.dueno = me into pastor from public.rebanos r where r.id = reb;
  end if;
  return jsonb_build_object(
    'rebano', case when reb is null then null else jsonb_build_object(
      'mensajes', (select count(*) from public.mensajes m
                   where m.rebano_id = reb and m.de <> me
                     and m.creado > coalesce((select visto from public.mensajes_vistos
                                              where user_id = me and canal = 'rebano'), '-infinity')),
      'reto_dia', not exists (select 1 from public.lecturas l
                              where l.user_id = me and l.tipo = 'dia' and l.lampara
                                and (l.finished_at at time zone 'America/Asuncion')::date = public.game_day()),
      'reto', exists (select 1 from public.rebano_retos x
                      left join public.reto_participantes p on p.reto_id = x.id and p.user_id = me
                      where x.rebano_id = reb and not x.cancelado and now() between x.desde and x.hasta
                        and coalesce(p.leidos, 0) < cardinality(x.capitulos)),
      'examen', exists (select 1 from public.rebano_retos x
                        join public.reto_participantes p on p.reto_id = x.id and p.user_id = me
                        where x.rebano_id = reb and not x.cancelado and x.cerrado is null
                          and now() between x.hasta and x.examen_hasta and p.examen_fin is null),
      'competencia', exists (select 1 from public.competencia_rebanos cr
                             join public.rebano_competencias c on c.id = cr.comp_id
                             where cr.rebano_id = reb and not c.cancelado and c.cerrado is null
                               and ((cr.estado = 'aceptado' and now() between c.desde and c.hasta
                                     and me = any (coalesce(cr.equipo, array[me])))
                                    or (cr.estado = 'invitado' and pastor))),
      'solicitudes', case when pastor
                          then (select count(*) from public.rebano_solicitudes s where s.rebano_id = reb)
                          else 0 end)
    end,
    'invitaciones_rebano', case when reb is null
                                then (select count(*) from public.rebano_invitaciones i where i.user_id = me)
                                else 0 end,
    'desafios', (select count(*) from public.desafios d
                 where (d.estado = 'rival' and d.rival = me) or (d.estado = 'retador' and d.retador = me)),
    'amistad', (select count(*) from public.friendships f where f.addressee = me and f.status = 'pending'),
    'amigos_mensajes', (select count(*) from public.mensajes m
                        where m.para = me
                          and m.creado > coalesce((select visto from public.mensajes_vistos
                                                   where user_id = me and canal = 'amigos'), '-infinity')));
end;
$$;
revoke execute on function public.pendientes() from public, anon;
grant execute on function public.pendientes() to authenticated;
