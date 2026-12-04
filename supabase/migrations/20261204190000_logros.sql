-- Logros desde el servidor: la lista (contenido/recursos/assets/logros/
-- logros.json, que el flujo Contenido copia a app_config 'logros') dice qué
-- cuenta cada uno, su meta y su premio en talentos. El servidor cuenta lo que
-- hizo cada jugador, le da el logro cuando llega a la meta (también lo que ya
-- había hecho antes), le paga el premio una sola vez y le avisa.

insert into public.app_config (key, value) values ('logros', $logros${"barrer": false, "grupos": [{"id": "aventura", "nombre": "Aventura"}, {"id": "preguntas", "nombre": "Preguntas"}, {"id": "desafios", "nombre": "Desafíos"}, {"id": "coleccion", "nombre": "Colección"}, {"id": "amigos", "nombre": "Amigos"}], "logros": [{"id": "zona_1", "grupo": "aventura", "nombre": "Primer paso", "cuenta": "zonas", "meta": 1, "premio": 5, "texto": "Completa tu primera zona del mapa."}, {"id": "zona_5", "grupo": "aventura", "nombre": "Viajero", "cuenta": "zonas", "meta": 5, "premio": 10, "texto": "Completa 5 zonas del mapa."}, {"id": "zona_10", "grupo": "aventura", "nombre": "Gran viajero", "cuenta": "zonas", "meta": 10, "premio": 20, "texto": "Completa 10 zonas del mapa."}, {"id": "zona_17", "grupo": "aventura", "nombre": "Todo el mapa", "cuenta": "zonas", "meta": 17, "premio": 50, "texto": "Completa todas las zonas del mapa."}, {"id": "historia_1", "grupo": "aventura", "nombre": "Primera historia", "cuenta": "historias", "meta": 1, "premio": 5, "texto": "Mira tu primera historia."}, {"id": "historia_10", "grupo": "aventura", "nombre": "Buen oyente", "cuenta": "historias", "meta": 10, "premio": 10, "texto": "Mira 10 historias."}, {"id": "historia_30", "grupo": "aventura", "nombre": "Cuentacuentos", "cuenta": "historias", "meta": 30, "premio": 25, "texto": "Mira 30 historias."}, {"id": "capitulo_1", "grupo": "aventura", "nombre": "Primer capítulo", "cuenta": "capitulos", "meta": 1, "premio": 5, "texto": "Lee tu primer capítulo de la Biblia."}, {"id": "capitulo_10", "grupo": "aventura", "nombre": "Lector", "cuenta": "capitulos", "meta": 10, "premio": 10, "texto": "Lee 10 capítulos de la Biblia."}, {"id": "capitulo_50", "grupo": "aventura", "nombre": "Gran lector", "cuenta": "capitulos", "meta": 50, "premio": 30, "texto": "Lee 50 capítulos de la Biblia."}, {"id": "correcta_1", "grupo": "preguntas", "nombre": "Primera respuesta", "cuenta": "correctas", "meta": 1, "premio": 2, "texto": "Responde bien tu primera pregunta."}, {"id": "racha_3", "grupo": "preguntas", "nombre": "3 seguidas", "cuenta": "racha", "meta": 3, "premio": 3, "texto": "Responde bien 3 preguntas seguidas."}, {"id": "correcta_10", "grupo": "preguntas", "nombre": "10 correctas", "cuenta": "correctas", "meta": 10, "premio": 5, "texto": "Responde bien 10 preguntas."}, {"id": "pasos_100", "grupo": "preguntas", "nombre": "100 Pasos", "cuenta": "pasos", "meta": 100, "premio": 5, "texto": "Junta 100 Pasos."}, {"id": "racha_5", "grupo": "preguntas", "nombre": "5 seguidas", "cuenta": "racha", "meta": 5, "premio": 5, "texto": "Responde bien 5 preguntas seguidas."}, {"id": "correcta_25", "grupo": "preguntas", "nombre": "25 correctas", "cuenta": "correctas", "meta": 25, "premio": 10, "texto": "Responde bien 25 preguntas."}, {"id": "pasos_500", "grupo": "preguntas", "nombre": "500 Pasos", "cuenta": "pasos", "meta": 500, "premio": 10, "texto": "Junta 500 Pasos."}, {"id": "racha_10", "grupo": "preguntas", "nombre": "10 seguidas", "cuenta": "racha", "meta": 10, "premio": 10, "texto": "Responde bien 10 preguntas seguidas."}, {"id": "correcta_50", "grupo": "preguntas", "nombre": "50 correctas", "cuenta": "correctas", "meta": 50, "premio": 15, "texto": "Responde bien 50 preguntas."}, {"id": "correcta_100", "grupo": "preguntas", "nombre": "100 correctas", "cuenta": "correctas", "meta": 100, "premio": 25, "texto": "Responde bien 100 preguntas."}, {"id": "pasos_1000", "grupo": "preguntas", "nombre": "1000 Pasos", "cuenta": "pasos", "meta": 1000, "premio": 25, "texto": "Junta 1000 Pasos."}, {"id": "desafio_1", "grupo": "desafios", "nombre": "Primera victoria", "cuenta": "desafios_ganados", "meta": 1, "premio": 5, "texto": "Gana tu primer desafío."}, {"id": "revancha_1", "grupo": "desafios", "nombre": "La revancha", "cuenta": "revanchas_ganadas", "meta": 1, "premio": 10, "texto": "Gana una revancha."}, {"id": "desafio_10", "grupo": "desafios", "nombre": "Campeón", "cuenta": "desafios_ganados", "meta": 10, "premio": 20, "texto": "Gana 10 desafíos."}, {"id": "desafio_50", "grupo": "desafios", "nombre": "Gran campeón", "cuenta": "desafios_ganados", "meta": 50, "premio": 50, "texto": "Gana 50 desafíos."}, {"id": "accesorio_1", "grupo": "coleccion", "nombre": "Primer accesorio", "cuenta": "accesorios", "meta": 1, "premio": 3, "texto": "Consigue tu primer accesorio."}, {"id": "accesorio_10", "grupo": "coleccion", "nombre": "Coleccionista", "cuenta": "accesorios", "meta": 10, "premio": 10, "texto": "Consigue 10 accesorios distintos."}, {"id": "accesorio_25", "grupo": "coleccion", "nombre": "Gran armario", "cuenta": "accesorios", "meta": 25, "premio": 25, "texto": "Consigue 25 accesorios distintos."}, {"id": "estante_1", "grupo": "coleccion", "nombre": "Mi estante", "cuenta": "estantes", "meta": 1, "premio": 5, "texto": "Compra tu primer estante."}, {"id": "estante_3", "grupo": "coleccion", "nombre": "Sala de tesoros", "cuenta": "estantes", "meta": 3, "premio": 20, "texto": "Ten 3 estantes."}, {"id": "amigo_1", "grupo": "amigos", "nombre": "Primer amigo", "cuenta": "amigos", "meta": 1, "premio": 3, "texto": "Haz tu primer amigo."}, {"id": "amigo_5", "grupo": "amigos", "nombre": "Buen compañero", "cuenta": "amigos", "meta": 5, "premio": 10, "texto": "Ten 5 amigos."}, {"id": "rebano_1", "grupo": "amigos", "nombre": "Parte del rebaño", "cuenta": "rebano", "meta": 1, "premio": 5, "texto": "Únete a un rebaño."}, {"id": "intercambio_1", "grupo": "amigos", "nombre": "Primer intercambio", "cuenta": "intercambios", "meta": 1, "premio": 5, "texto": "Haz tu primer intercambio con un amigo."}, {"id": "intercambio_10", "grupo": "amigos", "nombre": "Gran intercambiador", "cuenta": "intercambios", "meta": 10, "premio": 20, "texto": "Haz 10 intercambios."}]}$logros$::jsonb)
on conflict (key) do nothing;

