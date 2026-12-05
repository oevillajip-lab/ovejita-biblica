-- La pantalla del resultado mostraba «Revancha» a los dos y aunque ya se
-- hubiera usado o vencido: desafio_ver no decía nada de la revancha. Ahora
-- manda revancha_de, revancha_id y revancha_hasta (solo para el desafiado,
-- si todavía puede pedirla; si no, null).
create or replace function public.desafio_ver(p_id bigint)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', d.id,
    'juego', d.juego,
    'soy_retador', d.retador = auth.uid(),
    'otro', o.uid,
    'otro_nombre', public._desafio_nombre(o.uid),
    'otro_personaje', coalesce(m.character_id, 'ovejita'),
    'otro_color', p.avatar_color,
    'estado', d.estado,
    'mis_aciertos', case when d.retador = auth.uid() then d.retador_aciertos else d.rival_aciertos end,
    'sus_aciertos', case when d.estado = 'terminado'
                         then case when d.retador = auth.uid() then d.rival_aciertos else d.retador_aciertos end end,
    'resultado', case when d.estado <> 'terminado' then null
                      when d.empate then 'empate'
                      when d.ganador = auth.uid() then 'gane' else 'perdi' end,
    'abandono', case when d.abandono is null then null
                     when d.abandono = auth.uid() then 'yo' else 'otro' end,
    'premio', case when d.retador = auth.uid() then d.premio_retador else d.premio_rival end,
    'cobrado', case when d.retador = auth.uid() then d.cobrado_retador else d.cobrado_rival end,
    'perlas', coalesce((select pe.ganadas from public.perlas pe
                        where pe.user_id = auth.uid() and pe.grupo = public._grupo_edad(auth.uid())), 0),
    'mi_marca', (select public._desafio_marca_json(dm) from public.desafio_marcas dm
                 where dm.desafio_id = d.id and dm.user_id = auth.uid() and dm.terminado is not null),
    'su_marca', case when d.estado = 'terminado' then
                  (select public._desafio_marca_json(dm) from public.desafio_marcas dm
                   where dm.desafio_id = d.id and dm.user_id = o.uid and dm.terminado is not null) end,
    'marcador', public._desafio_marcador(d.id, auth.uid()),
    'vence', d.vence,
    'creado', d.creado,
    'revancha_de', d.revancha_de,
    'revancha_id', (select r.id from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado' limit 1),
    'revancha_hasta', case
      when d.estado = 'terminado' and d.rival = auth.uid() and d.revancha_de is null
           and not exists (select 1 from public.desafios r where r.revancha_de = d.id and r.estado <> 'anulado')
           and d.creado + make_interval(hours => coalesce((public._desafio_cfg() ->> 'mismo_amigo_horas')::integer, 24)) > now()
      then d.creado + make_interval(hours => coalesce((public._desafio_cfg() ->> 'mismo_amigo_horas')::integer, 24))
    end
  )
  from public.desafios d
  cross join lateral (select case when d.retador = auth.uid() then d.rival else d.retador end as uid) o
  left join public.profiles p on p.user_id = o.uid
  left join public.mascots m on m.user_id = o.uid
  where d.id = p_id and auth.uid() in (d.retador, d.rival);
$$;
