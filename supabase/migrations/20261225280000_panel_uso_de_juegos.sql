-- Panel: qué juegos se juegan y cuáles no, quién los tiene abiertos y quién
-- juega mucho.
--
-- Sirve para decidir con números en vez de a ojo: qué juego conviene arreglar,
-- cuál sacar, a cuál bajarle el precio, y a quién premiar por activo.
--
-- Todo el dato ya existía: cada partida terminada se guarda en plays con su
-- juego, y cada desbloqueo en juegos_desbloqueados. Lo único que faltaba era
-- mirarlo. Así que esto no necesita tocar la app ni compilar.
--
-- Dos cosas pensadas a propósito:
--
--   El desbloqueo NO se puede perder ni cobrar dos veces: la clave de
--   juegos_desbloqueados es (user_id, slot, juego), así que un toque repetido
--   o una partida que se reenvía al volver la señal no agregan una segunda
--   fila. Acá se muestra cuántos lo tienen abierto, para ver de un vistazo si
--   alguien pagó un juego que después se apagó.
--
--   Las partidas sin conexión cuentan igual. El teléfono las guarda y las
--   manda cuando vuelve la señal, y recién ahí se les pone finished_at. Por
--   eso «última vez» puede moverse hacia atrás cuando llega una tanda vieja:
--   es correcto, no es un error. Se cuentan solo las terminadas, que son las
--   que el servidor ya dio por buenas.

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
    select p.game, p.user_id, p.finished_at
      from public.plays p
     where p.finished_at is not null and p.game is not null
  ),
  porjuego as (
    select g.id,
           coalesce(nullif(g.config -> 'web' ->> 'nombre', ''), g.name, g.id) as nombre,
           g.enabled,
           (g.config ? 'web') as html,
           g.sort_order,
           coalesce((select value -> 'iniciales' ? g.id from public.app_config
                      where key = 'desbloqueos'), false) as inicial,
           (select count(*) from public.juegos_desbloqueados d where d.juego = g.id) as abierto_por,
           (select count(*) from jug j where j.game = g.id) as partidas,
           (select count(*) from jug j, lim where j.game = g.id and j.finished_at >= lim.desde) as partidas_periodo,
           (select count(distinct j.user_id) from jug j, lim where j.game = g.id and j.finished_at >= lim.desde) as jugadores_periodo,
           (select max(j.finished_at) from jug j where j.game = g.id) as ultima
      from public.games g
  ),
  activos as (
    select p.user_id,
           coalesce(nullif(trim(pr.display_name), ''), 'Jugador') as nombre,
           pr.codigo,
           count(*) as partidas,
           count(distinct p.game) as juegos,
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
