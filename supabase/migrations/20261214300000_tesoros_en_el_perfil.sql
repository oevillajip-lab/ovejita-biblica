-- Los tesoros del jugador van en su perfil, como las medallas.
--
-- La ventana Tesoros (medallas y tesoros) se abre también en el perfil de otro
-- jugador, así que el perfil trae lo que ganó: no depende de un estante.

create or replace function public.perfil_jugador(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'pid', p.user_id,
    'codigo', p.codigo,
    'liga', public._grupo_edad(p.user_id),
    'nombre', left(coalesce(nullif(trim(p.display_name), ''), m.name, 'Jugador'), 24),
    'avatar_color', p.avatar_color,
    'personaje', coalesce(m.character_id, 'ovejita'),
    'ovejita', m.name,
    'accesorios', coalesce(m.equipped_accessories, '{}'::jsonb),
    -- Las medallas no se visten: salen del inventario, no de lo puesto.
    'medallas', public._tiene_de(p.user_id, 'medalla'),
    -- Lo que ganó jugando y no se viste (pergamino, honda, paloma…): se ve en
    -- su ventana Tesoros, junto a las medallas.
    'tesoros', public._tiene_de(p.user_id, 'tesoro'),
    'pasos', coalesce(pp.steps, 0),
    'nivel', public.level_for_steps(coalesce(pp.steps, 0)),
    'perlas', coalesce(pe.ganadas, 0),
    'es_yo', p.user_id = auth.uid(),
    'amistad', (select case
                  when f.status = 'accepted' then 'amigos'
                  when f.status = 'pending' and f.requester = auth.uid() then 'enviada'
                  when f.status = 'pending' then 'recibida'
                end
                from public.friendships f
                where (f.requester = auth.uid() and f.addressee = p.user_id)
                   or (f.requester = p.user_id and f.addressee = auth.uid())
                limit 1),
    'rebano', (select jsonb_build_object('id', r.id, 'nombre', r.nombre,
                                         'rango', public._rebano_rango_de(r.id))
               from public.rebano_miembros rm join public.rebanos r on r.id = rm.rebano_id
               where rm.user_id = p.user_id),
    'victorias', (select jsonb_object_agg(j.juego, (select count(*) from public.desafios d
                                                   where d.ganador = p.user_id and d.juego = j.juego))
                  from unnest(public._desafio_juegos()) j(juego)),
    'derrotas', case when p.user_id = auth.uid() then
      (select jsonb_object_agg(j.juego, (select count(*) from public.desafios d
                                         where d.estado = 'terminado' and not d.empate and d.juego = j.juego
                                           and p.user_id in (d.retador, d.rival) and d.ganador <> p.user_id))
       from unnest(public._desafio_juegos()) j(juego)) end
  )
  from public.profiles p
  left join public.mascots m on m.user_id = p.user_id
  left join public.player_progress pp
    on pp.user_id = p.user_id
   and pp.slot = case when p.age_group in ('teens_12_17', 'adults') then 'adultos' else 'ninos' end
  left join public.perlas pe on pe.user_id = p.user_id and pe.grupo = public._grupo_edad(p.user_id)
  where p.user_id = p_user and auth.uid() is not null
    and public._mismo_grupo(p.user_id, auth.uid())
    -- Al perfil del creador no se entra, pero él sí ve el suyo.
    and (p.user_id = auth.uid()
         or not public._fuera_de_competencia(p.user_id));
$$;