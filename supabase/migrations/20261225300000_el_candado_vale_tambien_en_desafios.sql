-- Si un juego está bloqueado, está bloqueado también para desafiar.
--
-- Antes se podía entrar por desafíos a un juego que no desbloqueaste: jugabas,
-- podías ganar y cobrabas el premio del duelo (desafio_cobrar no mira el
-- candado). Lo que no se acreditaba eran las espigas y talentos juntados en la
-- partida, porque ese camino sí lo mira (_finish_minigame devuelve
-- «juego_bloqueado»). O sea que el candado estaba a medias y sin avisar nada.
--
-- PRIMERO hay que arreglar algo que lo volvía intransitable: trivia y ¡A girar!
-- son libres desde la instalación, pero trivia nunca estuvo en la lista de
-- juegos iniciales, así que figuraba con candado y NINGUNA de las 18 cuentas
-- lo tenía desbloqueado. Por eso tiene 0 partidas en todo el historial: no es
-- que no guste, es que estaba cerrado. Aplicar el candado en desafíos sin
-- corregir esto dejaba sin desafío de trivia a todo el mundo.
--
-- El control va a nivel CUENTA, no de perfil, porque así funciona el desafío:
-- no guarda con qué perfil se juega (una misma cuenta juega con el de adultos
-- y el de niños), y _desafio_nuevo decide la dificultad por el grupo de edad
-- de la cuenta. Si el juego está abierto en cualquiera de sus perfiles, para
-- desafiar alcanza.
--
-- Y solo se controlan los juegos que tienen candado de verdad, es decir los
-- que existen en public.games. ¡A girar! y las paradas no tienen fila, así que
-- no tienen candado y siguen libres.

-- 1. Trivia y la ruleta, libres desde la instalación como corresponde.
update public.app_config
   set value = jsonb_set(value, '{iniciales}',
         (value -> 'iniciales') || '["trivia", "girar"]'::jsonb)
 where key = 'desbloqueos'
   and not (value -> 'iniciales' ? 'trivia' and value -> 'iniciales' ? 'girar');