create table if not exists public.logros_ganados (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null check (slot in ('ninos', 'jovenes', 'adultos')),
  logro text not null,
  premio integer not null default 0,
  ganado timestamptz not null default now(),
  primary key (user_id, slot, logro)
);
alter table public.logros_ganados enable row level security;
create policy logros_ganados_propios on public.logros_ganados
  for select to authenticated using (user_id = auth.uid());
revoke insert, update, delete on public.logros_ganados from anon, authenticated;

-- Partida de un jugador cualquiera (save_slot() solo sirve para el que llama).
create or replace function public._partida_de(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select case p.age_group
             when 'teens_12_17' then 'jovenes'
             when 'adults' then 'adultos'
             else 'ninos'
           end
    from public.profiles p where p.user_id = p_user
  ), 'ninos');
$$;
revoke execute on function public._partida_de(uuid) from public, anon, authenticated;

-- Todo lo que puede contar un logro, para un jugador y su partida.
create or replace function public._logros_valores(p_user uuid, p_slot text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'zonas', (select count(*) from public.zone_claims where user_id = p_user and slot = p_slot),
    'historias', (select count(*) from public.historias_vistas where user_id = p_user and slot = p_slot),
    'capitulos', (select count(*) from public.bible_chapters_read where user_id = p_user and slot = p_slot),
    'correctas', coalesce((select correct from public.trivia_stats where user_id = p_user and slot = p_slot), 0),
    'racha', coalesce((select best_streak from public.trivia_stats where user_id = p_user and slot = p_slot), 0),
    'pasos', coalesce((select steps from public.player_progress where user_id = p_user and slot = p_slot), 0),
    'desafios_ganados', (select count(*) from public.desafios where ganador = p_user),
    'revanchas_ganadas', (select count(*) from public.desafios where ganador = p_user and revancha_de is not null),
    'accesorios', (select count(*) from public.accessory_inventory i
                   join public.accessory_catalog c on c.id = i.accessory_id
                   where i.user_id = p_user and i.qty > 0 and c.lugar <> 'estante'),
    'estantes', (select count(*) from public.accessory_inventory i
                 join public.accessory_catalog c on c.id = i.accessory_id
                 where i.user_id = p_user and i.qty > 0 and c.lugar = 'estante'),
    'amigos', (select count(*) from public.friendships
               where status = 'accepted' and p_user in (requester, addressee)),
    'intercambios', (select count(*) from public.intercambios
                     where estado = 'hecho' and p_user in (de, para)),
    'rebano', (select count(*) from public.rebano_miembros where user_id = p_user)
  );
