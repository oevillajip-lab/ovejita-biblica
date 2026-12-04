-- permite-borrar: rebano_miembros, rebanos
-- 1. Desafíos que nadie jugó: se vencen solos (cada 10 minutos, con la tarea
--    que manda las notificaciones), desaparecen de la lista y al que desafió
--    le llega «Fulano no jugó». Lo mismo si se vencen al abrir la lista.
-- 2. Ligas de desafíos y niveles por Pasos desde app_config (nombres,
--    perlas o Pasos de cada uno, sellos y textos), sin compilar.
-- 3. Quien cambia de edad sale del rebaño de la otra edad (niños y mayores
--    no se mezclan). Se arregla también a quien ya quedó mezclado.
-- 4. _grupo_edad vuelve a ser exactamente la de antes (la migración de
--    intercambios la había redefinido sin necesidad).

create or replace function public._grupo_edad(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case when p.age_group in ('kids_3_6', 'kids_7_11') then 'ninos' else 'mayores' end
  from public.profiles p where p.user_id = p_user;
$$;
revoke execute on function public._grupo_edad(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- Desafíos
create or replace function public._desafio_vencer(p_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.desafios;
  nombres jsonb := '{"trivia": "Trivia", "girar": "¡A girar!", "laberinto": "El laberinto",
    "memoria": "Memoria", "bloques": "Bloques del templo", "honda": "La honda de David",
    "rebano": "Junta tu rebaño"}';
begin
  update public.desafios set estado = 'vencido', terminado = now()
  where id = p_id and estado = 'esperando' and vence < now()
  returning * into d;
  if d.id is null then
    return;
  end if;
  insert into public.notificaciones (user_id, titulo, cuerpo, datos)
  values (d.retador, public._desafio_nombre(d.rival) || ' no jugó',
          'Tu desafío de ' || coalesce(nombres ->> d.juego, 'Trivia') || ' venció sin jugarse.',
          jsonb_build_object('type', 'desafio_vencido', 'desafio_id', d.id::text));
end;
$$;
revoke execute on function public._desafio_vencer(bigint) from public, anon, authenticated;

create or replace function public._desafio_barrer(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t record;
  mini jsonb := public._desafio_cfg() -> 'minijuegos';
  gracia integer := coalesce((public._desafio_cfg() ->> 'gracia')::integer, 3);
begin
  for t in
    select dt.desafio_id, dt.user_id, dt.idx
    from public.desafio_turnos dt
    join public.desafios d on d.id = dt.desafio_id
    where (d.retador = p_user or d.rival = p_user)
      and d.estado in ('retador', 'rival')
      and dt.respondida is null
      and dt.servida + make_interval(secs => public._desafio_segundos(dt.user_id) + gracia) < now()
  loop
    update public.desafio_turnos set correcta = false, respondida = now()
      where desafio_id = t.desafio_id and user_id = t.user_id and idx = t.idx;
    perform public._desafio_fin_turno(t.desafio_id, t.user_id);
  end loop;

  -- Minijuego empezado y nunca terminado (se cerró la app sin avisar):
  -- pasado su tiempo máximo cuenta como no terminado.
  for t in
    select dm.desafio_id, dm.user_id
    from public.desafio_marcas dm
    join public.desafios d on d.id = dm.desafio_id
    where (d.retador = p_user or d.rival = p_user)
      and d.estado in ('retador', 'rival')
      and dm.terminado is null
      and dm.empezado + make_interval(secs => coalesce((mini -> d.juego ->> 'max_seg')::integer, 600) + 60) < now()
  loop
    update public.desafio_marcas set terminado = now(), completo = false, valor = 0
      where desafio_id = t.desafio_id and user_id = t.user_id;
    perform public._desafio_fin_turno(t.desafio_id, t.user_id);
  end loop;

  -- Vencidos: con su aviso al que desafió.
  for t in
    select d.id from public.desafios d
    where (d.retador = p_user or d.rival = p_user) and d.estado = 'esperando' and d.vence < now()
  loop
    perform public._desafio_vencer(t.id);
  end loop;

  -- El retador empezó pero nunca respondió nada en 2 horas: se anula.
  update public.desafios d set estado = 'anulado', terminado = now()
    where (d.retador = p_user or d.rival = p_user) and d.estado = 'retador'
      and d.creado < now() - interval '2 hours'
      and not exists (select 1 from public.desafio_turnos dt where dt.desafio_id = d.id)
      and not exists (select 1 from public.desafio_marcas dm where dm.desafio_id = d.id);
end;
$$;
revoke execute on function public._desafio_barrer(uuid) from public, anon, authenticated;

-- Para la tarea periódica: barre a todos los que tienen algo pendiente.
create or replace function public._desafios_barrer_todos()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid;
  n integer := 0;
begin
  for u in
    select distinct x.uid from public.desafios d
    cross join lateral (values (d.retador), (d.rival)) x(uid)
    where (d.estado = 'esperando' and d.vence < now())
       or (d.estado in ('retador', 'rival') and d.creado < now() - interval '15 minutes')
  loop
    perform public._desafio_barrer(u);
    n := n + 1;
  end loop;
  return n;
end;
$$;
revoke execute on function public._desafios_barrer_todos() from public, anon, authenticated;

alter function public.notificaciones_preparar() rename to _notificaciones_preparar_misiones;
revoke execute on function public._notificaciones_preparar_misiones() from public, anon, authenticated;

create function public.notificaciones_preparar()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._desafios_barrer_todos();
  return public._notificaciones_preparar_misiones();
end;
$$;
revoke execute on function public.notificaciones_preparar() from public, anon, authenticated;
grant execute on function public.notificaciones_preparar() to service_role;

-- La lista ya no muestra los vencidos ni los anulados: es como si no
-- hubieran pasado (el aviso ya llegó).
create or replace function public.desafio_lista()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    return '[]'::jsonb;
  end if;
  perform public._desafio_barrer(me);
  return coalesce((
    select jsonb_agg(
      public.desafio_ver(d.id) || jsonb_build_object(
        'revancha_de', d.revancha_de,
        'revancha_id', (select r.id from public.desafios r
                        where r.revancha_de = d.id and r.estado not in ('anulado', 'vencido')
                          and (r.retador = me or r.estado <> 'retador')))
      order by d.creado desc)
    from public.desafios d
    where (d.retador = me or (d.rival = me and d.estado <> 'retador'))
      and d.estado not in ('vencido', 'anulado')
      and (d.estado in ('retador', 'esperando', 'rival')
           or coalesce(d.terminado, d.creado) > now() - interval '7 days')
  ), '[]'::jsonb);
end;
$$;

-- ------------------------------------------------- Ligas de desafíos (perlas)
insert into public.app_config (key, value) values ('ligas', '{
  "_ayuda": "Ligas de desafíos. umbrales: perlas ganadas en total para llegar a cada paso (21: Pastorcito Bronce, Plata, Oro... Rey Oro, y Diamante I, II y III). ligas y divisiones: sus nombres. Las insignias son assets/insignias/<liga>-<metal>.png y diamante.png.",
  "umbrales": [20, 50, 100, 180, 270, 375, 500, 650, 825, 975, 1150, 1350, 1550, 1800, 2050, 2250, 2550, 2800, 3050, 3350, 3650],
  "ligas": ["Pastorcito", "Peregrino", "Guardián", "Sabio", "Profeta", "Rey", "Diamante"],
  "divisiones": ["Bronce", "Plata", "Oro"]}'::jsonb)
on conflict (key) do nothing;

-- ------------------------------------------------------ Niveles por Pasos
-- economy.niveles: nombre, sello y texto de cada nivel; con «pasos» en
-- todos, esos son los Pasos para llegar a cada uno (si no, la fórmula con
-- economia.niveles.base). Pasado el último, cada nivel más pide lo mismo
-- que el último salto.
update public.app_config set value = jsonb_set(value, '{niveles}', '[
  {"nombre": "Semillita", "sello": "assets/niveles/semillita.png", "texto": "Recién empiezas: como una semillita que acaba de brotar. «El reino de Dios es como una semilla de mostaza» (Mateo 13:31)."},
  {"nombre": "Oyente", "sello": "assets/niveles/oyente.png", "texto": "Ya escuchas la Palabra. «La fe viene por el oír» (Romanos 10:17)."},
  {"nombre": "Caminante", "sello": "assets/niveles/caminante.png", "texto": "Das tus primeros pasos en el camino. «Lámpara es a mis pies tu palabra» (Salmo 119:105)."},
  {"nombre": "Aprendiz", "sello": "assets/niveles/aprendiz.png", "texto": "Aprendes cada día un poquito más de las historias de la Biblia."},
  {"nombre": "Explorador", "sello": "assets/niveles/explorador.png", "texto": "Recorres los lugares de la Biblia, de Edén a Jerusalén."},
  {"nombre": "Sembrador", "sello": "assets/niveles/sembrador.png", "texto": "Siembras lo que aprendes. «Salió el sembrador a sembrar» (Mateo 13:3)."},
  {"nombre": "Pescador", "sello": "assets/niveles/pescador.png", "texto": "Como Pedro y Andrés. «Vengan conmigo y los haré pescadores de hombres» (Mateo 4:19)."},
  {"nombre": "Mensajero", "sello": "assets/niveles/mensajero.png", "texto": "Llevas buenas noticias a los demás, como la paloma con su mensaje."},
  {"nombre": "Discípulo", "sello": "assets/niveles/discipulo.png", "texto": "Sigues a Jesús y tu luz alumbra. «Ustedes son la luz del mundo» (Mateo 5:14)."},
  {"nombre": "Siervo fiel", "sello": "assets/niveles/siervo-fiel.png", "texto": "Cuidas a los demás como un buen pastor cuida a sus ovejas (Juan 10:11)."},
  {"nombre": "Siervo fiel de oro", "sello": "assets/niveles/siervo-fiel-de-oro.png", "texto": "El nivel más alto. «Sé fiel hasta la muerte y yo te daré la corona de la vida» (Apocalipsis 2:10)."}
]'::jsonb)
where key = 'economy';

create or replace function public.level_for_steps(s integer)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  lista jsonb := (select value -> 'niveles' from public.app_config where key = 'economy');
  pasos integer[];
  n integer;
  salto integer;
  base numeric := greatest(public._eco('{niveles,base}', 100), 1);
begin
  s := greatest(coalesce(s, 0), 0);
  -- Con «pasos» en todos los niveles de la lista, mandan esos.
  if jsonb_typeof(lista) = 'array' and jsonb_array_length(lista) > 0
     and not exists (select 1 from jsonb_array_elements(lista) e
                     where jsonb_typeof(e -> 'pasos') <> 'number' or e -> 'pasos' is null) then
    select array_agg((e ->> 'pasos')::integer order by o) into pasos
    from jsonb_array_elements(lista) with ordinality as x(e, o);
    n := cardinality(pasos);
    if s < pasos[n] then
      return greatest(1, (select count(*) from unnest(pasos) p where p <= s)::integer);
    end if;
    salto := greatest(pasos[n] - coalesce(pasos[n - 1], 0), 1);
    return n + (s - pasos[n]) / salto;
  end if;
  return greatest(1, floor((1 + sqrt(1 + 4.0 * s / base)) / 2)::integer);
end;
$$;

-- --------------------------------------- Cambio de edad: fuera del rebaño
create or replace function public._perfil_edad_rebano()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  reb public.rebanos;
begin
  select r.* into reb from public.rebano_miembros rm join public.rebanos r on r.id = rm.rebano_id
  where rm.user_id = new.user_id;
  if reb.id is not null and reb.grupo is distinct from public._grupo_edad(new.user_id) then
    perform public._rebano_quitar(new.user_id, reb.id);
    insert into public.notificaciones (user_id, titulo, cuerpo, datos)
    values (new.user_id, 'Saliste del rebaño ' || reb.nombre,
            'Cambiaste tu edad y ese rebaño es de otra edad. Puedes buscar o crear uno nuevo.',
            jsonb_build_object('type', 'rebano'));
  end if;
  return new;
end;
$$;
revoke execute on function public._perfil_edad_rebano() from public, anon, authenticated;

create trigger profiles_edad_rebano after update of age_group on public.profiles
  for each row when (old.age_group is distinct from new.age_group)
  execute function public._perfil_edad_rebano();

-- Los que ya quedaron en un rebaño de otra edad.
do $$
declare
  m record;
begin
  for m in
    select rm.user_id, r.id, r.nombre from public.rebano_miembros rm
    join public.rebanos r on r.id = rm.rebano_id
    where r.grupo is distinct from public._grupo_edad(rm.user_id)
  loop
    perform public._rebano_quitar(m.user_id, m.id);
    insert into public.notificaciones (user_id, titulo, cuerpo, datos)
    values (m.user_id, 'Saliste del rebaño ' || m.nombre,
            'Tu edad es de otro grupo que ese rebaño. Puedes buscar o crear uno nuevo.',
            jsonb_build_object('type', 'rebano'));
  end loop;
end $$;
