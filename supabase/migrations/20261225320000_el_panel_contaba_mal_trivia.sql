-- El panel mostraba 0 partidas en trivia y en ¡A girar!, y es mentira.
--
-- Las partidas no se guardan todas igual: los minijuegos van con
-- plays.game = 'honda', pero trivia, la ruleta y las paradas van con
-- plays.kind = 'trivia' / 'girar' / 'parada' y game VACÍO. La consulta del
-- panel cruzaba solo por game, así que esas tres desaparecían de la cuenta.
--
-- Trivia tiene 117 partidas (78 terminadas) y la ruleta 49: no es que nadie
-- las juegue, es que no las estaba contando. Trivia es lo segundo más jugado
-- del juego entero.
--
-- Ahora cada partida se agrupa por coalesce(game, kind), y además se muestran
-- las que no corresponden a ningún juego de la tabla, para que nada quede
-- invisible otra vez:
--   'parada'    las paradas de la Aventura
--   'minijuego' minijuegos viejos guardados sin decir cuál (104 partidas de
--               versiones anteriores de la app)
--   'corredora' un juego que ya no está en la tabla
--
-- Lo que no se puede recuperar es a qué minijuego correspondían esas 104: el
-- dato nunca se guardó. De acá en adelante sí, porque las versiones actuales
-- siempre mandan el juego.

create or replace function public.panel_uso_juegos(p_dias integer default 30)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with lim as (
    -- Entre 1 y 365 días; cualquier cosa rara cae en 30.
    select (now() - make_interval(days => least(greatest(coalesce(p_dias, 30), 1), 365)))::timestamptz as desde,
           least(greatest(coalesce(p_dias, 30), 1), 365) as dias
  ),
  jug as (
    -- La clave de verdad: el juego si lo dice, y si no el tipo de partida.
    -- Así trivia, la ruleta y las paradas dejan de caerse de la cuenta.
    select coalesce(p.game, p.kind) as clave, p.user_id, p.finished_at
      from public.plays p
     where p.finished_at is not null and coalesce(p.game, p.kind) is not null
  ),
  uso as (
    select j.clave,
           count(*) as partidas,
           count(*) filter (where j.finished_at >= (select desde from lim)) as partidas_periodo,
           count(distinct j.user_id) filter (where j.finished_at >= (select desde from lim)) as jugadores_periodo,
           max(j.finished_at) as ultima
      from jug j group by j.clave
  ),
  porjuego as (
    select coalesce(g.id, u.clave) as id,
           coalesce(nullif(g.config -> 'web' ->> 'nombre', ''), g.name,
                    case u.clave
                      when 'trivia' then 'Trivia bíblica'
                      when 'girar' then '¡A girar!'
                      when 'parada' then 'Paradas de la Aventura'
                      when 'minijuego' then 'Minijuegos sin registrar (app vieja)'
                      else u.clave end) as nombre,
           coalesce(g.enabled, true) as enabled,
           (g.config ? 'web') as html,
           coalesce(g.sort_order, 999) as sort_order,
           (g.id is null) as fuera_de_la_tabla,
           coalesce((select value -> 'iniciales' ? coalesce(g.id, u.clave) from public.app_config
                      where key = 'desbloqueos'), false) as inicial,
           (select count(*) from public.juegos_desbloqueados d where d.juego = coalesce(g.id, u.clave)) as abierto_por,
           coalesce(u.partidas, 0) as partidas,
           coalesce(u.partidas_periodo, 0) as partidas_periodo,
           coalesce(u.jugadores_periodo, 0) as jugadores_periodo,
           u.ultima
      from public.games g
      full join uso u on u.clave = g.id
  ),
  activos as (
    select p.user_id,
           coalesce(nullif(trim(pr.display_name), ''), 'Jugador') as nombre,
           pr.codigo,
           count(*) as partidas,
           count(distinct coalesce(p.game, p.kind)) as juegos,
           max(p.finished_at) as ultima
      from public.plays p
      join public.profiles pr on pr.user_id = p.user_id
      cross join lim
     where p.finished_at is not null and p.finished_at >= lim.desde
     group by p.user_id, pr.display_name, pr.codigo
     order by count(*) desc
     limit 20
  )
  select case when not public._es_admin() then '{}'::jsonb else
    jsonb_build_object(
      'dias', (select dias from lim),
      'desde', (select desde from lim),
      'juegos', coalesce((select jsonb_agg(jsonb_build_object(
          'id', j.id, 'nombre', j.nombre, 'encendido', j.enabled, 'html', j.html,
          'orden', j.sort_order, 'inicial', j.inicial, 'abierto_por', j.abierto_por,
          'fuera_de_la_tabla', j.fuera_de_la_tabla,
          'partidas', j.partidas, 'partidas_periodo', j.partidas_periodo,
          'jugadores_periodo', j.jugadores_periodo, 'ultima', j.ultima)
          order by j.partidas_periodo desc, j.partidas desc, j.nombre)
        from porjuego j), '[]'::jsonb),
      'activos', coalesce((select jsonb_agg(jsonb_build_object(
          'pid', a.user_id, 'nombre', a.nombre, 'codigo', a.codigo,
          'partidas', a.partidas, 'juegos', a.juegos, 'ultima', a.ultima)
          order by a.partidas desc, a.nombre)
        from activos a), '[]'::jsonb))
  end;
$$;
revoke execute on function public.panel_uso_juegos(integer) from public, anon;
grant execute on function public.panel_uso_juegos(integer) to authenticated;