$$;
revoke execute on function public._logros_valores(uuid, text) from public, anon, authenticated;

-- Da los logros a los que ya llegó y todavía no tiene: premio una sola vez
-- (la clave primaria lo asegura) y un aviso. Devuelve los ids nuevos.
create or replace function public._logros_revisar(p_user uuid, p_slot text)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  v jsonb := public._logros_valores(p_user, p_slot);
  nuevos text[] := '{}';
  total integer := 0;
  l jsonb;
  premio integer;
  primero text;
begin
  for l in
    select x from jsonb_array_elements(coalesce(
      (select value -> 'logros' from public.app_config where key = 'logros'), '[]'::jsonb)) x
  loop
    continue when coalesce((l ->> 'apagado')::boolean, false);
    continue when coalesce((v ->> (l ->> 'cuenta'))::integer, 0) < greatest(coalesce((l ->> 'meta')::integer, 1), 1);
    premio := greatest(coalesce((l ->> 'premio')::integer, 0), 0);
    insert into public.logros_ganados (user_id, slot, logro, premio)
    values (p_user, p_slot, l ->> 'id', premio)
    on conflict do nothing;
    if found then
      nuevos := nuevos || (l ->> 'id');
      total := total + premio;
      primero := coalesce(primero, l ->> 'nombre');
    end if;
  end loop;
  if cardinality(nuevos) = 0 then
    return nuevos;
  end if;
  if total > 0 then
    update public.wallets set talentos = talentos + total, updated_at = now()
    where user_id = p_user and slot = p_slot;
  end if;
  perform public._aviso(p_user, 'logro',
    case when cardinality(nuevos) = 1 then '¡Nuevo logro!' else '¡' || cardinality(nuevos) || ' logros nuevos!' end,
    case when cardinality(nuevos) = 1 then primero else 'Entra a Logros para verlos' end
      || case when total > 0 then ' · +' || total || ' talentos' else '' end,
    jsonb_build_object('ir', 'logros'));
  insert into public.notificaciones (user_id, titulo, cuerpo, datos)
  values (p_user,
    case when cardinality(nuevos) = 1 then '¡Nuevo logro!' else '¡' || cardinality(nuevos) || ' logros nuevos!' end,
    case when cardinality(nuevos) = 1 then primero else 'Entra a Logros para verlos' end,
    jsonb_build_object('type', 'logro', 'ir', 'logros'));
  return nuevos;
end;
$$;
revoke execute on function public._logros_revisar(uuid, text) from public, anon, authenticated;

-- La pantalla Logros: grupos, cada logro con lo que lleva el jugador, si ya
-- lo ganó y cuáles acaba de ganar.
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
  nuevos := public._logros_revisar(me, sl);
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

-- Cada 10 minutos: los que jugaron hace poco reciben sus logros aunque no
-- abran la pantalla.
create or replace function public._logros_barrer_todos()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid;
  n integer := 0;
begin
  -- Se prende desde logros.json ('barrer') cuando todos tienen la app nueva.
  if not coalesce((select (value ->> 'barrer')::boolean from public.app_config where key = 'logros'), false) then
    return 0;
  end if;
  for u in
    select user_id from public.player_progress where updated_at > now() - interval '20 minutes'
    union
    select user_id from public.trivia_stats where updated_at > now() - interval '20 minutes'
    union
    select user_id from public.zone_claims where claimed_at > now() - interval '20 minutes'
    union
    select user_id from public.historias_vistas where vista > now() - interval '20 minutes'
    union
    select user_id from public.accessory_inventory where got_at > now() - interval '20 minutes'
  loop
    n := n + cardinality(public._logros_revisar(u, public._partida_de(u)));
  end loop;
  return n;
end;
$$;
revoke execute on function public._logros_barrer_todos() from public, anon, authenticated;

create or replace function public.notificaciones_preparar()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._desafios_barrer_todos();
  perform public._logros_barrer_todos();
  return public._notificaciones_preparar_misiones();
end;
$$;
revoke execute on function public.notificaciones_preparar() from public, anon, authenticated;
grant execute on function public.notificaciones_preparar() to service_role;
