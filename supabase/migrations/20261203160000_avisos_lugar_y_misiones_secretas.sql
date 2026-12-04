-- Avisos al entrar a un lugar y misiones secretas.
--  * Un aviso puede ser de un lugar del juego (anuncios.lugar = la clave de
--    guias.json: 'historias', 'juego:honda', 'rebano'… o 'juego:*' para
--    cualquier juego). Sale al entrar ahí, no en el inicio. Con cada_vez,
--    sale en cada visita (una vez por sesión) mientras esté activo.
--  * Misiones secretas: una misión extra en una zona de la Aventura que se
--    anuncia desde el servidor. Se ve un «!» que salta en el mapa, puede
--    avisar con notificación y su premio se cobra una sola vez.

-- ---------------------------------------------------------------------------
-- Avisos de un lugar.
alter table public.anuncios
  add column lugar text check (lugar is null or char_length(lugar) between 1 and 60),
  add column cada_vez boolean not null default false;

create or replace function public.anuncios_activos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id, 'titulo', a.titulo, 'texto', a.texto, 'imagen', a.imagen, 'hasta', a.hasta,
    'guia', a.guia, 'abrir', a.abrir, 'pasos', a.pasos, 'regalo', a.regalo,
    'lugar', a.lugar, 'cada_vez', a.cada_vez,
    'cobrado', exists (select 1 from public.anuncio_regalos r
                       where r.anuncio_id = a.id and r.user_id = auth.uid()))
    order by a.desde desc), '[]'::jsonb)
  from public.anuncios a
  where now() between a.desde and a.hasta
    and (a.edades is null or cardinality(a.edades) = 0
         or (select p.age_group from public.profiles p where p.user_id = auth.uid()) = any (a.edades))
    and not exists (select 1 from public.anuncios_cerrados c
                    where c.anuncio_id = a.id and c.user_id = auth.uid());
$$;

-- ---------------------------------------------------------------------------
-- Misiones secretas.
create table public.misiones_secretas (
  id bigint generated always as identity primary key,
  zona text not null check (char_length(zona) between 1 and 40),
  -- Parada de la zona cuyos juegos y lectura usa (0 = la primera).
  parada integer not null default 0 check (parada between 0 and 20),
  titulo text not null check (char_length(titulo) between 1 and 60),
  texto text not null default '' check (char_length(texto) <= 300),
  -- Dónde sale el «!» sobre el mapa de la zona (0 a 1); sin dato, junto a
  -- su parada.
  x numeric check (x is null or x between 0 and 1),
  y numeric check (y is null or y between 0 and 1),
  talentos integer not null default 5 check (talentos between 0 and 50),
  espigas integer not null default 20 check (espigas between 0 and 200),
  lamparas integer not null default 0 check (lamparas between 0 and 3),
  pasos integer not null default 30 check (pasos between 0 and 300),
  desde timestamptz not null default now(),
  hasta timestamptz not null default now() + interval '7 days',
  notificar boolean not null default true,
  notificado timestamptz,
  creado timestamptz not null default now(),
  check (hasta > desde)
);
alter table public.misiones_secretas enable row level security;
revoke all on public.misiones_secretas from anon, authenticated;

create table public.misiones_secretas_hechas (
  mision_id bigint not null references public.misiones_secretas (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  estrellas integer not null check (estrellas between 1 and 3),
  hecha timestamptz not null default now(),
  primary key (mision_id, user_id)
);
create index misiones_secretas_hechas_user_id_idx on public.misiones_secretas_hechas (user_id);
alter table public.misiones_secretas_hechas enable row level security;
revoke all on public.misiones_secretas_hechas from anon, authenticated;

-- Las activas que el jugador todavía no hizo.
create or replace function public.misiones_secretas_activas()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', m.id, 'zona', m.zona, 'parada', m.parada, 'titulo', m.titulo, 'texto', m.texto,
    'x', m.x, 'y', m.y, 'hasta', m.hasta,
    'premio', jsonb_build_object('talentos', m.talentos, 'espigas', m.espigas,
                                 'lamparas', m.lamparas, 'pasos', m.pasos))
    order by m.desde), '[]'::jsonb)
  from public.misiones_secretas m
  where now() between m.desde and m.hasta
    and not exists (select 1 from public.misiones_secretas_hechas h
                    where h.mision_id = m.id and h.user_id = auth.uid());
$$;
revoke execute on function public.misiones_secretas_activas() from public, anon;
grant execute on function public.misiones_secretas_activas() to authenticated;

-- Terminar una misión: el premio se da una sola vez y solo con al menos una
-- estrella, mientras la misión está activa.
create or replace function public.mision_secreta_completar(p_id bigint, p_estrellas integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.misiones_secretas;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  select * into m from public.misiones_secretas
  where id = p_id and now() between desde and hasta;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_existe');
  end if;
  if coalesce(p_estrellas, 0) < 1 then
    return jsonb_build_object('ok', false, 'reason', 'sin_estrellas');
  end if;
  insert into public.misiones_secretas_hechas (mision_id, user_id, estrellas)
    values (m.id, auth.uid(), least(p_estrellas, 3))
    on conflict do nothing;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'ya_hecha');
  end if;
  return jsonb_build_object('ok', true, 'steps_awarded', m.pasos, 'espigas_awarded', m.espigas,
                            'talentos_awarded', m.talentos, 'lamps_awarded', m.lamparas)
         || public.give_rewards(m.pasos, m.espigas, m.talentos, m.lamparas);
end;
$$;
revoke execute on function public.mision_secreta_completar(bigint, integer) from public, anon;
grant execute on function public.mision_secreta_completar(bigint, integer) to authenticated;

-- Notificación de las misiones nuevas: la cola de siempre suma este paso.
alter function public.notificaciones_preparar() rename to _notificaciones_preparar_base;
revoke execute on function public._notificaciones_preparar_base() from public, anon, authenticated;

create function public.notificaciones_preparar()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
  m public.misiones_secretas;
begin
  n := public._notificaciones_preparar_base();
  for m in select * from public.misiones_secretas
           where notificar and notificado is null and desde <= now() and hasta > now() loop
    insert into public.notificaciones (user_id, titulo, cuerpo, datos)
    select p.user_id, '¡Misión secreta! ' || m.titulo,
           coalesce(nullif(m.texto, ''), 'Hay una misión nueva en la Aventura.'),
           jsonb_build_object('type', 'mision', 'zona', m.zona, 'mision_id', m.id::text)
    from public.profiles p;
    update public.misiones_secretas set notificado = now() where id = m.id;
  end loop;
  return n;
end;
$$;
revoke execute on function public.notificaciones_preparar() from public, anon, authenticated;
grant execute on function public.notificaciones_preparar() to service_role;