-- 2. ¿La cuenta tiene este juego abierto, en el perfil que sea?
create or replace function public._juego_libre_cuenta(p_user uuid, p_juego text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  -- Sin fila en games no hay candado (¡A girar!, las paradas).
  select not exists (select 1 from public.games g where g.id = p_juego)
      or coalesce((select value -> 'iniciales' ? p_juego from public.app_config
                    where key = 'desbloqueos'), false)
      or exists (select 1 from public.juegos_desbloqueados d
                  where d.user_id = p_user and d.juego = p_juego);
$$;
revoke execute on function public._juego_libre_cuenta(uuid, text) from public, anon, authenticated;

-- 3. No se crea un desafío con un juego bloqueado, ni para mí ni para el otro.
--    Va en _desafio_nuevo, que es por donde pasan los dos caminos que crean
--    desafíos (desafio_crear y desafio_azar).
create or replace function public._desafio_nuevo(me uuid, p_rival uuid, p_juego text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  cfg jsonb := public._desafio_cfg();
  a1 public.age_group;
  a2 public.age_group;
  maximo integer := coalesce((cfg ->> 'preguntas_max')::integer, 30);
  ids bigint[];
  cats text[];
  nuevo bigint;
begin
  if (select count(*) from public.desafios d
      where d.retador = me and d.estado in ('retador', 'esperando', 'rival'))
     >= coalesce((cfg ->> 'cola_max')::integer, 3) then
    return jsonb_build_object('ok', false, 'reason', 'queue_full');
  end if;
  -- El candado vale igual que en minijuegos: si no lo desbloqueaste, no lo
  -- podés desafiar. Y si el otro no lo tiene, el desafío quedaría trabado
  -- esperando un turno que nunca puede jugar, así que tampoco se crea.
  if not public._juego_libre_cuenta(me, p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'juego_bloqueado');
  end if;
  if not public._juego_libre_cuenta(p_rival, p_juego) then
    return jsonb_build_object('ok', false, 'reason', 'rival_sin_juego');
  end if;
  -- Minijuego: sin preguntas; los dos juegan el mismo escenario (semilla)
  -- con la dificultad del grupo de edad (niños o mayores).
  if public._desafio_es_mini(p_juego) then
    insert into public.desafios (juego, retador, rival, preguntas, categorias, semilla, nivel_edad)
    values (p_juego, me, p_rival, '{}', '{}', floor(random() * 2147483647)::integer,
            case public._grupo_edad(me) when 'ninos' then 1 else 2 end)
    returning id into nuevo;
    return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
  end if;
  select age_group into a1 from public.profiles where user_id = me;
  select age_group into a2 from public.profiles where user_id = p_rival;
  if a1 = 'kids_3_6' then
    return jsonb_build_object('ok', false, 'reason', 'too_young');
  end if;
  -- Ruleta: sin lista armada; cada uno gira y recibe su pregunta en el
  -- momento (desafio_pregunta).
  if public._desafio_es_ruleta(p_juego) then
    insert into public.desafios (juego, retador, rival, preguntas, categorias)
    values (p_juego, me, p_rival, '{}', '{}') returning id into nuevo;
    return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
  end if;
  -- Preguntas que sirvan para las dos edades; si no alcanzan, para alguna.
  select array_agg(id), array_agg(category) into ids, cats from (
    select tq.id, tq.category from public.trivia_questions tq
    where tq.enabled and tq.format in ('opciones', 'verdadero_falso')
      and a1 = any (tq.age_groups) and a2 = any (tq.age_groups)
    order by random() limit maximo
  ) x;
  if coalesce(array_length(ids, 1), 0) < maximo then
    select array_agg(id), array_agg(category) into ids, cats from (
      select tq.id, tq.category from public.trivia_questions tq
      where tq.enabled and tq.format in ('opciones', 'verdadero_falso')
        and (a1 = any (tq.age_groups) or a2 = any (tq.age_groups))
      order by random() limit maximo
    ) x;
  end if;
  if coalesce(array_length(ids, 1), 0) = 0 then
    return jsonb_build_object('ok', false, 'reason', 'no_questions');
  end if;

  insert into public.desafios (juego, retador, rival, preguntas, categorias)
  values (p_juego, me, p_rival, ids, cats) returning id into nuevo;
  return jsonb_build_object('ok', true, 'id', nuevo, 'rival', p_rival);
end;
$function$;
revoke execute on function public._desafio_nuevo(uuid, uuid, text) from public, anon, authenticated;

-- 4. Y tampoco se juega el turno de un desafío con un juego bloqueado. Esto
--    cubre los desafíos creados antes de este cambio, que ya están en la cola.
create or replace function public.desafio_mini_empezar(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  me uuid := auth.uid();
  d public.desafios;
begin
  perform public._desafio_barrer(me);
  select * into d from public.desafios where id = p_id for update;
  if not found or me not in (d.retador, d.rival) or not public._desafio_es_mini(d.juego) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if not public._juego_libre_cuenta(me, d.juego) then
    return jsonb_build_object('ok', false, 'reason', 'juego_bloqueado');
  end if;
  if d.estado = 'esperando' and me = d.rival then
    update public.desafios set estado = 'rival' where id = p_id returning * into d;
  end if;
  if not ((d.estado = 'retador' and me = d.retador) or (d.estado = 'rival' and me = d.rival)) then
    return jsonb_build_object('ok', false, 'reason', 'not_your_turn', 'estado', d.estado);
  end if;
  if exists (select 1 from public.desafio_marcas where desafio_id = p_id and user_id = me) then
    perform public._desafio_resolver(p_id, me);
    return jsonb_build_object('ok', false, 'reason', 'abandonado') || public.desafio_ver(p_id);
  end if;
  insert into public.desafio_marcas (desafio_id, user_id) values (p_id, me);
  return jsonb_build_object(
    'ok', true,
    'id', d.id,
    'juego', d.juego,
    'semilla', d.semilla,
    'nivel_edad', d.nivel_edad,
    'datos', coalesce(public._desafio_cfg() -> 'minijuegos' -> d.juego, '{}'::jsonb));
end;
$function$;
revoke execute on function public.desafio_mini_empezar(bigint) from public, anon;
grant execute on function public.desafio_mini_empezar(bigint) to authenticated;

-- 5. El aviso para el jugador, en su idioma y no un código suelto.
insert into public.mensajes_servidor (motivo, texto) values
  ('rival_sin_juego', 'Tu amigo todavía no tiene este juego. Elige otro.')
on conflict (motivo) do update set texto = excluded.texto;
